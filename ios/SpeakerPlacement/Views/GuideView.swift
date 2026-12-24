import SwiftUI

/// The sound guide. The text is `docs/SOUND_GUIDE.md`, so the app and the docs never disagree.
struct GuideView: View {
    private static let lines: [String] = {
        guard let url = Bundle.main.url(forResource: "SOUND_GUIDE", withExtension: "md"),
            let text = try? String(contentsOf: url, encoding: .utf8)
        else { return [] }
        return text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("# ") }
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(Self.lines, id: \.self) { part in
                    if part.hasPrefix("## ") {
                        Text(part.dropFirst(3)).font(.heading(.title3)).padding(.top, 10).accessibilityAddTraits(
                            .isHeader)
                    } else {
                        // A paragraph is wrapped in the file; lists keep their lines.
                        Text(
                            part.hasPrefix("- ")
                                ? part.replacing("\n  ", with: " ").replacing("- ", with: "• ")
                                : part.replacing("\n", with: " ")
                        )
                        .lineSpacing(4)
                    }
                }
            }
            .frame(maxWidth: 640, alignment: .leading)
            .padding()
        }
        .screen("What you'll hear")
    }
}
