import Foundation
import Testing

@testable import PlacementCore

/// A reading built from how far bass, mids and highs are from Balanced, and how bumpy each is.
func made(bass: Double = 0, highs: Double = 0, bump: [Double] = [0, 0, 0]) -> Reading {
    let levels = Band.all.enumerated().map { i, band -> Double in
        let tone = [bass, 0, highs][band.group.rawValue]
        return Taste.balanced.target(at: band.center) + tone + (i.isMultiple(of: 2) ? 1 : -1)
            * bump[band.group.rawValue]
    }
    return Reading(levels: levels, counted: levels.map { _ in true })
}

@Suite struct ScoreTests {
    @Test("A perfect match scores 100 and worse is lower")
    func order() {
        let perfect = Score(made(), taste: .balanced).total
        #expect(perfect > 97)
        #expect(Score(made(bass: 6), taste: .balanced).total < perfect - 10)
        #expect(Score(made(bump: [5, 0, 0]), taste: .balanced).total < perfect - 10)
    }

    @Test("Scores stay between 0 and 100")
    func range() {
        for bass in [-90.0, 0, 90] {
            let score = Score(made(bass: bass, highs: -bass, bump: [40, 40, 40]), taste: .bassHeavy)
            #expect(([score.total] + score.groups).allSatisfy { (0...100).contains($0) })
        }
    }

    @Test("Decent at everything beats great at one thing")
    func balance() {
        #expect(
            Score(made(bass: 3, highs: 3), taste: .balanced).total
                > Score(made(bass: 0, highs: 9), taste: .balanced).total)
    }

    @Test("Bass weighs more than highs")
    func bassWeighsMost() {
        #expect(Score(made(bass: 5), taste: .balanced).total < Score(made(highs: 5), taste: .balanced).total)
    }

    @Test("The picked sound changes the winner, from the same readings")
    func tastes() {
        let boomy = made(bass: 6), thin = made(bass: -4)
        func winner(_ taste: Taste) -> Int { Placement([boomy, thin], taste: taste).ranking[0] }
        #expect(winner(.bassHeavy) == 0)
        #expect(winner(.voices) == 1)
    }

    @Test("With an EQ, boomy beats hollow, and the advice says what to set")
    func eq() {
        let boomy = made(bass: 7), hollow = made(bass: -6)
        #expect(Placement([boomy, hollow], taste: .balanced).ranking[0] == 1)
        let withEQ = Placement([boomy, hollow], taste: .balanced, canEQ: true)
        #expect(withEQ.ranking[0] == 0)
        #expect(withEQ.scores[0].eq == [-7, 0, 0])
        #expect(withEQ.scores[1].eq == [3, 0, 0])
    }

    @Test("H5: a microphone's smooth bass error doesn't change which spot is more uneven")
    func uncalibrated() {
        for seed in 1...40 {
            var dice = Dice(UInt64(seed))
            let room = BoxRoom(&dice)
            let spots = (0..<2).map { _ in room.reading(at: room.spot(&dice)) }
            let tilted = spots.map { spot in
                var spot = spot
                for (i, band) in Band.all.enumerated() { spot.levels[i] -= 6 / (1 + pow(band.center / 100, 2)) }
                return spot
            }
            let before = spots.map { Score($0, taste: .balanced).unevenness[0] }
            let after = tilted.map { Score($0, taste: .balanced).unevenness[0] }
            // Differences under 1 dB can't be told apart by ear or by a repeat.
            if abs(before[0] - before[1]) > 1 {
                #expect((before[0] < before[1]) == (after[0] < after[1]), "room \(seed)")
            }
        }
    }

    @Test("Spots are compared only on bands that count in all of them")
    func sharedBands() {
        var noisy = made()
        noisy.levels[0] = -60
        noisy.counted[0] = false
        let placement = Placement([made(), noisy], taste: .balanced)
        #expect(placement.scores[0] == placement.scores[1])
    }

    @Test("No spots, one spot")
    func few() {
        #expect(Placement([], taste: .balanced).ranking.isEmpty)
        let one = Placement([made()], taste: .balanced)
        #expect(one.ranking == [0] && one.blend == nil && !one.tooClose)
    }
}

@Suite struct BlendTests {
    @Test("One spot heavy on bass, one light: the best place is between them")
    func between() throws {
        let blend = try #require(Placement([made(bass: 8), made(bass: -4)], taste: .balanced).blend)
        #expect(blend.from == 1 && blend.toward == 0 && blend.share == 35 && blend.then == nil)
    }

    @Test("Three spots, each good at something else")
    func three() throws {
        let spots = [made(bass: 7, highs: 0), made(bass: -7, highs: 7), made(bass: -7, highs: -7)]
        let blend = try #require(Placement(spots, taste: .balanced).blend)
        #expect(blend.then != nil)
        #expect(Set([blend.from, blend.toward, blend.then!.toward]) == [0, 1, 2])
    }

