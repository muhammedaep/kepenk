import AppKit
import IOKit.pwr_mgt

/// Uyku engellerini (IOKit assertion) verilen kümeyle eşitler.
final class AwakeManager {
    private var held: [AwakeAssertion: IOPMAssertionID] = [:]

    func apply(_ wanted: Set<AwakeAssertion>) {
        for (kind, id) in held where !wanted.contains(kind) {
            IOPMAssertionRelease(id)
            held[kind] = nil
        }
        for kind in wanted where held[kind] == nil {
            let type = kind == .system ? kIOPMAssertionTypePreventUserIdleSystemSleep
                                       : kIOPMAssertionTypePreventUserIdleDisplaySleep
            var id = IOPMAssertionID(0)
            let reason = "Kepenk keep-awake" as CFString
            if IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &id) == kIOReturnSuccess {
                held[kind] = id
            }
        }
    }

    /// Kepenk dışında biri (video, görüşme) ekran uykusunu engelliyor mu?
    static func othersPreventDisplaySleep() -> Bool {
        var raw: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&raw) == kIOReturnSuccess,
              let dict = raw?.takeRetainedValue() as NSDictionary? else { return false }
        var byProcess: [Int: [[String: Any]]] = [:]
        for (k, v) in dict {
            guard let pid = (k as? NSNumber)?.intValue, let list = v as? [[String: Any]] else { continue }
            byProcess[pid] = list
        }
        return externalDisplaySleepPrevented(byProcess: byProcess, ownPID: Int(ProcessInfo.processInfo.processIdentifier))
    }

    /// Menü çubuğu ikonu; açıkken köşesinde şimşek rozeti.
    static func statusIcon(awake: Bool) -> NSImage? {
        let cfg = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        guard let base = NSImage(systemSymbolName: "door.garage.closed", accessibilityDescription: "Kepenk")?
            .withSymbolConfiguration(cfg) else { return nil }
        guard awake, let bolt = NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 9, weight: .black)) else {
            base.isTemplate = true
            return base
        }
        let size = NSSize(width: base.size.width + 4, height: max(base.size.height, 18))
        let img = NSImage(size: size, flipped: false) { _ in
            base.draw(in: NSRect(x: 0, y: (size.height - base.size.height) / 2, width: base.size.width, height: base.size.height))
            let b = NSRect(x: size.width - bolt.size.width - 0.5, y: 0, width: bolt.size.width, height: bolt.size.height)
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(ovalIn: b.insetBy(dx: -2, dy: -1.5)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            bolt.draw(in: b)
            return true
        }
        img.isTemplate = true
        img.accessibilityDescription = L(.statusAXOn)
        return img
    }
}
