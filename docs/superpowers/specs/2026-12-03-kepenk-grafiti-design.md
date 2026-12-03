# Kepenk: Grafiti Kolajı — Tasarım

Tarih: 2026-12-03 · Durum: onaylandı (2026-12-03)

## Amaç

Kullanıcı kepengine kendi grafitilerini koyabilsin. Bir ya da birkaç PNG verir. Her birinin yerini ve boyutunu kendisi belirler ve küçük parçalardan bir kolaj kurar. Sonuç, gerçek bir dükkân kepengine sprey boyayla yapılmış gibi görünmeli: lamel eklemlerinde kırılsın, lamellerin gölgesini ve parlamasını alsın, kepenk inerken lameller açılıp sıkıştıkça grafiti de lamellerle birlikte bölünsün.

## Hedefler

- Birden fazla PNG eklenebilir (kolaj). Her parça taşınabilir, büyütülüp küçültülebilir, döndürülebilir ve silinebilir.
- Düzenleme gerçek kepengin üstünde, gerçek boyutta yapılır (kullanıcının seçimi: yaklaşım A).
- Grafiti her lamelin kendi parçasına çizilir ve inişte lamellerle birlikte hareket eder.
- Grafiti kilit ekranındaki kepenk resminde de görünür.
- Kolaj, kullanıcı orijinal dosyaları silse de bozulmaz.

## Hedef dışı

- Uygulama içinde çizim ya da sprey aracı.
- Akma, yıpranma gibi otomatik efekt üretimi.
- Ekran başına ya da tema başına ayrı kolaj.
- Hareketli resimler (GIF/APNG animasyonu) ve kolaj paylaşma/dışa aktarma.

## Olmaması gerekenler (çalışsa bile başarısızlık sayılır)

- Grafiti, kepengin üstünde yüzen bir çıkartma gibi görünürse; özellikle inerken tek parça kayarsa.
- Düzenleme modu Mac'i kilitlerse ya da kepengi kilitli bırakırsa.
- Kepengin akıcılığı düşerse (düşen kare artışı, `--debug-frames` ile ölçülür).
- Orijinal PNG silinince ya da taşınınca kolaj bozulursa.

## Bugünkü durum

- **Kepenk çizimi:** Kepenk `ShutterView` içinde ayrı `SlatLayer`'lardan oluşur. Fizik ve konumlar `layoutShutter` (`Sources/Core/SlatLayout.swift`) ile gelir.
  - Her lamelin üstünde parlama (`glint`) ve gölge (`shade`) katmanı vardır.
  - Not ve saat tek parça `textLayer`'dadır ve alt profille birlikte kayar.
- **Kilit ekranı resmi:** `ThemeArt.composeClosed` tarafından ayrıca çizilir.
- **Deneme modu:** "Kepengi Dene" deneme modu `ShutterController.isTrialRun` ile kilitsiz iner.
- **Kayıtlar:** Ayarlar `Settings` (KeyValueStore) içindedir. Bekleyen duvar kâğıdı kaydı gibi dosyalar `~/Library/Application Support/Kepenk/` altındadır.

## Yaklaşımlar

- **A) Gerçek kepenk üstünde düzenleme modu** (seçilen):
  - Kepenk kilitsiz iner; parçalar doğrudan üstünde taşınır, büyütülür, döndürülür.
  - Artısı: sonuç gerçek boyutta ve doku efektiyle görülür; kolajda ince ayar kolaydır.
  - Eksisi: kepenk penceresine bir mod eklemek gerekir. Bu daha fazla iş.
- **B) Ayarlar'da küçük önizleme üstünde düzenleme:**
  - Artısı: daha basit.
  - Eksisi: küçük resimde ince ayar zordur ve lamellere oturuşu ancak indirince görülür.
  - Kolaj için zayıf kaldı.

Kullanıcı A'yı seçti.

## Tasarım

