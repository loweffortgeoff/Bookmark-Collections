# CLAUDE.md — BookmarkCollections

Project notes for BookmarkCollections. General guidelines live in `../CLAUDE.md`.

## Product boundaries

Follow the shared [library contract](README.md#library-contract), [architecture](README.md#architecture) and [backup rules](README.md#import-and-export). Keep Swift 6, iOS/iPadOS 18+, macOS 15+, existing identifiers and system frameworks. Ask Geoff before adding kinds, dependencies, tags, multiple collections per item, webpage archives, browser extensions, collaboration, accounts, services, analytics, alternate sync or new monetization.

- Save locally first through the repositories. Keep Mac Quick Save immediate, preserving existing organization on matches. Keep iOS Share interactive. Reconcile only links with nonempty normalized identity. Preserve independent image and snippet UUIDs, app-only OCR and JSON v2 image payloads. Import v1 and export links only to HTML.
- Keep Tucked for Life's ten-active-item limit across kinds conditional on product availability. Share reads shared access state. Widgets use a bounded App Group snapshot without CloudKit. Keep authenticated controls, Quick Tuck, My Tucks and separate Photos and Screenshots pickers.
- Preserve native Grid/List, compiled accent, native sidebar selection, visual-only hover, keyboard and accessibility support. Check compact and wide layouts. Keep the grid's explicit card widths and do not bring back the old `.id()` rebuild. Verify any replacement with live iPad resizing.

## Kept branches

- **`promo/whats-new-card` is permanent and local only.** It holds the DEBUG-only
  What's New card for promo screenshots (`whats-new-promo-shot` skill). Never
  merge it into `main`, push it, or propose it for deletion in branch cleanup
  sweeps. Its unique commits are intentional. Update it in place for each
  release; do not create per-version promo branches.

# Development Commands

## Build Verification

For shared-source changes verify both schemes — `BookmarkCollections` (app) and `BookmarkShareExtension`
(share extension). Nine app files compile into the extension target:

- `Data/Bookmark.swift`, `Data/BookmarkCollection.swift`, `Data/ModelContainerFactory.swift`
- `Domain/BookmarkLimit.swift`, `Domain/BookmarkRepository.swift`, `Domain/ImageDownsampler.swift`,
  `Domain/MetadataProvider.swift`, `Domain/NormalizedURL.swift`,
  `Domain/ShareStorageDiagnostics.swift`

So an app-only build passes while the share extension is broken. Verify both for shared changes. This is the whole save path — the extension writes bookmarks through the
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

Follow Machines in `~/.claude/CLAUDE.md`. Use a dedicated compatible simulator by UDID and leave other sessions alone. For documentation alone, inspect the diff and run `git diff --check`. For implementation, run relevant automated suites and inspect affected UI with screenshots. Keep the native Mac UI runner signed. Check signed archives for both platforms when packaging.

- **MacBook provisioning.** If local Mac development profiles are missing, add `-allowProvisioningUpdates` for authorized macOS builds and tests. Simulator builds do not need it.
- **Fresh simulator: the first StoreKit audit run shows a Sandbox sign-in.** On
  a newly created or erased simulator, the first `Tucked Audit` run raises
  "Sign in to Apple Account" and the purchase tests hang. Press Cancel (never
  sign in), stop the run, and rerun; the warmed simulator then passes
  `StorefrontAuditTests` with no dialog (2026-11-26). The same dialog can
  appear on macOS with Geoff's account pre-filled — cancel it.
- **Expected skips.** `StorefrontAuditTests` and `PaywallFlowAuditTests.testPurchaseClearsRestoreErrorAndUnlocksRunningApp` require `Tucked Audit`. Screenshot seed tests are opt-in. Investigate other skips.
- **Before manual testing**, confirm the branch and commit in Geoff's actual Xcode clone, including `~/Developer/Bookmark-Collections` if working elsewhere. Never silently switch or update another checkout. Check Finder image drops manually as well as Safari links.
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
- **Mac registration.** Multiple copies with the same bundle ID can expose stale actions. Verify which copy supplies the intents before diagnosing a routing failure. Leave installed apps in place unless Geoff explicitly approves replacement.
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

Follow [Cycle and release records](AGENTS.md#cycle-and-release-records). Draft root `CYCLE.md` only for an agreed cycle, tick verified work immediately and retire it at close. Keep historical decisions and changelogs intact. The release pass owns listing and release notes. Include only customer-visible changes supported by the changelog and diff.

Geoff owns hardware acceptance. A release-ready statement or packaging request counts as sign-off except for explicit outstanding checks. Record agent tests separately. Apply [release verification](README.md#release-verification) to affected schema, entitlements, sync, signing or agreed device cases. Treat the archived matrix as history.
