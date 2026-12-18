# Tucked — v1.4.0 Widgets Everywhere

## Next

- [x] Finalize the [spec](docs/superpowers/specs/2026-12-14-v1.4.0-spec.md), [implementation plan](docs/superpowers/plans/2026-12-14-v1.4.0.md) and Testing note. All local links verified, device matrix pending.
- [x] 1. Embed the widget extension on both platforms. Prove authenticated Search control and Search widget delivery into the app, including cold, warm and closed-Mac-window cases, plus the ID-only bookmark route and stale IDs at the 18.0/15.0 targets. Write an evidence note. Stop for Geoff if direct delivery fails.
  - Evidence: [spike note](docs/superpowers/specs/2026-12-17-v1.4.0-routing-spike-evidence.md). Simulator and Mac cases pass; physical iPhone 17 Pro (iOS 27.4) passes widget taps, stale ids and the locked Lock Screen control with Face ID (C6). Open, not blocking: Control Center gallery discovery (recheck in Chapter 3), Mac control (C5), iOS 18 runtime (build-only by decision).
- [x] 2. Add Screenshots alongside Add Photos and verify filtered multi-selection, cancellation, import limits and OCR.
  - Evidence (2026-12-17): Two separate static `.photosPicker` modifiers (`.images` and `.screenshots`) in `ImageImportPickers` with `ImagePickerPresentation` capturing the import target per presentation. Automated: macOS unit suite 455 passed (16 expected skips, 0 failures), iOS Simulator focused unit tests 29/29 (`ScreenshotPickerTests`, `ImageImportTests`, `WidgetRouteTests`, `QuickActionRoutingTests`), `testAddMenuOffersPhotosFilesAndClipboard` passed on macOS (Add + File menus) and iOS Simulator, signed iOS and native macOS Debug builds pass. Physical device & Mac: Geoff verified the full plan 2.4 pass on iPhone 17 Pro (iOS 27.4) — alternating Photos/Screenshots pickers, cancel, collection target, reselecting the same screenshot, unfiled multi-import from All Items, OCR search + Get Info — plus Mac Add/File menus, Screenshots picker, and Add Image Files… outside Photos (also earlier screenshots-filter check on iPhone 17 and iOS 27.2/27.3 simulators).
- [ ] 3. Deliver five controls and verify locked, unlocked and blocked launches. Record Mac control feasibility.
- [ ] 4. Deliver small and medium Quick Tuck on iPhone, iPad and Mac and verify every action.
- [ ] 5. Deliver My Tucks in three sizes with four sources, private defaults, refresh and stale-item handling. Open items through the Chapter 1 ID route, not `OpenBookmarkIntent`.
- [ ] 6. Run cross-platform regression, accessibility and device checks from Tucked Testing. Reconcile any outstanding evidence with Geoff.
