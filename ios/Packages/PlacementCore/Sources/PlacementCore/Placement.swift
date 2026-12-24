import Foundation

/// How good one spot is for the picked sound. Arrays go by `Group.rawValue`.
public struct Score: Equatable, Sendable {
    /// How far each group is from the picked sound, in dB. Mids are the yardstick, so theirs is 0.
    public let tone: [Double]
    /// How much the bands of a group stick out from a straight line through them, in dB.
    /// A microphone's own errors are smooth, so they barely show here (SPEC.md, H5).
    public let unevenness: [Double]
    /// What an EQ should do to each group, in dB. All 0 without one.
    public let eq: [Double]
    /// 0 to 100.
    public let groups: [Double]
    public let total: Double

    init(tone: [Double], unevenness: [Double], canEQ: Bool) {
        self.tone = tone
        self.unevenness = unevenness
        // An EQ can turn a boomy group down, but can barely fill a hole.
        let eq = tone.map { canEQ ? min(3, max(-9, -$0)).rounded() + 0 : 0 }
        let groups = Group.allCases.map { group -> Double in
            let off = abs(tone[group.rawValue] + eq[group.rawValue])
            return max(0, 100 - 6 * off - 5 * unevenness[group.rawValue])
        }
        self.eq = eq
        self.groups = groups
        // Half average, half weakest group: decent at everything beats great at one thing.
        let average = 0.5 * groups[0] + 0.3 * groups[1] + 0.2 * groups[2]
        total = (average + groups.min()!) / 2
    }

    /// - Parameter bands: which of `Band.all` to use, at least 3 in each group. Those the reading counts, if left out.
    public init(_ reading: Reading, taste: Taste, canEQ: Bool = false, bands: [Bool]? = nil) {
        let lines = Group.allCases.map { group in
            line(
                through: Band.all.indices.filter { Band.all[$0].group == group && (bands ?? reading.counted)[$0] }
                    .map { (Double($0), reading.levels[$0] - taste.target(at: Band.all[$0].center)) })
        }
        self.init(tone: lines.map { $0.middle - lines[1].middle }, unevenness: lines.map(\.scatter), canEQ: canEQ)
    }

    /// One group against the picked sound, in plain words.
    public func words(_ group: Group) -> String {
        let off = Int(tone[group.rawValue].rounded())
        if abs(off) >= 2 { return "\(abs(off)) dB too \(off > 0 ? "strong" : "weak")" }
        return unevenness[group.rawValue] >= 3 ? "right overall, but uneven" : "just right"
    }

    /// What to set on an EQ, or nil when there is nothing worth setting.
    public var eqAdvice: String? {
        let steps = Group.allCases.filter { abs(eq[$0.rawValue]) >= 2 }.map { group in
            let gain = Int(eq[group.rawValue])
            return "Turn the \(group.name.lowercased()) \(gain < 0 ? "down" : "up") about \(abs(gain)) dB."
        }
        return steps.isEmpty ? nil : steps.joined(separator: " ")
    }
}

/// The straight line that fits the points best: its height in the middle, and how far they scatter around it.
private func line(through points: [(x: Double, y: Double)]) -> (middle: Double, scatter: Double) {
    let n = Double(points.count)
    let x = points.reduce(0) { $0 + $1.x } / n, y = points.reduce(0) { $0 + $1.y } / n
    let slope = points.reduce(0) { $0 + ($1.x - x) * ($1.y - y) } / points.reduce(0) { $0 + pow($1.x - x, 2) }
    let off = points.reduce(0) { $0 + pow($1.y - y - slope * ($1.x - x), 2) }
    return (y, (off / n).squareRoot())
}

/// A place between measured spots, as shares of the way. Spots go by their place in the readings.
public struct Blend: Equatable, Sendable {
    public struct Turn: Equatable, Sendable {
        public let toward: Int
        /// Percent of the way.
        public let share: Int
    }

    public let from: Int
    public let toward: Int
    /// Percent of the way.
    public let share: Int
    public let then: Turn?

    public func sentence(_ names: [String]) -> String {
        let start = "\(share)% of the way from \(names[from]) toward \(names[toward])"
        return then.map { "\(start), then \($0.share)% of the way from there toward \(names[$0.toward])" } ?? start
    }
}

