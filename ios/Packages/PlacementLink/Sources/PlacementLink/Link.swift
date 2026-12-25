import Foundation
import Network
import Observation
import PlacementCore

/// The connection between the device at the seat and the one that starts the test.
///
/// It stays on the local Wi-Fi, and both ends must hold the invitation's key. Apple's shared-key
/// TLS stops at version 1.2, which is enough here: the key is 256 random bits, never typed and never
/// reused, so there is no key exchange for a quantum computer to break (D12).
@MainActor
public final class Link {
    private static let service = "_speakerplace._tcp"
    /// Each end hears from the other every second, so this long without a word means it's gone.
    /// The UI tests allow more, because their machine can stand still for seconds.
    public static var patience = Duration.seconds(4)

    private let connection: NWConnection
    private let message: (Data) -> Void
    private var heard = ContinuousClock.now
    private var ended = false

    var isLost: Bool { ended || ContinuousClock.now - heard > Self.patience }

    /// - Parameter ready: called once the other end has proved that it holds the key.
    init(_ connection: NWConnection, ready: @escaping () -> Void, message: @escaping (Data) -> Void) {
        self.connection = connection
        self.message = message
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                print(ContinuousClock.now, "DBG conn", connection, state)
                switch state {
                case .ready: ready()
                case .failed, .cancelled: self?.ended = true
                default: break
                }
            }
        }
        connection.start(queue: .main)
        receive()
    }

    private func receive() {
        connection.receiveMessage { [weak self] data, _, _, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                print(ContinuousClock.now, "DBG recv", data?.count as Any, error as Any)
                guard let data, error == nil else { return self.ended = true }
                self.heard = .now
                self.message(data)
                self.receive()
            }
        }
    }

    func send(_ value: some Encodable) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        let kind = NWProtocolWebSocket.Metadata(opcode: .binary)
        connection.send(
            content: data, contentContext: .init(identifier: "message", metadata: [kind]), completion: .idempotent)
    }

    func close() { connection.cancel() }

    static func listener(_ invitation: Invitation) throws -> NWListener {
        let listener = try NWListener(using: parameters(invitation))
        listener.service = .init(name: invitation.name, type: service)
        return listener
    }

    static func connection(_ invitation: Invitation) -> NWConnection {
        NWConnection(
            to: .service(name: invitation.name, type: service, domain: "local.", interface: nil),
            using: parameters(invitation))
    }

    private static func parameters(_ invitation: Invitation) -> NWParameters {
        let tls = NWProtocolTLS.Options(), options = tls.securityProtocolOptions
        sec_protocol_options_set_min_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_set_max_tls_protocol_version(options, .TLSv12)
        sec_protocol_options_add_pre_shared_key(
            options, dispatch(invitation.key), dispatch(Data(invitation.name.utf8)))
        sec_protocol_options_append_tls_ciphersuite(
            options, tls_ciphersuite_t(rawValue: UInt16(TLS_PSK_WITH_AES_256_GCM_SHA384))!)
        let parameters = NWParameters(tls: tls)
        parameters.prohibitedInterfaceTypes = [.cellular]
        // Keeps messages whole, and refuses huge ones.
        let messages = NWProtocolWebSocket.Options()
        messages.maximumMessageSize = 100_000
        parameters.defaultProtocolStack.applicationProtocols.insert(messages, at: 0)
        return parameters
    }

    private static func dispatch(_ data: Data) -> __DispatchData {
        data.withUnsafeBytes { DispatchData(bytes: $0) } as __DispatchData
    }
}

/// The end at the seat. It shows its screen to the other device and passes on what that one asks.
@MainActor
@Observable
public final class Seat {
    public let invitation: Invitation
    /// Whether the other device is there now.
    public private(set) var joined = false
    /// iOS doesn't say why it blocks an app, but this is nearly always the local network permission.
    public private(set) var blocked = false
    @ObservationIgnored public var screen: SeatScreen {
        didSet { if screen != oldValue { link?.send(screen) } }
    }
    @ObservationIgnored private let act: (RemoteCommand) -> Void
    @ObservationIgnored private var listener: NWListener?
    @ObservationIgnored private var link: Link?
    /// Connected, but they haven't shown the key yet.
    @ObservationIgnored private var knocking: [Link] = []
    @ObservationIgnored private var watching: Task<Void, Never>?

