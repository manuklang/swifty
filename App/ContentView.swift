import SwiftUI
import SwiftyCore
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var session: Session
    @State private var pickingFolder = false
    @State private var exporting = false

    var body: some View {
        NavigationSplitView {
            List(selection: Binding(get: { session.selectedID }, set: { id in
                if let t = session.tracks.first(where: { $0.id == id }) { session.select(t) }
            })) {
                ForEach(session.tracks) { track in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(track.title).lineLimit(1)
                            if !track.artist.isEmpty { Text(track.artist).font(.caption).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        if let c = session.classification.category(of: track) {
                            Text(c.name).font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                                .background(c.color.opacity(0.25), in: Capsule())
                        }
                    }
                    .tag(track.id)
                }
            }
            .navigationTitle(session.folderName ?? "Swifty")
            .overlay { if session.tracks.isEmpty { ContentUnavailableView("Kein Ordner", systemImage: "folder", description: Text("Wähle einen Ordner mit MP3s.")) } }
        } detail: {
            deck
        }
        .toolbar {
            ToolbarItemGroup {
                Button { pickingFolder = true } label: { Label("Ordner", systemImage: "folder") }
                Button { session.undo() } label: { Label("Zurück", systemImage: "arrow.uturn.backward") }
                    .disabled(session.classification.total == 0)
                    .keyboardShortcut("z", modifiers: .command)
                Button { exporting = true } label: { Label("Export", systemImage: "square.and.arrow.up") }
                    .disabled(session.classification.total == 0)
            }
        }
        .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let url): session.load(folder: url)
            case .failure(let e): session.errorMessage = e.localizedDescription
            }
        }
        .fileExporter(isPresented: $exporting,
                      document: PlaylistDocument(text: session.exportXML()),
                      contentType: .xml,
                      defaultFilename: "Swifty-Playlists") { result in
            if case .failure(let e) = result { session.errorMessage = e.localizedDescription }
        }
        .alert("Hinweis", isPresented: Binding(get: { session.errorMessage != nil },
                                              set: { if !$0 { session.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(session.errorMessage ?? "") }
    }

    private var deck: some View {
        VStack(spacing: 20) {
            counts
            Spacer()
            if let track = session.current, session.classification.category(of: track) == nil {
                SwipeCardView(track: track) { session.classify($0) }
            } else if !session.tracks.isEmpty && session.unsorted.isEmpty {
                ContentUnavailableView("Alles sortiert", systemImage: "checkmark.circle", description: Text("Exportiere jetzt die Playlist-XML."))
            } else if session.tracks.isEmpty {
                Button("MP3-Ordner wählen") { pickingFolder = true }.buttonStyle(.borderedProminent)
            }
            Spacer()
            player
            buttons
        }
        .padding()
    }

    private var counts: some View {
        HStack {
            ForEach(SwiftyCore.Category.allCases, id: \.self) { c in
                Label("\(c.name) \(session.classification.count(in: c))", systemImage: c.symbol)
                    .font(.caption.bold()).foregroundStyle(c.color)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var player: some View {
        HStack {
            Button { session.togglePlayback() } label: {
                Image(systemName: session.isPlaying ? "pause.fill" : "play.fill").frame(width: 28)
            }
            .keyboardShortcut(.space, modifiers: [])
            ProgressView(value: session.progress)
        }
        .disabled(session.current == nil)
    }

    /// Tasten/Buttons als Alternative zum Wischen (Maus/Tastatur am Mac).
    private var buttons: some View {
        HStack {
            ForEach(SwiftyCore.Category.allCases, id: \.self) { c in
                Button { session.classify(c) } label: { Label(c.name, systemImage: c.symbol).frame(maxWidth: .infinity) }
                    .tint(c.color).buttonStyle(.borderedProminent)
                    .keyboardShortcut(key(for: c), modifiers: [])
            }
        }
        .disabled(session.current == nil || session.classification.category(of: session.current!) != nil)
    }

    private func key(for c: SwiftyCore.Category) -> KeyEquivalent {
        switch c {
        case .peak: return .rightArrow
        case .easy: return .leftArrow
        case .midfield: return .upArrow
        case .thrash: return .downArrow
        }
    }
}
