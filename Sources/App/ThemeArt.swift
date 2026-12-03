import AppKit

extension RGBA {
    var ns: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: a) }
}

/// Temaya göre kepenk parçalarının resimlerini üretir. Renderer bu parçaları katman olarak dizer.
enum ThemeArt {
    static let geo = SlatGeometry()

    // MARK: - Altyapı

    static func bitmap(size: CGSize, scale: CGFloat, _ draw: (CGContext) -> Void) -> CGImage {
        let w = max(1, Int((size.width * scale).rounded())), h = max(1, Int((size.height * scale).rounded()))
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        let ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = ctx
        draw(ctx.cgContext)
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage!
    }

    private static func gradient(_ stops: [(RGBA, CGFloat)]) -> NSGradient {
        NSGradient(colors: stops.map { $0.0.ns }, atLocations: stops.map { $0.1 }, colorSpace: .sRGB)!
    }

    private static func shaded(_ c: RGBA, _ k: Double) -> RGBA {
        RGBA(r: min(1, c.r * k), g: min(1, c.g * k), b: min(1, c.b * k), a: c.a)
    }

    // MARK: - Lamel

    /// Tek lamel. Renkler yalnızca dikeyde değiştiği için dar çizilip yatayda esnetilebilir.
    static func slatTexture(_ t: ThemeID, width: CGFloat, scale: CGFloat) -> CGImage {
        let p = t.palette, h = CGFloat(geo.slatHeight)
        return bitmap(size: CGSize(width: width, height: h), scale: scale) { _ in
            // palette.slat: lamelin üstünden altına (Task 2 ruling); angle -90 = yukarıdan aşağı
            gradient([(p.slat[0], 0), (p.slat[1], 0.4), (p.slat[2], 0.8), (p.slat[3], 1)])
                .draw(in: NSRect(x: 0, y: 0, width: width, height: h), angle: -90)
            NSColor.black.withAlphaComponent(0.45).setFill()
            NSRect(x: 0, y: h - 1, width: width, height: 1).fill()           // üst eklem
            NSColor.white.withAlphaComponent(0.22).setFill()
            NSRect(x: 0, y: h - 2, width: width, height: 1).fill()
            NSColor.black.withAlphaComponent(0.25).setFill()
            NSRect(x: 0, y: 0, width: width, height: 1).fill()               // alt kenar
        }
    }

    // MARK: - Alt profil

    static func barImage(_ t: ThemeID, width: CGFloat, scale: CGFloat) -> CGImage {
        let p = t.palette, h = CGFloat(geo.barHeight)
        return bitmap(size: CGSize(width: width, height: h), scale: scale) { _ in
            let top = p.bar[0], bottom = p.bar[1]
            gradient([(shaded(top, 0.75), 0), (top, 0.12), (shaded(top, 1.12), 0.4),
                      (shaded(top, 0.85), 0.75), (bottom, 1)])
                .draw(in: NSRect(x: 0, y: 0, width: width, height: h), angle: -90)
            NSColor(calibratedWhite: 0.05, alpha: 1).setFill()
            NSRect(x: 0, y: 0, width: width, height: 7).fill()                // lastik fitil
            NSColor.white.withAlphaComponent(0.3).setFill()
            NSRect(x: 0, y: h - 2, width: width, height: 1).fill()

            for cx in [width * 0.2, width * 0.8] { drawGrip(cx: cx, cy: h * 0.56, base: top) }
        }
    }

    private static func drawGrip(cx: CGFloat, cy: CGFloat, base: RGBA) {
        let outer = NSRect(x: cx - 62, y: cy - 9, width: 124, height: 18)
        shaded(base, 0.35).ns.setFill()
        NSBezierPath(roundedRect: outer, xRadius: 9, yRadius: 9).fill()
        gradient([(shaded(base, 1.1), 0), (shaded(base, 0.55), 1)])
            .draw(in: NSBezierPath(roundedRect: outer.insetBy(dx: 4, dy: 4), xRadius: 5, yRadius: 5), angle: -90)
    }


