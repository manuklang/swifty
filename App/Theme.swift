import SwiftUI
import SwiftyCore
#if os(iOS)
import UIKit
#endif

/// Kurzform, damit `Category` nicht mit anderen Typen gleichen Namens kollidiert.
typealias SortCategory = SwiftyCore.Category

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: 1)
    }
}

/// Farben und Formen wie DJBOX und Auto-Tagger (siehe DESIGN.md).
enum Theme {
    static let shell = Color(hex: 0x272645)
    static let night = Color(hex: 0x101032)
    static let accent = Color(hex: 0x3c3abe)
    static let magenta = Color(hex: 0xc22e87)
    static let card = Color(hex: 0xfcfcff)
    static let ink = Color(hex: 0x2d2e37)
    static let inkSecondary = Color(hex: 0x5d5d72)
    static let well = Color(hex: 0x121130)
    static let deckA = Color(hex: 0x8fa6ff)
    static let deckB = Color(hex: 0xff7dbb)
}

/// Indigo-Schale mit Magenta oben links und Akzentblau unten links.
struct ShellBackground: View {
    var body: some View {
        ZStack {
            Theme.shell
            RadialGradient(colors: [Theme.magenta.opacity(0.42), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [Theme.accent.opacity(0.5), .clear], center: .bottomLeading, startRadius: 0, endRadius: 520)
        }
        .ignoresSafeArea()
    }
}

extension SortCategory {
    var color: Color {
        switch self {
        case .peak: return Color(hex: 0xff5470)
        case .easy: return Color(hex: 0x4fe39a)
        case .midfield: return Color(hex: 0xffb04a)
        case .thrash: return Color(hex: 0xc79bff)
        }
    }
    var symbol: String {
        switch self {
        case .peak: return "arrow.right"
        case .easy: return "arrow.left"
        case .midfield: return "arrow.up"
        case .thrash: return "arrow.down"
        }
    }
}

func formatTime(_ t: TimeInterval) -> String {
    guard t.isFinite, t > 0 else { return "0:00" }
    let s = Int(t)
    return "\(s / 60):" + String(format: "%02d", s % 60)
}

enum Haptics {
    static func tap() {
        #if os(iOS)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }
    static func done() {
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

/// Kapsel-Knopf im Stil der Familie: weiß auf dunkel für die Hauptaktion, sonst halbtransparent.
struct PillButtonStyle: ButtonStyle {
    var prominent = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(prominent ? Color.white : Color.white.opacity(0.16), in: Capsule())
            .foregroundStyle(prominent ? Theme.accent : Color.white)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
