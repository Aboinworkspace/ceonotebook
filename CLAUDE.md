# INKWELL — Claude Code Build Spec (end-to-end)

> Drop this file at the repo root as `CLAUDE.md`. Then run: `claude` → "Read CLAUDE.md and execute the build plan phase by phase. After each phase, run the checks in the Definition of Done before moving on."

> **Accepted decisions that amend this spec — read before building:**
> - [ADR 0001](docs/ADR/0001-native-swift-replaces-flutter-prototype.md): the LV Notes Flutter prototype was archived and replaced.
> - [ADR 0002](docs/ADR/0002-v1-scope-pricing-and-india-focus.md): merged free tier; backend features flagged off in v1; no sign-in in v1; India focus (exam tracks, `en-IN` source language, Tamil added).
> - [ADR 0003](docs/ADR/0003-palette-and-dark-paper.md): accessible palette; paper is light by default, with an optional dark paper per notebook.
> - [ADR 0004](docs/ADR/0004-toolchain-and-stroke-codec-details.md): Swift 6, Swift Testing, LZ4 from Apple's Compression framework, and the stroke codec details.

---

## 0. Product

**Inkwell** — a CollaNote-class canvas note app: handwriting with stylus, PDF markup, audio that follows the pen, planners, flashcards, and an AI study assistant. Target users: students, professionals, creatives. Free core + Pro subscription.

**Platforms (in order):** iPadOS (primary, stylus-first) → iPhone → macOS (Catalyst) → Android (Phase 2, separate ink engine).

**Non-negotiables**
- Pen latency < 20 ms on iPad (Apple Pencil, predicted touches, Metal rendering).
- 100 % offline. Sync is additive, never required.
- Original PDFs are never mutated; annotations live in a separate layer.
- Every document is a single portable `.inkwell` package (zip) — no lock-in.

---

## 1. Tech stack (decided — do not re-litigate)

| Layer | Choice | Why |
|---|---|---|
| iOS/iPadOS/macOS app | **Swift 6 (ADR 0004), SwiftUI + UIKit bridging** | Only stack that gives sub-20 ms Pencil latency, hover, squeeze, double-tap |
| Ink engine | **PencilKit for capture + custom Metal renderer** for 50+ brushes | PencilKit alone caps you at 5 tools; custom renderer unlocks brushes, textures, shape recognition |
| PDF | **PDFKit** + `PDFAnnotation` overlay layer | Native, fast, keeps original untouched |
| Handwriting → text / math | **Vision `VNRecognizeTextRequest`** (offline) + on-device **Core ML** math model; server fallback to Anthropic API for complex math | Offline-first |
| Audio | **AVAudioEngine** + timestamped stroke index | Karaoke-style playback |
| Local DB | **SwiftData** (metadata/index) + **files on disk** (strokes as binary, media) | Fast search, large canvases stay off the DB |
| Sync | **CloudKit** (private DB) Phase 1; own backend Phase 2 | Zero server cost to ship v1 |
| Backend (Phase 2) | **NestJS + TypeScript + PostgreSQL + S3-compatible storage**, Redis for jobs | Matches your MERN/NestJS competency; needed for sharing, marketplace, AI proxy, Android |
| AI proxy | NestJS service calling **Anthropic API** (Claude Sonnet for chat/summaries, Haiku for cheap tasks) — keys never on device | Cost control + abuse protection |
| Android (Phase 2) | **Kotlin + Jetpack Compose + custom ink engine in Rust via UniFFI** (shared with iOS later) | Flutter/RN ink latency is not acceptable for a pen-first product |
| Payments | StoreKit 2 (Apple) / Play Billing; RevenueCat to unify | |
| Analytics / crash | TelemetryDeck (privacy-safe) + MetricKit + Sentry | |
| CI | GitHub Actions + Fastlane + TestFlight | |

**Do NOT use:** Flutter, React Native, Electron, WebView canvases for the ink layer.

---

## 2. Repository layout

