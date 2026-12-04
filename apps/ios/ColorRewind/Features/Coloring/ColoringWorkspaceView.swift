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
                ColoringCanvasView(engine: $engine, compositor: compositor, colorableRegions: package.colorableRegionIDs, selectedColor: selectedColor, mode: mode)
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
                offset.width += translation.width
                offset.height += translation.height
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
        refreshImage(with: CrayonStroke(regionID: activeStrokeRegion!, points: activeStrokePoints, color: selectedColor))
    }

    private func finishAdvancedStroke() {
        if let region = activeStrokeRegion, activeStrokePoints.count > 1 {
            crayonStrokes.append(CrayonStroke(regionID: region, points: activeStrokePoints, color: selectedColor))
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
            .font(.caption.weight(.semibold))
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
