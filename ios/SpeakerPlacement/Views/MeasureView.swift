import PlacementCore
import PlacementLink
import SwiftUI

/// One measurement, from getting ready to the result. Every step keeps the same places on the screen.
struct MeasureView: View {
    private enum Phase: Equatable {
        case ready, waiting(Int), listening, playing, checked, failed(String), done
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
    /// What is connected, once the phone has said so.
    @State private var route: Route?
    /// Shown until then.
    @State private var looking = "Looking for your speaker."
    /// Set while another device can start the test.
    @State private var seat: Seat?
    @State private var inviting = false
    /// Started from the other device, so it stops when that one can't stop it any more.
    @State private var startedAway = false
    /// Why the running test was stopped, when nobody asked for it.
    @State private var stoppedBy: Problem?

    init(room: UUID, first: Spot) {
        self.room = room
        _spot = State(initialValue: first)
    }

    private var settings: AppSettings { model.saved.settings }
    private var busy: Bool { running != nil }

    var body: some View {
        StepScreen(screen: screen, close: { dismiss() }, press: { perform($0) }) {
            if phase == .ready { ready } else { ScreenWords(screen: screen) }
        } more: {
            if phase == .done {
                Button("See the results") { dismiss() }.font(.words(bold: true)).frame(minHeight: 44)
            }
        }
        .onAppear {
            checking = model.room(room)?.measured.isEmpty ?? false
            UIApplication.shared.isIdleTimerDisabled = true
            model.audio.open()
        }
        .onDisappear {
            stop()
            seat?.close()
            UIApplication.shared.isIdleTimerDisabled = false
            model.audio.close()
        }
        .onChange(of: scenePhase) { _, now in if now == .background { stop() } }
        .onChange(of: screen) { _, now in seat?.screen = now }
        .onChange(of: seat?.joined) { _, joined in
            if joined == true { inviting = false } else if busy, startedAway { stop(.remoteLost) }
        }
        .sheet(isPresented: $inviting) { if let seat { InviteView(seat: seat) } }
        .task {
            // Speakers connect and volumes change while this screen is open.
            while !Task.isCancelled {
                if !busy { await look() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// This screen in words, for here and for the other device.
    private var screen: SeatScreen {
        let room = model.room(room)
        var screen = SeatScreen(title: checking ? "Sound check" : spot.title, step: "", busy: busy)
        switch phase {
        case .ready:
            screen.step = "Step 1 of 4: get ready"
            screen.lines = [instruction, plays] + (loud.map { [$0] } ?? []) + [afterStart]
            if route?.speaker != nil { screen.presses = [.init("Start", .start)] }
            if checking { screen.presses.append(.init("Skip the sound check", .skipCheck)) }
        case .waiting(let seconds):
            screen.step = "Step 2 of 4: time to get away"
            screen.number = seconds
            screen.unit = seconds == 1 ? "second left" : "seconds left"
            screen.lines = ["The hiss starts after this. You can leave the room now.", "Tap anywhere to stop."]
        case .listening:
            screen.step = "Step 3 of 4: listening to the quiet room"
            screen.headline = "Please keep quiet"
            screen.lines = ["The hiss is next. Tap anywhere to stop."]
        case .playing:
            screen.step = "Step 4 of 4: playing the hiss"
            screen.headline = "Playing"
            screen.lines = ["Tap anywhere to stop the sound."]
        case .checked:
            screen.step = "Finished"
            screen.headline = "The volume is right"
            screen.lines = [
                "Leave the volume and the speaker's sound settings as they are from here on. The real test is about twice as loud as this."
            ]
            screen.presses = [.init("Continue", .ready)]
        case .failed(let message):
            screen.step = "Stopped"
            screen.lines = [message]
            screen.presses = [.init("Try again", .ready)]
        case .done:
            screen.step = "Finished"
            if let index = room?.measured.firstIndex(where: { $0.id == spot.id }),
                let score = room?.placement.scores[index]
            {
                screen.number = Int(score.total.rounded())
                screen.unit = "out of 100"
                screen.lines = PlacementCore.Group.allCases.map { "\($0.name): \(score.words($0))" }
                if let doubt = room?.measured[index].reading?.doubt { screen.lines.append(doubt) }
            }
            if let next = room?.spots.first(where: { $0.reading == nil }) {
                screen.presses = [.init("Next: \(next.title)", .pick(next.id))]
            }
        }
        if busy { screen.presses = [.init("Stop", .stop)] }
        // Only the other device lists the spots. Here they're one screen back.
        if seat != nil, !busy, !checking, let room { screen.spots = room.spotsWithScores }
        return screen
    }

    private var instruction: String {
        checking
            ? "First, the same hiss at half the loudness. It shows whether your volume is right, and what the sound is like."
            : "Put the speaker at \(spot.name), \(spot.angle.words)."
    }
    private var plays: String {
        guard let route else { return looking }
        return route.speaker.map { "Plays on: \($0)" } ?? Problem.noSpeaker.message
    }
    private var loud: String? {
        guard let route else { return nil }
        return route.volume > 0.6
            ? "Your volume is high, at \(Int(route.volume * 100))%. Turn it down to half before you start." : nil
    }
    private var afterStart: String {
        "After you press Start, the app waits \(settings.wait) seconds, then plays a soft hiss for about \(settings.comfortable ? 9 : 7) seconds."
    }

    private var ready: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(instruction)
            if !checking {
                Text("Leave the phone at your seat, with nothing over its microphone.")
                Text(
                    "Sitting where you listen is the most accurate. Leaving is fine too, if you do the same for every spot."
                )
            }
            VStack(alignment: .leading, spacing: 10) {
                Label(plays, systemImage: "hifispeaker")
                    .foregroundStyle(route != nil && route?.speaker == nil ? Theme.stop : Theme.text)
                if route?.speaker != nil {
                    Text("Make sure that's a speaker, not headphones or earbuds.").font(.words(.footnote))
                        .foregroundStyle(Theme.quiet)
                }
                Menu {
                    ForEach(route?.microphones ?? []) { mic in
                        Button(mic.name) {
                            model.saved.settings.microphone = mic.builtIn ? nil : mic.id
                            Task { await look() }
                        }
                    }
                } label: {
                    Label("Listens with: \(route?.microphone?.name ?? "this device")", systemImage: "mic").frame(
                        minHeight: 44)
                }
                if let loud { Label(loud, systemImage: "speaker.wave.3") }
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
            Text(afterStart)
            Button(seat?.joined == true ? "The other device is connected" : "Start it from another device") { invite() }
                .frame(minHeight: 44)
        }
    }

    private func invite() {
        if seat == nil {
            seat = Seat(model.newInvitation(), screen: screen) { perform($0, away: true) }
            seat?.open()
        }
        inviting = true
    }

    /// The other device's presses arrive late or twice, so each is checked against what is on now.
    private func perform(_ command: RemoteCommand, away: Bool = false) {
        switch command {
        case .stop: stop()
        case .start where phase == .ready && !busy && route?.speaker != nil:
            startedAway = away
            inviting = false
            start()
        case .skipCheck where phase == .ready && !busy: checking = false
        case .ready where !busy:
            if phase == .checked { checking = false }
            phase = .ready
        case .pick(let id) where !busy && !checking:
            guard let picked = model.room(room)?.spots.first(where: { $0.id == id }) else { return }
            spot = picked
            phase = .ready
        default: break
        }
    }

    private func look() async {
        do {
            route = try await model.audio.route(microphone: settings.microphone)
        } catch let stuck as Stuck {
            route = nil
            looking = stuck.message
        } catch {}
    }

    private func start() {
        let checking = checking
        let request = TestRequest(
            level: settings.level - (checking ? 10 : 0), fadeIn: settings.fadeIn, louderLater: checking ? 10 : 0,
            microphone: settings.microphone, calibration: route?.microphone.flatMap { settings.calibrations[$0.name] })
        let microphone = route?.microphone?.name ?? "This device"
        let wait = settings.wait
        running = Task {
            defer { running = nil }
            do {
                for left in stride(from: wait, to: 0, by: -1) {
                    phase = .waiting(left)
                    try await Task.sleep(for: .seconds(1))
                }
                phase = .listening
                let reading = try await model.audio.measure(request) { phase = .playing }
                try Task.checkCancellation()
                if checking {
                    phase = .checked
                } else {
                    model.keep(reading, microphone: microphone, spot: spot.id, room: room)
                    phase = .done
                }
            } catch let problem as Problem {
                phase = .failed(problem.message)
            } catch let stuck as Stuck {
                phase = .failed(stuck.message)
            } catch is CancellationError {
                phase = stoppedBy.map { .failed($0.message) } ?? .ready
                stoppedBy = nil
            } catch {
                phase = .failed(Problem.interrupted.message)
            }
        }
    }

    private func stop(_ problem: Problem? = nil) {
        guard let running else { return }
        stoppedBy = problem
        running.cancel()
    }
}

extension Room {
    fileprivate var spotsWithScores: [SeatScreen.Spot] {
        let measured = measured, scores = placement.scores
        return spots.map { spot in
            let index = measured.firstIndex { $0.id == spot.id }
            return .init(id: spot.id, title: spot.title, score: index.map { Int(scores[$0].total.rounded()) })
        }
    }
}
