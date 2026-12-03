import Foundation

public typealias RegionID = UInt32

public struct RGBAColor: Codable, Hashable, Sendable {
    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8
    public let alpha: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public struct ColoringDocument: Codable, Equatable, Sendable {
    public let artworkID: String
    public let artworkVersion: Int
    public var fills: [RegionID: RGBAColor]
    public var updatedAt: Date

    public init(artworkID: String, artworkVersion: Int, fills: [RegionID: RGBAColor] = [:], updatedAt: Date = Date()) {
        self.artworkID = artworkID
        self.artworkVersion = artworkVersion
        self.fills = fills
        self.updatedAt = updatedAt
    }
}

public struct ColoringOperation: Equatable, Sendable {
    public let regionID: RegionID
    public let previousColor: RGBAColor?
    public let newColor: RGBAColor?
}

public enum ColoringError: Error, Equatable {
    case invalidRegion(RegionID)
}

public struct ColoringEngine: Sendable {
    public private(set) var document: ColoringDocument
    private let validRegions: Set<RegionID>
    private var undoStack: [ColoringOperation] = []
    private var redoStack: [ColoringOperation] = []

    public init(artworkID: String, artworkVersion: Int, validRegions: Set<RegionID>) {
        self.document = ColoringDocument(artworkID: artworkID, artworkVersion: artworkVersion)
        self.validRegions = validRegions
    }

    public init(document: ColoringDocument, validRegions: Set<RegionID>) {
        self.document = document
        self.validRegions = validRegions
    }

    public func color(for regionID: RegionID) -> RGBAColor? {
        document.fills[regionID]
    }

    public mutating func fill(region: RegionID, color: RGBAColor?) throws {
        guard validRegions.contains(region) else { throw ColoringError.invalidRegion(region) }
        let operation = ColoringOperation(regionID: region, previousColor: document.fills[region], newColor: color)
        apply(operation)
        undoStack.append(operation)
        redoStack.removeAll()
    }

    @discardableResult
    public mutating func undo() -> Bool {
        guard let operation = undoStack.popLast() else { return false }
        apply(ColoringOperation(regionID: operation.regionID, previousColor: operation.newColor, newColor: operation.previousColor))
        redoStack.append(operation)
        return true
    }

    @discardableResult
    public mutating func redo() -> Bool {
        guard let operation = redoStack.popLast() else { return false }
        apply(operation)
        undoStack.append(operation)
        return true
    }

    public mutating func reset() {
        let operations = document.fills.map { ColoringOperation(regionID: $0.key, previousColor: $0.value, newColor: nil) }
        for operation in operations { apply(operation); undoStack.append(operation) }
        redoStack.removeAll()
    }

    public var completion: Double {
        guard !validRegions.isEmpty else { return 0 }
        return Double(document.fills.keys.filter(validRegions.contains).count) / Double(validRegions.count)
    }

    private mutating func apply(_ operation: ColoringOperation) {
        if let color = operation.newColor { document.fills[operation.regionID] = color }
        else { document.fills.removeValue(forKey: operation.regionID) }
        document.updatedAt = Date()
    }
}
