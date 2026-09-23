# `.inkwell` file format

A notebook is one `.inkwell` package: a zip archive. The package layout is in CLAUDE.md §3.1. This document specifies what the code implements today.

## `manifest.json` — schema version 1

The manifest is implemented in `packages/DocumentFormat/Sources/DocumentFormat/Manifest.swift`. A fixture file is at `packages/DocumentFormat/Fixtures/manifest-v1.json`.

| Key | Type | Required | Notes |
|---|---|---|---|
| `schemaVersion` | int | yes | Readers refuse a higher version than they know and leave the file untouched. |
| `id` | UUID string | yes | |
| `title` | string | no | Defaults to `""`. |
| `createdAt` | ISO 8601 | yes | |
| `updatedAt` | ISO 8601 | no | Defaults to `createdAt`. |
| `pageOrder` | [UUID] | no | Defaults to `[]`. |
| `tags` | [string] | no | Defaults to `[]`. |
| `paper` | `"light"` \| `"dark"` | no | Defaults to `"light"`. Unknown values also read as `"light"` (ADR 0003). |

Readers ignore any key they don't recognise, so manifests written by newer app versions still open.

## `pages/{pageId}/strokes.bin` — version 1

The stroke file is implemented in `packages/InkEngine/Sources/InkEngine/Codec/StrokeCodec.swift`. All values are little-endian.

### Header (11 bytes)

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | Magic: `INKW` |
| 4 | 2 | Version: `1` |
| 6 | 1 | Compression: `0` = none, `1` = LZ4 raw block |
| 7 | 4 | Body length after decompression. Readers refuse values over 512 MB. |

### Body

The body is `strokeCount u32`, followed by that many strokes.

**Stroke** (39 bytes, then its points):

| Size | Field |
|---|---|
| 16 | id (UUID bytes) |
| 2 | toolId |
| 4 | colour: r, g, b, a. Always the light-paper colour. |
| 4 | width (`f32`) |
| 1 | layer |
| 8 | createdAt: milliseconds since 1970 |
| 4 | pointCount |

**Point** (18 bytes):

| Size | Field |
|---|---|
| 4 | x (`f32`) |
| 4 | y (`f32`) |
| 2 | pressure (`f16`) |
| 2 | tilt (`f16`) |
| 2 | azimuth (`f16`) |
| 4 | t: milliseconds since the stroke started (`u32`) |

The first point of each stroke stores absolute values. After that, `x` and `y` store the `f32` change from the previous *reconstructed* point, and `t` stores the wrapping `u32` change. See ADR 0004.

### Tool IDs

These numbers are stored in files, so they must never be reused or renumbered.

| ID | Tool |
|---|---|
| 1 | fountain pen |
| 2 | ballpoint |
| 3 | pencil |
| 4 | marker |
| 5 | highlighter |

### Damaged files

`StrokeCodec.decodeRecovering` never crashes on bad input. It returns every complete stroke it could read, plus an error describing the damage. Fuzz tests check this against random corruption and random bytes.
