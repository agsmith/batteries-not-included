import CoreGraphics
import SwiftUI
import ColoringCore
import ColoringRenderer
#if canImport(UIKit)
import UIKit
#endif

struct ColoringWorkspaceView: View {
    @Environment(\.dismiss) private var dismiss
    private let package: ArtworkPackage
    private let progressURL: URL
    private let documentStore = ColoringDocumentStore()
    @State private var engine: ColoringEngine
    @State private var selectedColor = RGBAColor(red: 236, green: 69, blue: 153)
    @State private var exportMessage: String?
    @State private var exportedURL: URL?
    @State private var mode: ColoringMode = .easy
    @State private var brushStyle: CrayonBrushStyle = .crayon
    @State private var paletteOffset: CGSize = .zero
    @State private var showResetConfirmation = false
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
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                ColoringCanvasView(engine: $engine, compositor: compositor, colorableRegions: package.colorableRegionIDs, selectedColor: selectedColor, mode: mode, brushStyle: brushStyle)
                    .ignoresSafeArea()

                HStack {
                    Button("Back", systemImage: "chevron.left") { dismiss() }
                    Text(package.manifest.title).font(.headline)
                    Spacer()
                    Picker("Coloring mode", selection: $mode) {
                        ForEach(ColoringMode.allCases) { mode in Text(mode.title).tag(mode) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 180)
                    if mode == .advanced {
                        Picker("Brush", selection: $brushStyle) {
                            ForEach(CrayonBrushStyle.allCases) { style in
                                Text(style.title).tag(style)
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityLabel("Crayon brush style")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .padding(.top, geometry.safeAreaInsets.top + 8)
                .padding(.horizontal, 12)

                FloatingColorPalette(
                    colors: Self.palette,
                    selectedColor: $selectedColor,
                    progress: engine.completion,
                    canUndo: engine.canUndo,
                    canRedo: engine.canRedo,
                    paletteOffset: $paletteOffset,
                    bounds: geometry.size,
                    onUndo: { _ = engine.undo() },
                    onRedo: { _ = engine.redo() },
                    onResetView: { NotificationCenter.default.post(name: .resetColoringCanvas, object: nil) },
                    onResetColoring: { showResetConfirmation = true },
                    onExport: exportPNG
                )
                .position(x: geometry.size.width / 2 + paletteOffset.width, y: geometry.size.height - 94 + paletteOffset.height)
            }
            .ignoresSafeArea()
            .onChange(of: engine.document) { document in try? documentStore.save(document, to: progressURL) }
        }
        .navigationBarBackButtonHidden(true)
        .confirmationDialog("Reset this coloring?", isPresented: $showResetConfirmation, titleVisibility: .visible) {
            Button("Reset Coloring", role: .destructive) {
                engine.reset()
                NotificationCenter.default.post(name: .resetColoringCanvas, object: nil)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All colors and pencil strokes will be removed from this picture.")
        }
    }

    private static let palette: [RGBAColor] = [
        // Reds and pinks
        RGBAColor(red: 236, green: 69, blue: 153),
        RGBAColor(red: 255, green: 92, blue: 137),
        RGBAColor(red: 226, green: 54, blue: 76),
        RGBAColor(red: 190, green: 35, blue: 61),
        RGBAColor(red: 244, green: 95, blue: 76),
        RGBAColor(red: 245, green: 182, blue: 192),
        RGBAColor(red: 255, green: 128, blue: 171),
        RGBAColor(red: 255, green: 188, blue: 210),
        RGBAColor(red: 140, green: 24, blue: 61),

        // Oranges and yellows
        RGBAColor(red: 255, green: 149, blue: 67),
        RGBAColor(red: 239, green: 102, blue: 36),
        RGBAColor(red: 207, green: 73, blue: 38),
        RGBAColor(red: 255, green: 184, blue: 58),
        RGBAColor(red: 255, green: 205, blue: 74),
        RGBAColor(red: 255, green: 226, blue: 105),
        RGBAColor(red: 255, green: 242, blue: 174),
        RGBAColor(red: 181, green: 113, blue: 33),

        // Greens
        RGBAColor(red: 175, green: 211, blue: 71),
        RGBAColor(red: 132, green: 204, blue: 91),
        RGBAColor(red: 76, green: 174, blue: 80),
        RGBAColor(red: 42, green: 187, blue: 121),
        RGBAColor(red: 20, green: 143, blue: 91),
        RGBAColor(red: 19, green: 103, blue: 74),
        RGBAColor(red: 183, green: 213, blue: 154),
        RGBAColor(red: 218, green: 232, blue: 174),

        // Blues and aquas
        RGBAColor(red: 41, green: 197, blue: 220),
        RGBAColor(red: 55, green: 169, blue: 201),
        RGBAColor(red: 68, green: 132, blue: 235),
        RGBAColor(red: 40, green: 95, blue: 190),
        RGBAColor(red: 33, green: 64, blue: 139),
        RGBAColor(red: 112, green: 207, blue: 224),
        RGBAColor(red: 177, green: 230, blue: 235),
        RGBAColor(red: 32, green: 117, blue: 140),

        // Purples
        RGBAColor(red: 105, green: 91, blue: 205),
        RGBAColor(red: 179, green: 102, blue: 214),
        RGBAColor(red: 137, green: 72, blue: 181),
        RGBAColor(red: 91, green: 48, blue: 139),
        RGBAColor(red: 66, green: 37, blue: 105),
        RGBAColor(red: 214, green: 169, blue: 235),
        RGBAColor(red: 232, green: 205, blue: 244),
        RGBAColor(red: 219, green: 91, blue: 177),

        // Neutrals and retro earth tones
        RGBAColor(red: 250, green: 250, blue: 247),
        RGBAColor(red: 235, green: 232, blue: 220),
        RGBAColor(red: 204, green: 196, blue: 177),
        RGBAColor(red: 156, green: 163, blue: 175),
        RGBAColor(red: 104, green: 111, blue: 123),
        RGBAColor(red: 38, green: 44, blue: 55),
        RGBAColor(red: 188, green: 132, blue: 94),
        RGBAColor(red: 153, green: 94, blue: 61),
        RGBAColor(red: 118, green: 83, blue: 61),
        RGBAColor(red: 75, green: 55, blue: 45),
        RGBAColor(red: 234, green: 210, blue: 163),
        RGBAColor(red: 244, green: 224, blue: 191),
        RGBAColor(red: 124, green: 139, blue: 117),
        RGBAColor(red: 82, green: 91, blue: 78),
        RGBAColor(red: 195, green: 176, blue: 141),
        RGBAColor(red: 112, green: 99, blue: 81),
        RGBAColor(red: 248, green: 235, blue: 215),
        RGBAColor(red: 220, green: 187, blue: 145),
        RGBAColor(red: 168, green: 148, blue: 126),
        RGBAColor(red: 132, green: 119, blue: 106),
        RGBAColor(red: 89, green: 78, blue: 69),
        RGBAColor(red: 61, green: 67, blue: 76),
        RGBAColor(red: 17, green: 19, blue: 24)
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
    var title: String {
        switch self {
        case .easy: return "Tap & Fill"
        case .advanced: return "Crayon"
        }
    }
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
    let brushStyle: CrayonBrushStyle
    @State private var renderedImage: CGImage?
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @GestureState private var magnification: CGFloat = 1
    @GestureState private var dragTranslation: CGSize = .zero
    @State private var activeStrokeRegion: RegionID?
    @State private var activeStrokePoints: [CGPoint] = []
    @State private var crayonStrokes: [CrayonStroke] = []

    var body: some View {
        GeometryReader { geometry in
            Group {
                if mode == .advanced {
                    canvasContent(geometry)
                        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { value in
                            colorAdvanced(at: value.location, in: geometry.size)
                        }.onEnded { _ in
                            finishAdvancedStroke()
                        })
                } else {
                    canvasContent(geometry)
                        .simultaneousGesture(SpatialTapGesture().onEnded { value in
                            colorEasy(at: value.location, in: geometry.size)
                        })
                }
            }
            .simultaneousGesture(MagnificationGesture().updating($magnification) { value, state, _ in state = value }.onEnded { value in
                let nextZoom = min(max(zoom * value, 1), 4)
                zoom = nextZoom
                offset = nextZoom <= 1.01 ? .zero : clampedOffset(offset, zoom: nextZoom, in: geometry.size)
            })
            .simultaneousGesture(DragGesture().updating($dragTranslation) { value, state, _ in state = value.translation }.onEnded { value in
                if mode == .easy {
                    offset = clampedOffset(
                        CGSize(width: offset.width + value.translation.width, height: offset.height + value.translation.height),
                        zoom: zoom,
                        in: geometry.size
                    )
                }
            })
            .accessibilityLabel(mode == .easy ? "Easy coloring canvas" : "Advanced pencil coloring canvas")
            .onAppear { refreshImage() }
            .onChange(of: engine.document) { _ in refreshImage() }
            .onReceive(NotificationCenter.default.publisher(for: .resetColoringCanvas)) { _ in
                zoom = 1
                offset = .zero
                activeStrokeRegion = nil
                activeStrokePoints.removeAll()
                crayonStrokes.removeAll()
                refreshImage()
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
        .background {
            TwoFingerPanCapture { translation in
                guard mode == .advanced else { return }
                offset = clampedOffset(
                    CGSize(width: offset.width + translation.width, height: offset.height + translation.height),
                    zoom: zoom,
                    in: geometry.size
                )
            }
        }
    }

    private func colorEasy(at location: CGPoint, in size: CGSize) {
        guard let region = region(at: location, in: size) else { return }
        try? engine.fill(region: region, color: selectedColor)
        refreshImage()
    }

    private func colorAdvanced(at location: CGPoint, in size: CGSize) {
        let point = artworkPoint(for: location, in: size, zoom: zoom, offset: offset)
        if activeStrokeRegion == nil {
            activeStrokeRegion = compositor.regionID(atArtworkPoint: point, colorableRegions: colorableRegions)
        }
        guard activeStrokeRegion != nil else { return }
        guard compositor.regionID(atArtworkPoint: point, colorableRegions: colorableRegions) == activeStrokeRegion else { return }
        if activeStrokePoints.last.map({ hypot($0.x - point.x, $0.y - point.y) < 1.5 }) == true { return }
        activeStrokePoints.append(point)
        refreshImage(with: CrayonStroke(regionID: activeStrokeRegion!, points: activeStrokePoints, color: selectedColor, style: brushStyle))
    }

    private func finishAdvancedStroke() {
        if let region = activeStrokeRegion, activeStrokePoints.count > 1 {
            crayonStrokes.append(CrayonStroke(regionID: region, points: activeStrokePoints, color: selectedColor, style: brushStyle))
        }
        activeStrokeRegion = nil
        activeStrokePoints.removeAll()
        refreshImage()
    }

    private func refreshImage(with activeStroke: CrayonStroke? = nil) {
        var strokes = crayonStrokes
        if let activeStroke { strokes.append(activeStroke) }
        renderedImage = try? compositor.image(fills: engine.document.fills, strokes: strokes)
    }

    private func region(at location: CGPoint, in size: CGSize) -> RegionID? {
        let point = artworkPoint(for: location, in: size, zoom: zoom, offset: offset)
        return compositor.regionID(atArtworkPoint: point, colorableRegions: colorableRegions)
    }

    private func artworkPoint(for location: CGPoint, in size: CGSize, zoom: CGFloat, offset: CGSize) -> CGPoint {
        let scale = min(size.width / CGFloat(compositor.regionMap.width), size.height / CGFloat(compositor.regionMap.height))
        let displayedSize = CGSize(width: CGFloat(compositor.regionMap.width) * scale, height: CGFloat(compositor.regionMap.height) * scale)
        let origin = CGPoint(x: (size.width - displayedSize.width) / 2, y: (size.height - displayedSize.height) / 2)
        // The image is scaled around the canvas center, then translated. Undo
        // the translation before undoing the scale so zoomed strokes land
        // under the actual finger or Pencil location.
        let canvasCenter = CGPoint(x: size.width / 2, y: size.height / 2)
        let unscaled = CGPoint(
            x: canvasCenter.x + (location.x - offset.width - canvasCenter.x) / zoom,
            y: canvasCenter.y + (location.y - offset.height - canvasCenter.y) / zoom
        )
        return CGPoint(x: (unscaled.x - origin.x) / scale, y: (unscaled.y - origin.y) / scale)
    }

    private func clampedOffset(_ proposed: CGSize, zoom: CGFloat, in size: CGSize) -> CGSize {
        guard zoom > 1, size.width > 0, size.height > 0 else { return .zero }
        let scale = min(size.width / CGFloat(compositor.regionMap.width), size.height / CGFloat(compositor.regionMap.height))
        let displayedWidth = CGFloat(compositor.regionMap.width) * scale * zoom
        let displayedHeight = CGFloat(compositor.regionMap.height) * scale * zoom
        let maxX = max(0, (displayedWidth - size.width) / 2)
        let maxY = max(0, (displayedHeight - size.height) / 2)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }
}

#if canImport(UIKit)
private struct TwoFingerPanCapture: UIViewRepresentable {
    let onPan: (CGSize) -> Void

    func makeUIView(context: Context) -> CaptureView {
        let view = CaptureView()
        view.onPan = onPan
        return view
    }

    func updateUIView(_ uiView: CaptureView, context: Context) {
        uiView.onPan = onPan
    }

    final class CaptureView: UIView, UIGestureRecognizerDelegate {
        var onPan: ((CGSize) -> Void)?
        private var panGesture: UIPanGestureRecognizer?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let panGesture, let host = panGesture.view {
                host.removeGestureRecognizer(panGesture)
            }
            guard let host = window else { return }
            let panGesture = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            panGesture.minimumNumberOfTouches = 2
            panGesture.maximumNumberOfTouches = 2
            panGesture.cancelsTouchesInView = false
            panGesture.delegate = self
            host.addGestureRecognizer(panGesture)
            self.panGesture = panGesture
        }

        deinit {
            if let panGesture, let host = panGesture.view {
                host.removeGestureRecognizer(panGesture)
            }
        }

        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view)
            gesture.setTranslation(.zero, in: gesture.view)
            onPan?(CGSize(width: translation.x, height: translation.y))
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let window else { return false }
            let point = touch.location(in: window)
            return window.convert(bounds, from: self).contains(point)
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
#else
private struct TwoFingerPanCapture: View {
    let onPan: (CGSize) -> Void

    var body: some View { Color.clear }
}
#endif

private extension Notification.Name {
    static let resetColoringCanvas = Notification.Name("ColorRewind.resetColoringCanvas")
}

private struct FloatingColorPalette: View {
    let colors: [RGBAColor]
    @Binding var selectedColor: RGBAColor
    let progress: Double
    let canUndo: Bool
    let canRedo: Bool
    @Binding var paletteOffset: CGSize
    let bounds: CGSize
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onResetView: () -> Void
    let onResetColoring: () -> Void
    let onExport: () -> Void
    @GestureState private var dragTranslation: CGSize = .zero

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "line.3.horizontal")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Move color palette")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(colors, id: \.self) { color in
                            ColorSwatch(color: color.swiftUIColor, selected: selectedColor == color) { selectedColor = color }
                        }
                    }
                }
            }
            HStack(spacing: 14) {
                ProgressView(value: progress)
                    .frame(width: 90)
                    .accessibilityLabel("Coloring progress")
                Button(action: onUndo) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .accessibilityLabel("Undo")
                .help("Undo")
                .disabled(!canUndo)
                Button(action: onRedo) {
                    Image(systemName: "arrow.uturn.forward")
                }
                .accessibilityLabel("Redo")
                .help("Redo")
                .disabled(!canRedo)
                Button(action: onResetView) {
                    Image(systemName: "viewfinder")
                }
                .accessibilityLabel("Reset view")
                .help("Reset view")
                Button(action: onResetColoring) {
                    Image(systemName: "eraser.fill")
                }
                .accessibilityLabel("Reset coloring")
                .help("Reset coloring")
                .tint(.red)
                Button(action: onExport) {
                    Image(systemName: "square.and.arrow.down")
                }
                .accessibilityLabel("Export coloring")
                .help("Export coloring")
            }
            .buttonStyle(FloatingPaletteButtonStyle())
        }
        .padding(12)
        // Keep this dimension constant; GeometryReader can report an invalid
        // transient size during the first full-screen layout pass.
        .frame(maxWidth: 470)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
        .contentShape(Rectangle())
        .offset(x: dragTranslation.width, y: dragTranslation.height)
        .gesture(DragGesture().updating($dragTranslation) { value, state, _ in
            state = value.translation
        }.onEnded { value in
            let proposed = CGSize(width: paletteOffset.width + value.translation.width, height: paletteOffset.height + value.translation.height)
            let horizontalLimit = max(0, (bounds.width - min(bounds.width - 24, 470)) / 2)
            let minimumVerticalOffset = min(0, 90 - (bounds.height - 94))
            let maximumVerticalOffset = CGFloat(4)
            paletteOffset = CGSize(
                width: min(max(proposed.width, -horizontalLimit), horizontalLimit),
                height: min(max(proposed.height, minimumVerticalOffset), maximumVerticalOffset)
            )
        })
    }
}

private struct FloatingPaletteButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 22, weight: .semibold))
            .frame(width: 48, height: 48)
            .background(
                Circle()
                    .fill(.primary.opacity(configuration.isPressed ? 0.2 : 0.1))
            )
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .contentShape(Circle())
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

private extension RGBAColor {
    var swiftUIColor: Color {
        Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, opacity: Double(alpha) / 255)
    }
}
