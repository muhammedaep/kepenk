# Kepenk v2 — Tasarım

Tarih: 2026-11-23
Durum: Onay bekliyor (bağımsız okuyucu kontrolünden geçti)

## Amaç ve neden

Kepenk, macOS menü çubuğunda yaşayan, dükkân kepengi şeklinde bir ekran koruyucu ve kilit uygulaması. v1 çalışıyor ama kepenk tek parça bir resim gibi kayıyor ve "sahte" hissettiriyor. Kullanıcının v2'deki asıl isteği **hareketin çok daha iyi olması**: kepenk elle çekilen gerçek bir kepenk gibi davranmalı. Buna ek olarak seçilebilir görünümler, küçük bir ayarlar penceresi ve **Mac'in gerçekten kilitlenmesi** isteniyor. Kilitliyken de kepenk görünmeli.

Referans görsel: kullanıcının gönderdiği krem rengi kepenk. Üstte üç boyutlu bir kutu (üst yüzü ve ön yüzü görünüyor), yanlarda raylar, ince yatay lameller var.

## Hedefler

1. **Hareket gerçek gibi olmalı.** Kepenk ayrı lamellerden oluşan, ağırlığı olan bir nesne gibi davranmalı.
2. **Kutu çekişle birlikte gelmeli.** Çekmeye başlamadan önce kutu ekranda yok. Çekişin ilk kısmı kutuyu getiriyor, devamı kepengi çıkarıyor.
3. **Üç görünüm olmalı** (Krem, Çelik, Antrasit) ve ayarlardan seçilebilmeli.
4. **Kepenk inince Mac kilitlenmeli** ve kilit ekranında kepenk görünmeli. Açılınca kepenk kendiliğinden yukarı sarılmalı.
5. **Küçük bir ayarlar penceresi** olmalı.

## Hedef dışı

- App Store'a uygunluk. Kilit için Apple'ın gizli bir işlevi kullanılıyor, bu kabul edildi.
- Kilit ekranında kepengi sürükleyebilmek. Sistem buna izin vermiyor (bkz. Yaklaşımlar).
- macOS'un sistem ekran koruyucusu (.saver) olarak çalışmak.
- Windows/Linux desteği.

## Asla olmaması gerekenler

- **Kullanıcının duvar kâğıdını kaybetmek.** Kilit sırasında duvar kâğıdı geçici olarak kepenk resmiyle değiştiriliyor. Ne olursa olsun (çökme, yeniden başlatma, uygulamanın kapanması) asıl duvar kâğıdı geri gelmeli.
- **Kilitlenmeden "kilitli" görünmek.** Kilit açıkken kepenk indiyse ve kilitleme başarısız olduysa, kullanıcı bunu bilmeli. Sahte güven yaratılmamalı.
- **Takılan, kesik kesik hareket.** Asıl istek hareketin iyi olması. 120 Hz ProMotion dahili ekranda akıcı değilse iş başarısız sayılır. Harici bir monitör de bağlıyken, iki ekranda aynı anda (her biri kendi yenileme hızında) akıcı kalmalı. Kabul: kullanıcının gözüyle kontrol + hata ayıklama modunda düşen kare sayısının kaydı.
- **Çalışmayı bölmek.** Tutamak ve kutu, kullanıcının normal işini engellememeli.

## Kısıtlar

- macOS 13 ve üstü. Geliştirme makinesi: macOS 27, çentikli ve 120 Hz ekranlı bir MacBook. Harici monitörün takılıp çıkarılması uygulama çalışırken de sorunsuz olmalı.
- Xcode projesi yok; `swiftc` ve `build.sh` ile derleniyor. Bu sürecek.
- Üçüncü taraf bağımlılık yok (AppKit, QuartzCore, AVFoundation, ServiceManagement, LocalAuthentication yeterli).
- **macOS kilit ekranının üstüne uygulama çizemez.** Kilit ekranı sistem tarafından çiziliyor.
- Kilitleme: `login.framework` içindeki `SACLockScreenImmediate` (gizli API). Kullanıcının makinesinde var olduğu ve `dlsym` ile bulunduğu doğrulandı.
- Kullanıcının duvar kâğıdı Unsplash Wallpapers uygulamasından gelen bir `.jpeg`. Bu uygulama duvar kâğıdını kendi kendine değiştirebilir.

## Yaklaşımlar (kilit için)

