import SwiftUI
import SwiftyCore

/// Tinder-artige Karte: nach rechts/links/oben/unten wischen = Kategorie.
struct SwipeCardView: View {
    let track: Track
    let onSwipe: (SwiftyCore.Category) -> Void

    @State private var offset: CGSize = .zero
    private let threshold: CGFloat = 110

    private func category(for t: CGSize) -> SwiftyCore.Category? {
        guard max(abs(t.width), abs(t.height)) > threshold else { return nil }
        if abs(t.width) >= abs(t.height) { return t.width > 0 ? .peak : .easy }
        return t.height < 0 ? .midfield : .thrash
    }

    var body: some View {
        let hint = category(for: offset)
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.regularMaterial)
                .shadow(radius: 8)
            if let hint {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(hint.color.opacity(0.35))
                Text(hint.name.uppercased())
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundStyle(hint.color)
            }
            VStack(spacing: 8) {
                Image(systemName: "music.note").font(.system(size: 44))
                Text(track.title).font(.title2.bold()).multilineTextAlignment(.center).lineLimit(3)
                if !track.artist.isEmpty { Text(track.artist).foregroundStyle(.secondary) }
            }
            .padding(24)
            .opacity(hint == nil ? 1 : 0.35)
        }
        .frame(maxWidth: 420, minHeight: 260, maxHeight: 320)
        .offset(offset)
        .rotationEffect(.degrees(Double(offset.width) / 18))
        .gesture(
            DragGesture()
                .onChanged { offset = $0.translation }
                .onEnded { value in
                    if let cat = category(for: value.translation) {
                        withAnimation(.easeOut(duration: 0.18)) {
                            offset = CGSize(width: value.translation.width * 6, height: value.translation.height * 6)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                            offset = .zero
                            onSwipe(cat)
                        }
                    } else {
                        withAnimation(.spring()) { offset = .zero }
                    }
                }
        )
        .id(track.id)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Nach rechts Peak, links Easy, oben Midfield, unten Thrash")
    }
}

extension SwiftyCore.Category {
    var color: Color {
        switch self {
        case .peak: return .red
        case .easy: return .green
        case .midfield: return .orange
        case .thrash: return .purple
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
