import SwiftUI

/// The one main action on a screen, full width.
struct BigButton: View {
    let title: String
    var color = Theme.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.words(.title3, bold: true))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 56)
                .padding(.horizontal, 12)
                .foregroundStyle(.white)
                .background(color, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

/// A short heading above a group of rows.
struct Heading: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.heading(.subheadline))
            .foregroundStyle(Theme.quiet)
            .textCase(nil)
    }
}

/// A button that is a row in a list.
struct RowButton: View {
    let title: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .foregroundStyle(Theme.tint)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        }
    }
}

/// Lets one of a few things be picked, each with a line that explains it.
struct ChoiceRow: View {
    let title: String
    let note: String
    let picked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(picked ? Theme.tint : Theme.quiet)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.words(bold: true))
                    Text(note).font(.words(.footnote)).foregroundStyle(Theme.quiet)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(picked ? [.isButton, .isSelected] : .isButton)
    }
}

extension View {
    /// The screen's name in the app's own font, with calm colors behind the screen.
    func screen(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title).font(.heading(.title3)).accessibilityAddTraits(.isHeader)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
    }
}
