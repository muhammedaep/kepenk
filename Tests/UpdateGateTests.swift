func updateGateTests() {
    expect(updatesAllowed(phase: .open, screenLocked: false, screenSaverRunning: false), "serbest")
    expect(!updatesAllowed(phase: .closed, screenLocked: false, screenSaverRunning: false), "kepenk inik")
    expect(!updatesAllowed(phase: .falling, screenLocked: false, screenSaverRunning: false), "hareket halinde")
    expect(!updatesAllowed(phase: .open, screenLocked: true, screenSaverRunning: false), "kilitli")
    expect(!updatesAllowed(phase: .open, screenLocked: false, screenSaverRunning: true), "ekran koruyucu")
}
