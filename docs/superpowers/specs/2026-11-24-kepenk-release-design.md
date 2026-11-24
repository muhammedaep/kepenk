# Kepenk — İmzalı yayın ve otomatik güncelleme tasarımı

Tarih: 2026-11-24
Durum: Onay bekliyor (bağımsız okuyucu kontrolünden geçti; dil ve denetim düzeltmeleri eklendi)

## Amaç ve neden

Kullanıcı Kepenk'i başkalarının indirip uyarısız açabileceği, **imzalı ve Apple onaylı (notarize)** bir uygulama olarak yayınlamak istiyor. Yeni sürümler çıktığında kullanıcılar uygulamayı **Ayarlar'dan güncelleyebilmeli** ve **otomatik güncelleme** de olmalı. Proje **açık kaynak** olacak ve sürümler **GitHub Releases** üzerinden dağıtılacak.

## Hedefler

1. Uygulama Developer ID ile imzalanmış, Apple'dan onay almış (notarize) ve onay iliştirilmiş (stapled) olmalı. İndiren biri Gatekeeper uyarısı görmeden açabilmeli.
2. Universal binary: Apple Silicon ve Intel.
3. Dağıtım DMG ile yapılmalı (Kepenk.app + Applications kısayolu).
4. Sparkle 2 ile otomatik güncelleme. Ayarlar'da güncelleme bölümü, menüde "Güncellemeleri Denetle…".
5. Herkese açık GitHub deposu (`github.com/muhammedaep/kepenk`) ve lisans.
6. **Tek komutla sürüm yayınlama:** `./release.sh 1.0.1` derler, imzalar, onaya gönderir, DMG üretir, güncelleme listesini (appcast) imzalar ve GitHub Release oluşturur.
7. Uygulama ikonu.
8. Türkçe ana dil, Ayarlar'dan seçilebilen İngilizce.
9. Başka Mac'lerde sorun çıkaracak bulguların (2026-11-24 dağıtım denetimi) yayından önce düzeltilmesi.

## Hedef dışı

- App Store. Gizli kilit işlevi (`SACLockScreenImmediate`) ve duvar kâğıdı değişikliği sandbox ile uyumsuz.
- Homebrew cask. İstenirse sonra eklenebilir.
- Delta (fark) güncellemeleri. Uygulama küçük; tam DMG yeterli.
- CI üzerinden otomatik yayın. Yayın kullanıcının makinesinden yapılır, çünkü imza sertifikası ve anahtarlar orada.

## Asla olmaması gerekenler

- **İmzasız ya da doğrulanmamış bir güncellemenin kurulması.** Her güncelleme Sparkle EdDSA imzasıyla doğrulanmalı; Sparkle ayrıca Developer ID ekip kimliğinin eşleştiğini kontrol eder.
- **Gizli bilgilerin depoya girmesi.** EdDSA özel anahtarı, Apple kimlik bilgileri ve uygulamaya özel parolalar depoda, commit geçmişinde ya da betik çıktılarında asla yer almamalı.
- **Kişisel bilgilerin açık depoya sızması.** Mevcut `docs/superpowers/` belgeleri yerel dosya yolları (`/Users/<ad>/...`) ve makine ayrıntıları içeriyor.
- **Yarım kalmış bir yayın.** Onay alınamazsa ya da bir adım hata verirse GitHub Release oluşturulmamalı ve appcast yayınlanmamalı. Kullanıcılara bozuk bir güncelleme gitmemeli.
- **Mevcut kullanıcının ayarlarını ve bekleyen duvar kâğıdı kayıtlarını kaybetmek.** Paket kimliği değişirse, eski kimlikteki ayarlar ve özellikle `pendingWallpapers` kaydı yeni kimliğe taşınmalı.

## Kısıtlar

