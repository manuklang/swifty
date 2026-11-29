import XCTest
#if canImport(FoundationXML)
import FoundationXML
#endif
@testable import SwiftyCore

final class SwiftyCoreTests: XCTestCase {

    func testDirectionMapping() {
        XCTAssertEqual(Category(direction: .right), .peak)
        XCTAssertEqual(Category(direction: .left), .easy)
        XCTAssertEqual(Category(direction: .up), .midfield)
        XCTAssertEqual(Category(direction: .down), .thrash)
        for c in Category.allCases { XCTAssertEqual(Category(direction: c.direction), c) }
    }

    func testClassificationAssignUndoAndReassign() {
        let a = Track(path: "/m/a.mp3"), b = Track(path: "/m/b.mp3")
        var c = Classification()
        c.assign(a, to: .peak)
        c.assign(b, to: .easy)
        c.assign(a, to: .thrash) // umsortieren
        XCTAssertEqual(c.category(of: a), .thrash)
        XCTAssertEqual(c.count(in: .peak), 0)
        XCTAssertEqual(c.total, 2)
        XCTAssertEqual(c.undo(), a.id)
        XCTAssertNil(c.category(of: a))
        XCTAssertEqual(c.undo(), b.id)
        XCTAssertNil(c.undo())
        XCTAssertEqual(c.total, 0)
    }

    func testCodableRoundTrip() throws {
        var c = Classification()
        c.assign(Track(path: "/m/a.mp3"), to: .midfield)
        let data = try JSONEncoder().encode(c)
        let back = try JSONDecoder().decode(Classification.self, from: data)
        XCTAssertEqual(c, back)
    }

    func testXMLIsWellFormedAndComplete() throws {
        let tracks = [
            Track(path: "/Music/A & B <x>.mp3", title: "A & B \"q\"", artist: "Ü'mlaut", duration: 200.4),
            Track(path: "/Music/ü ö/two #1.mp3", title: nil, artist: "", duration: 0),
            Track(path: "/Music/unsorted.mp3")
        ]
        var c = Classification()
        c.assign(tracks[0], to: .peak)
        c.assign(tracks[1], to: .thrash)
        let xml = RekordboxXML.export(tracks: tracks, classification: c)

        let doc = try XMLDocument(xmlString: xml, options: [])
        let root = try XCTUnwrap(doc.rootElement())
        XCTAssertEqual(root.name, "DJ_PLAYLISTS")
        XCTAssertEqual(try doc.nodes(forXPath: "//COLLECTION/TRACK").count, 2) // unsortierter fehlt
        XCTAssertEqual(try doc.nodes(forXPath: "//NODE[@Name='ROOT']/NODE").count, 4)
        for name in ["Peak", "Easy", "Midfield", "Thrash"] {
            XCTAssertEqual(try doc.nodes(forXPath: "//NODE[@Name='\(name)']").count, 1)
        }
        XCTAssertEqual(try doc.nodes(forXPath: "//NODE[@Name='Peak']/TRACK").count, 1)
        XCTAssertEqual(try doc.nodes(forXPath: "//NODE[@Name='Easy']/TRACK").count, 0)
        let name = (try doc.nodes(forXPath: "//COLLECTION/TRACK[1]/@Name")).first?.stringValue
        XCTAssertEqual(name, "A & B \"q\"")
        let loc = (try doc.nodes(forXPath: "//COLLECTION/TRACK[2]/@Location")).first?.stringValue
        XCTAssertEqual(loc, "file://localhost/Music/%C3%BC%20%C3%B6/two%20%231.mp3")
    }

    func testEscapeStripsInvalidControlChars() {
        XCTAssertEqual(RekordboxXML.escape("a\u{0}b\u{1B}c"), "abc")
        XCTAssertEqual(RekordboxXML.escape("<&>"), "&lt;&amp;&gt;")
    }

    func testFolderScannerFindsMP3Recursively() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("swifty-\(UUID().uuidString)")
        let sub = root.appendingPathComponent("sub")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        for p in ["a.mp3", "B.MP3", "c.wav", "sub/d.mp3", ".hidden.mp3"] {
            FileManager.default.createFile(atPath: root.appendingPathComponent(p).path, contents: Data([0]))
        }
        let names = FolderScanner.mp3Files(in: root).map { $0.lastPathComponent }
        XCTAssertEqual(names, ["a.mp3", "B.MP3", "d.mp3"])
    }
}
