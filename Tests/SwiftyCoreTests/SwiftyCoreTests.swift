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

final class SwiftyCoreExtraTests: XCTestCase {
    private func sample() -> (URL, [Track], Classification) {
        let folder = URL(fileURLWithPath: "/var/mobile/Swifty")
        let tracks = [
            Track(path: "/var/mobile/Swifty/a.mp3", title: "A", artist: "X", duration: 61.2, bpm: 126, key: "8A"),
            Track(path: "/var/mobile/Swifty/sub/b.mp3"),
            Track(path: "/var/mobile/Swifty/c.mp3")
        ]
        var c = Classification()
        c.assign(tracks[1], to: .easy)
        c.assign(tracks[0], to: .peak)
        return (folder, tracks, c)
    }

    func testSnapshotRoundTripUsesRelativePathsAndSurvivesMovedFolder() throws {
        let (folder, tracks, c) = sample()
        let snap = SessionSnapshot.make(folder: folder, tracks: tracks, classification: c)
        XCTAssertEqual(snap.entries.map { $0.path }, ["sub/b.mp3", "a.mp3"])
        let data = try JSONEncoder().encode(snap)
        let back = try JSONDecoder().decode(SessionSnapshot.self, from: data)

        let moved = URL(fileURLWithPath: "/var/mobile/Containers/Other")
        let movedTracks = tracks.map { Track(path: $0.path.replacingOccurrences(of: "/var/mobile/Swifty", with: moved.path)) }
        let restored = back.restore(tracks: movedTracks, folder: moved)
        XCTAssertEqual(restored.total, 2)
        XCTAssertEqual(restored.category(of: movedTracks[0]), .peak)
        XCTAssertEqual(restored.category(of: movedTracks[1]), .easy)
        XCTAssertNil(restored.category(of: movedTracks[2]))
    }

    func testSnapshotIgnoresFilesThatDisappeared() {
        let (folder, tracks, c) = sample()
        let snap = SessionSnapshot.make(folder: folder, tracks: tracks, classification: c)
        let restored = snap.restore(tracks: [tracks[0]], folder: folder)
        XCTAssertEqual(restored.total, 1)
    }

    func testExportPathMapperRewritesRoot() {
        let (folder, tracks, _) = sample()
        XCTAssertEqual(ExportPaths.mapper(folder: folder, root: "/Users/me/Music/Techno/")(tracks[1]), "/Users/me/Music/Techno/sub/b.mp3")
        XCTAssertEqual(ExportPaths.mapper(folder: folder, root: "C:\\Musik\\Techno")(tracks[0]), "C:/Musik/Techno/a.mp3")
        XCTAssertEqual(ExportPaths.mapper(folder: folder, root: "  ")(tracks[0]), tracks[0].path)
    }

    func testXMLContainsBpmKeyAndMappedLocation() {
        let (folder, tracks, c) = sample()
        let xml = RekordboxXML.export(tracks: tracks, classification: c,
                                      pathMapper: ExportPaths.mapper(folder: folder, root: "/Users/me/Music"))
        XCTAssertTrue(xml.contains("AverageBpm=\"126.00\" Tonality=\"8A\""))
        XCTAssertTrue(xml.contains("Location=\"file://localhost/Users/me/Music/a.mp3\""))
        XCTAssertTrue(xml.contains("Location=\"file://localhost/Users/me/Music/sub/b.mp3\""))
    }

    func testM3U8PerCategory() {
        let (folder, tracks, c) = sample()
        let text = PlaylistM3U8.make(tracks: tracks, classification: c, category: .peak,
                                     pathMapper: ExportPaths.mapper(folder: folder, root: "/m"))
        XCTAssertEqual(text, "#EXTM3U\n#EXTINF:61,X - A\n/m/a.mp3\n")
        XCTAssertEqual(PlaylistM3U8.make(tracks: tracks, classification: c, category: .thrash), "#EXTM3U\n")
    }
}