- Makine: macOS 27, Xcode yok, Command Line Tools var. `swiftc`, `notarytool`, `stapler`, `hdiutil`, `codesign` mevcut (doğrulandı).
- İmza: Anahtar zincirinde `Developer ID Application: MUHAMMED CELEBI (9M92QSDC7M)` var (doğrulandı).
- GitHub: `gh` CLI `muhammedaep` hesabıyla bağlı, `repo` ve `workflow` yetkileri var (doğrulandı).
- Sparkle 2.10.1 (2026-10-25 yayınlandı). SwiftPM/Xcode olmadan kullanılacak: resmi `Sparkle-2.10.1.tar.xz` indirilir, SHA-256 değeri betikte sabitlenir, `Sparkle.framework` derlemeye bağlanıp `Contents/Frameworks` içine gömülür. Sparkle'ın `generate_keys`, `sign_update` ve `generate_appcast` araçları da bu arşivden gelir.
- Minimum macOS 13 (değişmiyor).
- Apple onay kimlik bilgisi: kullanıcı bir kez `xcrun notarytool store-credentials kepenk-notary` komutunu **kendisi** çalıştırır (Apple ID + uygulamaya özel parola, ya da App Store Connect API anahtarı). Claude parolayı hiç görmez.
- Sparkle EdDSA anahtarı: kullanıcı bir kez `generate_keys` çalıştırır. Özel anahtar anahtar zincirinde durur, açık anahtar `Info.plist` içindeki `SUPublicEDKey` alanına girer. Kullanıcı yedeğini (`generate_keys -x`) güvenli bir yerde saklamalı.

## Yaklaşımlar (güncelleme mekanizması)

| | Yaklaşım | Artısı | Eksisi |
|---|---|---|---|
| **A ✅** | **Sparkle 2** | Standart, EdDSA ve ekip kimliği doğrulaması, indirme, değiştirme ve yeniden başlatmayı çözüyor, Türkçe arayüzü var | İlk dış bağımlılık (~3 MB); Xcode'suz elle gömme; anahtar yedeği gerekiyor |
| B | Kendi güncelleyicimiz | Bağımlılık yok, arayüz tamamen bizim | Güvenlik açısından hassas kodu sıfırdan yazmak gerekir: yarım indirme, /Applications izinleri, geri alma |
| ~~C~~ | Sadece "yeni sürüm var" bildirimi | En basiti | Otomatik güncelleme isteğini karşılamıyor |

**Seçilen: A.** Güncelleyici, hata yaparsa bütün kullanıcıların makinesine kod yükleyen parça; denenmiş ve imza doğrulamalı bir çözüm gerekli.

**Dağıtım yeri:** GitHub Releases (kullanıcı seçti). B (kendi web sitesi) ve C (Vercel/S3) daha fazla barındırma işi getirdiği için seçilmedi.

## Kararlaştırılanlar

### 1. Güncelleme deneyimi

- **Ayarlar penceresine yeni bölüm, "Güncellemeler":**
  ```
  Güncellemeler   [✓] Güncellemeleri otomatik denetle
                  [✓] Güncellemeleri otomatik indir ve kur
                  Sürüm 1.0.0      [ Şimdi Kontrol Et ]
  ```
