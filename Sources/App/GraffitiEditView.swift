import AppKit
import QuartzCore

/// Kepenk üstündeki grafiti düzenleme yüzeyi. Koordinatlar: görünüm = ekran noktaları (alttan),
/// kepenk yüzü (rw, 0)'dan başlar.
final class GraffitiEditView: NSView {
    private let library: GraffitiLibrary
    private weak var controller: ShutterController?
    var onFinish: ((_ save: Bool) -> Void)?

    private(set) var collage: GraffitiCollage
    private var history = GraffitiHistory()
    private(set) var changed = false
    private var selectedID: UUID?

    private let faceW: Double, faceH: Double
    private let rw = Double(ThemeArt.railWidth)
    private var fit: FaceFit { FaceFit(refAspect: collage.refAspect, faceWidth: faceW, faceHeight: faceH) }

    private let selection = CAShapeLayer()
    private let dragLayer = CALayer()
    private let toolbar = NSVisualEffectView()
    private var deleteButton: NSButton!

    private enum Mode { case none, move(dx: Double, dy: Double), resize(Corner), rotate(start: PieceFrame, angle0: Double) }
    private var mode = Mode.none
    private var gestureStart: PieceFrame?
    private var gestureAngle = 0.0
    private var interactionBefore: GraffitiCollage?   // etkileşim başındaki hâl (geri alma için)
    private var interactionTouched = false             // gerçekten bir şey değişti mi

    /// Oturum bitti (Bitti, Vazgeç, kesinti): gecikmeli işler artık bir şey yapmaz.
    private var isLive: Bool { window != nil && onFinish != nil }

