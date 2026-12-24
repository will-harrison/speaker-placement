import SwiftUI

/// Colors shared with ZenAlarm.
enum Theme {
    static let accent = Color.dynamic(light: 0x1D3A5A, dark: 0x0A7EA4)
    static let tint = Color.dynamic(light: 0x2A6FB0, dark: 0xFFFFFF)
    static let text = Color.dynamic(light: 0x1F2A37, dark: 0xECEDEE)
    static let background = Color.dynamic(light: 0xF7F8FA, dark: 0x151718)
    static let quiet = Color.dynamic(light: 0x5A6472, dark: 0x9BA1A6)
    static let highlight = Color.dynamic(light: 0xCDD5EA, dark: 0x1F2A37)
    static let stop = Color.dynamic(light: 0xB4462F, dark: 0xC22626)
}

extension Color {
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        func ui(_ hex: UInt32) -> UIColor {
            UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
}

/// Every font in the app comes from here, so OpenDyslexic can replace all of them (STANDARDS.md S6).
/// All sizes follow Dynamic Type.
@MainActor
extension Font {
    /// Gabarito, for words.
    static func words(_ style: Font.TextStyle = .body, bold: Bool = false) -> Font {
        pick(bold ? "Gabarito-SemiBold" : "Gabarito-Regular", bold, style)
    }

    /// Inconsolata, for numbers on their own.
    static func number(_ style: Font.TextStyle = .body, bold: Bool = false) -> Font {
        pick(bold ? "Inconsolata-SemiBold" : "Inconsolata-Regular", bold, style)
    }

    /// Montserrat, for screen titles.
    static func heading(_ style: Font.TextStyle) -> Font {
        pick("Montserrat-Regular", false, style)
    }

    /// The countdown and the score.
    static var bigNumber: Font { pick("Inconsolata-SemiBold", true, .largeTitle, size: 64) }

    private static func pick(_ name: String, _ bold: Bool, _ style: Font.TextStyle, size: CGFloat? = nil) -> Font {
        let size = size ?? style.points
        guard AppModel.shared.saved.settings.openDyslexic else {
            return .custom(name, size: size, relativeTo: style)
        }
        // OpenDyslexic draws larger than the others at the same size.
        return .custom(bold ? "OpenDyslexic-Bold" : "OpenDyslexic-Regular", size: size * 0.88, relativeTo: style)
    }
}

extension Font.TextStyle {
    fileprivate var points: CGFloat {
        switch self {
        case .largeTitle: 34
        case .title: 28
        case .title2: 22
        case .title3: 20
        case .subheadline: 16
        case .footnote: 15
        default: 18
        }
    }
}