```
inkwell/
├── CLAUDE.md
├── apps/
│   ├── ios/                     # Xcode project (SwiftUI app)
│   │   ├── Inkwell/
│   │   │   ├── App/             # entry, DI container, scene config
│   │   │   ├── Features/
│   │   │   │   ├── Library/     # notebooks, folders, search
│   │   │   │   ├── Canvas/      # the editor — most code lives here
│   │   │   │   ├── PDF/
│   │   │   │   ├── Audio/
│   │   │   │   ├── AI/
│   │   │   │   ├── Planner/
│   │   │   │   ├── Flashcards/
│   │   │   │   ├── Templates/
│   │   │   │   ├── Settings/
│   │   │   │   └── Paywall/
│   │   │   ├── DesignSystem/    # tokens, components, icons
│   │   │   └── Resources/
│   │   ├── InkwellTests/
│   │   └── InkwellUITests/
│   └── android/                 # Phase 2
├── packages/
│   ├── InkEngine/               # Swift package: stroke model, brushes, Metal renderer, shape recog
│   ├── DocumentFormat/          # Swift package: .inkwell package read/write, migrations
│   ├── SyncKit/                 # CloudKit adapter + conflict resolution
│   └── ink-core-rs/             # Rust (Phase 2): shared stroke math + serialization
├── backend/                     # NestJS monorepo (Phase 2)
│   ├── apps/api/
│   └── libs/{auth,sharing,marketplace,ai,billing}
├── design/                      # exported tokens from Claude Design
└── docs/
    ├── ARCHITECTURE.md
    ├── FILE_FORMAT.md
    └── ADR/                     # architecture decision records
```

---

## 3. Data model

### 3.1 `.inkwell` package (zip)
```
note.inkwell/
├── manifest.json        # schema version, id, title, created/updated, page order, tags
├── pages/
│   └── {pageId}/
│       ├── page.json    # size, background template id, PDF page ref, layers order
│       ├── strokes.bin  # binary stroke stream (see 3.2)
│       ├── objects.json # text boxes, images, stickers, links, shapes, flashcard pins
│       └── audio.json   # stroke-index ↔ audio timestamp map
├── assets/              # images, stickers (content-addressed by SHA256)
├── pdf/original.pdf     # untouched import, if any
├── audio/{id}.m4a
└── index.json           # recognized text per page for search (regenerated)
```

### 3.2 Stroke binary format
- Header: magic `INKW`, u16 version.
- Per stroke: `id(uuid16) toolId(u16) color(rgba8) width(f32) layer(u8) createdAt(u64) pointCount(u32)` then points `x f32, y f32, pressure f16, tilt f16, azimuth f16, t u32(ms)`.
- Delta-encode coordinates, LZ4 compress the stream.
- Undo/redo operates on an append-only op log (`ops.log`) flushed every 500 ms; compacted on close.

### 3.3 SwiftData entities (metadata only)
`Notebook { id, title, coverId, folderId, tags[], updatedAt, isPinned, isTrashed, cloudRecordName }`
`Folder { id, name, parentId, color }`
`PageIndex { id, notebookId, ordinal, thumbnailPath, recognizedText, hasAudio, hasPDF }`
`FlashcardDeck { id, title, cards[], notebookId?, isPublic, sourcePageId? }`
`Flashcard { id, front, back, ease, interval, dueAt }` (SM-2)
`Recording { id, notebookId, filePath, duration, transcriptPath? }`
`Template { id, kind(paper|planner|sticker), assetPath, isBuiltIn, isPurchased }`

---

## 4. Feature spec (build in this order)

