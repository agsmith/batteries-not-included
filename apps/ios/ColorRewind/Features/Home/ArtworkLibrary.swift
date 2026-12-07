import Foundation
import SwiftUI
import ColoringCore

@MainActor
final class ArtworkLibrary: ObservableObject {
    @Published private(set) var packages: [ArtworkPackage] = []
    @Published private(set) var featuredArtworkID: String?
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    private let remoteStore = RemoteArtworkStore()
    private var hasLoaded = false

    init() {
        if remoteStore.catalogURL == nil {
            let bundled = Self.loadBundledCatalog()
            packages = bundled.packages
            featuredArtworkID = bundled.featuredArtworkID
            isLoading = false
            hasLoaded = true
        }
    }

    func refresh() async {
        isLoading = true
        errorMessage = nil
        do {
            let catalog = try await remoteStore.load()
            packages = catalog.packages
            featuredArtworkID = catalog.featuredArtworkID
            hasLoaded = true
        } catch {
            if packages.isEmpty {
                let bundled = Self.loadBundledCatalog()
                packages = bundled.packages
                featuredArtworkID = bundled.featuredArtworkID
            }
            errorMessage = "Artwork could not be refreshed. Showing cached artwork."
        }
        isLoading = false
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await refresh()
    }

    var featuredPackage: ArtworkPackage? {
        if let featuredArtworkID,
           let package = packages.first(where: { $0.manifest.artworkID == featuredArtworkID }) {
            return package
        }

        // Older catalogs did not declare a featured item. Keep the daily package
        // prominent when reading one of those catalogs from cache or a bundle.
        return packages
            .filter { $0.manifest.artworkID.hasPrefix("daily-") }
            .max { $0.manifest.artworkID < $1.manifest.artworkID }
    }

    var otherPackages: [ArtworkPackage] {
        guard let featuredPackage else { return packages }
        return packages.filter { $0.manifest.artworkID != featuredPackage.manifest.artworkID }
    }

    private struct LoadedCatalog {
        let packages: [ArtworkPackage]
        let featuredArtworkID: String?
    }

    private static func loadBundledCatalog() -> LoadedCatalog {
        guard let catalogURL = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let catalogData = try? Data(contentsOf: catalogURL),
              let catalog = try? JSONDecoder().decode(ArtworkCatalog.self, from: catalogData),
              let packages = try? ArtworkCatalogLoader.load(from: catalogURL) else {
            return LoadedCatalog(packages: [], featuredArtworkID: nil)
        }
        return LoadedCatalog(packages: packages, featuredArtworkID: catalog.featuredArtworkId)
    }
}

fileprivate struct LoadedArtworkCatalog {
    let packages: [ArtworkPackage]
    let featuredArtworkID: String?
}

private struct RemoteArtworkStore {
    let catalogURL: URL?
    private let fileManager = FileManager.default
    private let decoder = JSONDecoder()

    init() {
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "ARTWORK_CATALOG_URL") as? String
        catalogURL = configuredURL.flatMap { URL(string: $0) }
    }

    fileprivate func load() async throws -> LoadedArtworkCatalog {
        guard let catalogURL else {
            throw ArtworkPackageError.missingFile("ARTWORK_CATALOG_URL")
        }
        let cacheRoot = try cacheDirectory()
        let catalogData = try await fetch(catalogURL, cacheURL: cacheRoot.appendingPathComponent("catalog.json"))
        let catalog = try decoder.decode(ArtworkCatalog.self, from: catalogData)
        guard catalog.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(catalog.schemaVersion) }
        let baseURL = catalogURL.deletingLastPathComponent()

        return try await withThrowingTaskGroup(of: ArtworkPackage.self) { group in
            for path in catalog.artworks {
                group.addTask {
                    try await installPackage(path: path, baseURL: baseURL, cacheRoot: cacheRoot)
                }
            }
            var packages: [ArtworkPackage] = []
            for try await package in group { packages.append(package) }
            return LoadedArtworkCatalog(
                packages: packages.sorted { $0.manifest.title < $1.manifest.title },
                featuredArtworkID: catalog.featuredArtworkId
            )
        }
    }

    private func installPackage(path: String, baseURL: URL, cacheRoot: URL) async throws -> ArtworkPackage {
        guard isSafeRelativePath(path) else { throw ArtworkPackageError.unsafeAssetPath(path) }
        let remoteManifestURL = baseURL.appendingPathComponent(path).standardizedFileURL
        let relativePackagePath = URL(fileURLWithPath: path).deletingLastPathComponent().path
        let localPackageRoot = cacheRoot.appendingPathComponent(relativePackagePath, isDirectory: true)
        try fileManager.createDirectory(at: localPackageRoot, withIntermediateDirectories: true)
        let manifestURL = localPackageRoot.appendingPathComponent("manifest.json")
        let manifestData = try await fetch(remoteManifestURL, cacheURL: manifestURL)
        let manifest = try decoder.decode(ArtworkManifest.self, from: manifestData)
        guard manifest.schemaVersion == 1 else { throw ArtworkPackageError.unsupportedSchema(manifest.schemaVersion) }

        for assetPath in [manifest.assets.lineArt, manifest.assets.regionMap, manifest.assets.regions] {
            guard isSafeRelativePath(assetPath) else { throw ArtworkPackageError.unsafeAssetPath(assetPath) }
            let remoteURL = remoteManifestURL.deletingLastPathComponent().appendingPathComponent(assetPath).standardizedFileURL
            let localURL = localPackageRoot.appendingPathComponent(assetPath).standardizedFileURL
            try fileManager.createDirectory(at: localURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            _ = try await fetch(remoteURL, cacheURL: localURL)
        }
        return try ArtworkPackageLoader.load(from: localPackageRoot, fileManager: fileManager)
    }

    private func fetch(_ remoteURL: URL, cacheURL: URL) async throws -> Data {
        do {
            let (data, response) = try await URLSession.shared.data(from: remoteURL)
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

    private func cacheDirectory() throws -> URL {
        let support = try fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let directory = support.appendingPathComponent("ColorRewind/ArtworkCatalog", isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func isSafeRelativePath(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.split(separator: "/").contains("..")
    }
}
