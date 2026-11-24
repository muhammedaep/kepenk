import Foundation

extension UserDefaults: KeyValueStore {}

/// Paket kimliği değişmeden önceki ayar alanı.
let legacyDefaultsDomain = "app.kepenk.Kepenk"

/// Önce güncel alana, sonra eski paket kimliğinin alanına bakan depo (bekleyen kayıt taşıma için).
final class LegacyChainStore: KeyValueStore {
    private let stores: [UserDefaults]
    init() { stores = [UserDefaults.standard] + [UserDefaults(suiteName: legacyDefaultsDomain)].compactMap { $0 } }
    func object(forKey k: String) -> Any? { stores.lazy.compactMap { $0.object(forKey: k) }.first }
    func set(_ v: Any?, forKey k: String) { stores[0].set(v, forKey: k) }
    func removeObject(forKey k: String) { stores.forEach { $0.removeObject(forKey: k) } }
}
