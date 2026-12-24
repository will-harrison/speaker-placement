import PlacementCore
import SwiftUI

struct RoomView: View {
    @Environment(AppModel.self) private var model
    let id: UUID
    @State private var measuring: Spot?

    var body: some View {
        if let room = model.room(id) {
            // Worked out once: it compares every pair of spots.
            let placement = room.placement
            List {
                results(room, placement)
                angles(room, placement)
                Section {
                    ForEach(room.spots) { spot in
                        NavigationLink {
                            SpotView(room: id, id: spot.id)
                        } label: {
                            row(spot, room, placement)
                        }
                    }
                    .onDelete { rows in
                        for spot in rows.map({ room.spots[$0].id }) { model.remove(spot, from: id) }
                    }
                    RowButton(title: "Add a spot", symbol: "plus") {
                        model.change(id) { $0.spots.append(Spot(name: "Spot \($0.spots.count + 1)")) }
                    }
                } header: {
                    Heading("Spots")
                }
                Section {
                    ForEach(Taste.allCases, id: \.self) { taste in
                        ChoiceRow(title: taste.name, note: taste.examples, picked: room.taste == taste) {
                            model.change(id) { $0.taste = taste }
                        }
                    }
                    Toggle(
                        "I can set an EQ",
                        isOn: Binding(get: { room.canEQ }, set: { on in model.change(id) { $0.canEQ = on } }))
                } header: {
                    Heading("The sound you like")
                } footer: {
                    Text("Changing this re-scores what you've measured. Nothing plays again.").font(.words(.footnote))
                }
            }
            .screen(room.name)
            .fullScreenCover(item: $measuring) { MeasureView(room: id, first: $0) }
        }
    }

    @ViewBuilder private func results(_ room: Room, _ placement: Placement) -> some View {
        let measured = room.measured
        Section {
            if let best = placement.ranking.first, measured.count > 1 {
                let second = measured[placement.ranking[1]]
                Text("Best so far: \(measured[best].name), \(measured[best].angle.words).").font(
                    .words(.title3, bold: true))
                if placement.tooClose {
                    Text("It's too close to call with \(second.title). Two more spots would help.")
                }
                if let unsure = [measured[best], second].first(where: { $0.reading?.doubt != nil }) {
                    Text("The measurement of \(unsure.title) is less certain. Measure it again to be sure.")
                }
                if let advice = placement.scores[best].eqAdvice { Text("On your EQ: \(advice)") }
                if Set(measured.map(\.microphone)).count > 1 {
                    Text(
                        "These spots were measured with different microphones. Measure them again with one to compare them fairly."
                    )
                }
            } else {
                Text(
                    measured.isEmpty
                        ? "Put the phone where your head is when you listen, and the speaker in the first spot."
                        : "One more spot gives you an answer.")
            }
            if let next = room.spots.first(where: { $0.reading == nil }) {
                BigButton(title: "Measure \(next.title)") { measuring = next }
                    .padding(.vertical, 4)
            }
            if let blend = placement.blend {
                let sentence = blend.sentence(measured.map(\.name))
                Text(
                    "Worth a try: \(sentence). It's a guess, and works best when they're less than about 3 ft (1 m) apart."
                )
                RowButton(title: "Add that spot to test it", symbol: "plus") {
                    model.change(id) { $0.spots.append(Spot(name: sentence)) }
                }
            }
        } header: {
            Heading("Where to put it")
        }
    }

    @ViewBuilder private func angles(_ room: Room, _ placement: Placement) -> some View {
        let measured = room.measured
        if let best = placement.ranking.first, measured.count > 1 {
            let place = measured[best].angleOf ?? measured[best].id
            let untried = Facing.allCases.filter { angle in
                angle != .seat && !room.spots.contains { $0.angleOf == place && $0.angle == angle }
            }
            let straight = measured.firstIndex { $0.id == place }
            let turned = measured.firstIndex { $0.angleOf == place }
            Section {
                if let straight, let turned,
                    abs(placement.scores[straight].tone[2] - placement.scores[turned].tone[2]) < 1.5
                {
                    Text("Turning it barely changes this speaker, so you can leave it facing any way you like.")
                } else if let base = room.spots.first(where: { $0.id == place }) {
                    ForEach(untried, id: \.self) { angle in
                        RowButton(
                            title: "Try \(base.name) \(angle.words)", symbol: "arrow.triangle.turn.up.right.diamond"
                        ) {
                            let spot = Spot(name: base.name, angle: angle, angleOf: place)
                            model.change(id) { $0.spots.append(spot) }
                            measuring = spot
                        }
                    }
                }
            } header: {
                Heading("Turn the speaker")
            }
        }
    }

    private func row(_ spot: Spot, _ room: Room, _ placement: Placement) -> some View {
        HStack {
            Text(spot.title).frame(maxWidth: .infinity, alignment: .leading)
            if let index = room.measured.firstIndex(where: { $0.id == spot.id }) {
                Text("\(Int(placement.scores[index].total.rounded()))").font(.number(.title3, bold: true))
                    .accessibilityLabel("Score \(Int(placement.scores[index].total.rounded())) out of 100")
            } else {
                Text("Not measured").font(.words(.footnote)).foregroundStyle(Theme.quiet)
            }
        }
    }
}
