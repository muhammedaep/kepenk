import Foundation

// MARK: - Model

/// Kolajdaki tek grafiti. Koordinatlar düzenlenen ekranın kepenk yüzüne göre oransal.
struct GraffitiPiece: Codable, Equatable {
    var id: UUID
    var file: String        // Graffiti/ klasöründeki dosya adı
    var cx, cy: Double      // merkez; 0…1 (x soldan, y alttan)
    var width: Double       // yüz genişliğine oran
    var aspect: Double      // yükseklik / genişlik
    var rotation: Double    // radyan
}

struct GraffitiCollage: Codable, Equatable {
    var pieces: [GraffitiPiece]
    var visible: Bool
    var refAspect: Double   // düzenlenen ekranın yüz oranı (yükseklik / genişlik)

    static let empty = GraffitiCollage(pieces: [], visible: true, refAspect: 0.625)

    /// Düzenlerken kolaj her zaman görünür; Bitti görünürlüğü açar.
    var forEditing: GraffitiCollage {
        var c = self
        c.visible = true
        return c
    }
}

/// Bir parçanın yüz üzerindeki yeri, nokta (pt) cinsinden; y alttan.
struct PieceFrame: Equatable {
    var cx, cy, w, h, rotation: Double
}

let graffitiMinWidth = 24.0

// MARK: - Ekrana sığdırma

/// Referans yüzü hedef yüze bütün olarak sığdırır ve ortalar: parçalar birbirine göre kaymaz.
struct FaceFit {
    let originX, originY, fitW, fitH: Double

    init(refAspect: Double, faceWidth: Double, faceHeight: Double) {
        let ra = refAspect > 0 ? refAspect : 0.625
        fitW = min(faceWidth, faceHeight / ra)
        fitH = fitW * ra
        originX = (faceWidth - fitW) / 2
        originY = (faceHeight - fitH) / 2
    }

    func frame(of p: GraffitiPiece) -> PieceFrame {
        let w = p.width * fitW
        return PieceFrame(cx: originX + p.cx * fitW, cy: originY + p.cy * fitH, w: w, h: w * p.aspect, rotation: p.rotation)
    }

    func piece(_ base: GraffitiPiece, from f: PieceFrame) -> GraffitiPiece {
        var p = base
        p.cx = (f.cx - originX) / fitW
        p.cy = (f.cy - originY) / fitH
        p.width = f.w / fitW
        p.aspect = f.w > 0 ? f.h / f.w : base.aspect
        p.rotation = f.rotation
        return p
    }
}

/// Kolajı, ekrandaki yerlerini koruyarak verilen yüzün oranına göre yeniden saklar.
func rebased(_ c: GraffitiCollage, faceWidth: Double, faceHeight: Double) -> GraffitiCollage {
    let old = FaceFit(refAspect: c.refAspect, faceWidth: faceWidth, faceHeight: faceHeight)
    let ra = faceHeight / faceWidth
    let new = FaceFit(refAspect: ra, faceWidth: faceWidth, faceHeight: faceHeight)
    var r = c
    r.refAspect = ra
    r.pieces = c.pieces.map { new.piece($0, from: old.frame(of: $0)) }
    return r
}

// MARK: - İsabet, köşeler

/// Noktayı parçanın kendi (döndürülmemiş, merkezli) koordinatlarına çevirir.
private func local(_ f: PieceFrame, _ x: Double, _ y: Double) -> (x: Double, y: Double) {
    let dx = x - f.cx, dy = y - f.cy
    let c = cos(-f.rotation), s = sin(-f.rotation)
    return (dx * c - dy * s, dx * s + dy * c)
}

private func world(_ f: PieceFrame, _ lx: Double, _ ly: Double) -> (x: Double, y: Double) {
    let c = cos(f.rotation), s = sin(f.rotation)
    return (f.cx + lx * c - ly * s, f.cy + lx * s + ly * c)
}

func contains(_ f: PieceFrame, x: Double, y: Double) -> Bool {
    let l = local(f, x, y)
    return abs(l.x) <= f.w / 2 && abs(l.y) <= f.h / 2
}

/// En üstteki (dizide en sondaki) isabet eden parçanın sırası.
func hitPiece(_ c: GraffitiCollage, fit: FaceFit, x: Double, y: Double) -> Int? {
    c.pieces.indices.reversed().first { contains(fit.frame(of: c.pieces[$0]), x: x, y: y) }
}

enum Corner: CaseIterable {
    case bl, br, tl, tr
    var sign: (x: Double, y: Double) {
        switch self {
        case .bl: return (-1, -1)
        case .br: return (1, -1)
        case .tl: return (-1, 1)
        case .tr: return (1, 1)
        }
    }
    var opposite: Corner {
        switch self {
        case .bl: return .tr
        case .br: return .tl
        case .tl: return .br
        case .tr: return .bl
        }
    }
}

