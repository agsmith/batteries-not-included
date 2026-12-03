# Color Rewind

**Good times. Great colors.**

Color Rewind is an iOS/iPadOS coloring experience built around original nostalgic artwork, period-inspired palettes, and offline-first coloring. This repository starts with the Phase 1 technical proof of concept: a language-neutral artwork contract, deterministic region segmentation, and a testable Swift coloring engine.

## Repository layout

- `packages/ColoringCore` — platform-independent Swift coloring state, undo/redo, and serialization.
- `artwork-factory` — Python package for deterministic line-art segmentation and package validation.
- `contracts` — JSON Schemas shared by Python and Swift implementations.
- `docs` — requirements, architecture, and decisions.
- `apps/ios` — reserved for the SwiftUI application target once the engine contract is stable.

## Quick start

```sh
make test
```

Python tests use Pillow and the standard library. Swift tests use Swift Package Manager. The current environment must have Swift 5.9+ and Python 3.9+.

## Phase 1 scope

Included: artwork manifest/region/palette contracts, deterministic connected-component segmentation for grayscale line art, package validation, and the `ColoringCore` state model.

Not yet included: paid image generation, AWS infrastructure, subscriptions, analytics, production publishing, or a signed App Store build. Those come after the coloring proof is credible.

## Design constraints

The mobile client consumes immutable, versioned artwork packages. A coloring document stores only region-to-color mappings, so progress is small, durable, and safe to resume offline. The line artwork is never modified by a fill operation.
