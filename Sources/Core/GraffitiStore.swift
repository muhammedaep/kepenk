import Foundation

let graffitiMaxPieces = 40
let graffitiMaxFileBytes = 50 * 1024 * 1024

/// Kolaj kaydı: <dir>/collage.json + <dir>/<uuid>.png
final class GraffitiStore {
    let dir: URL
    private let fm = FileManager.default
    private var jsonURL: URL { dir.appendingPathComponent("collage.json") }

    init(dir: URL) { self.dir = dir }

    func url(for p: GraffitiPiece) -> URL { dir.appendingPathComponent(p.file) }

    /// Dosya yoksa boş kolaj; bozuksa .bak olarak bırakılır ve boş kolaj döner.
    func load() -> GraffitiCollage {
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let data = try? Data(contentsOf: jsonURL) else { return .empty }
        if let c = try? JSONDecoder().decode(GraffitiCollage.self, from: data) { return c }
        let bak = dir.appendingPathComponent("collage.json.bak")
        try? fm.removeItem(at: bak)
        try? fm.moveItem(at: jsonURL, to: bak)
        return .empty
    }

    /// Atomik yazar (geçici dosya + yer değiştirme).
    @discardableResult
    func save(_ c: GraffitiCollage) -> Bool {
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let enc = JSONEncoder()
            enc.outputFormatting = [.sortedKeys]
            let tmp = dir.appendingPathComponent("collage.json.tmp")
            try enc.encode(c).write(to: tmp)
            if fm.fileExists(atPath: jsonURL.path) {
                _ = try fm.replaceItemAt(jsonURL, withItemAt: tmp)
            } else {
                try fm.moveItem(at: tmp, to: jsonURL)
            }
            return true
        } catch {
            return false
        }
    }

    /// Dosyası eksik parçaları çıkarır (çizim ve düzenleme için).
    func existing(_ c: GraffitiCollage) -> GraffitiCollage {
        var r = c
        r.pieces = c.pieces.filter { fm.fileExists(atPath: url(for: $0).path) }
        return r
    }

    /// Kolajda olmayan PNG'leri siler.
    func removeOrphans(keeping c: GraffitiCollage) {
        let keep = Set(c.pieces.map(\.file))
        let names = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
        for n in names where n.lowercased().hasSuffix(".png") && !keep.contains(n) {
            try? fm.removeItem(at: dir.appendingPathComponent(n))
        }
    }
}

/// Düzenleme oturumu için geri alma yığını.
struct GraffitiHistory {
    private var stack: [GraffitiCollage] = []
    private let limit: Int

    init(limit: Int = 50) { self.limit = limit }

    var canUndo: Bool { !stack.isEmpty }

    mutating func push(_ c: GraffitiCollage) {
        stack.append(c)
        if stack.count > limit { stack.removeFirst(stack.count - limit) }
    }

    mutating func undo() -> GraffitiCollage? { stack.popLast() }

    /// Bir etkileşimin sonunda: yalnızca bir şey değiştiyse önceki hâli geçmişe ekler.
    mutating func record(before: GraffitiCollage, after: GraffitiCollage) {
        if before != after { push(before) }
    }
}
