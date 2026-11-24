# Kepenk — "Uyanık Tut" (Caffeine benzeri) kısa tasarım

Durum: Onaylandı, uygulandı.

## Neden
Kullanıcının Kepenk'i indirmesinin asıl sebeplerinden biri şu: Mac'in başından kalkarken indirme, derleme ya da render işlerinin bitmesini istemek. Ekran kepenkle kapanır, Mac kilitlenir ama uyumaz, işler sürer.

## Hedefler
- **Menü çubuğu ikonuna sol tıklamak** "Uyanık Tut" modunu açar ve kapatır, Caffeine gibi. Sağ tık ya da ⌥ ile tıklamak mevcut menüyü açar. Menüde ayrıca "Uyanık Tut" diye işaretli bir öğe olur.
- **İkon durumu gösterir:** mod kapalıyken `door.garage.closed`, açıkken köşesinde şimşek (`bolt.fill`) rozeti olan sürümü. Not: `door.garage.closed.fill` diye bir SF Symbol yok.
- **Mod açıkken** `PreventUserIdleSystemSleep` ve `PreventUserIdleDisplaySleep` assertion'ları tutulur. Mac uyumaz, ekran kararmaz. Kepenk inik olsa da, Mac kilitli olsa da işler sürer.
- **Kepenk inikken Mac uyumaz:** mod kapalı olsa bile kepenk inik kaldığı sürece sistem uykusu engellenir (`PreventUserIdleSystemSleep`). Bu bir ayardır, varsayılanı açık: "Kepenk inikken Mac uyumasın". Kepenk açılınca bu engel kalkar.
- **Mod uygulama yeniden açılınca hatırlanır** (ayar: `keepAwake`).

## Kapsam dışı
- Süreli mod (1 saat, 5 saat gibi). İstenirse sonra eklenir.
- Kapak kapalıyken uyanık kalmak. macOS, harici ekran yoksa assertion'a rağmen kapak kapanınca uyur. README'de not olarak yazılır.

## Kilit
Kepenk inince Mac yine kilitlenir (kullanıcı onayladı: indirme, derleme ve render için kilit sorun değil). Assertion'lar kilitliyken de geçerlidir.

## Mevcut bir hatanın düzeltilmesi
**Sorun:** "Boşta kalınca indir" şu an sistem genelinde `PreventUserIdleDisplaySleep` var mı diye bakıyor. Kepenk'in kendi assertion'ı da bunu tetikler ve özelliği kilitler.

**Çözüm:**
- Kontrol `IOPMCopyAssertionsByProcess` ile yapılır, Kepenk'in kendi pid'i hariç tutulur.
- Ayıklama mantığı Core'da test edilir: `externalDisplaySleepPrevented(byProcess:ownPID:) -> Bool`.

## Yapı
- **`Sources/Core/Settings.swift`:** iki yeni ayar, `keepAwake` (varsayılan `false`) ve `awakeWhileClosed` (varsayılan `true`).
- **`Sources/Core/Awake.swift`:** saf karar fonksiyonu `awakeAssertions(keepAwake:awakeWhileClosed:phase:) -> Set<AwakeAssertion>` (`.system`, `.display`).
- **`Sources/App/AwakeManager.swift`:** IOKit assertion'larını kararla eşitler (oluşturur, bırakır).
- **AppDelegate:**
  - Durum öğesinde sol ve sağ tık ayrımı.
  - Faz değişince `AwakeManager.update`.
  - İkon güncellemesi.
- **Ayarlar penceresi:**
  - "Uyanık Tut" onay kutusu.
  - "Kepenk inikken Mac uyumasın" onay kutusu.