### 1. Veri modeli (Core, testli)

```
struct GraffitiPiece: Codable, Equatable {
    var id: UUID
    var file: String        // Graffiti/ klasöründeki dosya adı (<uuid>.png)
    var cx, cy: Double      // merkez; kepenk yüzüne göre 0…1 (x soldan, y alttan)
    var width: Double       // genişlik; yüz genişliğine oran (yükseklik en-boy oranından)
    var aspect: Double      // resmin yükseklik/genişlik oranı
    var rotation: Double    // radyan
}
struct GraffitiCollage: Codable {
    var pieces: [GraffitiPiece]
    var visible: Bool
    var refAspect: Double   // düzenlenen ekranın yüz oranı (yükseklik/genişlik)
}
```

- **Kepenk yüzü:** Kepenk tamamen inikken iki ray arası ve alt profilin altından kutunun altına kadar olan dikdörtgen. Alt profil de kepengin parçasıdır, grafiti onun üstüne de çizilir.
- **Ekranlar arası (kullanıcı onayı: seçenek 1):**
  - Koordinatlar, düzenlemenin yapıldığı ekranın yüzüne (`refAspect`) göre saklanır.
  - Başka bir ekranda kolaj bütün olarak ölçeklenir: ölçek = min(genişlik oranı, yükseklik oranı). Sonra yüzün ortasına yerleştirilir.
  - Parçaların birbirine göre yeri, üst üste binmeler ve boşluklar her ekranda aynı kalır. Şekli farklı ekranlarda kenarlarda boşluk kalabilir.
  - Yeni bir düzenleme, `refAspect` değerini o ekranın oranına göre yeniden hesaplar.
  - Parçaların ekrandaki yerleri korunur: düzenleme açılırken mevcut kolaj o ekrana sığdırılmış hâliyle gösterilir. Kaydederken bu yerleşim yeni referansa göre saklanır.
- **Çizim sırası:** Dizinin sonundaki parça en üstte çizilir. Seçilen parça öne alınır.
- **Sınır:** Bir parça yüzün dışına tamamen çıkamaz. Merkez yüz içinde tutulur.
- **Saf işlevler:**
  - Oransal ve nokta koordinatları arasında çeviri.
  - Döndürülmüş parçada isabet testi ve köşe tutamağı isabeti.
  - En-boy oranını koruyarak boyutlandırma (en küçük genişlik 24 pt).
  - Taşıma ve sınırlama.
  - Öne alma.
  - Lamel i için kaynak dilimi (`contentsRect`) hesabı.

### 2. Saklama

- **Klasör:** `~/Library/Application Support/Kepenk/Graffiti/`
  - `collage.json`: kolajın kaydı.
  - `<uuid>.png`: kopyalanan resimler.
- **İçe alma:**
  - PNG ve macOS'un okuyabildiği diğer resimler (JPEG, HEIC, TIFF) kabul edilir ve PNG olarak kaydedilir. Saydamlık korunur.
  - Uzun kenarı 2048 px'i aşan resim küçültülür.
  - Tek dosya 50 MB'tan büyükse ya da okunamıyorsa reddedilir ve kullanıcıya kısa bir uyarı gösterilir.
- **Sınır:** En fazla 40 parça.
- **Hatalar:**
  - Dosyası eksik parça çizimde atlanır, kayıtta kalır.
  - Bozuk JSON boş kolaj sayılır, eski dosya `collage.json.bak` olarak bırakılır.
- **Yazma:** Atomik yazılır (geçici dosya + taşıma).
- **Temizlik:** Silinen parçanın PNG'si "Bitti"de silinir. "Vazgeç" de olacağından, o ana kadar dosya kalır.

### 3. Dokuya uygun çizim

