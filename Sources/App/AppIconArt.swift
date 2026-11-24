import AppKit

extension ThemeArt {
    /// Uygulama ikonu: macOS yuvarlatılmış kare içinde, kutulu ve ~%60 inik Krem kepenk.
    /// Kepengin altında sıcak ışıklı bir dükkân içi görünür.
    static func appIcon(pixels: Int) -> CGImage {
        let side: CGFloat = 1024
        let scale = CGFloat(pixels) / side
        let t = ThemeID.krem
        // macOS ikon ızgarası: 824×824 kare, 100 pt kenar boşluğu, köşe yarıçapı ~185
        let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
        let k: CGFloat = 2.0                                     // kepenk parçaları ekrandakinden 2× büyük
        let W = tile.width / k, H = tile.height / k              // sanal (kepenk) koordinatları
        let inner = scale * k

        let slat = slatTexture(t, width: 8, scale: inner)
        let bar = barImage(t, width: W, scale: inner)
        let box = boxImage(t, width: W, scale: inner)
        let rail = railImage(t, scale: inner)
        let rw = railWidth
        let boxH = CGFloat(geo.boxHeight), slatH = CGFloat(geo.slatHeight), barH = CGFloat(geo.barHeight)
        let boxBottom = H - boxH
        let barY = H * 0.36                                      // kepengin alt kenarı (~%60 inik)

        return bitmap(size: CGSize(width: side, height: side), scale: scale) { ctx in
            let shape = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

            // Gölge
            NSGraphicsContext.saveGraphicsState()
            let sh = NSShadow()
            sh.shadowColor = NSColor.black.withAlphaComponent(0.35)
            sh.shadowBlurRadius = 18
            sh.shadowOffset = NSSize(width: 0, height: -8)
            sh.set()
            NSColor.black.setFill()
            shape.fill()
            NSGraphicsContext.restoreGraphicsState()

            NSGraphicsContext.saveGraphicsState()
            shape.addClip()

            // Dükkân içi: sıcak, loş ışık
            NSGradient(colorsAndLocations:
                (NSColor(calibratedRed: 0.98, green: 0.80, blue: 0.48, alpha: 1), 0),
                (NSColor(calibratedRed: 0.55, green: 0.36, blue: 0.20, alpha: 1), 0.45),
                (NSColor(calibratedRed: 0.16, green: 0.12, blue: 0.10, alpha: 1), 1))!
                .draw(in: tile, angle: 90)

            ctx.saveGState()
            ctx.translateBy(x: tile.minX, y: tile.minY)
            ctx.scaleBy(x: k, y: k)

            // Kepengin düşürdüğü gölge
            ctx.setFillColor(NSColor.black.withAlphaComponent(0.35).cgColor)
            ctx.fill(CGRect(x: 0, y: barY - 10, width: W, height: 10))

            var y = barY + barH
            while y < boxBottom {
                ctx.draw(slat, in: CGRect(x: rw, y: y, width: W - 2 * rw, height: slatH))
                let shade = max(0, 0.28 - (boxBottom - y) / 300)   // kutuya yakın lameller gölgeli
                if shade > 0 {
                    ctx.setFillColor(NSColor.black.withAlphaComponent(shade).cgColor)
                    ctx.fill(CGRect(x: rw, y: y, width: W - 2 * rw, height: slatH))
                }
                y += slatH
            }
            ctx.draw(bar, in: CGRect(x: 0, y: barY, width: W, height: barH))
            ctx.draw(rail, in: CGRect(x: 0, y: 0, width: rw, height: boxBottom))
            ctx.saveGState()
            ctx.translateBy(x: W, y: 0); ctx.scaleBy(x: -1, y: 1)
            ctx.draw(rail, in: CGRect(x: 0, y: 0, width: rw, height: boxBottom))
            ctx.restoreGState()
            ctx.draw(box, in: CGRect(x: 0, y: boxBottom, width: W, height: boxH))
            ctx.restoreGState()

            // İnce iç kenar çizgisi
            NSColor.white.withAlphaComponent(0.18).setStroke()
            shape.lineWidth = 3
            shape.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}
