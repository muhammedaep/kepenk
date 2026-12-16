import Foundation

/// macOS 14+ duvar kâğıdı deposu: ~/Library/Application Support/com.apple.wallpaper/Store/Index.plist
/// Aerial ya da dinamik duvar kâğıdında NSWorkspace eski bir durağan resmi bildirebilir; Kepenk onu yedekleyip
/// geri yüklerse kullanıcının videolu duvar kâğıdı kaybolur. Gerçek seçim bu depodan okunur (yalnızca okunur).
let wallpaperStorePath = "Library/Application Support/com.apple.wallpaper/Store/Index.plist"
let staticImageProvider = "com.apple.wallpaper.choice.image"

/// Bu ekran için en son ayarlanmış masaüstü seçiminin sağlayıcısı. Tüm ekranlar, sistem varsayılanı,
/// ekrana özel kayıt ve her alanın (Space) varsayılanı ile ekran kaydı adaydır; en yeni LastSet kazanır.
func currentWallpaperProvider(store: [String: Any], displayUUID: String) -> String? {
    var entries: [Any?] = [store["AllSpacesAndDisplays"], store["SystemDefault"],
                           (store["Displays"] as? [String: Any])?[displayUUID]]
    for case let space as [String: Any] in ((store["Spaces"] as? [String: Any]) ?? [:]).values {
        entries.append(space["Default"])
        entries.append((space["Displays"] as? [String: Any])?[displayUUID])
    }
    var best: (date: Date, provider: String)?
    for case let e as [String: Any] in entries {
        guard let desktop = e["Desktop"] as? [String: Any],
              let date = desktop["LastSet"] as? Date,
              let choices = (desktop["Content"] as? [String: Any])?["Choices"] as? [[String: Any]],
              let provider = choices.first?["Provider"] as? String else { continue }
        if best == nil || date > best!.date { best = (date, provider) }
    }
    return best?.provider
}

/// Yalnızca durağan resim değiştirilir. Bilinmiyorsa (eski macOS, okunamayan depo) eski davranış sürer.
func canSwapWallpaper(provider: String?) -> Bool {
    provider == nil || provider == staticImageProvider
}

struct ReapplyAction: Equatable {
    let displayUUID: String
    let path: String
}

/// Kilitliyken ekran yapılandırması değişti (ör. kapak kapandı): macOS ya da bir duvar kâğıdı uygulaması
/// ekranın resmini geri koymuş olabilir. Bağlı ve kepenk resmi kaybolmuş ekranlara kepenk resmi yeniden uygulanır.
func planReapply(records: [WallpaperRecord], connected: Set<String>,
                 currentPath: (String) -> String?, fileExists: (String) -> Bool) -> [ReapplyAction] {
    records.compactMap { r in
        guard connected.contains(r.displayUUID), currentPath(r.displayUUID) != r.shutterPath,
              fileExists(r.shutterPath) else { return nil }
        return ReapplyAction(displayUUID: r.displayUUID, path: r.shutterPath)
    }
}
