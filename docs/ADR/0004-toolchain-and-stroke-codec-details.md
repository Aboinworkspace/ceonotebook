# ADR 0004 — Toolchain, and details of the stroke codec

- Status: accepted
- Date: 2026-09-23

## Swift 6 instead of 5.10

- **Change:** CLAUDE.md §1 says Swift 5.10. The packages use `swift-tools-version: 6.0` with the Swift 6 language mode, and the app has strict concurrency checking set to `complete`.
- **Why:** In 2026, current Xcode releases ship Swift 6.x. Swift 6's data-race checking also suits the design's split between the render thread and the main thread (CLAUDE.md §5).

## Swift Testing

- **Change:** Unit tests use Swift Testing (`import Testing`) instead of XCTest.
- **XCTest is still used for** performance tests (`XCTMetric`) and UI tests, which Swift Testing doesn't cover.
- **Running tests without Xcode:** `scripts/swift-test.sh` runs the package tests on a machine that only has the Command Line Tools installed.

## LZ4 comes from Apple's Compression framework

- **Change:** CLAUDE.md §12 lists LZ4 as an allowed third-party dependency, but no dependency is added. The codec uses `COMPRESSION_LZ4_RAW` from Apple's Compression framework.
- **Why this works:** It produces plain LZ4 blocks, which the Phase 7 Rust core can read with any LZ4 library. It also follows §12's rule to prefer Apple frameworks.

## Stroke format: details §3.2 left open

CLAUDE.md §3.2 sets the field list. The format keeps every field it lists, with the same widths. These details were left open, and were decided as follows:

1. **The header has two extra fields** after `magic, version`:
   - a compression byte: 0 = none, 1 = LZ4 raw
   - the body length (`u32`), which LZ4 raw needs in order to decompress
2. **The body starts with a stroke count** (`u32`).
3. **Delta encoding:**
   - `x` and `y` are stored as `f32` differences from the previous point's *reconstructed* position. Because the difference is taken from the position the reader will rebuild, rounding error can't add up along a stroke; each point stays within one ulp of its original value.
   - `t` is stored as a wrapping `u32` difference, which is lossless.
4. **Half floats** (pressure, tilt, azimuth) are converted in software, because `Float16` isn't available on Intel Macs.
5. **Compression is used only when it makes the file smaller.**
6. **Damaged files:** decoding never traps. `decodeRecovering` returns every complete stroke read before the damage.

A golden-bytes test (`formatV1GoldenBytes`) freezes this layout. Any change to it needs a version bump, and must be approved first (CLAUDE.md §12).
