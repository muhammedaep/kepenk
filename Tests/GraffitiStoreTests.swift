import Foundation

private func tempDir() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("kepenk-test-\(UUID().uuidString)")
}

private func sample(_ files: [String]) -> GraffitiCollage {
    GraffitiCollage(pieces: files.map {
        GraffitiPiece(id: UUID(), file: $0, cx: 0.5, cy: 0.5, width: 0.2, aspect: 1, rotation: 0)
    }, visible: true, refAspect: 0.625)
}

func graffitiStoreTests() {
    let fm = FileManager.default

    // Boş klasör
    let d0 = tempDir()
    expect(GraffitiStore(dir: d0).load() == .empty, "boş klasör → boş kolaj")

    // save → load
    let d1 = tempDir(), s1 = GraffitiStore(dir: d1)
    let c1 = sample(["a.png", "b.png"])
    expect(s1.save(c1), "kayıt başarılı")
    expect(GraffitiStore(dir: d1).load() == c1, "kaydedilen geri okunur")
    let leftovers = (try? fm.contentsOfDirectory(atPath: d1.path))?.filter { $0.hasSuffix(".tmp") } ?? []
    expect(leftovers.isEmpty, "geçici dosya kalmaz")

    // Bozuk JSON
    let d2 = tempDir(), s2 = GraffitiStore(dir: d2)
    try? fm.createDirectory(at: d2, withIntermediateDirectories: true)
    try? "{bozuk".write(to: d2.appendingPathComponent("collage.json"), atomically: true, encoding: .utf8)
    expect(s2.load() == .empty, "bozuk JSON → boş kolaj")
    let bak = try? String(contentsOf: d2.appendingPathComponent("collage.json.bak"), encoding: .utf8)
    expect(bak == "{bozuk", "bozuk dosya .bak olarak saklanır")

    // missingFilesTests
    let d3 = tempDir(), s3 = GraffitiStore(dir: d3)
    let c3 = sample(["var.png", "yok.png"])
    _ = s3.save(c3)
    fm.createFile(atPath: d3.appendingPathComponent("var.png").path, contents: Data([1]))
    expect(s3.existing(c3).pieces.map(\.file) == ["var.png"], "eksik dosyalı parça atlanır")
    expect(s3.load().pieces.count == 2, "kayıtta kalır")
    expect(s3.url(for: c3.pieces[0]) == d3.appendingPathComponent("var.png"), "dosya yolu")

    // removeOrphans
    fm.createFile(atPath: d3.appendingPathComponent("artik.png").path, contents: Data([1]))
    s3.removeOrphans(keeping: c3)
    expect(!fm.fileExists(atPath: d3.appendingPathComponent("artik.png").path), "artık PNG silinir")
    expect(fm.fileExists(atPath: d3.appendingPathComponent("var.png").path), "kolajdaki PNG kalır")
    expect(fm.fileExists(atPath: d3.appendingPathComponent("collage.json").path), "kayıt dosyasına dokunulmaz")

    // Geçmiş
    let h1 = sample(["1"]), h2 = sample(["2"]), h3 = sample(["3"])
    var hist = GraffitiHistory()
    expect(!hist.canUndo, "başta geri alınacak yok")
    hist.push(h1); hist.push(h2); hist.push(h3)
    expect(hist.undo() == h3 && hist.undo() == h2 && hist.undo() == h1 && hist.undo() == nil, "sırayla geri al")
    var small = GraffitiHistory(limit: 2)
    small.push(h1); small.push(h2); small.push(h3)
    expect(small.undo() == h3 && small.undo() == h2 && small.undo() == nil, "sınır 2")

    // Değişmeyen etkileşim geçmişe adım eklemez (düz tıklama ⌘Z'yi boşa harcamasın)
    var lazy = GraffitiHistory()
    lazy.record(before: h1, after: h1)
    expect(!lazy.canUndo, "değişiklik yoksa adım yok")
    lazy.record(before: h1, after: h2)
    expect(lazy.undo() == h1 && !lazy.canUndo, "değişiklik varsa önceki hâl geri gelir")

    // Düzenlemede gizli kolaj da görünür olur
    var hidden = sample(["a.png"]); hidden.visible = false
    expect(hidden.forEditing.visible && hidden.forEditing.pieces == hidden.pieces, "düzenleme kopyası görünür")

    for d in [d0, d1, d2, d3] { try? fm.removeItem(at: d) }
}
