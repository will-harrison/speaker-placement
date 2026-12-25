import Foundation
import Testing

@testable import PlacementCore

/// SPEC.md section 15 and H12: only a device that was shown the code can take part.
@Suite struct SecondDeviceTests {
    @Test("An invitation comes back whole from its link, and each one is new")
    func link() {
        let invitation = Invitation()
        #expect(Invitation(link: invitation.link) == invitation)
        #expect(invitation.key.count == 32)
        #expect(Invitation().key != invitation.key)
        #expect(Invitation().name != invitation.name)
    }

    @Test(
        "Any other link is refused",
        arguments: [
            "https://example.com/join/" + String(repeating: "a", count: 96),
            "speakerplacement://other/" + String(repeating: "a", count: 96),
            "speakerplacement://join/",
            "speakerplacement://join/" + String(repeating: "a", count: 95),
            "speakerplacement://join/" + String(repeating: "a", count: 97),
            "speakerplacement://join/" + String(repeating: "g", count: 96),
            "speakerplacement://join/" + String(repeating: "+a", count: 48),
            "speakerplacement://join/" + String(repeating: "é", count: 96),
        ])
    func otherLinks(link: String) throws { #expect(Invitation(link: try #require(URL(string: link))) == nil) }

    @Test("Commands and screens come back whole")
    func messages() throws {
        let commands: [RemoteCommand] = [.alive, .start, .stop, .skipCheck, .ready, .pick(UUID())]
        for command in commands {
            #expect(try JSONDecoder().decode(RemoteCommand.self, from: JSONEncoder().encode(command)) == command)
        }
        let screen = SeatScreen(
            title: "Spot 1", step: "Finished", number: 78, unit: "out of 100", headline: nil, lines: ["Bass: even"],
            presses: [.init("Next: Spot 2", .pick(UUID()))], busy: false,
            spots: [.init(id: UUID(), title: "Spot 1", score: 78), .init(id: UUID(), title: "Spot 2", score: nil)])
        #expect(try JSONDecoder().decode(SeatScreen.self, from: JSONEncoder().encode(screen)) == screen)
    }
}
