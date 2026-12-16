import Foundation
import CoreGraphics

/// Tutamağın üst kenarının ekran üstünden ne kadar aşağıda olacağı (pt).
/// Çentikli ekranda çentiğin altı; çentiksiz ekranda menü çubuğunun altı (menü başlıklarını kapatmasın).
func handleTopOffset(safeAreaTop: Double, menuBarHeight: Double) -> Double {
    max(safeAreaTop, menuBarHeight)
}

enum OverlayRebuildAction: Equatable { case nothing, focusOnly, animate }

/// Ekran yapılandırması değişip kepenk pencereleri yeniden kurulunca ne yapılmalı?
/// Oturmuş kepenkte yalnızca odak (settledClosed yeniden çalışıp kilidi tekrar denemesin);
/// çarpma sonrası sarsıntı sürüyorsa animasyon devam etmeli, yoksa settledClosed hiç çalışmaz.
func overlayRebuildAction(phase: ShutterPhase, wasAnimating: Bool) -> OverlayRebuildAction {
    if phase == .open { return .nothing }
    if phase == .closed && !wasAnimating { return .focusOnly }
    return .animate
}

/// Bir ekranın kimliği (NSScreenNumber) ve çerçevesi.
struct ScreenKey: Equatable {
    let id: UInt32
    let frame: CGRect
}

/// Ekranlar değişince her ekran için yeniden kullanılacak mevcut kepenk penceresinin sırası (yoksa nil).
/// Kimliği ve çerçevesi aynı kalan ekranın penceresine dokunulmaz; kapak kapanırken kepenk titremez.
func overlayReuse(existing: [ScreenKey], screens: [ScreenKey]) -> [Int?] {
    var used = Set<Int>()
    return screens.map { s in
        guard let i = existing.indices.first(where: { !used.contains($0) && existing[$0] == s }) else { return nil }
        used.insert(i)
        return i
    }
}
