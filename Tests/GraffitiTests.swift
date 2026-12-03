import Foundation

private func piece(_ cx: Double, _ cy: Double, w: Double = 0.25, aspect: Double = 1, rot: Double = 0) -> GraffitiPiece {
    GraffitiPiece(id: UUID(), file: "x.png", cx: cx, cy: cy, width: w, aspect: aspect, rotation: rot)
}

private func near(_ a: PieceFrame, _ b: PieceFrame, _ tol: Double = 1e-6) -> Bool {
    abs(a.cx - b.cx) <= tol && abs(a.cy - b.cy) <= tol && abs(a.w - b.w) <= tol && abs(a.h - b.h) <= tol
        && abs(a.rotation - b.rotation) <= tol
}

func graffitiTests() {
    // fitTests
    let p = piece(0.5, 0.5, w: 0.25, aspect: 2)
    let f169 = FaceFit(refAspect: 0.625, faceWidth: 1600, faceHeight: 1000)
    expect(near(f169.frame(of: p), PieceFrame(cx: 800, cy: 500, w: 400, h: 800, rotation: 0)), "16:10 kendi ekranında")
    let f219 = FaceFit(refAspect: 0.625, faceWidth: 2520, faceHeight: 1080)
    expect(near(f219.frame(of: p), PieceFrame(cx: 1260, cy: 540, w: 432, h: 864, rotation: 0)), "21:9 sığdır ve ortala")
    let f43 = FaceFit(refAspect: 0.625, faceWidth: 1200, faceHeight: 900)
    expectNear(f43.frame(of: piece(0.5, 0)).cy, 75, tol: 1e-9, "4:3 dikey kenar boşluğu")
    let a = piece(0.2, 0.3), b = piece(0.7, 0.8)
    for fit in [f169, f219, f43] {
        let fa = fit.frame(of: a), fb = fit.frame(of: b)
        let d = hypot(fb.cx - fa.cx, fb.cy - fa.cy) / fa.w
        let d0 = hypot(f169.frame(of: b).cx - f169.frame(of: a).cx, f169.frame(of: b).cy - f169.frame(of: a).cy) / f169.frame(of: a).w
        expectNear(d, d0, tol: 1e-9, "parçalar birbirine göre kaymaz")
    }
    let back = f219.piece(p, from: f219.frame(of: p))
    expect(abs(back.cx - p.cx) < 1e-9 && abs(back.cy - p.cy) < 1e-9 && abs(back.width - p.width) < 1e-9 && back.id == p.id,
           "gidiş-dönüş aynı parça")

    // rebasedTests
    let c = GraffitiCollage(pieces: [a, b], visible: true, refAspect: 0.625)
    let r = rebased(c, faceWidth: 2520, faceHeight: 1080)
    expectNear(r.refAspect, 1080.0 / 2520, tol: 1e-12, "yeni refAspect")
    let newFit = FaceFit(refAspect: r.refAspect, faceWidth: 2520, faceHeight: 1080)
    for i in 0..<2 {
        expect(near(newFit.frame(of: r.pieces[i]), f219.frame(of: c.pieces[i])), "rebase ekrandaki yeri korur \(i)")
    }

    // hitTests
    let fit = FaceFit(refAspect: 0.625, faceWidth: 1600, faceHeight: 1000)
    let under = piece(0.5, 0.5), over = piece(0.52, 0.5)
    expect(hitPiece(GraffitiCollage(pieces: [under, over], visible: true, refAspect: 0.625), fit: fit, x: 810, y: 500) == 1,
           "üstteki (sonraki) parça kazanır")
    expect(hitPiece(GraffitiCollage(pieces: [under], visible: true, refAspect: 0.625), fit: fit, x: 10, y: 10) == nil, "boş yer")
    let rotF = PieceFrame(cx: 100, cy: 100, w: 100, h: 100, rotation: .pi / 4)
    let rotPiece = fit.piece(piece(0, 0), from: rotF)
    expect(hitPiece(GraffitiCollage(pieces: [rotPiece], visible: true, refAspect: 0.625), fit: fit, x: 145, y: 145) == nil,
           "45° döndürülmüş parçanın köşesi dışı")
    expect(hitPiece(GraffitiCollage(pieces: [rotPiece], visible: true, refAspect: 0.625), fit: fit, x: 130, y: 100) == 0,
           "45° döndürülmüş parçanın içi")
    let sq = PieceFrame(cx: 100, cy: 100, w: 100, h: 100, rotation: 0)
    expect(hitCorner(sq, x: 150 - 8 * 0.6, y: 150 - 8 * 0.8, radius: 10) == .tr, "tr köşesine 8 pt")
    expect(hitCorner(sq, x: 100, y: 100, radius: 10) == nil, "merkez köşe değil")

    // resizeTests
    let rf = PieceFrame(cx: 100, cy: 100, w: 100, h: 50, rotation: 0)
    let big = resized(rf, corner: .tr, toX: 250, toY: 175, minWidth: 24)
    let bl0 = corners(rf)[.bl]!, bl1 = corners(big)[.bl]!
    expect(abs(bl0.x - bl1.x) < 1e-9 && abs(bl0.y - bl1.y) < 1e-9, "bl sabit")
    expectNear(big.h / big.w, 0.5, tol: 1e-9, "en-boy korunur")
    expectNear(big.w, 200, tol: 1e-9, "genişlik sürüklemeye uyar")
    let tiny = resized(rf, corner: .tr, toX: 50, toY: 75, minWidth: 24)
    expectNear(tiny.w, 24, tol: 1e-9, "en küçük genişlik 24")
    let r90 = PieceFrame(cx: 100, cy: 100, w: 100, h: 50, rotation: .pi / 2)
    let fixed = corners(r90)[.bl]!
    let r90b = resized(r90, corner: .tr, toX: 0, toY: 300, minWidth: 24)
    let fixed2 = corners(r90b)[.bl]!
    expect(abs(fixed.x - fixed2.x) < 1e-6 && abs(fixed.y - fixed2.y) < 1e-6, "90° döndürülmüşte karşı köşe sabit")

    // Merkezden büyütme (⌥): merkez sabit, en-boy korunur, en küçük genişlik
    let cen = resizedFromCenter(rf, toX: 200, toY: 150, minWidth: 24)
    expect(cen.cx == 100 && cen.cy == 100, "merkez sabit")
    expectNear(cen.w, 200, tol: 1e-9, "köşe merkeze 100 pt → genişlik 200")
    expectNear(cen.h / cen.w, 0.5, tol: 1e-9, "merkezden büyütmede en-boy korunur")
    expectNear(resizedFromCenter(rf, toX: 101, toY: 100, minWidth: 24).w, 24, tol: 1e-9, "merkezden küçültme sınırı")
    let cr = resizedFromCenter(r90, toX: 100 - 25, toY: 100 + 100, minWidth: 24)   // 90°: yerel x ekranda y yönünde
    expect(abs(cr.cx - 100) < 1e-9 && abs(cr.cy - 100) < 1e-9, "döndürülmüşte merkez sabit")
    expectNear(cr.w, 200, tol: 1e-6, "döndürülmüşte yerel eksenle ölçülür")

    // rotateTests
    expectNear(rotated(sq, by: 0.2, snap: true).rotation, .pi / 12, tol: 1e-9, "15° adım")
    expectNear(rotated(sq, by: 0.2, snap: false).rotation, 0.2, tol: 1e-12, "serbest döndürme")

    // clampTests
    let out = clamped(PieceFrame(cx: -50, cy: 2000, w: 100, h: 100, rotation: 0), faceWidth: 1600, faceHeight: 1000)
    expect(out.cx == 0 && out.cy == 1000, "merkez yüze çekilir")
    let tall = clamped(PieceFrame(cx: 800, cy: 500, w: 10, h: 100, rotation: 0), faceWidth: 1600, faceHeight: 1000)
    expectNear(tall.w, 24, tol: 1e-9, "uzun parça en küçük genişliğe")
    expectNear(tall.h, 240, tol: 1e-9, "en-boy (10) korunur")
    let px = clamped(PieceFrame(cx: 800, cy: 500, w: 1, h: 1, rotation: 0), faceWidth: 1600, faceHeight: 1000)
    expect(px.w == 24 && px.h == 24 && px.cx == 800, "1 px parça")

    // orderTests
    let x1 = piece(0.1, 0.1), x2 = piece(0.2, 0.2), x3 = piece(0.3, 0.3)
    let ordered = bringToFront(GraffitiCollage(pieces: [x1, x2, x3], visible: true, refAspect: 0.625), index: 0)
    expect(ordered.pieces.map(\.id) == [x2.id, x3.id, x1.id], "öne alma sırayı korur")

    // placementTests
    let one = newPiecePlacement(count: 1, index: 0, aspect: 1, faceWidth: 1600, faceHeight: 1000)
    expect(near(one, PieceFrame(cx: 800, cy: 500, w: 400, h: 400, rotation: 0)), "tek parça ortada %25")
    let three = (0..<3).map { newPiecePlacement(count: 3, index: $0, aspect: 1, faceWidth: 1600, faceHeight: 1000) }
    expect(Set(three.map { "\($0.cx),\($0.cy)" }).count == 3, "üç farklı merkez")
    expect(three.allSatisfy { $0.cx >= 0 && $0.cx <= 1600 && $0.cy >= 0 && $0.cy <= 1000 }, "hepsi yüzde")

    // sliceTests
    let g = SlatGeometry()
    expect(barSlice(faceHeight: 1000, geo: g) == UnitRect(x: 0, y: 0, w: 1, h: 0.046), "alt profil dilimi")
    let s0 = slatSlice(index: 0, faceHeight: 1000, geo: g)
    expect(abs(s0.y - 0.046) < 1e-12 && abs(s0.h - 0.030) < 1e-12 && s0.x == 0 && s0.w == 1, "lamel 0 dilimi")
    expectNear(slatSlice(index: 2, faceHeight: 1000, geo: g).y, 0.106, tol: 1e-12, "lamel 2 dilimi")

    // codableTests
    let data = try! JSONEncoder().encode(c)
    expect((try? JSONDecoder().decode(GraffitiCollage.self, from: data)) == c, "JSON gidiş-dönüş")
}
