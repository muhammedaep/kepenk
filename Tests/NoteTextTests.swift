func noteTextTests() {
    expect(normalizeNote("  ") == nil, "boş → nil")
    expect(normalizeNote("\n\n") == nil, "sadece satır sonu → nil")
    expect(normalizeNote(" a \n") == "a", "kırpılır")
    let nine = (1...9).map { "satır \($0)" }.joined(separator: "\n")
    expect(normalizeNote(nine)?.split(separator: "\n", omittingEmptySubsequences: false).count == 6, "en fazla 6 satır")
    let long = String(repeating: "ş", count: 250)
    expect(normalizeNote(long)?.count == 200, "en fazla 200 karakter")
    expect(normalizeNote("Toplantıdayım,\n15:30'da dönerim.") == "Toplantıdayım,\n15:30'da dönerim.", "normal not aynen kalır")
}
