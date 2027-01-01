import Foundation
import Testing

@testable import PlacementCore

/// H14: the phone's sound system can block for as long as it likes. The app never waits for it
/// longer than a few seconds, Stop always works, and no sound starts after it.
///
/// The stuck calls here stay stuck until their test ends. So an answer before that is the proof, and
/// no clock is needed: on a busy test machine every wait takes longer.
@Suite(.timeLimit(.minutes(5))) struct StuckTests {
    private let queue = DispatchQueue(label: "test")

    /// Blocks its thread, like a sound call that doesn't come back.
    private final class Block: @unchecked Sendable {
        private let gate = DispatchSemaphore(value: 0)
        func wait() { gate.wait() }
        func open() { gate.signal() }
    }

    /// What happened, in order.
    private final class Log: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []
        var all: [String] { lock.withLock { kept } }
        func add(_ word: String) { lock.withLock { kept.append(word) } }
        func wait(for count: Int) async throws {
            while all.count < count { try await Task.sleep(for: .milliseconds(10)) }
        }
    }

    @Test("An answer, or a refusal, comes back as it is")
    func answers() async throws {
        #expect(try await away("adding", on: queue) { 1 + 1 } == 2)
        await #expect(throws: Problem.noSpeaker) {
            try await away("looking", on: queue) { throw Problem.noSpeaker }
        }
    }

    @Test("A call that never comes back is given up, and the message says which one it was")
    func givesUp() async throws {
        let block = Block()
        defer { block.open() }
        let error = await #expect(throws: Stuck.self) {
            try await away("turning on the microphone", on: queue, limit: 0.3) { block.wait() }
        }
        #expect(try #require(error).message.hasSuffix("It was turning on the microphone."))
    }

    @Test("Stop works at once while a call is stuck")
    func stops() async throws {
        let block = Block()
        defer { block.open() }
        let task = Task { try await away("starting", on: queue, limit: 600) { block.wait() } }
        try await Task.sleep(for: .milliseconds(100))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test("A call still waiting its turn when it's given up never runs")
    func skips() async throws {
        let block = Block(), log = Log()
        queue.async { block.wait() }
        await #expect(throws: Stuck.self) { try await away("playing", on: queue, limit: 0.2) { log.add("played") } }
        block.open()
        queue.sync {}
        #expect(log.all.isEmpty)
    }

    @Test("Nothing starts after a stop")
    func noLateStart() async throws {
        let gate = StartGate(), log = Log()
        try gate.start { log.add("first") }
        gate.stop { log.add("stopped") }
        #expect(throws: CancellationError.self) { try gate.start { log.add("late") } }
        try await log.wait(for: 2)
        #expect(log.all == ["first", "stopped"])
    }

    @Test("A start that was stuck during the stop is stopped the moment it gets through")
    func stuckStart() async throws {
        let gate = StartGate(), block = Block(), log = Log()
        queue.async {
            try? gate.start {
                log.add("starting")
                block.wait()
                log.add("started late")
            }
        }
        try await log.wait(for: 1)
        // Comes back at once, though the start is still stuck.
        gate.stop { log.add("stopped") }
        #expect(log.all == ["starting"])
        #expect(throws: CancellationError.self) { try gate.start { log.add("next") } }
        block.open()
        try await log.wait(for: 3)
        #expect(log.all == ["starting", "started late", "stopped"])
    }
}
