func themeTests() {
    expect(ThemeID.allCases.map(\.rawValue) == ["krem", "celik", "antrasit"], "ids")
    expect(ThemeID.celik.displayName == "Çelik", "display name")
    expect(ThemeID.krem.displayName == "Krem" && ThemeID.antrasit.displayName == "Antrasit", "display names")

    expect(ThemeID.antrasit.palette.clock.luminance > 0.8, "antrasit saat açık renk")
    expect(ThemeID.krem.palette.clock.luminance < 0.4, "krem saat koyu")
    expect(RGBA(hex: "#f1eee5") == ThemeID.krem.palette.slat[1], "krem parlama rengi taslaktan")
    for t in ThemeID.allCases {
        expect(t.palette.slat.count == 4 && t.palette.box.count == 3 && t.palette.bar.count == 2, "\(t) durak sayıları")
    }
}
