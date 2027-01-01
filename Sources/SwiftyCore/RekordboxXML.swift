import Foundation

/// Erzeugt eine Rekordbox-kompatible XML-Datei (`DJ_PLAYLISTS`) mit einer Playlist pro Kategorie.
/// Dieses Format lesen rekordbox, Serato (per Import-Tools), VirtualDJ, Mixxx u. a.
public enum RekordboxXML {
    public static func export(
        tracks: [Track],
        classification: Classification,
        playlistPrefix: String = "",
        pathMapper: (Track) -> String = { $0.path }
    ) -> String {
        // Nur klassifizierte Titel kommen in die Collection; jede Datei genau einmal.
        var ids: [String: Int] = [:]
        var collection: [Track] = []
        for category in Category.allCases {
            for track in classification.tracks(in: category, from: tracks) where ids[track.id] == nil {
                collection.append(track)
                ids[track.id] = collection.count
            }
        }

        var xml = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
        xml += "<DJ_PLAYLISTS Version=\"1.0.0\">\n"
        xml += "  <PRODUCT Name=\"Swifty\" Version=\"1.1\" Company=\"Swifty\"/>\n"
        xml += "  <COLLECTION Entries=\"\(collection.count)\">\n"
        for track in collection {
            let id = ids[track.id]!
            xml += "    <TRACK TrackID=\"\(id)\" Name=\"\(escape(track.title))\" Artist=\"\(escape(track.artist))\""
            if track.bpm > 0 { xml += " AverageBpm=\"\(String(format: "%.2f", track.bpm))\"" }
            if !track.key.isEmpty { xml += " Tonality=\"\(escape(track.key))\"" }
            xml += " Kind=\"MP3 File\" TotalTime=\"\(Int(track.duration.rounded()))\""
            xml += " Location=\"\(escape(location(for: pathMapper(track))))\"/>\n"
        }
        xml += "  </COLLECTION>\n"
        xml += "  <PLAYLISTS>\n"
        xml += "    <NODE Type=\"0\" Name=\"ROOT\" Count=\"\(Category.allCases.count)\">\n"
        for category in Category.allCases {
            let members = classification.tracks(in: category, from: tracks)
            xml += "      <NODE Name=\"\(escape(playlistPrefix + category.name))\" Type=\"1\" KeyType=\"0\" Entries=\"\(members.count)\">\n"
            for track in members {
                xml += "        <TRACK Key=\"\(ids[track.id]!)\"/>\n"
            }
            xml += "      </NODE>\n"
        }
        xml += "    </NODE>\n"
        xml += "  </PLAYLISTS>\n"
        xml += "</DJ_PLAYLISTS>\n"
        return xml
    }

    /// `file://localhost/` + prozent-kodierter absoluter Pfad.
    public static func location(for path: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: ";?#")
        let encoded = path.addingPercentEncoding(withAllowedCharacters: allowed) ?? path
        return "file://localhost" + (encoded.hasPrefix("/") ? encoded : "/" + encoded)
    }

    /// Escaped XML-Sonderzeichen und entfernt in XML 1.0 unzulässige Steuerzeichen.
    public static func escape(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for scalar in s.unicodeScalars {
            switch scalar {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case "'": out += "&apos;"
            case "\u{9}", "\u{A}", "\u{D}": out += " "
            default:
                let v = scalar.value
                let valid = (v >= 0x20 && v <= 0xD7FF) || (v >= 0xE000 && v <= 0xFFFD) || v >= 0x10000
                if valid { out.unicodeScalars.append(scalar) }
            }
        }
        return out
    }
}
