import Foundation

/// M3U8-Playlist je Kategorie (für Player und DJ-Programme, die kein Rekordbox-XML lesen).
public enum PlaylistM3U8 {
    public static func make(
        tracks: [Track],
        classification: Classification,
        category: Category,
        pathMapper: (Track) -> String = { $0.path }
    ) -> String {
        var out = "#EXTM3U\n"
        for track in classification.tracks(in: category, from: tracks) {
            let label = track.artist.isEmpty ? track.title : "\(track.artist) - \(track.title)"
            let clean = label.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
            out += "#EXTINF:\(Int(track.duration.rounded())),\(clean)\n\(pathMapper(track))\n"
        }
        return out
    }
}
