import AppKit

let args = CommandLine.arguments
if let i = args.firstIndex(of: "--render-previews"), i + 1 < args.count {
    renderPreviews(to: args[i + 1])
    exit(0)
}

if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
    let url = URL(fileURLWithPath: args[i + 1])
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    // .iconset düzeni: icon_<n>x<n>.png ve icon_<n>x<n>@2x.png
    for n in [16, 32, 128, 256, 512] {
        for (px, suffix) in [(n, ""), (n * 2, "@2x")] {
            let rep = NSBitmapImageRep(cgImage: ThemeArt.appIcon(pixels: px))
            try? rep.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent("icon_\(n)x\(n)\(suffix).png"))
        }
    }
    exit(0)
}

if let i = args.firstIndex(of: "--render-graffiti"), i + 1 < args.count {
    renderGraffiti(to: args[i + 1])
    exit(0)
}

if args.contains("--self-check") {   // tanı: kilitlemeden temel sistem API'lerini dener
    print("lock API:", LockManager.lockAPIAvailable ? "ok" : "YOK")
    print("screen locked:", LockManager.isScreenLocked())
    print("updater key:", Updater.hasPublicKey ? "ok" : "yer tutucu")
    exit(LockManager.lockAPIAvailable ? 0 : 1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

/// Hata ayıklama: her tema için önizleme, kilit ekranı ve kutu resimlerini PNG olarak yazar.
func renderPreviews(to dir: String) {
    let url = URL(fileURLWithPath: dir)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    func save(_ img: CGImage, _ name: String) {
        let rep = NSBitmapImageRep(cgImage: img)
        try? rep.representation(using: .png, properties: [:])?.write(to: url.appendingPathComponent(name))
    }
    for t in ThemeID.allCases {
        save(ThemeArt.preview(t, size: CGSize(width: 240, height: 150)), "\(t.rawValue)-preview.png")
        save(ThemeArt.closedImage(t, pixelSize: CGSize(width: 3600, height: 2338), scale: 2), "\(t.rawValue)-closed.png")
        save(ThemeArt.boxImage(t, width: 600, scale: 2), "\(t.rawValue)-box.png")
        save(ThemeArt.closedImage(t, pixelSize: CGSize(width: 3600, height: 2338), scale: 2,
                                  note: "Toplantıdayım,\n15:30'da dönerim.\n— Ben"), "\(t.rawValue)-note.png")
    }
}

/// Hata ayıklama: örnek bir grafitiyi geçici bir kolaja koyar; kilit resmini, lamel lamel
/// (katmanlı) kapalı kepengi ve iniş anını PNG olarak yazar. Kullanıcının kolajına dokunmaz.
func renderGraffiti(to dir: String) {
    let out = URL(fileURLWithPath: dir)
    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("kepenk-graffiti-\(UUID().uuidString)")
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tmp) }
    func save(_ img: CGImage, _ url: URL) {
        try? NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])?.write(to: url)
    }

    // Örnek PNG: saydam zemin, renkli ve kontürlü "KEPENK"; altta yön için kırmızı şerit.
    let sample = ThemeArt.bitmap(size: CGSize(width: 800, height: 320), scale: 1) { ctx in
        let s = NSAttributedString(string: "KEPENK", attributes: [
            .font: NSFont.systemFont(ofSize: 190, weight: .black),
            .foregroundColor: NSColor(calibratedRed: 0.95, green: 0.25, blue: 0.55, alpha: 1),
            .strokeColor: NSColor(calibratedRed: 0.1, green: 0.1, blue: 0.35, alpha: 1), .strokeWidth: -4,
        ])
        s.draw(at: NSPoint(x: 20, y: 60))
        ctx.setFillColor(NSColor.systemYellow.cgColor)
        ctx.fill(CGRect(x: 20, y: 10, width: 760, height: 36))
    }
    let samplePath = tmp.appendingPathComponent("sample-src.png")
    save(sample, samplePath)

    let lib = GraffitiLibrary(store: GraffitiStore(dir: tmp.appendingPathComponent("store")))
    guard let imported = try? lib.importImage(at: samplePath) else { print("içe alma başarısız"); return }
    let size = CGSize(width: 1512, height: 982), scale: CGFloat = 2
    let face = ThemeArt.faceSize(screen: size)
    let fit = FaceFit(refAspect: Double(face.height / face.width), faceWidth: Double(face.width), faceHeight: Double(face.height))
    var c = GraffitiCollage.empty
    c.refAspect = Double(face.height / face.width)
    let base = GraffitiPiece(id: UUID(), file: imported.file, cx: 0, cy: 0, width: 0, aspect: imported.aspect, rotation: 0)
    let w1 = Double(face.width) * 0.4
    c.pieces.append(fit.piece(base, from: PieceFrame(cx: Double(face.width) / 2, cy: Double(face.height) * 0.55,
                                                     w: w1, h: w1 * imported.aspect, rotation: 0)))
    var second = base; second.id = UUID()
    let w2 = Double(face.width) * 0.25
    c.pieces.append(fit.piece(second, from: PieceFrame(cx: Double(face.width) * 0.3, cy: Double(face.height) * 0.2,
                                                       w: w2, h: w2 * imported.aspect, rotation: 20 * .pi / 180)))
    guard let sheet = ThemeArt.paintSheet(c, lib: lib, theme: .krem, face: face, scale: scale) else { print("boya yok"); return }
    save(sheet, out.appendingPathComponent("graffiti-sheet.png"))
    save(ThemeArt.closedImage(.krem, pixelSize: CGSize(width: size.width * scale, height: size.height * scale), scale: scale,
                              graffiti: sheet), out.appendingPathComponent("graffiti-closed.png"))

    let view = ShutterView(frame: NSRect(origin: .zero, size: size), controller: nil)
    view.setTheme(.krem, showClock: false)
    view.setPaint(sheet)
    for (name, layout) in [
        ("graffiti-slats.png", layoutShutter(progress: 1, velocity: 0, shake: 0, box: 1, resting: true, time: 0,
                                             screenHeight: Double(size.height))),
        ("graffiti-falling.png", layoutShutter(progress: 0.8, velocity: 1.6, shake: 0, box: 1, resting: false, time: 0.3,
                                               screenHeight: Double(size.height))),
    ] {
        view.apply(layout)
        let ctx = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        view.layer!.render(in: ctx)
        save(ctx.makeImage()!, out.appendingPathComponent(name))
    }
    print("✓ \(out.path)")
}
