import ImageIO
import SwiftUI
import ColoringCore

struct LibertyLinesHomeView: View {
    @StateObject private var library = LibertyLinesArtworkLibrary()

    var body: some View {
        NavigationStack {
            ZStack {
                LibertyLinesPalette.paper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        HStack(alignment: .lastTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Today’s moment").font(.title2.weight(.bold))
                                Text("Color a page from the American story").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !library.packages.isEmpty {
                                Text("\(library.packages.count) moments")
                                    .font(.caption.weight(.bold)).foregroundStyle(LibertyLinesPalette.ink.opacity(0.7))
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(.white.opacity(0.8), in: Capsule())
                            }
                        }
                        if library.isLoading {
                            ProgressView("Opening the history book…").frame(maxWidth: .infinity, minHeight: 180)
                        } else if library.packages.isEmpty {
                            Text(library.errorMessage ?? "Your first history page is on its way.").frame(maxWidth: .infinity, minHeight: 180).multilineTextAlignment(.center)
                        } else {
                            if let featured = library.featuredPackage { dailyCard(featured) }
                            if !library.otherPackages.isEmpty {
                                Text("More moments").font(.title3.weight(.bold))
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 16)], spacing: 16) {
                                    ForEach(library.otherPackages, id: \.manifest.artworkID) { package in
                                        NavigationLink { ColoringWorkspaceView(package: package) } label: { momentCard(package) }.buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task { await library.loadIfNeeded() }
            .refreshable { await library.refresh() }
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("A COLORING HISTORY", systemImage: "flag.fill").font(.caption2.weight(.black)).tracking(1.2).foregroundStyle(.white.opacity(0.86))
            Text("Liberty & Lines").font(.system(size: 38, weight: .black, design: .rounded)).foregroundStyle(.white)
            Text("Color the moments that shaped a nation.").font(.headline.weight(.medium)).foregroundStyle(.white.opacity(0.92))
            Label("A new historical scene every day", systemImage: "calendar.badge.plus").font(.caption.weight(.bold)).foregroundStyle(LibertyLinesPalette.ink).padding(.horizontal, 11).padding(.vertical, 8).background(.white.opacity(0.92), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(24)
        .background(LinearGradient(colors: [LibertyLinesPalette.navy, LibertyLinesPalette.red, LibertyLinesPalette.gold], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: LibertyLinesPalette.navy.opacity(0.24), radius: 18, y: 10)
    }

    private func dailyCard(_ package: ArtworkPackage) -> some View {
        let event = LibertyLinesEventCatalog.forArtworkID(package.manifest.artworkID)
        return NavigationLink { ColoringWorkspaceView(package: package) } label: {
            HStack(spacing: 16) {
                thumbnail(package).frame(width: 132, height: 132)
                VStack(alignment: .leading, spacing: 8) {
                    Label("MOMENT OF THE DAY", systemImage: "sparkles").font(.caption2.weight(.black)).foregroundStyle(.white.opacity(0.82))
                    Text(package.manifest.title).font(.title3.weight(.black)).foregroundStyle(.white)
                    Text(event.reference).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.88))
                    Text("Color this moment").font(.caption.weight(.bold)).foregroundStyle(LibertyLinesPalette.ink).padding(.horizontal, 10).padding(.vertical, 7).background(.white.opacity(0.94), in: Capsule())
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(16).background(LinearGradient(colors: [LibertyLinesPalette.navy, LibertyLinesPalette.blue], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }.buttonStyle(.plain)
    }

    private func momentCard(_ package: ArtworkPackage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            thumbnail(package).aspectRatio(1, contentMode: .fit)
            Text(package.manifest.title).font(.headline)
            Text(LibertyLinesEventCatalog.forArtworkID(package.manifest.artworkID).era).font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }.padding(10).background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func thumbnail(_ package: ArtworkPackage) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white).overlay {
            if let image = CGImageSourceCreateWithURL(package.lineArtURL as CFURL, nil).flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) {
                Image(decorative: image, scale: 1).resizable().scaledToFit().padding(10)
            } else { Image(systemName: "flag").font(.system(size: 36)).foregroundStyle(LibertyLinesPalette.red) }
        }.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private enum LibertyLinesPalette {
    static let paper = Color(red: 0.96, green: 0.95, blue: 0.90)
    static let ink = Color(red: 0.10, green: 0.13, blue: 0.18)
    static let navy = Color(red: 0.05, green: 0.13, blue: 0.28)
    static let blue = Color(red: 0.13, green: 0.32, blue: 0.55)
    static let red = Color(red: 0.67, green: 0.18, blue: 0.18)
    static let gold = Color(red: 0.88, green: 0.62, blue: 0.16)
}
