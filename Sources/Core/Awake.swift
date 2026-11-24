import Foundation

enum AwakeAssertion: Hashable { case system, display }

/// Hangi uyku engelleri tutulmalı? Mod açıkken sistem + ekran; kepenk inikken (ayar açıksa) sistem.
func awakeAssertions(keepAwake: Bool, awakeWhileClosed: Bool, phase: ShutterPhase) -> Set<AwakeAssertion> {
    if keepAwake { return [.system, .display] }
    if awakeWhileClosed && phase != .open { return [.system] }
    return []
}

/// IOPMCopyAssertionsByProcess çıktısında, Kepenk dışında ekran uykusunu engelleyen biri var mı?
func externalDisplaySleepPrevented(byProcess: [Int: [[String: Any]]], ownPID: Int) -> Bool {
    let types: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
    return byProcess.contains { pid, list in
        pid != ownPID && list.contains { types.contains($0["AssertType"] as? String ?? "") }
    }
}
