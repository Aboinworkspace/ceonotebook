# ADR 0003 — Accessible palette, and ink on dark paper

- Status: accepted
- Date: 2026-09-23

## Context

The design's `tokens.json` had several colour pairs below WCAG AA contrast, even though CLAUDE.md §8 requires zero Accessibility Inspector errors. Separately, black ink (`#1C1B19`) on the dark-mode page (`#1E1C1A`) has a contrast of 1.01:1, so ink written in light mode would disappear in dark mode.

## Decisions

### Tokens (source: `design/tokens.json`)

- **Fills are separate from text colours.**
  - `accent`, `success` and `danger` are fills.
  - Each fill has a text-safe partner: `accentText`, `successText`, `dangerText`.
  - Each fill has an `on*` colour for text drawn on top of it.
- **Changed values:**

  | Token | Mode | Old | New |
  |---|---|---|---|
  | `accentText` | dark | `#2E5BFF` | `#6B8CFF` |
  | `muted` | light | `#7A766E` | `#6E6A62` |
  | `danger` | both | `#E5484D` | `#C8353B` |
  | `sepiaInk` | light | `#8A6A2E` | `#7A5C24` |

  The dark `accentPressed` fill stays dark (`#1E44D6`), so white text on it stays readable.
- **New `border` token** (`#8F8A80` / `#78736A`) for input outlines, which need 3:1 contrast. `hairline` is kept for decorative dividers only.
- **Shadows adapt to dark mode.**
- **Fonts map to Dynamic Type text styles**, so they scale with the user's text size.
- **`scripts/gen_tokens.py` generates `DesignTokens.swift`** and fails if any pair listed under `contrast.pairs` drops below its minimum. `--check` mode is for CI.

### Dark paper

- **Paper is light by default, even when the app is in dark mode.**
  - This matches paper notebooks.
  - It keeps imported PDFs, which are always white, consistent with the rest of the notebook.
- **Each notebook can switch to dark paper**: `Manifest.paper` (`light` | `dark`).
- **Strokes always store the light-paper colour.** On dark paper, `PenPalette.resolve(_:on:)` changes the colour at render time:
  - The 12 palette colours swap to their designed dark partner.
  - Custom colours that are nearly black (luminance < 0.05) are inverted.
  - All other colours draw as stored.
  - Alpha is always kept.
- **The stroke file format doesn't change** (CLAUDE.md §12: ask before changing it). Switching a notebook's paper back and forth never rewrites any strokes.
