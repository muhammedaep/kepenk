import AppKit
import QuartzCore

/// Fizik modelini ekran yenilemesine bağlar, pencereleri ve uygulama etkinliğini yönetir.
final class ShutterController: NSObject {
    private let settings: Settings
    let sound: ShutterSound
    private var physics: ShutterPhysics
    private var overlays: [OverlayWindow] = []
    private var dragScreen: NSScreen?
    private var previousApp: NSRunningApplication?
    private var renderedMinute = -1
    private var clockTimer: Timer?

    private var link: AnyObject?          // CADisplayLink (macOS 14+) ya da Timer
    private var lastTick: CFTimeInterval = 0
    private let debugFrames = CommandLine.arguments.contains("--debug-frames")
    private var frameCount = 0
    private var droppedFrames = 0

    var phase: ShutterPhase { physics.phase }
    var onClosed: (() -> Void)?
    var onPhaseChange: (() -> Void)?
    private var lastPhase: ShutterPhase = .open
    var isTrialRun = false
    /// Tek seferlik A4 not; kepenk tamamen açılınca silinir.
    private(set) var note: String?
    /// İki parmakla indirildi: kepenk oturunca not penceresi açılacak, kilit nottan sonra.
    private(set) var awaitingNote = false
    /// Grafiti düzenlemesi sürerken: kepenk yalnızca bu ekranda iner.
    private(set) var graffitiFrame: NSRect?
    var isGraffitiEditing: Bool { graffitiFrame != nil }
    /// Düzenleme sırasında kepenk tamamen kalktı ya da ekranlar değişti.
    var onGraffitiEnded: (() -> Void)?

    /// Görünen kepenkler: düzenlemede yalnızca düzenlenen ekran.
    private var activeOverlays: [OverlayWindow] {
        guard let f = graffitiFrame else { return overlays }
        return overlays.filter { $0.screenFrame == f }
    }
    var graffitiOverlay: OverlayWindow? { graffitiFrame == nil ? nil : activeOverlays.first }

    init(settings: Settings, sound: ShutterSound) {
        self.settings = settings
        self.sound = sound
        let h = NSScreen.main?.frame.height ?? 900
        physics = ShutterPhysics(travel: Double(h) - ThemeArt.geo.boxHeight)
        super.init()
        GraffitiLibrary.shared.onChange = { [weak self] in self?.refreshPaint() }
    }

    // MARK: - Pencereler

    func rebuildOverlays() {
        let interruptedEdit = isGraffitiEditing
        if interruptedEdit {           // ekranlar değişti: düzenleme kaydedilmeden kapanır
            graffitiFrame = nil
            onGraffitiEnded?()
        }
        let wasAnimating = link != nil
        stopLink()
        overlays.forEach { $0.orderOut(nil) }
        overlays = NSScreen.screens.map { OverlayWindow(screen: $0, controller: self) }
        applyTheme()
        if physics.phase != .open {
            overlays.forEach {
                $0.ignoresMouseEvents = physics.phase != .closed
                $0.orderFrontRegardless()
            }
            // Oturmuş kepenkte animasyonu yeniden başlatma: settledClosed tekrar çalışıp kilidi yeniden denemesin,
            // yalnızca klavye odağını yeni pencereye ver. Çarpma sonrası sarsıntı sürüyorsa (kapalı ama oturmamış)
            // animasyon devam etmeli; yoksa settledClosed hiç çalışmaz: kilit yok, ses motoru durmaz.
            switch overlayRebuildAction(phase: physics.phase, wasAnimating: wasAnimating) {
            case .focusOnly: focusOverlay()
            case .animate: startLink()
            case .nothing: break
            }
            if interruptedEdit { open() }
        }
        render()
    }

    func applyTheme() {
        let now = Date()
        overlays.forEach { $0.shutterView.setTheme(settings.theme, showClock: settings.showClock, date: now, note: note) }
        renderedMinute = Self.minute(of: now)
        refreshPaint()
    }

    private var paintGeneration = 0

    /// Grafiti boya tabakasını her ekran için arka planda çizer. `collage` nil → kayıtlı kolaj.
    /// `excluding`: düzenlemede sürüklenen parça (düz katman olarak ayrıca gösterilir).
    func refreshPaint(_ collage: GraffitiCollage? = nil, excluding: UUID? = nil, done: (() -> Void)? = nil) {
        paintGeneration += 1
        let gen = paintGeneration
        let lib = GraffitiLibrary.shared
        let c = collage ?? lib.collage
        let theme = settings.theme
        let jobs = overlays.map { o in (o, ThemeArt.faceSize(screen: o.frame.size), o.backingScaleFactor) }
        DispatchQueue.global(qos: .userInitiated).async {
            let sheets = jobs.map { ThemeArt.paintSheet(c, lib: lib, theme: theme, face: $0.1, scale: $0.2, excluding: excluding) }
            DispatchQueue.main.async { [weak self] in
                guard let self, gen == self.paintGeneration else { return }
                for (job, sheet) in zip(jobs, sheets) { job.0.shutterView.setPaint(sheet) }
                done?()
            }
        }
    }

