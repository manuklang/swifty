import SwiftUI
import AVFoundation
import CryptoKit
import SwiftyCore

/// Zentrale App-Logik: Ordner laden, Titel abspielen, sortieren, speichern, exportieren.
@MainActor
final class Session: ObservableObject {
    enum Filter: Hashable {
        case all, open
        case category(SortCategory)
    }

    @Published private(set) var tracks: [Track] = []
    @Published private(set) var classification = Classification()
    @Published var selectedID: String?
    @Published private(set) var isPlaying = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var currentTime: TimeInterval = 0
    @Published private(set) var playerDuration: TimeInterval = 0
    @Published private(set) var isLoading = false
    @Published private(set) var folderName: String?
    @Published private(set) var usesDocuments = false
    @Published var errorMessage: String?
    @Published var notice: String?
    @Published var filter: Filter = .all
    @Published var query = ""

    @Published var volume: Double = UserDefaults.standard.object(forKey: "volume") as? Double ?? 0.85 {
        didSet {
            player?.volume = Float(volume)
            UserDefaults.standard.set(volume, forKey: "volume")
        }
    }
    @Published var previewFromMiddle: Bool = UserDefaults.standard.object(forKey: "preview") as? Bool ?? true {
        didSet { UserDefaults.standard.set(previewFromMiddle, forKey: "preview") }
    }

    private(set) var folderURL: URL?
    private var scopedFolder: URL?
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var metaTask: Task<Void, Never>?
    private var loadToken = UUID()
    private var indexByID: [String: Int] = [:]
    private var jumpStep = 0

    // MARK: Abgeleitete Werte

    var current: Track? { tracks.first { $0.id == selectedID } }
    var unsorted: [Track] { tracks.filter { classification.category(of: $0) == nil } }
    var hasFolder: Bool { folderURL != nil }

