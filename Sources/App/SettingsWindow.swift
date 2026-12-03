import AppKit
import ServiceManagement

/// Tek sayfalık ayarlar penceresi. Her değişiklik anında kaydedilir ve uygulanır.
final class SettingsWindowController: NSWindowController {
    private let settings: Settings
    private let controller: ShutterController
    private let onHandleChange: () -> Void
    private let onAwakeChange: () -> Void
    private let updater: Updater
    private let onGraffitiEdit: () -> Void
    private var awakeBox: NSButton?
    private var themeButtons: [ThemeID: NSButton] = [:]
    private let idleOptions = [0, 1, 2, 5, 10, 15, 30]

    init(settings: Settings, controller: ShutterController, onHandleChange: @escaping () -> Void,
         onAwakeChange: @escaping () -> Void, updater: Updater, onGraffitiEdit: @escaping () -> Void) {
        self.settings = settings
        self.controller = controller
        self.onHandleChange = onHandleChange
        self.onAwakeChange = onAwakeChange
        self.updater = updater
        self.onGraffitiEdit = onGraffitiEdit
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 560, height: 710),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = L(.settingsTitle)
        w.isReleasedWhenClosed = false
        super.init(window: w)
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    func show() {
        refreshThemeSelection()
        awakeBox?.state = settings.keepAwake ? .on : .off
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: - Kurulum

    private func build() {
        guard let content = window?.contentView else { return }

        // Görünüm kartları
        let cards = NSStackView()
        cards.orientation = .horizontal
        cards.spacing = 14
        for t in ThemeID.allCases {
            let img = NSImage(cgImage: ThemeArt.preview(t, size: CGSize(width: 150, height: 94)), size: NSSize(width: 150, height: 94))
            let b = NSButton(title: t.name(appLanguage), image: img, target: self, action: #selector(themePicked(_:)))
            b.imagePosition = .imageAbove
            b.isBordered = false
            b.wantsLayer = true
            b.layer?.cornerRadius = 10
            b.layer?.borderWidth = 3
            b.tag = ThemeID.allCases.firstIndex(of: t)!
            b.setAccessibilityLabel(L(.appearanceAX, t.name(appLanguage)))
            themeButtons[t] = b
            cards.addArrangedSubview(b)
        }

        let lock = checkbox(L(.lockOnClose), settings.lockOnClose, #selector(lockToggled(_:)))

        let idle = NSPopUpButton()
        for m in idleOptions { idle.addItem(withTitle: m == 0 ? L(.idleOff) : L(.idleMinutes, m)) }
        idle.selectItem(at: idleOptions.firstIndex(of: settings.idleMinutes) ?? 3)
        idle.target = self
        idle.action = #selector(idlePicked(_:))

        let volume = NSSlider(value: settings.volume, minValue: 0, maxValue: 1, target: self, action: #selector(volumeChanged(_:)))
        volume.isContinuous = true
        volume.widthAnchor.constraint(equalToConstant: 200).isActive = true

        let awake = checkbox(L(.keepAwakeLong), settings.keepAwake, #selector(awakeToggled(_:)))
        awakeBox = awake
        let awakeClosed = checkbox(L(.awakeWhileClosed), settings.awakeWhileClosed, #selector(awakeClosedToggled(_:)))

        let clock = checkbox(L(.showClock), settings.showClock, #selector(clockToggled(_:)))
        let handle = checkbox(L(.showHandle), settings.showHandle, #selector(handleToggled(_:)))
        let login = checkbox(L(.launchAtLogin), SMAppService.mainApp.status == .enabled, #selector(loginToggled(_:)))

        let langPopup = NSPopUpButton()
        langPopup.addItems(withTitles: ["Türkçe", "English"])
        langPopup.selectItem(at: settings.language == .tr ? 0 : 1)
        langPopup.target = self
        langPopup.action = #selector(languagePicked(_:))
        let langNote = NSTextField(labelWithString: L(.languageNote))
        langNote.font = .systemFont(ofSize: 11)
        langNote.textColor = .secondaryLabelColor
        let langRow = NSStackView(views: [langPopup, langNote])
        langRow.spacing = 10

        let autoCheck = checkbox(L(.autoCheck), updater.automaticallyChecks, #selector(autoCheckToggled(_:)))
        let autoInstall = checkbox(L(.autoInstall), updater.automaticallyDownloads, #selector(autoInstallToggled(_:)))
        let info = Bundle.main.infoDictionary
        let version = NSTextField(labelWithString: L(.versionLabel, info?["CFBundleShortVersionString"] as? String ?? "?",
                                                     info?["CFBundleVersion"] as? String ?? "?"))
        version.textColor = .secondaryLabelColor
        let checkNow = NSButton(title: L(.checkNow), target: self, action: #selector(checkNowPressed))
        let versionRow = NSStackView(views: [version, checkNow])
        versionRow.spacing = 12

        let graffitiEdit = NSButton(title: L(.graffitiEditButton), target: self, action: #selector(graffitiEditPressed))
        let graffitiClear = NSButton(title: L(.graffitiClearAll), target: self, action: #selector(graffitiClearPressed))
        graffitiClear.isEnabled = !GraffitiLibrary.shared.collage.pieces.isEmpty
        let graffitiRow = NSStackView(views: [graffitiEdit, graffitiClear])
        graffitiRow.spacing = 10
        let graffitiShow = checkbox(L(.graffitiShow), GraffitiLibrary.shared.isVisible, #selector(graffitiShowToggled(_:)))

        let grid = NSGridView(views: [
            [label(L(.appearance)), cards],
            [label(L(.language)), langRow],
            [NSGridCell.emptyContentView, lock],
            [label(L(.sleep)), awake],
            [NSGridCell.emptyContentView, awakeClosed],
            [label(L(.idleClose)), idle],
            [label(L(.sound)), volume],
            [NSGridCell.emptyContentView, clock],
            [NSGridCell.emptyContentView, handle],
            [NSGridCell.emptyContentView, login],
            [label(L(.graffitiSection)), graffitiRow],
            [NSGridCell.emptyContentView, graffitiShow],
            [label(L(.updates)), autoCheck],
            [NSGridCell.emptyContentView, autoInstall],
            [NSGridCell.emptyContentView, versionRow],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.row(at: 0).yPlacement = .top
        grid.row(at: 0).bottomPadding = 10
        grid.columnSpacing = 14
        grid.rowSpacing = 10

        let test = NSButton(title: L(.tryShutter), target: self, action: #selector(tryShutter))
        test.bezelColor = .controlAccentColor
        let testHint = NSTextField(labelWithString: L(.tryHint))
        testHint.font = .systemFont(ofSize: 11)
        testHint.textColor = .secondaryLabelColor

        for v in [grid, test, testHint] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -20),
            test.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            test.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -18),
            test.topAnchor.constraint(greaterThanOrEqualTo: grid.bottomAnchor, constant: 16),
            testHint.trailingAnchor.constraint(equalTo: test.leadingAnchor, constant: -10),
            testHint.centerYAnchor.constraint(equalTo: test.centerYAnchor),
        ])
        refreshThemeSelection()
    }

    private func label(_ s: String) -> NSTextField {
        let l = NSTextField(labelWithString: s)
        l.alignment = .right
        return l
    }

    private func checkbox(_ title: String, _ on: Bool, _ action: Selector) -> NSButton {
        let b = NSButton(checkboxWithTitle: title, target: self, action: action)
        b.state = on ? .on : .off
        return b
    }

    private func refreshThemeSelection() {
        for (t, b) in themeButtons {
            let selected = t == settings.theme
            b.layer?.borderColor = selected ? NSColor.controlAccentColor.cgColor : NSColor.clear.cgColor
            b.font = selected ? .boldSystemFont(ofSize: 12) : .systemFont(ofSize: 12)
        }
    }

    // MARK: - Eylemler

    @objc private func themePicked(_ sender: NSButton) {
        settings.theme = ThemeID.allCases[sender.tag]
        refreshThemeSelection()
        controller.applyTheme()
    }

    @objc private func autoCheckToggled(_ sender: NSButton) { updater.automaticallyChecks = sender.state == .on }
    @objc private func autoInstallToggled(_ sender: NSButton) { updater.automaticallyDownloads = sender.state == .on }
    @objc private func checkNowPressed() { updater.checkNow() }

    @objc private func languagePicked(_ sender: NSPopUpButton) {
        let lang: Lang = sender.indexOfSelectedItem == 0 ? .tr : .en
        guard lang != settings.language else { return }
        settings.language = lang
        // Sparkle kendi pencerelerinin dilini AppleLanguages'tan seçer (yeniden açılışta).
        UserDefaults.standard.set([lang.rawValue], forKey: "AppleLanguages")
        controller.applyTheme()   // kepenkteki tarih
        rebuild()
    }

    /// Dil değişince pencereyi yeni metinlerle baştan kur.
    private func rebuild() {
        window?.contentView?.subviews.forEach { $0.removeFromSuperview() }
        themeButtons = [:]
        window?.title = L(.settingsTitle)
        build()
        awakeBox?.state = settings.keepAwake ? .on : .off
    }

    @objc private func awakeToggled(_ sender: NSButton) {
        settings.keepAwake = sender.state == .on
        onAwakeChange()
    }
    @objc private func awakeClosedToggled(_ sender: NSButton) {
        settings.awakeWhileClosed = sender.state == .on
        onAwakeChange()
    }
    @objc private func lockToggled(_ sender: NSButton) { settings.lockOnClose = sender.state == .on }
    @objc private func idlePicked(_ sender: NSPopUpButton) { settings.idleMinutes = idleOptions[sender.indexOfSelectedItem] }
    @objc private func volumeChanged(_ sender: NSSlider) { settings.volume = sender.doubleValue }

    @objc private func clockToggled(_ sender: NSButton) {
        settings.showClock = sender.state == .on
        controller.applyTheme()
    }

    @objc private func handleToggled(_ sender: NSButton) {
        settings.showHandle = sender.state == .on
        onHandleChange()
    }

    @objc private func loginToggled(_ sender: NSButton) {
        let svc = SMAppService.mainApp
        do {
            if sender.state == .on { try svc.register() } else { try svc.unregister() }
        } catch {
            sender.state = svc.status == .enabled ? .on : .off
            let a = NSAlert()
            a.messageText = L(.loginFailTitle)
            a.informativeText = L(.loginFailBody, error.localizedDescription)
            a.beginSheetModal(for: window!)
        }
    }

    @objc private func graffitiEditPressed() {
        window?.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.onGraffitiEdit() }
    }

    @objc private func graffitiClearPressed() {
        let a = NSAlert()
        a.messageText = L(.graffitiClearConfirm)
        a.addButton(withTitle: L(.graffitiClearAll))
        a.addButton(withTitle: L(.cancel))
        a.beginSheetModal(for: window!) { [weak self] r in
            guard r == .alertFirstButtonReturn else { return }
            GraffitiLibrary.shared.removeAll()
            self?.rebuild()
        }
    }

    @objc private func graffitiShowToggled(_ b: NSButton) {
        GraffitiLibrary.shared.setVisible(b.state == .on)
    }

    @objc private func tryShutter() {
        window?.orderOut(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.controller.close(trial: true) }
    }
}