    private static func minute(of d: Date) -> Int { Int(d.timeIntervalSince1970 / 60) }

    private func refreshClockIfNeeded() {
        let now = Date()
        guard Self.minute(of: now) != renderedMinute else { return }
        renderedMinute = Self.minute(of: now)
        overlays.forEach { $0.shutterView.setText(settings.theme, showClock: settings.showClock, date: now, note: note) }
    }

    private func showOverlays() {
        refreshClockIfNeeded()
        let front = NSWorkspace.shared.frontmostApplication
        if front != NSRunningApplication.current { previousApp = front }
        activeOverlays.forEach { $0.orderFrontRegardless() }
    }

    // MARK: - Sürükleme

    private func pointsFromTop(on screen: NSScreen) -> Double {
        Double(screen.frame.maxY - NSEvent.mouseLocation.y)
    }

    func beginDrag(on screen: NSScreen) {
        sound.wake()
        if physics.phase == .open { showOverlays() }
        dragScreen = screen
        physics.travel = Double(screen.frame.height) - ThemeArt.geo.boxHeight
        physics.beginDrag(y: pointsFromTop(on: screen), time: CACurrentMediaTime())
        startLink()
    }

    func updateDrag() {
        guard let s = dragScreen else { return }
        physics.drag(y: pointsFromTop(on: s), time: CACurrentMediaTime())
    }

    func endDrag() {
        physics.release(time: CACurrentMediaTime())
        dragScreen = nil
    }

    // MARK: - Dış komutlar

    /// Grafiti düzenlemesi: deneme olarak (kilitsiz) yalnızca verilen ekranda iner.
    func closeForGraffiti(on screen: NSScreen) {
        guard physics.phase == .open else { return }
        graffitiFrame = screen.frame
        isTrialRun = true
        sound.wake()
        if note != nil {
            note = nil
            let now = Date()
            overlays.forEach { $0.shutterView.setText(settings.theme, showClock: settings.showClock, date: now, note: nil) }
        }
        physics.travel = Double(screen.frame.height) - ThemeArt.geo.boxHeight
        showOverlays()
        physics.requestClose()
        startLink()
    }

    /// Düzenleme bitti (Bitti/Vazgeç): kepenk kalkarken gelen bir indirme isteği normal akışla işlensin.
    func endGraffitiEdit() { graffitiFrame = nil }

    func closeForNote(trial: Bool = false) {
        guard physics.phase == .open || physics.phase == .boxLeaving || physics.phase == .rising else { return }
        awaitingNote = true
        close(trial: trial)
    }

    /// Kepenk inikken notu yapıştırır (nil → notsuz).
    func attachNote(_ newNote: String?) {
        awaitingNote = false
        if debugFrames { NSLog("Kepenk not: %@", newNote.map { $0.debugDescription } ?? "nil") }
        guard physics.phase == .closed, newNote != note else { return }
        note = newNote
        let now = Date()
        overlays.forEach { $0.shutterView.setText(settings.theme, showClock: settings.showClock, date: now, note: newNote) }
    }

    func close(trial: Bool = false, note: String? = nil) {
        guard physics.phase == .open || physics.phase == .boxLeaving || physics.phase == .rising else { return }
        sound.wake()
        isTrialRun = trial
        let newNote = trial ? nil : note
        if newNote != self.note {
            self.note = newNote
            let now = Date()
            overlays.forEach { $0.shutterView.setText(settings.theme, showClock: settings.showClock, date: now, note: newNote) }
        }
        if physics.phase == .open {
            physics.travel = Double(NSScreen.main?.frame.height ?? 900) - ThemeArt.geo.boxHeight
            showOverlays()
        }
        physics.requestClose()
        startLink()
    }

    func open() {
        sound.wake()
        physics.requestOpen()
        startLink()
    }

    // MARK: - Ekran yenilemesi

