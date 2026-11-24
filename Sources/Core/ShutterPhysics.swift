import Foundation

struct PhysicsConfig {
    var boxPull = 40.0          // kutuyu getiren çekme mesafesi (pt)
    var springK = 120.0
    var springDamp = 16.0
    var gravity = 3.4           // progress/sn²
    var bounceFactor = 0.10
    var maxBounces = 2
    var bounceMinSpeed = 0.6
    var riseBase = 0.25         // ağır kaldırma: başta ve sonda yavaş
    var riseGain = 1.6
    var boxDuration = 0.28      // sn
    var openThreshold = 0.3
    var closedThreshold = 0.8
    var flickSpeed = 0.8        // progress/sn
    var slatHeight = 30.0       // pt
    var shakeGain = 0.9
    var shakeDecay = 3.5
    var sampleWindow = 0.1      // sn, bırakma hızı için
}

enum ShutterPhase: Equatable { case open, boxArriving, dragging, falling, rising, boxLeaving, closed }

enum PhysicsEvent: Equatable {
    case slatCrossed(speed: Double)
    case impact(speed: Double)
    case closed
    case opened
}

/// Kepengin saf fizik modeli. Zaman dışarıdan verilir; AppKit bilmez.
struct ShutterPhysics {
    var travel: Double
    let config: PhysicsConfig

    private(set) var phase: ShutterPhase = .open
    private(set) var box = 0.0
    private(set) var progress = 0.0
    private(set) var velocity = 0.0
    private(set) var shake = 0.0

    private var startY = 0.0
    private var startProgress = 0.0
    private var startBox = 0.0
    private var startedClosed = false
    private var pullingBox = false
    private var target = 0.0
    private var samples: [(t: Double, p: Double)] = []
    private var bounces = 0
    private var lastSlat = 0

    init(travel: Double, config: PhysicsConfig = .init()) {
        self.travel = travel
        self.config = config
    }

    // MARK: - Sürükleme

    mutating func beginDrag(y: Double, time: Double) {
        startedClosed = phase == .closed
        pullingBox = progress <= 0 && (phase == .open || phase == .boxArriving || phase == .boxLeaving)
        startY = y
        startProgress = progress
        startBox = box
        target = progress
        velocity *= 0.25   // el kepengi yakalar; momentum büyük ölçüde söner
        samples = [(time, progress)]
        phase = .dragging
    }

    mutating func drag(y: Double, time: Double) {
        guard phase == .dragging else { return }
        let dy = y - startY
        if pullingBox {
            let boxPullLeft = (1 - startBox) * config.boxPull
            box = clamp(startBox + dy / config.boxPull)
            target = clamp((dy - boxPullLeft) / travel)
        } else {
            target = clamp(startProgress + dy / travel)
        }
        samples.append((time, target))
        // Pencereden eski örneklerin en sonuncusu taban olarak kalır (tutup bekleyip ani savurma).
        while samples.count > 2 && samples[1].t < time - config.sampleWindow { samples.removeFirst() }
    }

    mutating func release(time: Double) {
        guard phase == .dragging else { return }
        // Pencere başındaki konum: pencereden önceki son örnek, o ana kadar tutulmuş sayılır.
        let windowStart = time - config.sampleWindow
        var flick = 0.0
        if let l = samples.last {
            let base = samples.last { $0.t <= windowStart } ?? samples.first!
            let t0 = max(base.t, windowStart)
            if l.t - t0 > 0.005 { flick = (l.p - base.p) / (time - t0) }
        }
        if box < 1 && progress <= 0 {
            phase = .boxLeaving
            velocity = 0
            return
        }
        let threshold = startedClosed ? config.closedThreshold : config.openThreshold
        let close = flick > config.flickSpeed || (flick > -config.flickSpeed && progress > threshold)
        if close {
            phase = .falling
            velocity = max(0, velocity)
            bounces = 0
        } else {
            phase = progress <= 0 ? .boxLeaving : .rising
        }
    }

    // MARK: - Dış komutlar

    mutating func requestClose() {
        switch phase {
        case .open, .boxLeaving: phase = .boxArriving
        case .rising: phase = .falling; velocity = 0; bounces = 0
        default: break
        }
    }

    mutating func requestOpen() {
        switch phase {
        case .closed, .falling: phase = progress <= 0 ? .boxLeaving : .rising
        case .boxArriving: phase = .boxLeaving
        default: break
        }
    }

    // MARK: - Zaman adımı

    mutating func step(dt: Double) -> [PhysicsEvent] {
        var events: [PhysicsEvent] = []
        shake *= exp(-config.shakeDecay * dt)

        switch phase {
        case .open, .closed:
            break

        case .dragging:
            velocity += ((target - progress) * config.springK - velocity * config.springDamp) * dt
            progress = clamp(progress + velocity * dt)

        case .boxArriving:
            box = min(1, box + dt / config.boxDuration)
            if box >= 1 { phase = .falling; velocity = 0; bounces = 0 }

        case .falling:
            velocity += config.gravity * dt
            progress += velocity * dt
            if progress >= 1 {
                progress = 1
                let speed = abs(velocity)
                shake = min(1, shake + speed * config.shakeGain)
                events.append(.impact(speed: speed))
                if speed > config.bounceMinSpeed && bounces < config.maxBounces {
                    velocity = -velocity * config.bounceFactor
                    bounces += 1
                } else {
                    velocity = 0
                    phase = .closed
                    events += slatEvents()
                    events.append(.closed)
                    return events
                }
            }

        case .rising:
            let rate = config.riseBase + config.riseGain * sin(Double.pi * progress)
            velocity = -rate
            progress -= rate * dt
            if progress <= 0 { progress = 0; velocity = 0; phase = .boxLeaving }

        case .boxLeaving:
            box = max(0, box - dt / config.boxDuration)
            if box <= 0 { phase = .open; events.append(.opened) }
        }

        events += slatEvents()
        return events
    }

    private mutating func slatEvents() -> [PhysicsEvent] {
        let idx = Int((progress * travel / config.slatHeight).rounded(.down))
        defer { lastSlat = idx }
        guard idx != lastSlat else { return [] }
        return Array(repeating: .slatCrossed(speed: abs(velocity)), count: abs(idx - lastSlat))
    }

    private func clamp(_ x: Double) -> Double { max(0, min(1, x)) }
}
