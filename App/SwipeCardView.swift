import SwiftUI
import SwiftyCore

/// Karte zum Wischen: nach rechts Peak, links Easy, oben Midfield, unten Thrash.
struct SwipeCardView: View {
    let track: Track
    var sortedAs: SortCategory?
    let onSwipe: (SortCategory) -> Void

    @State private var offset: CGSize = .zero
    private let threshold: CGFloat = 100

    private func category(for t: CGSize) -> SortCategory? {
        guard max(abs(t.width), abs(t.height)) > threshold else { return nil }
        if abs(t.width) >= abs(t.height) { return t.width > 0 ? .peak : .easy }
        return t.height < 0 ? .midfield : .thrash
    }

    private var chips: [String] {
        var out: [String] = []
        if track.bpm > 0 { out.append("\(Int(track.bpm.rounded())) BPM") }
        if !track.key.isEmpty { out.append(track.key) }
        if track.duration > 0 { out.append(formatTime(track.duration)) }
        return out
    }

    var body: some View {
        let hint = category(for: offset)
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Theme.accent, Theme.night], startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [.clear, Theme.magenta.opacity(0.55)], startPoint: .center, endPoint: .bottomTrailing))
            VStack(spacing: 10) {
                Text(track.title)
                    .font(.system(size: 26, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                if !track.artist.isEmpty {
                    Text(track.artist).font(.title3).foregroundStyle(.white.opacity(0.78))
                }
                if !chips.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(chips, id: \.self) { chip in
                            Text(chip)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(.white.opacity(0.16), in: Capsule())
                        }
                    }
                }
                if let sortedAs {
                    Text("Sortiert: \(sortedAs.name)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(.white, in: Capsule())
                        .foregroundStyle(Theme.ink)
                }
            }
            .foregroundStyle(.white)
            .padding(24)
            .opacity(hint == nil ? 1 : 0.15)

            if let hint {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(hint.color.opacity(0.75))
                Text("\(arrow(hint)) \(hint.name.uppercased())")
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.night)
            }
        }
        .frame(maxWidth: 440)
        .frame(minHeight: 240, maxHeight: 380)
        .shadow(color: .black.opacity(0.35), radius: 24, y: 14)
        .offset(offset)
        .rotationEffect(.degrees(Double(offset.width) / 20))
        .gesture(
            DragGesture()
                .onChanged { offset = $0.translation }
                .onEnded { value in
                    if let cat = category(for: value.translation) {
                        withAnimation(.easeIn(duration: 0.18)) {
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
        .onChange(of: hint) { _, new in
            if new != nil { Haptics.tap() }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Nach rechts Peak, links Easy, oben Midfield, unten Thrash")
        .accessibilityAction(named: "Peak") { onSwipe(.peak) }
        .accessibilityAction(named: "Easy") { onSwipe(.easy) }
        .accessibilityAction(named: "Midfield") { onSwipe(.midfield) }
        .accessibilityAction(named: "Thrash") { onSwipe(.thrash) }
    }

    private func arrow(_ c: SortCategory) -> String {
        switch c {
        case .peak: return "→"
        case .easy: return "←"
        case .midfield: return "↑"
        case .thrash: return "↓"
        }
    }
}