| | Yaklaşım | Artısı | Eksisi |
|---|---|---|---|
| **A ✅** | **Gerçek kilit + kepenk duvar kâğıdı.** Kepenk iner, inmiş halinin resmi duvar kâğıdı yapılır, Mac kilitlenir. Açılınca kepenk sarılarak kalkar, duvar kâğıdı geri gelir. | Güvenlik tam, kilidi macOS yapıyor. | Kilitliyken kepenk hareketsiz bir resim. Şifre alanı açılınca sistem resmi bulanıklaştırabilir. |
| B | Uygulamanın kendi kilidi (tam ekran + Touch ID/şifre). | Kilitliyken de kepenk canlı ve sürüklenebilir. | Gerçek kilit değil; uygulama çökerse ya da uzaktan bağlanılırsa masaüstü açık kalır. |
| C | Sistem ekran koruyucusu (.saver). | macOS'un kendi akışı. | Şifre alanı gelince kepenk kaybolur, sürükleme yok, yeni macOS'larda bilinen hatalar var. |

**Seçilen: A.** Kullanıcı ekranının gerçekten korunmasını istiyor. Bunu güvenli biçimde sağlayan tek yol, kilidi macOS'a bırakmak.

**Doğrulanmamış varsayım:** Kilit ekranının o anki masaüstü resmini gösterdiği (macOS 14+ davranışı). Bu, uygulamanın ilk adımında kullanıcıyla birlikte denenecek. Tutmazsa durulup kullanıcıya dönülecek.

## Kararlaştırılanlar

### 1. Hareket (kullanıcı "karışık" modu seçti)

Tarayıcıda gösterilen canlı taslağın (C seçeneği) gerçek uygulamadaki karşılığı:

