import Charts
import PlacementCore
import SwiftUI

struct SpotView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let room: UUID
    let id: UUID
    @State private var measuring: Spot?
    @State private var showChart = false

    var body: some View {
        if let room = model.room(room), let spot = room.spots.first(where: { $0.id == id }) {
            List {
                if spot.angle == .seat {
                    Section {
                        TextField(
                            "Bookshelf",
                            text: Binding(
                                get: { spot.name },
                                set: { name in
                                    model.change(self.room) { room in
                                        for i in room.spots.indices
                                        where room.spots[i].id == id || room.spots[i].angleOf == id {
                                            room.spots[i].name = name
                                        }
                                    }
                                })
                        )
                        .accessibilityLabel("Spot name")
                    } header: {
                        Heading("Name of the spot")
                    }
                }
                if let index = room.measured.firstIndex(where: { $0.id == id }), let reading = spot.reading {
                    result(room.placement.scores[index], reading, room, spot)
                }
                Section {
                    RowButton(title: spot.reading == nil ? "Measure" : "Measure again", symbol: "waveform") {
                        measuring = spot
                    }
                    Button(role: .destructive) {
                        dismiss()
                        model.remove(id, from: self.room)
                    } label: {
                        Label("Remove this spot", systemImage: "trash").foregroundStyle(Theme.stop).frame(minHeight: 32)
                    }
                }
            }
            .screen(spot.title)
            .fullScreenCover(item: $measuring) { MeasureView(room: self.room, first: $0) }
        }
    }

    @ViewBuilder private func result(_ score: Score, _ reading: Reading, _ room: Room, _ spot: Spot) -> some View {
        Section {
            HStack {
                Text("Score").frame(maxWidth: .infinity, alignment: .leading)
                Text("\(Int(score.total.rounded()))").font(.number(.title, bold: true))
                Text("out of 100").font(.words(.footnote)).foregroundStyle(Theme.quiet)
            }
            .accessibilityElement(children: .combine)
            ForEach(PlacementCore.Group.allCases, id: \.self) { group in
                VStack(alignment: .leading, spacing: 2) {
                    Text(group.name).font(.words(bold: true))
                    Text(score.words(group)).foregroundStyle(Theme.quiet)
                }
                .accessibilityElement(children: .combine)
            }
            if let doubt = reading.doubt { Text(doubt) }
        } header: {
            Heading("Against \(room.taste.name.lowercased())")
        } footer: {
            if spot.microphone != nil, model.saved.settings.calibrations[spot.microphone!] == nil {
                Text("Without a calibrated microphone, the bass is an estimate.").font(.words(.footnote))
            }
        }
        Section {
            DisclosureGroup("Show the chart", isExpanded: $showChart) {
                SoundChart(points: reading.chart(for: room.taste))
                Text("Solid: what reaches your seat. Dashed: the sound you like. In dB, bass on the left.")
                    .font(.words(.footnote)).foregroundStyle(Theme.quiet)
            }
        } footer: {
            if let steadiness = reading.steadiness { Text(steadiness.words).font(.words(.footnote)) }
        }
    }
}

private struct SoundChart: View {
    let points: [Reading.Point]

    var body: some View {
        Chart {
            ForEach(points, id: \.frequency) { point in
                LineMark(
                    x: .value("Frequency", point.frequency), y: .value("Level", point.wanted),
                    series: .value("Line", "wanted")
                )
                .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .foregroundStyle(Theme.quiet)
                LineMark(
                    x: .value("Frequency", point.frequency), y: .value("Level", point.heard),
                    series: .value("Line", "heard")
                )
                .lineStyle(StrokeStyle(lineWidth: 3))
                .foregroundStyle(Theme.tint)
            }
        }
        .chartXScale(domain: 45...13_000, type: .log)
        .chartXAxis {
            AxisMarks(values: [100.0, 1000, 10_000]) { mark in
                AxisGridLine()
                AxisValueLabel {
                    let hertz = Int(mark.as(Double.self) ?? 0)
                    Text(hertz < 1000 ? "\(hertz) Hz" : "\(hertz / 1000) kHz").font(.number(.footnote))
                }
            }
        }
        .chartYAxis {
            AxisMarks { mark in
                AxisGridLine()
                AxisValueLabel { Text("\(Int(mark.as(Double.self) ?? 0))").font(.number(.footnote)) }
            }
        }
        .frame(height: 220)
        .padding(.vertical, 8)
        .accessibilityHidden(true)  // The rows above say the same in words.
    }
}
