# Tucked — 1.5.0 Browsing & Detail

## Next

Opened December 25, 2026. [Revised scope and acceptance criteria](docs/superpowers/specs/2026-12-26-v1.5.0-spec.md) agreed December 26. Chapter 7 is at Stop 7. Record evidence as each check clears. At every stop, report results and open decisions to Geoff and wait for explicit approval before continuing. A merge does not start the next chapter.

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
- [x] Test changed-item indexing, stale result removal and full rebuild recovery. December 26 — 16 focused Mac tests passed, including overlapping saves, interrupted writes followed by a revert, failed fetch and delete, corrupt and missing state, weekly and forced refresh.
- [x] Measure CPU per changed save. December 26 — Release, Tucked Perf iOS 27.3 simulator, Mac mini, copies of the December 25 stores, isolated named Core Spotlight index. Median process CPU seconds across three runs at each size, alternating the old full item and thumbnail submission with incremental updates (Favorite, open, Favorite). At 500 items, 0.965 → 0.141 s. At 3,000, 6.032 → 0.633 s. The December 25 app observations were approximately 0.9 and 5.2 s. The 0.4 s estimate was optimistic.
  - Median elapsed background work for changed saves was 0.123 and 0.643 s respectively. An unchanged refresh still scans and hashes artwork (0.098 and 0.559 CPU seconds). Initial full builds cost 1.836 and 5.630 CPU seconds. These are indexing measurements only. Launch memory and visible interaction time were not remeasured.
- [x] Independent review completed December 26. Addressed both findings and passed re-review. Preserve the 1.4 ID inventory during an interrupted upgrade. Compare titles, keywords, descriptions, OCR and thumbnail bytes with a clean rebuild.
- [x] December 26 — `e85de01` passed Debug unit suites on macOS (458 passed) and iOS 27.3 (454 passed), with 16 expected skips each and zero failures. Both simulator schemes built. Covered Share saves, JSON import, OCR, late artwork, collection changes, clone replacement, restore, deletion, failed operations and the simulated CloudKit import callback. Live iCloud and system search remain device checks.
- [x] December 26 — iOS 27.3 UI suite passed 26 tests with one expected StoreKit purchase skip and zero failures.
- [x] December 26 — Geoff confirmed all four iPhone Spotlight checks passed. Shared saves appeared after reopening, iCloud edits arrived, taps selected the right save and deleted results disappeared.
- [x] **Stop 2.** Geoff signed off on Spotlight for 1.5.0 and approved Chapter 3. Keep main unchanged.

### 3. Visual direction

- [x] December 26 — Presented the [interactive design review](docs/design/1.5-visual-review.html). Open locally in a browser at 100% zoom. Includes compact iPhone, resizable iPad split and Mac simulations, Grid/List, light and dark, missing artwork, empty results and both Quick Tuck sizes with tinted variants and the original capture.
  - Verified search → Images → Get Info → return and empty → All in 36 prototype combinations. Checked nine widget device and appearance combinations. Widget dimensions are reference point sizes. Native layouts, symbols, system tint and hardware remain unverified.
  - Approved by Geoff. Hide quick filters when the sidebar is visible, adopt the three domain palettes and snippet paper, add a dedicated Info button, offer three iPad and Mac densities with Comfortable as default, and use the framed screenshot symbol and quieter medium Search row.
- [x] **Stop 3.** Geoff approved all six choices above and Chapter 4. Keep Info access in Chapter 5 and widget implementation in Chapter 6.

### 4. Browsing improvements

- [x] Implement All, Links, Images, Snippets and Favorites in All Items when the sidebar is hidden. Use the existing destination rules with the current search and sort. Returning to the sidebar clears the temporary filter. Apply approved fallback and snippet surfaces to Grid and List, with solid Increase Contrast surfaces and bundled palette notices.
  - December 26 — iPhone search → Images → no matches → Clear Filter retained the search, and Favorites narrowed it again. Mac and iOS unit suites passed 461 and 457 tests respectively with 16 expected skips each. Tests cover membership, sort, domain mapping and width changes. Both largest-text UI checks passed.
- [x] December 26 — iOS 27.3 UI suite initially passed 24, skipped one purchase audit and failed three context-menu checks because the helper scrolled the horizontal filters. Targeted the scroll view containing the card. All three passed on the same simulator afterward. All six tests using the helper also passed on iOS 27.2.
- [x] Geoff confirmed all three checks passed, covering iPhone filtering and clearing, card readability and density during resizing.
- [x] Geoff approved Compact, Comfortable (default) and Large for iPad and Mac Grid.
- [x] Verify all three densities on iPad and Mac under live resizing. December 26 — iPad Pro 11-inch simulator, 834 → 423 pt window, first card widths Compact 149 → 168, Comfortable 190 → 188, Large 258 → 284. Maximizing restored full width. The sidebar hid the filters when visible. Compact survived relaunch and Grid/List changes. Restored Comfortable.
  - Mac Debug in-memory window drag from 1,100 pt to 867–878 pt passed at all three densities. Verified ⌘2 to List and ⌘1 back to Grid in each. These are agent checks, separate from hardware acceptance.
