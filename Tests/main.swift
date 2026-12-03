import Foundation

group("sanity") { expect(1 + 1 == 2, "sanity") }
group("settings", settingsTests)
group("theme", themeTests)
group("physics", physicsTests)
group("slatLayout", slatLayoutTests)
group("wallpaperPlan", wallpaperPlanTests)
group("noteText", noteTextTests)
group("wallpaperSafety", wallpaperSafetyTests)
group("idle", idleTests)
group("awake", awakeTests)
group("pullGesture", pullGestureTests)
group("lockFlow", lockFlowTests)
group("migration", migrationTests)
group("handlePlacement", handlePlacementTests)
group("overlayRebuild", overlayRebuildTests)
group("strings", stringsTests)
group("updateGate", updateGateTests)
group("graffiti", graffitiTests)
group("graffitiStore", graffitiStoreTests)

print("\(testGroups) test grubu, \(testFailures) hata")
exit(testFailures == 0 ? 0 : 1)
