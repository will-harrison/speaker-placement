import Foundation
import Testing

@testable import PlacementCore

/// SPEC.md, "The hypotheses": each test here could prove one of them wrong.
@Suite struct MeasuringTests {
    let sound = TestSound.test
    let room = EchoRoom(seed: 7)

    func worstGap(_ a: Reading, _ b: [Double]) -> Double {
        // Only the shape matters, so line the two up on their average first.
        let gaps = zip(a.levels, b).map { $0 - $1 }
        let middle = gaps.reduce(0, +) / Double(gaps.count)
        return zip(gaps, a.counted).filter(\.1).map { abs($0.0 - middle) }.max() ?? .infinity
    }

    @Test("H1: the Bluetooth delay doesn't change the levels", arguments: [0.15, 0.4, 1.0])
    func delay(seconds: Double) throws {
        let now = sound.record(in: room), late = sound.record(in: room, delay: seconds)
        let a = try sound.read(now.samples, soundStart: now.soundStart)
        let b = try sound.read(late.samples, soundStart: late.soundStart)
        #expect(worstGap(b, a.levels) < 0.5)
    }

    @Test("H1: a speaker clock 0.02% off doesn't change the levels")
    func drift() throws {
        // The speaker plays slightly slow: read the sound between its samples.
        let slow = (0..<sound.samples.count).map { i -> Float in
            let t = Double(i) * 0.9998, near = Int(t.rounded())
            var sum = 0.0
            for j in max(0, near - 24)...min(sound.samples.count - 1, near + 24) {
                let x = t - Double(j)
                let sinc = abs(x) < 1e-9 ? 1 : sin(.pi * x) / (.pi * x)
                sum += Double(sound.samples[j]) * sinc * (0.5 + 0.5 * cos(.pi * x / 25))
            }
            return Float(sum)
        }
        var drifting = sound
        drifting.samples = slow
        let take = drifting.record(in: room, delay: 0.2)
        #expect(worstGap(try sound.read(take.samples, soundStart: take.soundStart), room.levels) < 0.5)
    }

    @Test("H2: a known room comes back within 1 dB, with noise 15 dB down", arguments: [UInt64(1), 2, 3, 4])
    func knownRoom(seed: UInt64) throws {
        let room = EchoRoom(seed: seed)
        let take = sound.record(in: room, delay: 0.2, noise: 0.1 * pow(10, -15 / 20), seed: seed)
        let reading = try sound.read(take.samples, soundStart: take.soundStart)
        #expect(worstGap(reading, room.levels) < 1)
        #expect(reading.counted.filter { $0 }.count >= 20)
    }

    @Test("H2: bands the noise covers don't count")
    func hum() throws {
        var take = sound.record(in: room)
        for i in take.samples.indices { take.samples[i] += 0.05 * Float(sin(2 * .pi * 63 * Double(i) / 48_000)) }
        let reading = try sound.read(take.samples, soundStart: take.soundStart)
        #expect(!reading.counted[1])
        #expect(reading.counted[5...].allSatisfy { $0 })
    }

    @Test("H3: a bang during the test is ignored or reported", arguments: [0.02, 0.1, 0.3], [2.1, 3.0, 4.5, 5.9])
    func bang(loud: Double, at seconds: Double) throws {
        let clean = sound.record(in: room, delay: 0.2)
        var take = clean
        var dice = Dice(5)
        let start = take.soundStart + Int(seconds * 48_000)
        for i in 0..<14_000 where start + i < take.samples.count {
            take.samples[start + i] += Float(Double.random(in: -1...1, using: &dice) * loud * exp(-Double(i) / 4_000))
        }
        let expected = Score(try sound.read(clean.samples, soundStart: clean.soundStart), taste: .balanced).total
        do {
            let score = Score(try sound.read(take.samples, soundStart: take.soundStart), taste: .balanced).total
            #expect(abs(score - expected) <= 3)
        } catch let problem as Problem {
            #expect(problem == .interrupted || problem == .tooLoud)
        }
    }