- [x] **Stop 4.** Geoff accepted browsing and approved Chapter 5.

### 5. Richer Get Info

- [x] Deliver approved access, preview, actions, organization and item details across all kinds. Grid and List have separate Info buttons outside selection and Recently Deleted. Get Info keeps the library in place and reuses its preview cache, viewer, recognized links and organization actions.
  - December 26 — iPhone 18 Pro simulator retained the search and Favorites filter after the last matching item left the results. Long snippet expansion, detected image links, Copy Text, opening and closing the viewer in List, and context-menu organization passed on iPhone and iPad Pro 11-inch simulators. Fixed a narrow link button layout found in screenshots and added a regression check.
  - Debug unit suites passed 457 on iOS and 461 on Mac with 16 expected skips each. Ten targeted iPhone, three iPad and three Mac UI tests passed across runs. Rechecked the corrected layout in light and dark screenshots. Mac XCTest reported the overlapping Info button as not hittable, so the test clicks its center and verifies the resulting sheet. Live VoiceOver was part of Geoff’s subsequent checks.
- [x] Geoff passed all three checks, including returning to the same place after inspecting and organizing an item, image text and links, long snippet copy, and VoiceOver access and focus.
- [x] Separate matching GitHub repository names and descriptions for display only. Verified the notesctl example in an iPhone simulator screenshot. Four focused iOS and three Mac tests passed.
- [x] Geoff approved the revised Get Info typography.
- [x] **Stop 5.** Geoff signed off and approved Chapter 6.

### 6. Quick Tuck refresh

- [x] Refresh small and medium Quick Tuck. Filled Photos and a framed phone for Screenshots, shared library gradients, larger symbols, scaling medium labels and a centered 44 pt Search row. Kept the four capture routes, background URL, reading order and accessibility labels.
  - December 26 — Compared SwiftUI renders against the 1.4 screenshot and approved layout at 164/344 and 170/364 pt widths. Checked 141/292 pt at the 16 pt label cap too. Light, dark and simulated monochrome examined in a Mac render harness. These are layout checks outside WidgetKit.
- [x] Debug iOS and Mac suites passed 459 and 463 unit tests respectively, 16 expected skips each. Five route UI tests passed including typing without a tap after Search on iPhone at largest text and Mac, and preserving Mac results on the background route. Verified the widget bundles include palette notices.
- [x] Geoff confirmed the Chapter 6 device pass for installed Quick Tuck widgets.
- [x] **Stop 6.** Geoff signed off on Quick Tuck and approved Chapter 7.

### 7. Integration and release

- [x] Agent verification on December 26 — Debug app and Share schemes built for iOS Simulator and macOS. Generic iOS device build succeeded. The signed iOS and Mac Debug app and Share include CloudKit. Their embedded widgets have only the corresponding library group for data access. Schema, entitlements and purchase configuration are unchanged from main.
- [x] Unit tests — 459 iOS and 463 Mac passed, 16 expected skips per platform. My Tucks previews remain off by default and private and preview instances passed independently.
- [x] Layout evidence — iPad Pro 11-inch iOS 27.3 with Increase Contrast showed solid card backgrounds and readable filters. Restored the setting. Reviewed a grayscale rendering of Quick Tuck. Photos and Screenshots retain distinct silhouettes. See Chapters 4–6 for actual resizing, maximum text, light and dark, keyboard, VoiceOver and hardware results.
- [x] Full Debug UI suites — 31 passed on iOS 27.3 and 28 on Mac. The purchase audit was skipped on each as expected. Zero failures.
- [x] Repeated Release measurements at 10, 500 and 3,000 saves on Tucked Perf. At 3,000, launch averaged 2.071 s, Favorite stalls totaled 0.917 s, peak footprint reached 817 MB and scrolling remained flat. Paired Spotlight CPU per change fell from 5.754 to 0.593 s. Restored the original simulator store.
- [x] Reviewed 966cb98 through 1bbff4b against the approved scope, the changelog and all 26 live English screenshots. See [integration review](docs/verification/1.5.0-integration.md).
- [ ] Review the proposed screenshot and copy changes with Geoff before packaging.
- [ ] **Stop 7.** Present results, open work and proposed package to Geoff. Wait for explicit release authorization before packaging or distribution.
- [ ] Complete only authorized release steps. Reconcile remaining checks with Geoff, record agreed deferrals in existing notes and retire this file at close.
