import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import ColoringCore

public enum ColoringRendererError: Error, Equatable {
    case cannotDecodeImage
    case unsupportedPixelFormat
    case sizeMismatch
}

/// A lossless 32-bit region-ID raster. IDs are encoded big-endian as RGBA bytes.
public struct RegionMap: Sendable {
    public let width: Int
    public let height: Int
    private let ids: [RegionID]

    public init(width: Int, height: Int, ids: [RegionID]) throws {
        guard width > 0, height > 0, ids.count == width * height else { throw ColoringRendererError.cannotDecodeImage }
        self.width = width
        self.height = height
        self.ids = ids
    }

    public init(cgImage: CGImage) throws {
        let imageWidth = cgImage.width
        let imageHeight = cgImage.height
        guard imageWidth > 0, imageHeight > 0 else { throw ColoringRendererError.cannotDecodeImage }
        guard let data = cgImage.dataProvider?.data, let bytes = CFDataGetBytePtr(data) else {
            throw ColoringRendererError.unsupportedPixelFormat
        }
        if cgImage.bitsPerComponent != 8 || (cgImage.bitsPerPixel != 24 && cgImage.bitsPerPixel != 32) {
            width = imageWidth; height = imageHeight; ids = try Self.decodeIndexedImage(cgImage, width: imageWidth, height: imageHeight); return
        }
        if cgImage.bitsPerPixel == 24 {
            let bytesPerRow = cgImage.bytesPerRow
            let decodedIDs = (0..<imageHeight).flatMap { y in
                (0..<imageWidth).map { x in
                    let base = y * bytesPerRow + x * 3
                    return UInt32(bytes[base]) << 16 | UInt32(bytes[base + 1]) << 8 | UInt32(bytes[base + 2])
                }
            }
            width = imageWidth
            height = imageHeight
            ids = decodedIDs
            return
        }
        if cgImage.bitsPerPixel != 32 {
            width = imageWidth; height = imageHeight; ids = try Self.decodeIndexedImage(cgImage, width: imageWidth, height: imageHeight); return
        }
        let alphaInfo = cgImage.alphaInfo
        let byteOrder = cgImage.bitmapInfo.intersection(.byteOrderMask)
        guard alphaInfo == .last || alphaInfo == .first || alphaInfo == .none || alphaInfo == .noneSkipLast || alphaInfo == .noneSkipFirst || alphaInfo == .premultipliedLast || alphaInfo == .premultipliedFirst else { throw ColoringRendererError.unsupportedPixelFormat }
        let offsets: (Int, Int, Int, Int)
        if byteOrder == .byteOrder32Big || byteOrder == [] {
            offsets = alphaInfo == .last || alphaInfo == .noneSkipLast || alphaInfo == .none || alphaInfo == .premultipliedLast ? (0, 1, 2, 3) : (1, 2, 3, 0)
        } else if byteOrder == .byteOrder32Little {
            offsets = alphaInfo == .last || alphaInfo == .noneSkipLast || alphaInfo == .none || alphaInfo == .premultipliedLast ? (3, 2, 1, 0) : (2, 1, 0, 3)
        } else {
            width = imageWidth; height = imageHeight; ids = try Self.decodeIndexedImage(cgImage, width: imageWidth, height: imageHeight); return
        }
        let bytesPerRow = cgImage.bytesPerRow
        let decodedIDs = (0..<imageHeight).flatMap { y in
            (0..<imageWidth).map { x in
                let base = y * bytesPerRow + x * 4
                return UInt32(bytes[base + offsets.0]) << 16 | UInt32(bytes[base + offsets.1]) << 8 | UInt32(bytes[base + offsets.2])
            }
        }
        width = imageWidth
        height = imageHeight
        ids = decodedIDs
    }

    private static func decodeIndexedImage(_ image: CGImage, width: Int, height: Int) throws -> [RegionID] {
        var pixels = [UInt8](repeating: 0, count: width * height * 3)
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 3, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { throw ColoringRendererError.unsupportedPixelFormat }
        context.interpolationQuality = .none
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (0..<height).flatMap { y in
            (0..<width).map { x in
                let base = y * width * 3 + x * 3
                return UInt32(pixels[base]) << 16 | UInt32(pixels[base + 1]) << 8 | UInt32(pixels[base + 2])
            }
        }
    }


    public init(contentsOf url: URL) throws {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw ColoringRendererError.cannotDecodeImage
        }
        try self.init(cgImage: image)
    }

    public func regionID(atArtworkPoint point: CGPoint) -> RegionID? {
        let x = Int(point.x.rounded(.down))
        let y = Int(point.y.rounded(.down))
        guard x >= 0, x < width, y >= 0, y < height else { return nil }
        return ids[y * width + x]
    }
}

public struct ColoringCompositor {
    public let regionMap: RegionMap
    public let lineArt: CGImage

    public init(regionMap: RegionMap, lineArt: CGImage) throws {
        guard regionMap.width == lineArt.width, regionMap.height == lineArt.height else { throw ColoringRendererError.sizeMismatch }
        self.regionMap = regionMap
        self.lineArt = lineArt
    }