    @Test("H4: loudness doesn't change the score")
    func loudness() throws {
        let quiet = sound.record(in: room, gain: 0.3), loud = sound.record(in: room, gain: 0.95)
        let a = Score(try sound.read(quiet.samples, soundStart: quiet.soundStart), taste: .balanced)
        let b = Score(try sound.read(loud.samples, soundStart: loud.soundStart), taste: .balanced)
        for group in Group.allCases { #expect(abs(a.groups[group.rawValue] - b.groups[group.rawValue]) < 1) }
    }

    @Test("A speaker lost in the noise is refused, not scored")
    func tooQuiet() {
        let take = sound.record(in: room, gain: 0.001, noise: 0.01)
        #expect(throws: Problem.tooQuiet) { try sound.read(take.samples, soundStart: take.soundStart) }
    }

    @Test("Silence, as from a muted microphone, is refused")
    func silence() {
        let samples = [Float](repeating: 0, count: 80_000 + sound.samples.count + 48_000)
        #expect(throws: Problem.tooQuiet) { try sound.read(samples, soundStart: 80_000) }
    }

    @Test("A microphone that overloads is refused")
    func tooLoud() {
        var take = sound.record(in: room, gain: 8)
        for i in take.samples.indices { take.samples[i] = min(1, max(-1, take.samples[i])) }
        #expect(throws: Problem.tooLoud) { try sound.read(take.samples, soundStart: take.soundStart) }
    }

    @Test("A recording that ends early is refused, and so is one with no quiet before the sound")
    func cutShort() {
        let take = sound.record(in: room)
        #expect(throws: Problem.interrupted) {
            try sound.read(Array(take.samples.prefix(200_000)), soundStart: take.soundStart)
        }
        #expect(throws: Problem.interrupted) { try sound.read(take.samples, soundStart: 1_000) }
        #expect(throws: Problem.interrupted) { try sound.read([], soundStart: 0) }
    }

    @Test("The sound check is quieter, and foretells whether the real test will work")
    func soundCheck() throws {
        let check = TestSound(sampleRate: 48_000, level: -30, fadeIn: 1)
        // Too noisy for the check itself to count, but fine once the test plays 10 dB louder.
        let take = check.record(in: room, noise: 0.02)
        #expect(throws: Problem.tooQuiet) { try check.read(take.samples, soundStart: take.soundStart) }
        #expect(throws: Never.self) { try check.read(take.samples, soundStart: take.soundStart, louderLater: 10) }
    }

    @Test("The sound starts and ends in silence and never jumps", arguments: [44_100.0, 48_000])
    func gentle(rate: Double) {
        let sound = TestSound(sampleRate: rate, level: -30, fadeIn: 3)
        #expect(abs(sound.samples.first!) < 1e-6 && abs(sound.samples.last!) < 1e-4)
        #expect(sound.samples.map(abs).max()! < 0.25)
        // The first half second is at least 15 dB below the full sound.
        func level(_ r: Range<Int>) -> Double {
            10 * log10(sound.samples[r].reduce(0) { $0 + Double($1 * $1) } / Double(r.count))
        }
        let middle = Int(rate * 3.5)
        #expect(abs(level(middle..<middle + TestSound.period) + 30) < 0.1)
        #expect(level(0..<Int(rate / 2)) < -45)
        // Nothing above 16 kHz.
        var re = sound.samples[middle..<middle + TestSound.period].map(Double.init), im = re.map { _ in 0.0 }
        fft(&re, &im)
        let top = Int(16_000 / rate * Double(TestSound.period)) + 2
        #expect((top..<TestSound.period / 2).allSatisfy { hypot(re[$0], im[$0]) < 1e-2 })
    }
}

@Suite struct CalibrationTests {
    @Test("Reads a miniDSP file and takes the microphone's errors out")
    func umik() throws {
        let file =
            "\"Sens Factor =-1.378dB, SERNO: 7000000\"\n10.054\t-4.7\n50\t-2.0\n1000\t0.0\n12500\t3.0\n20016.8 1.0\n"
        let mic = try Calibration(text: file)
        #expect(mic.error(at: 50) == -2)
        #expect(mic.error(at: 1) == -4.7)
        #expect(mic.error(at: 90_000) == 1)
        #expect(abs(mic.error(at: (50.0 * 1000).squareRoot()) + 1) < 1e-9)
        let sound = TestSound.test, room = EchoRoom(seed: 2)
        let take = sound.record(in: room)
        let plain = try sound.read(take.samples, soundStart: take.soundStart)
        let fixed = try sound.read(take.samples, soundStart: take.soundStart, calibration: mic)
        #expect(abs(fixed.levels[0] - plain.levels[0] - 2) < 0.1)
    }

    @Test("Takes commas, comments and a phase column")
    func otherFormats() throws {
        #expect(try Calibration(text: "* made by hand\n20, 1.5, 0\n200, 0.5, 10\r\n2000, 0.0, 3").error(at: 20) == 1.5)
    }

    @Test(
        "Refuses files that aren't calibrations",
        arguments: [
            "", "hello", "100 0", "100 0\n50 1", "100 0\n200 900", "100 nan\n200 0", "-5 0\n100 0", "100 0\n1e400 0",
        ])
    func bad(text: String) {
        #expect(throws: Calibration.Unreadable.self) { try Calibration(text: text) }
    }

    @Test("Refuses a huge file")
    func huge() {
        let text = (1...30_000).map { "\($0) 0" }.joined(separator: "\n")
        #expect(throws: Calibration.Unreadable.self) { try Calibration(text: text) }
    }
}