    init(frame: NSRect, library: GraffitiLibrary, controller: ShutterController) {
        self.library = library
        self.controller = controller
        let face = ThemeArt.faceSize(screen: frame.size)
        faceW = Double(face.width); faceH = Double(face.height)
        collage = library.collage.forEditing
        super.init(frame: frame)
        wantsLayer = true
        layer = CALayer()
        dragLayer.isHidden = true
        dragLayer.contentsGravity = .resize
        dragLayer.opacity = 0.92
        layer!.addSublayer(dragLayer)
        selection.fillColor = nil
        selection.strokeColor = NSColor.controlAccentColor.cgColor
        selection.lineWidth = 1.5
        selection.lineDashPattern = [6, 4]
        selection.shadowColor = NSColor.black.cgColor
        selection.shadowOpacity = 0.5
        selection.shadowRadius = 1.5
        selection.shadowOffset = .zero
        layer!.addSublayer(selection)
        buildToolbar()
        registerForDraggedTypes([.fileURL])
        updateChrome()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Araç çubuğu

    private func buildToolbar() {
        toolbar.material = .hudWindow
        toolbar.blendingMode = .withinWindow
        toolbar.state = .active
        toolbar.wantsLayer = true
        toolbar.layer?.cornerRadius = 12
        func button(_ s: S, _ sel: Selector) -> NSButton {
            let b = NSButton(title: L(s), target: self, action: sel)
            b.bezelStyle = .rounded
            return b
        }
        deleteButton = button(.graffitiDelete, #selector(deleteSelected))
        let done = button(.graffitiDone, #selector(doneTapped))
        done.keyEquivalent = "\r"
        let row = NSStackView(views: [button(.graffitiAdd, #selector(addTapped)), deleteButton,
                                      button(.graffitiCancel, #selector(cancelTapped)), done])
        row.spacing = 8
        let hint = NSTextField(labelWithString: L(.graffitiHint))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        let stack = NSStackView(views: [row, hint])
        stack.orientation = .vertical
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        toolbar.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: toolbar.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: toolbar.trailingAnchor),
            stack.topAnchor.constraint(equalTo: toolbar.topAnchor),
            stack.bottomAnchor.constraint(equalTo: toolbar.bottomAnchor),
        ])
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toolbar)
        NSLayoutConstraint.activate([
            toolbar.centerXAnchor.constraint(equalTo: centerXAnchor),
            toolbar.topAnchor.constraint(equalTo: topAnchor, constant: CGFloat(ThemeArt.geo.boxHeight) + 16),
        ])
    }

    // MARK: Yardımcılar

    private func facePoint(_ e: NSEvent) -> (x: Double, y: Double) {
        let p = convert(e.locationInWindow, from: nil)
        return (Double(p.x) - rw, Double(p.y))
    }

    private var selectedIndex: Int? { collage.pieces.firstIndex { $0.id == selectedID } }

    private func frameOfSelected() -> PieceFrame? {
        selectedIndex.map { fit.frame(of: collage.pieces[$0]) }
    }

    private func setSelected(_ f: PieceFrame) {
        guard let i = selectedIndex else { return }
        touchInteraction()
        let c = clamped(f, faceWidth: faceW, faceHeight: faceH)
        collage.pieces[i] = fit.piece(collage.pieces[i], from: c)
        changed = true
    }

    private func record() { history.push(collage) }

    /// Seçim çerçevesi, köşe tutamakları ve sürüklenen parçanın düz katmanı.
    private func updateChrome() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        deleteButton?.isEnabled = selectedID != nil
        if let f = frameOfSelected() {
            let path = CGMutablePath()
            let cs = corners(f)
            let order: [Corner] = [.bl, .br, .tr, .tl]
            path.addLines(between: order.map { CGPoint(x: cs[$0]!.x + rw, y: cs[$0]!.y) })
            path.closeSubpath()
            for k in order {
                let c = cs[k]!
                path.addRect(CGRect(x: c.x + rw - 5, y: c.y - 5, width: 10, height: 10))
            }
            selection.path = path
            selection.isHidden = false
            if !dragLayer.isHidden, let i = selectedIndex {
                dragLayer.contents = library.image(for: collage.pieces[i])
                dragLayer.bounds = CGRect(x: 0, y: 0, width: f.w, height: f.h)
                dragLayer.position = CGPoint(x: f.cx + rw, y: f.cy)
                dragLayer.setAffineTransform(CGAffineTransform(rotationAngle: f.rotation))
            }
        } else {
            selection.isHidden = true
            dragLayer.isHidden = true
        }
        CATransaction.commit()
    }

    /// Etkileşim başlar. `before`: öne almadan önceki hâl.
    private func beginInteraction(before: GraffitiCollage) {
        interactionBefore = before
        interactionTouched = false
        updateChrome()
    }

    /// İlk gerçek değişiklikte: parça boya tabakasından çıkar, düz katman olarak izler.
    private func touchInteraction() {
        guard interactionBefore != nil, !interactionTouched else { return }
        interactionTouched = true
        dragLayer.isHidden = false
        controller?.refreshPaint(collage, excluding: selectedID)
    }

    /// Etkileşim biter: değişiklik varsa geçmişe eklenir ve boya tabakası yeniden işlenir.
    private func endInteraction() {
        mode = .none
        guard let before = interactionBefore else { return }
        interactionBefore = nil
        history.record(before: before, after: collage)
        guard before != collage else { return }
        controller?.refreshPaint(collage) { [weak self] in
            self?.dragLayer.isHidden = true
            self?.updateChrome()
        }
    }

    private func repaint() {
        dragLayer.isHidden = true
        updateChrome()
        controller?.refreshPaint(collage)
    }

    // MARK: Fare

    override func mouseDown(with e: NSEvent) {
        window?.makeFirstResponder(self)
        let p = facePoint(e)
        if let f = frameOfSelected(), let k = hitCorner(f, x: p.x, y: p.y, radius: 12) {
            // ⌘ + köşe: döndür. Köşe: büyüt (⌥ basılıysa merkezden).
            mode = e.modifierFlags.contains(.command) ? .rotate(start: f, angle0: atan2(p.y - f.cy, p.x - f.cx)) : .resize(k)
            beginInteraction(before: collage)
            return
        }
        guard let i = hitPiece(collage, fit: fit, x: p.x, y: p.y) else {
            selectedID = nil
            updateChrome()
            return
        }
        selectedID = collage.pieces[i].id
        let before = collage
        let wasTop = i == collage.pieces.count - 1
        if !wasTop { collage = bringToFront(collage, index: i); changed = true }
        let f = fit.frame(of: collage.pieces[collage.pieces.count - 1])
        mode = .move(dx: f.cx - p.x, dy: f.cy - p.y)
        beginInteraction(before: before)
    }

    override func mouseDragged(with e: NSEvent) {
        guard let f = frameOfSelected() else { return }
        let p = facePoint(e)
        switch mode {
        case .move(let dx, let dy):
            var n = f; n.cx = p.x + dx; n.cy = p.y + dy
            setSelected(n)
        case .resize(let k):
            setSelected(e.modifierFlags.contains(.option)
                ? resizedFromCenter(f, toX: p.x, toY: p.y, minWidth: graffitiMinWidth)
                : resized(f, corner: k, toX: p.x, toY: p.y, minWidth: graffitiMinWidth))
        case .rotate(let start, let a0):
            var base = f; base.rotation = start.rotation
            setSelected(rotated(base, by: atan2(p.y - f.cy, p.x - f.cx) - a0, snap: e.modifierFlags.contains(.shift)))
        case .none:
            return
        }
        updateChrome()
    }

    override func mouseUp(with e: NSEvent) {
        if case .none = mode { return }
        endInteraction()
    }

    /// Trackpad iki parmak döndürme.
    override func rotate(with e: NSEvent) {
        guard let f = frameOfSelected() else { return }
        if e.phase == .began || gestureStart == nil {
            gestureStart = f
            gestureAngle = 0
            beginInteraction(before: collage)
        }
        gestureAngle += Double(e.rotation) * .pi / 180
        if let s = gestureStart {
            setSelected(rotated(s, by: gestureAngle, snap: e.modifierFlags.contains(.shift)))
            updateChrome()
        }
        if e.phase == .ended || e.phase == .cancelled {
            gestureStart = nil
            endInteraction()
        }
    }

    // MARK: Klavye

    override func keyDown(with e: NSEvent) {
        let cmd = e.modifierFlags.contains(.command)
        switch e.keyCode {
        case 51, 117: deleteSelected()                       // Delete, ileri sil
        case 53: cancelTapped()                              // Esc
        case 36, 76: doneTapped()                            // Return, Enter
        default:
            if cmd, e.charactersIgnoringModifiers?.lowercased() == "z" { undo() } else { super.keyDown(with: e) }
        }
    }

    private func undo() {
        guard let prev = history.undo() else { NSSound.beep(); return }
        collage = prev
        changed = true
        if selectedIndex == nil { selectedID = nil }
        repaint()
    }

    @objc private func deleteSelected() {
        guard let i = selectedIndex else { return }
        record()
        collage.pieces.remove(at: i)
        selectedID = nil
        changed = true
        repaint()
    }

    // MARK: Ekleme

    @objc private func addTapped() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        // runModal panelin seviyesini sıfırlıyor: panel açıkken kepengi normal seviyeye indir.
        let overlay = window, oldLevel = overlay?.level
        overlay?.level = .normal
        let result = panel.runModal()
        if let oldLevel { overlay?.level = oldLevel }
        overlay?.makeKeyAndOrderFront(nil)
        guard result == .OK, isLive else { return }
        add(panel.urls, at: nil)
    }

    /// Dosyaları içe alır. `point` verilirse (bırakma) parçalar oraya, yoksa ortaya dizilir.
    private func add(_ urls: [URL], at point: (x: Double, y: Double)?) {
        guard !urls.isEmpty, isLive else { return }   // panel açıkken oturum bittiyse içe alma
        var failed: [String] = []
        var limitHit = false
        var added: [(file: String, aspect: Double)] = []
        for u in urls {
            if collage.pieces.count + added.count >= graffitiMaxPieces { limitHit = true; break }
            do { added.append(try library.importImage(at: u)) }
            catch GraffitiLibrary.ImportError.limit { limitHit = true; break }
            catch { failed.append(u.lastPathComponent) }
        }
        if !added.isEmpty {
            record()
            for (i, a) in added.enumerated() {
                var f = newPiecePlacement(count: added.count, index: i, aspect: a.aspect, faceWidth: faceW, faceHeight: faceH)
                if let point {
                    f.cx = point.x + (f.cx - faceW / 2)
                    f.cy = point.y + (f.cy - faceH / 2)
                    f = clamped(f, faceWidth: faceW, faceHeight: faceH)
                }
                let base = GraffitiPiece(id: UUID(), file: a.file, cx: 0, cy: 0, width: 0, aspect: a.aspect, rotation: 0)
                collage.pieces.append(fit.piece(base, from: f))
                selectedID = base.id
            }
            changed = true
            repaint()
        }
        var lines: [String] = []
        if !failed.isEmpty { lines.append(L(.graffitiImportFailed, failed.joined(separator: ", "))) }
        if limitHit { lines.append(L(.graffitiLimit, graffitiMaxPieces)) }
        if !lines.isEmpty {
            let a = NSAlert()
            a.messageText = L(.graffitiSection)
            a.informativeText = lines.joined(separator: "\n\n")
            a.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
            a.runModal()
        }
        window?.makeFirstResponder(self)
    }

    // MARK: Sürükle-bırak

    private func fileURLs(_ info: NSDraggingInfo) -> [URL] {
        (info.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                                             options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        fileURLs(sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = fileURLs(sender)
        guard !urls.isEmpty else { return false }
        let p = convert(sender.draggingLocation, from: nil)
        DispatchQueue.main.async { self.add(urls, at: (Double(p.x) - self.rw, Double(p.y))) }
        return true
    }

    // MARK: Bitir

    @objc private func doneTapped() { onFinish?(true) }

    @objc private func cancelTapped() {
        guard changed else { onFinish?(false); return }
        let a = NSAlert()
        a.messageText = L(.graffitiSaveChanges)
        a.addButton(withTitle: L(.graffitiSave))
        a.addButton(withTitle: L(.graffitiDiscard))
        a.addButton(withTitle: L(.cancel))
        a.window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        switch a.runModal() {
        case .alertFirstButtonReturn: onFinish?(true)
        case .alertSecondButtonReturn: onFinish?(false)
        default: window?.makeFirstResponder(self)
        }
    }

    /// Kaydedilecek kolaj: bu ekranın yüzüne göre.
    var collageToSave: GraffitiCollage { rebased(collage, faceWidth: faceW, faceHeight: faceH) }
}
