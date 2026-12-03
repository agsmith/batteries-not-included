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
        width = cgImage.width
        height = cgImage.height
        guard width > 0, height > 0 else { throw ColoringRendererError.cannotDecodeImage }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.last.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { throw ColoringRendererError.unsupportedPixelFormat }
        context.interpolationQuality = .none
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        ids = stride(from: 0, to: pixels.count, by: 4).map {
            UInt32(pixels[$0]) << 24 | UInt32(pixels[$0 + 1]) << 16 | UInt32(pixels[$0 + 2]) << 8 | UInt32(pixels[$0 + 3])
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

    public func image(fills: [RegionID: RGBAColor]) throws -> CGImage {
        var pixels = [UInt8](repeating: 255, count: regionMap.width * regionMap.height * 4)
        for y in 0..<regionMap.height {
            for x in 0..<regionMap.width {
                let index = (y * regionMap.width + x) * 4
                guard let id = regionMap.regionID(atArtworkPoint: CGPoint(x: x, y: y)), let color = fills[id] else { continue }
                pixels[index] = color.red; pixels[index + 1] = color.green; pixels[index + 2] = color.blue; pixels[index + 3] = color.alpha
            }
        }
        guard let context = CGContext(data: &pixels, width: regionMap.width, height: regionMap.height, bitsPerComponent: 8, bytesPerRow: regionMap.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), let output = context.makeImage() else {
            throw ColoringRendererError.cannotDecodeImage
        }
        guard let compositingContext = CGContext(data: nil, width: regionMap.width, height: regionMap.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {
            throw ColoringRendererError.cannotDecodeImage
        }
        compositingContext.draw(output, in: CGRect(x: 0, y: 0, width: regionMap.width, height: regionMap.height))
        compositingContext.draw(lineArt, in: CGRect(x: 0, y: 0, width: regionMap.width, height: regionMap.height))
        guard let finalImage = compositingContext.makeImage() else { throw ColoringRendererError.cannotDecodeImage }
        return finalImage
    }

    private static func loadImage(at url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw ColoringRendererError.cannotDecodeImage }
        return image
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
