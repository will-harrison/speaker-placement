import PlacementCore
import SwiftUI

/// One measurement, from getting ready to the result. Every step keeps the same places on the screen.
struct MeasureView: View {
    private enum Phase: Equatable {
        case ready, waiting(Int), listening, playing, checked, failed(Problem), done
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    let room: UUID
    @State private var spot: Spot
    /// The sound check: the same hiss, 10 dB quieter, with nothing kept.
    @State private var checking = false
    @State private var phase = Phase.ready
    @State private var running: Task<Void, Never>?
    @State private var route = Route()

    init(room: UUID, first: Spot) {
        self.room = room
        _spot = State(initialValue: first)
    }

    private var settings: AppSettings { model.saved.settings }
    private var busy: Bool { running != nil }

    var body: some View {
        VStack(spacing: 0) {
            // The title scrolls too: at the largest text sizes it would leave no room for the rest.
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        Text(checking ? "Sound check" : spot.title).font(.heading(.title3)).accessibilityAddTraits(
                            .isHeader)
                        Spacer()
                        if !busy { Button("Close") { dismiss() }.frame(minHeight: 44) }
                    }
                    .frame(minHeight: 44)
                    Text(step).font(.words(.subheadline)).foregroundStyle(Theme.quiet)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    content.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 20)
                }
            }
            actions.fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 640)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .overlay {
            // Over everything, so a tap anywhere stops the sound. VoiceOver has the Stop button.
            if busy { Color.clear.contentShape(Rectangle()).onTapGesture { stop() }.accessibilityHidden(true) }
        }
        .accessibilityAction(.magicTap) { if busy { stop() } }
        .transaction { $0.animation = nil }
        .font(.words())
        .foregroundStyle(Theme.text)
        .onAppear {
            checking = model.room(room)?.measured.isEmpty ?? false
            UIApplication.shared.isIdleTimerDisabled = true
            model.audio.open()
        }
        .onDisappear {
            stop()
            UIApplication.shared.isIdleTimerDisabled = false
            model.audio.close()
        }
        .onChange(of: scenePhase) { _, now in if now == .background { stop() } }
        .task {
            // Speakers connect and volumes change while this screen is open.
            while !Task.isCancelled {
                if !busy { route = model.audio.route(microphone: settings.microphone) }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var step: String {
        switch phase {
        case .ready: "Step 1 of 4: get ready"
        case .waiting: "Step 2 of 4: time to get away"
        case .listening: "Step 3 of 4: listening to the quiet room"
        case .playing: "Step 4 of 4: playing the hiss"
        case .checked, .done: "Finished"
        case .failed: "Stopped"
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .ready: ready
        case .waiting(let seconds):
            VStack(alignment: .leading, spacing: 12) {
                Text("\(seconds)").font(.bigNumber).accessibilityLabel("\(seconds) seconds left")
                Text("The hiss starts after this. You can leave the room now.")
                Text("Tap anywhere to stop.").foregroundStyle(Theme.quiet)
            }
        case .listening:
            VStack(alignment: .leading, spacing: 12) {
                Text("Please keep quiet").font(.words(.title2, bold: true))
                Text("The hiss is next. Tap anywhere to stop.")
            }
        case .playing:
            VStack(alignment: .leading, spacing: 12) {
                Text("Playing").font(.words(.title2, bold: true))
                Text("Tap anywhere to stop the sound.")
            }
        case .checked:
            VStack(alignment: .leading, spacing: 12) {
                Text("The volume is right").font(.words(.title2, bold: true))
                Text(
                    "Leave the volume and the speaker's sound settings as they are from here on. The real test is about twice as loud as this."
                )
            }
        case .failed(let problem):
            Text(problem.message).font(.words(.title3))
        case .done: result
        }
    }

    private var ready: some View {
        VStack(alignment: .leading, spacing: 18) {
            if checking {
                Text(
                    "First, the same hiss at half the loudness. It shows whether your volume is right, and what the sound is like."
                )
            } else {
                Text(
                    "Put the speaker at \(spot.name), \(spot.angle.words). Leave the phone at your seat, with nothing over its microphone."
                )
                Text(
                    "Sitting where you listen is the most accurate. Leaving is fine too, if you do the same for every spot."
                )
            }
            VStack(alignment: .leading, spacing: 10) {
                Label(route.speaker.map { "Plays on: \($0)" } ?? Problem.noSpeaker.message, systemImage: "hifispeaker")
                    .foregroundStyle(route.speaker == nil ? Theme.stop : Theme.text)
                if route.speaker != nil {
                    Text("Make sure that's a speaker, not headphones or earbuds.").font(.words(.footnote))
                        .foregroundStyle(Theme.quiet)
                }
                Menu {
                    ForEach(route.microphones) { mic in
                        Button(mic.name) {
                            model.saved.settings.microphone = mic.builtIn ? nil : mic.id
                            route = model.audio.route(microphone: settings.microphone)
                        }
                    }
                } label: {
                    Label("Listens with: \(route.microphone?.name ?? "this device")", systemImage: "mic").frame(
                        minHeight: 44)
                }
                if route.volume > 0.6 {
                    Label(
                        "Your volume is high, at \(Int(route.volume * 100))%. Turn it down to half before you start.",
                        systemImage: "speaker.wave.3")
                }
            }
            Picker(
                "Wait before the sound",
                selection: Binding(get: { settings.wait }, set: { model.saved.settings.chosenWait = $0 })
            ) {
                ForEach([5, 10, 30, 60], id: \.self) { Text("\($0) seconds").tag($0) }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(minHeight: 44)
            .accessibilityLabel("Wait before the sound")
            Text(
                "After you press Start, the app waits that long, then plays a soft hiss for about \(settings.comfortable ? 9 : 7) seconds."
            )
            // Not beside Start: at the largest text sizes the two would fill half the screen.
            if checking { Button("Skip the sound check") { checking = false }.frame(minHeight: 44) }
        }
    }

    @ViewBuilder private var result: some View {
        if let room = model.room(room), let index = room.measured.firstIndex(where: { $0.id == spot.id }) {
            let score = room.placement.scores[index]
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(Int(score.total.rounded()))").font(.bigNumber)
                    Text("out of 100")
                }
                .accessibilityElement(children: .combine)
                ForEach(PlacementCore.Group.allCases, id: \.self) { Text("\($0.name): \(score.words($0))") }
                if let doubt = room.measured[index].reading?.doubt { Text(doubt) }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        VStack(spacing: 10) {
            switch phase {
            case .ready:
                BigButton(title: "Start") { start() }.disabled(route.speaker == nil).opacity(
                    route.speaker == nil ? 0.5 : 1)
            case .waiting, .listening, .playing:
                BigButton(title: "Stop", color: Theme.stop) { stop() }
            case .checked:
                BigButton(title: "Continue") {
                    checking = false
                    phase = .ready
                }
            case .failed:
                BigButton(title: "Try again") { phase = .ready }
            case .done:
                if let next = model.room(room)?.spots.first(where: { $0.reading == nil }) {
                    BigButton(title: "Next: \(next.title)") {
                        spot = next
                        phase = .ready
                    }
                }
                Button("See the results") { dismiss() }.font(.words(bold: true)).frame(minHeight: 44)
            }
        }
    }

    private func start() {
        let checking = checking
        let request = TestRequest(
            level: settings.level - (checking ? 10 : 0), fadeIn: settings.fadeIn, louderLater: checking ? 10 : 0,
            microphone: settings.microphone, calibration: route.microphone.flatMap { settings.calibrations[$0.name] })
        let microphone = route.microphone?.name ?? "This device"
        let wait = settings.wait
        running = Task {
            defer { running = nil }
            do {
                for left in stride(from: wait, to: 0, by: -1) {
                    phase = .waiting(left)
                    try await Task.sleep(for: .seconds(1))
                }
                let reading = try await model.audio.measure(request) {
                    phase = $0 == .listening ? .listening : .playing
                }
                try Task.checkCancellation()
                if checking {
                    phase = .checked
                } else {
                    model.keep(reading, microphone: microphone, spot: spot.id, room: room)
                    phase = .done
                }
            } catch let problem as Problem {
                phase = .failed(problem)
            } catch is CancellationError {
                phase = .ready
            } catch {
                phase = .failed(.interrupted)
            }
        }
    }

    private func stop() { running?.cancel() }
}
