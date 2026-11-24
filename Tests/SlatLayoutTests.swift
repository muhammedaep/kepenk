func slatLayoutTests() {
    let H = 1169.0

    // Dururken: boşluk yok, lameller tam 30 pt aralıkla bitişik
    do {
        let l = layoutShutter(progress: 1, velocity: 0, shake: 0, box: 1, resting: true, time: 3, screenHeight: H)
        expect(!l.slats.isEmpty, "lamel var")
        expect(l.slats.allSatisfy { $0.gapBelow == 0 }, "dururken boşluk yok")
        let diffs = zip(l.slats.dropFirst(), l.slats).map { $0.y - $1.y }
        expect(diffs.allSatisfy { abs($0 - 30) < 1e-9 }, "bitişik, 30 pt")
        expect(l.barY == 0, "kapalı, sarsıntısız → barY 0")
        expectNear(l.slats[0].y, 46, tol: 1e-9, "ilk lamel alt profilin üstünde")
    }
    // Hareket halinde boşluklar açılır, en fazla 8 pt
    do {
        let l = layoutShutter(progress: 0.5, velocity: 1, shake: 0, box: 1, resting: false, time: 1, screenHeight: H)
        expect(l.slats.allSatisfy { $0.gapBelow > 0 && $0.gapBelow <= 8 }, "0 < boşluk ≤ 8")
        let fast = layoutShutter(progress: 0.5, velocity: 10, shake: 0, box: 1, resting: false, time: 1, screenHeight: H)
        expect(fast.slats.allSatisfy { $0.gapBelow <= 8 }, "çok hızlıda bile ≤ 8")
    }
    // Hiçbir lamel kutunun altından yukarı taşmaz
    for p in [0.05, 0.3, 0.9, 1.0] {
        let l = layoutShutter(progress: p, velocity: 0.5, shake: 0, box: 1, resting: false, time: 2, screenHeight: H)
        expect(l.slats.allSatisfy { $0.y < l.boxBottomY }, "p=\(p): lameller kutu altında")
    }
    // Kutuya yakın lamel daha gölgeli
    do {
        let l = layoutShutter(progress: 1, velocity: 0, shake: 0, box: 1, resting: true, time: 0, screenHeight: H)
        expect(l.slats.last!.shade > l.slats.first!.shade, "kutu gölgesi üstte")
        expect(l.slats.allSatisfy { $0.shade >= 0 && $0.shade <= 0.5 }, "gölge 0…0.5")
    }
    // Parlama hızla gelir
    do {
        let still = layoutShutter(progress: 0.5, velocity: 0, shake: 0, box: 1, resting: false, time: 1, screenHeight: H)
        expect(still.slats.allSatisfy { $0.glint == 0 }, "durgun → parlama yok")
        let moving = layoutShutter(progress: 0.5, velocity: 2, shake: 0, box: 1, resting: false, time: 1, screenHeight: H)
        expect(moving.slats.contains { $0.glint > 0 } && moving.slats.allSatisfy { $0.glint <= 0.35 }, "hareket → 0 < parlama ≤ 0.35")
    }
    // Kutu ve alt profil konumları
    do {
        let open = layoutShutter(progress: 0, velocity: 0, shake: 0, box: 1, resting: false, time: 0, screenHeight: H)
        expectNear(open.barY, open.boxBottomY, tol: 1e-9, "p=0 → alt profil kutu hizasında")
        expectNear(open.boxBottomY, H - 70, tol: 1e-9, "kutu 70 pt")
        let noBox = layoutShutter(progress: 0, velocity: 0, shake: 0, box: 0, resting: false, time: 0, screenHeight: H)
        expectNear(noBox.boxBottomY, H, tol: 1e-9, "box 0 → ekran dışında")
        expectNear(open.railBottomY, open.barY, tol: 1e-9, "ray alt profile kadar")
    }
    // Sarsıntı alt lamelleri oynatır, üsttekileri oynatmaz
    do {
        let calm = layoutShutter(progress: 1, velocity: 0, shake: 0, box: 1, resting: true, time: 0.37, screenHeight: H)
        let shaken = layoutShutter(progress: 1, velocity: 0, shake: 1, box: 1, resting: true, time: 0.37, screenHeight: H)
        let d0 = abs(shaken.slats[0].y - calm.slats[0].y)
        let d20 = abs(shaken.slats[20].y - calm.slats[20].y)
        expect(d0 > 0.5, "alt lamel sarsılıyor (\(d0))")
        expect(d20 == 0, "14. lamelden yukarısı sabit")
    }
}
