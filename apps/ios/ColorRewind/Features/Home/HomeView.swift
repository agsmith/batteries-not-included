import SwiftUI
import ColoringCore

struct HomeView: View {
    @StateObject private var library = ArtworkLibrary()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Color Rewind").font(.largeTitle.weight(.bold))
                        Text("Good times. Great colors.").font(.title3).foregroundStyle(.secondary)
                    }
                    if library.isLoading {
                        ProgressView("Loading artwork…")
                            .frame(maxWidth: .infinity, minHeight: 180)
                    } else if library.packages.isEmpty {
                        Text(library.errorMessage ?? "No artwork is available yet.")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 180)
                    } else {
                        Text("Today's memories").font(.title2.weight(.semibold))
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 16)], spacing: 16) {
                            ForEach(library.packages, id: \.manifest.artworkID) { package in
                                NavigationLink { ColoringWorkspaceView(package: package) } label: { ArtworkCard(package: package) }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Home")
            .task { await library.loadIfNeeded() }
            .refreshable { await library.refresh() }
        }
    }
}

private struct ArtworkCard: View {
    let package: ArtworkPackage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.96, green: 0.91, blue: 0.78))
                .overlay {
                    if let image = thumbnail {
                        image.resizable().scaledToFit().padding(10)
                    } else {
                        Image(systemName: iconName).font(.system(size: 40, weight: .light)).foregroundStyle(.black.opacity(0.7))
                    }
                }
                .aspectRatio(1, contentMode: .fit)
            Text(package.manifest.title).font(.headline).foregroundStyle(.primary)
            Text("\(package.manifest.decade) · \(package.manifest.difficulty.capitalized)").font(.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(package.manifest.title), \(package.manifest.decade)")
    }

    private var iconName: String {
        switch package.manifest.artworkID {
        case let id where id.contains("mixtape"): return "headphones"
        case let id where id.contains("kitchen"): return "fork.knife"
        case let id where id.contains("tv"): return "tv"
        case let id where id.contains("roller"): return "figure.skating"
        default: return "gamecontroller"
        }
    }

    private var thumbnail: Image? {
        guard let source = CGImageSourceCreateWithURL(package.lineArtURL as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return Image(decorative: image, scale: 1, orientation: .up)
    }
}
