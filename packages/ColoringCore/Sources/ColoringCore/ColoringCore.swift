import Foundation

public typealias RegionID = UInt32

public struct ArtworkManifest: Codable, Equatable, Sendable {
    public struct Assets: Codable, Equatable, Sendable {
        public let lineArt: String
        public let regionMap: String
        public let regions: String
        public let thumbnail: String?
        public let preview: String?

        private enum CodingKeys: String, CodingKey {
            case lineArt, regionMap, regions, thumbnail, preview
        }

        public init(lineArt: String, regionMap: String, regions: String, thumbnail: String? = nil, preview: String? = nil) {
            self.lineArt = lineArt
            self.regionMap = regionMap
            self.regions = regions
            self.thumbnail = thumbnail
            self.preview = preview
        }
    }

    public let schemaVersion: Int
    public let artworkID: String
    public let artworkVersion: Int
    public let title: String
    public let decade: String
    public let difficulty: String
    public let regionCount: Int
    public let width: Int
    public let height: Int
    public let accessTier: String
    public let assets: Assets

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, artworkID = "artworkId", artworkVersion, title, decade, difficulty, regionCount, width, height, accessTier, assets
    }

    public init(schemaVersion: Int = 1, artworkID: String, artworkVersion: Int, title: String, decade: String, difficulty: String, regionCount: Int, width: Int, height: Int, accessTier: String, assets: Assets) {
        self.schemaVersion = schemaVersion
        self.artworkID = artworkID
        self.artworkVersion = artworkVersion
        self.title = title
        self.decade = decade
        self.difficulty = difficulty
        self.regionCount = regionCount
        self.width = width
        self.height = height
        self.accessTier = accessTier
        self.assets = assets
    }
}

public struct ArtworkRegion: Codable, Equatable, Sendable {
    public let id: RegionID
    public let area: Int
    public let x: Int
    public let y: Int
    public let width: Int
    public let height: Int
    public let colorable: Bool
}

public struct ArtworkRegions: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let regions: [ArtworkRegion]
}

public struct ArtworkPackage: Sendable {
    public let rootURL: URL
    public let manifest: ArtworkManifest
    public let regions: ArtworkRegions
    public let lineArtURL: URL
    public let regionMapURL: URL

    public var colorableRegionIDs: Set<RegionID> {
        Set(regions.regions.filter(\.colorable).map(\.id))
    }
}

public struct ArtworkCatalog: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let catalogVersion: Int
    public let featuredArtworkId: String?
    public let artworks: [String]
}

public enum ArtworkCatalogLoader {
    public static func load(from catalogURL: URL, fileManager: FileManager = .default) throws -> [ArtworkPackage] {
        let catalog: ArtworkCatalog
        do { catalog = try JSONDecoder().decode(ArtworkCatalog.self, from: Data(contentsOf: catalogURL)) }
        catch { throw ArtworkPackageError.invalidManifest }
        guard catalog.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(catalog.schemaVersion) }
        let root = catalogURL.deletingLastPathComponent()
        return try catalog.artworks.map { path in
            guard !path.hasPrefix("/") && !path.split(separator: "/").contains("..") else { throw ArtworkPackageError.unsafeAssetPath(path) }
            let manifestURL = root.appendingPathComponent(path).standardizedFileURL
            guard fileManager.fileExists(atPath: manifestURL.path) else { throw ArtworkPackageError.missingFile(path) }
            return try ArtworkPackageLoader.load(from: manifestURL.deletingLastPathComponent(), fileManager: fileManager)
        }
    }
}

public struct RemoteArtworkCatalog: Sendable {
    public let packages: [ArtworkPackage]
    public let featuredArtworkID: String?

    public init(packages: [ArtworkPackage], featuredArtworkID: String?) {
        self.packages = packages
        self.featuredArtworkID = featuredArtworkID
    }
}

public enum RemoteArtworkCatalogLoader {
    public static func load(
        from catalogURL: URL,
        cacheNamespace: String,
        fileManager: FileManager = .default
    ) async throws -> RemoteArtworkCatalog {
        let cacheRoot = try cacheDirectory(namespace: cacheNamespace, fileManager: fileManager)
        let catalogCacheURL = cacheRoot.appendingPathComponent("catalog.json")
        let catalogData = try await fetch(catalogURL, cacheURL: catalogCacheURL, fileManager: fileManager)
        let catalog: ArtworkCatalog
        do { catalog = try JSONDecoder().decode(ArtworkCatalog.self, from: catalogData) }
        catch { throw ArtworkPackageError.invalidManifest }
        guard catalog.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(catalog.schemaVersion) }
        let baseURL = catalogURL.deletingLastPathComponent()

