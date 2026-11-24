import Foundation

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
