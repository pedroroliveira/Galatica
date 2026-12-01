import AVFoundation

final class SoundBank {
    enum Effect: CaseIterable { case shoot, explosion, capture, rescue, extraLife, stage }
    private var sounds: [Effect: Data] = [:]
    private var voices: [AVAudioPlayer] = []
    var muted: Bool {
        didSet { UserDefaults.standard.set(muted, forKey: "audioMuted"); if muted { voices.forEach { $0.stop() } } }
    }
    init() {
        muted = UserDefaults.standard.bool(forKey: "audioMuted")
        for effect in Effect.allCases { sounds[effect] = Self.synthesize(effect) }
    }
    func play(_ effect: Effect) {
        guard !muted, let data = sounds[effect] else { return }
        voices.removeAll { !$0.isPlaying }
        guard voices.count < 12 else { return }
        // No output device, unsupported format, or a failed audio session never aborts gameplay.
        guard let voice = try? AVAudioPlayer(data: data) else { return }
        voice.volume = effect == .shoot ? 0.18 : 0.35
        if voice.play() { voices.append(voice) }
    }
    private static func synthesize(_ effect: Effect) -> Data {
        let duration: Double, start: Double, end: Double
        switch effect {
        case .shoot: (duration, start, end) = (0.09, 1300, 420)
        case .explosion: (duration, start, end) = (0.25, 170, 35)
        case .capture: (duration, start, end) = (0.9, 180, 900)
        case .rescue: (duration, start, end) = (0.65, 450, 1200)
        case .extraLife: (duration, start, end) = (0.7, 600, 1400)
        case .stage: (duration, start, end) = (0.5, 300, 800)
        }
        let sampleRate = 22_050, count = Int(duration * Double(sampleRate))
        var pcm = Data(), phase = 0.0
        var noise: UInt32 = 0xA31F029
        for i in 0..<count {
            let t = Double(i) / Double(count)
            var frequency = start + (end - start) * t
            if effect == .stage || effect == .rescue || effect == .extraLife { frequency = start * pow(2, Double(Int(t * 6)) / 6) }
            phase += 2 * .pi * frequency / Double(sampleRate)
            noise = noise &* 1_664_525 &+ 1_013_904_223
            let wave = effect == .explosion ? Double(noise & 65535) / 32768 - 1 : (sin(phase) > 0 ? 0.6 : -0.6)
            let envelope = min(1, t * 50) * pow(1 - t, 1.5)
            var value = Int16(wave * envelope * 15_000).littleEndian
            withUnsafeBytes(of: &value) { pcm.append(contentsOf: $0) }
        }
        var result = Data()
        func tag(_ string: String) { result.append(string.data(using: .ascii)!) }
        func u32(_ value: UInt32) { var v = value.littleEndian; withUnsafeBytes(of: &v) { result.append(contentsOf: $0) } }
        func u16(_ value: UInt16) { var v = value.littleEndian; withUnsafeBytes(of: &v) { result.append(contentsOf: $0) } }
        tag("RIFF"); u32(UInt32(36 + pcm.count)); tag("WAVEfmt "); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        tag("data"); u32(UInt32(pcm.count)); result.append(pcm)
        return result
    }
}