    public init(regionMapURL: URL, lineArtURL: URL) throws {
        try self.init(regionMap: RegionMap(contentsOf: regionMapURL), lineArt: Self.loadImage(at: lineArtURL))
    }

    public func regionID(atArtworkPoint point: CGPoint, colorableRegions: Set<RegionID>) -> RegionID? {
        guard let id = regionMap.regionID(atArtworkPoint: point), colorableRegions.contains(id) else { return nil }
        return id
    }

    public func image(fills: [RegionID: RGBAColor], strokes: [CrayonStroke] = []) throws -> CGImage {
        var pixels = [UInt8](repeating: 255, count: regionMap.width * regionMap.height * 4)
        for y in 0..<regionMap.height {
            for x in 0..<regionMap.width {
                let index = (y * regionMap.width + x) * 4
                guard let id = regionMap.regionID(atArtworkPoint: CGPoint(x: x, y: y)), let color = fills[id] else { continue }
                pixels[index] = color.red; pixels[index + 1] = color.green; pixels[index + 2] = color.blue; pixels[index + 3] = color.alpha
            }
        }
        for stroke in strokes {
            guard stroke.points.count > 1 else { continue }
            let radius = max(1, stroke.width / 2)
            let minX = max(0, Int(stroke.points.map(\.x).min()! - radius))
            let maxX = min(regionMap.width - 1, Int(stroke.points.map(\.x).max()! + radius))
            let minY = max(0, Int(stroke.points.map(\.y).min()! - radius))
            let maxY = min(regionMap.height - 1, Int(stroke.points.map(\.y).max()! + radius))
            for y in minY...maxY {
                for x in minX...maxX {
                    guard regionMap.regionID(atArtworkPoint: CGPoint(x: x, y: y)) == stroke.regionID,
                          Self.distanceSquared(from: CGPoint(x: x, y: y), to: stroke.points) <= radius * radius else { continue }
                    // Keep the dry-brush variation, but make the selected
                    // pigment read as a full, saturated color.
                    let grain = ((x * 17 + y * 31 + stroke.points.count * 7) % 9) < 2 ? 0.68 : 0.92
                    let index = (y * regionMap.width + x) * 4
                    pixels[index] = Self.blend(pixels[index], stroke.color.red, alpha: grain)
                    pixels[index + 1] = Self.blend(pixels[index + 1], stroke.color.green, alpha: grain)
                    pixels[index + 2] = Self.blend(pixels[index + 2], stroke.color.blue, alpha: grain)
                }
            }
        }
        guard let context = CGContext(data: &pixels, width: regionMap.width, height: regionMap.height, bitsPerComponent: 8, bytesPerRow: regionMap.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), let output = context.makeImage() else {
            throw ColoringRendererError.cannotDecodeImage
        }
        guard let compositingContext = CGContext(data: nil, width: regionMap.width, height: regionMap.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {
            throw ColoringRendererError.cannotDecodeImage
        }
        compositingContext.draw(output, in: CGRect(x: 0, y: 0, width: regionMap.width, height: regionMap.height))
        // Generated line art may be an opaque white-background PNG. Multiply
        // preserves the fill beneath white while retaining black outlines.
        compositingContext.setBlendMode(.multiply)
        compositingContext.draw(lineArt, in: CGRect(x: 0, y: 0, width: regionMap.width, height: regionMap.height))
        guard let finalImage = compositingContext.makeImage() else { throw ColoringRendererError.cannotDecodeImage }
        return finalImage
    }

    private static func blend(_ base: UInt8, _ pigment: UInt8, alpha: CGFloat) -> UInt8 {
        UInt8((CGFloat(base) * (1 - alpha) + CGFloat(pigment) * alpha).rounded())
    }

    private static func distanceSquared(from point: CGPoint, to path: [CGPoint]) -> CGFloat {
        path.dropFirst().enumerated().map { index, end in
            let start = path[index]
            let dx = end.x - start.x
            let dy = end.y - start.y
            let lengthSquared = dx * dx + dy * dy
            let t = lengthSquared == 0 ? 0 : min(1, max(0, ((point.x - start.x) * dx + (point.y - start.y) * dy) / lengthSquared))
            let closest = CGPoint(x: start.x + t * dx, y: start.y + t * dy)
            let offsetX = point.x - closest.x
            let offsetY = point.y - closest.y
            return offsetX * offsetX + offsetY * offsetY
        }.min() ?? .infinity
    }

    private static func loadImage(at url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ColoringRendererError.cannotDecodeImage }
        return image
    }
}

public struct CrayonStroke {
    public let regionID: RegionID
    public let points: [CGPoint]
    public let color: RGBAColor
    public let width: CGFloat

    public init(regionID: RegionID, points: [CGPoint], color: RGBAColor, width: CGFloat = 11) {
        self.regionID = regionID
        self.points = points
        self.color = color
        self.width = width
    }
}

public enum PNGExporter {
    public static func write(_ image: CGImage, to url: URL) throws {
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ColoringRendererError.cannotDecodeImage
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw ColoringRendererError.cannotDecodeImage }
    }
}