    // MARK: - Kutu

    /// Üst yüz (perspektifli) + ön yüz; yükseklik boxTop + boxFront.
    static func boxImage(_ t: ThemeID, width: CGFloat, scale: CGFloat) -> CGImage {
        let p = t.palette, front = CGFloat(geo.boxFront), topH = CGFloat(geo.boxTop)
        return bitmap(size: CGSize(width: width, height: front + topH), scale: scale) { _ in
            // üst yüz
            let top = NSBezierPath()
            top.move(to: NSPoint(x: 0, y: front)); top.line(to: NSPoint(x: width, y: front))
            top.line(to: NSPoint(x: width - 14, y: front + topH)); top.line(to: NSPoint(x: 14, y: front + topH)); top.close()
            gradient([(shaded(p.box[0], 0.92), 0), (p.box[0], 1)]).draw(in: top, angle: -90)
            // ön yüz
            gradient([(p.box[1], 0), (shaded(p.box[1], 0.97), 0.7), (p.box[2], 1)])
                .draw(in: NSRect(x: 0, y: 0, width: width, height: front), angle: -90)
            NSColor.white.withAlphaComponent(0.55).setFill()
            NSRect(x: 0, y: front - 1, width: width, height: 1).fill()       // ön üst kenar parlaması
            NSColor.black.withAlphaComponent(0.35).setFill()
            NSRect(x: 0, y: 0, width: width, height: 1.5).fill()             // alt kenar
            // yan kapaklar
            NSColor.black.withAlphaComponent(0.12).setFill()
            NSRect(x: 0, y: 0, width: 6, height: front).fill()
            NSRect(x: width - 6, y: 0, width: 6, height: front).fill()
        }
    }

    // MARK: - Ray

    static let railWidth: CGFloat = 14

    /// Sol ray; sağ ray için yatayda aynalanır. Dikeyde düzgün olduğu için esnetilebilir.
    static func railImage(_ t: ThemeID, scale: CGFloat) -> CGImage {
        let c = t.palette.rail, w = railWidth
        return bitmap(size: CGSize(width: w, height: 4), scale: scale) { _ in
            gradient([(shaded(c, 1.15), 0), (c, 0.35), (shaded(c, 0.6), 0.75), (shaded(c, 0.35), 1)])
                .draw(in: NSRect(x: 0, y: 0, width: w, height: 4), angle: 0)
        }
    }

    // MARK: - Yazılar

