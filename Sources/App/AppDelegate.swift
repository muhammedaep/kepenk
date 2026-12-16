import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let settings = Settings(store: UserDefaults.standard)
    private lazy var controller = ShutterController(settings: settings, sound: ShutterSound(settings: settings))
    private lazy var lockManager = LockManager(settings: settings)
    private var warnedLockFailure = false
    private lazy var noteWindow = NoteWindowController()
    private lazy var settingsWindow = SettingsWindowController(settings: settings, controller: controller,
                                                               onHandleChange: { [weak self] in self?.rebuildHandles() },
                                                               onAwakeChange: { [weak self] in self?.updateAwake() },
                                                               updater: updater,
                                                               onGraffitiEdit: { [weak self] in self?.graffitiEditor.begin() })
    private var screenSaverRunning = false
    private lazy var updater = Updater(isAllowed: { [weak self] in
        guard let self else { return false }
        return updatesAllowed(phase: self.controller.phase, screenLocked: LockManager.isScreenLocked(),
                              screenSaverRunning: self.screenSaverRunning)
    })
    private let awake = AwakeManager()
    private let menu = NSMenu()
    private var handles: [HandleWindow] = []
    private var idleTimer: Timer?
    private let whatsNew = WhatsNewWindow()
    private var whatsNewPending = false
    private lazy var graffitiEditor: GraffitiEditor = {
        let e = GraffitiEditor(controller: controller, library: .shared)
        e.onActiveChange = { [weak self, weak e] in
            guard let self, let e else { return }
            if e.isActive { self.handles.forEach { $0.orderOut(nil) } } else { self.rebuildHandles() }
        }
        return e
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Daha önce açıldı mı? (1.0.0 ilk açılışta AppleLanguages yazıyordu; eski paket kimliğinde de ayar olabilir.)
        let ownDomain = UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "") ?? [:]
        let legacyDomain = UserDefaults.standard.persistentDomain(forName: legacyDefaultsDomain) ?? [:]
        let priorLaunch = !ownDomain.isEmpty || !legacyDomain.isEmpty
        // Paket kimliği app.kepenk.Kepenk → io.github.muhammedaep.kepenk: ayarları bir kez taşı.
        if let old = UserDefaults(suiteName: legacyDefaultsDomain) {
            migrateSettings(from: old, to: UserDefaults.standard, keys: settingsKeys, marker: "migratedFromAppKepenk")
        }
        UserDefaults.standard.removeObject(forKey: "showClock")   // saat kaldırıldı (1.1)
        setupStatusItem()
        controller.rebuildOverlays()
        controller.sound.warmUp()
        lockManager.restorePendingWallpapers()   // önceki çalışmada kilitliyken kapandıysa
        lockManager.onUnlock = { [weak self] in self?.controller.open() }
        controller.onClosed = { [weak self] in self?.shutterSettled() }
        controller.onPhaseChange = { [weak self] in
            guard let self else { return }
            self.updateAwake()
            if self.controller.phase == .open {
                self.updater.allowedStateChanged()
                self.showWhatsNewIfPending()
            }
            if self.controller.phase != .closed {
                self.lockManager.cancelPendingLock()
                if self.noteWindow.isShown { self.noteWindow.dismiss() }
            }
        }
        updateAwake()
        // Sparkle ve sistem pencereleri uygulamanın dilini izlesin (ilk açılışta Türkçe).
        if UserDefaults.standard.persistentDomain(forName: Bundle.main.bundleIdentifier ?? "")?["AppleLanguages"] == nil {
            UserDefaults.standard.set([settings.language.rawValue], forKey: "AppleLanguages")
        }
        rebuildHandles()
        let current = WhatsNewWindow.currentVersion
        if shouldShowWhatsNew(lastSeen: settings.lastSeenVersion, current: current, priorLaunch: priorLaunch) {
            whatsNewPending = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.showWhatsNewIfPending() }
        } else if settings.lastSeenVersion == nil {
            settings.lastSeenVersion = current        // ilk kurulum: yenilik yok
        }
        _ = updater   // Sparkle'ı başlat (zamanlanmış denetim)
        let dnc = DistributedNotificationCenter.default()
        dnc.addObserver(forName: .init("com.apple.screensaver.didstart"), object: nil, queue: .main) { [weak self] _ in
            self?.screenSaverRunning = true
        }
        dnc.addObserver(forName: .init("com.apple.screensaver.didstop"), object: nil, queue: .main) { [weak self] _ in
            self?.screenSaverRunning = false
            self?.updater.allowedStateChanged()
        }
        dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { [weak self] _ in
            self?.updater.allowedStateChanged()
            self?.showWhatsNewIfPending()
        }

        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)

        idleTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.checkIdle() }

        if CommandLine.arguments.contains("--note-now") {   // deneme: iki parmakla çekme akışı, kilitlemez
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.controller.closeForNote(trial: true) }
        }
        if CommandLine.arguments.contains("--graffiti-now") {   // deneme: düzenleme modu
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.graffitiEditor.begin() }
        }
        if CommandLine.arguments.contains("--close-now") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.controller.close(trial: true) }
        }
    }

    /// Güncellemeden sonra bir kez: kepenk açık ve ekran kilitsizken.
    private func showWhatsNewIfPending() {
        guard whatsNewPending, controller.phase == .open, !LockManager.isScreenLocked(),
              !graffitiEditor.isActive, !noteWindow.isShown else { return }
        whatsNewPending = false
        settings.lastSeenVersion = WhatsNewWindow.currentVersion
        whatsNew.show(lang: settings.language)
    }

    @objc private func screensChanged() {
        lockManager.screensChanged()
        controller.rebuildOverlays()
        rebuildHandles()
        noteWindow.screensChanged()   // kepenk pencereleri yeniden kuruldu; not penceresi üstte ve odakta kalsın
    }

    /// Kepenk oturdu. İki parmakla indirildiyse önce not yazılır, kilit ondan sonra.
    private func shutterSettled() {
        if graffitiEditor.isActive { return graffitiEditor.shutterSettled() }   // kilit ve not yok
        guard controller.awaitingNote else { return lockIfNeeded() }
        noteWindow.show(overShutter: true, onDrop: { [weak self] note in
            self?.controller.attachNote(note)
            self?.lockIfNeeded()
        }, onCancel: { [weak self] in
            self?.controller.attachNote(nil)
            self?.lockIfNeeded()
        })
    }

    private func lockIfNeeded() {
        guard settings.lockOnClose, !controller.isTrialRun, !lockManager.didInitiateLock else { return }
        lockManager.lock(theme: settings.theme, note: controller.note) { [weak self] result in
            guard let self, case .failed(let reason) = result, !self.warnedLockFailure else { return }
            self.warnedLockFailure = true
            let a = NSAlert()
            a.messageText = L(.lockFailedTitle)
            a.informativeText = L(.lockFailedBody, reason)
            a.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
            a.runModal()
        }
    }

    private func rebuildHandles() {
        handles.forEach { $0.orderOut(nil) }
        handles = []
        guard settings.showHandle, !graffitiEditor.isActive else { return }
        handles = NSScreen.screens.map { s in
            let h = HandleWindow(screen: s, controller: controller)
            h.orderFrontRegardless()
            return h
        }
    }

    /// Ekran koruyucu davranışı: belirli süre hiç girdi yoksa kepenk kendiliğinden iner.
    private func checkIdle() {
        guard !graffitiEditor.isActive else { return }
        guard let anyInput = CGEventType(rawValue: ~0) else { return }
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        let onConsole = (session?["kCGSSessionOnConsoleKey"] as? Bool) ?? true
        if shouldIdleClose(idleSeconds: idle, minutes: settings.idleMinutes, phase: controller.phase,
                           displaySleepPrevented: { AwakeManager.othersPreventDisplaySleep() },
                           keepAwake: settings.keepAwake, screenLocked: LockManager.isScreenLocked(),
                           onConsole: onConsole) {
            controller.close()
        }
    }

    // MARK: - Menü çubuğu

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menu.delegate = self
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// Sol tık: Uyanık Tut aç/kapa. Sağ tık ya da ⌥/⌃ tık: menü.
    @objc private func statusClicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.option) == true || e?.modifierFlags.contains(.control) == true {
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            toggleAwake()
        }
    }

    @objc private func toggleAwake() {
        settings.keepAwake.toggle()
        updateAwake()
    }

    private func updateAwake() {
        awake.apply(awakeAssertions(keepAwake: settings.keepAwake, awakeWhileClosed: settings.awakeWhileClosed,
                                    phase: controller.phase))
        statusItem?.button?.image = AwakeManager.statusIcon(awake: settings.keepAwake)
        statusItem?.button?.toolTip = settings.keepAwake ? L(.statusTipOn)
                                                         : L(.statusTipOff)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let aw = item(L(.keepAwake), #selector(toggleAwake))
        aw.state = settings.keepAwake ? .on : .off
        menu.addItem(aw)
        menu.addItem(.separator())
        menu.addItem(item(L(.closeShutter), #selector(closeNow)))
        menu.addItem(item(L(.noteAndClose), #selector(noteAndClose)))
        menu.addItem(item(L(.graffitiEdit), #selector(editGraffiti)))
        menu.addItem(.separator())
        let prefs = item(L(.settings), #selector(openSettings))
        prefs.keyEquivalent = ","
        menu.addItem(prefs)
        menu.addItem(item(L(.checkForUpdates), #selector(checkForUpdates)))
        if !WhatsNewWindow.items(lang: settings.language).isEmpty {
            menu.addItem(item(L(.whatsNew), #selector(showWhatsNew)))
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: L(.quit), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
        it.target = self
        return it
    }

    @objc private func closeNow() { controller.close() }
    @objc private func noteAndClose() {
        noteWindow.show { [weak self] note in
            // Pencere kapanıp önceki uygulamaya dönülmeden kepenk insin diye kısa gecikme
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self?.controller.close(note: note) }
        }
    }
    @objc private func editGraffiti() {
        // Menü kapanıp imleç yerine otursun diye kısa gecikme
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.graffitiEditor.begin() }
    }
    @objc private func showWhatsNew() { whatsNew.show(lang: settings.language) }
    @objc private func checkForUpdates() { updater.checkNow() }
    @objc private func openSettings() { settingsWindow.show() }
}
