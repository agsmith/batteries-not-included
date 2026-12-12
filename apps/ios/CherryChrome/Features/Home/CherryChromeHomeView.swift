import ImageIO
import SwiftUI
import ColoringCore

struct CherryChromeHomeView: View {
    @StateObject private var library = CherryChromeArtworkLibrary()

    var body: some View {
        NavigationStack {
            ZStack {
                CherryChromePalette.paper.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        hero
                        HStack(alignment: .lastTextBaseline) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Today’s pinup").font(.title2.weight(.bold))
                                Text("Classic glamour, one page at a time").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !library.packages.isEmpty {
                                Text("\(library.packages.count) pages")
                                    .font(.caption.weight(.bold)).foregroundStyle(CherryChromePalette.ink.opacity(0.7))
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(.white.opacity(0.8), in: Capsule())
                            }
                        }
                        if library.isLoading {
                            ProgressView("Polishing the chrome…").frame(maxWidth: .infinity, minHeight: 180)
                        } else if library.packages.isEmpty {
                            Text(library.errorMessage ?? "Your first page is on its way.")
                                .frame(maxWidth: .infinity, minHeight: 180).multilineTextAlignment(.center)
                        } else {
                            if let featured = library.featuredPackage { dailyCard(featured) }
                            if !library.otherPackages.isEmpty {
                                Text("More pages").font(.title3.weight(.bold))
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 155), spacing: 16)], spacing: 16) {
                                    ForEach(library.otherPackages, id: \.manifest.artworkID) { package in
                                        NavigationLink { ColoringWorkspaceView(package: package) } label: { pageCard(package) }.buttonStyle(.plain)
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
            Label("A VINTAGE COLORING CLUB", systemImage: "star.fill")
                .font(.caption2.weight(.black)).tracking(1.2).foregroundStyle(.white.opacity(0.86))
            Text("Cherry & Chrome").font(.system(size: 38, weight: .black, design: .serif)).foregroundStyle(.white)
            Text("Color a little glamour.").font(.headline.weight(.medium)).foregroundStyle(.white.opacity(0.92))
            Label("A new pinup-inspired page every day", systemImage: "calendar.badge.plus")
                .font(.caption.weight(.bold)).foregroundStyle(CherryChromePalette.ink)
                .padding(.horizontal, 11).padding(.vertical, 8).background(.white.opacity(0.92), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(24)
        .background(LinearGradient(colors: [CherryChromePalette.cherry, CherryChromePalette.teal, CherryChromePalette.brass], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: CherryChromePalette.cherry.opacity(0.25), radius: 18, y: 10)
    }

    private func dailyCard(_ package: ArtworkPackage) -> some View {
        NavigationLink { ColoringWorkspaceView(package: package) } label: {
            HStack(spacing: 16) {
                thumbnail(package).frame(width: 132, height: 132)
                VStack(alignment: .leading, spacing: 8) {
                    Label("PAGE OF THE DAY", systemImage: "sparkles").font(.caption2.weight(.black)).foregroundStyle(.white.opacity(0.82))
                    Text(package.manifest.title).font(.title3.weight(.black)).foregroundStyle(.white)
                    Text(package.manifest.decade).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.88)).lineLimit(2)
                    Text("Color this scene").font(.caption.weight(.bold)).foregroundStyle(CherryChromePalette.ink).padding(.horizontal, 10).padding(.vertical, 7).background(.white.opacity(0.94), in: Capsule())
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(16).background(LinearGradient(colors: [CherryChromePalette.cherry, CherryChromePalette.teal], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }.buttonStyle(.plain)
    }

    private func pageCard(_ package: ArtworkPackage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            thumbnail(package).aspectRatio(1, contentMode: .fit)
            Text(package.manifest.title).font(.headline)
            Text(package.manifest.decade).font(.caption.weight(.medium)).foregroundStyle(.secondary).lineLimit(2)
        }.padding(10).background(.white.opacity(0.86), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func thumbnail(_ package: ArtworkPackage) -> some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white).overlay {
            if let image = CGImageSourceCreateWithURL(package.lineArtURL as CFURL, nil).flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) {
                Image(decorative: image, scale: 1).resizable().scaledToFit().padding(10)
            } else { Image(systemName: "sparkles").font(.system(size: 36)).foregroundStyle(CherryChromePalette.cherry) }
        }.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private enum CherryChromePalette {
    static let paper = Color(red: 0.96, green: 0.91, blue: 0.82)
    static let ink = Color(red: 0.16, green: 0.10, blue: 0.10)
    static let cherry = Color(red: 0.58, green: 0.08, blue: 0.12)
    static let teal = Color(red: 0.06, green: 0.32, blue: 0.34)
    static let brass = Color(red: 0.78, green: 0.53, blue: 0.20)
}
