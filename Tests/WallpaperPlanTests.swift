import Foundation

func wallpaperPlanTests() {
    let rec = WallpaperRecord(displayUUID: "A", originalPath: "/w/orig.jpeg", backupPath: "/k/backup-A.jpeg", shutterPath: "/k/lock-A-1.png")
    let all: Set<String> = ["A"]
    let ours: (String) -> String? = { _ in "/k/lock-A-1.png" }

    // Orijinal varsa ona dön
    expect(planRestore(records: [rec], connected: all, currentPath: ours, fileExists: { _ in true })
           == [.restore(displayUUID: "A", path: "/w/orig.jpeg")], "orijinal mevcut → orijinal")
    // Orijinal silinmişse yedeğe dön
    expect(planRestore(records: [rec], connected: all, currentPath: ours, fileExists: { $0 == "/k/backup-A.jpeg" })
           == [.restore(displayUUID: "A", path: "/k/backup-A.jpeg")], "orijinal yok → yedek")
    // İkisi de yoksa bırak
    expect(planRestore(records: [rec], connected: all, currentPath: ours, fileExists: { _ in false })
           == [.dropUnrestorable(displayUUID: "A")], "hiçbiri yok → drop")
    // Başka uygulama değiştirdiyse dokunma
    expect(planRestore(records: [rec], connected: all, currentPath: { _ in "/w/new.jpeg" }, fileExists: { _ in true })
           == [.skipChanged(displayUUID: "A")], "değişmiş → skip")
    // Ekran bağlı değilse kaydı tut (Review Focus 1)
    expect(planRestore(records: [rec], connected: [], currentPath: ours, fileExists: { _ in true })
           == [.keepPending(displayUUID: "A")], "bağlı değil → keepPending")
    // Kayıt yoksa hiçbir şey yapma (Review Focus 4)
    expect(planRestore(records: [], connected: all, currentPath: ours, fileExists: { _ in true }).isEmpty, "kayıt yok → eylem yok")
    // Yedek nil ve orijinal yok
    let noBackup = WallpaperRecord(displayUUID: "A", originalPath: "/w/orig.jpeg", backupPath: nil, shutterPath: "/k/lock-A-1.png")
    expect(planRestore(records: [noBackup], connected: all, currentPath: ours, fileExists: { _ in false })
           == [.dropUnrestorable(displayUUID: "A")], "yedeksiz, orijinal yok → drop")

    // canCapture
    let exists: (String) -> Bool = { $0 != "/yok.jpeg" }
    expect(!canCapture(path: nil, fileExists: exists), "nil → false")
    expect(!canCapture(path: "/yok.jpeg", fileExists: exists), "olmayan dosya → false")
    expect(!canCapture(path: "/a/video.mov", fileExists: exists), ".mov → false")
    expect(!canCapture(path: "/Library/Application Support/com.apple.idleassetsd/x.heic", fileExists: exists), "aerial → false")
    expect(canCapture(path: "/w/orig.jpeg", fileExists: exists), "jpeg → true")

    // resolveCapturePath: duvar kâğıdı uygulaması (Unsplash) eski dosyayı silmiş, macOS hâlâ onu bildiriyor
    do {
        let files: Set<String> = ["/u/DELL/yeni.jpeg", "/p/a.jpg", "/p/b.png", "/w/orig.jpeg"]
        let ex: (String) -> Bool = { files.contains($0) }
        let list: (String) -> [String] = { dir in files.filter { ($0 as NSString).deletingLastPathComponent == dir }.map { ($0 as NSString).lastPathComponent } + (dir == "/u/DELL" ? [".DS_Store"] : []) }
        expect(resolveCapturePath(reported: "/w/orig.jpeg", fileExists: ex, listDir: list) == "/w/orig.jpeg", "var olan dosya aynen")
        expect(resolveCapturePath(reported: "/u/DELL/eski.jpeg", fileExists: ex, listDir: list) == "/u/DELL/yeni.jpeg", "silinmiş → klasördeki tek resim")
        expect(resolveCapturePath(reported: "/p/silindi.jpg", fileExists: ex, listDir: list) == nil, "klasörde birden çok resim → atla")
        expect(resolveCapturePath(reported: "/bos/x.jpg", fileExists: ex, listDir: list) == nil, "klasörde resim yok → atla")
        expect(resolveCapturePath(reported: "/a/video.mov", fileExists: ex, listDir: list) == nil, ".mov → atla")
        expect(resolveCapturePath(reported: nil, fileExists: ex, listDir: list) == nil, "nil → atla")
    }
}

func wallpaperSafetyTests() {
    let rec = WallpaperRecord(displayUUID: "A", originalPath: "/w/orig.jpeg", backupPath: "/k/backup-A.jpeg", shutterPath: "/k/lock-A-1.png")
    // Review: ekran yeni bağlandı, duvar kâğıdı okunamadı (nil) → kaydı tut
    expect(planRestore(records: [rec], connected: ["A"], currentPath: { _ in nil }, fileExists: { _ in true })
           == [.keepPending(displayUUID: "A")], "nil okuma → keepPending")
    // Review: ilk geçişte uyuşmazlık kesin sayılmaz (eski okuma olabilir) → tekrar denemek için tut
    expect(planRestore(records: [rec], connected: ["A"], currentPath: { _ in "/w/new.jpeg" }, fileExists: { _ in true },
                       confirmMismatch: false) == [.keepPending(displayUUID: "A")], "ilk geçiş uyuşmazlık → keepPending")
    expect(planRestore(records: [rec], connected: ["A"], currentPath: { _ in "/w/new.jpeg" }, fileExists: { _ in true },
                       confirmMismatch: true) == [.skipChanged(displayUUID: "A")], "teyitli uyuşmazlık → skip")

    // Review kritik: kullanımdaki dosya asla silinmez
    let cands = ["/k/lock-A-1.png", "/k/backup-A.jpeg", "/k/restored-A-5.jpeg", "/k/lock-B-2.png"]
    let del = filesToDelete(candidates: cands, keep: ["/k/lock-B-2.png"], inUse: ["/k/restored-A-5.jpeg", "/k/backup-A.jpeg"])
    expect(Set(del) == ["/k/lock-A-1.png"], "yalnızca kullanılmayan ve kayıtsız dosya silinir: \(del)")
}

