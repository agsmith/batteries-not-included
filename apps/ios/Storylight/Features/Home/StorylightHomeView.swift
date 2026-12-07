import ImageIO
import SwiftUI
import ColoringCore

struct StorylightHomeView: View {
    @StateObject private var library = StorylightArtworkLibrary()

    var body: some View {
        NavigationStack {
            ZStack {
                StorylightPalette.paper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero

                        HStack(alignment: .lastTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Today’s story")
                                    .font(.title2.weight(.bold))
                                Text("Color a Bible story, one page at a time")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !library.packages.isEmpty {
                                Text("\(library.packages.count) stories")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(StorylightPalette.ink.opacity(0.7))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.white.opacity(0.8), in: Capsule())
                            }
                        }

                        if library.isLoading {
                            ProgressView("Opening the storybook…")
                                .frame(maxWidth: .infinity, minHeight: 180)
                        } else if library.packages.isEmpty {
                            Text(library.errorMessage ?? "Your first story is on its way.")
                                .frame(maxWidth: .infinity, minHeight: 180)
                                .multilineTextAlignment(.center)
                        } else {
                            if let featured = library.featuredPackage {
                                dailyCard(featured)
                            }
                            if !library.otherPackages.isEmpty {
                                Text("More stories")
                                    .font(.title3.weight(.bold))
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 16)], spacing: 16) {
                                    ForEach(library.otherPackages, id: \.manifest.artworkID) { package in
                                        NavigationLink { ColoringWorkspaceView(package: package) } label: {
                                            storyCard(package)
                                        }
                                        .buttonStyle(.plain)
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
            .toolbar(.hidden, for: .navigationBar)
            .task { await library.loadIfNeeded() }
            .refreshable { await library.refresh() }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("A COLORING STORYBOOK", systemImage: "book.closed.fill")
                .font(.caption2.weight(.black))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.86))
            Text("Storylight")
                .font(.system(size: 40, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text("Little stories. Bright hearts.")
                .font(.headline.weight(.medium))
                .foregroundStyle(.white.opacity(0.92))
            Label("A new story to color every day", systemImage: "calendar.badge.plus")
                .font(.caption.weight(.bold))
                .foregroundStyle(StorylightPalette.ink)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(.white.opacity(0.92), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(
            LinearGradient(colors: [StorylightPalette.deepBlue, StorylightPalette.teal, StorylightPalette.gold], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: StorylightPalette.deepBlue.opacity(0.24), radius: 18, y: 10)
    }

    private func dailyCard(_ package: ArtworkPackage) -> some View {
        let story = BibleStoryCatalog.forArtworkID(package.manifest.artworkID)
        return NavigationLink { ColoringWorkspaceView(package: package) } label: {
            HStack(spacing: 16) {
                artworkThumbnail(package).frame(width: 132, height: 132)
                VStack(alignment: .leading, spacing: 8) {
                    Label("STORY OF THE DAY", systemImage: "sparkles")
                        .font(.caption2.weight(.black))
                        .foregroundStyle(.white.opacity(0.82))
                    Text(package.manifest.title)
                        .font(.title3.weight(.black))
                        .foregroundStyle(.white)
                    Text(story.reference)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.88))
                    Text("Color this story")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(StorylightPalette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(.white.opacity(0.94), in: Capsule())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(16)
            .background(LinearGradient(colors: [StorylightPalette.deepBlue, StorylightPalette.teal], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func storyCard(_ package: ArtworkPackage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            artworkThumbnail(package).aspectRatio(1, contentMode: .fit)
            Text(package.manifest.title).font(.headline)
            Text(BibleStoryCatalog.forArtworkID(package.manifest.artworkID).reference)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func artworkThumbnail(_ package: ArtworkPackage) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(.white)
            .overlay {
                if let image = CGImageSourceCreateWithURL(package.lineArtURL as CFURL, nil).flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) {
                    Image(decorative: image, scale: 1).resizable().scaledToFit().padding(10)
                } else {
                    Image(systemName: "book.closed").font(.system(size: 36)).foregroundStyle(StorylightPalette.teal)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private enum StorylightPalette {
    static let paper = Color(red: 0.96, green: 0.95, blue: 0.90)
    static let ink = Color(red: 0.09, green: 0.14, blue: 0.22)
    static let deepBlue = Color(red: 0.08, green: 0.18, blue: 0.36)
    static let teal = Color(red: 0.06, green: 0.48, blue: 0.48)
    static let gold = Color(red: 0.94, green: 0.65, blue: 0.19)
}
