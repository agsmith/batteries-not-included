import Foundation
import SwiftUI
import ColoringCore

@MainActor
final class LibertyLinesArtworkLibrary: ObservableObject {
    @Published private(set) var packages: [ArtworkPackage] = []
    @Published private(set) var featuredArtworkID: String?
    @Published private(set) var isLoading = true
    @Published private(set) var errorMessage: String?

    private var hasLoaded = false

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await refresh()
    }

    func refresh() async {
        isLoading = true
        errorMessage = nil
        do {
            let catalog = try await RemoteArtworkCatalogLoader.load(
                from: Self.catalogURL(),
                cacheNamespace: "LibertyLines"
            )
            packages = catalog.packages
            featuredArtworkID = catalog.featuredArtworkID
            hasLoaded = true
        } catch {
            errorMessage = "The history catalog could not be refreshed."
        }
        isLoading = false
    }

    var featuredPackage: ArtworkPackage? {
        if let featuredArtworkID {
            return packages.first { $0.manifest.artworkID == featuredArtworkID }
        }
        return packages.first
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
