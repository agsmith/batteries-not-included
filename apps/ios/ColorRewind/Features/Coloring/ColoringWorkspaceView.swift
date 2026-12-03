import CoreGraphics
import SwiftUI
import ColoringCore
import ColoringRenderer

struct ColoringWorkspaceView: View {
    @State private var engine = ColoringEngine(artworkID: "arcade-1985-001", artworkVersion: 1, validRegions: [1, 2])
    @State private var selectedColor = RGBAColor(red: 236, green: 69, blue: 153)
    private let compositor: ColoringCompositor

    init() { compositor = DemoArtwork.makeCompositor() }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Saturday at the Arcade").font(.title2.weight(.semibold))
                Text("Tap either half of the page to color its region").foregroundStyle(.secondary)
                ColoringCanvasView(engine: $engine, compositor: compositor, selectedColor: selectedColor).frame(minHeight: 320)
                HStack {
                    ColorSwatch(color: .pink, selected: selectedColor == RGBAColor(red: 236, green: 69, blue: 153)) { selectedColor = RGBAColor(red: 236, green: 69, blue: 153) }
                    ColorSwatch(color: .cyan, selected: selectedColor == RGBAColor(red: 41, green: 197, blue: 220)) { selectedColor = RGBAColor(red: 41, green: 197, blue: 220) }
                    Spacer()
                    Button("Undo") { _ = engine.undo() }.disabled(!engine.canUndo)
                    Button("Redo") { _ = engine.redo() }.disabled(!engine.canRedo)
                }
                ProgressView(value: engine.completion) { Text("\(Int(engine.completion * 100))% colored") }
            }
            .padding().navigationTitle("Color Rewind")
        }
    }
}

private struct ColoringCanvasView: View {
    @Binding var engine: ColoringEngine
    let compositor: ColoringCompositor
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
                guard let region = compositor.regionID(atArtworkPoint: point, colorableRegions: [1, 2]) else { return }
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

private enum DemoArtwork {
    static func makeCompositor() -> ColoringCompositor {
        let width = 160, height = 160
        var mapBytes = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height { for x in 0..<width {
            let id: UInt32 = x < width / 2 ? 1 : 2; let index = (y * width + x) * 4
            mapBytes[index] = UInt8((id >> 24) & 0xff); mapBytes[index + 1] = UInt8((id >> 16) & 0xff); mapBytes[index + 2] = UInt8((id >> 8) & 0xff); mapBytes[index + 3] = UInt8(id & 0xff)
        }}
        guard let mapContext = CGContext(data: &mapBytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.last.rawValue | CGBitmapInfo.byteOrder32Big.rawValue), let mapImage = mapContext.makeImage(), let lineContext = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else { fatalError("Unable to create demo artwork") }
        lineContext.setStrokeColor(CGColor(gray: 0, alpha: 1)); lineContext.setLineWidth(4); lineContext.stroke(CGRect(x: 2, y: 2, width: width - 4, height: height - 4)); lineContext.move(to: CGPoint(x: width / 2, y: 0)); lineContext.addLine(to: CGPoint(x: width / 2, y: height)); lineContext.strokePath()
        guard let lineImage = lineContext.makeImage(), let map = try? RegionMap(cgImage: mapImage), let compositor = try? ColoringCompositor(regionMap: map, lineArt: lineImage) else { fatalError("Unable to create demo compositor") }
        return compositor
    }
}
