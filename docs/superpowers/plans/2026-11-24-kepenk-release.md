# Kepenk Yayın (1.0.0) Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Hedef:** Kepenk'i başka Mac'lerde güvenle çalışacak hale getirmek (denetim düzeltmeleri, TR/EN dil), sonra imzalı, Apple onaylı, Sparkle ile kendini güncelleyen 1.0.0 olarak GitHub'da yayınlamak.

**Mimari:**
- Saf karar mantığı `Sources/Core` içinde, testleri `Tests/` altında, AppKit'siz. AppKit ve IOKit katmanı `Sources/App` içinde.
- Sparkle 2.10.1, Xcode olmadan `vendor/` altına indirilir. `build.sh` ona bağlanıp framework'ü uygulamanın içine gömer.
- Yayın tek betikle yapılır: `release.sh`.

**Teknoloji:** Swift 5 dil modu (swiftc 6.3), AppKit, IOKit, AVFoundation, Sparkle 2.10.1, `codesign`/`notarytool`/`stapler`/`hdiutil`/`gh`.

**Spec:** `docs/superpowers/specs/2026-11-24-kepenk-release-design.md`

## Global Kısıtlar

- Minimum macOS 13.0. `swiftc -swift-version 5`. Xcode ve XCTest yok. Testler `./test.sh` ile, çıktısı `N test grubu, 0 hata`.
- Yeni paket kimliği: `io.github.muhammedaep.kepenk`. Eski kimlik: `app.kepenk.Kepenk`.
- İlk açık sürüm `1.0.0`. `CFBundleVersion` tam sayıdır ve her yayında artar.
- Sparkle 2.10.1. Arşivin SHA-256 değeri betikte sabitlenir.
- `SUFeedURL` = `https://github.com/muhammedaep/kepenk/releases/latest/download/appcast.xml`, `SUScheduledCheckInterval` = 86400.
- Otomatik denetim ve otomatik indirme varsayılan olarak açık. Sparkle'ın ilk açılış sorusu gösterilmez (`SUEnableAutomaticChecks` = true, `SUAutomaticallyUpdate` = true).
- Kepenk inikken, ekran kilitliyken ya da sistem ekran koruyucusu çalışırken güncelleme penceresi açılmaz ve kurulum yapılmaz.
- İmza: `Developer ID Application: MUHAMMED CELEBI (9M92QSDC7M)`, `--options runtime --timestamp`, içten dışa doğru imzalanır, `--deep` kullanılmaz.
- Apple onay profili: `kepenk-notary`. Parolayı ya da EdDSA özel anahtarını Claude asla görmez, yazdırmaz, depoya koymaz.
- Arayüz dili: Türkçe ana dil (her ilk açılışta `tr`). İngilizce Ayarlar'dan seçilir. Bütün kullanıcıya görünen metinler tek tablodan gelir.
- Dışa dönük her adımdan önce kullanıcıdan açık onay alınır: depo oluşturma, ilk push, release yayınlama.
- Açık depoda mutlak yerel yol (`/Users/...`), ekran UUID'si ya da makine ayrıntısı bulunmaz.
- Commit sonu satırları:
  - `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  - `Claude-Session: https://claude.ai/code/session_01T9C4fWbYK9y8Ent8inJrox`

## Review Focus

1. **Kepenk açıkken ya da hareket halindeyken ses çıkış aygıtı değişirse** (AirPods bağlanır, kulaklık takılır, uykudan uyanılır) uygulama çökmemeli, bir sonraki seste ses yeniden çalışmalı. Sahibi Task 1, elle doğrulanır.
2. **Kilit 1,5 saniyeden geç gelirse** yanlış "kilitleyemedi" uyarısı çıkmamalı, kilit açılınca kepenk kalkmalı. Sahibi Task 2, `LockFlow` testi.
3. **Kilit öncesi beklemede tuşa basılırsa** Mac kilitlenmemeli, duvar kâğıtları geri yüklenmeli. Sahibi Task 2, `LockFlow` testi.
4. **Eski paket kimliğinde bekleyen bir duvar kâğıdı kaydıyla yeni sürüm ilk kez açılırsa** kayıt taşınmalı ve geri yüklenmeli. Sahibi Task 5, `PendingWallpapers` taşıma testi.
5. **Kepenk inikken dil değiştirilirse** kepenkteki tarih yeni dile geçmeli ve uygulama çökmemeli. Sahibi Task 7, tarih biçimi testi ve elle doğrulama.

---

### Task 0: Dal

- [ ] **Adım 1:** `git switch -c release-1.0`
  - Beklenen: yeni dal.
  - Bütün işler bu dalda yapılır. Main'e birleştirme Task 12'deki yayından önce kullanıcıya sorulur.

---

### Task 1: Ses motoru yalnızca gerektiğinde açık ve aygıt değişimine dayanıklı

