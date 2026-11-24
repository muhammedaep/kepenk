import Foundation

/// Geçerli arayüz dili (Ayarlar'dan).
var appLanguage: Lang { Settings(store: UserDefaults.standard).language }

/// Geçerli dilde metin.
func L(_ key: S) -> String { tr(key, appLanguage) }

/// Geçerli dilde biçimli metin.
func L(_ key: S, _ args: CVarArg...) -> String { String(format: tr(key, appLanguage), arguments: args) }
