import AppKit
import Darwin

enum LockResult { case locked, failed(String) }

/// Kilitlemeden önce duvar kâğıdını kepenk resmiyle değiştirir, Mac'i kilitler,
/// kilit açılınca duvar kâğıdını güvenle geri yükler.
final class LockManager {
    private let settings: Settings
    private let pending: PendingWallpapers
    private let ws = NSWorkspace.shared
    private let fm = FileManager.default
    private var flow = LockFlow(stage: .idle)
    private var pollTimer: Timer?
    private var lockCompletion: ((LockResult) -> Void)?
    /// Kepenk'in başlattığı bir kilit sürüyor mu (bekleme, doğrulama ya da kilitli)?
    var didInitiateLock: Bool { flow.isActive }
    var onUnlock: (() -> Void)?
    /// Son kilidin teması ve notu: kilitliyken yeni bağlanan ekrana da kepenk konabilsin diye.
    private var lastLock: (theme: ThemeID, note: String?)?

    private lazy var dir: URL = {
        let d = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Kepenk")
        try? fm.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    init(settings: Settings) {
        self.settings = settings
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Kepenk/pending.json")
        self.pending = PendingWallpapers(fileURL: file, legacy: LegacyChainStore())
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.screenUnlocked()
        }
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            self?.pollLock()
        }
    }

    // MARK: - Kilit

    func lock(theme: ThemeID, note: String? = nil, completion: @escaping (LockResult) -> Void) {
        guard let lockFn = Self.lockFunction() else {
            completion(.failed(L(.lockFnMissing)))
            return
        }
        guard !flow.isActive else { return }
        lastLock = (theme, note)
        swapWallpapers(theme: theme, note: note)
        _ = flow.start()
        lockCompletion = completion
        // macOS duvar kâğıdını eşzamansız uygular; büyük (5K) harici ekranlar geç kalır.
        // Hemen kilitlenirse kilit ekranı eski resmi yakalar. Kepenk ekranı zaten kapattığı için bekleme görünmez.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.wallpaperSettleDelay) { [weak self] in
            guard let self, self.flow.settleElapsed(now: CACurrentMediaTime()) == .callLock else { return }
            _ = lockFn()
            self.pollTimer?.invalidate()
            self.pollTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.pollLock() }
        }
    }

    /// Kepenk, kilit öncesi beklemede açıldı: kilitleme, duvar kâğıtlarını geri yükle.
    func cancelPendingLock() {
        guard flow.shutterOpened() == .restoreWallpapers else { return }
        lockCompletion = nil
        restorePendingWallpapers()
    }

    /// Kilit doğrulaması: ~5 sn boyunca yoklanır; geç gelen kilit de kabul edilir.
    private func pollLock() {
        let cmd = flow.poll(now: CACurrentMediaTime(), screenLocked: Self.isScreenLocked())
        if case .verifying = flow.stage { return }
        pollTimer?.invalidate()
        pollTimer = nil
        let done = lockCompletion
        lockCompletion = nil
        switch cmd {
        case .reportFailure:
            restorePendingWallpapers()
            done?(.failed(L(.lockNotShown)))
        default:
            if flow.stage == .locked { done?(.locked) }
        }
    }

    /// Ekran sayısı ve boyutuyla artan bekleme: tek ekran 0.6 sn, her ek ekran +0.6 sn (en fazla 2 sn).
    private static var wallpaperSettleDelay: Double { min(2, 0.6 * Double(max(1, NSScreen.screens.count))) }

    private typealias LockFn = @convention(c) () -> Int32

    /// Kilit işlevi yüklenebiliyor mu (kilitlemeden)? `--self-check` için.
    static var lockAPIAvailable: Bool { lockFunction() != nil }

    private static func lockFunction() -> LockFn? {
        guard let h = dlopen("/System/Library/PrivateFrameworks/login.framework/login", RTLD_LAZY),
              let sym = dlsym(h, "SACLockScreenImmediate") else { return nil }
        return unsafeBitCast(sym, to: LockFn.self)
    }

    static func isScreenLocked() -> Bool {
        let d = CGSessionCopyCurrentDictionary() as? [String: Any]
        return (d?["CGSSessionScreenIsLocked"] as? Bool) ?? ((d?["CGSSessionScreenIsLocked"] as? Int) == 1)
    }

    private func screenUnlocked() {
        // Kullanıcı Mac'i kendisi kilitlediyse (⌃⌘Q) hiçbir şey yapma.
        guard flow.unlocked() == .restoreWallpapers else { return }
        pollTimer?.invalidate()
        pollTimer = nil
        lockCompletion = nil
        restorePendingWallpapers()
        onUnlock?()
    }

    // MARK: - Duvar kâğıdı

    private static func uuid(of screen: NSScreen) -> String? {
        guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
              let cf = CGDisplayCreateUUIDFromDisplayID(n.uint32Value)?.takeRetainedValue() else { return nil }
        return CFUUIDCreateString(nil, cf) as String
    }

    private func swapWallpapers(theme: ThemeID, note: String?) {
        var records = pending.load()     // önceki geri yüklenememiş kayıtlar korunur
        var toSet: [(NSScreen, URL)] = []
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let store = Self.wallpaperStore()

        for screen in NSScreen.screens {
            guard let id = Self.uuid(of: screen), !records.contains(where: { $0.displayUUID == id }) else { continue }
            // Aerial/dinamik duvar kâğıdına dokunma: macOS eski bir resmi bildirir, geri yüklemek videoyu siler.
            guard canSwapWallpaper(provider: store.flatMap { currentWallpaperProvider(store: $0, displayUUID: id) }) else { continue }
            guard let path = resolveCapturePath(reported: ws.desktopImageURL(for: screen)?.path,
                                                fileExists: { self.fm.fileExists(atPath: $0) },
                                                listDir: { (try? self.fm.contentsOfDirectory(atPath: $0)) ?? [] }) else { continue }
            let original = URL(fileURLWithPath: path)

            let backup = dir.appendingPathComponent("backup-\(id).\(original.pathExtension)")
            var backupPath: String?
            if original.standardizedFileURL == backup.standardizedFileURL {
                backupPath = original.path      // kendi üstüne kopyalayıp silme
            } else {
                try? fm.removeItem(at: backup)
                backupPath = (try? fm.copyItem(at: original, to: backup)) != nil ? backup.path : nil
            }

            let s = screen.backingScaleFactor
            let lib = GraffitiLibrary.shared
            let paint = ThemeArt.paintSheet(lib.collage, lib: lib,
                                            face: ThemeArt.faceSize(screen: screen.frame.size), scale: s)
            let img = ThemeArt.closedImage(theme, pixelSize: CGSize(width: screen.frame.width * s, height: screen.frame.height * s),
                                           scale: s, note: note, graffiti: paint)
            let shutter = dir.appendingPathComponent("lock-\(id)-\(stamp).png")
            guard let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]),
                  (try? png.write(to: shutter)) != nil else { continue }

            records.append(WallpaperRecord(displayUUID: id, originalPath: original.path, backupPath: backupPath, shutterPath: shutter.path))
            toSet.append((screen, shutter))
        }

        // Kayıt, duvar kâğıdı değiştirilmeden ÖNCE diske yazılır (çökme güvenliği).
        pending.save(records)
        for (screen, url) in toSet {
            let options = ws.desktopImageOptions(for: screen) ?? [:]
            try? ws.setDesktopImageURL(url, for: screen, options: options)
        }
    }

    private static func wallpaperStore() -> [String: Any]? {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(wallpaperStorePath)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    /// Ekran yapılandırması değişti. Kepenk'in kilidi sürüyorsa (ör. kapak kapandı, yalnızca monitör kaldı)
    /// macOS ya da bir duvar kâğıdı uygulaması resmi geri koymuş olabilir: kepenki yeniden uygula.
    /// Değişiklik birkaç saniyeye yayılabildiği için iki kez denenir.
    func screensChanged() {
        guard didInitiateLock else { return restorePendingWallpapers() }
        for delay in [1.0, 3.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.reapplyShutter() }
        }
    }

    private func reapplyShutter() {
        guard didInitiateLock else { return }
        if let last = lastLock { swapWallpapers(theme: last.theme, note: last.note) }   // yeni bağlanan ekranlar
        var screens: [String: NSScreen] = [:]
        for s in NSScreen.screens { if let id = Self.uuid(of: s) { screens[id] = s } }
        let actions = planReapply(records: pending.load(), connected: Set(screens.keys),
                                  currentPath: { self.ws.desktopImageURL(for: screens[$0]!)?.path },
                                  fileExists: { self.fm.fileExists(atPath: $0) })
        for a in actions {
            guard let screen = screens[a.displayUUID] else { continue }
            let options = ws.desktopImageOptions(for: screen) ?? [:]
            try? ws.setDesktopImageURL(URL(fileURLWithPath: a.path), for: screen, options: options)
        }
    }

    /// Açılışta, kilit açılınca ve ekran yapılandırması değişince çağrılır.
    /// İlk geçişte uyuşmazlıklar kesin sayılmaz (macOS eski değer okuyabilir); 4 sn sonra teyit edilir.
    func restorePendingWallpapers(confirmMismatch: Bool = false) {
        guard !didInitiateLock else { return }   // kilitliyken kepenk resmini kaldırma
        let records = pending.load()
        guard !records.isEmpty else { return }

        var screens: [String: NSScreen] = [:]
        for s in NSScreen.screens { if let id = Self.uuid(of: s) { screens[id] = s } }

        let actions = planRestore(records: records, connected: Set(screens.keys),
                                  currentPath: { self.ws.desktopImageURL(for: screens[$0]!)?.path },
                                  fileExists: { self.fm.fileExists(atPath: $0) },
                                  confirmMismatch: confirmMismatch)
        var remaining: [WallpaperRecord] = []
        for (record, action) in zip(records, actions) {
            switch action {
            case .restore(let id, let path):
                if let screen = screens[id] {
                    var url = URL(fileURLWithPath: path)
                    // Yedekten geri yükleniyorsa, sonraki kilitte üzerine yazılmasın diye ayrı bir ada taşı
                    if path == record.backupPath && path.hasPrefix(dir.path) {
                        let restored = dir.appendingPathComponent("restored-\(id)-\(Int(Date().timeIntervalSince1970)).\(url.pathExtension)")
                        if (try? fm.moveItem(at: url, to: restored)) != nil { url = restored }
                    }
                    let options = ws.desktopImageOptions(for: screen) ?? [:]
                    try? ws.setDesktopImageURL(url, for: screen, options: options)
                }
            case .keepPending:
                remaining.append(record)
            case .skipChanged, .dropUnrestorable:
                break
            }
        }
        pending.save(remaining)

        if !confirmMismatch && remaining.contains(where: { screens[$0.displayUUID] != nil }) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                self?.restorePendingWallpapers(confirmMismatch: true)
            }
        }

        // macOS duvar kâğıdını gecikmeli değiştirir; kullanılmayan dosyaları biraz sonra sil.
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.cleanupFiles() }
    }

    private func cleanupFiles() {
        guard !didInitiateLock else { return }
        let keep = Set(pending.load().flatMap { [$0.shutterPath, $0.backupPath].compactMap { $0 } })
        let inUse = Set(NSScreen.screens.compactMap { ws.desktopImageURL(for: $0)?.standardizedFileURL.path })
        let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        let candidates = files.map { $0.standardizedFileURL.path }.filter {
            let name = ($0 as NSString).lastPathComponent
            return name.hasPrefix("lock-") || name.hasPrefix("backup-") || name.hasPrefix("restored-")
        }
        for path in filesToDelete(candidates: candidates, keep: keep, inUse: inUse) {
            try? fm.removeItem(atPath: path)
        }
    }
}