- **Menü çubuğu:** "Ayarlar…" öğesinin altına "Güncellemeleri Denetle…" eklenir.
- **Sparkle arayüzünün dili:** Sparkle, uygulamanın bildirdiği yerelleştirmelerden birini gösterir. `CFBundleDevelopmentRegion = tr`, `CFBundleLocalizations = [tr, en]`. Uygulama, seçilen dili kendi `AppleLanguages` değerine yazar; Sparkle bir sonraki açılışta bu dili kullanır (bkz. bölüm 6).
- "Şimdi Kontrol Et" düğmesi ve menü öğesi Sparkle'ın standart güncelleme penceresini açar (sürüm notları, "Şimdi Kur" / "Sonra").
- **Otomatik denetim:** Sparkle günde bir kez denetler (`SUScheduledCheckInterval` = 86400).
- **Otomatik indir ve kur:** Güncelleme arka planda indirilir, uygulama bir sonraki çıkışta ya da yeniden başlatmada kurulur (Sparkle'ın `automaticallyDownloadsUpdates` davranışı).
- **İlk açılışta izin:** Sparkle'ın "Güncellemeler otomatik denetlensin mi?" sorusu gösterilmez. Ayarlar varsayılan olarak açık başlar; kullanıcı Ayarlar'dan kapatabilir.
- **Kepenk inikken, ekran kilitliyken (kilidi kim yapmış olursa olsun) ya da sistem ekran koruyucusu çalışırken güncelleme penceresi açılmaz.** Sparkle'ın kullanıcıya pencere gösterme isteği, kepenk açılana kadar bekletilir. Ekran koruyucunun üstünde güncelleme penceresi belirmemeli.
- **Kilitliyken kurulum yapılmaz.** Kurulum sırasında uygulama yeniden başlar; kepenk inikken ya da kilitliyken yeniden başlamak, duvar kâğıdı geri yükleme akışını bozabilir. Kurulum yalnızca kepenk açıkken yapılır.

### 2. Yayın akışı (`release.sh <sürüm>`)

Her adım bir öncekinin başarısına bağlı; herhangi biri hata verirse betik durur ve GitHub'a hiçbir şey gönderilmez.

1. **Ön kontroller:** Çalışma ağacı temiz, `main` dalında, sürüm biçimi `X.Y.Z` ve öncekinden büyük, `./test.sh` geçiyor, `kepenk-notary` profili ve EdDSA anahtarı mevcut.
2. **Info.plist sürümü:** `CFBundleShortVersionString = X.Y.Z`, `CFBundleVersion` = önceki + 1. "Önceki sürüm", en son `vX.Y.Z` git etiketinden okunur.
3. **Universal derleme:** `arm64` ve `x86_64` ayrı derlenir (macOS 27 Command Line Tools'un `x86_64` derleyebildiği ilk iş olarak doğrulanır), `lipo` ile birleştirilir. Sparkle framework'üne bağlanır, rpath `@executable_path/../Frameworks`.
4. **İmzalama:** Hardened runtime (`--options runtime`), güvenli zaman damgası (`--timestamp`). İçeriden dışarıya doğru: önce Sparkle'ın iç parçaları (XPC servisleri, Autoupdate, Updater.app), sonra Sparkle.framework, en son Kepenk.app. `--deep` kullanılmaz.
5. **DMG:** Kepenk.app ve `/Applications` kısayolu içerir. DMG de imzalanır.
6. **Apple onayı:** `notarytool submit --keychain-profile kepenk-notary --wait`. Onay gelmezse betik, Apple'ın ret günlüğünü (`notarytool log`) gösterip durur.
7. **Onayı iliştirme:** `stapler staple` DMG'ye uygulanır. `spctl -a -t open --context context:primary-signature` ile doğrulanır.
8. **Appcast:** Sparkle `generate_appcast`, DMG'yi EdDSA ile imzalayıp `appcast.xml` üretir. İndirme adresi GitHub Release asset adresidir. Sürüm notları `CHANGELOG.md` içindeki ilgili bölümden alınır.
9. **Commit ve etiket (yerel):** Info.plist ve CHANGELOG değişiklikleri commitlenir, `vX.Y.Z` etiketi atılır.
10. **Taslak release:** `gh release create vX.Y.Z --draft` ile DMG ve appcast.xml taslak olarak yüklenir. Taslaklar `releases/latest` adresinden sunulmadığı için kullanıcılar henüz görmez.
11. **Push ve yayın:** Betik özet gösterip `y` onayı ister. Ardından commit ve etiket push edilir, sonra taslak yayınlanır (`gh release edit --draft=false`). Push başarısız olursa taslak yayınlanmaz.

**Appcast adresi (`SUFeedURL`):** `https://github.com/muhammedaep/kepenk/releases/latest/download/appcast.xml`. Her yayında appcast release asset'i olarak yüklenir, böylece depoya ayrıca commitlemek gerekmez.

### 3. Paket kimliği

Kullanıcıya ait bir adla `io.github.muhammedaep.kepenk` olur. İlk açılışta eski `app.kepenk.Kepenk` alanındaki bütün Kepenk ayar anahtarları ve `pendingWallpapers` yeni alana bir kez taşınır. Taşımanın yapıldığı işaretlenir.

- Eski sürüm yalnızca kullanıcının kendi makinesinde kurulu (hiç yayınlanmadı). Bu yüzden taşıma basit tutulur ve o makinede elle denenir.
- "Girişte başlat" UserDefaults'ta değil, `SMAppService` kaydında duruyor ve başka bir paket kimliğine taşınamıyor. **Taşınmaz.** Kullanıcı yeni sürümde Ayarlar'dan bir kez tekrar işaretler. `duvar kâğıdı yedekleri` `~/Library/Application Support/Kepenk` altında durduğu ve bu yol paket kimliğinden bağımsız olduğu için etkilenmez.

### 4. Açık kaynak deposu

- Herkese açık `github.com/muhammedaep/kepenk`.
- `LICENSE`: MIT.
- `README.md`: Türkçe ana metin, kısa İngilizce özet. Bölümler: indirme linki (son sürüm), ekran görüntüsü, özellikler, kilit ve duvar kâğıdı davranışının açıklaması, derleme, katkı.
- `CHANGELOG.md`: sürüm notları (yayın betiği buradan okur).
- **`docs/superpowers/` belgeleri ilk push'tan önce temizlenir:** Mutlak yerel yollar (`/Users/<ad>/...`) ve donanım ayrıntıları çıkarılır. Commit geçmişi de buna dahil: ilk push, kişisel bilgi içeren eski commit'leri taşımamalı.
- Depo oluşturma, ilk push ve ilk yayın gibi dışa dönük her adımdan önce kullanıcıdan ayrıca onay alınır.

### 5. İkon

Kepengin kendisinden üretilir: krem rengi, kutulu, lamelli, kısmen inmiş bir kepenk; kenarları yuvarlatılmış macOS ikon biçiminde. Mevcut `ThemeArt` çizim kodu kullanılarak `.icns` üretilir (`iconutil`). Kullanıcıya önizleme gösterilip onayı alınır.

### 6. Dil

- **Türkçe ana dildir:** sistem dili ne olursa olsun ilk açılışta Türkçe.
- **İngilizce seçeneği:** Ayarlar'a "Dil: Türkçe / English" seçimi eklenir (ayar anahtarı `language`, değerler `tr`/`en`, bilinmeyen değer → `tr`).
- **Dil değişince hemen değişenler:** menü, ayarlar penceresi, not penceresi, uyarılar ve kepenk üzerindeki tarih (`tr_TR` / `en_US` yerel ayarı, büyük harf dönüşümü de seçilen dile göre).
- **Sparkle'ın kendi pencereleri** bir sonraki açılışta değişir; Ayarlar'da bu küçük bir notla söylenir.
- **Metinlerin yeri:** Tüm arayüz metinleri tek bir Core tablosunda (anahtar → tr, en) tutulur. Test, her anahtarın iki dilde de dolu olduğunu doğrular.
- **README:** Türkçe ana metin, İngilizce bölüm.

### 7. Dağıtım öncesi düzeltmeler (denetim bulguları)

Yayından önce yapılır, her biri testle (Core'da test edilebilenler) ya da elle doğrulamayla:

1. **Ses motoru yalnızca çalarken açık:** Ses motoru sürekli çalışınca `coreaudiod` uykuyu engelleyen bir assertion tutuyor. Mac hiç uyumuyor; bu doğrulandı. Düzeltme:
   - Motor ilk seste başlar, son sesten birkaç saniye sonra durur.
   - Ses aygıtı değişince (`AVAudioEngineConfigurationChange`) yeniden kurulur.
   - Çalmadan önce motorun çalıştığı kontrol edilir; ilk sesteki ~1 sn gecikme ölçülüp kabul edilebilir tutulur.
   - Bu düzeltme, ses aygıtı değişince oluşabilecek çökmeyi de giderir.
2. **Kilit doğrulaması tek bakış değil:** Kilit ~5 sn boyunca yoklanır. Kilit geç gelse bile kilit açılınca kepenk kalkar, yanlış "kilitleyemedi" uyarısı çıkmaz.
3. **Bekleme sırasında kepenk açılırsa kilit iptal edilir:** Kilit öncesi beklemede kepenk açılırsa kilit yapılmaz ve duvar kâğıtları geri yüklenir.
4. **Uyanık Tut, Caffeine gibi:** Mod açıkken "boşta kalınca indir" çalışmaz. "Kepenk inikken Mac uyumasın" pil ve adaptör ayrımı yapmaz; Caffeine'de de böyle (kullanıcı kararı).
5. **Unutulan not penceresi:** İki parmakla indirmeden sonra not penceresi 60 sn hiç girdi almazsa, o ana kadar yazılanla (boşsa notsuz) kapanır ve Mac kilitlenir.
6. **Bekleyen duvar kâğıdı kayıtları paket kimliğinden bağımsız:** Kayıtlar `UserDefaults` yerine `~/Library/Application Support/Kepenk/pending.json` dosyasında tutulur. Eski `pendingWallpapers` değeri bir kez taşınır.
7. **Tutamak menü çubuğunu kapatmaz:** Çentiksiz ekranlarda tutamak menü çubuğunun hemen altına konur. Tam ekran uygulamalarda gizlenir.
8. **Kepenk inikken ekran değişirse** tuşla açma yeniden çalışır.
9. **Kullanıcı değiştirme ya da kilitli ekran:** Boşta indirme, ekran kilitliyken ve oturum konsolda değilken (hızlı kullanıcı değiştirme) çalışmaz.

Sonraya bırakılanlar (yayını engellemez):
- Dönen ya da karışık duvar kâğıtları ve Aerial.
- Dosya izni sorusu.
- Bellek kullanımı.
- Aynı UUID'li monitörler.
- Fare tekerleği hassasiyeti.
- Erişilebilirlik.
- Girişte başlat translocation uyarısı.

## Benim verdiğim kararlar (kullanıcı onaylamadı, itiraz edebilir)

- Lisans MIT.
- Depo adı `kepenk`.
- Paket kimliği `io.github.muhammedaep.kepenk`, eski ayarlar taşınacak.
- İlk açık sürüm **1.0.0**. Önceki "v2", iç geliştirme adıydı.
- Dağıtım biçimi DMG; Sparkle güncellemeleri de aynı DMG'yi kullanır.
- Otomatik denetim ve otomatik indirme varsayılan olarak açık; Sparkle'ın ilk açılış sorusu gösterilmez.
- Kepenk inikken, ekran kilitliyken ya da sistem ekran koruyucusu çalışırken güncelleme penceresi ve kurulum ertelenir.
- "Girişte başlat" yeni paket kimliğine taşınmaz; tek etkilenen kullanıcı yeniden işaretler.
- Yayın önce taslak olarak yüklenir, push başarılı olduktan sonra yayınlanır.
- Dil seçimi uygulama içi; Sparkle penceresinin dili yeniden açılışta değişir.
- Bekleyen duvar kâğıdı kayıtları UserDefaults'tan dosyaya taşınır.
- Unutulan not penceresi 60 sn sonra kendiliğinden kapanıp kilitler.
- Appcast, GitHub Release asset'i olarak barındırılır.
- Sürüm notları `CHANGELOG.md` dosyasından alınır.
- `docs/superpowers/` belgeleri depoda kalır ama kişisel bilgilerden arındırılır.
- Commit geçmişinin nasıl temizleneceğini uygulayan seçer (bkz. "Uygulayana bırakılanlar").

## Uygulayana bırakılanlar

- Sparkle'ın çekirdek API'sinin (`SPUUpdater` + özel `SPUUserDriver` ya da `SPUStandardUpdaterController` + delegate ile erteleme) nasıl bağlanacağı. Şart: kepenk inikken ya da kilitliyken pencere ve kurulum ertelenmeli.
- DMG'nin görsel düzeni (arka plan, ikon konumları).
- `release.sh` betiğinin iç yapısı ve yardımcı betiklere bölünmesi.
- Commit geçmişindeki kişisel bilgilerin temizlenme yöntemi: tek bir yeni başlangıç commit'i ya da geçmişi yeniden yazmak. Şart: açık depoya giden geçmişte mutlak yerel yollar olmamalı.
- İkonun ayrıntılı çizimi (önizleme kullanıcı onayına sunulur).

## Kullanıcının bir kez yapacakları

1. `xcrun notarytool store-credentials kepenk-notary` komutunu çalıştırıp Apple ID ve uygulamaya özel parolayı girmek. Parola appleid.apple.com adresinden oluşturulur.
2. `generate_keys` ile Sparkle anahtarını üretmek ve `generate_keys -x kepenk-sparkle-key.txt` ile yedeğini güvenli bir yere (örneğin parola yöneticisine) koymak.
3. Depo oluşturma, ilk push ve ilk yayın adımlarını onaylamak.
