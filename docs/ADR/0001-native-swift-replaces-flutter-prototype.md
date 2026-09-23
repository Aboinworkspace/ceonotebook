# ADR 0001 — Native Swift replaces the LV Notes Flutter prototype

- Status: accepted
- Date: 2026-09-23

## Context

The workspace held an earlier prototype, **LV Notes**: a Flutter app (Android-first, Drift, `perfect_freehand`) and an empty NestJS starter. CLAUDE.md §1 rules out Flutter for the ink layer because it can't reliably reach the < 20 ms pen latency target, and it makes iPad the primary platform.

## Decision

- Inkwell is built from scratch as described in CLAUDE.md: Swift, SwiftUI with UIKit bridging, and Metal.
- The prototype was archived to `../_archive/lv-notes-flutter-2026-09-23.zip` (without build output) and then deleted from the workspace.
- These parts of the prototype were carried over:
  - its India focus (see ADR 0002)
  - its 12-colour pen palette with light and dark values (see ADR 0003)
  - its subject presets

## Consequences

- None of the Dart code is reused.
- Android support comes back in Phase 7, through a Rust ink core (CLAUDE.md §1).
