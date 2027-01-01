import SwiftUI
import SwiftyCore

/// Export: Rekordbox-XML sichern oder M3U8-Playlists teilen.
struct ExportView: View {
    @EnvironmentObject var session: Session
    @Environment(\.dismiss) private var dismiss
    @AppStorage("exportRoot") private var root = ""
    @State private var exportingXML = false
    @State private var files: [URL] = []

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("/Users/du/Music/Techno", text: $root)
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                } header: {
                    Text("Ordnerpfad am Computer")
                } footer: {
                    Text("Die MP3s liegen auf diesem Gerät, deine DJ-Software aber auf dem Computer. Gib hier an, in welchem Ordner dieselben Dateien dort liegen. Swifty schreibt dann diese Pfade in die Playlists. Leer lassen, wenn du die Dateien am Gerät selbst benutzt.")
                }

                Section("Rekordbox-XML (eine Datei, vier Playlists)") {
                    Button { exportingXML = true } label: { Label("XML sichern …", systemImage: "square.and.arrow.down") }
                        .disabled(session.classification.total == 0)
                }

                Section("M3U8 (eine Datei je Kategorie)") {
                    if files.isEmpty {
                        Text("Sortiere zuerst ein paar Titel.").foregroundStyle(.secondary)
                    } else {
                        ForEach(files, id: \.self) { url in
                            ShareLink(item: url) {
                                Label(url.deletingPathExtension().lastPathComponent, systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Exportieren")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } }
            }
            .onAppear { files = session.m3u8Files(root: root) }
            .onChange(of: root) { files = session.m3u8Files(root: root) }
            .fileExporter(isPresented: $exportingXML,
                          document: PlaylistDocument(text: session.exportXML(root: root)),
                          contentType: .xml,
                          defaultFilename: "Swifty-Playlists") { result in
                switch result {
                case .success: session.notice = "XML gespeichert."
                case .failure(let e): session.errorMessage = e.localizedDescription
                }
            }
        }
        .tint(Theme.accent)
        #if os(macOS)
        .frame(minWidth: 460, minHeight: 440)
        #endif
    }
}
