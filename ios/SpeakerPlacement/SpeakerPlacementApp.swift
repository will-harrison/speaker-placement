import SwiftUI

@main
struct SpeakerPlacementApp: App {
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if model.saved.settings.warningRead { RoomsView() } else { WarningView() }
            }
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
