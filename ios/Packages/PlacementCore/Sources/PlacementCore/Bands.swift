import Foundation

/// The three parts of the sound people talk about.
public enum Group: Int, CaseIterable, Codable, Sendable {
    case bass, mids, highs

    public var name: String { ["Bass", "Mids", "Highs"][rawValue] }
}

/// A third of an octave.
public struct Band: Sendable {
    public let center: Double
    public let group: Group

    /// 50 Hz to 12.5 kHz.
    public static let all: [Band] = (-13...11).map { step in
        Band(center: 1000 * pow(2, Double(step) / 3), group: step <= -6 ? .bass : step <= 5 ? .mids : .highs)
    }

    var edges: Range<Double> { center * pow(2, -1 / 6)..<center * pow(2, 1 / 6) }

    /// The band's places in the transform of one `TestSound.period`.
    func bins(sampleRate: Double) -> Range<Int> {
        let perHertz = Double(TestSound.period) / sampleRate
        return Int((edges.lowerBound * perHertz).rounded(.up))..<Int((edges.upperBound * perHertz).rounded(.up))
    }
}

/// The sound the listener is after.
public enum Taste: String, CaseIterable, Codable, Sendable {
    case bassHeavy, balanced, voices

    public var name: String {
        switch self {
        case .bassHeavy: "Bass heavy"
        case .balanced: "Balanced"
        case .voices: "Voices"
        }
    }

    public var examples: String {
        switch self {
        case .bassHeavy: "Hip hop, electronic"
        case .balanced: "Classical, jazz, acoustic"
        case .voices: "Podcasts, talk"
        }
    }

    /// The level to aim for at the seat, in dB against the mids. Sound in a room that people
    /// call balanced falls gently from bass to highs; Balanced follows that. The other two
    /// are starting points to adjust by ear.
    public func target(at frequency: Double) -> Double {
        let points: [(Double, Double)] =
            switch self {
            case .bassHeavy: [(50, 9), (100, 8), (300, 1), (1000, 0), (4000, -1), (12_500, -4)]
            case .balanced: [(50, 4), (100, 3), (300, 1), (1000, 0), (4000, -1), (12_500, -4)]
            case .voices: [(50, -3), (100, -1), (300, 0), (1000, 0), (4000, 0), (12_500, -4)]
            }
        return interpolate(points, at: frequency)
    }
}

/// Reads a level off a line drawn through the points, on a musical (logarithmic) scale. Flat past the ends.
func interpolate(_ points: [(Double, Double)], at frequency: Double) -> Double {
    guard let next = points.firstIndex(where: { $0.0 >= frequency }) else { return points.last!.1 }
    guard next > 0 else { return points[0].1 }
    let (f0, a) = points[next - 1], (f1, b) = points[next]
    return a + (b - a) * log(frequency / f0) / log(f1 / f0)
}

/// A measurement microphone's own errors, from the text file that comes with it.
public struct Calibration: Codable, Equatable, Sendable {
    public struct Unreadable: Error {
        public init() {}
    }

    let frequencies: [Double]
    let errors: [Double]

    /// One frequency and level per line, with anything after them ignored. Lines that don't
    /// start with a number are comments. The file comes from outside, so everything is checked.
    public init(text: String) throws {
        guard text.utf8.count <= 1_000_000 else { throw Unreadable() }
        var points: [(Double, Double)] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let fields = line.split(whereSeparator: { $0.isWhitespace || $0 == "," })
            guard let first = fields.first, let frequency = Double(first) else { continue }
            guard fields.count > 1, let error = Double(fields[1]), (1...200_000).contains(frequency),
                (-60...60).contains(error), frequency > points.last?.0 ?? 0, points.count < 20_000
            else { throw Unreadable() }
            points.append((frequency, error))
        }
        guard points.count >= 2 else { throw Unreadable() }
        frequencies = points.map(\.0)
        errors = points.map(\.1)
    }

    func error(at frequency: Double) -> Double {
        interpolate(Array(zip(frequencies, errors)), at: frequency)
    }
}
