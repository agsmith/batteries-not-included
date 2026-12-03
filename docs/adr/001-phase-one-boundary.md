# ADR 001: Prove the artwork compiler before the commercial shell

## Decision

Build the deterministic artwork contract, segmentation baseline, and independent coloring state before subscriptions, production infrastructure, or a complete SwiftUI experience.

## Rationale

The business depends on turning generated line art into safe, enjoyable colorable regions. If that compiler is unreliable, the rest of the product cannot provide its core value. A narrow proof also keeps tests fast and avoids paid AI calls in CI.

## Consequence

The repository is intentionally incomplete as an app. The iOS application target and renderer will be added after the cross-language contracts stabilize.
