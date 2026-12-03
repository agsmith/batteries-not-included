# Color Rewind

**Good times. Great colors.**

Color Rewind is an iOS/iPadOS coloring experience built around original nostalgic artwork, period-inspired palettes, and offline-first coloring. This repository starts with the Phase 1 technical proof of concept: a language-neutral artwork contract, deterministic region segmentation, and a testable Swift coloring engine.

## Repository layout

- `packages/ColoringCore` — platform-independent Swift coloring state, undo/redo, and serialization.
- `packages/ColoringRenderer` — lossless region-map decoding, tap lookup, and line-art compositing.
- `artwork-factory` — Python package for deterministic line-art segmentation and package validation.
- `artwork-factory/source-artwork` — original generated line-art sources used to build the bundled packages.
- `contracts` — JSON Schemas shared by Python and Swift implementations.
- `docs` — requirements, architecture, and decisions.
- `apps/ios` — SwiftUI application target, bundled artwork catalog, and offline coloring workspace.

## Quick start

```sh
make test
```

The SwiftUI vertical slice can be built independently with:

```sh
cd apps/ios && swift build
```

To generate the real iOS/iPadOS Xcode project:

```sh
cd apps/ios
xcodegen generate
open ColorRewind.xcodeproj
```

The generated app target can be built headlessly with:

```sh
xcodebuild -project apps/ios/ColorRewind.xcodeproj -scheme ColorRewind \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The app launches into a Home library backed by `apps/ios/ColorRewind/Resources/catalog.json`.
Each catalog entry references a versioned artwork package under `Resources/Artwork`; selecting a
card opens the existing offline coloring workspace.

The simulator configuration is intentionally unsigned. Selecting an Apple development team is only required when deploying to a physical iPhone or iPad.

Python tests use Pillow and the standard library. Swift tests use Swift Package Manager. The current environment must have Swift 5.9+ and Python 3.9+.

## Phase 1 scope

Included: artwork manifest/region/palette contracts, deterministic connected-component segmentation for grayscale line art, lossless RGBA region-map encoding/decoding, package and catalog validation, the `ColoringCore` state model, a bundled offline artwork library, offline progress persistence, and a SwiftUI coloring workspace.

Not yet included: production region-map compositing, paid image generation, AWS infrastructure, subscriptions, analytics, production publishing, or a signed App Store build. Those come after the coloring proof is credible.

## Design constraints

The mobile client consumes immutable, versioned artwork packages. A coloring document stores only region-to-color mappings, so progress is small, durable, and safe to resume offline. The line artwork is never modified by a fill operation.