    @Test("Nothing to say when one spot is as good, or all share a fault")
    func silent() {
        #expect(Placement([made(), made(bass: 9)], taste: .balanced).blend == nil)
        #expect(Placement([made(bass: 8), made(bass: 9)], taste: .balanced).blend == nil)
        #expect(Placement([made(bump: [5, 0, 0]), made(bump: [6, 0, 0])], taste: .balanced).blend == nil)
    }

    @Test("Angles of one place are never blended")
    func angles() {
        let spots = [made(bass: 8), made(bass: -4)]
        #expect(Placement(spots, taste: .balanced, blendable: [0]).blend == nil)
    }

    @Test("Too close to call")
    func close() {
        #expect(Placement([made(bass: 2), made(bass: 2.2), made(bass: 9)], taste: .balanced).tooClose)
        #expect(!Placement([made(), made(bass: 9)], taste: .balanced).tooClose)
    }

    /// H6. The suggestion has to earn its place against a random spot between the best two.
    @Test("H6: between spots within 3 ft (1 m), suggestions beat the best spot more often than random places do")
    func earnsItsPlace() {
        // Rooms vary a lot, so it takes many of them, run side by side, to tell skill from luck.
        let suggested = Tally(), random = Tally()
        DispatchQueue.concurrentPerform(iterations: 1500) { seed in
            var dice = Dice(UInt64(seed))
            let room = BoxRoom(&dice)
            // Spots on one shelf, or along one wall.
            let middle = room.spot(&dice), reach = [0.2, 0.45][seed % 2]
            let places = (0..<6).map { _ in middle + (room.spot(&dice) - middle) * reach }
            let placement = Placement(places.map(room.reading), taste: .balanced)
            let best = placement.scores[placement.ranking[0]].total

            func test(_ from: Int, _ toward: Int, _ share: Double, _ tally: Tally) {
                let way = places[toward] - places[from]
                guard (way * way).sum() < 1 else { return }
                let place = places[from] + way * share
                tally.add(won: Score(room.reading(at: place), taste: .balanced).total > best)
            }
            test(placement.ranking[0], placement.ranking[1], .random(in: 0.1...0.9, using: &dice), random)
            if let blend = placement.blend, blend.then == nil {
                test(blend.from, blend.toward, Double(blend.share) / 100, suggested)
            }
        }
        print(
            "H6: \(suggested.won) of \(suggested.tried) suggestions beat the best spot, and \(random.won) of \(random.tried) random ones did"
        )
        #expect(suggested.tried >= 200)
        #expect(suggested.rate > random.rate)
    }
}

/// Counts from rooms that are worked out side by side.
private final class Tally: @unchecked Sendable {
    private let lock = NSLock()
    private(set) var tried = 0, won = 0
    var rate: Double { Double(won) / Double(tried) }

    func add(won better: Bool) {
        lock.withLock {
            tried += 1
            if better { won += 1 }
        }
    }
}

@Suite struct WordsTests {
    @Test("Says the way in shares, never distances")
    func blendWords() {
        let names = ["Bookshelf", "Desk", "Window"]
        #expect(
            Blend(from: 0, toward: 1, share: 40, then: nil).sentence(names)
                == "40% of the way from Bookshelf toward Desk")
        #expect(
            Blend(from: 0, toward: 1, share: 40, then: .init(toward: 2, share: 20)).sentence(names)
                == "40% of the way from Bookshelf toward Desk, then 20% of the way from there toward Window")
    }

    @Test("Describes a group in plain words")
    func groupWords() {
        #expect(Score(made(bass: 4), taste: .balanced).words(.bass) == "4 dB too strong")
        #expect(Score(made(bass: -3), taste: .balanced).words(.bass) == "3 dB too weak")
        #expect(Score(made(), taste: .balanced).words(.bass) == "just right")
        #expect(Score(made(bump: [5, 0, 0]), taste: .balanced).words(.bass) == "right overall, but uneven")
    }

    @Test("EQ advice, and none when there's nothing to set")
    func eqWords() {
        #expect(
            Score(made(bass: 4, highs: -2), taste: .balanced, canEQ: true).eqAdvice
                == "Turn the bass down about 4 dB. Turn the highs up about 2 dB.")
        #expect(Score(made(), taste: .balanced, canEQ: true).eqAdvice == nil)
        #expect(Score(made(bass: 4), taste: .balanced).eqAdvice == nil)
    }
}

@Suite struct ChartTests {
    @Test("The chart lines up the heard sound with the picked one on the mids, and leaves out bands that don't count")
    func chart() {
        var reading = made(bass: 6)
        for i in reading.levels.indices { reading.levels[i] += 40 }
        reading.counted[0] = false
        let points = reading.chart(for: .balanced)
        #expect(points.count == 24)
        #expect(abs(points[0].heard - points[0].wanted - 6) < 1e-9)
        #expect(abs(points.last!.heard - points.last!.wanted) < 1e-9)
    }
}
