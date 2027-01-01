import CoreImage.CIFilterBuiltins
import PlacementLink
import SwiftUI

/// Shows the code that lets another device start the test.
struct InviteView: View {
    @Environment(\.dismiss) private var dismiss
    let seat: Seat

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(
                        "This device stays at your seat, connected to your speaker. The other one starts and stops the test."
                    )
                    if seat.blocked {
                        Text(
                            "The other device can't reach this one yet. Turn on Wi-Fi, and allow Local Network for this app in Settings, under Privacy & Security."
                        )
                        .foregroundStyle(Theme.stop)
                    }
                }
                Section {
                    Text("1. Install this app on the other device, and join the same Wi-Fi.")
                    Text("2. Open its Camera, point it at this code and tap the link.")
                    if let code {
                        Image(decorative: code, scale: 1).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: 280).padding(16).background(.white, in: RoundedRectangle(cornerRadius: 14))
                            .frame(maxWidth: .infinity)
                            .accessibilityElement().accessibilityLabel("Code for the other device's camera")
                    }
                    ShareLink(item: seat.invitation.link) {
                        Label("Or send the link with AirDrop", systemImage: "square.and.arrow.up").frame(minHeight: 32)
                    }
                } header: {
                    Heading("Connect the other device")
                } footer: {
                    Text(
                        "Only a device with this code can connect. It works until you pick one device again or close the app."
                    )
                    .font(.words(.footnote))
                }
            }
            .screen("This one stays at my seat")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.font(.words()) }
            }
        }
        .font(.words())
        .foregroundStyle(Theme.text)
        // Locking would end the connection while the other device is being fetched.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private var code: CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(seat.invitation.link.absoluteString.utf8)
        filter.correctionLevel = "M"
        return filter.outputImage.flatMap { CIContext().createCGImage($0, from: $0.extent) }
    }
}
