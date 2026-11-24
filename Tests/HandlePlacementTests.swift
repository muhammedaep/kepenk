func handlePlacementTests() {
    expect(handleTopOffset(safeAreaTop: 38, menuBarHeight: 38) == 38, "çentik")
    expect(handleTopOffset(safeAreaTop: 0, menuBarHeight: 25) == 25, "çentiksiz → menü çubuğu altı")
    expect(handleTopOffset(safeAreaTop: 0, menuBarHeight: 0) == 0, "menü çubuğu gizli → en üst")
    expect(handleTopOffset(safeAreaTop: 32, menuBarHeight: 24) == 32, "büyük olan kazanır")
}

func overlayRebuildTests() {
    expect(overlayRebuildAction(phase: .open, wasAnimating: false) == .nothing, "açık → hiçbir şey")
    expect(overlayRebuildAction(phase: .closed, wasAnimating: false) == .focusOnly, "oturmuş → yalnızca odak")
    expect(overlayRebuildAction(phase: .closed, wasAnimating: true) == .animate, "çarpma sonrası sarsıntı → animasyon sürer (kilit + ses durdurma için)")
    expect(overlayRebuildAction(phase: .falling, wasAnimating: true) == .animate, "düşerken → animasyon")
}