### P0 — Ship-blocking core
1. **Library**: folders, notebooks, covers, pin, search (title + recognized text), sort, grid/list, trash with 30-day restore, iCloud status badge.
2. **Canvas editor**
   - Infinite vertical scroll pages (A4/Letter/custom/infinite canvas).
   - Tools: fountain pen, ballpoint, pencil, marker, highlighter (auto straight-line + auto-align to text), eraser (stroke/pixel/lasso), lasso (move/resize/rotate/copy/recolor/convert-to-text), text box, shapes, image, sticker, link, ruler.
   - Pencil: pressure, tilt, hover preview (M2), double-tap to switch, squeeze quick menu, palm rejection.
   - Shape recognition: hold-to-snap lines, circles, rectangles, triangles, arrows, tables.
   - Zoom 10 %–3200 %, two-finger pan/undo, three-finger redo, pinch to zoom, magnifier window at bottom for tiny writing.
   - Layers panel (min 4 layers per page).
   - Toolbar: customizable, 8 favorite tools with saved colour/width presets, docked top/left/right/bottom, collapsible.
   - Page ops: add/duplicate/delete/reorder, rotate, change template, page thumbnails sidebar, bookmarks, outline.
   - Split view + Slide Over + Stage Manager, two notebooks side-by-side, drag-and-drop between them.
3. **Templates**: 180+ papers (lined, grid, dotted, Cornell, music, isometric, planners) generated as vector `PaperTemplate` JSON, dark-mode-aware.
4. **PDF**: import PDF/DOCX/PPTX (convert via server or on-device `PDFKit`+`QuickLook`), annotate, outline nav, text search inside PDF, export flattened or with annotation layer, page insert between PDF pages.
5. **Export**: PDF, PNG/JPG per page, `.inkwell`, plain text (from recognition), Markdown. Share sheet + Files.
6. **Handwriting recognition**: on-device Vision OCR, lasso → "Convert to text", full-text search across all notebooks, spotlight indexing.
7. **Undo/redo** unlimited within session, autosave every 500 ms, crash-safe (op log replay).
8. **iCloud sync** (CloudKit): notebooks as CKAsset zips + metadata records; last-writer-wins per page with conflict copy; background sync; per-notebook "keep offline".
9. **Paywall + StoreKit 2**: Free (3 notebooks, 12 basic brushes, PDF import ≤ 10 MB, 5 AI requests/day, 10 min audio per recording, watermarked time-lapse) vs Pro (₹/$ monthly, yearly, lifetime) — full table in ADR 0002. Restore purchases. Family sharing.

### P1 — Differentiators (the reason people switch)
10. **Audio that follows the pen**: record while writing; each stroke gets a timestamp; tap any stroke → playback seeks; scrubber highlights strokes karaoke-style; on-device Speech transcription; AI summary of lecture.
11. **AI assistant (side panel, contextual)**
    - Explain selection / summarize page / quiz me on this page / fix my handwriting into clean text / translate (90+ langs, on-device where possible).
    - Sketch → illustration (server, Anthropic + image model), custom sticker maker.
    - Math: handwritten equation → step-by-step (on-device model first, server fallback).
    - Offline mode: on-device small model for summarize/translate; graceful degrade.
12. **Planner**: hyperlinked daily/weekly/monthly planners, habit tracker, to-do with checkboxes, links from date → notebook page, reminders via EventKit.
13. **Flashcards**: create manually, from lasso selection, or AI-generated from page. SM-2 spaced repetition, pin a card onto any page, deck sharing via link (Phase 2 backend), community deck browse.
14. **Calculator emulator** widget (scientific + graphing) as a floating panel.
15. **Presentation mode**: external display shows clean canvas without toolbars, laser pointer, and page nav.

