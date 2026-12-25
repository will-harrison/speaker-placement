import PlacementCore
import SwiftUI

@main
struct SpeakerPlacementApp: App {
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            SwiftUI.Group {
                // Nothing comes before the warning, not even another device's invitation.
                if let invitation = model.invitation, model.saved.settings.warningRead {
                    RemoteView(invitation).id(invitation.name)
                } else {
                    NavigationStack {
                        if model.saved.settings.warningRead { RoomsView() } else { WarningView() }
                    }
                }
            }
            .onOpenURL { if let invitation = Invitation(link: $0) { model.invitation = invitation } }
            .environment(model)
            .font(.words())
            .foregroundStyle(Theme.text)
            .tint(Theme.tint)
            .alert(
                "Something went wrong",
                isPresented: Binding(get: { model.saveError != nil }, set: { _ in model.saveError = nil })
            ) {
                Button("OK") {}
            } message: {
                Text(model.saveError ?? "")
            }
        }
    }
}
