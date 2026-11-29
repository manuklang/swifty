import SwiftUI
import AVFoundation
import SwiftyCore

/// Zentrale App-Logik: Ordner laden, Titel abspielen, klassifizieren, exportieren.
@MainActor
final class Session: ObservableObject {
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var classification = Classification()
    @Published var selectedID: String?
    @Published private(set) var isPlaying = false
    @Published private(set) var progress: Double = 0
    @Published var errorMessage: String?
    @Published private(set) var folderName: String?

    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var scopedFolder: URL?

    var current: Track? { tracks.first { $0.id == selectedID } }
    var unsorted: [Track] { tracks.filter { classification.category(of: $0) == nil } }

    // MARK: Ordner

    func load(folder: URL) {
        stop()
        scopedFolder?.stopAccessingSecurityScopedResource()
        _ = folder.startAccessingSecurityScopedResource()
        scopedFolder = folder
        folderName = folder.lastPathComponent
        classification = Classification()

        let files = FolderScanner.mp3Files(in: folder)
        tracks = files.map { Track(url: $0) }
        selectedID = tracks.first?.id
        if files.isEmpty { errorMessage = "Im Ordner „\(folder.lastPathComponent)“ wurden keine MP3-Dateien gefunden." }

        Task { await loadMetadata(for: files) }
    }

    private func loadMetadata(for files: [URL]) async {
        for url in files {
            let asset = AVURLAsset(url: url)
            var title: String?, artist = "", duration: TimeInterval = 0
            if let d = try? await asset.load(.duration) { duration = CMTimeGetSeconds(d) }
            if let items = try? await asset.load(.commonMetadata) {
                for item in items {
                    guard let key = item.commonKey else { continue }
                    let value = try? await item.load(.stringValue)
                    if key == .commonKeyTitle { title = value }
                    if key == .commonKeyArtist { artist = value ?? "" }
                }
            }
            let updated = Track(url: url, title: title, artist: artist, duration: duration)
            if let i = tracks.firstIndex(where: { $0.id == updated.id }) { tracks[i] = updated }
        }
    }

    // MARK: Wiedergabe

    func select(_ track: Track) {
        selectedID = track.id
        play(track)
    }

    func play(_ track: Track) {
        stop()
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            let p = try AVAudioPlayer(contentsOf: track.url)
            p.prepareToPlay()
            p.play()
            player = p
            isPlaying = true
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
        progress = fraction
    }

    func stop() {
        timer?.invalidate(); timer = nil
        player?.stop(); player = nil
        isPlaying = false; progress = 0
    }

    private func tick() {
        guard let p = player else { return }
        progress = p.duration > 0 ? p.currentTime / p.duration : 0
        if !p.isPlaying && isPlaying && progress >= 0.99 { isPlaying = false }
    }

    // MARK: Klassifizieren

    func classify(_ category: Category) {
        guard let track = current else { return }
        classification.assign(track, to: category)
        advance(after: track)
    }

    func undo() {
        guard let id = classification.undo() else { return }
        selectedID = id
        if let t = current { play(t) }
    }

    private func advance(after track: Track) {
        let rest = unsorted
        let next = rest.first { t in
            (tracks.firstIndex(of: t) ?? 0) > (tracks.firstIndex(of: track) ?? 0)
        } ?? rest.first
        selectedID = next?.id
        if let next { play(next) } else { stop() }
    }

    // MARK: Export

    func exportXML() -> String {
        RekordboxXML.export(tracks: tracks, classification: classification)
    }
}
