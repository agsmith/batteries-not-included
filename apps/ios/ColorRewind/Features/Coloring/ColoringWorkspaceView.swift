import SwiftUI
import ColoringCore

struct ColoringWorkspaceView: View {
    @State private var engine = ColoringEngine(artworkID: "arcade-1985-001", artworkVersion: 1, validRegions: [1, 2, 3])
    @State private var selectedColor = RGBAColor(red: 236, green: 69, blue: 153)
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Saturday at the Arcade")
                    .font(.title2.weight(.semibold))
                Text("Color the memories")
                    .foregroundStyle(.secondary)
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                    // The region-map compositor will replace this placeholder in the next renderer slice.
                    context.stroke(Path(roundedRect: CGRect(x: 24, y: 24, width: size.width - 48, height: size.height - 48), cornerRadius: 18), with: .color(.black), lineWidth: 3)
                    context.fill(Path(ellipseIn: CGRect(x: size.width * 0.3, y: size.height * 0.3, width: size.width * 0.4, height: size.height * 0.3)), with: .color(.pink.opacity(0.25)))
                }
                .frame(minHeight: 320)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .scaleEffect(zoom)
                .offset(offset)
                .gesture(MagnificationGesture().onChanged { zoom = min(max($0, 1), 4) })
                .simultaneousGesture(DragGesture().onChanged { offset = $0.translation })
                .simultaneousGesture(SpatialTapGesture().onEnded { _ in
                    // Temporary interaction seam: the region-map coordinate lookup
                    // will be connected here by the renderer implementation.
                    try? engine.fill(region: 1, color: selectedColor)
                })
                .accessibilityLabel("Coloring canvas")

                HStack {
                    ColorSwatch(color: .pink, selected: selectedColor == RGBAColor(red: 236, green: 69, blue: 153)) { selectedColor = RGBAColor(red: 236, green: 69, blue: 153) }
                    ColorSwatch(color: .cyan, selected: selectedColor == RGBAColor(red: 41, green: 197, blue: 220)) { selectedColor = RGBAColor(red: 41, green: 197, blue: 220) }
                    Spacer()
                    Button("Undo") { _ = engine.undo() }.disabled(!engine.canUndo)
                    Button("Redo") { _ = engine.redo() }.disabled(!engine.canRedo)
                }
                ProgressView(value: engine.completion) {
                    Text("\(Int(engine.completion * 100))% colored")
                }
            }
            .padding()
            .navigationTitle("Color Rewind")
        }
    }
}

private struct ColorSwatch: View {
    let color: Color
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Circle().fill(color).frame(width: 42, height: 42).overlay(Circle().stroke(.black, lineWidth: selected ? 3 : 0))
        }
        .accessibilityLabel("Select \(color.description) color")
    }
}
