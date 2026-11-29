import Foundation

/// Die vier Sortier-Kategorien. Jede ist einer Wischrichtung zugeordnet.
public enum Category: String, CaseIterable, Codable, Hashable, Sendable {
    case peak = "Peak"
    case easy = "Easy"
    case midfield = "Midfield"
    case thrash = "Thrash"

    public var name: String { rawValue }

    /// Wischrichtung -> Kategorie (rechts Peak, links Easy, oben Midfield, unten Thrash).
    public enum Direction: Sendable { case left, right, up, down }

    public init(direction: Direction) {
        switch direction {
        case .right: self = .peak
        case .left: self = .easy
        case .up: self = .midfield
        case .down: self = .thrash
        }
    }

    public var direction: Direction {
        switch self {
        case .peak: return .right
        case .easy: return .left
        case .midfield: return .up
        case .thrash: return .down
        }
    }
}