/// All the measured spots of a room, compared.
public struct Placement: Sendable {
    public let scores: [Score]
    /// Best first.
    public let ranking: [Int]
    /// The best two can't be told apart. Measuring one spot twice can differ this much (SPEC.md, H9).
    public let tooClose: Bool
    /// An in-between place worth testing.
    public let blend: Blend?

    /// - Parameter blendable: the readings that are places of their own, not angles of one. All, if left out.
    public init(_ readings: [Reading], taste: Taste, canEQ: Bool = false, blendable: [Int]? = nil) {
        // Compare like with like: only the bands that count at every spot, while enough are left.
        let shared = Band.all.indices.map { band in readings.allSatisfy { $0.counted[band] } }
        let enough = Group.allCases.allSatisfy { group in
            Band.all.indices.filter { Band.all[$0].group == group && shared[$0] }.count >= 3
        }
        let scores = readings.map { Score($0, taste: taste, canEQ: canEQ, bands: enough ? shared : nil) }
        self.scores = scores
        ranking = scores.indices.sorted { (scores[$0].total, $1) > (scores[$1].total, $0) }
        tooClose = ranking.count > 1 && scores[ranking[0]].total - scores[ranking[1]].total < 4
        let places = ranking.filter { blendable?.contains($0) ?? true }
        blend = Self.blend(scores, places: places, canEQ: canEQ)
    }

    /// Looks for in-between places that should come out better, taking it that moving part of the
    /// way changes the sound by that part. In simulated rooms that holds best when the spots are
    /// within about 3 ft (1 m) of each other. Even then the guess is wrong more often than right (SPEC.md, H6).
    private static func blend(_ scores: [Score], places: [Int], canEQ: Bool) -> Blend? {
        func mix(_ a: Score, _ b: Score, _ share: Int) -> Score {
            let part = Double(share) / 100
            func between(_ a: [Double], _ b: [Double]) -> [Double] { zip(a, b).map { $0 * (1 - part) + $1 * part } }
            return Score(tone: between(a.tone, b.tone), unevenness: between(a.unevenness, b.unevenness), canEQ: canEQ)
        }
        let shares = Array(stride(from: 10, through: 90, by: 5))
        // It has to look better than the best spot so far, and a third spot has to earn its extra step.
        var best: (blend: Blend?, total: Double) = (nil, places.first.map { scores[$0].total } ?? 0)
        for (i, from) in places.enumerated() {
            for toward in places[(i + 1)...] {
                for share in shares {
                    let pair = mix(scores[from], scores[toward], share)
                    if pair.total > best.total {
                        best = (Blend(from: from, toward: toward, share: share, then: nil), pair.total)
                    }
                }
            }
        }
        // Coarser steps here: three spots make far more combinations.
        let coarse = Array(stride(from: 10, through: 90, by: 10))
        best.total += 2
        for (i, from) in places.enumerated() {
            for toward in places[(i + 1)...] {
                for third in places where third != from && third != toward {
                    for share in coarse {
                        let pair = mix(scores[from], scores[toward], share)
                        for last in coarse {
                            let three = mix(pair, scores[third], last)
                            if three.total > best.total {
                                best = (
                                    Blend(
                                        from: from, toward: toward, share: share,
                                        then: .init(toward: third, share: last)), three.total
                                )
                            }
                        }
                    }
                }
            }
        }
        return best.blend
    }
}

extension Reading {
    public struct Point: Sendable {
        public let frequency: Double
        /// In dB against the mids.
        public let heard: Double
        public let wanted: Double
    }

    /// The sound at the seat next to the picked one, lined up on the mids.
    public func chart(for taste: Taste) -> [Point] {
        let bands = Band.all.indices.filter { counted[$0] }
        let mids = bands.filter { Band.all[$0].group == .mids }
        let shift = mids.reduce(0) { $0 + levels[$1] - taste.target(at: Band.all[$1].center) } / Double(mids.count)
        return bands.map { band in
            let center = Band.all[band].center
            return Point(frequency: center, heard: levels[band] - shift, wanted: taste.target(at: center))
        }
    }
}
