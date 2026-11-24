import Foundation

/// Kilit öncesi bir ekranın duvar kâğıdı değişikliğinin kaydı.
struct WallpaperRecord: Codable, Equatable {
    let displayUUID: String
    let originalPath: String
    let backupPath: String?
    let shutterPath: String
}

enum RestoreAction: Equatable {
    case restore(displayUUID: String, path: String)
    case skipChanged(displayUUID: String)       // başka biri değiştirmiş, dokunma
    case keepPending(displayUUID: String)       // ekran bağlı değil, sonra dene
    case dropUnrestorable(displayUUID: String)  // ne orijinal ne yedek var
}

/// Duvar kâğıdı güvenle kaydedilip geri yüklenebilir mi?
func canCapture(path: String?, fileExists: (String) -> Bool) -> Bool {
    guard let path else { return false }
    if path.contains("idleassetsd") { return false }
    if (path as NSString).pathExtension.lowercased() == "mov" { return false }
    return fileExists(path)
}

/// Yakalanacak duvar kâğıdı yolu. Duvar kâğıdı uygulamaları (ör. Unsplash) resmi değiştirince eski dosyayı
/// silebilir, macOS ise eski yolu bildirmeye devam eder. O zaman klasörde tek bir resim varsa gerçek duvar kâğıdı odur.
/// Birden çok resim varsa hangisi olduğu bilinemez → nil (ekran atlanır).
func resolveCapturePath(reported: String?, fileExists: (String) -> Bool, listDir: (String) -> [String]) -> String? {
    if canCapture(path: reported, fileExists: fileExists) { return reported }
    guard let reported, canCapture(path: reported, fileExists: { _ in true }) else { return nil }
    let dir = (reported as NSString).deletingLastPathComponent
    let images: Set<String> = ["jpg", "jpeg", "png", "heic", "tif", "tiff", "webp"]
    let candidates = listDir(dir).filter { images.contains(($0 as NSString).pathExtension.lowercased()) }
    guard candidates.count == 1 else { return nil }
    let path = (dir as NSString).appendingPathComponent(candidates[0])
    return fileExists(path) ? path : nil
}

/// confirmMismatch false iken uyuşmazlık kesin sayılmaz: macOS duvar kâğıdını birkaç saniye eski okuyabilir,
/// bu yüzden kayıt bir sonraki geçişte tekrar denenmek üzere tutulur.
func planRestore(records: [WallpaperRecord], connected: Set<String>,
                 currentPath: (String) -> String?, fileExists: (String) -> Bool,
                 confirmMismatch: Bool = true) -> [RestoreAction] {
    records.map { r in
        guard connected.contains(r.displayUUID) else { return .keepPending(displayUUID: r.displayUUID) }
        guard let current = currentPath(r.displayUUID) else { return .keepPending(displayUUID: r.displayUUID) }
        guard current == r.shutterPath else {
            return confirmMismatch ? .skipChanged(displayUUID: r.displayUUID) : .keepPending(displayUUID: r.displayUUID)
        }
        if fileExists(r.originalPath) { return .restore(displayUUID: r.displayUUID, path: r.originalPath) }
        if let b = r.backupPath, fileExists(b) { return .restore(displayUUID: r.displayUUID, path: b) }
        return .dropUnrestorable(displayUUID: r.displayUUID)
    }
}

/// Bekleyen geri yüklemeleri diske yazar ki çökme/yeniden başlatmadan sonra da geri yüklenebilsin.
/// Paket kimliğinden bağımsız olsun diye UserDefaults değil, Application Support'taki bir dosya kullanılır.
/// `legacy`: eski sürümlerin UserDefaults'a yazdığı "pendingWallpapers" verisi; ilk okumada dosyaya taşınır.
struct PendingWallpapers {
    private let fileURL: URL
    private let legacy: KeyValueStore?
    private let legacyKey = "pendingWallpapers"

    init(fileURL: URL, legacy: KeyValueStore?) {
        self.fileURL = fileURL
        self.legacy = legacy
    }

    func load() -> [WallpaperRecord] {
        if let data = try? Data(contentsOf: fileURL) {
            return (try? JSONDecoder().decode([WallpaperRecord].self, from: data)) ?? []
        }
        guard let data = legacy?.object(forKey: legacyKey) as? Data,
              let records = try? JSONDecoder().decode([WallpaperRecord].self, from: data) else { return [] }
        if save(records) { legacy?.removeObject(forKey: legacyKey) }   // yalnızca dosyaya yazıldıysa
        return records
    }

    /// Başarılıysa true.
    @discardableResult
    func save(_ records: [WallpaperRecord]) -> Bool {
        if records.isEmpty {
            try? FileManager.default.removeItem(at: fileURL)
            return !FileManager.default.fileExists(atPath: fileURL.path)
        }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(records) else { return false }
        return (try? data.write(to: fileURL, options: .atomic)) != nil
    }
}

/// Temizlikte silinecek dosyalar: bekleyen kayıtta olmayan ve hiçbir ekranın duvar kâğıdı olmayanlar.
func filesToDelete(candidates: [String], keep: Set<String>, inUse: Set<String>) -> [String] {
    candidates.filter { !keep.contains($0) && !inUse.contains($0) }
}
