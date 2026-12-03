import Foundation

/// Ayarlardaki bütün anahtarlar (paket kimliği değişiminde taşınır).
let settingsKeys = ["theme", "lockOnClose", "idleMinutes", "volume", "soundOn",
                    "showHandle", "keepAwake", "awakeWhileClosed", "language", "lastSeenVersion"]

/// Ayar anahtarlarını eski alandan yenisine bir kez kopyalar. Hedefte olan anahtarın üzerine yazmaz.
/// Taşıma yapıldıysa true döner.
@discardableResult
func migrateSettings(from old: KeyValueStore, to new: KeyValueStore, keys: [String], marker: String) -> Bool {
    guard new.object(forKey: marker) == nil else { return false }
    for k in keys where new.object(forKey: k) == nil {
        if let v = old.object(forKey: k) { new.set(v, forKey: k) }
    }
    new.set(true, forKey: marker)
    return true
}
