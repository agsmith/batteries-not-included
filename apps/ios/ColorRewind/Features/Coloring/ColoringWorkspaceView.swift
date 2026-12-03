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
    @State private var mode: ColoringMode = .easy
    private let compositor: ColoringCompositor

    init(package: ArtworkPackage) {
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
                Picker("Coloring mode", selection: $mode) {
                    ForEach(ColoringMode.allCases) { mode in Text(mode.title).tag(mode) }
                }
                .pickerStyle(.segmented)
                Text(mode.instruction).font(.subheadline).foregroundStyle(.secondary)
                ColoringCanvasView(engine: $engine, compositor: compositor, colorableRegions: package.colorableRegionIDs, selectedColor: selectedColor, mode: mode).frame(minHeight: 320)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Self.palette, id: \.self) { color in
                            ColorSwatch(color: color.swiftUIColor, selected: selectedColor == color) { selectedColor = color }
                        }
                    }
                    .padding(.horizontal, 2)
                }
                HStack {
                    Button("Reset view", systemImage: "arrow.counterclockwise") { NotificationCenter.default.post(name: .resetColoringCanvas, object: nil) }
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

    private static let palette: [RGBAColor] = [
        RGBAColor(red: 236, green: 69, blue: 153),
        RGBAColor(red: 244, green: 95, blue: 76),
        RGBAColor(red: 255, green: 149, blue: 67),
        RGBAColor(red: 255, green: 205, blue: 74),
        RGBAColor(red: 132, green: 204, blue: 91),
        RGBAColor(red: 42, green: 187, blue: 121),
        RGBAColor(red: 41, green: 197, blue: 220),
        RGBAColor(red: 68, green: 132, blue: 235),
        RGBAColor(red: 105, green: 91, blue: 205),
        RGBAColor(red: 179, green: 102, blue: 214),
        RGBAColor(red: 245, green: 182, blue: 192),
        RGBAColor(red: 188, green: 132, blue: 94),
        RGBAColor(red: 118, green: 83, blue: 61),
        RGBAColor(red: 38, green: 44, blue: 55),
        RGBAColor(red: 156, green: 163, blue: 175),
        RGBAColor(red: 250, green: 250, blue: 247)
    ]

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

private enum ColoringMode: String, CaseIterable, Identifiable {
    case easy
    case advanced

    var id: Self { self }
    var title: String { rawValue.capitalized }
    var instruction: String {
        switch self {
        case .easy: return "Tap a region to fill it completely"
        case .advanced: return "Draw with your finger or Apple Pencil"
        }
    }
}

private struct ColoringCanvasView: View {
    @Binding var engine: ColoringEngine
    let compositor: ColoringCompositor
    let colorableRegions: Set<RegionID>
    let selectedColor: RGBAColor
    let mode: ColoringMode
    @State private var renderedImage: CGImage?
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var magnification: CGFloat = 1
    @GestureState private var dragTranslation: CGSize = .zero
    @State private var advancedRegionsThisStroke: Set<RegionID> = []

    var body: some View {
        GeometryReader { geometry in
            Group {
                if mode == .advanced {
                    canvasContent(geometry)
                        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                            colorAdvanced(at: value.location, in: geometry.size)
                        }.onEnded { _ in
                            advancedRegionsThisStroke.removeAll()
                        })
                } else {
                    canvasContent(geometry)
                        .gesture(SpatialTapGesture().onEnded { value in
                            colorEasy(at: value.location, in: geometry.size)
                        })
                }
            }
            .gesture(MagnificationGesture().updating($magnification) { value, state, _ in state = value }.onEnded { value in
                zoom = min(max(zoom * value, 1), 4)
                if zoom == 1 { offset = .zero }
            })
            .simultaneousGesture(DragGesture().updating($dragTranslation) { value, state, _ in state = value.translation }.onEnded { value in
                if mode == .easy {
                    offset.width += value.translation.width
                    offset.height += value.translation.height
                }
            })
            .accessibilityLabel(mode == .easy ? "Easy coloring canvas" : "Advanced pencil coloring canvas")
            .onAppear { renderedImage = try? compositor.image(fills: engine.document.fills) }
            .onChange(of: engine.document) { document in renderedImage = try? compositor.image(fills: document.fills) }
            .onReceive(NotificationCenter.default.publisher(for: .resetColoringCanvas)) { _ in
                zoom = 1
                offset = .zero
            }
        }
    }

    private func canvasContent(_ geometry: GeometryProxy) -> some View {
        ZStack {
            Color.white
            if let renderedImage {
                Image(decorative: renderedImage, scale: 1, orientation: .up)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .scaleEffect(zoom * magnification)
                    .offset(
                        x: offset.width + (mode == .easy ? dragTranslation.width : 0),
                        y: offset.height + (mode == .easy ? dragTranslation.height : 0)
                    )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .contentShape(Rectangle())
    }

    private func colorEasy(at location: CGPoint, in size: CGSize) {
        guard let region = region(at: location, in: size) else { return }
        try? engine.fill(region: region, color: selectedColor)
        renderedImage = try? compositor.image(fills: engine.document.fills)
    }

    private func colorAdvanced(at location: CGPoint, in size: CGSize) {
        guard let region = region(at: location, in: size), !advancedRegionsThisStroke.contains(region) else { return }
        advancedRegionsThisStroke.insert(region)
        try? engine.fill(region: region, color: selectedColor)
        renderedImage = try? compositor.image(fills: engine.document.fills)
    }

    private func region(at location: CGPoint, in size: CGSize) -> RegionID? {
        let point = artworkPoint(for: location, in: size, zoom: zoom, offset: offset)
        return compositor.regionID(atArtworkPoint: point, colorableRegions: colorableRegions)
    }

    private func artworkPoint(for location: CGPoint, in size: CGSize, zoom: CGFloat, offset: CGSize) -> CGPoint {
        let scale = min(size.width / CGFloat(compositor.regionMap.width), size.height / CGFloat(compositor.regionMap.height))
        let displayedSize = CGSize(width: CGFloat(compositor.regionMap.width) * scale, height: CGFloat(compositor.regionMap.height) * scale)
        let origin = CGPoint(x: (size.width - displayedSize.width) / 2, y: (size.height - displayedSize.height) / 2)
        let canvasCenter = CGPoint(x: size.width / 2 + offset.width, y: size.height / 2 + offset.height)
        let unscaled = CGPoint(x: canvasCenter.x + (location.x - canvasCenter.x) / zoom, y: canvasCenter.y + (location.y - canvasCenter.y) / zoom)
        return CGPoint(x: (unscaled.x - origin.x) / scale, y: (unscaled.y - origin.y) / scale)
    }
}

private extension Notification.Name {
    static let resetColoringCanvas = Notification.Name("ColorRewind.resetColoringCanvas")
}

private struct ColorSwatch: View {
    let color: Color
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) { Circle().fill(color).frame(width: 42, height: 42).overlay(Circle().stroke(.black, lineWidth: selected ? 3 : 0)) }.accessibilityLabel("Select color")
    }
}

private extension RGBAColor {
    var swiftUIColor: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: Double(alpha) / 255)
    }
}
