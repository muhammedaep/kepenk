import Foundation

enum LockStage: Equatable { case idle, settling, verifying(since: Double), locked }
enum LockCommand: Equatable { case none, callLock, restoreWallpapers, reportFailure }

/// Kepenk'in başlattığı kilidin yaşam döngüsü:
/// idle → settling (duvar kâğıdı oturuyor) → verifying (kilit çağrıldı, bekleniyor) → locked → idle.
/// `.reportFailure` geri yüklemeyi de gerektirir.
struct LockFlow {
    var stage: LockStage
    var verifyTimeout = 5.0

    var isActive: Bool { stage != .idle }

    mutating func start() -> LockCommand {
        guard stage == .idle else { return .none }
        stage = .settling
        return .none
    }

    mutating func settleElapsed(now: Double) -> LockCommand {
        guard stage == .settling else { return .none }
        stage = .verifying(since: now)
        return .callLock
    }

    mutating func shutterOpened() -> LockCommand {
        guard stage == .settling else { return .none }
        stage = .idle
        return .restoreWallpapers
    }

    mutating func poll(now: Double, screenLocked: Bool) -> LockCommand {
        guard case .verifying(let since) = stage else { return .none }
        if screenLocked {
            stage = .locked
            return .none
        }
        if now - since > verifyTimeout {
            stage = .idle
            return .reportFailure
        }
        return .none
    }

    mutating func unlocked() -> LockCommand {
        switch stage {
        case .locked, .verifying:
            stage = .idle
            return .restoreWallpapers
        default:
            return .none
        }
    }
}
