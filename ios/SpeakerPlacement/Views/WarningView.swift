import SwiftUI

/// What the app will play, before it can play anything. Opens first, and again from Settings.
struct WarningView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                Text("This app plays sound out loud, from your speaker.").font(.words(.title3, bold: true))
                Text(
                    "It's a soft, steady hiss, like rain, for 7 to 10 seconds at a time. It fades in and out, and it never plays until you press Start."
                )
            }
            Section {
                Text(
                    "If you have a sensory, neurological or seizure condition, please stay in Comfortable mode and hear the sound check first. You can start a test and leave the room before it plays."
                )
                Text(
                    "Triggers are different for everyone, so no app can promise to be safe for every condition. If sound or screens can set off seizures for you, ask your doctor before using this one."
                )
            } header: {
                Heading("If sound can be hard for you")
            }
            Section {
                Label("Take pets out of the room. They hear more than we do.", systemImage: "pawprint")
                Label("Don't use headphones or earbuds. The sound is meant for a room.", systemImage: "headphones")
                Label("Start with your speaker's volume low.", systemImage: "speaker.wave.1")
            } header: {
                Heading("Before you start")
            }
            Section {
                ModeChoice()
            } header: {
                Heading("How the app should behave")
            }
            Section {
                Toggle("Use the OpenDyslexic font", isOn: $model.saved.settings.openDyslexic)
                NavigationLink("What you'll hear") { GuideView() }
            }
            if !model.saved.settings.warningRead {
                BigButton(title: "I've read this, continue") { model.saved.settings.warningRead = true }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
        .screen("Before any sound")
    }
}

/// Comfortable or Standard.
struct ModeChoice: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ChoiceRow(
            title: "Comfortable", note: "Quieter, with a slow fade and 30 seconds to get ready",
            picked: model.saved.settings.comfortable
        ) { model.saved.settings.comfortable = true }
        ChoiceRow(
            title: "Standard", note: "Louder, with a quick fade and 10 seconds to get ready",
            picked: !model.saved.settings.comfortable
        ) { model.saved.settings.comfortable = false }
    }
}
