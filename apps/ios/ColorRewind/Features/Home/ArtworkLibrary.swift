import Foundation
import SwiftUI
import ColoringCore

@MainActor
final class ArtworkLibrary: ObservableObject {
    @Published private(set) var packages: [ArtworkPackage] = []
    @Published private(set) var featuredArtworkID: String?
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    private var hasLoaded = false

    func refresh() async {
        isLoading = true
        errorMessage = nil
        do {
            let catalogURL = try Self.catalogURL()
            let catalog = try await RemoteArtworkCatalogLoader.load(
                from: catalogURL,
                cacheNamespace: "ColorRewind"
            )
            packages = catalog.packages
            featuredArtworkID = catalog.featuredArtworkID
            hasLoaded = true
        } catch {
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

        return packages
            .filter { $0.manifest.artworkID.hasPrefix("daily-") }
            .max { $0.manifest.artworkID < $1.manifest.artworkID }
    }

    var otherPackages: [ArtworkPackage] {
        guard let featuredPackage else { return packages }
        return packages.filter { $0.manifest.artworkID != featuredPackage.manifest.artworkID }
    }

    private static func catalogURL() throws -> URL {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ARTWORK_CATALOG_URL") as? String,
              let url = URL(string: value) else {
            throw ArtworkPackageError.missingFile("ARTWORK_CATALOG_URL")
        }
        return url
    }
}