    public init(_ invitation: Invitation, screen: SeatScreen, act: @escaping (RemoteCommand) -> Void) {
        self.invitation = invitation
        self.screen = screen
        self.act = act
    }

    public func open() {
        guard watching == nil else { return }
        listen()
        watching = Task { [weak self] in
            // Ends the moment it's cancelled: one more look would open the listener again.
            while (try? await Task.sleep(for: .milliseconds(500))) != nil { self?.look() }
        }
    }

    public func close() {
        print(ContinuousClock.now, "DBG seat close", link as Any, knocking.count)
        watching?.cancel()
        watching = nil
        listener?.cancel()
        listener = nil
        (knocking + [link].compactMap { $0 }).forEach { $0.close() }
        knocking = []
        link = nil
        joined = false
    }

    private func look() {
        if let link, link.isLost {
            link.close()
            self.link = nil
            joined = false
        }
        knocking.filter(\.isLost).forEach { $0.close() }
        knocking.removeAll(where: \.isLost)
        // iOS takes the listener away while the app is in the background.
        if listener == nil { listen() }
    }

    private func listen() {
        print(ContinuousClock.now, "DBG listen")
        guard let new = try? Link.listener(invitation) else { return }
        new.stateUpdateHandler = { [weak self, weak new] state in
            MainActor.assumeIsolated {
                print(ContinuousClock.now, "DBG listener", state)
                guard let self, self.listener === new else { return }
                switch state {
                case .ready: self.blocked = false
                case .waiting: self.blocked = true
                case .failed:
                    self.blocked = true
                    self.listener = nil
                default: break
                }
            }
        }
        new.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.greet(connection) }
        }
        listener = new
        new.start(queue: .main)
    }

    private func greet(_ connection: NWConnection) {
        print(ContinuousClock.now, "DBG greet", connection, "watching", watching != nil, "listener", listener as Any)
        // A few at a time, so a stranger on the Wi-Fi can't fill the memory.
        guard knocking.count < 4 else { return connection.cancel() }
        weak var guest: Link?
        let new = Link(connection) { [weak self] in
            guard let self, let guest else { return }
            self.knocking.removeAll { $0 === guest }
            self.link?.close()
            self.link = guest
            self.joined = true
            guest.send(self.screen)
        } message: { [weak self] data in
            guard let self, let guest, self.link === guest,
                let command = try? JSONDecoder().decode(RemoteCommand.self, from: data)
            else { return }
            if command != .alive { self.act(command) }
            guest.send(self.screen)
        }
        guest = new
        knocking.append(new)
    }
}

/// The end that starts the test. It looks for the seat again whenever it loses it.
@MainActor
@Observable
public final class Remote {
    /// What the seat shows, or nothing while it's out of reach.
    public private(set) var screen: SeatScreen?
    @ObservationIgnored private let invitation: Invitation
    @ObservationIgnored private var link: Link?
    @ObservationIgnored private var watching: Task<Void, Never>?

    public init(_ invitation: Invitation) { self.invitation = invitation }

    public func open() {
        guard watching == nil else { return }
        watching = Task { [weak self] in
            while !Task.isCancelled {
                self?.look()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    public func close() {
        watching?.cancel()
        watching = nil
        link?.close()
        link = nil
        screen = nil
    }

    public func send(_ command: RemoteCommand) { link?.send(command) }

    private func look() {
        if link?.isLost ?? true {
            link?.close()
            screen = nil
            link = Link(Link.connection(invitation), ready: {}) { [weak self] data in
                if let new = try? JSONDecoder().decode(SeatScreen.self, from: data) { self?.screen = new }
            }
        }
        send(.alive)
    }
}
