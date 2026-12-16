import AppKit
import QuartzCore

// MARK: - Tam ekran kepenk penceresi

final class OverlayWindow: NSWindow {
    let shutterView: ShutterView
    let screenFrame: NSRect
    let screenKey: ScreenKey

    init(screen: NSScreen, controller: ShutterController) {
        screenFrame = screen.frame
        screenKey = OverlayWindow.key(of: screen)
        shutterView = ShutterView(frame: NSRect(origin: .zero, size: screen.frame.size), controller: controller)
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        setFrame(screen.frame, display: false)
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        contentView = shutterView
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    static func key(of screen: NSScreen) -> ScreenKey {
        let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return ScreenKey(id: n?.uint32Value ?? 0, frame: screen.frame)
    }
}

// MARK: - Katmanlı kepenk

/// Her lamel ayrı bir katman; parlama ve gölge için üstünde iki ince katman var.
private final class SlatLayer: CALayer {
    let paint = CALayer()                    // grafiti dilimi: dokunun üstünde, parlama/gölgenin altında
    let glint = CALayer()
    let shade = CALayer()

    override init() {
        super.init()
        paint.contentsGravity = .resize
        paint.isHidden = true
        addSublayer(paint)
        glint.backgroundColor = NSColor.white.cgColor
        shade.backgroundColor = NSColor.black.cgColor
        addSublayer(glint)
        addSublayer(shade)
        contentsGravity = .resize
    }
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError() }
}

final class ShutterView: NSView {
    weak var controller: ShutterController?
    private let geo = ThemeArt.geo

    private let shadowLayer = CAGradientLayer()
    private let shutterClip = CALayer()      // kutunun altında kalan bölge; lameller bunun içinde
    private let textLayer = CALayer()
    private let barLayer = CALayer()
    private let railL = CALayer()
    private let railR = CALayer()
    private let boxLayer = CALayer()
    private var slats: [SlatLayer] = []
    private var slatImage: CGImage?
    private let barPaint = CALayer()
    private var paintSheet: CGImage?

    init(frame: NSRect, controller: ShutterController?) {
        self.controller = controller
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
        shutterClip.masksToBounds = true
        shadowLayer.colors = [NSColor.black.withAlphaComponent(0.5).cgColor, NSColor.clear.cgColor]
        shadowLayer.startPoint = CGPoint(x: 0.5, y: 1)
        shadowLayer.endPoint = CGPoint(x: 0.5, y: 0)
        for l in [railL, railR, barLayer, boxLayer, textLayer] { l.contentsGravity = .resize }
        railR.transform = CATransform3DMakeScale(-1, 1, 1)
        barPaint.contentsGravity = .resize
        barPaint.isHidden = true
        barLayer.addSublayer(barPaint)
        shutterClip.addSublayer(textLayer)
        [shadowLayer, shutterClip, barLayer, railL, railR, boxLayer].forEach { layer!.addSublayer($0) }
    }

    required init?(coder: NSCoder) { fatalError() }

    private var scale: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    // MARK: Tema ve yazı

    func setTheme(_ t: ThemeID, note: String? = nil) {
        let s = scale, W = bounds.width
        slatImage = ThemeArt.slatTexture(t, width: 8, scale: s)
        slats.forEach { $0.contents = slatImage }
        barLayer.contents = ThemeArt.barImage(t, width: W, scale: s)
        boxLayer.contents = ThemeArt.boxImage(t, width: W, scale: s)
        let rail = ThemeArt.railImage(t, scale: s)
        railL.contents = rail
        railR.contents = rail
        setText(t, note: note)
        [barLayer, boxLayer, railL, railR, textLayer].forEach { $0.contentsScale = s }
    }

    func setText(_ t: ThemeID, note: String? = nil) {
        textLayer.contents = ThemeArt.faceText(t, size: bounds.size, scale: scale, note: note)
    }

