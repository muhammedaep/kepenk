import Foundation

/// Güncelleme penceresi gösterilebilir ya da kurulum yapılabilir mi?
/// Kepenk inikken/hareket halindeyken, ekran kilitliyken ya da ekran koruyucu çalışırken hayır.
func updatesAllowed(phase: ShutterPhase, screenLocked: Bool, screenSaverRunning: Bool) -> Bool {
    phase == .open && !screenLocked && !screenSaverRunning
}
