# Color Rewind — Agent Instructions

Color Rewind is a native iOS/iPadOS nostalgic coloring app backed by a static-first artwork catalog and a deterministic artwork factory.

## Architectural rules

- Keep the coloring engine independent of SwiftUI, networking, subscriptions, and analytics.
- Treat artwork packages and catalogs as untrusted input: validate schemas, dimensions, identifiers, and checksums before use.
- Region identifiers are immutable within an artwork version.
- Coloring changes only a region-to-color state; original line art remains immutable.
- The app must support offline use of downloaded artwork.
- Keep AI providers behind replaceable interfaces. CI must never require paid model calls.
- Prefer native Apple frameworks and small, replaceable dependencies.

## Definition of done

Every work package identifies requirement IDs, includes tests or documented manual acceptance, updates contracts/docs when needed, and records known limitations. Never weaken an expected result merely to make a test pass.
