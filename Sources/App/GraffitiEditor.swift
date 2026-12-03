import AppKit

/// Grafiti düzenleme oturumu: kepengi kilitsiz indirir, oturunca düzenleme yüzeyini açar,
/// Bitti'de kaydeder; Vazgeç'te ya da kesintide (ekran değişti, kepenk kalktı, Mac kilitlendi) kaydetmez.
final class GraffitiEditor {
    private let controller: ShutterController
    private let library: GraffitiLibrary
    private var view: GraffitiEditView?
    private(set) var isActive = false
    var onActiveChange: (() -> Void)?

    init(controller: ShutterController, library: GraffitiLibrary) {
        self.controller = controller
        self.library = library
        controller.onGraffitiEnded = { [weak self] in self?.teardown() }
        DistributedNotificationCenter.default().addObserver(
            forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main) { [weak self] _ in
            guard let self, self.isActive else { return }
            self.finish(save: false)
        }
    }

    /// İmlecin olduğu ekranda başlar. Kepenk tamamen açık değilse yok sayılır.
    func begin() {
        guard !isActive, controller.phase == .open else { return }
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else { return }
        isActive = true
        onActiveChange?()
        controller.closeForGraffiti(on: screen)
    }

    /// Kepenk oturdu: düzenleme yüzeyini ekle.
    func shutterSettled() {
        guard isActive, view == nil, let overlay = controller.graffitiOverlay else { return }
        let v = GraffitiEditView(frame: overlay.shutterView.bounds, library: library, controller: controller)
        v.autoresizingMask = [.width, .height]
        v.onFinish = { [weak self] save in self?.finish(save: save) }
        overlay.shutterView.addSubview(v)
        overlay.makeFirstResponder(v)
        view = v
        NSCursor.unhide()
    }

    private func finish(save: Bool) {
        guard isActive else { return }
        if save, let v = view {
            library.commit(v.collageToSave)
        }
        view?.onFinish = nil
        // Durum hemen temizlenir: kalkış sırasında "İndir" denirse normal (kilitli) iniş olur.
        controller.endGraffitiEdit()
        teardown()
        controller.open()
    }

    /// Kepenk kalktı ya da ekranlar değişti.
    private func teardown() {
        guard isActive else { return }
        view?.removeFromSuperview()
        view = nil
        library.discardUnsaved()              // kaydedilmemiş içe almalar
        controller.refreshPaint()
        isActive = false
        onActiveChange?()
    }
}