1. **Boya tabakası:** Kolaj, tema değiştiğinde ve kolaj kaydedildiğinde ekran başına bir kez, kepenk yüzü boyutunda tek bir "boya tabakası" bitmap'ine çizilir (ekranın ölçeğiyle).
2. **Kabartma (relief):** Kepenk inikken lameller 30 pt aralıklarla, boşluksuz ve sabit konumda durur. Boya tabakası bu ızgaraya hizalı olarak işlenir:
   - **Gölge ve ışık:** Boya, lamel degradesinin parlaklığıyla çarpılır: lamel ortası açık, eklemlere doğru koyu.
   - **Eklem çizgisi:** Her lamelin eklem çizgisi (üst 2 pt) boyanın üstünden de görünür kalır. Boya oyuğa tam girmez; eklemde boya %35 saydamlaşır.
   - **Örtücülük ve sprey dokusu:** Boyanın örtücülüğü %92'dir. Hafif bir metal-gren gürültüsü eklenir, böylece sprey gibi ve tam düz olmayan bir görüntü çıkar.
   - **Alt profil:** Alt profilin bölümü kendi kabartmasıyla (tutamak oyuğu) aynı mantıkta işlenir.
3. **Lamel başına dilim:**
   - Her `SlatLayer`'a bir `paint` alt katmanı eklenir. Bu katman lamel resminin üstünde, `glint` ve `shade` katmanlarının altında durur.
   - `paint.contents` boya tabakasıdır. `contentsRect`, i. lamelin kapalı durumdaki dilimidir. Alt profil katmanı da kendi dilimini alır.
   - Böylece lameller inişte açılınca ya da sallanınca grafiti onlarla bölünür. Kutu gölgesi ve parlama grafitiye de uygulanır.
   - Lamel sayısı ekrana göre sabit olduğundan dilimler sabittir. Kare başına ek iş yalnızca katman konumudur.
4. **Katman sırası:** Not ve saat grafitinin üstünde kalır. Notun bantlı kâğıt görünümü korunur.
5. **Kilit ekranı:** `composeClosed` lamelleri çizdikten sonra boya tabakasını aynı hizayla çizer. Kilit ekranında da aynı görüntü çıkar.
6. **Görünürlük:** Ayarlardaki "Grafitileri göster" kapalıysa boya katmanları gizlenir ve kilit resmine çizilmez.

### 4. Düzenleme modu

- **Giriş:**
  - Menüye "Grafiti Düzenle…" eklenir.
  - Ayarlar'a bir "Grafiti" bölümü eklenir. Bölümde "Düzenle…" düğmesi, "Grafitileri göster" anahtarı ve "Tümünü Sil" (onaylı) bulunur.
- **İniş:**
  - Kepenk deneme modundaki gibi kilitsiz iner, yalnızca fare imlecinin olduğu ekranda (benim kararım).
  - Diğer ekranlar açık kalır. Böylece Finder'dan sürükle-bırak mümkün olur, sonuç da "Bitti"den sonra her ekranda görülür.
  - Düzenleme sürerken kilit, boşta kalınca indirme ve not akışı devre dışıdır. Uyanık Tut kurallarına dokunulmaz.
- **Araç çubuğu:** Düzenleme ekranının üstünde, kutunun hemen altında yarı saydam, küçük bir çubuk olur. Öğeleri:
  - **+ Ekle:** Çoklu seçimli dosya paneli.
  - **Sil:** Yalnızca seçili parça varken etkin.
  - **Vazgeç:** Değişiklikleri atar.
  - **Bitti:** Kaydeder.