func corners(_ f: PieceFrame) -> [Corner: (x: Double, y: Double)] {
    var d: [Corner: (x: Double, y: Double)] = [:]
    for k in Corner.allCases { d[k] = world(f, k.sign.x * f.w / 2, k.sign.y * f.h / 2) }
    return d
}

func hitCorner(_ f: PieceFrame, x: Double, y: Double, radius: Double) -> Corner? {
    let cs = corners(f)
    return Corner.allCases.first { hypot(cs[$0]!.x - x, cs[$0]!.y - y) <= radius }
}

// MARK: - Dönüşümler

/// Köşeyi sürükleyerek boyutlandırır: karşı köşe sabit, en-boy oranı korunur.
func resized(_ f: PieceFrame, corner: Corner, toX: Double, toY: Double, minWidth: Double) -> PieceFrame {
    guard f.w > 0 else { return f }
    let aspect = f.h / f.w
    let fixed = corners(f)[corner.opposite]!
    let c = cos(-f.rotation), s = sin(-f.rotation)
    let vx = toX - fixed.x, vy = toY - fixed.y
    let lx = (vx * c - vy * s) * corner.sign.x, ly = (vx * s + vy * c) * corner.sign.y
    let w = max(minWidth, max(lx, ly / aspect))
    let h = w * aspect
    var r = f
    r.w = w; r.h = h
    let hx = corner.sign.x * w / 2, hy = corner.sign.y * h / 2
    let cr = cos(f.rotation), sr = sin(f.rotation)
    r.cx = fixed.x + hx * cr - hy * sr
    r.cy = fixed.y + hx * sr + hy * cr
    return r
}

/// ⌥ ile boyutlandırma: merkez sabit, en-boy oranı korunur; köşe imleci izler.
func resizedFromCenter(_ f: PieceFrame, toX: Double, toY: Double, minWidth: Double) -> PieceFrame {
    guard f.w > 0 else { return f }
    let aspect = f.h / f.w
    let l = local(f, toX, toY)
    let w = max(minWidth, max(2 * abs(l.x), 2 * abs(l.y) / aspect))
    var r = f
    r.w = w
    r.h = w * aspect
    return r
}

func rotated(_ f: PieceFrame, by delta: Double, snap: Bool) -> PieceFrame {
    var r = f
    r.rotation = f.rotation + delta
    if snap {
        let step = Double.pi / 12
        r.rotation = (r.rotation / step).rounded() * step
    }
    return r
}

/// Merkezi yüzde tutar, en küçük genişliği (en-boy korunarak) uygular.
func clamped(_ f: PieceFrame, faceWidth: Double, faceHeight: Double) -> PieceFrame {
    var r = f
    if r.w < graffitiMinWidth {
        let k = graffitiMinWidth / max(r.w, 1e-9)
        r.w = graffitiMinWidth
        r.h *= k
    }
    r.cx = min(max(r.cx, 0), faceWidth)
    r.cy = min(max(r.cy, 0), faceHeight)
    return r
}

func bringToFront(_ c: GraffitiCollage, index: Int) -> GraffitiCollage {
    guard c.pieces.indices.contains(index) else { return c }
    var r = c
    let p = r.pieces.remove(at: index)
    r.pieces.append(p)
    return r
}

/// Yeni eklenen parçanın yeri: ortada, yüz genişliğinin %25'i; birden çoksa çapraz kaydırılır.
func newPiecePlacement(count: Int, index: Int, aspect: Double, faceWidth: Double, faceHeight: Double) -> PieceFrame {
    var w = faceWidth * 0.25
    if w * aspect > faceHeight * 0.8 { w = faceHeight * 0.8 / aspect }   // çok uzun resim ekrana sığsın
    let step = Double(index) - Double(count - 1) / 2
    let f = PieceFrame(cx: faceWidth / 2 + step * faceWidth * 0.04, cy: faceHeight / 2 - step * faceHeight * 0.04,
                       w: w, h: w * aspect, rotation: 0)
    return clamped(f, faceWidth: faceWidth, faceHeight: faceHeight)
}

// MARK: - Lamel dilimleri

/// Birim dikdörtgen; y alttan.
struct UnitRect: Equatable {
    var x, y, w, h: Double
}

/// Kapalı kepenkte i. lamelin boya tabakasındaki dilimi.
func slatSlice(index: Int, faceHeight: Double, geo: SlatGeometry) -> UnitRect {
    UnitRect(x: 0, y: (geo.barHeight + Double(index) * geo.slatHeight) / faceHeight, w: 1, h: geo.slatHeight / faceHeight)
}

func barSlice(faceHeight: Double, geo: SlatGeometry) -> UnitRect {
    UnitRect(x: 0, y: 0, w: 1, h: geo.barHeight / faceHeight)
}
