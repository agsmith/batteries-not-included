# Coloring engine

`ColoringCore` is a Swift package with no UI or network dependency.

At tap time, the future renderer will map canvas coordinates to an artwork-space pixel, read the region ID from the lossless region map, reject non-colorable IDs, and commit a `ColoringOperation`. `ColoringDocument` serializes only fills and metadata. Undo/redo stores operations rather than full bitmap snapshots.

Line art is immutable. Rendering is a separate concern and can begin with Core Graphics; Metal is an optimization only if profiling justifies it.