    private func startLink() {
        guard link == nil else { return }
        lastTick = CACurrentMediaTime()
        frameCount = 0
        droppedFrames = 0
        if #available(macOS 14.0, *), let view = (overlays.first { $0.screen == NSScreen.main } ?? overlays.first)?.shutterView {
            let l = view.displayLink(target: self, selector: #selector(linkFired(_:)))
            l.add(to: .main, forMode: .common)
            link = l
        } else {
            let t = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.tick(expected: 1.0 / 120) }
            RunLoop.main.add(t, forMode: .common)
            link = t
        }
    }

    private func stopLink() {
        if #available(macOS 14.0, *), let l = link as? CADisplayLink { l.invalidate() }
        (link as? Timer)?.invalidate()
        link = nil
        if debugFrames && frameCount > 0 { NSLog("Kepenk kare: %d, düşen: %d", frameCount, droppedFrames) }
    }

    @available(macOS 14.0, *)
    @objc private func linkFired(_ l: CADisplayLink) {
        tick(expected: max(1.0 / 240, l.targetTimestamp - l.timestamp))
    }

    private func tick(expected: Double) {
        let now = CACurrentMediaTime()
        let raw = now - lastTick
        lastTick = now
        frameCount += 1
        if raw > expected * 1.5 && frameCount > 1 {
            droppedFrames += 1
            if debugFrames { NSLog("Kepenk düşen kare: %.1f ms (beklenen %.1f)", raw * 1000, expected * 1000) }
        }

        let events = physics.step(dt: min(raw, 1.0 / 30))
        for e in events {
            let t0 = CACurrentMediaTime()
            switch e {
            case .slatCrossed(let speed): sound.click(speed: speed)
            case .impact(let speed): if speed > 0.3 { sound.clunk(speed: speed) }
            case .closed: finishClosed()
            case .opened: finishOpened()
            }
            let took = CACurrentMediaTime() - t0
            if debugFrames && took > 0.004 { NSLog("Kepenk yavaş olay %@: %.1f ms", String(describing: e), took * 1000) }
        }
        if physics.phase != lastPhase {
            lastPhase = physics.phase
            onPhaseChange?()
        }
        let r0 = CACurrentMediaTime()
        render()
        if debugFrames && CACurrentMediaTime() - r0 > 0.004 { NSLog("Kepenk yavaş render: %.1f ms", (CACurrentMediaTime() - r0) * 1000) }

        if physics.phase == .closed && physics.shake < 0.02 {
            stopLink()
            settledClosed()
        } else if physics.phase == .open {
            stopLink()
        }
    }

    private func render() {
        let time = CACurrentMediaTime()
        for o in overlays {
            let h = Double(o.frame.height)
            let l = layoutShutter(progress: physics.progress, velocity: physics.velocity, shake: physics.shake,
                                  box: physics.box, resting: physics.phase == .closed, time: time, screenHeight: h)
            o.shutterView.apply(l)
        }
    }

    // MARK: - Uç durumlar

    /// Kepenk yere değdi: fare girdisi açılır, sarsıntı sürerken başka bir şey yapılmaz.
    private func finishClosed() {
        activeOverlays.forEach {
            $0.ignoresMouseEvents = false
            $0.orderFrontRegardless()
        }
        startClock()
    }

    /// Sarsıntı bitti, kepenk hareketsiz. Pahalı işler (uygulamayı öne alma, kilit) burada,
    /// çünkü buradaki takılma görünmez.
    private func settledClosed() {
        focusOverlay()
        NSCursor.setHiddenUntilMouseMoves(true)
        sound.sleepSoon()
        onClosed?()
    }

    /// Klavyeyle açılabilsin diye ana ekrandaki kepengi odaklar.
    private func focusOverlay() {
        NSApp.activate(ignoringOtherApps: true)
        let key = graffitiOverlay ?? overlays.first { $0.screen == NSScreen.main } ?? overlays.first
        key?.makeKeyAndOrderFront(nil)
        if let key { key.makeFirstResponder(key.shutterView) }
    }

    private func finishOpened() {
        sound.sleepSoon()
        stopClock()
        overlays.forEach {
            $0.ignoresMouseEvents = true
            $0.orderOut(nil)
        }
        previousApp?.activate(options: [])
        previousApp = nil
        isTrialRun = false
        awaitingNote = false
        if graffitiFrame != nil {
            graffitiFrame = nil
            onGraffitiEnded?()
        }
        if note != nil {
            note = nil
            let now = Date()
            overlays.forEach { $0.shutterView.setText(settings.theme, showClock: settings.showClock, date: now, note: nil) }
        }
    }

    private func startClock() {
        stopClock()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refreshClockIfNeeded() }
        RunLoop.main.add(t, forMode: .common)
        clockTimer = t
    }

    private func stopClock() {
        clockTimer?.invalidate()
        clockTimer = nil
    }
}
