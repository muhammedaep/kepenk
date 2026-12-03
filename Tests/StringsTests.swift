import Foundation

func stringsTests() {
    for k in S.allCases {
        expect(!tr(k, .tr).isEmpty && !tr(k, .en).isEmpty, "\(k) iki dilde dolu")
    }
    expect(tr(.closeShutter, .tr) == "Kepengi İndir" && tr(.closeShutter, .en) == "Lower Shutter", "örnek")
    expect(Settings(store: MemoryStore()).language == .tr, "varsayılan Türkçe")
    let m = MemoryStore(); m.set("fr", forKey: "language")
    expect(Settings(store: m).language == .tr, "bilinmeyen → tr")
    let r = MemoryStore(); Settings(store: r).language = .en
    expect(Settings(store: r).language == .en, "dil kalıcı")
    // Biçimli metinlerde yer tutucu sayısı iki dilde aynı olmalı (String(format:) çökmesin)
    for k in S.allCases {
        let count = { (s: String) in s.components(separatedBy: "%").count - 1 }
        expect(count(tr(k, .tr)) == count(tr(k, .en)), "\(k) yer tutucu sayısı eşit")
    }
    expect(tr(.whatsNewTitle, .en).contains("%@") && tr(.whatsNew, .tr) == "Yenilikler…", "yenilikler metinleri")
    expect(tr(.graffitiLimit, .en).contains("%ld") && tr(.graffitiEdit, .tr) == "Grafiti Düzenle…", "grafiti metinleri")
    expect(ThemeID.celik.name(.en) == "Steel" && ThemeID.celik.name(.tr) == "Çelik", "tema adları")
}
