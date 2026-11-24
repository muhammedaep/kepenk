import AppKit
import Sparkle

/// Sparkle güncelleyicisi. Kepenk inikken, ekran kilitliyken ya da ekran koruyucu çalışırken
/// zamanlanmış denetim, güncelleme penceresi ve yeniden başlatma ertelenir; izin gelince serbest bırakılır.
final class Updater: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    private let isAllowed: () -> Bool
    private var controller: SPUStandardUpdaterController!
    private var pendingShow = false
    private var pendingRelaunch: (() -> Void)?

    init(isAllowed: @escaping () -> Bool) {
        self.isAllowed = isAllowed
        super.init()
        // Geliştirme derlemesinde SUPublicEDKey yer tutucudur; Sparkle başlatılırsa "güncelleyici başlatılamadı" uyarısı çıkar.
        controller = SPUStandardUpdaterController(startingUpdater: Self.hasPublicKey, updaterDelegate: self, userDriverDelegate: self)
    }

    /// Info.plist'teki SUPublicEDKey geçerli bir Ed25519 açık anahtarı mı (base64, 32 bayt)?
    static var hasPublicKey: Bool {
        guard let k = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
              let d = Data(base64Encoded: k) else { return false }
        return d.count == 32
    }

    var automaticallyChecks: Bool {
        get { controller.updater.automaticallyChecksForUpdates }
        set { controller.updater.automaticallyChecksForUpdates = newValue }
    }

    var automaticallyDownloads: Bool {
        get { controller.updater.automaticallyDownloadsUpdates }
        set { controller.updater.automaticallyDownloadsUpdates = newValue }
    }

    var canCheck: Bool { controller.updater.canCheckForUpdates }

    /// Kullanıcının başlattığı denetim (menü ya da Ayarlar): her zaman serbest.
    func checkNow() {
        guard Self.hasPublicKey else { NSSound.beep(); return }
        NSApp.activate(ignoringOtherApps: true)
        controller.checkForUpdates(nil)
    }

    /// Kepenk açıldı / kilit açıldı / ekran koruyucu bitti: ertelenenleri serbest bırak.
    func allowedStateChanged() {
        guard isAllowed() else { return }
        if let relaunch = pendingRelaunch {
            pendingRelaunch = nil
            relaunch()
            return
        }
        if pendingShow {
            pendingShow = false
            controller.updater.checkForUpdates()   // ertelenmiş güncellemeyi öne getirir
        }
    }

    // MARK: - SPUUpdaterDelegate

    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        guard updateCheck == .updatesInBackground, !isAllowed() else { return }
        throw NSError(domain: "Kepenk", code: 1, userInfo: [NSLocalizedDescriptionKey: "Shutter is down"])
    }

    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
                 untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        guard !isAllowed() else { return false }
        pendingRelaunch = installHandler
        return true
    }

    // MARK: - SPUStandardUserDriverDelegate

    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        if isAllowed() { return true }
        pendingShow = true
        return false
    }
}
