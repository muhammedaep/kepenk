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
    expect(dateLocale(.en).identifier == "en_US" && dateLocale(.tr).identifier == "tr_TR", "tarih yerel ayarı")
    // Biçimli metinlerde yer tutucu sayısı iki dilde aynı olmalı (String(format:) çökmesin)
    for k in S.allCases {
        let count = { (s: String) in s.components(separatedBy: "%").count - 1 }
        expect(count(tr(k, .tr)) == count(tr(k, .en)), "\(k) yer tutucu sayısı eşit")
    }
    // Tarih: Review Focus 5 — İngilizce tarih İngilizce gün adı verir
    let d = Date(timeIntervalSince1970: 1_795_000_000)   // bir Pazartesi değilse de gün adı İngilizce olmalı
    let f = DateFormatter(); f.locale = dateLocale(.en); f.dateFormat = dateFormat(.en)
    let en = f.string(from: d)
    expect(["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"].contains { en.contains($0) }, "İngilizce gün adı: \(en)")
    expect(tr(.graffitiLimit, .en).contains("%ld") && tr(.graffitiEdit, .tr) == "Grafiti Düzenle…", "grafiti metinleri")
    expect(ThemeID.celik.name(.en) == "Steel" && ThemeID.celik.name(.tr) == "Çelik", "tema adları")
}
