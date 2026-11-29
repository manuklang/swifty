import Foundation

/// Hält die Zuordnung Titel -> Kategorie samt Undo-Verlauf.
public struct Classification: Codable, Equatable, Sendable {
    public private(set) var assignments: [String: Category] = [:]
    /// Reihenfolge der Zuordnungen (für Undo und stabile Playlist-Reihenfolge).
    public private(set) var history: [String] = []

    public init() {}

    public func category(of track: Track) -> Category? { assignments[track.id] }

    public mutating func assign(_ track: Track, to category: Category) {
        assignments[track.id] = category
        history.removeAll { $0 == track.id }
        history.append(track.id)
    }

    public mutating func remove(_ track: Track) {
        assignments[track.id] = nil
        history.removeAll { $0 == track.id }
    }

    /// Macht die letzte Zuordnung rückgängig und liefert die betroffene Track-ID.
    @discardableResult
    public mutating func undo() -> String? {
        guard let last = history.popLast() else { return nil }
        assignments[last] = nil
        return last
    }

    /// Titel einer Kategorie in Zuordnungs-Reihenfolge.
    public func tracks(in category: Category, from all: [Track]) -> [Track] {
        let byID = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return history.compactMap { id in
            assignments[id] == category ? byID[id] : nil
        }
    }

    public func count(in category: Category) -> Int {
        assignments.values.filter { $0 == category }.count
    }

    public var total: Int { assignments.count }
}
