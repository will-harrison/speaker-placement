import Foundation
import PlacementCore

struct Microphone: Identifiable, Equatable {
    let id: String
    let name: String
    let builtIn: Bool
}

/// What is connected now.
struct Route: Equatable {
    /// The speaker's name, or none when only the device itself could play.
    var speaker: String?
    var microphone: Microphone?
    var microphones: [Microphone] = []
    /// The device's volume, 0 to 1.
    var volume: Float = 0
}

struct TestRequest: Sendable {
    let level: Double
    let fadeIn: Double
    /// For the sound check: how much louder the real test will be.
    var louderLater: Double = 0
    let microphone: String?
    let calibration: Calibration?
}

@MainActor
protocol TestAudio {
    /// Takes over the device's sound, so `route` tells the truth. Other apps' music pauses until `close`.
    func open()
    func close()
    /// Throws `Stuck` when the phone doesn't answer.
    func route(microphone: String?) async throws -> Route
    /// Listens to the quiet room, plays the hiss and measures it. Cancelling the task stops the sound at once.
    func measure(_ request: TestRequest, playing: () -> Void) async throws -> Reading
}

#if DEBUG
    /// A pretend speaker and room for the UI tests: no sound, no microphone, the same results every time.
    @MainActor
    final class DemoAudio: TestAudio {
        private var turn = 0

        func open() {}
        func close() {}

        func route(microphone: String?) -> Route {
            let own = Microphone(id: "own", name: "iPhone Microphone", builtIn: true)
            return Route(speaker: "Demo speaker", microphone: own, microphones: [own], volume: 0.4)
        }

        func measure(_ request: TestRequest, playing: () -> Void) async throws -> Reading {
            if ProcessInfo.processInfo.arguments.contains("-stuck") {
                try await away("pretending to be stuck", on: .global()) { _ = sleep(60) }
            }
            try await Task.sleep(for: .seconds(1))
            playing()
            // As long as the real hiss: a slow test machine needs seconds to tap and stop it.
            try await Task.sleep(for: .seconds(8))
            if request.louderLater > 0 { return .demo(bass: 0) }
            turn += 1
            return .demo(bass: [8, -4, 12][turn % 3], change: turn == 2 ? 2 : 0.1)
        }
    }

    extension Reading {
        fileprivate static func demo(bass: Double, change: Double = 0) -> Reading {
            let levels = Band.all.enumerated().map { i, band in
                Taste.balanced.target(at: band.center) + (band.group == .bass ? bass : 0)
                    + (i.isMultiple(of: 2) ? 1.5 : -1.5)
            }
            return Reading(
                levels: levels, counted: levels.map { _ in true },
                steadiness: .init(loudness: 1, groups: [change, 0.1, 0.1]))
        }
    }
#endif
