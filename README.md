# Kepenk

macOS için dükkân kepengi şeklinde bir ekran koruyucu ve kilit. Kepenk ayrı lamellerden oluşur, ağırlığı vardır, kutusuyla birlikte gelir. İndiğinde Mac'i kilitler ve kilit ekranında da görünür. Caffeine gibi Mac'i uyanık da tutar.

*English summary below.*

## İndir

**[Son sürümü indir](https://github.com/muhammedaep/kepenk/releases/latest)**: `Kepenk-X.Y.Z.dmg` dosyasını aç, Kepenk'i `Applications` klasörüne sürükle.

- macOS 13 veya üstü gerekir; Apple Silicon ve Intel desteklenir.
- Uygulama imzalı ve Apple onaylıdır.
- Güncellemeler kendiliğinden gelir. Ayarlar'dan kapatabilir ya da "Şimdi Kontrol Et" diyebilirsin.

## Kullanım

- **İndirmek:**
  - Ekranın üst ortasındaki küçük metal tutamağı tut ve aşağı çek. Tutamak çentikli Mac'lerde çentiğin, diğerlerinde menü çubuğunun hemen altındadır.
  - Çekişin ilk birkaç santimi kutuyu getirir, devamı kepengi çıkarır. Kepenk elini yaylı biçimde takip eder.
  - Yeterince aşağıda bırakırsan ya da hızlı savurursan kendi ağırlığıyla düşer, yere çarpıp sarsılır.
- **Not yazarak indirmek:**
  - Tutamağı trackpad'de iki parmakla aşağı çek. Kepenk iner, üstünde not penceresi açılır.
  - Yazıp "Yapıştır" (⌘↩) dersen not kepenge bantlanır, sonra Mac kilitlenir.
  - İptal edersen ya da 60 saniye bir şey yazmazsan kepenk o anki haliyle kalır ve Mac kilitlenir.
- **Uyanık Tut (Caffeine gibi):**
  - Menü çubuğundaki garaj kapısı ikonuna sol tıkla. Mac uyumaz, ekran kararmaz; ikonda şimşek rozeti çıkar.
  - Kepenk inikken ve Mac kilitliyken de indirme, derleme ve render sürer.
  - Laptop kapağı kapanırsa, harici ekran yoksa macOS yine uyur.
- **Grafiti:**
  - Menüden "Grafiti Düzenle…"yi seç. Kepenk imlecin olduğu ekranda iner, Mac kilitlenmez.
  - "+ Ekle" ile PNG (ya da JPEG, HEIC) seç ya da Finder'dan kepengin üstüne sürükle. Birden çok grafitiyle kolaj kurabilirsin.
  - Sürükleyerek taşı, köşeden büyüt (⌥ basılıysa merkezden büyür), ⌘ ile köşeden ya da trackpad'de iki parmakla döndür. ⌘Z geri alır, Delete siler.
  - "Bitti" kaydeder. Grafiti lamellere boyanmış gibi oturur, kepenk inerken lamellerle bölünür ve kilit ekranında da görünür.
  - Saydam PNG'ler en iyi sonucu verir. Dosyalar `~/Library/Application Support/Kepenk/Graffiti/` içine kopyalanır.
- **Menüden:** İkona sağ tıkla ya da ⌥ ile tıkla. Menüde şunlar var:
  - Uyanık Tut
  - Kepengi İndir
  - Not Bırak ve İndir…
  - Grafiti Düzenle…
  - Ayarlar… (⌘,)
  - Güncellemeleri Denetle…
  - Yenilikler… (güncellemeden sonraki ilk açılışta da bir kez kendiliğinden açılır)
- **Kilit:** "Kepenk inince Mac'i kilitle" açıksa kepenk oturunca Mac kilitlenir ve kilit ekranında kepenk görünür. Touch ID ya da şifreyle açınca kepenk kendiliğinden kalkar.
- **Açmak (kilit kapalıysa):** Kepengi yukarı çek, çift tıkla ya da bir tuşa bas.
- **Ekran koruyucu:** Ayarlanan süre boyunca hiç girdi olmazsa kepenk kendiliğinden iner. Uyanık Tut açıkken, video oynarken ya da görüşme sırasında inmez.

## Ayarlar

- **Görünüm:** Krem, Çelik ya da Antrasit. Yalnızca kepengin rengi değişir.
- **Dil:** Türkçe ya da English.
- **Kepenk inince Mac'i kilitle:** Varsayılan olarak açık.
- **Uyanık Tut:** Menü çubuğu ikonuna sol tıklamakla aynı.
- **Kepenk inikken Mac uyumasın:** Varsayılan olarak açık.
- **Boşta kalınca indir:** Kapalı, 1, 2, 5, 10, 15 ya da 30 dakika.
- **Ses seviyesi**, **tutamak**, **girişte başlat**.
- **Grafiti:** "Düzenle…", "Tümünü Sil" ve "Grafitileri göster".
- **Güncellemeler:** Otomatik denetle, otomatik indir ve kur, "Şimdi Kontrol Et".
- **"Kepengi Dene":** Seçili görünümle kepengi indirir; deneme sırasında Mac kilitlenmez.

## Duvar kâğıdı hakkında

Kilit ekranında kepengin görünmesi için Kepenk, kilitlemeden hemen önce masaüstü duvar kâğıdını geçici olarak kepenk resmiyle değiştirir. Kilit açılınca asıl duvar kâğıdın geri yüklenir.

- Asıl dosyanın bir yedeği `~/Library/Application Support/Kepenk/` içinde tutulur.
- Kepenk kilitliyken kapanırsa duvar kâğıdın bir sonraki açılışta geri yüklenir.
- Kilitliyken başka bir uygulama (örneğin Unsplash Wallpapers) duvar kâğıdını değiştirirse ona dokunulmaz.
- Hareketli (Aerial) ve dinamik duvar kâğıtlarında kilit ekranında kepenk görünmez; Kepenk bu duvar kâğıtlarına hiç dokunmaz, böylece değişmeden kalırlar.

## Derleme

Yalnızca Xcode Command Line Tools gerekir.

```bash
./test.sh                     # Core mantığının testleri
./build.sh                    # build/Kepenk.app (Sparkle ilk derlemede indirilir)
./build.sh run                # derler ve çalıştırır
./build.sh --universal        # Apple Silicon + Intel
./release.sh X.Y.Z --local    # imzalı DMG (yalnızca bakımcı)
```

Yeni sürüm notları `CHANGELOG.md` içinde `## X.Y.Z` başlığının altına Türkçe maddeler, `### English` alt başlığına İngilizce maddeler olarak yazılır. Aynı bölüm hem Sparkle güncelleme penceresinde hem uygulamanın "Yenilikler" penceresinde görünür.

Hata ayıklama argümanları:
- `--close-now` ve `--note-now`: Açılışta deneme olarak kepengi indirir, kilitlemez.
- `--debug-frames`: Düşen kareleri kaydeder.
- `--render-previews <klasör>`: Tema resimlerini PNG olarak yazar.
- `--render-icon <klasör>`: İkon setini yazar.
- `--self-check`: Kilit işlevini Mac'i kilitlemeden dener.
- `--graffiti-now`: Açılışta grafiti düzenleme modunu açar.
- `--render-graffiti <klasör>`: Örnek bir grafitiyle kilit resmini ve lamel lamel kepengi PNG olarak yazar.
- `KEPENK_GRAFFITI_DIR=<klasör>`: Denemede kendi kolajın yerine bu klasörü kullanır.

## Katkı

Hata bildirimi ve öneriler için [Issues](https://github.com/muhammedaep/kepenk/issues). Kod değişikliklerinde `./test.sh` geçmeli. Saf mantık `Sources/Core/` içinde ve testli, AppKit katmanı `Sources/App/` içinde.

## Lisans

MIT. Bkz. [LICENSE](LICENSE).

---

## English

**Kepenk** is a macOS screen saver and lock that looks like a shop's roller shutter. It is made of separate slats, has weight, and comes with its housing box. When it comes down it locks your Mac and also shows on the lock screen. Like Caffeine, it can also keep your Mac awake.

- **Download:** [latest release](https://github.com/muhammedaep/kepenk/releases/latest).
  - macOS 13+, Apple Silicon and Intel.
  - Signed and notarized, with automatic updates.
- **Lower it:** drag the small handle at the top of the screen down.
  - A two-finger pull lowers it and lets you tape a note to it.
- **Graffiti:** choose "Edit Graffiti…" and add your own PNGs as a collage. They sit on the slats like spray paint and split with them as the shutter falls.
- **Keep Awake:** click the menu bar icon. Right-click opens the menu.
- **Language:** Turkish by default; choose English in Settings.
- **Wallpaper:** To show the shutter on the lock screen, Kepenk temporarily swaps your desktop wallpaper and restores it on unlock. A backup is kept in `~/Library/Application Support/Kepenk/`.

MIT licensed.
