import AppKit

extension ThemeArt {
    /// Kolajı kepenk yüzü boyutunda tek bir "boya tabakası"na çizer ve lamel kabartmasını işler:
    /// lamel ortası açık, eklemlere doğru koyu; eklemde (üst 2 pt) boya %35 saydam; hafif sprey grenı.
    /// Kapalı kepenkte lameller sabit 30 pt aralıkla durduğundan kabartma bu ızgaraya hizalıdır.
    /// Ana iş parçacığı dışında çağrılabilir. Boş ya da gizli kolajda nil.
    static func paintSheet(_ c: GraffitiCollage, lib: GraffitiLibrary, theme: ThemeID,
                           face: CGSize, scale: CGFloat, excluding: UUID? = nil) -> CGImage? {
        let pieces = c.pieces.filter { $0.id != excluding }
        guard c.visible, !pieces.isEmpty, face.width > 0, face.height > 0 else { return nil }
        let pw = max(1, Int((face.width * scale).rounded())), ph = max(1, Int((face.height * scale).rounded()))
        guard let ctx = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        ctx.interpolationQuality = .high
        let fit = FaceFit(refAspect: c.refAspect, faceWidth: Double(face.width), faceHeight: Double(face.height))
        var drew = false
        for p in pieces {
            guard let img = lib.image(for: p) else { continue }
            let f = fit.frame(of: p)
            ctx.saveGState()
            ctx.translateBy(x: f.cx, y: f.cy)
            ctx.rotate(by: f.rotation)
            ctx.setAlpha(0.92)
            ctx.draw(img, in: CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h))
            ctx.restoreGState()
            drew = true
        }
        guard drew, let data = ctx.data else { return nil }
        applyRelief(data.assumingMemoryBound(to: UInt8.self), width: pw, height: ph,
                    bytesPerRow: ctx.bytesPerRow, scale: Double(scale))
        return ctx.makeImage()
    }

    /// Satır başına kabartma çarpanı ve eklem saydamlığı, piksel başına gren.
    private static func applyRelief(_ px: UnsafeMutablePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int, scale: Double) {
        let barH = geo.barHeight, slatH = geo.slatHeight
        for row in 0..<height {
            let y = (Double(height - 1 - row) + 0.5) / scale        // bellekte satır 0 = üst
            var shade: Double, alpha = 1.0
            if y < barH {
                shade = 0.55 + 0.45 * sin(.pi * y / barH)
            } else {
                let local = (y - barH).truncatingRemainder(dividingBy: slatH)
                shade = 0.62 + 0.38 * sin(.pi * local / slatH)
                if slatH - local < 2 { alpha = 0.65 }                // eklem: boya oyuğa tam girmez
            }
            let line = px + row * bytesPerRow
            for x in 0..<width {
                let p = line + x * 4
                let a = p[3]
                if a == 0 { continue }
                var h = UInt32(truncatingIfNeeded: x &* 73856093 ^ row &* 19349663)
                h = (h ^ (h >> 13)) &* 1274126177
                let grain = 0.94 + 0.12 * Double(h & 0xFF) / 255
                let k = shade * grain * alpha
                let na = Double(a) * alpha
                for ch in 0..<3 { p[ch] = UInt8(min(na, Double(p[ch]) * k).rounded()) }
                p[3] = UInt8(na.rounded())
            }
        }
    }

    /// Kepenk yüzü (pt): iki ray arası, alt profilin altından kutunun altına.
    static func faceSize(screen size: CGSize) -> CGSize {
        CGSize(width: size.width - 2 * railWidth, height: size.height - CGFloat(geo.boxHeight))
    }
}