- **Başlangıç:** Kutu ekranda yok. Ekranın üst ortasında, çentiğin hemen altında küçük bir tutamak var (v1'deki gibi).
- **Kutunun gelişi:** Tutamak tutulup aşağı çekilince ilk ~40 pt'lik çekiş kutuyu ekranın üstünden aşağı getirir. Kutunun konumu doğrudan çekme mesafesine bağlı. Kutu yerine oturduktan sonraki çekiş kepengi çıkarır.
- **Çekiş hissi:** Kepengin alt kenarı fareyi yaylı biçimde, biraz geriden takip eder. Ani hareketlerde hafifçe geride kalır, sonra yetişir.
- **Bırakınca:** Yeterince aşağıdaysa (açıkken %30, kapalıyken %80 eşiği; hızlı savurma eşiği ezer) kepenk yerçekimiyle düşer. Değilse sarılarak geri çıkar.
- **Lameller ayrı parçalar.** Hareket halindeyken aralarında ince boşluklar açılır, hız arttıkça boşluk büyür ve boşluklardan ekran görünür. Kepenk yerdeyken lameller sıkışıp kapanır.
- **Yere çarpma:** Kepenk en fazla 3 küçük sekme yapar. Çarpma sarsıntısı alttaki lamellerden yukarı doğru dalga gibi yayılıp söner.
- **Raylar:** Sol ve sağ kenarda, kutunun altından kepengin alt kenarına kadar uzanan yan raylar. Kepenkle birlikte uzayıp kısalırlar.
- **Işık:** Lamellerdeki parlama hareketle değişir. Kutuya yaklaşan lameller kutunun gölgesine girip kararır.
- **Açılış:** Kepenk başta hızlı, kutuya yaklaştıkça yavaşlayarak sarılır. Tamamen açılınca kutu yukarı çekilip kaybolur.
- **Ses:** Lamel tıkırtısı hızla eşleşir; hızlıda sık ve ince, yavaşta seyrek ve ağır. Yere çarpınca "güm" sesi. Ses seviyesi ayarlardan.
- **Akıcılık:** Ekranın yenileme hızında (ProMotion'da 120 Hz) kesintisiz akmalı.
- **Kapalıyken açma:** Yukarı çekme, çift tıklama ya da herhangi bir tuş (kilit kapalıysa). Kilit açıksa açma kilidin açılmasıyla olur (bkz. 3).

### 2. Görünümler

Üçü de tarayıcıda gösterildi, kullanıcı üçünün de seçenek olmasını istedi.

| Görünüm | Lamel/kutu | Üzerindekiler |
|---|---|---|
| **Krem** | Referans görseldeki gibi krem, temiz | Ortada ince, sade saat |
| **Çelik** | v1'deki gri çelik, biraz kirli/pas izli | Sprey boyalı kırmızı "KAPALI", saat + tarih, pirinç asma kilit, alt profilde tutamaklar |
| **Antrasit** | Koyu, mat | İnce beyaz saat |

Her görünüm lamel, alt profil, kutu, ray renklerini ve üstündeki yazıları kendisi belirler.

### 3. Kilit akışı (Yaklaşım A)

1. Kepenk yere oturur (elle çekilerek, menüden ya da boşta kalma süresi dolunca).
2. "Kepenk inince kilitle" ayarı açıksa:
   1. Her ekranın asıl duvar kâğıdı yolu kaydedilir. Ayrıca **resim dosyasının bir kopyası** uygulamanın kendi klasörüne alınır, çünkü Unsplash gibi uygulamalar eski dosyayı silebilir. Geri yüklemede asıl yol hâlâ varsa o, yoksa kopya kullanılır. Kayıt **diske** yazılır (UserDefaults) ki çökmeden sonra da geri yüklenebilsin.
      - Kullanıcının çok sayıda masaüstü alanı (Space) var. `setDesktopImageURL` yalnızca her ekranın **o anki** alanını değiştirir. Kilit ekranı da o anki alanın resmini gösterir. Bu yüzden sadece o anki alan değiştirilir ve geri yüklenir; diğer alanlara dokunulmaz.
      - Bir ekranın duvar kâğıdı güvenle kaydedilemiyorsa (dosya yolu yok, dinamik veya hareketli duvar kâğıdı, kopyalama başarısız), o ekranın duvar kâğıdına **dokunulmaz**. Kilitleme yine yapılır; o ekranın kilit ekranında kepenk görünmez. Güvenlik görüntüden önce gelir.
   2. Her ekran için, ekranın gerçek piksel boyutunda kepengin inmiş hali bir resim olarak üretilir ve geçici bir klasöre yazılır. Bu resimde **saat yer almaz** (kilit ekranında donmuş saat görünmesin, sistemin kendi saati zaten var).
   3. Bu resimler duvar kâğıdı olarak ayarlanır.
   4. `SACLockScreenImmediate` çağrılır.
3. Kilit açılınca (`com.apple.screenIsUnlocked` dağıtık bildirimi):
   1. Uygulamanın kapalı kepenk penceresi zaten ekranda olduğu için masaüstü görünmez.
   2. Duvar kâğıtları geri yüklenir. Ancak **bir ekranın o anki duvar kâğıdı artık bizim kepenk resmimiz değilse** (Unsplash gibi bir uygulama değiştirdiyse) o ekrana dokunulmaz.
   3. Kepenk kendiliğinden sarılarak kalkar, kutu kaybolur.
4. **Çökme güvenliği:** Uygulama her açılışta diskte bekleyen bir geri yükleme kaydı var mı diye bakar. Varsa yukarıdaki kurala göre duvar kâğıtlarını geri yükler.
5. **Kilitleme başarısız olursa** (işlev bulunamazsa ya da çağrı hata verirse): Duvar kâğıdı hemen geri yüklenir. Kepenk normal ekran koruyucu gibi kalır ve kullanıcıya bir kez "Kilitlenemedi" bildirimi gösterilir.
6. "Kepengi Dene" düğmesi **kilitlemez**, sadece animasyonu gösterir.

### 4. Ayarlar penceresi

Menü çubuğu ikonundan açılan, tek sayfalık küçük bir pencere:

```
┌─ Kepenk Ayarları ────────────────────────┐
│  Görünüm   [▣ Krem] [▣ Çelik] [▣ Antrasit] │  ← küçük önizlemeli kartlar
│                                          │
│  Kepenk inince kilitle [✓]               │
│  Boşta kalınca indir   [ 5 dakika    ▾ ] │
│  Ses                   [■■■■■□□□] 🔊     │
│  Saati göster          [✓]               │
│  Üstteki tutamak       [✓]               │
│  Girişte başlat        [ ]               │
│                                          │
│                     [ Kepengi Dene ]     │
└──────────────────────────────────────────┘
```

- Değişiklikler anında uygulanır, "Kaydet" düğmesi yok.
- Menü çubuğu menüsü sadeleşir: "Kepengi İndir", "Ayarlar…", "Kepenk'ten Çık".
- Boşta kalma seçenekleri: Kapalı, 1, 2, 5, 10, 15, 30 dakika (v1'deki gibi).

## Benim verdiğim kararlar (kullanıcı onaylamadı, itiraz edebilir)

- "Kepenk inince kilitle" bir ayar olarak var ve **varsayılan olarak açık**. Kullanıcı "kilitlensin" dedi; ama ayar olarak bırakılırsa denerken kapatabilir.
- "Kepengi Dene" kilitlemez.
- Kilit ekranı resminde saat yok.
- Görünüm kartlarındaki önizlemeler, gerçek çizim kodu küçük boyutta çalıştırılarak üretilir. Ayrı bir el çizimi yapılmaz.
- Ses aç/kapat yerine ses seviyesi çubuğu (0 = kapalı). v1'de ses kapalıysa seviye 0'dan başlar.
- Duvar kâğıdı kaydedilemeyen ekranda yine kilitlenir, sadece kepenk resmi gösterilmez.
- Orijinal duvar kâğıdı dosyasının yedeği alınır.
- Birden çok ekranda tek bir ilerleme değeri hepsini birlikte sürer (v1'deki gibi).
- Kepenk menüden ya da boşta kalma süresiyle indiğinde kutu önce kısa bir hareketle gelir, sonra kepenk düşer.
- Kilidin gerçekten devreye girdiği `CGSessionCopyCurrentDictionary` ile doğrulanır.

## Uygulayana bırakılanlar

- Fizik sabitleri (yay sertliği, yerçekimi, sekme oranı, boşluk miktarı). Başlangıç noktası tarayıcı taslağındaki değerler; gerçek ekranda ince ayar yapılacak.
- Çizim tekniği. Ayrı lamel katmanları (CALayer) mantıklı bir başlangıç, ama 5K ekranda 120 Hz akıcılığı tutturacak herhangi bir yol kabul. v1'deki "tek dev resmi kaydırma" yaklaşımı lamel ayrışmasına izin vermediği için uygun değil.
- Ses sentezinin ayrıntıları.
- Ayarlar penceresinin AppKit mi SwiftUI mı olacağı.
- Kod dosyalarının nasıl bölüneceği.

## İlk adım: doğrulama denemesi

Herhangi bir şey inşa edilmeden önce, küçük bir deneme ile şunlar doğrulanır: Duvar kâğıdı bir kepenk resmine ayarlanıp Mac kilitlendiğinde, kilit ekranında bu resim görünüyor mu? Kilit açılınca `com.apple.screenIsUnlocked` bildirimi geliyor mu? Duvar kâğıdı doğru geri yükleniyor mu? Bunu kullanıcı kendi gözüyle kontrol eder (ekran kaydı izni olmadığı için ekran görüntüsü alınamıyor). Sonuç olumsuzsa çalışma durur ve kullanıcıyla B ya da C yeniden konuşulur.

## Doğrulama sonucu (2026-11-23)

Deneme (`spikes/lockscreen.swift`, silindi) kullanıcının makinesinde (macOS 27) çalıştırıldı:

- `setDesktopImageURL` ile ayarlanan resim **kilit ekranında görünüyor**. Kullanıcı gözüyle doğruladı: "her şey doğruydu".
- `SACLockScreenImmediate` 0 döndü. 1.5 sn sonra `CGSSessionScreenIsLocked = 1` okundu.
- Kilit açılınca `com.apple.screenIsUnlocked` bildirimi geldi.
- Orijinal duvar kâğıdı geri yüklendi. Ancak `desktopImageURL` değeri, ayarlamadan hemen sonra okununca **hâlâ eski değeri** gösteriyordu; birkaç saniye sonra doğruydu. Değişiklik gecikmeli uygulanıyor. Bu nedenle geri yüklemenin başarısı ayarlamanın hemen ardından okunarak doğrulanmamalı.

## Ek: Kepenge A4 not (2026-11-23, kısa tasarım)

**Neden:** Kullanıcı masadan kalkarken gelenlere, dükkân kepengindeki gibi bantlı bir A4 kâğıtla not bırakmak istiyor. Kilit ekranında kepenk resmi göründüğü için not kilitliyken de okunur.

**Yaklaşımlar:**

| | Yaklaşım | Durum |
|---|---|---|
| **A ✅** | Menüden "Not Bırak ve İndir…" ile yazılan tek seferlik not; kepenk açılınca silinir | Kullanıcı seçti |
| B | Ayarlarda sabit not | Unutulup eskiyebilir |
| C | İkisi birden | Gereksiz karmaşık |

**Tasarım:**
- Menüye "Not Bırak ve İndir…" eklenir. Küçük bir pencere açılır: çok satırlı metin alanı (en fazla 200 karakter, 6 satır), "İptal" ve "İndir" düğmeleri. ⌘↩ "İndir" düğmesine basar.
- "İndir" pencereyi kapatır ve kepengi normal şekilde indirir; kilit ayarı açıksa kilitlenir.
- **Kâğıt:** A4 oranında (1 : 1.414), ekran yüksekliğinin %34'ü boyunda, kırık beyaz renkte. Hafif gölgesi var, −2° eğik, iki üst köşesinde yarı saydam bant. Yazı el yazısına benzeyen bir yazı tipiyle (Noteworthy, yoksa Marker Felt) koyu mavi mürekkeple yazılır. Yazı tipi boyutu metni sığdıracak şekilde otomatik küçülür.
- **Yerleşim (benim kararım):** Not varken kâğıt ortaya gelir. Saat ve tarih kâğıdın altına küçülerek iner. Çelik'teki "KAPALI" yazısı kâğıdın üstüne çıkar.
- Kâğıt kepenge yapışıktır, kepenkle birlikte hareket eder ve **kilit ekranı resminde de görünür**.
- Not yalnızca bellekte tutulur (diske yazılmaz). Kepenk tamamen açılınca silinir. "Kepengi Dene" not göstermez.
