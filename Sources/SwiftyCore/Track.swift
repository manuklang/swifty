import Foundation

/// Ein MP3-Titel aus dem gewählten Ordner.
public struct Track: Identifiable, Hashable, Codable, Sendable {
    /// Stabile ID: der Dateipfad (standardisiert).
    public var id: String { path }
    public let path: String
    public var title: String
    public var artist: String
    public var duration: TimeInterval
    public var bpm: Double
    public var key: String

    public var url: URL { URL(fileURLWithPath: path) }

    public init(path: String, title: String? = nil, artist: String = "", duration: TimeInterval = 0, bpm: Double = 0, key: String = "") {
        self.path = path
        let fallback = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.title = trimmed.isEmpty ? fallback : trimmed
        self.artist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        self.duration = duration.isFinite && duration > 0 ? duration : 0
        self.bpm = bpm.isFinite && bpm > 0 ? bpm : 0
        self.key = key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public init(url: URL, title: String? = nil, artist: String = "", duration: TimeInterval = 0, bpm: Double = 0, key: String = "") {
        self.init(path: url.standardizedFileURL.path, title: title, artist: artist, duration: duration, bpm: bpm, key: key)
    }
}
