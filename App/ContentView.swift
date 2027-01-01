import SwiftUI
import SwiftyCore
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject var session: Session
    @Environment(\.horizontalSizeClass) private var sizeClass

    private enum ImportMode { case folder, files }
    @State private var importMode: ImportMode?
    @State private var showList = false
    @State private var showExport = false
    @State private var confirmReset = false

    var body: some View {
        Group {
            if sizeClass == .compact { compactLayout } else { regularLayout }
        }
        .tint(.white)
        .fileImporter(
            isPresented: Binding(get: { importMode != nil }, set: { if !$0 { importMode = nil } }),
            allowedContentTypes: importMode == .files ? [UTType.mp3] : [UTType.folder],
            allowsMultipleSelection: importMode == .files
        ) { result in
            let mode = importMode
            importMode = nil
            switch result {
            case .success(let urls):
                if mode == .files {
                    Task { await session.importFiles(urls) }
                } else if let url = urls.first {
                    Task { await session.load(folder: url) }
                }
            case .failure(let error):
                session.errorMessage = error.localizedDescription
            }
        }
        .sheet(isPresented: $showExport) { ExportView().environmentObject(session) }
        .confirmationDialog("Sortierung zurücksetzen?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Zurücksetzen", role: .destructive) { session.resetAll() }
        } message: {
            Text("Alle Zuordnungen werden gelöscht. Deine Dateien bleiben unverändert.")
        }
        .alert("Hinweis", isPresented: Binding(get: { session.errorMessage != nil },
                                              set: { if !$0 { session.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(session.errorMessage ?? "") }
        .task { await session.restoreLastFolder() }
    }

    // MARK: Layouts

    /// iPhone: Karte im Vordergrund, Liste als Blatt.
    private var compactLayout: some View {
        NavigationStack {
            deck
                .navigationTitle(session.folderName ?? "Swifty")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar { toolbarItems }
                .sheet(isPresented: $showList) {
                    NavigationStack {
                        TrackListView(onPick: { showList = false })
                            .navigationTitle("Titel")
                            #if os(iOS)
                            .navigationBarTitleDisplayMode(.inline)
                            #endif
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { showList = false } }
                            }
                    }
                    .environmentObject(session)
                    .presentationDetents([.medium, .large])
                }
        }
    }

    /// iPad und Mac: Liste links, Karte rechts.
    private var regularLayout: some View {
        NavigationSplitView {
            TrackListView()
                .navigationTitle(session.folderName ?? "Swifty")
                #if os(iOS)
                .toolbarBackground(Theme.card, for: .navigationBar)
                .toolbarColorScheme(.light, for: .navigationBar)
                #endif
                #if os(macOS)
                .navigationSplitViewColumnWidth(min: 280, ideal: 340)
                #endif
        } detail: {
            deck.toolbar { toolbarItems }
        }
    }

    private var deck: some View {
        ZStack {
            ShellBackground()
            DeckView(onPickFolder: { importMode = .folder },
                     onAddFiles: { importMode = .files },
                     onShowList: { if sizeClass == .compact { showList = true } })
        }
    }

    // MARK: Werkzeugleiste

    @ToolbarContentBuilder private var toolbarItems: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if sizeClass == .compact {
                Button { showList = true } label: { Label("Titel", systemImage: "list.bullet") }
                    .disabled(session.tracks.isEmpty)
            }
            Menu {
                #if os(iOS)
                Button { Task { await session.loadDocuments() } } label: { Label("Swifty-Ordner öffnen", systemImage: "iphone") }
                #endif
                Button { importMode = .folder } label: { Label("Ordner wählen …", systemImage: "folder") }
                #if os(iOS)
                Button { importMode = .files } label: { Label("MP3-Dateien hinzufügen …", systemImage: "music.note") }
                #endif
                if session.classification.total > 0 {
                    Divider()
                    Button(role: .destructive) { confirmReset = true } label: { Label("Sortierung zurücksetzen …", systemImage: "arrow.counterclockwise") }
                }
            } label: { Label("Quelle", systemImage: "folder.badge.plus") }

            Button { showExport = true } label: { Label("Export", systemImage: "square.and.arrow.up") }
                .disabled(session.classification.total == 0)
        }
    }
}