**Dosyalar:**
- Değişir: `Sources/App/ShutterSound.swift`
- Değişir: `Sources/App/ShutterController.swift` (hareket başlayınca `sound.wake()`)
- Değişir: `Sources/App/AppDelegate.swift`

**Arayüzler:**
- Üretir:
  - `ShutterSound.wake()`: motoru arka plan kuyruğunda başlatır, ana iş parçacığı beklemez.
  - `ShutterSound.sleepSoon()`: son sesten 3 sn sonra motoru durdurur.
  - `warmUp()`: yalnızca grafiği ve buffer'ları hazırlar, motoru başlatmaz.

- [ ] **Adım 1: Bugünkü durumu ölç (RED kanıtı).**
  - Komut: `./build.sh run; sleep 3; pmset -g assertions | grep -c "coreaudiod.*preventuseridlesleep"`
  - Beklenen: `1` (sorun mevcut).
- [ ] **Adım 2: Grafik kurulumunu ve motor başlatmayı ayır.**
  - `prepareGraph()`: düğümleri bağlar, buffer'ları üretir, bir kez çalışır, açılışta çağrılır.
  - `wake()`: özel bir seri `DispatchQueue` üzerinde `engine.start()` yapar ve oyuncuları `play()` eder.
  - `play(_:gain:)`: `engine.isRunning` değilse sesi atlar ve `wake()` çağırır. Durmuş bir düğümde asla `play()` çağırmaz.
  - `AVAudioEngineConfigurationChange` gözlenir: motor durdurulur, oyuncular sıfırlanır, bir sonraki `wake()` yeniden başlatır.
  - `sleepSoon()`: 3 sn'lik bir zamanlayıcı kurar, yeni ses gelirse iptal eder, süre dolunca `engine.stop()` yapar.
- [ ] **Adım 3: Denetleyiciye bağla.**
  - `ShutterController.beginDrag(on:)` ve `close(...)` başında `sound.wake()` çağrılır.
  - `finishOpened()` ve `settledClosed()` sonunda `sound.sleepSoon()` çağrılır.
