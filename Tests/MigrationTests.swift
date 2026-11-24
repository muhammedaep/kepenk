import Foundation

func migrationTests() {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("kepenk-test-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("pending.json")
    let rec = WallpaperRecord(displayUUID: "D1", originalPath: "/w/a.jpg", backupPath: nil, shutterPath: "/k/lock.png")

    // Dosyaya kaydet / oku
    let p = PendingWallpapers(fileURL: file, legacy: nil)
    p.save([rec])
    expect(p.load().map(\.displayUUID) == ["D1"], "dosyaya yaz → oku")
    p.save([])
    expect(!FileManager.default.fileExists(atPath: file.path), "boş kayıt dosyayı siler")

    // Eski UserDefaults kaydından taşıma (paket kimliği değişimi)
    let old = MemoryStore()
    old.set(try! JSONEncoder().encode([rec]), forKey: "pendingWallpapers")
    let q = PendingWallpapers(fileURL: file, legacy: old)
    expect(q.load().map(\.displayUUID) == ["D1"], "eski kayıt taşınır")
    expect(old.object(forKey: "pendingWallpapers") == nil, "eski anahtar silinir")
    expect(PendingWallpapers(fileURL: file, legacy: nil).load().count == 1, "taşınan kayıt dosyada")

    // Dosyaya yazılamazsa eski kayıt silinmez (veri kaybı olmasın)
    let old2 = MemoryStore()
    old2.set(try! JSONEncoder().encode([rec]), forKey: "pendingWallpapers")
    let bad = PendingWallpapers(fileURL: URL(fileURLWithPath: "/dev/null/kepenk/pending.json"), legacy: old2)
    expect(bad.load().map(\.displayUUID) == ["D1"], "yazılamasa da kayıt döner")
    expect(old2.object(forKey: "pendingWallpapers") != nil, "yazılamadıysa eski anahtar korunur")

    // Bozuk dosya
    try? "bozuk".data(using: .utf8)!.write(to: file)
    expect(PendingWallpapers(fileURL: file, legacy: nil).load().isEmpty, "bozuk dosya → boş, çökme yok")

    // Ayar taşıma
    let from = MemoryStore(), to = MemoryStore()
    from.set("antrasit", forKey: "theme")
    from.set(15, forKey: "idleMinutes")
    to.set(30, forKey: "idleMinutes")
    expect(migrateSettings(from: from, to: to, keys: settingsKeys, marker: "m"), "ilk taşıma yapılır")
    expect(to.object(forKey: "theme") as? String == "antrasit", "tema taşındı")
    expect(to.object(forKey: "idleMinutes") as? Int == 30, "hedefteki değer ezilmez")
    expect(!migrateSettings(from: from, to: to, keys: settingsKeys, marker: "m"), "ikinci kez taşınmaz")
    expect(settingsKeys.contains("language") && settingsKeys.contains("keepAwake"), "yeni anahtarlar listede")
}
