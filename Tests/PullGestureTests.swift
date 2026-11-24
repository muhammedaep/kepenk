func pullGestureTests() {
    // Doğal kaydırma açık (inverted): parmak aşağı → deltaY pozitif
    var g = PullGesture()
    expect(!g.feed(deltaY: 10, inverted: true), "eşik altı → yok")
    expect(g.feed(deltaY: 20, inverted: true), "eşik aşıldı → tetikle")
    expect(!g.feed(deltaY: 50, inverted: true), "aynı harekette bir kez")
    g.reset()
    expect(g.feed(deltaY: 40, inverted: true), "yeni hareket → yine tetiklenir")

    // Doğal kaydırma kapalı: parmak aşağı → deltaY negatif
    var h = PullGesture()
    expect(!h.feed(deltaY: 40, inverted: false), "yukarı itmek tetiklemez")
    h.reset()
    expect(h.feed(deltaY: -40, inverted: false), "aşağı çekmek tetikler")

    // Yukarı-aşağı titreme birikmez
    var k = PullGesture()
    _ = k.feed(deltaY: 20, inverted: true)
    _ = k.feed(deltaY: -20, inverted: true)
    expect(!k.feed(deltaY: 10, inverted: true), "geri gelen hareket toplamdan düşer")
}
