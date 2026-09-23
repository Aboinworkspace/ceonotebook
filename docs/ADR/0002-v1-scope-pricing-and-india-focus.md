# ADR 0002 — v1 scope, pricing and India focus

- Status: accepted
- Date: 2026-09-23

## Context

The design file (`Palette decision and scope planning/Inkwell.dc.html`) and CLAUDE.md disagreed on pricing and on the free tier. The design also shows features that need the Phase 7 backend. Separately, the archived LV Notes plan (ADR 0001) targeted Indian students.

## Decisions

### Pricing (CLAUDE.md wins over the design)

| Plan | Price |
|---|---|
| Pro monthly | ₹499 |
| Pro yearly | ₹2,999 |
| Pro lifetime | ₹7,999 |

- Other countries get localised App Store price tiers.
- New users get a **14-day** free trial.
- Any "save X%" copy must be calculated from the real prices. At launch, yearly is 50% cheaper than 12 months of monthly.
- The design's $4.99 / $39.99 / $99 and 7-day trial are replaced. So is its "Save 40%" label, which was wrong: yearly was only 33% off.

### Free tier (merged from both sources)

| | Free | Pro |
|---|---|---|
| Notebooks | 3 | Unlimited |
| Brushes | 12 basic | 50+ |
| PDF import | ≤ 10 MB | Unlimited |
| AI panel | 5 requests / day | Unlimited (fair-use cap set by the backend) |
| Audio recording | 10 min per recording | Unlimited |
| Time-lapse export | Watermarked | Clean MP4 |
| Templates & stickers | Free set | All |
| Sync | iCloud | iCloud |

- The paywall is the only place these limits are defined in code.
- "Shared editing" is **not** listed as a Pro benefit until it ships. Advertising a feature that doesn't exist yet gets the app rejected in App Review.

### Backend-dependent features are off in v1

These screens appear in the design but are hidden behind `FeatureFlags` until Phase 7:

- share links and permissions
- live collaboration
- the "Shared" sidebar item
- community decks
- the template marketplace and creator pages

`FeatureFlags.v1` has them all off, and a test enforces this.

### No account sign-in in v1

- Sign in with Apple is removed from onboarding. CloudKit needs no account, and requiring sign-in for features that don't need an account breaks App Review guideline 5.1.1.
- The Account row in Settings shows iCloud status, not an email address, because CloudKit doesn't expose the user's email.

### India focus (merged in from the LV Notes plan)

- **Onboarding:**
  - Step 1: pick an optional exam track: JEE, NEET, UPSC, CA, College / University, School (Class 8–12), Other.
  - Step 2: pick a language, shown in its own script.
  - Picking a track pre-creates subject folders from `design/tokens.json` → `subjects`.
- **Languages:**
  - Tamil (`ta`) is added to the CLAUDE.md §7 localisation list.
  - The source language is **English (India)** (`en-IN`), which uses UK spelling and matches the design copy ("Summarise", "Favourite").
- **Templates:** exam packs are added to the template catalogue:
  - JEE Physics formula sheet
  - NEET Biology diagram sheet
  - UPSC answer-writing sheet
- **Open risk: Hindi and Telugu handwriting recognition.** It isn't confirmed that Vision's `VNRecognizeTextRequest` supports these scripts. This must be checked against the current SDK in Phase 4. If they aren't supported, Indic recognition goes through the backend (Phase 7), and search in those scripts stays limited to typed text until then.
