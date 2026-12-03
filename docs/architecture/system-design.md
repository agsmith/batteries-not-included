# System design

The initial system is a static-first monorepo:

1. The artwork factory turns line artwork into immutable packages containing line art, a lossless region map, region metadata, and a manifest.
2. A catalog publisher later uploads those packages to object storage and updates a versioned catalog pointer atomically.
3. The iOS client downloads and validates packages, then renders immutable line art over fills derived from a local region-to-color document.

The client does not need a traditional application server for core coloring. StoreKit owns subscription transactions; local persistence owns progress; the CDN owns catalog and asset distribution.

## Phase 1 boundary

The first implementation deliberately stops before subscriptions, production AWS, AI generation, and autonomous publishing. The highest-risk invariant is the contract between region maps and the coloring engine. Proving that invariant first avoids building a polished shell around unreliable content.
