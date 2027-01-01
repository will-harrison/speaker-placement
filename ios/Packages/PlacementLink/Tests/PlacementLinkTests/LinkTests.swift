import Foundation
import Network
import PlacementCore
import Testing

@testable import PlacementLink

/// SPEC.md section 15, H11 and H12, over a real local connection.
@MainActor
@Suite(.serialized) struct LinkTests {
    /// The seat, and what it was asked to do.
    @MainActor private final class Room {
        var asked: [RemoteCommand] = []
        let invitation = Invitation()
        lazy var seat = Seat(invitation, screen: SeatScreen(title: "Spot 1", step: "")) { [unowned self] in
            asked.append($0)
        }
        init() { seat.open() }
    }

    private func soon(_ seconds: Double = 10, _ happens: () -> Bool) async -> Bool {
        let end = ContinuousClock.now + .seconds(seconds)
        while !happens(), ContinuousClock.now < end { try? await Task.sleep(for: .milliseconds(50)) }
        return happens()
    }

    @Test("The other device sees the seat's screen, and the seat does what it asks")
    func together() async {
        let room = Room(), remote = Remote(room.invitation)
        defer { [room.seat.close, remote.close].forEach { $0() } }
        remote.open()
        #expect(await soon { room.seat.joined && remote.screen?.title == "Spot 1" })
        room.seat.screen.title = "Spot 2"
        #expect(await soon { remote.screen?.title == "Spot 2" })
        remote.send(.start)
        #expect(await soon { room.asked == [.start] })
        room.seat.screen.lines = (0..<500).map { "Line \($0) " + String(repeating: "x", count: 100) }
        #expect(await soon { remote.screen?.lines.count == 500 })
    }

    @Test("Between tests the other device's presses do nothing, then or later")
    func between() async throws {
        let seat = Seat(Invitation(), screen: SeatScreen(title: "Waiting", step: ""))
        let remote = Remote(seat.invitation)
        defer { [seat.close, remote.close].forEach { $0() } }
        seat.open()
        remote.open()
        #expect(await soon { seat.joined && remote.screen?.title == "Waiting" })
        remote.send(.start)
        try await Task.sleep(for: .milliseconds(500))
        var asked: [RemoteCommand] = []
        seat.act = { asked.append($0) }
        seat.screen.title = "Spot 1"
        #expect(await soon { remote.screen?.title == "Spot 1" })
        #expect(asked.isEmpty)
        remote.send(.start)
        #expect(await soon { asked == [.start] })
        seat.act = nil
        remote.send(.stop)
        try await Task.sleep(for: .milliseconds(500))
        #expect(asked == [.start])
    }

    @Test("H12: a device with another key sees nothing and can't do anything")
    func stranger() async throws {
        let room = Room(), guest = Remote(room.invitation)
        // It knows the seat's name, which anyone on the Wi-Fi can see, but not the key.
        let link = room.invitation.link.absoluteString.dropLast(64) + String(repeating: "0", count: 64)
        let wrongKey = try #require(URL(string: String(link)))
        let stranger = Remote(try #require(Invitation(link: wrongKey)))
        defer { [room.seat.close, guest.close, stranger.close].forEach { $0() } }
        stranger.open()
        for _ in 0..<12 {
            stranger.send(.start)
            try await Task.sleep(for: .milliseconds(500))
            #expect(stranger.screen == nil && !room.seat.joined)
        }
        guest.open()
        #expect(await soon { guest.screen != nil && room.seat.joined })
        #expect(room.asked.isEmpty)
    }

    @Test("H12: without any key, nothing gets through")
    func plain() async throws {
        let room = Room()
        defer { room.seat.close() }
        var ready = false
        let plain = NWConnection(
            to: .service(name: room.invitation.name, type: "_speakerplace._tcp", domain: "local.", interface: nil),
            using: .tls)
        plain.stateUpdateHandler = { state in MainActor.assumeIsolated { if case .ready = state { ready = true } } }
        plain.start(queue: .main)
        #expect(await !soon(5) { ready || room.seat.joined })
        plain.cancel()
    }

    @Test("H11: the seat notices within 5 seconds that the other device went quiet")
    func quiet() async {
        let room = Room()
        defer { room.seat.close() }
        // Connected, and then never says a word, like a device that was locked or went out of range.
        let silent = Link(Link.connection(room.invitation), ready: {}, message: { _ in })
        #expect(await soon { room.seat.joined })
        let since = ContinuousClock.now
        #expect(await soon { !room.seat.joined })
        #expect(ContinuousClock.now - since < .seconds(5))
        silent.close()
    }

    @Test("Each end notices when the other leaves, and they find each other again")
    func again() async {
        let room = Room()
        let first = Remote(room.invitation), second = Remote(room.invitation)
        defer { [room.seat.close, first.close, second.close].forEach { $0() } }
        first.open()
        #expect(await soon { room.seat.joined })
        first.close()
        #expect(await soon { !room.seat.joined })
        second.open()
        #expect(await soon { second.screen != nil })
        room.seat.close()
        #expect(await soon { second.screen == nil })
        room.seat.open()
        #expect(await soon(15) { second.screen != nil })
    }

    @Test("H12: once a seat closes, its code doesn't work any more, whenever that is")
    func closed() async throws {
        let rooms = (0..<10).map { _ in Room() }
        // The seats look around twice a second. This closes them just then, too.
        for room in rooms {
            try await Task.sleep(for: .milliseconds(50))
            room.seat.close()
        }
        let remotes = rooms.map { Remote($0.invitation) }
        defer { remotes.forEach { $0.close() } }
        remotes.forEach { $0.open() }
        #expect(await !soon(6) { remotes.contains { $0.screen != nil } })
    }

    @Test("The connection uses 256-bit encryption with the shared key")
    func strength() async throws {
        let room = Room()
        defer { room.seat.close() }
        let connection = Link.connection(room.invitation)
        var ready = false
        let link = Link(connection, ready: { ready = true }, message: { _ in })
        defer { link.close() }
        #expect(await soon { ready })
        let tls = try #require(
            connection.metadata(definition: NWProtocolTLS.definition) as? NWProtocolTLS.Metadata)
        #expect(
            sec_protocol_metadata_get_negotiated_tls_ciphersuite(tls.securityProtocolMetadata).rawValue
                == UInt16(TLS_PSK_WITH_AES_256_GCM_SHA384))
    }
}