        return try await withThrowingTaskGroup(of: ArtworkPackage.self) { group in
            for path in catalog.artworks {
                guard isSafeRelativePath(path) else { throw ArtworkPackageError.unsafeAssetPath(path) }
                group.addTask {
                    try await installPackage(
                        path: path,
                        baseURL: baseURL,
                        cacheRoot: cacheRoot,
                        fileManager: fileManager
                    )
                }
            }
            var packages: [ArtworkPackage] = []
            for try await package in group { packages.append(package) }
            return RemoteArtworkCatalog(
                packages: packages.sorted { $0.manifest.title < $1.manifest.title },
                featuredArtworkID: catalog.featuredArtworkId
            )
        }
    }

    private static func installPackage(
        path: String,
        baseURL: URL,
        cacheRoot: URL,
        fileManager: FileManager
    ) async throws -> ArtworkPackage {
        let remoteManifestURL = baseURL.appendingPathComponent(path).standardizedFileURL
        let relativePackagePath = URL(fileURLWithPath: path).deletingLastPathComponent().path
        let localPackageRoot = cacheRoot.appendingPathComponent(relativePackagePath, isDirectory: true)
        try fileManager.createDirectory(at: localPackageRoot, withIntermediateDirectories: true)
        let manifestURL = localPackageRoot.appendingPathComponent("manifest.json")
        let manifestData = try await fetch(remoteManifestURL, cacheURL: manifestURL, fileManager: fileManager)
        let manifest: ArtworkManifest
        do { manifest = try JSONDecoder().decode(ArtworkManifest.self, from: manifestData) }
        catch { throw ArtworkPackageError.invalidManifest }
        guard manifest.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(manifest.schemaVersion) }

        for assetPath in [manifest.assets.lineArt, manifest.assets.regionMap, manifest.assets.regions] {
            guard isSafeRelativePath(assetPath) else { throw ArtworkPackageError.unsafeAssetPath(assetPath) }
            let remoteURL = remoteManifestURL.deletingLastPathComponent().appendingPathComponent(assetPath).standardizedFileURL
            let localURL = localPackageRoot.appendingPathComponent(assetPath).standardizedFileURL
            try fileManager.createDirectory(at: localURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            _ = try await fetch(remoteURL, cacheURL: localURL, fileManager: fileManager)
        }
        return try ArtworkPackageLoader.load(from: localPackageRoot, fileManager: fileManager)
    }

    private static func fetch(_ remoteURL: URL, cacheURL: URL, fileManager: FileManager) async throws -> Data {
        do {
            var request = URLRequest(url: remoteURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw ArtworkPackageError.missingFile(remoteURL.path)
            }
            try data.write(to: cacheURL, options: .atomic)
            return data
        } catch {
            guard fileManager.fileExists(atPath: cacheURL.path) else { throw error }
            return try Data(contentsOf: cacheURL)
        }
    }

    private static func cacheDirectory(namespace: String, fileManager: FileManager) throws -> URL {
        guard isSafeNamespace(namespace) else { throw ArtworkPackageError.unsafeAssetPath(namespace) }
        let support = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = support.appendingPathComponent("ColoringApps/ArtworkCatalog").appendingPathComponent(namespace, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private static func isSafeRelativePath(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/").contains("..")
    }

    private static func isSafeNamespace(_ namespace: String) -> Bool {
        !namespace.isEmpty && namespace.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    }
}

public enum ArtworkPackageError: Error, Equatable {
    case missingFile(String)
    case unsafeAssetPath(String)
    case invalidManifest
    case invalidRegions
    case unsupportedSchema(Int)
}

public enum ArtworkPackageLoader {
    public static func load(from rootURL: URL, fileManager: FileManager = .default) throws -> ArtworkPackage {
        let manifestURL = rootURL.appendingPathComponent("manifest.json", isDirectory: false)
        let manifest: ArtworkManifest
        do {
            manifest = try JSONDecoder().decode(ArtworkManifest.self, from: Data(contentsOf: manifestURL))
        } catch { throw ArtworkPackageError.invalidManifest }
        guard manifest.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(manifest.schemaVersion) }

        let regionsURL = try safeAssetURL(manifest.assets.regions, rootURL: rootURL, fileManager: fileManager)
        let lineArtURL = try safeAssetURL(manifest.assets.lineArt, rootURL: rootURL, fileManager: fileManager)
        let regionMapURL = try safeAssetURL(manifest.assets.regionMap, rootURL: rootURL, fileManager: fileManager)
        let regions: ArtworkRegions
        do { regions = try JSONDecoder().decode(ArtworkRegions.self, from: Data(contentsOf: regionsURL)) }
        catch { throw ArtworkPackageError.invalidRegions }
        guard regions.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(regions.schemaVersion) }
        guard regions.regions.count == manifest.regionCount else { throw ArtworkPackageError.invalidRegions }
        return ArtworkPackage(rootURL: rootURL, manifest: manifest, regions: regions, lineArtURL: lineArtURL, regionMapURL: regionMapURL)
    }

    private static func safeAssetURL(_ relativePath: String, rootURL: URL, fileManager: FileManager) throws -> URL {
        guard !relativePath.hasPrefix("/") && !relativePath.split(separator: "/").contains("..") else {
            throw ArtworkPackageError.unsafeAssetPath(relativePath)
        }
        let url = rootURL.appendingPathComponent(relativePath, isDirectory: false).standardizedFileURL
        let root = rootURL.standardizedFileURL.path.hasSuffix("/") ? rootURL.standardizedFileURL.path : rootURL.standardizedFileURL.path + "/"
        guard url.path.hasPrefix(root) else { throw ArtworkPackageError.unsafeAssetPath(relativePath) }
        guard fileManager.fileExists(atPath: url.path) else { throw ArtworkPackageError.missingFile(relativePath) }
        return url
    }
}

public struct ColoringDocumentStore: Sendable {
    public init() {}

    public func save(_ document: ColoringDocument, to url: URL) throws {
        let data = try JSONEncoder().encode(document)
        try data.write(to: url, options: .atomic)
    }

    public func load(from url: URL) throws -> ColoringDocument {
        try JSONDecoder().decode(ColoringDocument.self, from: Data(contentsOf: url))
    }
}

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

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    private mutating func apply(_ operation: ColoringOperation) {
        if let color = operation.newColor { document.fills[operation.regionID] = color }
        else { document.fills.removeValue(forKey: operation.regionID) }
        document.updatedAt = Date()
    }
}