    var visibleTracks: [Track] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return tracks.filter { track in
            switch filter {
            case .all: break
            case .open: if classification.category(of: track) != nil { return false }
            case .category(let c): if classification.category(of: track) != c { return false }
            }
            return q.isEmpty || track.title.lowercased().contains(q) || track.artist.lowercased().contains(q)
        }
    }

    var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    // MARK: Ordner

    /// Öffnet einen Ordner. `documents` ist der eigene Swifty-Ordner (in der Dateien-App sichtbar).
    func load(folder: URL, documents: Bool = false) async {
        stopPlayer()
        metaTask?.cancel()
        releaseFolder()
        if documents { prepareDocuments() }
        if folder.startAccessingSecurityScopedResource() { scopedFolder = folder }

        let root = folder.standardizedFileURL
        let token = UUID()
        loadToken = token
        isLoading = true
        let files = await Task.detached(priority: .userInitiated) { FolderScanner.mp3Files(in: root) }.value
        guard token == loadToken else { return }
        isLoading = false

        folderURL = root
        usesDocuments = documents
        folderName = documents ? "Swifty-Ordner" : root.lastPathComponent
        tracks = files.map { Track(url: $0) }
        indexByID = Dictionary(tracks.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { a, _ in a })
        classification = loadSnapshot(for: root).restore(tracks: tracks, folder: root)
        filter = .all
        query = ""
        selectedID = tracks.first { classification.category(of: $0) == nil }?.id ?? tracks.first?.id
        remember(folder, documents: documents)

        if tracks.isEmpty {
            if !documents { errorMessage = "Im Ordner „\(root.lastPathComponent)“ wurden keine MP3-Dateien gefunden." }
        } else if classification.total > 0 {
            notice = "\(classification.total) von \(tracks.count) Titeln waren schon sortiert. Es geht dort weiter."
        }
        metaTask = Task { await loadMetadata(files, token: token) }
    }

    func loadDocuments() async { await load(folder: documentsURL, documents: true) }

    /// Kopiert einzelne MP3-Dateien in den Swifty-Ordner und öffnet ihn.
    func importFiles(_ urls: [URL]) async {
        let fm = FileManager.default
        prepareDocuments()
        var copied = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            var target = documentsURL.appendingPathComponent(url.lastPathComponent)
            var n = 2
            while fm.fileExists(atPath: target.path) {
                let base = url.deletingPathExtension().lastPathComponent
                target = documentsURL.appendingPathComponent("\(base) \(n).\(url.pathExtension)")
                n += 1
            }
            do {
                try fm.copyItem(at: url, to: target)
                copied += 1
            } catch {
                errorMessage = "„\(url.lastPathComponent)“ konnte nicht kopiert werden: \(error.localizedDescription)"
            }
        }
        await load(folder: documentsURL, documents: true)
        if copied > 0 { notice = "\(copied) Datei(en) hinzugefügt." }
    }

    func restoreLastFolder() async {
        guard folderURL == nil, !isLoading else { return }
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "lastSource") ?? "" {
        case "documents":
            await loadDocuments()
        case "folder":
            guard let data = defaults.data(forKey: "lastBookmark") else { return }
            var stale = false
            #if os(macOS)
            let options: URL.BookmarkResolutionOptions = [.withSecurityScope]
            #else
            let options: URL.BookmarkResolutionOptions = []
            #endif
            guard let url = try? URL(resolvingBookmarkData: data, options: options, relativeTo: nil, bookmarkDataIsStale: &stale) else { return }
            await load(folder: url)
        default:
            #if os(iOS)
            // Erster Start: den eigenen Ordner öffnen, damit er in der Dateien-App erscheint.
            await loadDocuments()
            #endif
        }
    }

    private func releaseFolder() {
        scopedFolder?.stopAccessingSecurityScopedResource()
        scopedFolder = nil
    }

    private func remember(_ picked: URL, documents: Bool) {
        let defaults = UserDefaults.standard
        if documents {
            defaults.set("documents", forKey: "lastSource")
            defaults.removeObject(forKey: "lastBookmark")
            return
        }
        defaults.set("folder", forKey: "lastSource")
        #if os(macOS)
        let options: URL.BookmarkCreationOptions = [.withSecurityScope]
        #else
        let options: URL.BookmarkCreationOptions = []
        #endif
        if let data = try? picked.bookmarkData(options: options, includingResourceValuesForKeys: nil, relativeTo: nil) {
            defaults.set(data, forKey: "lastBookmark")
        }
    }

    /// Legt eine kurze Anleitung in den Swifty-Ordner. Erst damit zeigt die Dateien-App den Ordner zuverlässig an.
    private func prepareDocuments() {
        let note = documentsURL.appendingPathComponent("So funktioniert Swifty.txt")
        guard !FileManager.default.fileExists(atPath: note.path) else { return }
        let text = "Lege hier MP3-Dateien oder ganze Ordner ab (Dateien-App, AirDrop, Computer per Kabel).\nÖffne danach Swifty.\n"
        try? text.write(to: note, atomically: true, encoding: .utf8)
    }

    // MARK: Metadaten (Titel, Interpret, Länge, BPM, Tonart)

    private func loadMetadata(_ files: [URL], token: UUID) async {
        var pending: [Track] = []
        func flush() {
            guard token == loadToken else { pending = []; return }
            for updated in pending {
                if let i = indexByID[updated.id] { tracks[i] = updated }
            }
            pending = []
        }
        for url in files {
            if Task.isCancelled || token != loadToken { return }
            let asset = AVURLAsset(url: url)
            var title: String?
            var artist = ""
            var duration: TimeInterval = 0
            var bpm = 0.0
            var key = ""
            if let d = try? await asset.load(.duration) { duration = CMTimeGetSeconds(d) }
            if let items = try? await asset.load(.commonMetadata) {
                for item in items {
                    guard let k = item.commonKey else { continue }
                    let value = try? await item.load(.stringValue)
                    if k == .commonKeyTitle { title = value }
                    if k == .commonKeyArtist { artist = value ?? "" }
                }
            }
            if let all = try? await asset.load(.metadata) {
                if let item = AVMetadataItem.metadataItems(from: all, filteredByIdentifier: .id3MetadataBeatsPerMinute).first,
                   let text = try? await item.load(.stringValue),
                   let value = Double(text.trimmingCharacters(in: .whitespaces)) {
                    bpm = value
                }
                if let item = AVMetadataItem.metadataItems(from: all, filteredByIdentifier: .id3MetadataInitialKey).first,
                   let text = try? await item.load(.stringValue) {
                    key = text
                }
            }
            pending.append(Track(path: url.standardizedFileURL.path, title: title, artist: artist, duration: duration, bpm: bpm, key: key))
            if pending.count >= 15 { flush() }
        }
        flush()
    }

    // MARK: Wiedergabe

    func select(_ track: Track, play shouldPlay: Bool = true) {
        selectedID = track.id
        if shouldPlay { play(track) } else { stopPlayer() }
    }

    func play(_ track: Track) {
        stopPlayer()
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let p = try AVAudioPlayer(contentsOf: track.url)
            p.volume = Float(volume)
            p.prepareToPlay()
            if previewFromMiddle && p.duration > 60 { p.currentTime = p.duration * 0.35 }
            p.play()
            player = p
            playerDuration = p.duration
            isPlaying = true
            jumpStep = 0
            timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tick() }
            }
        } catch {
            errorMessage = "„\(track.title)“ konnte nicht abgespielt werden: \(error.localizedDescription)"
        }
    }

    func togglePlayback() {
        if let p = player {
            if p.isPlaying { p.pause(); isPlaying = false } else { p.play(); isPlaying = true }
        } else if let t = current {
            play(t)
        }
    }

    func seek(to fraction: Double) {
        guard let p = player else { return }
        p.currentTime = max(0, min(1, fraction)) * p.duration
        tick()
    }

    /// Springt nacheinander auf 25, 50 und 75 Prozent.
    func jump() {
        guard let p = player else { return }
        let stops = [0.25, 0.5, 0.75]
        p.currentTime = p.duration * stops[jumpStep % stops.count]
        jumpStep += 1
        if !p.isPlaying { p.play(); isPlaying = true }
        tick()
    }

    func stopPlayer() {
        timer?.invalidate()
        timer = nil
        player?.stop()
        player = nil
        isPlaying = false
        progress = 0
        currentTime = 0
        playerDuration = 0
    }

    private func tick() {
        guard let p = player else { return }
        currentTime = p.currentTime
        progress = p.duration > 0 ? p.currentTime / p.duration : 0
        if !p.isPlaying && isPlaying { isPlaying = false }
    }

    // MARK: Sortieren

    func classify(_ category: SortCategory) {
        guard let track = current else { return }
        let wasOpen = classification.category(of: track) == nil
        classification.assign(track, to: category)
        persist()
        Haptics.tap()
        if wasOpen { advance(after: track) }
    }

    /// Ordnet einen beliebigen Titel aus der Liste neu zu, ohne die Wiedergabe zu ändern.
    func assign(_ track: Track, to category: SortCategory) {
        classification.assign(track, to: category)
        persist()
    }

    func clearCategory(of track: Track) {
        classification.remove(track)
        persist()
    }

    func undo() {
        guard let id = classification.undo() else { return }
        persist()
        if let t = tracks.first(where: { $0.id == id }) { select(t) }
    }

    func skip() {
        guard let track = current, let next = nextOpen(after: track), next.id != track.id else { return }
        select(next)
    }

    func resetAll() {
        classification = Classification()
        persist()
        stopPlayer()
        selectedID = tracks.first?.id
    }

    private func nextOpen(after track: Track) -> Track? {
        let open = unsorted
        guard let here = tracks.firstIndex(of: track) else { return open.first }
        return open.first { (tracks.firstIndex(of: $0) ?? 0) > here } ?? open.first
    }

    private func advance(after track: Track) {
        if let next = nextOpen(after: track) {
            select(next)
        } else {
            stopPlayer()
            selectedID = nil
            Haptics.done()
        }
    }

    // MARK: Speichern

    private var sessionsDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Swifty/sessions", isDirectory: true)
    }

    private func sessionFile(for folder: URL) -> URL {
        let digest = SHA256.hash(data: Data(folder.standardizedFileURL.path.utf8))
        let name = digest.prefix(8).map { String(format: "%02x", $0) }.joined()
        return sessionsDir.appendingPathComponent(name + ".json")
    }

    private func loadSnapshot(for folder: URL) -> SessionSnapshot {
        guard let data = try? Data(contentsOf: sessionFile(for: folder)),
              let snapshot = try? JSONDecoder().decode(SessionSnapshot.self, from: data) else { return SessionSnapshot() }
        return snapshot
    }

    private func persist() {
        guard let folder = folderURL else { return }
        let snapshot = SessionSnapshot.make(folder: folder, tracks: tracks, classification: classification)
        do {
            try FileManager.default.createDirectory(at: sessionsDir, withIntermediateDirectories: true)
            try JSONEncoder().encode(snapshot).write(to: sessionFile(for: folder), options: .atomic)
        } catch {
            errorMessage = "Der Sortierstand konnte nicht gespeichert werden: \(error.localizedDescription)"
        }
    }

    // MARK: Export

    private func mapper(root: String) -> (Track) -> String {
        guard let folder = folderURL else { return { $0.path } }
        return ExportPaths.mapper(folder: folder, root: root)
    }

    /// `root` ist der Ordnerpfad am Computer (leer = Gerätepfad).
    func exportXML(root: String) -> String {
        RekordboxXML.export(tracks: tracks, classification: classification, pathMapper: mapper(root: root))
    }

    /// Schreibt je Kategorie eine M3U8-Datei in den temporären Ordner und liefert ihre URLs.
    func m3u8Files(root: String) -> [URL] {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Swifty-Playlists", isDirectory: true)
        try? FileManager.default.removeItem(at: dir)
        do { try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true) } catch { return [] }
        var urls: [URL] = []
        for category in SortCategory.allCases where classification.count(in: category) > 0 {
            let text = PlaylistM3U8.make(tracks: tracks, classification: classification, category: category, pathMapper: mapper(root: root))
            let url = dir.appendingPathComponent("Swifty \(category.name).m3u8")
            if (try? text.write(to: url, atomically: true, encoding: .utf8)) != nil { urls.append(url) }
        }
        return urls
    }
}
