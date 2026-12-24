import Foundation

@testable import PlacementCore

/// The same numbers on every run and every platform.
struct Dice: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 { splitMix(&state) }
}

/// A made-up room as a list of echoes, so its true response is known exactly.
struct EchoRoom {
    var echoes: [(delay: Int, gain: Double)] = [(0, 1)]

    init(seed: UInt64) {
        var dice = Dice(seed)
        for _ in 0..<150 {
            let delay = Int.random(in: 40...19_000, using: &dice)
            let fade = pow(10, -3 * Double(delay) / 19_000)
            echoes.append((delay, Double.random(in: -0.5...0.5, using: &dice) * fade))
        }
    }

    func hear(_ sound: [Float], count: Int, delay: Int = 0) -> [Double] {
        var out = [Double](repeating: 0, count: count)
        for echo in echoes {
            let shift = echo.delay + delay
            for i in 0..<min(sound.count, count - shift) { out[i + shift] += Double(sound[i]) * echo.gain }
        }
        return out
    }

    /// The true level of each band, weighted like the hiss itself.
    var levels: [Double] {
        var re = [Double](repeating: 0, count: TestSound.period), im = re
        for echo in echoes { re[echo.delay] += echo.gain }
        fft(&re, &im)
        return Band.all.map { band in
            let bins = band.bins(sampleRate: 48_000)
            let heard = bins.reduce(0) { $0 + (re[$1] * re[$1] + im[$1] * im[$1]) / Double($1) }
            return 10 * log10(heard / bins.reduce(0) { $0 + 1 / Double($1) })
        }
    }
}

extension TestSound {
    static let test = TestSound(sampleRate: 48_000, level: -20, fadeIn: 1)

    /// What the microphone would record: a quiet room, then the sound through it.
    func record(
        in room: EchoRoom, delay seconds: Double = 0, gain: Double = 1, noise: Double = 1e-5, seed: UInt64 = 1
    ) -> (samples: [Float], soundStart: Int) {
        let quiet = 80_000
        let heard = room.hear(samples, count: samples.count + 48_000, delay: Int(seconds * sampleRate))
        var dice = Dice(seed)
        var out = [Float](repeating: 0, count: quiet + heard.count)
        for i in out.indices {
            let hiss = Double.random(in: -1...1, using: &dice) * noise * 1.732
            out[i] = Float((i < quiet ? 0 : heard[i - quiet] * gain) + hiss)
        }
        return (out, quiet)
    }
}

/// A box-shaped room worked out from mirror images, for testing where to put a speaker.
struct BoxRoom {
    let size: SIMD3<Double>, seat: SIMD3<Double>, reflect: Double
    /// The speaker's own bass and highs, in dB. No speaker is neutral.
    let bass: Double, highs: Double

    init(_ dice: inout Dice) {
        size = SIMD3(
            .random(in: 3...7, using: &dice), .random(in: 2.8...5.5, using: &dice), .random(in: 2.4...3, using: &dice))
        seat = SIMD3(size.x * .random(in: 0.2...0.8, using: &dice), size.y * .random(in: 0.2...0.8, using: &dice), 1.1)
        reflect = .random(in: 0.7...0.88, using: &dice)
        bass = .random(in: -2...8, using: &dice)
        highs = .random(in: -6...2, using: &dice)
    }

    func spot(_ dice: inout Dice) -> SIMD3<Double> {
        SIMD3(
            .random(in: 0.25...size.x - 0.25, using: &dice), .random(in: 0.25...size.y - 0.25, using: &dice),
            .random(in: 0.3...1.6, using: &dice))
    }

    func reading(at spot: SIMD3<Double>) -> Reading {
        var paths: [(Double, Double)] = []
        for x in -4...4 {
            for y in -4...4 {
                for z in -4...4 {
                    for flip in 0..<8 {
                        let n = SIMD3(Double(x), Double(y), Double(z))
                        let f = SIMD3(Double(flip & 1), Double(flip >> 1 & 1), Double(flip >> 2 & 1))
                        let image = 2 * n * size + (1 - 2 * f) * spot - seat
                        let r = (image * image).sum().squareRoot()
                        let bounces =
                            abs(x) + abs(y) + abs(z) + abs(x - Int(f.x)) + abs(y - Int(f.y)) + abs(z - Int(f.z))
                        if bounces <= 9 { paths.append((r, pow(reflect, Double(bounces)) / max(r, 0.3))) }
                    }
                }
            }
        }
        let levels = Band.all.map { band in
            let edges = band.edges
            let power = (0..<6).map { step -> Double in
                let k =
                    2 * Double.pi * edges.lowerBound
                    * pow(edges.upperBound / edges.lowerBound, (Double(step) + 0.5) / 6) / 343
                var re = 0.0, im = 0.0
                for (r, a) in paths { re += a * cos(k * r); im -= a * sin(k * r) }
                return re * re + im * im
            }
            return 10 * log10(power.reduce(0, +) / 6) + [bass, 0, highs][band.group.rawValue]
        }
        return Reading(levels: levels, counted: levels.map { _ in true })
    }
}
