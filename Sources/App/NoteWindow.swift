import AppKit

/// "Not Bırak ve İndir…" penceresi: çok satırlı not, İptal / İndir (⌘↩).
final class NoteWindowController: NSWindowController, NSTextViewDelegate, NSWindowDelegate {
    private let textView = NSTextView()
    private let counter = NSTextField(labelWithString: "")
    private var onDrop: ((String?) -> Void)?
    private var onCancel: (() -> Void)?
    private var finished = false
    private var idleTimer: Timer?
    /// Kepenk inikken açılan pencere bu kadar saniye hiç girdi almazsa yazılanla kapanır (unutulan not → Mac açık kalmasın).
    private let idleTimeout = Double(ProcessInfo.processInfo.environment["KEPENK_NOTE_TIMEOUT"] ?? "") ?? 60
    private let hint = NSTextField(labelWithString: "")
    private let drop = NSButton(title: "", target: nil, action: nil)

    init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 250),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = L(.noteTitle)
        w.isReleasedWhenClosed = false
        super.init(window: w)
        w.delegate = self
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        guard let content = window?.contentView else { return }

        hint.font = .systemFont(ofSize: 12)
        hint.lineBreakMode = .byWordWrapping
        hint.maximumNumberOfLines = 2
        hint.preferredMaxLayoutWidth = 348
        hint.textColor = .secondaryLabelColor

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        textView.isRichText = false
        textView.font = NSFont(name: "Noteworthy-Bold", size: 17) ?? .systemFont(ofSize: 15)
        textView.textColor = NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.48, alpha: 1)
        textView.delegate = self
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.autoresizingMask = [.width]
        scroll.documentView = textView

        counter.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        counter.textColor = .secondaryLabelColor

        let cancel = NSButton(title: L(.cancel), target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"
        drop.target = self
        drop.action = #selector(dropPressed)
        drop.bezelStyle = .rounded
        drop.keyEquivalent = "\r"
                drop.bezelColor = .controlAccentColor

        for v in [hint, scroll, counter, cancel, drop] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            hint.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
            hint.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            scroll.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            scroll.bottomAnchor.constraint(equalTo: drop.topAnchor, constant: -12),
            drop.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            drop.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14),
            cancel.trailingAnchor.constraint(equalTo: drop.leadingAnchor, constant: -8),
            cancel.centerYAnchor.constraint(equalTo: drop.centerYAnchor),
            counter.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            counter.centerYAnchor.constraint(equalTo: drop.centerYAnchor),
        ])
        updateCounter()
    }

    /// onDrop: normalize edilmiş not (boşsa nil) ile çağrılır. onCancel: İptal, Esc ya da pencereyi kapatma.
    /// overShutter: kepenk zaten inik; pencere kepengin üstünde açılır, düğme "Yapıştır" olur.
    func show(overShutter: Bool = false, onDrop: @escaping (String?) -> Void, onCancel: (() -> Void)? = nil) {
        self.onDrop = onDrop
        self.onCancel = onCancel
        finished = false
        hint.stringValue = overShutter ? L(.noteHintOver)
                                       : L(.noteHintMenu)
        drop.title = overShutter ? L(.noteAttach) : L(.noteDrop)
        window?.level = overShutter ? NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1) : .normal
        window?.collectionBehavior = overShutter ? [.canJoinAllSpaces, .fullScreenAuxiliary] : []
        textView.string = ""
        updateCounter()
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(textView)
        idleTimer?.invalidate()
        idleTimer = nil
        if overShutter { restartIdleTimer() }
    }

    private func restartIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: idleTimeout, repeats: false) { [weak self] _ in
            self?.dropPressed()
        }
    }

    /// Geri çağrı yapmadan kapat (ör. kepenk bu arada açıldı).
    func dismiss() {
        finished = true
        close()
    }

    /// Ekran düzeni değişti (ör. kapak kapandı): pencere kaybolan ekranda kalmasın, yeniden kurulan
    /// kepenk pencerelerinin üstünde ve odakta olsun.
    func screensChanged() {
        guard isShown, let window else { return }
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.orderFrontRegardless()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(textView)
    }

    /// Ekran değişikliği ve kilit sırasında kapanan pencere WindowServer'da görüntü olarak kalabiliyor:
    /// önce açıkça ekrandan kaldır, kısa süre sonra bir kez daha.
    override func close() {
        window?.orderOut(nil)
        super.close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.window?.isVisible != true else { return }
            self.window?.orderOut(nil)
        }
    }

    var isShown: Bool { window?.isVisible == true }

    func windowWillClose(_ notification: Notification) {
        idleTimer?.invalidate()
        idleTimer = nil
        guard !finished else { return }
        finished = true
        onCancel?()
    }

    /// Enter notu kaydeder; Shift+Enter (ya da ⌥+Enter) alt satıra geçer.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.insertNewline(_:)) else { return false }
        if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
            textView.insertNewlineIgnoringFieldEditor(nil)
        } else {
            dropPressed()
        }
        return true
    }

    func textDidChange(_ notification: Notification) {
        updateCounter()
        if idleTimer != nil { restartIdleTimer() }
    }

    private func updateCounter() {
        let lines = textView.string.split(separator: "\n", omittingEmptySubsequences: false).count
        counter.stringValue = L(.noteCounter, textView.string.count, noteMaxChars, min(lines, 99), noteMaxLines)
        let over = textView.string.count > noteMaxChars || lines > noteMaxLines
        counter.textColor = over ? .systemRed : .secondaryLabelColor
    }

    @objc private func cancelPressed() { close() }

    @objc private func dropPressed() {
        let note = normalizeNote(textView.string)
        finished = true
        close()
        onDrop?(note)
    }
}
