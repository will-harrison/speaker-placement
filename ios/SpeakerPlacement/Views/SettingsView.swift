import PlacementCore
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var route = Route()
    @State private var importing = false
    @State private var importProblem: String?

    var body: some View {
        @Bindable var model = model
        List {
            Section {
                ModeChoice()
            } header: {
                Heading("Sound and pace")
            }
            Section {
                NavigationLink("What you'll hear") { GuideView() }
                NavigationLink("Read the warning again") { WarningView() }
            }
            microphone
            Section {
                Toggle("Use the OpenDyslexic font", isOn: $model.saved.settings.openDyslexic)
                NavigationLink("Use it in other places") { FontHelpView() }
            } header: {
                Heading("Reading")
            }
            Section {
                Text(
                    "Sound is analyzed on this device and thrown away. Only the levels are kept. Nothing is sent, except scores and names to a second device you connect yourself."
                )
                .font(.words(.footnote)).foregroundStyle(Theme.quiet)
            } header: {
                Heading("Privacy")
            }
        }
        .screen("Settings")
        .task { await look() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, .text, .data]) { load($0) }
        .alert(
            "That file can't be used",
            isPresented: Binding(get: { importProblem != nil }, set: { _ in importProblem = nil })
        ) {
            Button("OK") {}
        } message: {
            Text(importProblem ?? "")
        }
    }

    @ViewBuilder private var microphone: some View {
        Section {
            ForEach(route.microphones) { mic in
                ChoiceRow(
                    title: mic.name, note: note(mic), picked: mic.id == route.microphone?.id
                ) {
                    model.saved.settings.microphone = mic.builtIn ? nil : mic.id
                    Task { await look() }
                }
            }
            if let mic = route.microphone, !mic.builtIn {
                RowButton(title: "Load its calibration file", symbol: "doc.badge.plus") { importing = true }
            }
        } header: {
            Heading("Microphone")
        } footer: {
            Text(
                "A USB measurement microphone shows up here when it's plugged in, and can use the calibration file it came with."
            )
            .font(.words(.footnote))
        }
    }

    private func look() async {
        if let now = try? await model.audio.route(microphone: model.saved.settings.microphone) { route = now }
    }

    private func note(_ mic: Microphone) -> String {
        if model.saved.settings.calibrations[mic.name] != nil { return "Calibrated" }
        return mic.builtIn ? "Good for comparing spots. Bass is an estimate" : "No calibration file yet"
    }

    private func load(_ result: Result<URL, any Error>) {
        guard let mic = route.microphone, case .success(let url) = result else { return }
        let open = url.startAccessingSecurityScopedResource()
        defer { if open { url.stopAccessingSecurityScopedResource() } }
        do {
            // Checked before it's read, so a huge file can't fill the memory.
            guard try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 <= 1_000_000 else {
                throw Calibration.Unreadable()
            }
            model.saved.settings.calibrations[mic.name] = try Calibration(
                text: String(contentsOf: url, encoding: .utf8))
        } catch {
            importProblem =
                "It should be the text file that came with your microphone, with a frequency and a level on each line."
        }
    }
}

/// How to use OpenDyslexic elsewhere, and how to go back.
private struct FontHelpView: View {
    var body: some View {
        List {
            part(
                "iPhone and iPad",
                [
                    "Apple doesn't let any font replace the one the system uses, so it can only be set app by app.",
                    "In the Kindle app, open a book, tap Aa, then Font, and pick OpenDyslexic.",
                    "To go back, pick the font you had before in the same place.",
                ])
            part(
                "Chrome on a computer",
                [
                    "Download the font from opendyslexic.org and install it.",
                    "Open Chrome's Settings, then Appearance, then Customize fonts.",
                    "Pick OpenDyslexic for Standard font.",
                    "To go back, pick Times New Roman there.",
                ])
            part(
                "Firefox on a computer",
                [
                    "Install the font, then open Firefox's Settings and find Fonts.",
                    "Pick OpenDyslexic, choose Advanced, and turn off \"Allow pages to choose their own fonts\".",
                    "To go back, turn that on again and pick Default.",
                ])
            part("This app", ["Turn the switch in Settings off and on. It changes everything at once."])
        }
        .screen("OpenDyslexic")
    }

    private func part(_ title: String, _ steps: [String]) -> some View {
        Section {
            ForEach(steps, id: \.self) { Text($0) }
        } header: {
            Heading(title)
        }
    }
}
