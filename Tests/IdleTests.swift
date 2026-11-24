func idleTests() {
    func idle(_ secs: Double, min: Int = 5, phase: ShutterPhase = .open, video: Bool = false,
              keepAwake: Bool = false, locked: Bool = false, console: Bool = true) -> Bool {
        shouldIdleClose(idleSeconds: secs, minutes: min, phase: phase, displaySleepPrevented: { video },
                        keepAwake: keepAwake, screenLocked: locked, onConsole: console)
    }
    expect(idle(301), "5 dk boşta → in")
    expect(!idle(299), "süre dolmadı")
    expect(!idle(9999, min: 0), "kapalı")
    expect(!idle(9999, phase: .dragging), "sürüklerken inmez")
    expect(!idle(9999, video: true), "video oynarken inmez")
    expect(!idle(600, keepAwake: true), "Uyanık Tut açık → indirme")
    expect(!idle(600, locked: true), "ekran kilitli → indirme")
    expect(!idle(600, console: false), "oturum konsolda değil → indirme")
    var asked = false
    _ = shouldIdleClose(idleSeconds: 10, minutes: 5, phase: .open, displaySleepPrevented: { asked = true; return false },
                        keepAwake: false, screenLocked: false, onConsole: true)
    expect(!asked, "eşik altında assertion listesi sorgulanmaz")
}
