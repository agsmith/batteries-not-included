# Coloring engine

`ColoringCore` is a Swift package with no UI or network dependency.

At tap time, the future renderer will map canvas coordinates to an artwork-space pixel, read the region ID from the lossless region map, reject non-colorable IDs, and commit a `ColoringOperation`. `ColoringDocument` serializes only fills and metadata. Undo/redo stores operations rather than full bitmap snapshots.

Line art is immutable. `ColoringRenderer` decodes a lossless RGBA region map, maps artwork-space taps to region IDs, composites fills, and draws the line art over the result. Metal remains an optimization only if profiling justifies it.

The region-map wire format is an opaque RGBA PNG with one 24-bit region ID in the RGB channels and `0xFF` alpha. Region zero is reserved for non-colorable/background pixels. This avoids platform-specific alpha normalization while retaining more than enough IDs for a coloring page. The Python factory and Swift renderer share this format.

Before segmentation, the artwork factory applies a deterministic one-pixel morphological closing pass to the grayscale line art. This repairs small breaks in generated outlines so enclosed cells remain colorable, and the repaired line art is stored in the package alongside the matching region map. Larger or complex open contours remain a known limitation and require source-art review.
