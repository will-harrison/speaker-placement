import Foundation

/// The phone's sound system didn't answer in time.
public struct Stuck: Error, Equatable {
    /// What it was doing, such as "turning on the microphone".
    public let step: String

    /// What to do, then where it stopped, so a report says which call it was.
    public var message: String {
        "The phone didn't get its microphone and speaker ready. If you're on a call, or another app is using the microphone, end that and try again. If it happens again, close this app and open it again. It was \(step)."
    }
}

/// Runs a call that may block on `queue`, and waits for it only so long. Cancelling stops the wait
/// at once. The call itself can't be interrupted, so its answer is dropped if it comes too late.
public func away<Answer: Sendable>(
    _ step: String, on queue: DispatchQueue, limit: Double = 5, _ work: @escaping @Sendable () throws -> Answer
) async throws -> Answer {
    let wait = Wait<Answer>()
    return try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { continuation in
            guard wait.begin(continuation) else { return }
            queue.async { if !wait.isOver { wait.end(Result(catching: work)) } }
            DispatchQueue.global().asyncAfter(deadline: .now() + limit) { wait.end(.failure(Stuck(step: step))) }
        }
    } onCancel: {
        wait.end(.failure(CancellationError()))
    }
}

/// Ends once, with whatever comes first.
private final class Wait<Answer: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Answer, any Error>?
    private var over = false

    var isOver: Bool { lock.withLock { over } }

    /// False when it was cancelled before it began.
    func begin(_ new: CheckedContinuation<Answer, any Error>) -> Bool {
        let late = lock.withLock {
            if !over { continuation = new }
            return over
        }
        if late { new.resume(throwing: CancellationError()) }
        return !late
    }

    func end(_ result: Result<Answer, any Error>) {
        let waiting = lock.withLock {
            defer { (over, continuation) = (true, nil) }
            return continuation
        }
        waiting?.resume(with: result)
    }
}

/// Lets a sound start until it's stopped, and never after. A start that was stuck during the stop
/// is stopped the moment it gets through.
public final class StartGate: @unchecked Sendable {
    private let turn = NSLock()
    private let flag = NSLock()
    private var stopped = false

    public init() {}

    public func start<Answer>(_ work: () throws -> Answer) throws -> Answer {
        // Before the turn too, so nobody waits behind a start that is stuck.
        try check()
        return try turn.withLock {
            try check()
            return try work()
        }
    }

    private func check() throws {
        if flag.withLock({ stopped }) { throw CancellationError() }
    }

    /// Never waits. `work` runs elsewhere, as soon as no start is going on.
    public func stop(_ work: @escaping @Sendable () -> Void) {
        flag.withLock { stopped = true }
        DispatchQueue.global(qos: .userInteractive).async { [turn] in turn.withLock(work) }
    }
}
