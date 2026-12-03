import Foundation

/// Noktalı sürümleri sayısal karşılaştırır: <0, 0, >0. Eksik parçalar 0 sayılır.
func compareVersions(_ a: String, _ b: String) -> Int {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
        if p != q { return p < q ? -1 : 1 }
    }
    return 0
}

/// "Yenilikler" penceresi bir kez, yalnızca güncellemeden sonra gösterilir.
/// `lastSeen` nil: 1.1 öncesi sürümden güncelleme (`priorLaunch`) ya da ilk kurulum.
func shouldShowWhatsNew(lastSeen: String?, current: String, priorLaunch: Bool) -> Bool {
    guard let lastSeen else { return priorLaunch }
    return compareVersions(lastSeen, current) < 0
}

/// CHANGELOG.md'den bir sürümün maddeleri. Türkçe maddeler başlığın altında;
/// İngilizceler "### English" alt başlığında (yoksa Türkçe döner).
func changelogSection(_ markdown: String, version: String, lang: Lang) -> [String] {
    var inSection = false, inEnglish = false
    var tr: [String] = [], en: [String] = []
    for raw in markdown.components(separatedBy: .newlines) {
        let line = raw.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("## ") {
            if inSection { break }
            inSection = line.dropFirst(3).trimmingCharacters(in: .whitespaces) == version
            continue
        }
        guard inSection else { continue }
        if line.hasPrefix("### ") { inEnglish = line.lowercased().contains("english"); continue }
        guard line.hasPrefix("- ") else { continue }
        let item = String(line.dropFirst(2))
        if inEnglish { en.append(item) } else { tr.append(item) }
    }
    return lang == .en && !en.isEmpty ? en : tr
}
