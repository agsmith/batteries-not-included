import CoreGraphics
import SwiftUI
import ColoringCore
import ColoringRenderer

struct ColoringWorkspaceView: View {
    private let package: ArtworkPackage
    private let progressURL: URL
    private let documentStore = ColoringDocumentStore()
    @State private var engine: ColoringEngine
    @State private var selectedColor = RGBAColor(red: 236, green: 69, blue: 153)
    @State private var exportMessage: String?
    @State private var exportedURL: URL?
    private let compositor: ColoringCompositor

    init() {
        guard let manifestURL = Bundle.main.url(forResource: "manifest", withExtension: "json") else { fatalError("Bundled artwork manifest is missing") }
        let root = manifestURL.deletingLastPathComponent()
        let package: ArtworkPackage
        do { package = try ArtworkPackageLoader.load(from: root) }
        catch { fatalError("Bundled artwork manifest failed validation: \(error)") }
        let compositor: ColoringCompositor
        do { compositor = try ColoringCompositor(regionMapURL: package.regionMapURL, lineArtURL: package.lineArtURL) }
        catch { fatalError("Bundled artwork images failed decoding: \(error)") }
        self.package = package
        self.compositor = compositor
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("ColorRewind", isDirectory: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        self.progressURL = support.appendingPathComponent("\(package.manifest.artworkID)-v\(package.manifest.artworkVersion).json")
        let saved = try? documentStore.load(from: progressURL)
        if let saved, saved.artworkID == package.manifest.artworkID, saved.artworkVersion == package.manifest.artworkVersion {
            _engine = State(initialValue: ColoringEngine(document: saved, validRegions: package.colorableRegionIDs))
        } else {
            _engine = State(initialValue: ColoringEngine(artworkID: package.manifest.artworkID, artworkVersion: package.manifest.artworkVersion, validRegions: package.colorableRegionIDs))
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text(package.manifest.title).font(.title2.weight(.semibold))
                Text("Tap a region to color it").foregroundStyle(.secondary)
                ColoringCanvasView(engine: $engine, compositor: compositor, colorableRegions: package.colorableRegionIDs, selectedColor: selectedColor).frame(minHeight: 320)
                HStack {
                    ColorSwatch(color: .pink, selected: selectedColor == RGBAColor(red: 236, green: 69, blue: 153)) { selectedColor = RGBAColor(red: 236, green: 69, blue: 153) }
                    ColorSwatch(color: .cyan, selected: selectedColor == RGBAColor(red: 41, green: 197, blue: 220)) { selectedColor = RGBAColor(red: 41, green: 197, blue: 220) }
                    Spacer()
                    Button("Undo") { _ = engine.undo() }.disabled(!engine.canUndo)
                    Button("Redo") { _ = engine.redo() }.disabled(!engine.canRedo)
                    Button("Export") { exportPNG() }
                    if let exportedURL {
                        ShareLink(item: exportedURL) { Label("Share", systemImage: "square.and.arrow.up") }
                    }
                }
                ProgressView(value: engine.completion) { Text("\(Int(engine.completion * 100))% colored") }
                if let exportMessage { Text(exportMessage).font(.caption).foregroundStyle(.secondary) }
            }
            .padding().navigationTitle("Color Rewind")
            .onChange(of: engine.document) { document in try? documentStore.save(document, to: progressURL) }
        }
    }

    private func exportPNG() {
        guard let image = try? compositor.image(fills: engine.document.fills) else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ColorRewind-\(package.manifest.artworkID).png")
        do {
            try PNGExporter.write(image, to: url)
            exportedURL = url
            exportMessage = "Exported to \(url.lastPathComponent)"
        } catch {
            exportMessage = "Export failed"
        }
    }
}

private struct ColoringCanvasView: View {
    @Binding var engine: ColoringEngine
    let compositor: ColoringCompositor
    let colorableRegions: Set<RegionID>
    let selectedColor: RGBAColor
    @State private var renderedImage: CGImage?
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.white
                if let renderedImage {
                    Image(decorative: renderedImage, scale: 1, orientation: .up).resizable().aspectRatio(contentMode: .fit).scaleEffect(zoom).offset(offset)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18)).contentShape(Rectangle())
            .gesture(MagnificationGesture().onChanged { zoom = min(max($0, 1), 4) })
            .simultaneousGesture(DragGesture().onChanged { offset = $0.translation })
            .simultaneousGesture(SpatialTapGesture().onEnded { value in
                let point = artworkPoint(for: value.location, in: geometry.size)
                guard let region = compositor.regionID(atArtworkPoint: point, colorableRegions: colorableRegions) else { return }
                try? engine.fill(region: region, color: selectedColor)
                renderedImage = try? compositor.image(fills: engine.document.fills)
            })
            .accessibilityLabel("Coloring canvas")
            .onAppear { renderedImage = try? compositor.image(fills: engine.document.fills) }
            .onChange(of: engine.document) { document in renderedImage = try? compositor.image(fills: document.fills) }
        }
    }

    private func artworkPoint(for location: CGPoint, in size: CGSize) -> CGPoint {
        let scale = min(size.width / CGFloat(compositor.regionMap.width), size.height / CGFloat(compositor.regionMap.height))
        let displayedSize = CGSize(width: CGFloat(compositor.regionMap.width) * scale, height: CGFloat(compositor.regionMap.height) * scale)
        let origin = CGPoint(x: (size.width - displayedSize.width) / 2, y: (size.height - displayedSize.height) / 2)
        return CGPoint(x: (location.x - origin.x) / scale, y: (location.y - origin.y) / scale)
    }
}

private struct ColorSwatch: View {
    let color: Color
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) { Circle().fill(color).frame(width: 42, height: 42).overlay(Circle().stroke(.black, lineWidth: selected ? 3 : 0)) }.accessibilityLabel("Select color")
    }
}
