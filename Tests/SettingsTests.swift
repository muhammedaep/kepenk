func settingsTests() {
    let s = Settings(store: MemoryStore())
    expect(s.theme == .krem && s.lockOnClose && s.idleMinutes == 5, "defaults")
    expectNear(s.volume, 0.55, tol: 1e-9, "default volume")
    expect(s.showHandle, "default toggles")
    expect(s.lastSeenVersion == nil, "son görülen sürüm başta yok")
    let v = MemoryStore(); Settings(store: v).lastSeenVersion = "1.1.0"
    expect(Settings(store: v).lastSeenVersion == "1.1.0", "son görülen sürüm kalıcı")

    let m = MemoryStore()
    m.set(false, forKey: "soundOn")
    expectNear(Settings(store: m).volume, 0, tol: 1e-9, "v1 soundOn=false → volume 0")

    let r = MemoryStore()
    let a = Settings(store: r)
    a.theme = .antrasit
    a.idleMinutes = 15
    a.lockOnClose = false
    a.volume = 0.3
    let b = Settings(store: r)
    expect(b.theme == .antrasit && b.idleMinutes == 15 && !b.lockOnClose, "round trip")
    expectNear(b.volume, 0.3, tol: 1e-9, "volume round trip")

    r.set("bozuk", forKey: "theme")
    expect(Settings(store: r).theme == .krem, "unknown theme → krem")
}