- [ ] **Adım 4: Doğrula (GREEN).**
  - Uyku kaydı: `./build.sh run; sleep 5; pmset -g assertions | grep -c "coreaudiod.*preventuseridlesleep"`
    - Beklenen: `0`.
  - Takılma: `build/Kepenk.app/Contents/MacOS/Kepenk --close-now --debug-frames 2>&1 | grep -c "yavaş"`
    - Beklenen: `0` (ilk tıkırtıda 4 ms'yi aşan olay yok).
  - Ses: Deneme indirmesinde tıkırtı ve "güm" duyulur; bunu kullanıcı doğrular. Aygıt değişimi (Review Focus 1) kullanıcıyla elle denenir.
- [ ] **Adım 5: Commit.**
  - Mesaj: `fix: start the audio engine only while sounds play; survive output device changes`

---

### Task 2: Kilit akışı: 5 sn yoklama ve bekleme sırasında iptal

**Dosyalar:**
- Oluşur: `Sources/Core/LockFlow.swift`, `Tests/LockFlowTests.swift`
- Değişir: `Sources/App/LockManager.swift`, `Sources/App/AppDelegate.swift`, `Tests/main.swift` (`group("lockFlow", lockFlowTests)`)

**Arayüzler:**
- Üretir:
  ```swift
  enum LockStage: Equatable { case idle, settling, verifying(since: Double), locked }
  enum LockCommand: Equatable { case none, callLock, restoreWallpapers, reportFailure }
  struct LockFlow {
      var stage: LockStage
      var verifyTimeout = 5.0
      mutating func start() -> LockCommand                                   // idle → settling
      mutating func settleElapsed(now: Double) -> LockCommand                // settling → verifying, .callLock
      mutating func shutterOpened() -> LockCommand                           // settling → idle, .restoreWallpapers
      mutating func poll(now: Double, screenLocked: Bool) -> LockCommand     // verifying → locked | idle + .reportFailure (+restore)
      mutating func unlocked() -> LockCommand                                // locked|verifying → idle, .restoreWallpapers
  }
  ```
- `LockManager.cancelPendingLock()`: AppDelegate çağırır; kepenk fazı `.closed` dışına çıkınca.
- `LockManager.didInitiateLock`: `stage != .idle` olarak hesaplanır.

- [ ] **Adım 1: Testleri yaz.**
  ```swift
  var f = LockFlow(stage: .idle)
  expect(f.start() == .none && f.stage == .settling, "start → settling")
  expect(f.shutterOpened() == .restoreWallpapers && f.stage == .idle, "beklemede açıldı → iptal + geri yükle")
  f = LockFlow(stage: .idle); _ = f.start()
  expect(f.settleElapsed(now: 10) == .callLock, "bekleme bitti → kilitle")
  expect(f.poll(now: 11.5, screenLocked: false) == .none, "1,5 sn'de kilit yok → beklemeye devam")
  expect(f.poll(now: 13, screenLocked: true) == .none && f.stage == .locked, "geç gelen kilit kabul")
  expect(f.unlocked() == .restoreWallpapers && f.stage == .idle, "kilit açıldı → geri yükle")
  f = LockFlow(stage: .idle); _ = f.start(); _ = f.settleElapsed(now: 0)
  expect(f.poll(now: 5.1, screenLocked: false) == .reportFailure && f.stage == .idle, "5 sn → başarısız")
  f = LockFlow(stage: .idle); _ = f.start(); _ = f.settleElapsed(now: 0)
  expect(f.unlocked() == .restoreWallpapers, "doğrulama sırasında gelen kilit açma da geri yükler")
  expect(LockFlow(stage: .locked).shutterOpened() == .none, "kilitliyken açılma isteği akışı bozmaz")
  ```
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: `cannot find 'LockFlow'` hatası.
- [ ] **Adım 3: `LockFlow` yaz.**
  - `reportFailure` aynı zamanda geri yükleme gerektirir. LockManager `.reportFailure` aldığında hem geri yükler hem bildirir.
- [ ] **Adım 4: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: `0 hata`.
- [ ] **Adım 5: `LockManager`'ı `LockFlow` üstüne kur.**
  - Bekleme `wallpaperSettleDelay` olarak kalır.
  - Yoklama 0,25 sn aralıkla bir `Timer` ile yapılır.
  - `com.apple.screenIsLocked` dağıtık bildirimi de bir yoklama tetikler.
  - AppDelegate `onPhaseChange` içinde `phase != .closed` olduğunda `lockManager.cancelPendingLock()` çağırır.
  - `screenUnlocked` içinde `flow.unlocked()` çağrılır.
- [ ] **Adım 6: Doğrula ve commit.**
  - Doğrulama:
    - `./test.sh` geçer, `./build.sh` uyarısız.
    - Kullanıcıyla: kilitle, aç; kepenk kalkar.
  - Commit mesajı: `fix: verify lock for 5 s and cancel when the shutter opens during settle`

---

### Task 3: Boşta indirme kuralları

**Dosyalar:**
- Değişir: `Sources/Core/Idle.swift`, `Sources/App/AppDelegate.swift`
- Test: `Tests/WallpaperPlanTests.swift` içindeki `idleTests` yerine yeni dosya `Tests/IdleTests.swift` (fonksiyon taşınır)

**Arayüzler:**
- Üretir:
  ```swift
  func shouldIdleClose(idleSeconds: Double, minutes: Int, phase: ShutterPhase,
                       displaySleepPrevented: Bool, keepAwake: Bool,
                       screenLocked: Bool, onConsole: Bool) -> Bool
  ```

- [ ] **Adım 1: Mevcut testleri yeni imzaya taşı, yenilerini ekle.**
  ```swift
  let base = { (k: Bool, l: Bool, c: Bool) in
      shouldIdleClose(idleSeconds: 600, minutes: 5, phase: .open, displaySleepPrevented: false,
                      keepAwake: k, screenLocked: l, onConsole: c) }
  expect(base(false, false, true), "normal → indir")
  expect(!base(true, false, true), "Uyanık Tut açık → indirme")
  expect(!base(false, true, true), "ekran kilitli → indirme")
  expect(!base(false, false, false), "oturum konsolda değil → indirme")
  ```
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: argüman hatası.
- [ ] **Adım 3: Yaz ve bağla.**
  - Yalnızca boşta kalma süresi eşiği geçince pahalı olan `othersPreventDisplaySleep()` çağrılır; tembel değerlendirme kullanılır.
  - `onConsole` için `CGSessionCopyCurrentDictionary()["kCGSSessionOnConsoleKey"]` okunur.
  - `screenLocked` için `LockManager.isScreenLocked()` kullanılır.
- [ ] **Adım 4: Doğrula ve commit.**
  - Doğrulama: `./test.sh` geçer.
  - Commit mesajı: `fix: idle auto-close respects keep-awake, lock state and fast user switching`

---

### Task 4: Unutulan not penceresi

**Dosyalar:**
- Değişir: `Sources/App/NoteWindow.swift`

**Arayüzler:**
- Üretir: `show(overShutter:onDrop:onCancel:)` içinde, yalnızca `overShutter == true` iken 60 sn hareketsizlik zamanlayıcısı.

- [ ] **Adım 1: Zamanlayıcıyı ekle.**
  - `textDidChange` sayacı sıfırlar.
  - Süre dolunca `dropPressed()` ile aynı yoldan geçilir: yazılan normalize edilir, boşsa `nil`.
  - Pencere kapanınca zamanlayıcı iptal edilir.
- [ ] **Adım 2: Doğrula.**
  - Geçici olarak `KEPENK_NOTE_TIMEOUT` ortam değişkeni süreyi kısaltır (yalnızca `#if DEBUG` değil, ortam değişkeni; varsayılan 60).
  - `Kepenk` deneme kipinde iki parmakla indirilir, 5 sn ile pencerenin kendiliğinden kapandığı görülür.
  - Kullanıcıyla bir kez denenir.
- [ ] **Adım 3: Commit.**
  - Mesaj: `fix: note window over the shutter auto-confirms after 60 s idle`

---

### Task 5: Bekleyen kayıtlar dosyada; paket kimliği ve ayar taşıma

**Dosyalar:**
- Değişir: `Sources/Core/WallpaperPlan.swift` (`PendingWallpapers`)
- Oluşur: `Sources/Core/Migration.swift`, `Tests/MigrationTests.swift`
- Değişir: `Sources/App/LockManager.swift`, `Sources/App/AppDelegate.swift`, `Info.plist`, `Tests/WallpaperPlanTests.swift`, `Tests/main.swift`

**Arayüzler:**
- Üretir:
  ```swift
  struct PendingWallpapers {
      init(fileURL: URL, legacy: KeyValueStore?)   // legacy: eski UserDefaults alanı(ları)
      func load() -> [WallpaperRecord]             // dosya yoksa legacy'deki "pendingWallpapers" verisini taşır
      func save(_ records: [WallpaperRecord])      // boşsa dosyayı siler; atomik yazar
  }
  /// Ayar anahtarlarını eski alandan yenisine bir kez kopyalar. Hedefte olan anahtarın üzerine yazmaz.
  func migrateSettings(from old: KeyValueStore, to new: KeyValueStore, keys: [String], marker: String) -> Bool
  let settingsKeys = ["theme", "lockOnClose", "idleMinutes", "volume", "soundOn", "showClock",
                      "showHandle", "keepAwake", "awakeWhileClosed", "language"]
  ```
  - `KeyValueStore` protokolüne `removeObject(forKey:)` eklenir; `MemoryStore` ve `UserDefaults` uyar.

- [ ] **Adım 1: Testleri yaz.**
  - Geçici dizin: `FileManager.default.temporaryDirectory/kepenk-test-<uuid>`.
  - Testler:
    - `save` → `load` aynı kayıtları döndürür.
    - Boş `save` dosyayı siler.
    - Dosya yokken `legacy`'de `pendingWallpapers` JSON verisi varsa `load` onu döndürür, dosyaya yazar ve legacy anahtarını siler.
    - Bozuk dosya → `[]`, çökme yok.
  - `migrateSettings` testleri:
    - Eski depoda `theme=antrasit`, yenide yok → kopyalanır, `true` döner.
    - İkinci çağrı `false` döner (marker var).
    - Yenide `theme=celik` varsa üzerine yazılmaz.
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: derleme hatası (yeni init ve fonksiyon yok).
- [ ] **Adım 3: Yaz.**
  - Dosya: `~/Library/Application Support/Kepenk/pending.json`.
  - `LockManager` `PendingWallpapers(fileURL:legacy:)` kullanır. `legacy`, önce `UserDefaults.standard`, sonra `UserDefaults(suiteName: "app.kepenk.Kepenk")` sırasıyla bakan küçük bir bileşik depodur.
  - `AppDelegate.applicationDidFinishLaunching` en başta `migrateSettings(from: UserDefaults(suiteName: "app.kepenk.Kepenk")!, to: .standard, keys: settingsKeys, marker: "migratedFromAppKepenk")` çağırır.
  - `Info.plist`: `CFBundleIdentifier` = `io.github.muhammedaep.kepenk`.
- [ ] **Adım 4: Doğrula.**
  - `./test.sh` geçer.
  - Elle (Review Focus 4):
    1. Önce ayarların yedeği alınır: `defaults export app.kepenk.Kepenk <scratchpad>/old.plist`.
    2. Yeni sürüm açılır; `defaults read io.github.muhammedaep.kepenk theme` eski temayı gösterir.
- [ ] **Adım 5: Commit.**
  - Mesaj: `feat: store pending wallpapers in a file; new bundle id with settings migration`

---

### Task 6: Tutamak konumu, tam ekran, ekran değişiminde odak

**Dosyalar:**
- Oluşur: `Sources/Core/HandlePlacement.swift`, `Tests/HandlePlacementTests.swift`
- Değişir: `Sources/App/HandleWindow.swift`, `Sources/App/ShutterController.swift`, `Tests/main.swift`

**Arayüzler:**
- Üretir:
  ```swift
  /// Tutamağın üst kenarının ekran üstünden ne kadar aşağıda olacağı (pt).
  func handleTopOffset(safeAreaTop: Double, menuBarHeight: Double) -> Double   // max(safeAreaTop, menuBarHeight)
  ```

- [ ] **Adım 1: Testleri yaz.**
  ```swift
  expect(handleTopOffset(safeAreaTop: 38, menuBarHeight: 38) == 38, "çentik")
  expect(handleTopOffset(safeAreaTop: 0, menuBarHeight: 25) == 25, "çentiksiz → menü çubuğu altı")
  expect(handleTopOffset(safeAreaTop: 0, menuBarHeight: 0) == 0, "menü çubuğu gizli → en üst")
  ```
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: `cannot find 'handleTopOffset'`.
- [ ] **Adım 3: Yaz ve bağla.**
  - `menuBarHeight = screen.frame.maxY - screen.visibleFrame.maxY`.
  - `HandleWindow.collectionBehavior` değerinden `.fullScreenAuxiliary` çıkarılır, böylece tam ekran Space'lerde görünmez.
  - `ShutterController.rebuildOverlays()` içinde `phase == .closed` ise `settledClosed` içindeki odak kodu ayrı bir `focusOverlay()` fonksiyonuna çıkarılır ve yeniden çağrılır.
- [ ] **Adım 4: Doğrula.**
  - `./test.sh` geçer.
  - Dell'de (çentiksiz) tutamak menü çubuğunun altında görünür; kullanıcıyla bakılır.
  - Kepenk inikken monitör çıkarılıp takılır, bir tuşla kepenk açılır.
- [ ] **Adım 5: Commit.**
  - Mesaj: `fix: handle sits below the menu bar on non-notch screens; refocus after display change`

---

### Task 7: Türkçe ve İngilizce

**Dosyalar:**
- Oluşur: `Sources/Core/Strings.swift`, `Tests/StringsTests.swift`
- Değişir: `Sources/Core/Settings.swift`, bütün `Sources/App/*.swift` içindeki kullanıcıya görünen metinler, `Sources/App/ThemeArt.swift` (tarih), `Sources/App/SettingsWindow.swift` (dil seçimi), `Info.plist`, `Tests/main.swift`

**Arayüzler:**
- Üretir:
  ```swift
  enum Lang: String, CaseIterable { case tr, en }
  enum S: String, CaseIterable { case closeShutter, noteAndClose, settings, quit, keepAwake, checkForUpdates, ... }
  func tr(_ key: S, _ lang: Lang) -> String          // tablo: [S: (tr: String, en: String)]
  func dateLocale(_ lang: Lang) -> Locale              // tr → tr_TR, en → en_US
  // Settings
  var language: Lang  // anahtar "language", varsayılan .tr, bilinmeyen → .tr
  ```
  - App katmanında kısa yardımcı: `func L(_ key: S) -> String` (`Settings` üzerinden geçerli dili okur).

- [ ] **Adım 1: Testleri yaz.**
  ```swift
  for k in S.allCases { expect(!tr(k, .tr).isEmpty && !tr(k, .en).isEmpty, "\(k) iki dilde dolu") }
  expect(tr(.closeShutter, .tr) == "Kepengi İndir" && tr(.closeShutter, .en) == "Lower Shutter", "örnek")
  expect(Settings(store: MemoryStore()).language == .tr, "varsayılan Türkçe")
  let m = MemoryStore(); m.set("fr", forKey: "language")
  expect(Settings(store: m).language == .tr, "bilinmeyen → tr")
  expect(dateLocale(.en).identifier == "en_US" && dateLocale(.tr).identifier == "tr_TR", "tarih yerel ayarı")
  ```
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: derleme hatası.
- [ ] **Adım 3: Tabloyu doldur.**
  - Kapsam: menü, ayarlar, not penceresi, uyarılar, araç ipuçları ve erişilebilirlik etiketleri. `grep` ile bulunan bütün Türkçe sabitler `S` anahtarlarına taşınır.
  - Kalan sabitleri bulmak için: `grep -nE '"[^"]*[çğıöşüÇĞİÖŞÜ][^"]*"' Sources/App/*.swift`. Bu yalnızca yorumlar ve log satırlarını döndürmeli.
- [ ] **Adım 4: Arayüzü bağla.**
  - Ayarlar'a `Dil / Language` açılır menüsü eklenir (Türkçe, English).
  - Dil değişince:
    - Ayarlar penceresi yeniden kurulur.
    - Menü zaten `menuNeedsUpdate` içinde her açılışta kurulur.
    - `controller.applyTheme()` çağrılır (tarih).
    - `UserDefaults.standard.set([lang.rawValue], forKey: "AppleLanguages")` yazılır (Sparkle sonraki açılışta bu dili kullanır).
    - Yanına küçük bir not: "Güncelleme pencereleri yeniden açılışta değişir."
  - `Info.plist`: `CFBundleDevelopmentRegion` = `tr`, `CFBundleLocalizations` = `[tr, en]`.
  - `build.sh`, Sparkle'ın dil seçebilmesi için `Contents/Resources/tr.lproj` ve `en.lproj` boş klasörlerini oluşturur.
- [ ] **Adım 5: Doğrula.**
  - `./test.sh` geçer.
  - `--render-previews` ile `en` dilinde tarih: `defaults write io.github.muhammedaep.kepenk language en` yapılır, önizleme `MONDAY` benzeri İngilizce tarih gösterir.
  - Kepenk inikken dil değiştirmek (Review Focus 5) elle denenir.
- [ ] **Adım 6: Commit.**
  - Mesaj: `feat: Turkish default with English option in settings`

---

### Task 8: Sparkle'ı tedarik et, universal derleme

**Dosyalar:**
- Oluşur: `scripts/fetch-sparkle.sh`
- Değişir: `build.sh`, `.gitignore` (`vendor/`)

**Arayüzler:**
- Üretir:
  - `vendor/Sparkle/Sparkle.framework` ve `vendor/Sparkle/bin/{generate_keys,sign_update,generate_appcast}`.
  - `./build.sh [run] [--universal]`:
    - Her zaman Sparkle'a bağlanır, framework'ü `Contents/Frameworks` içine kopyalar.
    - `--universal` ile arm64 ve x86_64 derlenip `lipo` ile birleştirilir.
    - Geliştirme derlemesi geçici (ad-hoc) imza kullanır.

- [ ] **Adım 1: `fetch-sparkle.sh` yaz.**
  - `https://github.com/sparkle-project/Sparkle/releases/download/2.10.1/Sparkle-2.10.1.tar.xz` indirilir.
  - SHA-256 hesaplanır ve betikteki sabitle karşılaştırılır; uyuşmazsa çıkış kodu 1.
  - İlk indirmede sabit boşsa betik değeri yazdırıp durur. Uygulayan değeri betiğe koyar ve `Ruling` olarak ledger'a yazar. Bu "ilk kullanımda güven" yaklaşımıdır, çünkü Sparkle SHA yayınlamıyor.
  - Arşivin içindeki `Sparkle.framework` için `codesign -dv` ile imza ve ekip bilgisi kaydedilir.
- [ ] **Adım 2: Çalıştır.**
  - Komut: `scripts/fetch-sparkle.sh && ls vendor/Sparkle`
  - Beklenen: `Sparkle.framework` ve `bin`.
- [ ] **Adım 3: `build.sh`.**
  - Derleme bayrakları: `-F vendor/Sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks`.
  - Framework `cp -R` ile kopyalanır; sembolik bağlar korunur (`ditto` tercih edilir).
  - `--universal` için:
    - Hedefler `arm64-apple-macos13.0` ve `x86_64-apple-macos13.0` ayrı ayrı derlenir.
    - Sonuçlar `lipo -create` ile birleştirilir.
- [ ] **Adım 4: Doğrula.**
  - Komut: `./build.sh --universal && lipo -info build/Kepenk.app/Contents/MacOS/Kepenk && otool -l build/Kepenk.app/Contents/MacOS/Kepenk | grep -A2 LC_RPATH`
  - Beklenen: `x86_64 arm64` ve `@executable_path/../Frameworks`.
  - Uygulama açılır: `open build/Kepenk.app` ardından `pgrep -x Kepenk`.
- [ ] **Adım 5: Commit.**
  - Mesaj: `build: vendor Sparkle 2.10.1 (pinned SHA-256) and universal builds`

---

### Task 9: Güncelleyici

**Dosyalar:**
- Oluşur: `Sources/Core/UpdateGate.swift`, `Tests/UpdateGateTests.swift`, `Sources/App/Updater.swift`
- Değişir: `Sources/App/AppDelegate.swift`, `Sources/App/SettingsWindow.swift`, `Info.plist`, `Tests/main.swift`

**Arayüzler:**
- Üretir:
  ```swift
  /// Güncelleme penceresi gösterilebilir ya da kurulum yapılabilir mi?
  func updatesAllowed(phase: ShutterPhase, screenLocked: Bool, screenSaverRunning: Bool) -> Bool
  final class Updater {   // App
      init(isAllowed: @escaping () -> Bool)
      var automaticallyChecks: Bool { get set }
      var automaticallyDownloads: Bool { get set }
      func checkNow()
      func allowedStateChanged()   // kepenk açılınca ya da kilit açılınca: ertelenmiş gösterim/kurulumu serbest bırak
  }
  ```

- [ ] **Adım 1: Test.**
  ```swift
  expect(updatesAllowed(phase: .open, screenLocked: false, screenSaverRunning: false), "serbest")
  expect(!updatesAllowed(phase: .closed, screenLocked: false, screenSaverRunning: false), "kepenk inik")
  expect(!updatesAllowed(phase: .falling, screenLocked: false, screenSaverRunning: false), "hareket halinde")
  expect(!updatesAllowed(phase: .open, screenLocked: true, screenSaverRunning: false), "kilitli")
  expect(!updatesAllowed(phase: .open, screenLocked: false, screenSaverRunning: true), "ekran koruyucu")
  ```
- [ ] **Adım 2: Çalıştır.**
  - Komut: `./test.sh`
  - Beklenen: hata (`updatesAllowed` yok).
- [ ] **Adım 3: Yaz.** Sonra `./test.sh` ile `0 hata` görülür.
- [ ] **Adım 4: `Updater` yaz.**
  - Önce `vendor/Sparkle/Sparkle.framework/Headers` içinde şu üç başlık okunur: `SPUUpdaterDelegate.h`, `SPUStandardUserDriverDelegate.h`, `SPUUpdater.h`.
  - `SPUStandardUpdaterController` kullanılır.
  - Erteleme şu üç yöntemle yapılır:
    - `updater(_:mayPerform:)`: zamanlanmış denetim izin yoksa reddedilir, kullanıcının başlattığı denetim her zaman serbesttir.
    - `standardUserDriverShouldHandleShowingScheduledUpdate(_:andInImmediateFocus:)` ile birlikte `supportsGentleScheduledUpdateReminders = true`: izin yokken gösterilmez, `allowedStateChanged()` ile gösterilir.
    - `updater(_:shouldPostponeRelaunchForUpdate:untilInvokingBlock:)`: izin yoksa blok saklanır, izin gelince çağrılır.
  - Ekran koruyucu algısı: `com.apple.screensaver.didstart` ve `com.apple.screensaver.didstop` dağıtık bildirimleriyle bir bayrak tutulur.
  - Başlık dosyalarındaki imzalar bu plandan farklıysa başlık esas alınır ve ledger'a `Ruling` yazılır.
- [ ] **Adım 5: Arayüz.**
  - Ayarlar'a spec'teki "Güncellemeler" bölümü eklenir: iki onay kutusu, `Sürüm X.Y.Z (N)` etiketi ve "Şimdi Kontrol Et" düğmesi.
  - Menüde "Ayarlar…" altına "Güncellemeleri Denetle…" eklenir.
  - Metinler Task 7 tablosuna eklenir.
- [ ] **Adım 6: Info.plist.**
  - `SUFeedURL`, `SUScheduledCheckInterval` = 86400, `SUEnableAutomaticChecks` = true, `SUAutomaticallyUpdate` = true.
  - `SUPublicEDKey` = `KEPENK_SPARKLE_PUBLIC_KEY` (yer tutucu; Task 11'de kullanıcı adımından sonra doldurulur).
- [ ] **Adım 7: Doğrula.**
  - `./test.sh` geçer.
  - Uygulama açılır, "Şimdi Kontrol Et" denenir. Henüz appcast yok, Sparkle'ın "denetlenemedi" hatası beklenir; çökme olmamalı.
- [ ] **Adım 8: Commit.**
  - Mesaj: `feat: Sparkle updater with settings section, menu item and shutter-aware deferral`

---

### Task 10: İkon

**Dosyalar:**
- Değişir: `Sources/App/main.swift` (`--render-icon <dir>`), `Sources/App/ThemeArt.swift` (`static func appIcon(pixels: Int) -> CGImage`), `build.sh`, `Info.plist` (`CFBundleIconFile` = `AppIcon`)
- Oluşur: `Resources/AppIcon.icns` (commitlenir)

- [ ] **Adım 1: Çizimi yaz.**
  - `appIcon`: macOS yuvarlatılmış kare biçiminde, Krem temasında, kutulu, lamelli ve yaklaşık %60'ı inik bir kepenk.
  - Mevcut `slatTexture`, `boxImage` ve `barImage` kullanılır.
- [ ] **Adım 2: Önizlemeyi kullanıcıya göster (DUR).**
  - 1024 px PNG çizilir. Kullanıcıya hem dosya yolu verilir hem de dosya gönderilir.
  - Kullanıcı onaylayana ya da düzeltme isteyene kadar bu görevde kalınır.
- [ ] **Adım 3: `.icns` üret.**
  - `iconutil -c icns` ile 16, 32, 128, 256 ve 512 boyutları (@1x ve @2x) üretilir.
  - `build.sh` `Resources/AppIcon.icns` dosyasını uygulamanın içine kopyalar.
- [ ] **Adım 4: Doğrula.**
  - Komut: `./build.sh && sips -g pixelWidth build/Kepenk.app/Contents/Resources/AppIcon.icns`
  - Finder'da ikon görünür.
- [ ] **Adım 5: Commit.**
  - Mesaj: `feat: app icon`

---

### Task 11: Yayın betiği, DMG, depo belgeleri

**Dosyalar:**
- Oluşur: `release.sh`, `scripts/make-dmg.sh`, `CHANGELOG.md`, `LICENSE` (MIT, `Copyright (c) 2026 Muhammed Celebi`)
- Değişir: `README.md` (Türkçe ana metin ve İngilizce bölüm; bölümler spec'te), `Info.plist` (`NSHumanReadableCopyright`, `LSApplicationCategoryType` = `public.app-category.utilities`)

**Arayüzler:**
- Üretir:
  - `./release.sh X.Y.Z [--local]`:
    - `--local`: imzalı DMG'yi üretir, sonra durur. Apple onayı yok, GitHub yok, commit yok.
    - `--local` olmadan: spec'teki 11 adımın tamamı.

- [ ] **Adım 1: `release.sh` yaz.** Spec'teki "Yayın akışı" bölümünün 1–11. adımları sırasıyla uygulanır. Ön kontroller:
  - `git status --porcelain` boş olmalı ve dal `main` olmalı (`--local` için dal şartı yok).
  - Sürüm `^[0-9]+\.[0-9]+\.[0-9]+$` biçiminde olmalı ve son `v*` etiketinden büyük olmalı.
  - `./test.sh` geçmeli.
  - `xcrun notarytool history --keychain-profile kepenk-notary` başarılı olmalı.
  - `vendor/Sparkle/bin/generate_keys -p` bir açık anahtar yazdırmalı ve bu anahtar `Info.plist` içindeki `SUPublicEDKey` ile aynı olmalı.
  - `CHANGELOG.md` dosyasında `## X.Y.Z` başlığı bulunmalı.
  - Betik hiçbir gizli bilgiyi yazdırmaz. `set -euo pipefail` kullanır. Herhangi bir hata, GitHub'a hiçbir şey gitmeden çıkış demektir.
- [ ] **Adım 2: `make-dmg.sh`.**
  - `hdiutil create -volname Kepenk -srcfolder <staging> -format UDZO`.
  - Staging klasöründe `Kepenk.app` ve `Applications` kısayolu bulunur.
- [ ] **Adım 3: Yerel prova.**
  - Komut: `./release.sh 1.0.0 --local`
  - Beklenen:
    - `codesign --verify --deep --strict build/release/Kepenk.app` başarılı.
    - `codesign -dv` çıktısında `flags=0x10000(runtime)` ve `TeamIdentifier=9M92QSDC7M` var.
    - DMG oluşmuş.
- [ ] **Adım 4: Belgeler.**
  - `CHANGELOG.md`: `## 1.0.0` başlığı altında özellik listesi.
  - `LICENSE` dosyası.
  - README güncellenir.
  - Kişisel bilgi taraması: `grep -rnE "/Users/|<monitör modeli>|[0-9A-F]{8}-[0-9A-F]{4}-" docs README.md` → bulunanlar temizlenir.
- [ ] **Adım 5: Commit.**
  - Mesaj: `build: release script, DMG, changelog, license`

---

### Task 12: Tek seferlik kurulum ve ilk yayın (her adımda kullanıcı onayı)

- [ ] **Adım 1 (DUR, kullanıcı):** Kullanıcıdan şu iki komutu `!` önekiyle kendisinin çalıştırması istenir:
  - `xcrun notarytool store-credentials kepenk-notary`
  - `vendor/Sparkle/bin/generate_keys`
  - Ardından `generate_keys -p` çıktısı (açık anahtar) `Info.plist` dosyasındaki `SUPublicEDKey` alanına yazılır.
  - Kullanıcıya yedeğin `generate_keys -x <dosya>` ile alınıp parola yöneticisine konması hatırlatılır.
- [ ] **Adım 2: Son kontroller.**
  - Final whole-branch review.
  - `./release.sh 1.0.0 --local` yeniden çalıştırılır.
  - Kullanıcıya imzalı DMG'yi açıp denemesi için verilir.
- [ ] **Adım 3 (DUR, onay):** `release-1.0` dalı main'e birleştirilir.
- [ ] **Adım 4 (DUR, onay): Kamuya açık geçmiş.**
  - Yerelde `archive/pre-public` etiketiyle eski geçmiş korunur. Bu etiket asla push edilmez.
  - `main`, temizlenmiş ağaçtan tek bir yeni kök commit'e indirilir.
  - Ruling: geçmişi yeniden yazmak yerine tek başlangıç commit'i seçildi, çünkü daha az hataya açık.
- [ ] **Adım 5 (DUR, onay):** `gh repo create muhammedaep/kepenk --public --source . --push`.
- [ ] **Adım 6 (DUR, onay):** `./release.sh 1.0.0`. Betik taslak release'i yükler, sonra `y` onayını sorar.
- [ ] **Adım 7: Doğrula.**
  - `curl -sL https://github.com/muhammedaep/kepenk/releases/latest/download/appcast.xml | grep -c "1.0.0"` → `1` ya da daha fazla.
  - İndirilen DMG başka bir kullanıcı hesabında ya da Mac'te Gatekeeper uyarısız açılır: `spctl -a -t open --context context:primary-signature Kepenk-1.0.0.dmg` → `accepted`.
