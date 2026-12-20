# CLAUDE.md — BookmarkCollections

Project notes for BookmarkCollections. General guidelines live in `../CLAUDE.md`.

# Development Commands

## Build Verification

Both schemes must build — `BookmarkCollections` (app) and `BookmarkShareExtension`
(share extension). Nine app files compile into the extension target:

- `Data/Bookmark.swift`, `Data/BookmarkCollection.swift`, `Data/ModelContainerFactory.swift`
- `Domain/BookmarkLimit.swift`, `Domain/BookmarkRepository.swift`, `Domain/ImageDownsampler.swift`,
  `Domain/MetadataProvider.swift`, `Domain/NormalizedURL.swift`,
  `Domain/ShareStorageDiagnostics.swift`

So an app-only build passes while the share extension is broken. Always verify
both. This is the whole save path — the extension writes bookmarks through the
same repository and SwiftData container as the app, so a model or repository
change breaks sharing from Safari without touching an extension file.

The widget extension (`TuckedWidgetsExtension`, v1.4.0) also compiles four app
files: `Widgets/MyTucksCache.swift`, `Widgets/OpenTuckedIntent.swift`,
`Widgets/RouteTrace.swift` and `Widgets/TuckedRoute.swift`. The app scheme
embeds the extension, so the app build covers it.

Use `-destination 'generic/platform=iOS Simulator'` — no simulator boot, faster,
and still catches compile and link errors for both targets.

```
xcodebuild -project BookmarkCollections.xcodeproj -scheme "BookmarkCollections" -destination 'generic/platform=iOS Simulator' build
xcodebuild -project BookmarkCollections.xcodeproj -scheme "BookmarkShareExtension" -destination 'generic/platform=iOS Simulator' build
```

Do not pass `-derivedDataPath` for ad hoc builds — keep the default
DerivedData. If a script needs its own folder, end the folder name in
`.noindex` (for example `build/MyTask.noindex`). Spotlight indexes every
`Tucked.app` under `build/`, so per-task folders fill a "Tucked" search with
duplicate apps (cleaned up 2026-11-18: 19 copies).

Leave the output verbose — don't add `-quiet`. Error parsing (build-runner's
included) tails the log for the first `error:`, and `-quiet` strips the context
that makes the first error findable.

## Testing Notes

- **MacBook: add `-allowProvisioningUpdates` to macOS builds and tests.** The
  MacBook has no local Mac development profiles, so `-destination
  'platform=macOS'` fails with "No profiles for
  'com.loweffortapps.BookmarkCollections' were found" without it (confirmed
  2026-11-26). iOS Simulator builds don't need it.
- **Fresh simulator: the first StoreKit audit run shows a Sandbox sign-in.** On
  a newly created or erased simulator, the first `Tucked Audit` run raises
  "Sign in to Apple Account" and the purchase tests hang. Press Cancel (never
  sign in), stop the run, and rerun; the warmed simulator then passes
  `StorefrontAuditTests` with no dialog (2026-11-26). The same dialog can
  appear on macOS with Geoff's account pre-filled — cancel it.
- **Expected skips.** Unit suites (`BookmarkCollectionsTests`) skip 16 tests:
  15 `StorefrontAuditTests` (they run only under `Tucked Audit`) and
  `ScreenshotSeedTests`. UI suites skip 1:
  `PaywallFlowAuditTests.testPurchaseClearsRestoreErrorAndUnlocksRunningApp`
  (also `Tucked Audit` only). Any other skip is new — find out why.
- **Geoff's Xcode builds a second clone: `~/Developer/Bookmark-Collections`.**
  Before he does a manual check, make sure that clone is on the branch and
  commit under test (`git -C ~/Developer/Bookmark-Collections log -1`). On
  2026-12-11 it was several commits behind, so the first checks ran a build
  without the feature. To update it from the working checkout without the
  network: `git -C ~/Developer/Bookmark-Collections pull --ff-only
  <working checkout> <branch>`.
- **Mac drag checks.** Drag the site icon at the left end of Safari's
  address field, not the address bar: dragging the address bar tears off the
  tab into a new window. Drop on the library's card area. Sidebar collection
  rows do not accept drops (2026-12-11).
- **MacBook: the UI test runner has the Accessibility permission** (granted
  2026-12-11). So raw `CGEvent` mouse events posted from a UI test work there,
  for example a drag from Finder into Tucked. XCUITest's own
  `press(forDuration:thenDragTo:)` does not move the pointer out of the
  source app. Not set up on the Mac mini.
- **Read logs with `/usr/bin/log`.** zsh has a `log` builtin, so a bare
  `log show` fails with "too many arguments".

## App Intents Testing (v1.2.0)

- **After a new build, re-add Tucked actions in Shortcuts.** A saved action
  keeps the definition from the build it was added under. After an intent's
  signature changes it can fail (for example "perform() returned types not
  declared in method signature") until you remove the action and add it again
  (2026-11-29).
- **Mac: an App Store copy in `/Applications` hides the dev build's intents.**
  Same bundle ID, no App Intents, so Shortcuts reports "action could not be
  found". Remove the App Store copy (Geoff's call) and install the dev build
  with `scripts/install-mac.sh`.
- **Simulator: test intents against a seeded library.** Launch Tucked with
  `-ui-testing` and leave it running. Intents then run inside that process
  and see its in-memory seed (an image, a snippet, and the "Reading"
  collection). A relaunch reseeds with new link ids, so re-pick bookmark
  parameters after it.
- **Check intent availability in the build metadata.** Read
  `Tucked.app/Metadata.appintents/extract.actionsdata` (JSON) in DerivedData.
  Each action's `availabilityAnnotations` shows `introducedVersion` and
  `deprecatedVersion`, and `autoShortcuts` lists the App Shortcuts that were
  exported. Shortcuts hides an intent marked `@available(iOS, deprecated:)`
  on that OS and later (confirmed on iOS 27.2, 2026-11-30). This is how the
  `…LegacyIntent` twins stay out of the action list on iOS 26+.
- **`appShortcuts` limits (Apple).** `AppShortcutsBuilder` accepts only
  `if #available` with no `else`, and rejects `#unavailable`. The
  10-shortcut limit counts every branch, so a build fails with "Found 14 App
  Shortcuts, but each app may have at most 10". The metadata extractor also
  ignores a `do { }` block: shortcuts inside one are not exported. So a
  phrase cannot point at different intent types per OS (2026-11-30).

## Cycle documentation

Follow “Cycle and release records” in `Agents.md`. Root `CYCLE.md` is optional. Draft it at kickoff, tick verified work immediately and retire it at close. Release notes describe customer changes from the changelog and code. Never use them to track store status.
