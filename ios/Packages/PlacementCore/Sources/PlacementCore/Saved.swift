import Foundation

/// Which way the speaker points.
public enum Facing: String, Codable, CaseIterable {
    case seat, side, wall

    public var words: String {
        switch self {
        case .seat: "facing your seat"
        case .side: "turned to the side"
        case .wall: "facing the wall"
        }
    }
}

public struct Spot: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var name: String
    public var angle = Facing.seat
    /// The spot this is another angle of.
    public var angleOf: UUID?
    public var reading: Reading?
    /// The microphone that took the reading. Different ones can't be compared.
    public var microphone: String?

    public init(name: String, angle: Facing = .seat, angleOf: UUID? = nil) {
        self.name = name
        self.angle = angle
        self.angleOf = angleOf
    }

    public var title: String { angle == .seat ? name : "\(name), \(angle.words)" }
}

public struct Room: Codable, Identifiable, Equatable {
    public var id = UUID()
    public var name: String
    public var spots: [Spot]
    public var taste = Taste.balanced
    public var canEQ = false

    public init(name: String, spotCount: Int) {
        self.name = name
        spots = (1...spotCount).map { Spot(name: "Spot \($0)") }
    }

    public var measured: [Spot] { spots.filter { $0.reading != nil } }

    /// Its spots go by their place in `measured`.
    public var placement: Placement {
        let measured = measured
        return Placement(
            measured.compactMap(\.reading), taste: taste, canEQ: canEQ,
            blendable: measured.indices.filter { measured[$0].angle == .seat })
    }
}

public struct AppSettings: Codable, Equatable {
    public var comfortable = true
    /// Seconds before the sound, when it was changed from the mode's own.
    public var chosenWait: Int?
    public var openDyslexic = false
    public var warningRead = false
    /// The picked microphone's id. None means the device's own.
    public var microphone: String?
    /// By microphone name.
    public var calibrations: [String: Calibration] = [:]

    init() {}

    public var wait: Int { chosenWait ?? (comfortable ? 30 : 10) }
    /// The test sound's level, in dB below full scale.
    public var level: Double { comfortable ? -30 : -20 }
    public var fadeIn: Double { comfortable ? 3 : 1 }
}

/// Everything the app keeps, in one file. A field added later must be optional: files
/// from older versions don't have it.
public struct Saved: Codable, Equatable {
    public var rooms: [Room] = []
    public var settings = AppSettings()

    public init() {}

    public static func load(from url: URL) -> Saved {
        guard FileManager.default.fileExists(atPath: url.path) else { return Saved() }
        if let data = try? Data(contentsOf: url), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            return saved
        }
        // Set aside, never saved over.
        try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("unreadable-\(UUID().uuidString)"))
        return Saved()
    }

    public func write(to url: URL) throws {
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
