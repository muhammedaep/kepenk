import Foundation

let noteMaxLines = 6
let noteMaxChars = 200

/// Kepenge yapıştırılacak notu sınırlar: kırpar, en fazla 6 satır ve 200 karakter. Boşsa nil.
func normalizeNote(_ raw: String) -> String? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    let lines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).prefix(noteMaxLines)
    let joined = lines.joined(separator: "\n")
    return String(joined.prefix(noteMaxChars)).trimmingCharacters(in: .whitespacesAndNewlines)
}
