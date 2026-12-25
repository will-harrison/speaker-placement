import PlacementCore
import PlacementLink
import SwiftUI

/// Starts and stops the test on the device at the seat, and shows what that one shows.
struct RemoteView: View {
    @Environment(AppModel.self) private var model
    @State private var remote: Remote

    init(_ invitation: Invitation) { _remote = State(initialValue: Remote(invitation)) }

    var body: some View {
        let screen = remote.screen ?? Self.looking
        StepScreen(screen: screen, close: { model.invitation = nil }, press: { remote.send($0) }) {
            ScreenWords(screen: screen)
            if !screen.spots.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Heading("Pick a spot")
                    ForEach(screen.spots) { spot in
                        Button {
                            remote.send(.pick(spot.id))
                        } label: {
                            SpotRow(spot: spot)
                        }.buttonStyle(.plain)
                    }
                }
            }
        } more: {
        }
        .onAppear {
            // A locked device can't stop the sound.
            UIApplication.shared.isIdleTimerDisabled = true
            remote.open()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            remote.close()
        }
    }

    private static let looking = SeatScreen(
        title: "Other device", step: "Not connected",
        headline: "Looking for the device at your seat",
        lines: [
            "Keep the test open on it, with both devices on the same Wi-Fi.",
            "If your device asked about your local network, allow it in Settings, under Privacy & Security.",
            "If a sound was playing, it stops by itself within about 5 seconds.",
        ])
}

private struct SpotRow: View {
    let spot: SeatScreen.Spot

    var body: some View {
        HStack {
            Text(spot.title).foregroundStyle(Theme.tint).frame(maxWidth: .infinity, alignment: .leading)
            if let score = spot.score {
                Text("\(score)").font(.number(.title3, bold: true))
                Text("out of 100").font(.words(.footnote)).foregroundStyle(Theme.quiet)
            } else {
                Text("Not measured").font(.words(.footnote)).foregroundStyle(Theme.quiet)
            }
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
