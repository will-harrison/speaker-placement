import AVFoundation
import PlacementCore

/// Plays through the connected speaker while recording at the seat.
///
/// Only `allowBluetoothA2DP` is set, never the hands-free option: with both, iOS prefers
/// hands-free, which is telephone quality (SPEC.md, H7).
@MainActor
struct SpeakerAudio: TestAudio {
    /// A cable shows up as headphones, so those are let through. AirPlay isn't: its delay is about 2 s.
    private static let speakers: Set<AVAudioSession.Port> = [
        .bluetoothA2DP, .bluetoothLE, .headphones, .lineOut, .usbAudio,
    ]

    private var session: AVAudioSession { .sharedInstance() }

    func open() {
        try? prepare(microphone: nil)
        try? session.setActive(true)
    }

    func close() { try? session.setActive(false, options: .notifyOthersOnDeactivation) }

    func route(microphone: String?) -> Route {
        try? prepare(microphone: microphone)
        let output = speaker
        return Route(
            speaker: output?.portName, microphone: session.currentRoute.inputs.first.map(Microphone.init),
            microphones: (session.availableInputs ?? []).map(Microphone.init), volume: session.outputVolume)
    }

    private var speaker: AVAudioSessionPortDescription? {
        session.currentRoute.outputs.first { Self.speakers.contains($0.portType) }
    }

    private func prepare(microphone: String?) throws {
        if session.category != .playAndRecord || session.mode != .measurement {
            try session.setCategory(.playAndRecord, mode: .measurement, options: [.allowBluetoothA2DP])
            try session.setPreferredSampleRate(48_000)
        }
        let inputs = session.availableInputs ?? []
        let wanted = inputs.first { $0.uid == microphone } ?? inputs.first { $0.portType == .builtInMic }
        // Only on a change: this is asked every second while a screen is open.
        if session.preferredInput?.uid != wanted?.uid { try session.setPreferredInput(wanted) }
    }

    func measure(_ request: TestRequest, stage: (Stage) -> Void) async throws -> Reading {
        guard await AVAudioApplication.requestRecordPermission() else { throw Problem.noMicrophone }
        try prepare(microphone: request.microphone)
        try session.setActive(true)
        let engine = AVAudioEngine()
        defer {
            // Runs on Stop too: cancelling throws out of the waits below.
            engine.stop()
        }
        guard let speaker = speaker?.uid else { throw Problem.noSpeaker }
        let microphone = session.currentRoute.inputs.first?.uid

        let input = engine.inputNode.outputFormat(forBus: 0)
        guard input.sampleRate >= 44_100, input.channelCount > 0,
            let mono = AVAudioFormat(standardFormatWithSampleRate: input.sampleRate, channels: 1)
        else { throw Problem.noMicrophone }

        // At the microphone's own rate, so one repeat is a whole number of its samples.
        let rate = input.sampleRate
        let sound = await Task.detached {
            TestSound(sampleRate: rate, level: request.level, fadeIn: request.fadeIn)
        }.value
        let count = AVAudioFrameCount(sound.samples.count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: count),
            let channel = buffer.floatChannelData
        else { throw Problem.interrupted }
        buffer.frameLength = count
        channel[0].update(from: sound.samples, count: sound.samples.count)

        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: mono)
        let recording = Recording()
        engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: input, block: Self.tap(into: recording))
        try engine.start()

        /// Waits for more recording. Any change of speaker or microphone ends the test, so the
        /// sound can never move to the phone's own speaker.
        func wait(for target: Int) async throws {
            var last = (count: 0, at: ContinuousClock.now)
            while recording.count < target {
                try await Task.sleep(for: .milliseconds(50))
                guard engine.isRunning, self.speaker?.uid == speaker,
                    session.currentRoute.inputs.first?.uid == microphone
                else { throw Problem.speakerLost }
                if recording.count > last.count { last = (recording.count, .now) }
                guard ContinuousClock.now - last.at < .seconds(3) else { throw Problem.speakerLost }
            }
        }

        stage(.listening)
        try await wait(for: TestSound.period + Int(rate * 0.6))
        player.scheduleBuffer(buffer, completionHandler: nil)
        guard engine.isRunning else { throw Problem.speakerLost }
        let start = recording.count
        player.play()
        stage(.playing)
        try await wait(for: start + sound.samples.count + Int(rate * 0.3))
        engine.stop()

        let samples = recording.samples
        return try await Task.detached {
            try sound.read(
                samples, soundStart: start, calibration: request.calibration, louderLater: request.louderLater)
        }.value
    }

    /// Made outside the main actor, because it runs on the audio thread.
    nonisolated private static func tap(into recording: Recording) -> AVAudioNodeTapBlock {
        { buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            recording.add(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        }
    }
}

extension Microphone {
    init(_ port: AVAudioSessionPortDescription) {
        self.init(id: port.uid, name: port.portName, builtIn: port.portType == .builtInMic)
    }
}

/// The recording so far. It only ever lives in memory.
private final class Recording: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [Float] = []

    var count: Int { lock.withLock { kept.count } }
    var samples: [Float] { lock.withLock { kept } }

    func add(_ new: UnsafeBufferPointer<Float>) { lock.withLock { kept.append(contentsOf: new) } }
}
