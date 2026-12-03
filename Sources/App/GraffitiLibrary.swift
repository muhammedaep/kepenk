import AppKit
import ImageIO
import UniformTypeIdentifiers

/// Kullanıcının grafiti kolajı: kayıt, resim önbelleği, içe alma.
final class GraffitiLibrary {
    /// KEPENK_GRAFFITI_DIR: deneme için ayrı kolaj klasörü (kullanıcının kolajına dokunmaz).
    static let shared = GraffitiLibrary(store: GraffitiStore(dir: ProcessInfo.processInfo.environment["KEPENK_GRAFFITI_DIR"]
        .map { URL(fileURLWithPath: $0) } ?? FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Kepenk/Graffiti")))

    let store: GraffitiStore
    private var saved: GraffitiCollage
    private var cache: [String: CGImage] = [:]
    private let lock = NSLock()            // boya tabakası arka planda çizilirken önbellek
    var onChange: (() -> Void)?

    init(store: GraffitiStore) {
        self.store = store
        saved = store.load()
    }

    /// Dosyası eksik parçalar çıkarılmış kolaj.
    var collage: GraffitiCollage { store.existing(saved) }

    func image(for p: GraffitiPiece) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        if let img = cache[p.file] { return img }
        guard let src = CGImageSourceCreateWithURL(store.url(for: p) as CFURL, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        cache[p.file] = img
        return img
    }

    enum ImportError: Error { case unreadable(String), tooLarge(String), limit }

    /// Resmi PNG olarak kopyalar (uzun kenar ≤ 2048 px, saydamlık korunur).
    func importImage(at url: URL) throws -> (file: String, aspect: Double) {
        let name = url.lastPathComponent
        if saved.pieces.count >= graffitiMaxPieces { throw ImportError.limit }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > graffitiMaxFileBytes { throw ImportError.tooLarge(name) }
        let opts: [CFString: Any] = [
            kCGImageSourceThumbnailMaxPixelSize: 2048,
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
              img.width > 0, img.height > 0 else { throw ImportError.unreadable(name) }
        try? FileManager.default.createDirectory(at: store.dir, withIntermediateDirectories: true)
        let file = UUID().uuidString + ".png"
        let out = store.dir.appendingPathComponent(file)
        guard let dst = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ImportError.unreadable(name)
        }
        CGImageDestinationAddImage(dst, img, nil)
        guard CGImageDestinationFinalize(dst) else { throw ImportError.unreadable(name) }
        lock.lock(); cache[file] = img; lock.unlock()
        return (file, Double(img.height) / Double(img.width))
    }

    /// Kolajı kaydeder, artık dosyaları siler, değişikliği bildirir.
    func commit(_ c: GraffitiCollage) {
        saved = c
        store.save(c)
        store.removeOrphans(keeping: c)
        lock.lock()
        let keep = Set(c.pieces.map(\.file))
        cache = cache.filter { keep.contains($0.key) }
        lock.unlock()
        onChange?()
    }

    /// Düzenlemeden vazgeçilince: oturumda içe alınan, kayıtta olmayan dosyaları siler.
    func discardUnsaved() {
        store.removeOrphans(keeping: saved)
        let keep = Set(saved.pieces.map(\.file))
        lock.lock()
        cache = cache.filter { keep.contains($0.key) }
        lock.unlock()
    }

    func setVisible(_ v: Bool) {
        var c = saved
        c.visible = v
        commit(c)
    }

    func removeAll() {
        var c = saved
        c.pieces = []
        commit(c)
    }

    var isVisible: Bool { saved.visible }
}
