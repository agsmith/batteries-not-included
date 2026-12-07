import CoreGraphics
import ImageIO
import XCTest
import ColoringCore
@testable import ColoringRenderer

final class ColoringRendererTests: XCTestCase {
    func testRegionLookupUsesArtworkCoordinatesAndRejectsOutsidePoints() throws {
        let map = try RegionMap(width: 2, height: 1, ids: [1, 2])
        XCTAssertEqual(map.regionID(atArtworkPoint: CGPoint(x: 0, y: 0)), 1)
        XCTAssertEqual(map.regionID(atArtworkPoint: CGPoint(x: 1, y: 0)), 2)
        XCTAssertNil(map.regionID(atArtworkPoint: CGPoint(x: 2, y: 0)))
    }

    func testColorableLookupRejectsBoundaryRegion() throws {
        let map = try RegionMap(width: 2, height: 1, ids: [1, 2])
        let lineArt = try makeImage(width: 2, height: 1, pixels: [0, 0, 0, 0, 0, 0, 0, 0])
        let compositor = try ColoringCompositor(regionMap: map, lineArt: lineArt)
        XCTAssertNil(compositor.regionID(atArtworkPoint: CGPoint(x: 0, y: 0), colorableRegions: [2]))
        XCTAssertEqual(compositor.regionID(atArtworkPoint: CGPoint(x: 1, y: 0), colorableRegions: [2]), 2)
    }

    func testCheckedInArtworkPackageDecodesFromPNGFiles() throws {
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let artwork = repo.appendingPathComponent("content/Artwork/arcade-1985-001")
        let map = try RegionMap(contentsOf: artwork.appendingPathComponent("region-map.png"))
        _ = try ColoringCompositor(regionMap: map, lineArt: Self.loadImage(at: artwork.appendingPathComponent("line-art.png")))
    }

    func testOpaqueWhiteLineArtPreservesTheFillBelowIt() throws {
        let map = try RegionMap(width: 1, height: 1, ids: [1])
        let lineArt = try Self.makeImage(width: 1, height: 1, pixels: [255, 255, 255, 255])
        let compositor = try ColoringCompositor(regionMap: map, lineArt: lineArt)
        let image = try compositor.image(fills: [1: RGBAColor(red: 255, green: 0, blue: 0)])
        guard let data = image.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { XCTFail("Missing rendered pixels"); return }
        XCTAssertEqual(Array(UnsafeBufferPointer(start: bytes, count: 4)), [255, 0, 0, 255])
    }

    func testCrayonStrokeIsClippedToItsRegion() throws {
        let map = try RegionMap(width: 3, height: 2, ids: [1, 1, 2, 2, 2, 2])
        let lineArt = try Self.makeImage(width: 3, height: 2, pixels: [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255])
        let compositor = try ColoringCompositor(regionMap: map, lineArt: lineArt)
        let stroke = CrayonStroke(regionID: 1, points: [CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 0)], color: RGBAColor(red: 255, green: 0, blue: 0), width: 1)
        let image = try compositor.image(fills: [:], strokes: [stroke])
        guard let data = image.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { XCTFail("Missing rendered pixels"); return }
        XCTAssertLessThan(bytes[1], 255)
        XCTAssertEqual(Array(UnsafeBufferPointer(start: bytes + 8, count: 4)), [255, 255, 255, 255])
    }

    func testEraserRestoresTheUnderlyingFill() throws {
        let map = try RegionMap(width: 3, height: 1, ids: [1, 1, 1])
        let lineArt = try Self.makeImage(width: 3, height: 1, pixels: [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255])
        let compositor = try ColoringCompositor(regionMap: map, lineArt: lineArt)
        let red = CrayonStroke(regionID: 1, points: [CGPoint(x: 0, y: 0), CGPoint(x: 2, y: 0)], color: RGBAColor(red: 255, green: 0, blue: 0), width: 1)
        let eraser = CrayonStroke(regionID: 1, points: [CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 0)], color: RGBAColor(red: 0, green: 0, blue: 0), width: 1, style: .eraser)
        let image = try compositor.image(fills: [1: RGBAColor(red: 0, green: 0, blue: 255)], strokes: [red, eraser])
        guard let data = image.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else { XCTFail("Missing rendered pixels"); return }
        XCTAssertEqual(Array(UnsafeBufferPointer(start: bytes + 4, count: 4)), [0, 0, 255, 255])
    }

    private static func loadImage(at url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ColoringRendererError.cannotDecodeImage }
        return image
    }

    private static func makeImage(width: Int, height: Int, pixels: [UInt8]) throws -> CGImage {
        guard let provider = CGDataProvider(data: Data(pixels) as CFData), let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { throw ColoringRendererError.cannotDecodeImage }
        return image
    }

    private func makeImage(width: Int, height: Int, pixels: [UInt8]) throws -> CGImage {
        let provider = CGDataProvider(data: Data(pixels) as CFData)
        guard let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), provider: provider!, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { throw ColoringRendererError.cannotDecodeImage }
        return image
    }
}
