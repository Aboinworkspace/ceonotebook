# Architecture

The rules are in CLAUDE.md §5. This page describes what exists right now, and is updated at the end of each phase.

## Modules

| Module | Status | Contents |
|---|---|---|
| `packages/InkEngine` | Phase 1, started | Stroke model; `strokes.bin` codec (LZ4, delta encoding, safe on damaged files); `InkPage` with undo/redo; `PenPalette` for dark paper |
| `packages/DocumentFormat` | Started | `Manifest` (schema v1, tolerant of newer files) |
| `packages/SyncKit` | Started | `ConflictResolver`: last writer wins per page, and the losing edit is kept as a conflict copy |
| `apps/ios` | Skeleton | xcodegen `project.yml`, `AppContainer`, `FeatureFlags.v1`, generated `DesignTokens` |

## How an edit flows through the app

```
Pencil input → live stroke layer (Metal, off the main thread)
            → on lift: DocumentStore.apply(.ink(.add([stroke])))
            → op log (flushed every 500 ms) → InkPage → only the affected 2048² tiles are redrawn
```

`InkPage.apply`, `undo` and `redo` return the strokes that changed. The renderer uses their bounds to decide which tiles to redraw.

## Design tokens

- `design/tokens.json` is the single source for colours, fonts, spacing and the pen palette.
- `scripts/gen_tokens.py` generates `apps/ios/Inkwell/DesignSystem/DesignTokens.swift` from it, and fails if any colour pair drops below WCAG AA.
- `PenPalette` in InkEngine copies the pen colours by hand, and a test checks that it still matches the JSON.

## Commands

Package tests run with only the Command Line Tools installed:

```
scripts/swift-test.sh packages/InkEngine
scripts/swift-test.sh packages/DocumentFormat
scripts/swift-test.sh packages/SyncKit
scripts/gen_tokens.py            # add --check in CI
```

The app itself needs full Xcode:

```
cd apps/ios && xcodegen generate
xcodebuild -scheme Inkwell -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' test
```
