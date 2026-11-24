import AVFoundation
import QuartzCore

/// Kepenk sesleri (v1 sentezi) — tamamen kodla üretilir, ses dosyası yok.
/// Tıkırtı sıklığı hıza, "güm" şiddeti çarpma hızına bağlı.
final class ShutterSound {
    private let settings: Settings
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private let sampleRate: Double = 44100
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
    private var clicks: [AVAudioPCMBuffer] = []
    private var clunkBuffer: AVAudioPCMBuffer?
    private var graphReady = false
    private var running = false
    private var starting = false
    /// Durdurma ya da aygıt değişiminde artar; eski bir başlatma sonucunun `running`'i açmasını engeller.
    private var generation = 0
    private var idleStop: DispatchWorkItem?
    private let audioQueue = DispatchQueue(label: "kepenk.audio")
    private var lastClick: CFTimeInterval = 0

    init(settings: Settings) { self.settings = settings }

    var volume: Double { settings.volume }

    func click(speed: Double) {
        guard volume > 0 else { return }
        let now = CACurrentMediaTime()
        guard now - lastClick > max(0.012, 0.03 - 0.01 * speed) else { return }
        lastClick = now
        guard let b = clicks.randomElement() else { return }
        play(b, gain: Float(min(1, 0.55 + speed * 0.25)))
    }

    func clunk(speed: Double) {
        guard volume > 0, let b = clunkBuffer else { return }
        play(b, gain: Float(min(1, speed / 2.5)))
    }

    // MARK: - Motor

    /// Grafiği ve sesleri önceden hazırlar. Motoru BAŞLATMAZ: çalışan ses motoru coreaudiod'a
    /// uykuyu engelleyen bir assertion aldırır, bu yüzden motor yalnızca kepenk hareket ederken açık.
    func warmUp() { prepareGraph() }

    /// Kepenk hareket etmeye başladı: motoru arka planda başlat (ana iş parçacığı beklemez).
    func wake() {
        idleStop?.cancel()
        idleStop = nil
        guard volume > 0, prepareGraph(), !running, !starting else { return }
        starting = true
        let gen = generation
        audioQueue.async { [weak self] in
            guard let self else { return }
            let ok = (try? self.engine.start()) != nil
            if ok { self.players.forEach { $0.play() } }
            let live = ok && self.engine.isRunning
            DispatchQueue.main.async {
                self.starting = false
                // Başlarken aygıt değiştiyse ya da motor durdurulduysa bu sonuç eskidir.
                if gen == self.generation { self.running = live }
            }
        }
    }

    /// Hareket bitti: son sesten birkaç saniye sonra motoru durdur.
    func sleepSoon() {
        idleStop?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.stopEngine() }
        idleStop = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    private func stopEngine() {
        idleStop = nil
        generation &+= 1
        running = false
        audioQueue.async { [weak self] in
            self?.players.forEach { $0.stop() }
            self?.engine.stop()
        }
    }

    @discardableResult
    private func prepareGraph() -> Bool {
        if graphReady { return true }
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        clicks = (0..<4).map { makeClick(variant: $0) }
        clunkBuffer = makeClunk()
        // Çıkış aygıtı değişince (AirPods, kulaklık, uyku) motor durur; durmuş düğümde play() çöker.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                               queue: .main) { [weak self] _ in
            guard let self else { return }
            self.generation &+= 1
            self.running = false
            self.audioQueue.async { self.players.forEach { $0.stop() } }
        }
        graphReady = true
        return true
    }

    private func play(_ b: AVAudioPCMBuffer, gain: Float) {
        guard running, engine.isRunning else { running = false; wake(); return }   // motor açık değil: bu sesi atla
        engine.mainMixerNode.outputVolume = Float(volume)
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.volume = gain
        p.scheduleBuffer(b, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    // MARK: - Synthesis

    private func makeBuffer(duration: Double, seed: UInt64, _ f: (Double, inout UInt64) -> Double) -> AVAudioPCMBuffer {
        let n = AVAudioFrameCount(duration * sampleRate)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        b.frameLength = n
        let data = b.floatChannelData![0]
        var s = seed
        for i in 0..<Int(n) {
            data[i] = Float(max(-1, min(1, f(Double(i) / sampleRate, &s))))
        }
        return b
    }

    private static func noise(_ s: inout UInt64) -> Double {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Double(s >> 11) / Double(UInt64(1) << 53) * 2 - 1
    }

    /// Lamel geçerken çıkan kısa metalik tık.
    private func makeClick(variant: Int) -> AVAudioPCMBuffer {
        let f = 2100.0 + Double(variant) * 430
        return makeBuffer(duration: 0.035, seed: 0xA5A5 &+ UInt64(variant) &* 7919) { t, s in
            let env = exp(-t * 170)
            let n = Self.noise(&s)
            let ring = sin(2 * .pi * f * t) * 0.35 + sin(2 * .pi * f * 1.57 * t) * 0.15
            let body = sin(2 * .pi * 310 * t) * exp(-t * 90) * 0.3
            return (n * 0.5 + ring) * env * 0.45 + body * 0.5
        }
    }

    /// Kepenk yere oturduğunda gelen "güm".
    private func makeClunk() -> AVAudioPCMBuffer {
        var lp = 0.0
        return makeBuffer(duration: 0.6, seed: 0xBEEF) { t, s in
            let low = sin(2 * .pi * 66 * t) * exp(-t * 9) * 0.9
            lp += 0.07 * (Self.noise(&s) - lp)
            let thud = lp * 2.2 * exp(-t * 22)
            let metal = (sin(2 * .pi * 1240 * t) + 0.6 * sin(2 * .pi * 1830 * t) + 0.4 * sin(2 * .pi * 2710 * t))
                * exp(-t * 13) * 0.16
            return (low + thud + metal) * 0.85
        }
    }
}
