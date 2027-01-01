import Foundation

/// Gespeicherter Sortierstand eines Ordners. Pfade sind relativ zum Ordner, damit der Stand auch dann passt,
/// wenn iOS den Ordner beim nächsten Start unter einem anderen absoluten Pfad bereitstellt.
public struct SessionSnapshot: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable {
        public var path: String
        public var category: Category
        public init(path: String, category: Category) { self.path = path; self.category = category }
    }

    public var entries: [Entry]
    public init(entries: [Entry] = []) { self.entries = entries }

    /// Pfad der Datei relativ zum Ordner; liegt sie nicht darin, bleibt der Pfad unverändert.
    public static func relativePath(of file: String, in folder: String) -> String {
        let base = folder.hasSuffix("/") ? folder : folder + "/"
        return file.hasPrefix(base) ? String(file.dropFirst(base.count)) : file
    }

    public static func make(folder: URL, tracks: [Track], classification: Classification) -> SessionSnapshot {
        let root = folder.standardizedFileURL.path
        let byID = Dictionary(tracks.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var entries: [Entry] = []
        for id in classification.history {
            guard let track = byID[id], let category = classification.category(of: track) else { continue }
            entries.append(Entry(path: relativePath(of: track.path, in: root), category: category))
        }
        return SessionSnapshot(entries: entries)
    }

    /// Wendet den Stand auf die aktuell gefundenen Titel an. Gelöschte Dateien fallen weg.
    public func restore(tracks: [Track], folder: URL) -> Classification {
        let root = folder.standardizedFileURL.path
        var byRelative: [String: Track] = [:]
        for track in tracks { byRelative[Self.relativePath(of: track.path, in: root)] = track }
        var result = Classification()
        for entry in entries {
            if let track = byRelative[entry.path] { result.assign(track, to: entry.category) }
        }
        return result
    }
}

/// Pfad-Umschreibung für den Export: Die Dateien liegen auf dem Gerät, die DJ-Software aber auf dem Computer.
public enum ExportPaths {
    /// `root` ist der Ordnerpfad am Computer, z. B. `/Users/du/Music/Techno` oder `C:\Musik\Techno`.
    /// Leer bedeutet: Gerätepfad unverändert lassen.
    public static func mapper(folder: URL, root: String) -> (Track) -> String {
        let trimmed = root.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return { $0.path } }
        var base = trimmed.replacingOccurrences(of: "\\", with: "/")
        while base.count > 1 && base.hasSuffix("/") { base.removeLast() }
        let folderPath = folder.standardizedFileURL.path
        return { track in
            base + "/" + SessionSnapshot.relativePath(of: track.path, in: folderPath)
        }
    }
}
