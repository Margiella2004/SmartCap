import AVFoundation

/// The cap's five alarm sounds, made in code from sine tones, so no audio files
/// are bundled.
@MainActor
final class TonePlayer {
    /// One pulse of a tone: when it starts, how long it lasts, and how big the
    /// matching sound wave is drawn.
    struct Beat: Sendable {
        var start: Double
        var length: Double
        var frequency: Double
        var size: Double
    }

    static let shared = TonePlayer()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var isReady = false

    /// 0 quiet, 1 normal, 2 loud.
    static func gain(forVolume level: Int) -> Float {
        [0.18, 0.45, 0.9][min(max(level, 0), 2)]
    }

    static func beats(for tone: CapSettings.Tone) -> [Beat] {
        switch tone {
        case .chime:
            // Three even pulses.
            (0..<3).map { Beat(start: Double($0) * 0.26, length: 0.2, frequency: 880, size: 1) }
        case .softBell:
            // One long fade.
            [Beat(start: 0, length: 0.8, frequency: 660, size: 1.1)]
        case .rising:
            // Pulses growing in size.
            [
                Beat(start: 0, length: 0.2, frequency: 523.25, size: 0.7),
                Beat(start: 0.26, length: 0.2, frequency: 659.25, size: 1),
                Beat(start: 0.52, length: 0.26, frequency: 783.99, size: 1.35),
            ]
        case .pulse:
            // Fast and steady.
            (0..<6).map { Beat(start: Double($0) * 0.13, length: 0.07, frequency: 740, size: 0.9) }
        case .click:
            // Two short ticks.
            [
                Beat(start: 0, length: 0.03, frequency: 1_400, size: 0.75),
                Beat(start: 0.16, length: 0.03, frequency: 1_400, size: 0.75),
            ]
        }
    }

    static func length(of tone: CapSettings.Tone) -> Double {
        beats(for: tone).map { $0.start + $0.length }.max() ?? 0
    }

    /// Plays a tone's preview, about 0.8 seconds, at one of the three volumes.
    func play(_ tone: CapSettings.Tone, volume level: Int) {
        play(tone, gain: Self.gain(forVolume: level))
    }

    /// Plays a tone's preview at a gain from 0 to 1.
    func play(_ tone: CapSettings.Tone, gain: Float) {
        guard start() else { return }
        let beats = Self.beats(for: tone)
        let length = Self.length(of: tone) + 0.05
        let rate = format.sampleRate
        let frames = AVAudioFrameCount(length * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0]
        else { return }
        buffer.frameLength = frames
        let fade = tone == .softBell

        for index in 0..<Int(frames) { samples[index] = 0 }
        for beat in beats {
            let first = Int(beat.start * rate)
            let count = Int(beat.length * rate)
            for offset in 0..<count where first + offset < Int(frames) {
                let t = Double(offset) / rate
                let progress = Double(offset) / Double(max(count, 1))
                // A quick attack, then either a long decay or a short release.
                let attack = min(t / 0.006, 1)
                let release = fade ? exp(-4.5 * progress) : min((1 - progress) / 0.25, 1)
                let level = Float(sin(2 * .pi * beat.frequency * t) * attack * release) * gain
                samples[first + offset] += level * Float(0.6 + 0.4 * min(beat.size, 1))
            }
        }

        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }

    private func start() -> Bool {
        if !isReady {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            isReady = true
        }
        if !engine.isRunning {
            try? AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
            do { try engine.start() } catch { return false }
        }
        return true
    }
}
