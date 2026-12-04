import XCTest
@testable import ColoringCore

final class ColoringCoreTests: XCTestCase {
    private let red = RGBAColor(red: 255, green: 0, blue: 0)
    private let blue = RGBAColor(red: 0, green: 0, blue: 255)

    func testUndoRestoresPreviousColorAndRedoReappliesIt() throws {
        var engine = ColoringEngine(artworkID: "mixtape-1985-001", artworkVersion: 1, validRegions: [1, 2, 3])
        try engine.fill(region: 1, color: red)
        try engine.fill(region: 1, color: blue)
        XCTAssertEqual(engine.color(for: 1), blue)
        XCTAssertTrue(engine.undo())
        XCTAssertEqual(engine.color(for: 1), red)
        XCTAssertTrue(engine.redo())
        XCTAssertEqual(engine.color(for: 1), blue)
    }

    func testNewFillClearsRedoHistory() throws {
        var engine = ColoringEngine(artworkID: "test", artworkVersion: 1, validRegions: [1, 2])
        try engine.fill(region: 1, color: red)
        XCTAssertTrue(engine.undo())
        try engine.fill(region: 2, color: blue)
        XCTAssertFalse(engine.redo())
    }

    func testResetClearsAllFills() throws {
        var engine = ColoringEngine(artworkID: "test", artworkVersion: 1, validRegions: [1, 2, 3])
        try engine.fill(region: 1, color: red)
        try engine.fill(region: 2, color: blue)

        engine.reset()

        XCTAssertTrue(engine.document.fills.isEmpty)
        XCTAssertEqual(engine.completion, 0)
    }

    func testInvalidRegionIsRejected() {
        var engine = ColoringEngine(artworkID: "test", artworkVersion: 1, validRegions: [1])
        XCTAssertThrowsError(try engine.fill(region: 99, color: red)) { error in
            XCTAssertEqual(error as? ColoringError, .invalidRegion(99))
        }
    }

    func testDocumentRoundTripsThroughJSON() throws {
        var engine = ColoringEngine(artworkID: "test", artworkVersion: 1, validRegions: [1])
        try engine.fill(region: 1, color: red)
        let data = try JSONEncoder().encode(engine.document)
        let restored = try JSONDecoder().decode(ColoringDocument.self, from: data)
        XCTAssertEqual(restored.artworkID, "test")
        XCTAssertEqual(restored.fills[1], red)
    }
}
