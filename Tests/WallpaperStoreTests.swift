import Foundation

func wallpaperStoreTests() {
    func entry(_ provider: String, _ t: TimeInterval) -> [String: Any] {
        ["Desktop": ["Content": ["Choices": [["Provider": provider, "Files": []]]],
                     "LastSet": Date(timeIntervalSince1970: t)]]
    }
    let image = "com.apple.wallpaper.choice.image"
    let aerial = "com.apple.wallpaper.choice.aerials"

    // Aerial en son "tüm ekranlar" için seçilmiş → o kazanır
    let allAerial: [String: Any] = [
        "AllSpacesAndDisplays": entry(aerial, 300),
        "Displays": ["A": entry(image, 100)],
    ]
    expect(currentWallpaperProvider(store: allAerial, displayUUID: "A") == aerial, "en son ayarlanan: tüm ekranlar aerial")

    // Ekrana özel, alan (Space) içindeki seçim daha yeni
    let spaceImage: [String: Any] = [
        "AllSpacesAndDisplays": entry(aerial, 100),
        "Spaces": ["S1": ["Default": entry(aerial, 150), "Displays": ["A": entry(image, 200), "B": entry(aerial, 900)]]],
    ]
    expect(currentWallpaperProvider(store: spaceImage, displayUUID: "A") == image, "A için en yeni: alan içi resim")
    expect(currentWallpaperProvider(store: spaceImage, displayUUID: "B") == aerial, "B kendi kaydını kullanır")

    // Başka ekranın kaydı karışmaz; hiçbir kayıt yoksa bilinmiyor
    expect(currentWallpaperProvider(store: ["Displays": ["B": entry(aerial, 5)]], displayUUID: "A") == nil, "ilgili kayıt yok → nil")
    expect(currentWallpaperProvider(store: [:], displayUUID: "A") == nil, "boş depo → nil")
    // Bozuk alanlar çökertmez
    expect(currentWallpaperProvider(store: ["Displays": ["A": ["Desktop": "x"]], "Spaces": 3], displayUUID: "A") == nil, "bozuk → nil")

    // Değiştirilebilir mi: yalnızca durağan resim ya da bilinmiyor
    expect(canSwapWallpaper(provider: nil), "bilinmiyor → eski davranış")
    expect(canSwapWallpaper(provider: image), "resim → evet")
    expect(!canSwapWallpaper(provider: aerial), "aerial → hayır")
    expect(!canSwapWallpaper(provider: "com.apple.wallpaper.choice.dynamic"), "dinamik → hayır")

    // Kilitliyken ekran değişti: kepenk resmi kaybolan ekranlara yeniden uygulanır
    let recA = WallpaperRecord(displayUUID: "A", originalPath: "/w/a.jpg", backupPath: nil, shutterPath: "/k/lock-A.png")
    let recB = WallpaperRecord(displayUUID: "B", originalPath: "/w/b.jpg", backupPath: nil, shutterPath: "/k/lock-B.png")
    let current: [String: String] = ["A": "/w/a.jpg", "B": "/k/lock-B.png"]
    let plan = planReapply(records: [recA, recB], connected: ["A", "B"],
                           currentPath: { current[$0] }, fileExists: { _ in true })
    expect(plan == [ReapplyAction(displayUUID: "A", path: "/k/lock-A.png")], "yalnızca kaybolan ekran yeniden")
    expect(planReapply(records: [recA], connected: ["B"], currentPath: { current[$0] }, fileExists: { _ in true }).isEmpty,
           "bağlı olmayan ekran → yok")
    expect(planReapply(records: [recA], connected: ["A"], currentPath: { current[$0] }, fileExists: { _ in false }).isEmpty,
           "kepenk resmi silinmiş → yok")
}
