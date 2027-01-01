import SwiftUI
import SwiftyCore

/// Bibliothek auf heller Karte: Suche, Filter, Titel mit Kategorie.
struct TrackListView: View {
    @EnvironmentObject var session: Session
    var onPick: () -> Void = {}

    private struct FilterItem: Identifiable {
        let filter: Session.Filter
        let label: String
        var id: String { label }
    }

    private var filters: [FilterItem] {
        var list = [
            FilterItem(filter: .all, label: "Alle \(session.tracks.count)"),
            FilterItem(filter: .open, label: "Offen \(session.tracks.count - session.classification.total)")
        ]
        for c in SortCategory.allCases {
            list.append(FilterItem(filter: .category(c), label: "\(c.name) \(session.classification.count(in: c))"))
        }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.inkSecondary)
                    TextField("Titel suchen", text: $session.query)
                        .textFieldStyle(.plain)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 14).frame(height: 38)
                .background(Color(hex: 0xf1f1fa), in: Capsule())

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(filters) { item in
                            let selected = session.filter == item.filter
                            Button { session.filter = item.filter } label: {
                                Text(item.label)
                                    .font(.system(size: 13, weight: .medium, design: .rounded))
                                    .padding(.horizontal, 12).frame(height: 28)
                                    .background(selected ? Theme.accent : Color(hex: 0xeeeef8), in: Capsule())
                                    .foregroundStyle(selected ? Color.white : Theme.inkSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(14)

            List {
                ForEach(session.visibleTracks) { track in
                    row(track)
                        .listRowBackground(track.id == session.selectedID ? Color(hex: 0xe6e5fb) : Color.clear)
                        .listRowSeparator(.hidden)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            session.select(track)
                            onPick()
                        }
                        .contextMenu {
                            ForEach(SortCategory.allCases, id: \.self) { c in
                                Button("Als \(c.name)") { session.assign(track, to: c) }
                            }
                            if session.classification.category(of: track) != nil {
                                Button("Zuordnung entfernen", role: .destructive) { session.clearCategory(of: track) }
                            }
                        }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .overlay {
                if session.visibleTracks.isEmpty {
                    Text(session.tracks.isEmpty ? "Noch keine Titel." : "Nichts gefunden.")
                        .foregroundStyle(Theme.inkSecondary)
                }
            }

            Text("\(session.visibleTracks.count) von \(session.tracks.count) Titeln · \(session.classification.total) sortiert")
                .font(.footnote).foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity).padding(10)
        }
        .background(Theme.card)
        .environment(\.colorScheme, .light)
    }

    private func row(_ track: Track) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).lineLimit(1).font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(Theme.ink)
                let sub = [track.artist,
                           track.bpm > 0 ? "\(Int(track.bpm.rounded())) BPM" : "",
                           track.key].filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).lineLimit(1).font(.caption).foregroundStyle(Theme.inkSecondary) }
            }
            Spacer()
            if let c = session.classification.category(of: track) {
                Text(c.name)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 9).padding(.vertical, 3)
                    .background(c.color.opacity(0.35), in: Capsule())
                    .foregroundStyle(Theme.ink)
            }
        }
    }
}
