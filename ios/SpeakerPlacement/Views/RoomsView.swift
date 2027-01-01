import PlacementCore
import SwiftUI

struct RoomsView: View {
    @Environment(AppModel.self) private var model
    @State private var adding = false
    @State private var name = ""
    @State private var inviting = false
    @State private var joining = false

    var body: some View {
        List {
            devices
            Section {
                ForEach(model.saved.rooms) { room in
                    NavigationLink {
                        RoomView(id: room.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(room.name).font(.words(bold: true))
                            Text(summary(room)).font(.words(.footnote)).foregroundStyle(Theme.quiet)
                        }
                    }
                }
                .onDelete { model.saved.rooms.remove(atOffsets: $0) }
                RowButton(title: "Add a room", symbol: "plus") { adding = true }
            } header: {
                Heading("Your rooms")
            } footer: {
                if model.saved.rooms.isEmpty {
                    Text(
                        "Start with the room you listen in. You'll sit in one place and try the speaker in a few others."
                    )
                    .font(.words(.footnote))
                }
            }
        }
        .screen("Speaker Placement")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    SettingsView()
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
        }
        .sheet(isPresented: $inviting) { if let seat = model.seat { InviteView(seat: seat) } }
        .sheet(isPresented: $joining) { JoinView() }
        .onChange(of: model.seat?.joined) { _, joined in if joined == true { inviting = false } }
        .sheet(isPresented: $adding) {
            NewRoomView(name: $name) { count in
                model.saved.rooms.append(Room(name: name.trimmingCharacters(in: .whitespaces), spotCount: count))
                adding = false
                name = ""
            }
        }
    }

    /// The first choice: one device or two (SPEC.md, section 15).
    @ViewBuilder private var devices: some View {
        Section {
            ChoiceRow(title: "One device", note: "It stays at your seat and does everything", picked: !model.twoDevices)
            {
                model.twoDevices = false
            }
            ChoiceRow(
                title: "Two devices", note: "One stays at your seat, and you start each test from the other",
                picked: model.twoDevices
            ) { model.twoDevices = true }
        } header: {
            Heading("How many devices are you using?")
        }
        if model.twoDevices {
            Section {
                if model.seat?.joined == true {
                    Label("The other device is connected. Now open a room here.", systemImage: "checkmark.circle")
                }
                RowButton(title: "This one stays at my seat", symbol: "chair.lounge") {
                    model.takeSeat()
                    inviting = true
                }
                RowButton(title: "This one starts the test", symbol: "play.circle") { joining = true }
            } header: {
                Heading("Which one is this?")
            }
        }
    }

    private func summary(_ room: Room) -> String {
        let measured = room.measured
        guard let best = room.placement.ranking.first, measured.count > 1 else {
            return "\(measured.count) of \(room.spots.count) spots measured"
        }
        return "Best so far: \(measured[best].title)"
    }
}

private struct NewRoomView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var name: String
    let create: (Int) -> Void
    @State private var count = 6

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Living room", text: $name).accessibilityLabel("Room name")
                } header: {
                    Heading("Name of the room")
                }
                Section {
                    ChoiceRow(title: "6 spots", note: "The best answer", picked: count == 6) { count = 6 }
                    ChoiceRow(title: "Quick, 3 spots", note: "When good enough is good enough", picked: count == 3) {
                        count = 3
                    }
                } header: {
                    Heading("How many spots to try")
                } footer: {
                    Text("You can add or remove spots at any time.").font(.words(.footnote))
                }
                BigButton(title: "Create room") { create(count) }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            .screen("New room")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.font(.words()) }
            }
        }
        .font(.words())
        .foregroundStyle(Theme.text)
    }
}
