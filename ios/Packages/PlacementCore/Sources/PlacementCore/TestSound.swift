import Foundation

/// The test sound: a soft, steady hiss (pink noise from 40 Hz to 16 kHz) that repeats exactly.
///
/// Because it repeats, any stretch one period long holds all of it. So the recording never has
/// to be lined up with what was played, whatever the Bluetooth delay (SPEC.md, H1).
public struct TestSound: Sendable {
    /// Samples in one repeat: 1.4 s at 48 kHz, and a power of two for `fft`.
    public static let period = 65_536
    static let repeats = 3
    static let fadeOut = 1.0
    /// The longest Bluetooth delay the sound allows for, in seconds.
    static let longestDelay = 1.0

    public let sampleRate: Double
    let fadeIn: Double
    public internal(set) var samples: [Float]

    /// - Parameter level: average loudness in dB below full scale, such as -30.
    public init(sampleRate: Double, level: Double, fadeIn: Double) {
        self.sampleRate = sampleRate
        self.fadeIn = fadeIn

        var re = [Double](repeating: 0, count: Self.period), im = re
        var seed: UInt64 = 1
        for bin in Int(
            (40 / sampleRate * Double(Self.period)).rounded(.up))...Int(16_000 / sampleRate * Double(Self.period))
        {
            let phase = 2 * .pi * Double(splitMix(&seed) >> 11) / Double(1 << 53)
            re[bin] = cos(phase) / Double(bin).squareRoot()
            im[bin] = sin(phase) / Double(bin).squareRoot()
        }
        fft(&re, &im)
        let rms = (re.reduce(0) { $0 + $1 * $1 } / Double(Self.period)).squareRoot()
        let scale = pow(10, level / 20) / rms

        let up = Int(fadeIn * sampleRate), down = Int(Self.fadeOut * sampleRate)
        let steady = Int(Self.longestDelay * sampleRate) + Self.repeats * Self.period
        samples = (0..<up + steady + down).map { i in
            let edge = min(Double(i) / Double(up), Double(up + steady + down - 1 - i) / Double(down), 1)
            return Float(re[i % Self.period] * scale * (0.5 - 0.5 * cos(.pi * edge)))
        }
    }

    /// Turns a recording into levels. The recording holds the quiet room first, then the sound.
    ///
    /// - Parameters:
    ///   - soundStart: where in the recording the sound was sent to the speaker.
    ///   - louderLater: how many dB louder the real test will be, when this is the sound check.
    public func read(
        _ recording: [Float], soundStart: Int, calibration: Calibration? = nil, louderLater: Double = 0
    ) throws -> Reading {
        let first = soundStart + Int((fadeIn + Self.longestDelay) * sampleRate)
        let end = first + Self.repeats * Self.period
        guard soundStart >= Self.period, recording.count >= end else { throw Problem.interrupted }
        guard recording[first..<end].allSatisfy({ abs($0) < 0.99 }) else { throw Problem.tooLoud }

        let room = bandPowers(recording[soundStart - Self.period..<soundStart])
        var takes = (0..<Self.repeats).map { bandPowers(recording[(first + $0 * Self.period)...].prefix(Self.period)) }
        // Speakers turn themselves up and down a little. Only the balance matters, so that is taken out first.
        let changes = takes.map { take in
            zip(take, takes[0]).map { 10 * log10(max($0, 1e-20) / max($1, 1e-20)) }.sorted()[Band.all.count / 2]
        }
        for (i, change) in changes.enumerated() { takes[i] = takes[i].map { $0 / pow(10, change / 10) } }

        var levels: [Double] = [], counted: [Bool] = [], spread: [Double] = []
        for (i, band) in Band.all.enumerated() {
            // The middle one of three, so a bang in one repeat is left out.
            let heard = takes.map { $0[i] }.sorted()
            let sound = heard[1] - room[i]
            let sent = band.bins(sampleRate: sampleRate).reduce(0) { $0 + 1 / Double($1) }
            levels.append(10 * log10(max(sound, 1e-20) / sent) - (calibration?.error(at: band.center) ?? 0))
            counted.append(sound > 1e-20 && sound * pow(10, louderLater / 10) >= 10 * room[i])
            spread.append(counted[i] ? 10 * log10(heard[2] / heard[0]) : 0)
        }
        let groups = try Group.allCases.map { group in
            let bands = Band.all.indices.filter { Band.all[$0].group == group }
            let heard = bands.filter { counted[$0] }
            guard heard.count * 2 >= bands.count else { throw Problem.tooQuiet }
            return heard.reduce(0) { $0 + spread[$1] } / Double(heard.count)
        }
        return Reading(
            levels: levels, counted: counted,
            steadiness: .init(loudness: changes.max()! - changes.min()!, groups: groups))
    }