    /// Grafiti boya tabakası (nil → grafiti yok). Her lamel kendi dilimini gösterir.
    func setPaint(_ sheet: CGImage?) {
        paintSheet = sheet
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for l in slats.map(\.paint) + [barPaint] {
            l.contents = sheet
            l.isHidden = sheet == nil
            l.contentsScale = scale
        }
        CATransaction.commit()
    }

    private func cg(_ r: UnitRect) -> CGRect { CGRect(x: r.x, y: r.y, width: r.w, height: r.h) }

    // MARK: Yerleşimi uygula

    func apply(_ l: ShutterLayout) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let W = bounds.width, H = bounds.height, rw = ThemeArt.railWidth
        let barY = CGFloat(l.barY), boxBottom = CGFloat(l.boxBottomY)
        let visible = boxBottom < H

        boxLayer.isHidden = !visible
        boxLayer.frame = CGRect(x: 0, y: boxBottom, width: W, height: CGFloat(geo.boxHeight))

        let shutterShown = visible && barY < boxBottom - 0.5
        [shutterClip, barLayer, railL, railR, shadowLayer].forEach { $0.isHidden = !shutterShown }

        // Kepenk bölgesi: kutunun altı, iki ray arası
        shutterClip.frame = CGRect(x: rw, y: 0, width: W - 2 * rw, height: max(0, boxBottom))
        textLayer.frame = CGRect(x: -rw, y: barY, width: W, height: H)

        while slats.count < l.slats.count {
            let s = SlatLayer()
            s.contents = slatImage
            s.contentsScale = scale
            s.paint.contents = paintSheet
            s.paint.isHidden = paintSheet == nil
            shutterClip.insertSublayer(s, at: UInt32(slats.count))
            slats.append(s)
        }
        let slatH = CGFloat(geo.slatHeight), innerW = W - 2 * rw
        let faceH = Double(H) - geo.boxHeight
        for (i, s) in slats.enumerated() {
            guard i < l.slats.count else { s.isHidden = true; continue }
            let p = l.slats[i]
            s.isHidden = false
            s.frame = CGRect(x: 0, y: CGFloat(p.y), width: innerW, height: slatH)
            s.paint.frame = CGRect(x: 0, y: 0, width: innerW, height: slatH)
            s.paint.contentsRect = cg(slatSlice(index: i, faceHeight: faceH, geo: geo))
            s.glint.frame = CGRect(x: 0, y: slatH * 0.45, width: innerW, height: slatH * 0.3)
            s.glint.opacity = Float(p.glint)
            s.shade.frame = s.bounds
            s.shade.opacity = Float(p.shade)
        }

        barLayer.frame = CGRect(x: 0, y: barY, width: W, height: CGFloat(geo.barHeight))
        barPaint.frame = CGRect(x: rw, y: 0, width: innerW, height: CGFloat(geo.barHeight))
        barPaint.contentsRect = cg(barSlice(faceHeight: faceH, geo: geo))
        let railH = max(0, boxBottom - CGFloat(l.railBottomY))
        railL.frame = CGRect(x: 0, y: CGFloat(l.railBottomY), width: rw, height: railH)
        railR.frame = CGRect(x: W - rw, y: CGFloat(l.railBottomY), width: rw, height: railH)
        shadowLayer.frame = CGRect(x: 0, y: barY - 26, width: W, height: 26)
        shadowLayer.isHidden = !shutterShown || barY <= 0.5
        CATransaction.commit()
    }

    // MARK: Kapalıyken etkileşim

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with e: NSEvent) {
        if controller?.isGraffitiEditing == true { return }   // düzenleme yüzeyi olaylarını kendisi alır
        if e.clickCount >= 2 { controller?.open(); return }
        if let s = window?.screen { controller?.beginDrag(on: s) }
    }
    override func mouseDragged(with e: NSEvent) {
        if controller?.isGraffitiEditing == true { return }
        controller?.updateDrag()
    }
    override func mouseUp(with e: NSEvent) {
        if controller?.isGraffitiEditing == true { return }
        controller?.endDrag()
    }
    override func keyDown(with e: NSEvent) {
        if controller?.isGraffitiEditing == true { return }
        controller?.open()
    }
}
