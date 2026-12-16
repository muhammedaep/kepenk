import Foundation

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

func overlayReuseTests() {
    let a = ScreenKey(id: 1, frame: CGRect(x: 0, y: 0, width: 1512, height: 982))
    let b = ScreenKey(id: 2, frame: CGRect(x: 1512, y: 0, width: 2560, height: 1440))
    let bMoved = ScreenKey(id: 2, frame: CGRect(x: 0, y: 0, width: 2560, height: 1440))
    // Kapak kapandı: dahili ekran gitti, monitör ana ekran oldu (çerçeve değişti) → yeni pencere
    expect(overlayReuse(existing: [a, b], screens: [bMoved]) == [nil], "çerçeve değişti → yeniden kur")
    // Ekran ve çerçeve aynı → aynı pencere kullanılır (titreme yok)
    expect(overlayReuse(existing: [a, b], screens: [b]) == [1], "aynı ekran → yeniden kullan")
    expect(overlayReuse(existing: [a, b], screens: [b, a]) == [1, 0], "sıra değişse de eşleşir")
    // Bir pencere iki ekrana verilmez
    expect(overlayReuse(existing: [a], screens: [a, a]) == [0, nil], "tek pencere tek ekran")
    expect(overlayReuse(existing: [], screens: [a]) == [nil], "pencere yok → yeni")
}