### P2 — Delight & retention (what makes users *happier*)
16. **Focus mode**: hides everything but the page; ambient sounds (rain, café) with optional Pomodoro timer that logs study time per notebook.
17. **Smart Ink**: pen texture presets ("Wet ink", "Chalk", "Neon"), stroke smoothing slider, auto-straighten lines when drawing slowly, auto-align handwriting to baseline with subtle guide.
18. **Instant note from Lock Screen / Control Center / Action button** — zero taps to blank page (Quick Note).
19. **Time-lapse replay** of a page (stroke replay → shareable MP4). Massive social hook for students.
20. **Live collaboration** (Phase 2 backend, CRDT via Automerge/Yjs port): share link, cursors, comments.
21. **Version history** per page (daily snapshots for Pro, 30 days).
22. **Widgets**: recent notebooks, today's planner, "cards due".
23. **Backlinks & [[wiki links]]** between pages; graph view of notebooks.
24. **Voice memo → note**: dictate, AI structures it into headings/bullets, hand-written feel with your own font (Pro: train a font from 40 samples of your handwriting).
25. **Marketplace**: creators sell planners/sticker packs/decks, 80/20 split (Phase 2).
26. **Accessibility**: VoiceOver on library and text objects, Dynamic Type, reduce motion, left-handed toolbar, colour-blind safe palettes, high-contrast paper.
27. **Study stats**: weekly report — pages written, minutes focused, cards reviewed, streaks.
28. **Apple Watch / phone companion**: quick audio memo → lands in inbox notebook.

---

## 5. Architecture rules

- **MVVM + Coordinator**, `@Observable` view models, one `AppContainer` for DI (protocols for every service; mock impls for tests).
- Canvas rendering thread ≠ main thread. `CanvasRenderer` (Metal) draws committed strokes to a cached texture per page tile (2048×2048 tiles); live stroke drawn on a separate transparent layer. Never re-render the whole page on a new point.
- All document mutations go through `DocumentStore.apply(op: DocumentOp)` → op log → in-memory model → renderer invalidation of affected tiles only.
- Strict modules: `Features/*` may depend on `packages/*` and `DesignSystem`, never on each other directly — communicate via `AppEvents` (Combine publisher) or Coordinator.
- No business logic in SwiftUI views.
- Feature flags via `FeatureFlags` (local JSON, remote override later).
- Every network call behind `APIClient` protocol with retry/backoff; AI calls stream (SSE) into the panel.
- Secrets: none in the app binary. Anthropic key only in backend.

---

## 6. Backend (Phase 2) — NestJS

Modules: `auth` (Sign in with Apple/Google, JWT + refresh), `users`, `documents` (presigned S3 uploads, versioning), `sharing` (links, permissions, CRDT relay over WebSocket), `ai` (Anthropic proxy with per-user token budget, prompt templates, caching), `marketplace` (Stripe Connect / RevenueCat webhooks), `flashcards` (public decks, moderation), `search` (Meilisearch), `jobs` (BullMQ: transcription, DOCX→PDF via LibreOffice container, thumbnail gen).
Infra: Docker Compose dev; Postgres 16, Redis 7, MinIO; deploy to Fly.io/Railway first, then AWS Mumbai. OpenAPI generated; iOS client generated from it (`swift-openapi-generator`).

---

## 7. Build plan (Claude Code executes sequentially)

**Phase 1 — Foundation (week 1–2)**
- Create Xcode project, SPM packages `InkEngine`, `DocumentFormat`, `SyncKit`.
- Implement stroke model, binary codec + tests (round-trip, fuzz).
- Metal renderer: draw strokes with variable width from pressure; tile cache; 120 Hz ProMotion; predicted touches.
- Basic canvas with fountain pen + eraser + undo. Instruments trace: verify < 20 ms.

**Phase 2 — Editor complete (week 3–5)**
- All tools, lasso, layers, shapes recognition, text boxes, images, templates engine, page management, toolbar customisation, zoom/magnifier.

**Phase 3 — Library, persistence, export (week 6)**
- SwiftData index, `.inkwell` package I/O, autosave op-log, trash, search, export PDF/PNG/text, Files integration, Spotlight.

**Phase 4 — PDF & recognition (week 7)**
- PDFKit import/annotate/export, DOCX/PPTX conversion path, Vision OCR indexing, convert-to-text.

**Phase 5 — Audio + AI + Planner + Flashcards (week 8–10)**
- Audio-follows-pen, transcription, AI panel with streaming, math solver, planners with hyperlinks, flashcards with SM-2, calculator.

