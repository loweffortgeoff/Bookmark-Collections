# Tucked — v1.5.0

Started 2026-12-25 with performance work, recorded here the same day after the first four fixes were built. Geoff set the scope on 2026-12-25: the performance work plus the v1.5.0 browsing and detail items from Tucked Testing.

## Next

- [x] 1. Measure performance and agree on the fixes.
  - 2026-12-25 — Baseline taken at 10, 500 and 3,000 items (Release, iPhone 18 Pro simulator, iOS 27.3, Mac mini). Main cause: full bookmark reads load every stored image. Geoff approved the four low-risk fixes and split Spotlight into its own step.
- [x] 2. Build the four low-risk fixes on `perf/win-hunt`: free-limit count (`48313cc`), narrower title repair and purge (`734cfbc`), no store sorting (`6f8d088`), one shared library query (`08220cc`).
  - 2026-12-25 — At 3,000 items, launch went from 3.48 to 1.92 s and the freeze after tapping Favorite from 3.43 to 1.24 s. Passed: 466 iOS unit tests (27.2), 29 iOS UI tests (27.3) and 470 macOS unit tests, with only expected skips. Both schemes build. Full numbers in [CHANGELOG](CHANGELOG.md).
- [ ] 3. Geoff checks launch, favoriting and saving from Share on iPhone.
- [ ] 4. Code review, then merge `perf/win-hunt` to `main`.
- [ ] 5. Spotlight: re-index only changed items, as a separate step. Plan and test list are in Tucked Testing under Ideas.
- [ ] 6. Settle the open design choices with Geoff before building 7 to 9: where the quick filters appear, and how users reach the richer info sheet.
- [ ] 7. Quick-filter strip for All, Links, Images, Snippets and Favorites, particularly useful on iPhone.
- [ ] 8. Optional card-density setting for iPad and Mac: compact, comfortable or large.
- [ ] 9. Richer item-info sheet with a large preview, prominent actions, organization controls and item details.
