import PlacementCore
import SwiftUI

/// The frame of a measurement, the same on both devices: the title, the step, the words and the buttons.
struct StepScreen<Content: View, More: View>: View {
    let screen: SeatScreen
    let close: () -> Void
    let press: (RemoteCommand) -> Void
    @ViewBuilder let content: Content
    /// Under the big buttons.
    @ViewBuilder let more: More

    var body: some View {
        VStack(spacing: 0) {
            // The title and the small buttons scroll too: at the largest text sizes they would leave no
            // room for the rest.
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(screen.title).font(.heading(.title3)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        if !screen.busy { Button("Close", action: close).frame(minHeight: 44) }
                    }
                    .frame(minHeight: 44)
                    Text(screen.step).font(.words(.subheadline)).foregroundStyle(Theme.quiet)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 18) {
                        content
                        ForEach(screen.presses.filter { $0.command == .skipCheck }, id: \.title) { item in
                            Button(item.title) { press(item.command) }.frame(minHeight: 44)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 20)
                }
            }
            VStack(spacing: 10) {
                ForEach(screen.presses.filter { $0.command != .skipCheck }, id: \.title) { item in
                    BigButton(title: item.title, color: item.command == .stop ? Theme.stop : Theme.accent) {
                        press(item.command)
                    }
                }
                more
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 640)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .overlay {
            // Over everything, so a tap anywhere stops the sound. VoiceOver has the Stop button.
            if screen.busy {
                Color.clear.contentShape(Rectangle()).onTapGesture { press(.stop) }.accessibilityHidden(true)
            }
        }
        .accessibilityAction(.magicTap) { if screen.busy { press(.stop) } }
        .transaction { $0.animation = nil }
        .font(.words())
        .foregroundStyle(Theme.text)
    }
}

/// The countdown or the score, then what is happening.
struct ScreenWords: View {
    let screen: SeatScreen

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let number = screen.number {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(number)").font(.bigNumber)
                    Text(screen.unit)
                }
                .accessibilityElement(children: .combine)
            }
            if let headline = screen.headline { Text(headline).font(.words(.title2, bold: true)) }
            ForEach(screen.lines, id: \.self) { Text($0) }
        }
    }
}