    private func bandPowers(_ samples: ArraySlice<Float>) -> [Double] {
        var re = samples.map(Double.init), im = [Double](repeating: 0, count: re.count)
        fft(&re, &im)
        return Band.all.map { $0.bins(sampleRate: sampleRate).reduce(0) { $0 + re[$1] * re[$1] + im[$1] * im[$1] } }
    }
}

/// How one spot sounds at the seat: a level for each of `Band.all`, in dB, comparable only to each other.
public struct Reading: Codable, Equatable, Sendable {
    public var levels: [Double]
    /// Whether the speaker was clearly louder than the room in that band.
    public var counted: [Bool]
    public var steadiness: Steadiness?

    /// How much the three repeats of the hiss differed, in dB.
    public struct Steadiness: Codable, Equatable, Sendable {
        public var loudness: Double
        /// With the change in loudness taken out. By `Group.rawValue`.
        public var groups: [Double]

        public init(loudness: Double, groups: [Double]) {
            self.loudness = loudness
            self.groups = groups
        }

        /// The numbers, for telling what a speaker or a room did.
        public var words: String {
            let changes = Group.allCases.map { String(format: "\($0.name.lowercased()) %.1f", groups[$0.rawValue]) }
            return
                "Change while the hiss played, in dB: \(String(format: "loudness %.1f", loudness)), \(changes.joined(separator: ", "))."
        }
    }

    public init(levels: [Double], counted: [Bool], steadiness: Steadiness? = nil) {
        self.levels = levels
        self.counted = counted
        self.steadiness = steadiness
    }

    /// Why the result is less certain, or nil. In simulated rooms the score stays within 3 points below this limit.
    public var doubt: String? {
        guard let groups = steadiness?.groups else { return nil }
        let moved = Group.allCases.filter { groups[$0.rawValue] >= 0.5 }.map { $0.name.lowercased() }
        guard !moved.isEmpty else { return nil }
        return
            "Less certain: the \(moved.formatted(.list(type: .and))) changed while the hiss played. A noise can do that, and so can a speaker that adjusts itself, like a bass boost. Measure again to see if the score holds."
    }
}

/// Why a measurement was refused.
public enum Problem: Error, Equatable, CaseIterable, Sendable {
    case tooQuiet, tooLoud, interrupted, noSpeaker, noMicrophone, speakerLost, remoteLost

    /// What happened, then what to do.
    public var message: String {
        switch self {
        case .tooQuiet:
            "The speaker was too quiet for this room. Turn it up one step, or wait until the room is quieter."
        case .tooLoud: "The sound was too loud for the microphone. Turn the speaker down one step."
        case .interrupted: "The test ended before the hiss did, so there's no result. Try again."
        case .noSpeaker: "No speaker is connected. Connect it in Settings, under Bluetooth, then try again."
        case .noMicrophone: "The app can't use the microphone. Allow it in Settings, under Privacy & Security."
        case .speakerLost: "The speaker or microphone disconnected, so the test stopped. Connect it and try again."
        case .remoteLost:
            "The other device stopped answering, so the test stopped too. Keep the app open on both, then try again."
        }
    }
}

/// A small, fast random number step. Used for the hiss, so it is the same on every device.
func splitMix(_ state: inout UInt64) -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
    return z ^ (z >> 31)
}

/// Fourier transform in place. The count must be a power of two.
/// Written out because Apple's Accelerate isn't on Android or Linux.
func fft(_ re: inout [Double], _ im: inout [Double]) {
    let n = re.count
    var j = 0
    for i in 1..<n {
        var bit = n >> 1
        while j & bit != 0 {
            j ^= bit
            bit >>= 1
        }
        j ^= bit
        if i < j {
            re.swapAt(i, j)
            im.swapAt(i, j)
        }
    }
    let turns = (0..<n / 2).map { -2 * Double.pi * Double($0) / Double(n) }
    let cosines = turns.map { cos($0) }, sines = turns.map { sin($0) }
    var half = 1
    while half < n {
        let step = n / (2 * half)
        for start in stride(from: 0, to: n, by: 2 * half) {
            for k in 0..<half {
                let a = start + k, b = a + half
                let c = cosines[k * step], s = sines[k * step]
                let x = re[b] * c - im[b] * s, y = re[b] * s + im[b] * c
                re[b] = re[a] - x
                im[b] = im[a] - y
                re[a] += x
                im[a] += y
            }
        }
        half *= 2
    }
}
