import Foundation

/// Tek lamelin o anki durumu. Koordinatlar ekranın altından yukarı (pt).
struct SlatPose: Equatable {
    var y: Double          // lamelin alt kenarı
    var gapBelow: Double   // altındaki parçayla arasındaki boşluk
    var shade: Double      // kutu gölgesi, 0…0.5
    var glint: Double      // hareketle artan parlama, 0…0.35
}

struct ShutterLayout {
    var barY: Double         // alt profilin alt kenarı
    var slats: [SlatPose]
    var railBottomY: Double
    var boxBottomY: Double   // kutunun alt kenarı (lameller bunun altında kalır)
}

struct SlatGeometry {
    var slatHeight = 30.0
    var barHeight = 46.0
    var boxFront = 54.0
    var boxTop = 16.0
    var maxGap = 8.0
    var wobbleAmp = 10.0
    var wobbleFreq = 26.0
    var wobbleRows = 14.0
    var shadeReach = 120.0

    var boxHeight: Double { boxFront + boxTop }
}

func layoutShutter(progress: Double, velocity: Double, shake: Double, box: Double, resting: Bool,
                   time: Double, screenHeight: Double, geo: SlatGeometry = .init()) -> ShutterLayout {
    let boxBottomY = screenHeight - box * geo.boxHeight
    let speed = abs(velocity)

    func wobble(_ i: Int) -> Double {
        guard shake > 0 else { return 0 }
        let falloff = max(0, 1 - Double(i) / geo.wobbleRows)
        return sin(time * geo.wobbleFreq + Double(i) * 0.9) * shake * geo.wobbleAmp * falloff
    }

    let baseBar = boxBottomY * (1 - progress)
    let barY = baseBar + wobble(0)

    var slats: [SlatPose] = []
    var y = baseBar + geo.barHeight
    var i = 0
    while true {
        let gap = resting ? 0 : min(geo.maxGap, 2.5 + 4.5 * speed) * (0.6 + 0.4 * sin(Double(i) * 1.7))
        y += gap
        let slatY = y + wobble(i)
        guard slatY < boxBottomY else { break }
        let top = slatY + geo.slatHeight
        let shade = max(0, min(1, 1 - (boxBottomY - top) / geo.shadeReach)) * 0.5
        let glint = min(0.35, speed * 0.15) * (0.5 + 0.5 * sin(Double(i) * 0.7 + time * 6))
        slats.append(SlatPose(y: slatY, gapBelow: gap, shade: shade, glint: glint))
        y += geo.slatHeight
        i += 1
    }

    return ShutterLayout(barY: barY, slats: slats, railBottomY: barY, boxBottomY: boxBottomY)
}