- **Paneller:** Dosya paneli ve uyarılar kepenk penceresinin üstünde görünmelidir. Kepenk `.screenSaver` seviyesinde olduğundan panelin seviyesi yükseltilir.
- **Etkileşim:**
  - Tıkla: seçer ve öne alır. Seçili parçanın çevresinde ince bir çerçeve ve dört köşe tutamağı görünür.
  - Sürükle: taşır.
  - Köşe tutamağını sürükle: en-boy oranını koruyarak boyutlandırır.
  - Trackpad iki parmak döndürme ya da ⌥ + köşe sürükleme: döndürür. ⇧ basılıyken 15° adımlarla döner.
  - Delete/Backspace: seçili parçayı siler.
  - ⌘Z: son işlemi geri alır (oturum içi, sınırsız değil: 50 adım).
  - Boş yere tıkla: seçimi kaldırır.
  - Esc: Vazgeç. Değişiklik varsa "Değişiklikler kaydedilsin mi?" diye sorar.
  - Return ya da Bitti: kaydeder ve kepengi kaldırır.
  - Çift tık ve tuşla açılma bu modda kapalıdır.
- **Sürükle-bırak:** Kepenk üstüne Finder'dan dosya bırakmak da desteklenir (açık kalan başka bir ekrandan sürükleyerek). Tek ekranlı Mac'te asıl yol + Ekle'dir.
- **Düzenleme sırasında görünüm** (benim kararım):
  - Fare basılıyken (taşıma, boyutlandırma, döndürme) yalnızca o parça düz bir katman olarak, kabartmasız gösterilir.
  - Fare bırakılınca boya tabakası ana iş parçacığı dışında yeniden işlenir ve lamel dilimleri güncellenir.
  - Ekranın tamamını kabartmayla her karede yeniden çizmek mümkün değil; kısa süreli düz görünüm bunun bedeli.
- **Yeni parçanın yerleşimi:** Yeni eklenen parça ekranın ortasına, yüz genişliğinin %25'i genişlikte konur. Birden çok dosya seçildiyse her biri öncekinden biraz kaydırılarak dizilir.
- **Bitti sonrası:** Boya tabakası yeniden işlenir, kayıt yazılır ve kepenk yukarı çıkar.

### 5. Dil

Tüm yeni metinler `S` tablosuna Türkçe ve İngilizce olarak eklenir: menü, düğmeler, uyarılar, Ayarlar bölümü.

### 6. Test

Core'da saf mantık testleri:
- Koordinat çevirileri ve en-boy korunumu.
- Döndürülmüş isabet testi.
- Boyutlandırma ve en küçük genişlik.
- Sınırlama.
- Öne alma.
- Lamel dilimi hesabı.
- Kolaj kodlama ve çözme.
- Eksik dosyalı parçanın atlanması.
- Bozuk JSON durumu.
- Parça sınırı.
- Geri alma yığını.

Uygulama katmanı:
- **Elle doğrulama:** Kolaj kur, lamellerde bölünmeyi gözle, inişte bölünmeyi gözle, kilit ekranını kontrol et, ikinci ekranı kontrol et.
- **Ölçüm:** `--debug-frames` ile grafitili ve grafitisiz düşen kare karşılaştırması.
- **Yeni hata ayıklama bayrağı:** `--graffiti-now`, açılışta düzenleme modunu açar.

## Kurucuya bırakılanlar

- Kabartma efektinin tam katsayıları: yukarıdaki değerler başlangıç noktasıdır, gözle ayarlanabilir.
- Araç çubuğunun görsel detayları.
- Geri alma yığınının iç yapısı.
- Boya tabakasının hangi kuyrukta işleneceği. Ana iş parçacığını 100 ms'den uzun tutmamalı.

## Benim kararlarım (kullanıcı 2026-12-03'te onayladı)

- Her ekranda aynı kolaj, bütün olarak ölçeklenir (seçenek 1).
- Düzenleme yalnızca imlecin olduğu ekranda; sürüklerken kabartmasız görünüm.
- PNG dışındaki resim türlerinin de kabulü (PNG'ye çevrilerek).
- 2048 px küçültme, 50 MB, 40 parça sınırları.
- Döndürme ve ⌘Z eklenmesi.
- Not ve saatin grafitinin üstünde kalması.
- Boyanın eklemlerde %35 saydamlaşması ve %92 örtücülük.
