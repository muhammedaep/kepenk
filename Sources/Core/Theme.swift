import Foundation

struct RGBA: Equatable {
    var r, g, b, a: Double

    init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    /// "#rrggbb" biçimi.
    init(hex: String, a: Double = 1) {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let v = UInt32(h, radix: 16) ?? 0
        self.init(r: Double((v >> 16) & 0xff) / 255, g: Double((v >> 8) & 0xff) / 255, b: Double(v & 0xff) / 255, a: a)
    }

    init(r255: Double, g255: Double, b255: Double, a: Double) {
        self.init(r: r255 / 255, g: g255 / 255, b: b255 / 255, a: a)
    }

}


struct ThemePalette {
    /// Lamel degrade durakları, lamelin üstünden altına: [üst, parlama, orta, alt]
    var slat: [RGBA]
    /// [üst yüz, ön yüz üstü, ön yüz altı]
    var box: [RGBA]
    /// Alt profil [üst, alt]
    var bar: [RGBA]
    var rail: RGBA
}

enum ThemeID: String, CaseIterable {
    case krem, celik, antrasit

    var displayName: String {
        switch self {
        case .krem: return "Krem"
        case .celik: return "Çelik"
        case .antrasit: return "Antrasit"
        }
    }

    // Renkler tarayıcı taslağından (renk-karakter.html).
    var palette: ThemePalette {
        switch self {
        case .krem:
            return ThemePalette(
                slat: ["#bdb8a9", "#f1eee5", "#ddd8ca", "#a9a495"].map { RGBA(hex: $0) },
                box: ["#f6f4ee", "#ebe8df", "#b9b4a6"].map { RGBA(hex: $0) },
                bar: ["#d8d3c4", "#5d594f"].map { RGBA(hex: $0) },
                rail: RGBA(hex: "#cfcabc"))
        case .celik:
            return ThemePalette(
                slat: ["#4a4e55", "#c9ccd2", "#a3a7ae", "#55585e"].map { RGBA(hex: $0) },
                box: ["#7d8189", "#5d6168", "#2b2d31"].map { RGBA(hex: $0) },
                bar: ["#8c9097", "#1e1f22"].map { RGBA(hex: $0) },
                rail: RGBA(hex: "#6a6d73"))
        case .antrasit:
            return ThemePalette(
                slat: ["#1b1d20", "#3d4045", "#33363a", "#16171a"].map { RGBA(hex: $0) },
                box: ["#4a4d52", "#34373b", "#16171a"].map { RGBA(hex: $0) },
                bar: ["#3a3d41", "#0c0d0e"].map { RGBA(hex: $0) },
                rail: RGBA(hex: "#2a2c30"))
        }
    }
}
