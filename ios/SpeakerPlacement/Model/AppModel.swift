import Foundation
import Observation
import PlacementCore
import PlacementLink

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    var saved: Saved { didSet { save() } }
    /// Why the last change couldn't be saved.
    var saveError: String?
    /// The first choice on the main screen. Going back to one device ends the connection.
    var twoDevices = false { didSet { if !twoDevices { leaveSeat() } } }
    /// Set while this is the device at the seat and another one can start the test.
    private(set) var seat: Seat?
    /// The device at the seat, while this one is the other device.
    var invitation: Invitation? { didSet { if invitation != nil { leaveSeat() } } }

    /// Plays the test sound and listens. The UI tests put a pretend room in its place.
    let audio: any TestAudio
    private let file: URL?

    private init() {
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demo") {
                audio = DemoAudio()
                Link.patience = .seconds(30)
                file = nil
                saved = Saved()
                return
            }
        #endif
        audio = SpeakerAudio()
        let url = URL.applicationSupportDirectory.appending(path: "saved.json")
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        file = url
        saved = Saved.load(from: url)
    }

    private func save() {
        guard let file else { return }
        do {
            try saved.write(to: file)
        } catch {
            saveError = "Your last change couldn't be saved: \(error.localizedDescription)"
        }
    }

    /// What the other device shows while no test is open at the seat.
    static let noTest = SeatScreen(
        title: "Connected", step: "No test open yet",
        lines: [
            "On the device at your seat, open a room and tap the button to measure a spot.",
            "Then you can start every test from here.",
        ])

    func takeSeat() {
        guard seat == nil else { return }
        seat = Seat(newInvitation(), screen: Self.noTest)
        seat?.open()
    }

    private func leaveSeat() {
        seat?.close()
        seat = nil
    }

    private func newInvitation() -> Invitation {
        #if DEBUG
            // The UI tests are the other device, and can't scan a code.
            if let link = UserDefaults.standard.string(forKey: "invitation").flatMap(URL.init(string:)),
                let known = Invitation(link: link)
            {
                return known
            }
        #endif
        return Invitation()
    }

    func room(_ id: UUID) -> Room? { saved.rooms.first { $0.id == id } }

    func change(_ id: UUID, _ edit: (inout Room) -> Void) {
        guard let index = saved.rooms.firstIndex(where: { $0.id == id }) else { return }
        edit(&saved.rooms[index])
    }

    func keep(_ reading: Reading, microphone: String, spot: UUID, room: UUID) {
        change(room) { room in
            guard let index = room.spots.firstIndex(where: { $0.id == spot }) else { return }
            room.spots[index].reading = reading
            room.spots[index].microphone = microphone
        }
    }

    /// Removes a spot and the other angles of it.
    func remove(_ spot: UUID, from room: UUID) {
        change(room) { $0.spots.removeAll { $0.id == spot || $0.angleOf == spot } }
    }
}
