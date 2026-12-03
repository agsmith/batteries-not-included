import XCTest
@testable import ColoringCore

final class ArtworkPackageTests: XCTestCase {
    func testLoaderReadsManifestAndRegionMetadata() throws {
        let root = try makePackage()
        let package = try ArtworkPackageLoader.load(from: root)
        XCTAssertEqual(package.manifest.artworkID, "arcade-1985-001")
        XCTAssertEqual(package.colorableRegionIDs, [2])
    }

    func testLoaderRejectsPathTraversal() throws {
        let root = try makePackage(regionsPath: "../regions.json")
        XCTAssertThrowsError(try ArtworkPackageLoader.load(from: root)) { error in
            XCTAssertEqual(error as? ArtworkPackageError, .unsafeAssetPath("../regions.json"))
        }
    }

    func testDocumentStoreRestoresOfflineProgress() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("progress.json")
        var engine = ColoringEngine(artworkID: "arcade-1985-001", artworkVersion: 1, validRegions: [2])
        try engine.fill(region: 2, color: RGBAColor(red: 255, green: 0, blue: 0))
        let store = ColoringDocumentStore()
        try store.save(engine.document, to: url)
        let restored = try store.load(from: url)
        XCTAssertEqual(restored.fills[2], RGBAColor(red: 255, green: 0, blue: 0))
    }

    func testCatalogLoaderLoadsManifestReferences() throws {
        let root = try makePackage()
        let catalogURL = root.deletingLastPathComponent().appendingPathComponent("catalog.json")
        let relative = root.lastPathComponent + "/manifest.json"
        try Data("{\"schemaVersion\":1,\"catalogVersion\":1,\"artworks\":[\"\(relative)\"]}".utf8).write(to: catalogURL)
        let packages = try ArtworkCatalogLoader.load(from: catalogURL)
        XCTAssertEqual(packages.map(\.manifest.artworkID), ["arcade-1985-001"])
    }

    private func makePackage(regionsPath: String = "regions.json") throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let manifest = """
        {"schemaVersion":1,"artworkId":"arcade-1985-001","artworkVersion":1,"title":"Saturday at the Arcade","decade":"1980s","difficulty":"easy","regionCount":2,"width":10,"height":10,"accessTier":"free","assets":{"lineArt":"line-art.png","regionMap":"region-map.png","regions":"\(regionsPath)"}}
        """
        let regions = """
        {"schemaVersion":1,"regions":[{"id":1,"area":80,"x":0,"y":0,"width":10,"height":10,"colorable":false},{"id":2,"area":20,"x":1,"y":1,"width":8,"height":8,"colorable":true}]}
        """
        try Data(manifest.utf8).write(to: root.appendingPathComponent("manifest.json"))
        try Data(regions.utf8).write(to: root.appendingPathComponent("regions.json"))
        try Data().write(to: root.appendingPathComponent("line-art.png"))
        try Data().write(to: root.appendingPathComponent("region-map.png"))
        return root
    }
}
