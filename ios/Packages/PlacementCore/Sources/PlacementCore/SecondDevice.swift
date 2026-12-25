import Foundation

/// Lets one other device join the one at the seat. It only ever exists as the code on the seat's
/// screen, and a new one is made for every visit to the measuring screen (SPEC.md, section 15).
public struct Invitation: Equatable, Sendable {
    /// What the seat calls itself on the Wi-Fi. Random, so it says nothing about the device.
    public let name: String
    /// 256 random bits, so it is safe from quantum computers too.
    public let key: Data

    public init() {
        // The system's own generator, which is made for keys.
        name = Data((0..<16).map { _ in UInt8.random(in: 0...255) }).hex
        key = Data((0..<32).map { _ in UInt8.random(in: 0...255) })
    }

    /// Nothing, unless the link is exactly one that `link` makes.
    public init?(link: URL) {
        let start = "speakerplacement://join/", digits = Array(link.absoluteString.utf8.dropFirst(start.utf8.count))
        guard link.absoluteString.hasPrefix(start), digits.count == 96 else { return nil }
        var bytes = Data()
        for i in stride(from: 0, to: 96, by: 2) {
            guard let high = Character(UnicodeScalar(digits[i])).hexDigitValue,
                let low = Character(UnicodeScalar(digits[i + 1])).hexDigitValue
            else { return nil }
            bytes.append(UInt8(high * 16 + low))
        }
        name = bytes.prefix(16).hex
        key = Data(bytes.suffix(32))
    }

    public var link: URL { URL(string: "speakerplacement://join/\(name)\(key.hex)")! }
}

extension Data {
    fileprivate var hex: String { map { String(format: "%02x", $0) }.joined() }
}

/// What the other device can ask of the one at the seat.
public enum RemoteCommand: Codable, Equatable, Sendable {
    /// Sent every second. The answer is the seat's screen.
    case alive
    case start, stop, skipCheck
    /// Continue, or try again.
    case ready
    /// Get ready to measure this spot.
    case pick(UUID)
}

/// What the seat's screen says, in words. The seat draws it, and so does the other device.
public struct SeatScreen: Codable, Equatable, Sendable {
    public struct Press: Codable, Equatable, Sendable {
        public var title: String
        public var command: RemoteCommand

        public init(_ title: String, _ command: RemoteCommand) {
            self.title = title
            self.command = command
        }
    }

    public struct Spot: Codable, Equatable, Identifiable, Sendable {
        public var id: UUID
        public var title: String
        public var score: Int?

        public init(id: UUID, title: String, score: Int?) {
            self.id = id
            self.title = title
            self.score = score
        }
    }

    public var title: String
    public var step: String
    /// The countdown or the score, and what it counts.
    public var number: Int?
    public var unit: String
    public var headline: String?
    public var lines: [String]
    public var presses: [Press]
    /// Counting down, listening or playing: a tap anywhere stops it.
    public var busy: Bool
    /// The spots to pick from, when one can be picked.
    public var spots: [Spot]

    public init(
        title: String, step: String, number: Int? = nil, unit: String = "", headline: String? = nil,
        lines: [String] = [], presses: [Press] = [], busy: Bool = false, spots: [Spot] = []
    ) {
        self.title = title
        self.step = step
        self.number = number
        self.unit = unit
        self.headline = headline
        self.lines = lines
        self.presses = presses
        self.busy = busy
        self.spots = spots
    }
}
