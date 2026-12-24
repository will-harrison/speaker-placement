import Foundation
import Testing

@testable import PlacementCore

/// SPEC.md section 14: updates never cost you your rooms.
@Suite struct SavedTests {
    private let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
    private var file: URL { folder.appending(path: "saved.json") }

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    @Test("What is saved comes back whole")
    func roundTrip() throws {
        var saved = Saved()
        saved.rooms = [Room(name: "Living room", spotCount: 6)]
        saved.rooms[0].spots[0].reading = made(bass: 3)
        saved.settings.calibrations["UMIK-1"] = try Calibration(text: "20 1\n2000 0")
        try saved.write(to: file)
        #expect(Saved.load(from: file) == saved)
    }

    @Test("The first version's file loads whole. Add a sample per version; never edit an old one")
    func firstVersion() throws {
        let sample = """
            {"rooms":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"Living room","taste":"voices","canEQ":true,
            "spots":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964F0","name":"Bookshelf","angle":"seat"},
            {"id":"6F9619FF-8B86-D011-B42D-00C04FC964F1","name":"Bookshelf","angle":"wall","angleOf":"6F9619FF-8B86-D011-B42D-00C04FC964F0"}]}],
            "settings":{"comfortable":false,"openDyslexic":true,"warningRead":true,"calibrations":{}}}
            """
        try Data(sample.utf8).write(to: file)
        let saved = Saved.load(from: file)
        #expect(saved.rooms.first?.spots.count == 2 && saved.rooms.first?.taste == .voices)
        #expect(saved.settings.warningRead && saved.settings.wait == 10)
    }

    @Test("A file that can't be read is kept, never saved over", arguments: ["", "{\"rooms\":7}", "not json"])
    func unreadable(text: String) throws {
        try Data(text.utf8).write(to: file)
        #expect(Saved.load(from: file) == Saved())
        try Saved().write(to: file)
        let kept = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.contains("unreadable") }
        #expect(try kept.map { try String(contentsOf: $0, encoding: .utf8) } == [text])
    }

    @Test("No file yet is a fresh start, in Comfortable mode")
    func fresh() {
        let saved = Saved.load(from: file)
        #expect(saved.rooms.isEmpty && saved.settings.comfortable && !saved.settings.warningRead)
        #expect(saved.settings.wait == 30 && saved.settings.level < -20)
    }

    @Test("Other angles of a spot never count as places to go between")
    func angles() {
        var room = Room(name: "Den", spotCount: 2)
        room.spots[0].reading = made(bass: -4)
        room.spots[1].reading = made(bass: 8)
        #expect(room.placement.blend != nil)
        room.spots[1].angle = .wall
        room.spots[1].angleOf = room.spots[0].id
        #expect(room.placement.blend == nil && room.placement.ranking.count == 2)
    }
}
