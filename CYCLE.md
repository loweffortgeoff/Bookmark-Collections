# Tucked — 1.5.0 Browsing & Detail

## Next

Opened December 25, 2026. [Revised scope and acceptance criteria](docs/superpowers/specs/2026-12-26-v1.5.0-spec.md) agreed December 26. Chapter 2 is active. Record evidence as each check clears. At every stop, report results and open decisions to Geoff and wait for explicit approval before continuing. A merge does not start the next chapter.

### 1. Performance foundation

- [x] Start the 1.5.0 branch. On December 26, cut `feature/v1.5-browsing-detail` from `perf/win-hunt` at `7fc6f86`. It already includes `origin/main` at `966cb98` and the test cleanup. Main remains unchanged.

- [x] Measure performance and agree on the fixes.
  - 2026-12-25 — Baseline taken at 10, 500 and 3,000 items (Release, iPhone 18 Pro simulator, iOS 27.3, Mac mini). Main cause: full bookmark reads load every stored image. Geoff approved the four low-risk fixes and split Spotlight into its own step.
- [x] Build the four low-risk fixes on `perf/win-hunt`: free-limit count (`48313cc`), narrower title repair and purge (`734cfbc`), no store sorting (`6f8d088`), one shared library query (`08220cc`).
  - 2026-12-25 — At 3,000 items, launch went from 3.48 to 1.92 s and the freeze after tapping Favorite from 3.43 to 1.24 s. Passed: 466 iOS unit tests (27.2), 29 iOS UI tests (27.3) and 470 macOS unit tests, with only expected skips. Both schemes build. Full numbers in [CHANGELOG](CHANGELOG.md).
- [x] 2026-12-26 — Geoff confirmed launch, Favorite and saving from Share all passed on iPhone.
- [x] Review the four fixes from `perf/win-hunt` and resolve findings on the cycle branch.
  - 2026-12-26 — Reviewed app and Share limits, title repair, purge and duplicate protection, oldest-match ordering, widget routing and sidebar counts. A regression test reproduced missed whitespace-only image titles. Fixed in `b0427f9` without fetching every image.
  - Debug unit suites passed with zero failures. iOS 27.3 (Tucked Perf) ran 463 including 16 expected skips, macOS ran 467 including 16 expected skips. Both iOS simulator schemes built. December 25 timings predate this fix.
- [x] **Stop 1.** 2026-12-26 — Geoff accepted Chapter 1 and approved Chapter 2. A merge to `main` remains a separate decision.

### 2. Spotlight efficiency

- [x] Plan Chapter 2 on `perf/v1.5-spotlight` from `e782889`. Compare background snapshots of all indexed fields and selected artwork. Test unchanged saves, overlapping edits, collection fan-out, external changes, deletion, duplicate replacement, restore and failed fetch/write recovery against a clean rebuild. Keep a weekly and version-triggered rebuild. JSON imports use the same content comparison.
- [ ] Test changed-item indexing, stale result removal and full rebuild recovery.
- [ ] Measure CPU per save against December 25 and verify correctness under local changes, Share, OCR, imports, iCloud and failures.
- [ ] Complete independent review and record Geoff’s real Spotlight search and opening checks separately.
- [ ] **Stop 2.** Agree with Geoff to include the verified change or defer it to a dedicated maintenance cycle. Wait for clearance to start design.

### 3. Visual direction

- [ ] Show light and dark comparisons on compact and wide layouts, including search → filter → Get Info → return. Compare small and medium Quick Tuck at actual size, including tinted variants.
- [ ] **Stop 3.** Record Geoff’s decisions on filter placement, palette, detail access, whether Grid density earns its place and both widget layouts. Wait before implementing any design.

### 4. Browsing improvements

- [ ] Add All, Links, Images, Snippets and Favorites in All Items. Combine with search and sort. Apply approved fallback and snippet surfaces to Grid and List.
- [ ] Resolve the density decision here. If approved, verify Compact, Comfortable and Large on iPad and Mac under live resizing. Otherwise record the omission.
- [ ] **Stop 4.** Review browsing, accessibility and device results with Geoff before starting Get Info.

### 5. Richer Get Info

- [ ] Deliver approved access, preview, actions, organization and item details across all kinds. Preserve ordinary opening and return to the same results.
- [ ] **Stop 5.** Review detail interactions and device results with Geoff before starting widgets.

### 6. Quick Tuck refresh

- [ ] Refresh small and medium layouts. Check all actions, medium Search focus, background taps, tinted appearance, labels and accessibility across supported placements.
- [ ] **Stop 6.** Review both widget sizes and device results with Geoff before integration.

### 7. Integration and release

- [ ] Repeat benchmarks and run cross-platform regression checks. Record automated results separately from Geoff’s hardware acceptance.
- [ ] Reconcile delivered scope, changelog and diff. Review affected store images and copy with Geoff before packaging.
- [ ] **Stop 7.** Present results, open work and proposed package to Geoff. Wait for explicit release authorization before packaging or distribution.
- [ ] Complete only authorized release steps. Reconcile remaining checks with Geoff, record agreed deferrals in existing notes and retire this file at close.
