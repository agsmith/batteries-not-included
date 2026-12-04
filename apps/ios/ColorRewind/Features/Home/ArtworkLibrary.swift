import Foundation
import SwiftUI
import ColoringCore

@MainActor
final class ArtworkLibrary: ObservableObject {
    @Published private(set) var packages: [ArtworkPackage] = []
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    private let remoteStore = RemoteArtworkStore()
    private var hasLoaded = false

    init() {
        if remoteStore.catalogURL == nil {
            packages = Self.loadBundledPackages()
            isLoading = false
            hasLoaded = true
        }
    }

    func refresh() async {
        isLoading = true
        errorMessage = nil
        do {
            packages = try await remoteStore.load()
            hasLoaded = true
        } catch {
            if packages.isEmpty {
                packages = Self.loadBundledPackages()
            }
            errorMessage = "Artwork could not be refreshed. Showing cached artwork."
        }
        isLoading = false
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await refresh()
    }

    private static func loadBundledPackages() -> [ArtworkPackage] {
        guard let catalogURL = Bundle.main.url(forResource: "catalog", withExtension: "json") else { return [] }
        return (try? ArtworkCatalogLoader.load(from: catalogURL)) ?? []
    }
}

private struct RemoteArtworkStore {
    let catalogURL: URL?
    private let fileManager = FileManager.default
    private let decoder = JSONDecoder()

    init() {
        let configuredURL = Bundle.main.object(forInfoDictionaryKey: "ARTWORK_CATALOG_URL") as? String
        catalogURL = configuredURL.flatMap { URL(string: $0) }
    }

    func load() async throws -> [ArtworkPackage] {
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
            return packages.sorted { $0.manifest.title < $1.manifest.title }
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
