import AVFoundation
import PlacementCore

/// Plays through the connected speaker while recording at the seat.
///
/// The phone's sound calls can block for as long as they like, such as while a call holds the
/// microphone. So they all run on one queue of their own, and nothing waits for them forever (H14).
@MainActor
struct SpeakerAudio: TestAudio {
    private let queue = DispatchQueue(label: "sound", qos: .userInitiated)

    func open() { queue.async { try? Session.turnOn(microphone: nil) } }

    func close() { queue.async { try? Session.shared.setActive(false, options: .notifyOthersOnDeactivation) } }

    func route(microphone: String?) async throws -> Route {
        try await away("looking for the speaker", on: queue) { Session.route(microphone: microphone) }
    }

    func measure(_ request: TestRequest, playing: () -> Void) async throws -> Reading {
        let allowed = try await away("checking if it may listen", on: queue) {
            AVAudioApplication.shared.recordPermission == .granted
        }
        // No limit here: iOS may be asking, and that can take as long as it takes to read.
        if !allowed {
            guard await AVAudioApplication.requestRecordPermission() else { throw Problem.noMicrophone }
        }
        try await away("turning on the sound", on: queue) { try Session.turnOn(microphone: request.microphone) }
        let rig = try await away("connecting to the microphone", on: queue) { try Rig() }
        // Runs on Stop too: cancelling throws out of every wait below.
        defer { rig.stop() }

        // At the microphone's own rate, so one repeat is a whole number of its samples.
        let rate = rig.input.sampleRate
        let sound = await Task.detached {
            TestSound(sampleRate: rate, level: request.level, fadeIn: request.fadeIn)
        }.value
        try await away("starting the microphone and speaker", on: queue) { try rig.start(sound) }

        /// Waits for more recording.
        func wait(for target: Int) async throws {
            var last = (count: 0, at: ContinuousClock.now)
            while rig.recording.count < target {
                try await Task.sleep(for: .milliseconds(50))
                try await away("checking the speaker", on: queue) { try rig.check() }
                if rig.recording.count > last.count { last = (rig.recording.count, .now) }
                guard ContinuousClock.now - last.at < .seconds(3) else { throw Problem.speakerLost }
            }
        }

        try await wait(for: TestSound.period + Int(rate * 0.6))
        let start = try await away("playing the hiss", on: queue) { try rig.play() }
        playing()
        try await wait(for: start + sound.samples.count + Int(rate * 0.3))
        rig.stop()

        let samples = rig.recording.samples
        return try await Task.detached {
            try sound.read(
                samples, soundStart: start, calibration: request.calibration, louderLater: request.louderLater)
        }.value
    }
}

/// The phone's sound settings. Any of these can block: call them on the sound queue only.
///
/// Only `allowBluetoothA2DP` is set, never the hands-free option: with both, iOS prefers
/// hands-free, which is telephone quality (SPEC.md, H7).
private enum Session {
    /// A cable shows up as headphones, so those are let through. AirPlay isn't: its delay is about 2 s.
    private static let speakers: Set<AVAudioSession.Port> = [
        .bluetoothA2DP, .bluetoothLE, .headphones, .lineOut, .usbAudio,
    ]

    static var shared: AVAudioSession { .sharedInstance() }

    static var speaker: AVAudioSessionPortDescription? {
        shared.currentRoute.outputs.first { speakers.contains($0.portType) }
    }

    static func turnOn(microphone: String?) throws {
        try prepare(microphone: microphone)
        try shared.setActive(true)
    }

    static func route(microphone: String?) -> Route {
        try? prepare(microphone: microphone)
        return Route(
            speaker: speaker?.portName, microphone: shared.currentRoute.inputs.first.map(Microphone.init),
            microphones: (shared.availableInputs ?? []).map(Microphone.init), volume: shared.outputVolume)
    }

    private static func prepare(microphone: String?) throws {
        if shared.category != .playAndRecord || shared.mode != .measurement {
            try shared.setCategory(.playAndRecord, mode: .measurement, options: [.allowBluetoothA2DP])
            try shared.setPreferredSampleRate(48_000)
        }
        let inputs = shared.availableInputs ?? []
        let wanted = inputs.first { $0.uid == microphone } ?? inputs.first { $0.portType == .builtInMic }
        // Only on a change: this is asked every second while a screen is open.
        if shared.preferredInput?.uid != wanted?.uid { try shared.setPreferredInput(wanted) }
    }
}

/// The microphone and player of one test. Everything but `stop` can block: call it on the sound queue only.
private final class Rig: @unchecked Sendable {
    let input: AVAudioFormat
    let recording = Recording()
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let gate = StartGate()
    private let speaker: String
    private let microphone: String?

    init() throws {
        guard let speaker = Session.speaker?.uid else { throw Problem.noSpeaker }
        self.speaker = speaker
        microphone = Session.shared.currentRoute.inputs.first?.uid
        input = engine.inputNode.outputFormat(forBus: 0)
        guard input.sampleRate >= 44_100, input.channelCount > 0 else { throw Problem.noMicrophone }
    }

    /// Starts listening, with the sound ready to play.
    func start(_ sound: TestSound) throws {
        let count = AVAudioFrameCount(sound.samples.count)
        guard let mono = AVAudioFormat(standardFormatWithSampleRate: input.sampleRate, channels: 1),
            let buffer = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: count),
            let channel = buffer.floatChannelData
        else { throw Problem.interrupted }
        buffer.frameLength = count
        channel[0].update(from: sound.samples, count: sound.samples.count)

        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: mono)
        let recording = recording
        engine.inputNode.installTap(onBus: 0, bufferSize: 4096, format: input) { buffer, _ in
            guard let channel = buffer.floatChannelData?[0] else { return }
            recording.add(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        }
        try gate.start { try engine.start() }
        player.scheduleBuffer(buffer, completionHandler: nil)
    }

    /// Any change of speaker or microphone ends the test, so the sound can never move to the
    /// phone's own speaker.
    func check() throws {
        guard engine.isRunning, Session.speaker?.uid == speaker,
            Session.shared.currentRoute.inputs.first?.uid == microphone
        else { throw Problem.speakerLost }
    }

    /// Plays the sound, and says how much was recorded before it.
    func play() throws -> Int {
        try check()
        return try gate.start {
            let start = recording.count
            player.play()
            return start
        }
    }

    /// Never waits, and nothing starts after it.
    func stop() { gate.stop { self.engine.stop() } }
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
