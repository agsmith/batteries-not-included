import SwiftUI
import ColoringCore
import ImageIO

struct HomeView: View {
    @StateObject private var library = ArtworkLibrary()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ZStack {
                RetroPalette.paper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        HeroBanner()

                        HStack(alignment: .lastTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Today's memories")
                                    .font(.title2.weight(.bold))
                                Text("Pick a page and make it yours")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !library.packages.isEmpty {
                                Text("\(library.packages.count) pages")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(RetroPalette.ink.opacity(0.65))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.white.opacity(0.7), in: Capsule())
                            }
                        }

                        if library.isLoading {
                            LoadingArtworkCard()
                        } else if library.packages.isEmpty {
                            EmptyArtworkCard(message: library.errorMessage ?? "No artwork is available yet.")
                        } else {
                            if let featuredPackage = library.featuredPackage {
                                DailyArtworkSection(package: featuredPackage)
                            }

                            if !library.otherPackages.isEmpty {
                                Text("More memories")
                                    .font(.title3.weight(.bold))
                                    .padding(.top, 4)

                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 16)], spacing: 16) {
                                    ForEach(library.otherPackages, id: \.manifest.artworkID) { package in
                                        NavigationLink { ColoringWorkspaceView(package: package) } label: { ArtworkCard(package: package) }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
                }
            }
            #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
            #endif
            .task { await library.loadIfNeeded() }
            .refreshable { await library.refresh() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                Task { await library.refresh() }
            }
        }
    }
}

private struct DailyArtworkSection: View {
    let package: ArtworkPackage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Image of the Day", systemImage: "sun.max.fill")
                    .font(.headline.weight(.black))
                    .foregroundStyle(.white)
                Spacer()
                Text("TODAY")
                    .font(.caption2.weight(.black))
                    .tracking(1)
                    .foregroundStyle(.white.opacity(0.82))
            }

            NavigationLink { ColoringWorkspaceView(package: package) } label: {
                HStack(spacing: 16) {
                    ArtworkThumbnail(package: package)
                        .frame(width: 132, height: 132)

                    VStack(alignment: .leading, spacing: 8) {
                        Text(package.manifest.title)
                            .font(.title3.weight(.black))
                            .foregroundStyle(.white)
                        Text("A fresh retro scene to color today")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.86))
                        Label("Color today's page", systemImage: "paintbrush.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(RetroPalette.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(.white.opacity(0.92), in: Capsule())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [RetroPalette.plum, RetroPalette.hotPink],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .shadow(color: RetroPalette.hotPink.opacity(0.25), radius: 14, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Image of the Day, \(package.manifest.title)")
    }
}

private struct HeroBanner: View {
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [RetroPalette.plum, RetroPalette.hotPink, RetroPalette.orange],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(.white.opacity(0.14))
                .frame(width: 190, height: 190)
                .offset(x: 52, y: 52)
            Circle()
                .stroke(.white.opacity(0.24), lineWidth: 2)
                .frame(width: 132, height: 132)
                .offset(x: 24, y: 18)

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: "sparkles")
                    Text("A LITTLE TIME MACHINE")
                }
                .font(.caption2.weight(.black))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.85))

                Text("Color Rewind")
                    .font(.system(size: 38, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text("Good times. Great colors.")
                    .font(.headline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))

                Label("New pages every day", systemImage: "calendar.badge.plus")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(RetroPalette.ink)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.9), in: Capsule())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .frame(minHeight: 226)
        .shadow(color: RetroPalette.plum.opacity(0.22), radius: 18, y: 10)
    }
}

private struct LoadingArtworkCard: View {
    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(RetroPalette.hotPink)
                .scaleEffect(1.2)
            Text("Rewinding the art catalog…")
                .font(.headline)
            Text("Your next memory is loading")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 190)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private struct EmptyArtworkCard: View {
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(RetroPalette.hotPink)
            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text("Pull down to try again.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 190)
        .padding()
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private struct ArtworkCard: View {
    let package: ArtworkPackage

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                ArtworkThumbnail(package: package)
                    .aspectRatio(1, contentMode: .fit)
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(RetroPalette.ink)
                    .padding(9)
                    .background(.white.opacity(0.82), in: Circle())
                    .padding(10)
            }
            Text(package.manifest.title).font(.headline).foregroundStyle(.primary)
            HStack(spacing: 6) {
                Text(package.manifest.decade)
                Text("•")
                Text(package.manifest.difficulty.capitalized)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(.white.opacity(0.82), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 5)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(package.manifest.title), \(package.manifest.decade)")
    }

}

private struct ArtworkThumbnail: View {
    let package: ArtworkPackage

    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(RetroPalette.card)
            .overlay {
                if let image = thumbnail {
                    image.resizable().scaledToFit().padding(12)
                } else {
                    Image(systemName: iconName)
                        .font(.system(size: 40, weight: .light))
                        .foregroundStyle(.black.opacity(0.7))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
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

private enum RetroPalette {
    static let paper = Color(red: 0.98, green: 0.95, blue: 0.88)
    static let card = Color(red: 0.97, green: 0.90, blue: 0.72)
    static let ink = Color(red: 0.15, green: 0.12, blue: 0.20)
    static let plum = Color(red: 0.30, green: 0.12, blue: 0.42)
    static let hotPink = Color(red: 0.86, green: 0.15, blue: 0.47)
    static let orange = Color(red: 0.98, green: 0.43, blue: 0.19)
}
