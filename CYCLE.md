# Tucked — v1.4.0 Widgets Everywhere

## Next

- [x] Finalize the [spec](docs/superpowers/specs/2026-12-14-v1.4.0-spec.md), [implementation plan](docs/superpowers/plans/2026-12-14-v1.4.0.md) and Testing note. All local links verified, device matrix pending.
- [x] 1. Embed the widget extension on both platforms. Prove authenticated Search control and Search widget delivery into the app, including cold, warm and closed-Mac-window cases, plus the ID-only bookmark route and stale IDs at the 18.0/15.0 targets. Write an evidence note. Stop for Geoff if direct delivery fails.
  - Evidence: [spike note](docs/superpowers/specs/2026-12-17-v1.4.0-routing-spike-evidence.md). Simulator and Mac cases pass; physical iPhone 17 Pro (iOS 27.4) passes widget taps, stale ids and the locked Lock Screen control with Face ID (C6). Open, not blocking: Control Center gallery discovery (recheck in Chapter 3), Mac control (C5), iOS 18 runtime (build-only by decision).
- [ ] 2. Add Screenshots alongside Add Photos and verify filtered multi-selection, cancellation, import limits and OCR.
  - Restored with two separate static `.photosPicker` modifiers (`.images` and `.screenshots`) in `ImageImportPickers`. Verified on Geoff's iPhone 17 Pro (iOS 27.4) and iPhone 17: Add Screenshots… shows screenshots specifically on both phones (2026-12-17; see DECISIONS). Also verified on iOS 27.2 and 27.3 simulators with a genuine `photoScreenshot` asset. Open before closing Chapter 2: full plan 2.4 device pass (alternate pickers, cancel, reselect, multi-import, OCR search + Get Info) and Mac menu/picker check.
- [ ] 3. Deliver five controls and verify locked, unlocked and blocked launches. Record Mac control feasibility.
- [ ] 4. Deliver small and medium Quick Tuck on iPhone, iPad and Mac and verify every action.
- [ ] 5. Deliver My Tucks in three sizes with four sources, private defaults, refresh and stale-item handling. Open items through the Chapter 1 ID route, not `OpenBookmarkIntent`.
- [ ] 6. Run cross-platform regression, accessibility and device checks from Tucked Testing. Reconcile any outstanding evidence with Geoff.
