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
