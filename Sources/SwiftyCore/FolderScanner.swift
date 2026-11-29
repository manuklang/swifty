import Foundation

public enum FolderScanner {
    /// Findet rekursiv alle `.mp3`-Dateien (Groß-/Kleinschreibung egal), sortiert nach Pfad.
    /// Versteckte Dateien (z. B. macOS-`._*`-Resource-Forks) werden ignoriert.
    public static func mp3Files(in folder: URL) -> [URL] {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }

        var result: [URL] = []
        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "mp3" else { continue }
            let isFile = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
            if isFile { result.append(url.standardizedFileURL) }
        }
        return result.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
    }
}
