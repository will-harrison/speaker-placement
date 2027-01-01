import SwiftUI

/// How the device that starts the test finds the one at the seat.
struct JoinView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("1. Put both devices on the same Wi-Fi.")
                    Text(
                        "2. On the device at your seat, open this app. Pick Two devices, then This one stays at my seat. It shows a code."
                    )
                    Text("3. On this device, open the Camera app and point it at that code.")
                    Text("4. Tap the link that shows up. It opens here, and you can start the test.")
                } header: {
                    Heading("Connect to the device at your seat")
                }
            }
            .screen("This one starts the test")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() }.font(.words()) }
            }
        }
        .font(.words())
        .foregroundStyle(Theme.text)
    }
}
