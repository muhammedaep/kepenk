import Foundation

/// Kalıcı ayarlar. Anahtar yoksa varsayılan döner.
final class Settings {
    private let store: KeyValueStore

    init(store: KeyValueStore) { self.store = store }

    var theme: ThemeID {
        get { (store.object(forKey: "theme") as? String).flatMap(ThemeID.init(rawValue:)) ?? .krem }
        set { store.set(newValue.rawValue, forKey: "theme") }
    }

    var lockOnClose: Bool {
        get { store.object(forKey: "lockOnClose") as? Bool ?? true }
        set { store.set(newValue, forKey: "lockOnClose") }
    }

    /// 0 = boşta kalınca indirme kapalı
    var idleMinutes: Int {
        get { store.object(forKey: "idleMinutes") as? Int ?? 5 }
        set { store.set(newValue, forKey: "idleMinutes") }
    }

    /// 0…1. v1'de ses kapatıldıysa (soundOn = false) 0'dan başlar.
    var volume: Double {
        get {
            if let v = store.object(forKey: "volume") as? Double { return v }
            if let on = store.object(forKey: "soundOn") as? Bool, !on { return 0 }
            return 0.55
        }
        set { store.set(max(0, min(1, newValue)), forKey: "volume") }
    }

    var showHandle: Bool {
        get { store.object(forKey: "showHandle") as? Bool ?? true }
        set { store.set(newValue, forKey: "showHandle") }
    }

    /// Caffeine gibi: Mac uyumaz, ekran kararmaz.
    var keepAwake: Bool {
        get { store.object(forKey: "keepAwake") as? Bool ?? false }
        set { store.set(newValue, forKey: "keepAwake") }
    }

    /// Kepenk inikken Mac uyumasın (indirme, derleme, render sürsün).
    var awakeWhileClosed: Bool {
        get { store.object(forKey: "awakeWhileClosed") as? Bool ?? true }
        set { store.set(newValue, forKey: "awakeWhileClosed") }
    }

    /// "Yenilikler" penceresinin en son gösterildiği (ya da ilk kurulumdaki) sürüm.
    var lastSeenVersion: String? {
        get { store.object(forKey: "lastSeenVersion") as? String }
        set { store.set(newValue, forKey: "lastSeenVersion") }
    }

    /// Arayüz dili; Türkçe ana dil.
    var language: Lang {
        get { (store.object(forKey: "language") as? String).flatMap(Lang.init(rawValue:)) ?? .tr }
        set { store.set(newValue.rawValue, forKey: "language") }
    }
}
