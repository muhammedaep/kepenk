import AppKit

/// Güncellemeden sonraki ilk açılışta bir kez gösterilen "Yenilikler" penceresi.
/// Metin, uygulamaya derlemede kopyalanan CHANGELOG.md'nin bu sürüme ait bölümünden gelir.
final class WhatsNewWindow: NSObject, NSWindowDelegate {
    private var panel: NSPanel?

    static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Bu sürümün maddeleri (uygulamanın diliyle); CHANGELOG yoksa boş.
    static func items(lang: Lang) -> [String] {
        guard let url = Bundle.main.url(forResource: "CHANGELOG", withExtension: "md"),
              let md = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return changelogSection(md, version: currentVersion, lang: lang)
    }

    var isShown: Bool { panel?.isVisible ?? false }

    /// Maddeler boşsa bir şey göstermez ve false döner.
    @discardableResult
    func show(lang: Lang) -> Bool {
        let items = Self.items(lang: lang)
        guard !items.isEmpty else { return false }
        if let panel { panel.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return true }

        let title = NSTextField(labelWithString: L(.whatsNewTitle, Self.currentVersion))
        title.font = .systemFont(ofSize: 17, weight: .semibold)

        let body = NSTextField(wrappingLabelWithString: items.map { "•  " + $0 }.joined(separator: "\n\n"))
        body.font = .systemFont(ofSize: 13)
        body.preferredMaxLayoutWidth = 420

        let ok = NSButton(title: L(.ok), target: self, action: #selector(close))
        ok.keyEquivalent = "\r"
        ok.bezelStyle = .rounded

        let stack = NSStackView(views: [title, body, ok])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.edgeInsets = NSEdgeInsets(top: 22, left: 24, bottom: 20, right: 24)
        stack.setCustomSpacing(20, after: body)
        ok.translatesAutoresizingMaskIntoConstraints = false

        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 468, height: 200),
                        styleMask: [.titled, .closable], backing: .buffered, defer: false)
        p.title = L(.whatsNew).replacingOccurrences(of: "…", with: "")
        p.isReleasedWhenClosed = false
        p.delegate = self
        p.contentView = stack
        NSLayoutConstraint.activate([
            body.widthAnchor.constraint(equalToConstant: 420),
            ok.trailingAnchor.constraint(equalTo: stack.trailingAnchor, constant: -24),
        ])
        p.layoutIfNeeded()
        p.setContentSize(stack.fittingSize)
        p.center()
        panel = p
        NSApp.activate(ignoringOtherApps: true)
        p.makeKeyAndOrderFront(nil)
        return true
    }

    @objc private func close() { panel?.close() }

    func windowWillClose(_ notification: Notification) { panel = nil }
}