    /// Ekran boyutunda, kepengin alt kenarıyla birlikte hareket eden yazı katmanı.
    /// date nil → saat ve tarih yok (kilit ekranı resmi).
    static func faceText(_ t: ThemeID, size: CGSize, scale: CGFloat, date: Date?, showClock: Bool,
                         note: String? = nil) -> CGImage {
        let p = t.palette, W = size.width, H = size.height
        let hasNote = note != nil
        return bitmap(size: size, scale: scale) { _ in
            if let note { drawNote(note, center: NSPoint(x: W / 2, y: H * 0.56), height: H * 0.34) }
            guard let date else { return }

            let light = p.clock.luminance > 0.5
            let emboss = NSShadow()
            emboss.shadowColor = light ? NSColor.black.withAlphaComponent(0.4) : NSColor.white.withAlphaComponent(0.35)
            emboss.shadowOffset = NSSize(width: 0, height: -1.5)

            if showClock {
                let tf = DateFormatter()
                let lang = appLanguage
                tf.locale = dateLocale(lang)
                tf.dateFormat = "HH:mm"
                let clockY = hasNote ? H * 0.31 : H * 0.52
                let sizeK: CGFloat = hasNote ? 0.6 : 1
                drawCentered(tf.string(from: date), [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: H * 0.11 * sizeK, weight: .ultraLight),
                    .foregroundColor: p.clock.ns, .shadow: emboss,
                ], at: NSPoint(x: W / 2, y: clockY))
                tf.dateFormat = dateFormat(lang)
                drawCentered(tf.string(from: date).uppercased(with: dateLocale(lang)), [
                    .font: NSFont.systemFont(ofSize: max(13, H * 0.02), weight: .medium),
                    .foregroundColor: p.clock.ns.withAlphaComponent(CGFloat(p.clock.a) * 0.8),
                    .shadow: emboss, .kern: 3,
                ], at: NSPoint(x: W / 2, y: clockY - H * 0.085 * sizeK))
            }

        }
    }

    // MARK: - A4 not

    /// Bantlı, yatay A4 kâğıt; metin el yazısı yazı tipiyle, sığacak boyutta.
    static func drawNote(_ text: String, center: NSPoint, height: CGFloat) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let h = height, w = h * 1.414   // yatay A4
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: -2 * .pi / 180)
        let paper = NSRect(x: -w / 2, y: -h / 2, width: w, height: h)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = h * 0.03
        shadow.shadowOffset = NSSize(width: h * 0.006, height: -h * 0.012)
        shadow.set()
        NSColor(calibratedRed: 0.985, green: 0.978, blue: 0.955, alpha: 1).setFill()
        paper.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: NSColor.white.withAlphaComponent(0.0), ending: NSColor.black.withAlphaComponent(0.05))!
            .draw(in: paper, angle: -70)

        // Metin: kâğıdın iç alanına sığana kadar küçült
        let inner = paper.insetBy(dx: w * 0.1, dy: h * 0.09)
        let para = NSMutableParagraphStyle()
        para.alignment = .left
        para.lineBreakMode = .byWordWrapping
        var size = h * 0.11
        var attrs: [NSAttributedString.Key: Any] = [:]
        var bounds = NSRect.zero
        while size > 8 {
            attrs = [
                .font: NSFont(name: "Noteworthy-Bold", size: size) ?? NSFont(name: "Marker Felt", size: size) ?? .systemFont(ofSize: size),
                .foregroundColor: NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.48, alpha: 0.92),
                .paragraphStyle: para,
            ]
            bounds = (text as NSString).boundingRect(with: NSSize(width: inner.width, height: .greatestFiniteMagnitude),
                                                     options: [.usesLineFragmentOrigin], attributes: attrs)
            if bounds.height <= inner.height { break }
            size *= 0.92
        }
        let textRect = NSRect(x: inner.minX, y: inner.midY - bounds.height / 2, width: inner.width, height: bounds.height)
        (text as NSString).draw(with: textRect, options: [.usesLineFragmentOrigin], attributes: attrs)

        // Bantlar (üst köşeler)
        for (x, angle) in [(paper.minX + w * 0.06, CGFloat(38)), (paper.maxX - w * 0.06, CGFloat(-38))] {
            ctx.saveGState()
            ctx.translateBy(x: x, y: paper.maxY - h * 0.02)
            ctx.rotate(by: angle * .pi / 180)
            let tape = NSRect(x: -w * 0.14, y: -h * 0.025, width: w * 0.28, height: h * 0.05)
            NSColor(calibratedRed: 0.97, green: 0.95, blue: 0.86, alpha: 0.62).setFill()
            tape.fill()
            NSColor.black.withAlphaComponent(0.06).setStroke()
            NSBezierPath(rect: tape).stroke()
            ctx.restoreGState()
        }
        ctx.restoreGState()
    }

    private static func drawCentered(_ s: String, _ attrs: [NSAttributedString.Key: Any], at p: NSPoint, rotation: CGFloat = 0) {
        let str = NSAttributedString(string: s, attributes: attrs)
        let sz = str.size()
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.translateBy(x: p.x, y: p.y)
        ctx.rotate(by: rotation * .pi / 180)
        str.draw(at: NSPoint(x: -sz.width / 2, y: -sz.height / 2))
        ctx.restoreGState()
    }

    // MARK: - Bütün kepenk (kilit ekranı, önizleme)

    /// Tamamen inik kepengi `virtual` (pt) geometrisiyle çizip `output` boyutuna ölçekler.
    private static func composeClosed(_ t: ThemeID, virtual: CGSize, output: CGSize, scale: CGFloat,
                                      date: Date?, showClock: Bool, note: String? = nil, graffiti: CGImage? = nil) -> CGImage {
        let k = output.width / virtual.width
        let innerScale = scale * k
        let W = virtual.width, H = virtual.height
        let slat = slatTexture(t, width: 8, scale: innerScale)
        let bar = barImage(t, width: W, scale: innerScale)
        let box = boxImage(t, width: W, scale: innerScale)
        let rail = railImage(t, scale: innerScale)
        let text = faceText(t, size: virtual, scale: innerScale, date: date, showClock: showClock, note: note)
        let layout = layoutShutter(progress: 1, velocity: 0, shake: 0, box: 1, resting: true, time: 0, screenHeight: Double(H))

        return bitmap(size: output, scale: scale) { ctx in
            ctx.scaleBy(x: k, y: k)
            let rw = railWidth
            for s in layout.slats {
                ctx.draw(slat, in: CGRect(x: rw, y: CGFloat(s.y), width: W - 2 * rw, height: CGFloat(geo.slatHeight)))
                if s.shade > 0 {
                    ctx.setFillColor(NSColor.black.withAlphaComponent(CGFloat(s.shade)).cgColor)
                    ctx.fill(CGRect(x: rw, y: CGFloat(s.y), width: W - 2 * rw, height: CGFloat(geo.slatHeight)))
                }
            }
            ctx.draw(bar, in: CGRect(x: 0, y: 0, width: W, height: CGFloat(geo.barHeight)))
            if let graffiti {   // lamel ızgarasına hizalı boya tabakası: canlı kepenkteki dilimlerle aynı
                ctx.draw(graffiti, in: CGRect(x: rw, y: 0, width: W - 2 * rw, height: H - CGFloat(geo.boxHeight)))
            }
            ctx.draw(text, in: CGRect(origin: .zero, size: virtual))
            let boxBottom = CGFloat(layout.boxBottomY)
            ctx.draw(rail, in: CGRect(x: 0, y: 0, width: rw, height: boxBottom))
            ctx.saveGState()
            ctx.translateBy(x: W, y: 0); ctx.scaleBy(x: -1, y: 1)
            ctx.draw(rail, in: CGRect(x: 0, y: 0, width: rw, height: boxBottom))
            ctx.restoreGState()
            ctx.draw(box, in: CGRect(x: 0, y: boxBottom, width: W, height: CGFloat(geo.boxHeight)))
        }
    }

    /// Kilit ekranı için: tamamen inik, saatsiz ve ipuçsuz.
    static func closedImage(_ t: ThemeID, pixelSize: CGSize, scale: CGFloat, note: String? = nil,
                            graffiti: CGImage? = nil) -> CGImage {
        let pt = CGSize(width: pixelSize.width / scale, height: pixelSize.height / scale)
        return composeClosed(t, virtual: pt, output: pt, scale: scale, date: nil, showClock: false, note: note, graffiti: graffiti)
    }

    /// Ayarlar kartı önizlemesi (1440×900 sahnenin küçültülmüşü).
    static func preview(_ t: ThemeID, size: CGSize, scale: CGFloat = 2) -> CGImage {
        let virtual = CGSize(width: 1440, height: 1440 * size.height / size.width)
        var c = DateComponents(); c.hour = 18; c.minute = 30; c.year = 2026; c.month = 11; c.day = 23
        let sample = Calendar(identifier: .gregorian).date(from: c)
        return composeClosed(t, virtual: virtual, output: size, scale: scale, date: sample, showClock: true)
    }
}
