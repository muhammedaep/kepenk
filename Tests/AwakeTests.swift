func awakeTests() {
    // Ayarlar
    let s = Settings(store: MemoryStore())
    expect(!s.keepAwake && s.awakeWhileClosed, "varsayılan: uyanık tut kapalı, inikken uyuma açık")
    let st = MemoryStore()
    let a = Settings(store: st); a.keepAwake = true; a.awakeWhileClosed = false
    let b = Settings(store: st)
    expect(b.keepAwake && !b.awakeWhileClosed, "uyanık ayarları kalıcı")

    // Karar
    expect(awakeAssertions(keepAwake: false, awakeWhileClosed: true, phase: .open).isEmpty, "açık + mod kapalı → yok")
    expect(awakeAssertions(keepAwake: true, awakeWhileClosed: false, phase: .open) == [.system, .display], "mod → sistem + ekran")
    expect(awakeAssertions(keepAwake: true, awakeWhileClosed: true, phase: .closed) == [.system, .display], "mod + inik → sistem + ekran")
    expect(awakeAssertions(keepAwake: false, awakeWhileClosed: true, phase: .closed) == [.system], "inik → sistem")
    expect(awakeAssertions(keepAwake: false, awakeWhileClosed: true, phase: .falling) == [.system], "inerken → sistem")
    expect(awakeAssertions(keepAwake: false, awakeWhileClosed: false, phase: .closed).isEmpty, "ayar kapalı → yok")

    // Boşta indirme kendi assertion'ımızı saymamalı
    let me = 42
    let mine: [Int: [[String: Any]]] = [me: [["AssertType": "PreventUserIdleDisplaySleep"]]]
    expect(!externalDisplaySleepPrevented(byProcess: mine, ownPID: me), "kendi assertion'ım sayılmaz")
    var other = mine
    other[7] = [["AssertType": "PreventUserIdleDisplaySleep"]]
    expect(externalDisplaySleepPrevented(byProcess: other, ownPID: me), "başkasınınki sayılır")
    expect(externalDisplaySleepPrevented(byProcess: [7: [["AssertType": "NoDisplaySleepAssertion"]]], ownPID: me), "eski ad da sayılır")
    expect(!externalDisplaySleepPrevented(byProcess: [7: [["AssertType": "PreventUserIdleSystemSleep"]]], ownPID: me), "sistem uykusu engeli ekranı engellemez")
}
