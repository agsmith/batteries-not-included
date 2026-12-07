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
            guard let catalogURL = Bundle.main.url(forResource: "catalog", withExtension: "json", subdirectory: "content-history") else {
                throw ArtworkPackageError.missingFile("content-history/catalog.json")
            }
            let catalog = try JSONDecoder().decode(ArtworkCatalog.self, from: Data(contentsOf: catalogURL))
            packages = try ArtworkCatalogLoader.load(from: catalogURL).sorted { $0.manifest.title < $1.manifest.title }
            featuredArtworkID = catalog.featuredArtworkId
            hasLoaded = true
        } catch {
            errorMessage = "The history catalog could not be opened."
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
}
