import AppKit

// MARK: - Üstteki çekme tutamağı

final class HandleWindow: NSPanel {
    init(screen: NSScreen, controller: ShutterController) {
        let size = NSSize(width: 110, height: 16)
        // Çentikli ekranda çentiğin, çentiksiz ekranda menü çubuğunun hemen altından sarkar
        let topInset = CGFloat(handleTopOffset(safeAreaTop: Double(screen.safeAreaInsets.top),
                                               menuBarHeight: Double(screen.frame.maxY - screen.visibleFrame.maxY)))
        let frame = NSRect(x: screen.frame.midX - size.width / 2,
                           y: screen.frame.maxY - topInset - size.height,
                           width: size.width, height: size.height)
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        setFrame(frame, display: false)
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 2)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]   // tam ekran uygulamalarda görünmez
        contentView = HandleView(frame: NSRect(origin: .zero, size: size), controller: controller)
    }

    override var canBecomeKey: Bool { false }
}

final class HandleView: NSView {
    weak var controller: ShutterController?
    private var hover = false { didSet { needsDisplay = true } }
    private var dragging = false { didSet { needsDisplay = true } }
    private var pull = PullGesture()
    private var lastScroll: TimeInterval = 0

    init(frame: NSRect, controller: ShutterController) {
        self.controller = controller
        super.init(frame: frame)
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect, .cursorUpdate],
                                       owner: self, userInfo: nil))
        toolTip = L(.handleTip)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func cursorUpdate(with event: NSEvent) { NSCursor.openHand.set() }
    override func mouseEntered(with e: NSEvent) { hover = true; NSCursor.openHand.set() }
    override func mouseExited(with e: NSEvent) { hover = false; if !dragging { NSCursor.arrow.set() } }

    override func mouseDown(with e: NSEvent) {
        dragging = true
        NSCursor.closedHand.set()
        if let s = window?.screen { controller?.beginDrag(on: s) }
    }
    override func mouseDragged(with e: NSEvent) { controller?.updateDrag() }
    override func mouseUp(with e: NSEvent) {
        dragging = false
        controller?.endDrag()
        NSCursor.arrow.set()
    }

    /// İki parmakla aşağı çekme: kepenk iner, ardından not penceresi açılır.
    override func scrollWheel(with e: NSEvent) {
        // Trackpad: hareket başında sıfırla. Fare tekerleği (fazsız): 0.5 sn duraklamadan sonra yeni hareket.
        if e.phase == .began || (e.phase.isEmpty && e.momentumPhase.isEmpty && e.timestamp - lastScroll > 0.5) { pull.reset() }
        lastScroll = e.timestamp
        if !e.momentumPhase.isEmpty { return }       // savurma ataleti sayılmaz
        if pull.feed(deltaY: Double(e.scrollingDeltaY), inverted: e.isDirectionInvertedFromDevice) {
            controller?.closeForNote()
        }
        if e.phase == .ended || e.phase == .cancelled { pull.reset() }
    }

    override func draw(_ dirtyRect: NSRect) {
        let active = hover || dragging
        let a: CGFloat = active ? 1 : 0.6
        let w: CGFloat = active ? 86 : 64
        let rect = NSRect(x: (bounds.width - w) / 2, y: 3, width: w, height: 9)
        let path = NSBezierPath(roundedRect: rect, xRadius: 4.5, yRadius: 4.5)
        NSGradient(starting: NSColor(calibratedRed: 0.77, green: 0.79, blue: 0.84, alpha: a),
                   ending: NSColor(calibratedRed: 0.34, green: 0.35, blue: 0.37, alpha: a))!.draw(in: path, angle: -90)
        NSColor.black.withAlphaComponent(0.6 * a).setStroke()
        path.lineWidth = 1
        path.stroke()
        NSColor.black.withAlphaComponent(0.45 * a).setFill()
        for i in -3...3 {
            NSRect(x: bounds.midX + CGFloat(i) * 6 - 0.5, y: rect.minY + 2.5, width: 1, height: rect.height - 5).fill()
        }
    }
}
