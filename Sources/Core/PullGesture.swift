import Foundation

/// Tutamak üzerinde iki parmakla aşağı çekme. Parmak-aşağı yönündeki toplam kaydırma eşiği geçince
/// hareket başına bir kez tetikler.
struct PullGesture {
    var threshold = 24.0
    private(set) var accumulated = 0.0
    private var fired = false

    mutating func reset() {
        accumulated = 0
        fired = false
    }

    /// deltaY: NSEvent.scrollingDeltaY. inverted: isDirectionInvertedFromDevice (doğal kaydırma).
    mutating func feed(deltaY: Double, inverted: Bool) -> Bool {
        guard !fired else { return false }
        accumulated = max(0, accumulated + (inverted ? deltaY : -deltaY))
        if accumulated >= threshold {
            fired = true
            return true
        }
        return false
    }
}