**Phase 6 — Sync, monetisation, polish (week 11–12)**
- CloudKit sync + conflict copies, StoreKit 2 paywall, onboarding, widgets, Quick Note, focus mode, time-lapse export, accessibility pass, localisation (en-IN source; hi, te, ta, es, ja, de, fr, pt, zh, ko).

**Phase 7 — Backend + Android (post-launch)**
- NestJS API, sharing/collab, marketplace, Rust ink core, Android app.

---

## 8. Definition of Done (per phase)

- `xcodebuild test` green; unit coverage ≥ 70 % on `InkEngine` and `DocumentFormat`.
- No main-thread work > 8 ms on canvas (Instruments "Hangs" clean).
- Memory: 200-page notebook with PDF < 400 MB resident.
- App launches to library < 800 ms cold on iPad Air M2.
- All strings in `Localizable.xcstrings`; no hard-coded UI text.
- Accessibility Inspector: zero errors on Library/Settings/Paywall.
- SwiftLint clean (`.swiftlint.yml` at repo root, strict).
- Update `docs/ARCHITECTURE.md` and add an ADR for any deviation from this file.

---

## 9. Testing strategy

- Unit: stroke codec, op log replay, SM-2 scheduler, template generator, sync conflict resolver.
- Snapshot tests (swift-snapshot-testing): every brush at 3 pressures, every template light/dark.
- UI tests: create notebook → write → export PDF → reopen; PDF import → annotate → export.
- Performance tests: `XCTMetric` for stroke render, page load, search over 1 000 notebooks.
- Fuzz: random `.inkwell` corruption must never crash — always recover with what's readable.

---

## 10. Monetisation & launch checklist (professional-grade)

- Pricing: Free tier generous enough to hook; Pro ₹499/mo, ₹2,999/yr, ₹7,999 lifetime (localised tiers via App Store pricing).
- Student discount (education email verification), 14-day trial.
- App Store: privacy nutrition labels, App Privacy Report clean, no tracking SDKs.
- Legal: privacy policy, terms, GDPR/DPDP (India) data export & delete-account in-app.
- Support: in-app help centre (searchable), "Report a bug" with auto-attached diagnostics (no note content), feedback board.
- Onboarding: optional exam track (JEE, NEET, UPSC, CA, College, School) + language picker (ADR 0002), 60-second interactive tour on a real canvas, import from GoodNotes/Notability/CollaNote (`.goodnotes` ZIP, PDF), sample notebook.
- Growth: time-lapse share with watermark for free users, referral gives 1 month Pro, template creator programme.
- Ops: crash-free sessions > 99.5 % before 1.0; TestFlight beta with 200 students for 4 weeks; weekly release cadence after launch.
- Roadmap page public; changelog in app.

---

## 11. Commands Claude Code should use

```
# scaffold
scripts/gen_tokens.py    # design/tokens.json → DesignTokens.swift + contrast check (--check in CI)
scripts/swift-test.sh packages/InkEngine   # package tests; works with Command Line Tools only
cd apps/ios && xcodegen generate           # project.yml is source of truth
swift build --package-path packages/InkEngine
swift test  --package-path packages/InkEngine
xcodebuild -scheme Inkwell -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' test
swiftlint --strict
fastlane beta            # TestFlight
# backend (phase 7)
pnpm i && pnpm nx serve api && pnpm nx test api
```

## 12. Working agreement for Claude Code

- Read `docs/ARCHITECTURE.md` and the relevant `Features/*/README.md` before touching a module.
- One feature per branch; PR description must list: what, why, screenshots/trace, tests added.
- Ask before: changing the file format, adding a dependency, touching billing.
- Never delete user data paths; migrations must be forward-compatible and tested with fixture files in `packages/DocumentFormat/Fixtures/`.
- Prefer Apple frameworks over third-party. Allowed third-party: swift-snapshot-testing, swift-collections, swift-algorithms, RevenueCat, Sentry, TelemetryDeck, LZ4.
