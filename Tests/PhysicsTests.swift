private let dt = 1.0 / 120
private let travel = 1100.0

@discardableResult
private func run(_ p: inout ShutterPhysics, _ seconds: Double) -> [PhysicsEvent] {
    var events: [PhysicsEvent] = []
    for _ in 0..<Int((seconds / dt).rounded()) { events += p.step(dt: dt) }
    return events
}

private func impacts(_ e: [PhysicsEvent]) -> Int {
    e.filter { if case .impact = $0 { return true } else { return false } }.count
}

private func slatCrossings(_ e: [PhysicsEvent]) -> Int {
    e.filter { if case .slatCrossed = $0 { return true } else { return false } }.count
}

/// Açıktan sürükleyip y noktasında yavaşça (beklemeden sonra) bırakır.
private func dragFromOpen(to y: Double) -> ShutterPhysics {
    var p = ShutterPhysics(travel: travel)
    p.beginDrag(y: 0, time: 0)
    p.drag(y: y, time: 0.1)
    run(&p, 1.0)
    p.release(time: 1.1)
    return p
}

private func closedPhysics() -> ShutterPhysics {
    var p = ShutterPhysics(travel: travel)
    p.requestClose()
    run(&p, 4)
    return p
}

func physicsTests() {
    // Kutu çekişle gelir, kutu gelirken kepenk çıkmaz
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 20, time: 0.05)
        expectNear(p.box, 0.5, tol: 1e-9, "20pt → kutu yarıda")
        run(&p, 0.5)
        expectNear(p.progress, 0, tol: 1e-6, "kutu gelirken kepenk çıkmaz")
        expect(p.phase == .dragging, "sürükleme fazı")
    }
    // Yaylı takip hedefe oturur
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 40 + 550, time: 0.6)
        expectNear(p.box, 1, tol: 1e-9, "kutu yerinde")
        run(&p, 1.0)
        expectNear(p.progress, 0.5, tol: 0.01, "yay hedefe oturur")
    }
    // Yay geriden gelir (hemen hedefte değil)
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 40 + 550, time: 0.1)
        run(&p, 1.0 / 60)
        expect(p.progress > 0 && p.progress < 0.25, "yay ilk karelerde geride")
    }
    // %35'te yavaş bırakma → düşer, ≤4 çarpma, sonunda closed
    do {
        var p = dragFromOpen(to: 40 + 0.35 * travel)
        expect(p.phase == .falling, "%35 → düşüyor")
        let e = run(&p, 3)
        expect(p.phase == .closed && p.progress == 1, "sonunda kapalı")
        expect(impacts(e) >= 1 && impacts(e) <= 4, "1…4 çarpma, oldu: \(impacts(e))")
        expect(e.last == .closed, "son olay .closed")
    }
    // %20'de yavaş bırakma → yükselir, kutu çekilir, .opened
    do {
        var p = dragFromOpen(to: 40 + 0.2 * travel)
        expect(p.phase == .rising, "%20 → yükseliyor")
        let e = run(&p, 3)
        expect(p.phase == .open && p.box == 0 && p.progress == 0, "tamamen açık, kutu yok")
        expect(e.contains(.opened), ".opened yayınlandı")
    }
    // Kutu yarıdayken bırakma → kutu geri çekilir
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 20, time: 0.1)
        run(&p, 0.2)
        p.release(time: 0.4)
        let e = run(&p, 1)
        expect(p.phase == .open && p.box == 0, "kutu geri çekildi")
        expect(e.contains(.opened), "yarım kutu → .opened")
    }
    // Savurma: %10 → %20, 20 ms içinde, %20'de bırak → düşer
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 40 + 0.1 * travel, time: 0.5)
        run(&p, 0.5)
        p.drag(y: 40 + 0.2 * travel, time: 1.0)
        p.release(time: 1.02)
        expect(p.phase == .falling, "aşağı savurma → düşer")
    }
    // Kapalıdan yukarı: %85'te bırak → kapanır; %70'te → yükselir
    do {
        var p = closedPhysics()
        expect(p.phase == .closed, "hazırlık: kapalı")
        p.beginDrag(y: 1000, time: 10)
        p.drag(y: 1000 - 0.15 * travel, time: 10.1)
        run(&p, 1)
        p.release(time: 11.2)
        run(&p, 2)
        expect(p.phase == .closed, "%85 → geri kapanır")

        var q = closedPhysics()
        q.beginDrag(y: 1000, time: 10)
        q.drag(y: 1000 - 0.3 * travel, time: 10.1)
        run(&q, 1)
        q.release(time: 11.2)
        expect(q.phase == .rising, "%70 → yükselir")
    }
    // Menüden kapatma: kutu gelir (~0.28 s), sonra düşer, kapanır
    do {
        var p = ShutterPhysics(travel: travel)
        p.requestClose()
        expect(p.phase == .boxArriving, "önce kutu gelir")
        run(&p, 0.3)
        expect(p.box == 1 && p.phase == .falling, "0.3 s sonra kutu yerinde, düşüyor")
        let e = run(&p, 3)
        expect(p.phase == .closed, "menüden kapatma kapanır")
        expect(slatCrossings(e) >= Int(travel / 30) - 1, "lamel tıkırtıları: \(slatCrossings(e))")
    }
    // Review Focus 3: sürüklerken requestClose yok sayılır
    do {
        var p = ShutterPhysics(travel: travel)
        p.beginDrag(y: 0, time: 0)
        p.drag(y: 200, time: 0.1)
        p.requestClose()
        expect(p.phase == .dragging, "sürüklerken requestClose yok sayıldı")
    }
    // Review Focus 5: yükselirken tekrar tutmak sürekliliği bozmaz
    do {
        var p = closedPhysics()
        p.requestOpen()
        run(&p, 0.2)
        let before = p.progress
        p.beginDrag(y: 500, time: 20)
        expect(p.progress == before, "tutunca konum aynı")
        run(&p, 0.1)
        expectNear(p.progress, before, tol: 0.02, "tutulduktan sonra zıplamaz")
    }
    // Sarsıntı: çarpmadan sonra > 0, 2 s sonra < 0.01
    do {
        var p = ShutterPhysics(travel: travel)
        p.requestClose()
        run(&p, 1.3)
        expect(p.phase == .closed || p.phase == .falling, "hazırlık")
        run(&p, 0.5)
        expect(p.shake > 0, "çarpma sonrası sarsıntı var")
        run(&p, 2)
        expect(p.shake < 0.01, "sarsıntı söner")
    }
}
