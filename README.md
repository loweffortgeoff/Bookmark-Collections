# Tucked

Tucked is a native, local-first bookmark manager for iPhone, iPad, and Mac. It captures links, text links, images, and screenshots from the iOS Share Sheet and macOS Share menus, captures selected text as snippets through Share or directly in Tucked, enriches links with webpage metadata, runs on-device text recognition on saved images so screenshot text is searchable in Tucked and Spotlight (with recognized text and detected web links shown in Get Info), organizes every item into zero or one collection plus an independent Favorite state, and mirrors the private library through SwiftData and CloudKit. Links, images, and text can be captured on both platforms, and images can also be added inside Tucked from Photos, Files, the clipboard, or by dropping them onto the library (Mac and iPad); Images/Links/Snippets sidebar filters, a Grid/List view toggle, a full-screen zoomable image viewer, and a Get Info panel on the bookmark context menu keep the mixed library browsable. A Forgotten sidebar destination surfaces never-opened items older than 30 days, and Surprise me opens a random item from the current visible set.

On Mac, **Save to Tucked** is a capture-first action: it saves immediately
with no collection and Favorite off, then dismisses. Collection and Favorite
can be changed later in Tucked. The iPhone and iPad Share Sheet keeps its
interactive Collection and Favorite controls.

The Xcode project, bundle identifier, and internal file/folder names still use `BookmarkCollections` (see Requirements and Architecture below) — that rename is a separate, not-yet-scheduled task.

The project has no third-party dependencies. Reads and writes use the local SwiftData store first; metadata and CloudKit never sit on the save path.

## Project status

See [change history](CHANGELOG.md) for versioned changes and [verification records](docs/superpowers/archive/cloudkit-device-matrix.md) for past checks. The October 24 acceptance package is retired, not passed.

## Requirements

- Xcode 26.6 or later with Swift 6
- iOS 18 or later
- macOS 15 or later
- An Apple Development team with access to:
  - App Group `group.com.loweffortapps.BookmarkCollections`
  - CloudKit container `iCloud.com.loweffortapps.BookmarkCollections`

For iOS and Mac distribution, the app (`com.loweffortapps.BookmarkCollections`) and Share (`.ShareExtension` suffix) share the App Group, SwiftData store and private CloudKit container. The embedded widget extension (`com.loweffortapps.BookmarkCollections.TuckedWidgets`) uses the App Group only. Keep CloudKit off the widget target.

## Build and test

Open `BookmarkCollections.xcodeproj` and configure signing for the app and both extensions. For shared-source changes, compile and link both schemes. The app embeds the widget extension. Share also compiles ten app sources — `TuckedIdentity`, `Bookmark`, `BookmarkCollection`, `ModelContainerFactory`, `BookmarkLimit`, `BookmarkRepository`, `ImageDownsampler`, `MetadataProvider`, `NormalizedURL` and `ShareStorageDiagnostics`. Verify signed iOS and macOS archives when packaging, including embedded extensions. Compiling for the deployment floor alone does not verify runtime behavior.

```bash
xcodebuild -project BookmarkCollections.xcodeproj -scheme BookmarkCollections -destination 'generic/platform=iOS Simulator' build
xcodebuild -project BookmarkCollections.xcodeproj -scheme BookmarkShareExtension -destination 'generic/platform=iOS Simulator' build

xcodebuild build \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -destination 'generic/platform=iOS'

xcodebuild test \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -configuration Debug -destination 'platform=macOS' \
  -only-testing:BookmarkCollectionsTests

xcodebuild test \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -configuration Debug -destination 'platform=macOS' \
  -only-testing:BookmarkCollectionsUITests
```

Keep verbose build logs and default DerivedData for ad hoc builds. End script-specific DerivedData folders in `.noindex` to avoid duplicate Spotlight results. On a MacBook missing development profiles, use `-allowProvisioningUpdates` for authorized macOS builds and tests.

Before Geoff tests, check the actual Xcode clone's branch and commit, including `~/Developer/Bookmark-Collections` when working elsewhere. Check installed copies and which build supplies extensions and intents. Never silently change another checkout or remove an installed app. Verify signed CloudKit entitlements on the actual artifact.

### Mac testing alongside the App Store app

Use **BookmarkCollections → My Mac → Debug** for local runs and tests. Leave `/Applications/Tucked.app` installed. For a persistent test copy, quit Tucked Testing and run `scripts/install-mac.sh`. It installs `~/Applications/Tucked Testing.app`. Quit that copy before running XCTest or switching builds. Use one testing copy at a time. Beta and Release retain the distribution identity, so use Archive for those configurations. Old builds from before this change can still claim the store identity. Rebuild from current source before launching them.

| Check | Mac Debug | App Store |
| --- | --- | --- |
| Bundle ID | `com.loweffortapps.BookmarkCollections.Testing` | `com.loweffortapps.BookmarkCollections` |
| Search link | `open 'com.loweffortapps.tucked.testing://route/v1/search'` | `open 'com.loweffortapps.tucked://route/v1/search'` |
| Share menu | Save to Tucked Testing | Save to Tucked |

- With both apps present, verify each link opens Search in its own app. Add widgets, controls and Shortcuts from **Tucked Testing**. Recreate old test actions under that name. Test Share with a disposable link and check the testing library.
- Debug uses `group.com.loweffortapps.BookmarkCollections.Testing` for its library, purchase flags and widget snapshot. A separate local library is expected. Never copy the store database into it. The extensions append `.ShareExtension` and `.TuckedWidgets` to the test bundle ID.
- The signed app and Share keep the existing CloudKit container for Development sync with development-signed iOS builds on the same iCloud account. Existing Development data can appear. Use TestFlight for Production sync.
- `scripts/install-mac.sh` uses a per-user lock, verifies bundle IDs, testing URL scheme, signatures, effective entitlements and embedded Development profiles on both the built and staged copies, and preserves the previous testing copy in a private `.noindex` transaction directory on the same volume so pre-launch failures roll back automatically (or leave an explicit recovery path if interrupted). `scripts/install-all-devices.sh` requires explicit `yes` confirmation (or `--confirm-ios-replace`), validates the signed iOS artifact before writing to the configured devices, still replaces the matching iOS app on those devices, and exits nonzero unless all three targets succeed. Run `scripts/tests/test-installers.sh` to exercise the installer failure-injection checks without touching real apps or devices.
- Use `Tucked Audit` for local StoreKit scenarios. Run `StorefrontAuditTests` serially with `-parallel-testing-enabled NO`. Confirm the verified transaction environment is Xcode. Stop if a Sandbox sign-in appears. The unit test host leaves the first StoreKit lookup to the test session. Ordinary Debug launches may have no product listing for the testing ID.

### Test runners

The macOS UI runner must remain code signed. After a clean build, disabling signing can cause XCTest to kill the runner before it bootstraps. If the macOS UI suite starts failing wholesale — element queries timing out even on known-good code — the runner's signature has gone stale; run `scripts/reset-ui-tests.sh` to clear DerivedData and rerun the suite from a clean rebuild.

Use a dedicated simulator with `platform=iOS Simulator,id=<UDID>`. Run unit and UI targets separately. Keep ordinary UI tests isolated from purchases. Storefront and paywall purchase audits require `Tucked Audit`. Screenshot seeding is opt-in. Investigate unexpected skips. Cancel any Sandbox sign-in, stop and rerun the audit without signing in. Use StoreKit's displayed price.

For Mac drag changes, manually drop a Finder image or Safari's site icon onto the library cards. Dragging the address bar can detach a tab. For intent changes, inspect `Tucked Testing.app/Contents/Resources/Metadata.appintents/extract.actionsdata` on Mac Debug or `Tucked.app/Metadata.appintents/extract.actionsdata` on iOS for availability annotations and exported shortcuts. Preserve legacy twins and their deprecation boundaries. Re-add stale test actions after signature changes.

### App Store screenshots

On Mac, keep using **Tucked** for your library and **Tucked Testing** for development, including Share, widgets and Shortcuts. For pictures, run `scripts/screenshots.sh setup mac` from the checkout. It builds and opens **Tucked Screenshots** under `build/Screenshots.noindex/mac/`. Leave it there. There is no third installer, target, provisioning setup or update routine. The library window still says **Tucked**. Check the app menu for **Tucked Screenshots** before changing anything.

Quit with Command-Q when done. Closing the window can leave the app running in the menu bar. Each new process gets the original 32 items. Its own view preferences can persist. Repeating setup replaces only that running screenshot copy. Never reopen a seeded **Tucked Testing** app from the old screenshot build folder.

The Mac scratch build uses `com.loweffortapps.BookmarkCollections.Screenshots` and `com.loweffortapps.tucked.screenshots://route/v1/search`. It has no shared group, CloudKit, push, Share, widgets or exported Shortcuts. The launcher checks the signature, sandbox permissions, identity, scheme and resources before opening and verifies the process path and PID on reopen. If verification fails, check the generated product and build log before retrying.

`scripts/screenshots.sh setup [iphone|ipad|duo|mac|all]` builds a seeded copy of the app and opens it on a dedicated "Tucked Shots" simulator, or on this Mac. Go to a screen by hand, then run `scripts/screenshots.sh shot [iphone|ipad|duo] <name>`. The platform defaults to iPhone. Shots are saved in `~/Documents/Dev Workstation/App Images/ASC Screenshots/Tucked/Captures/1.5.0/` and never replace an earlier one. On Mac, take the picture yourself with Shift-Command-4, Space, Option-click.

- Run `setup` again to rebuild from current sources and reset the library. Dark mode is the default. Use `APPEARANCE=light` for light and `SCREENSHOT_OUT_DIR` for another folder.
- `scripts/screenshots/prepare.py` patches a copy in `build/Screenshots.noindex/`, never the checkout. The copy has no CloudKit and no item limit. The Mac library stays in memory. If a patched line changes in the app, the script stops and names it.
- The seed is `Capture.json` (32 items) and `Previews.plist` (link previews) in `~/Documents/Dev Workstation/App Images/ASC Screenshots/Tucked/Seed/1.5.0/Capture/`. Keep those names. After changing the seed, update the count checks in `scripts/screenshots/Fixture.swift`.

## Library contract

Use one `Bookmark` model. Keep each item's UUID, optional single collection and independent Favorite. Save through the repositories locally before reporting success. Keep CloudKit changes additive with compatible defaults and optional relationships.

- **Links** use HTTP(S) identity via `NormalizedURL`. Saving a match updates or restores it. Website previews and favicons are regenerable.
- **Images** own their downsampled, externally stored `previewImageData`. Only the app runs `ImageTextScanner`. Perform recognition off the main actor without advancing `modifiedAt`. Synced `recognizedText` is nil before scanning and empty after a scan with no readable text. Keep results searchable in the library, intents and Spotlight.
- **Snippets** use `.text` and nonblank `snippetBody`. An optional valid source URL is metadata. Both images and snippets have empty normalized URL identity and independent UUIDs.

Soft-delete immediately with `deletedAt`, retain the 30-day purge policy and confirm destructive collection removal and permanent deletion.

Tucked for Life is a universal non-consumable (`com.loweffortapps.BookmarkCollections.tuckedforlife`). When the paywall is enabled and the store has confirmed product availability, free users can have ten active items across all kinds. Deletion frees a slot. Preserve existing items, free reading and export, and verified ownership even when the catalog is unavailable. Share reads `PurchaseAccess` and `PaywallConfiguration` through shared state and never queries StoreKit.

Quick Tuck and My Tucks accompany five controls — Add Link, Add Photos, Add Screenshots, New Snippet and Search Tucked. Keep separate static Photos and Screenshots pickers with user-selected assets only. Never scan the PhotoKit library. Preserve per-kind limits, collection selection and the image import and OCR pipeline.

## Architecture

- `BookmarkCollections/Data`: CloudKit-compatible SwiftData models and shared container setup.
- `BookmarkCollections/Domain`: URL normalization, repository mutations, metadata, import/export, sync health, and shared image downsampling (`ImageDownsampler`, used by both the app and the share extension).
- `BookmarkCollections/Features`: adaptive SwiftUI library, editors, Settings, and Recently Deleted.
- `BookmarkCollections/Commands`: focused macOS menu commands and shortcuts.
- `BookmarkCollections/Intents`: App Intents (12 actions, bookmark and collection entities, result snippets), the 8 App Shortcuts phrases, and Spotlight indexing. Every intent is a thin wrapper over `IntentLibrary`, and all of them share one container (`LibraryStore.shared`). Keep library actions in the app. Preserve public identities and platform availability guards.
- `BookmarkShareExtension`: immediate Share validation and durable App Group
  save, using Quick Save on macOS and an interactive confirmation form on iOS.
- `BookmarkCollections/Widgets` and `TuckedWidgets/` share `MyTucksCache`, `OpenTuckedIntent`, `RouteTrace` and `TuckedRoute` with `TuckedWidgetsExtension`. Refresh the bounded local snapshot atomically. Strip private titles and thumbnails when previews are off. Widgets never access SwiftData or supply backups. Keep controls authenticated and out of Shortcuts discovery. Pass only allowlisted actions or stable IDs, resolve against the live library and discard blocked requests without replay. Never save on route arrival.
- `BookmarkCollectionsTests` and `BookmarkCollectionsUITests`: domain, persistence, accessibility, and cross-platform UI coverage.

On activation, the app reconciles independently created links with the same nonempty normalized URL. The earliest-created record remains canonical, Favorite is preserved if either record is favorited, and the most recently modified title and collection win.

## Import and export

Settings supports:

- UTF-8 text import with one URL per line.
- Versioned JSON backup and restore, preserving UUIDs, titles, collection icons and order, Favorites, lifecycle dates, snippets, OCR and stored image bytes including Recently Deleted images. Write v2, accept v1 and clearly reject unsupported newer versions.
- Netscape-compatible HTML export for browser portability (links only).

Link preview and favicon binaries are deliberately omitted from JSON backups and are fetched again after restore. Image bookmarks are the exception: their stored image bytes are backed up.

Preflight the cap and report partial imports. Follow repository identity rules. On a UUID collision across kinds, keep the existing item and report the conflict. Otherwise prefer the newer record. Never resample stored bytes or erase existing OCR with an unscanned backup.

Update older devices before syncing or restoring snippets. Builds that interpret unknown kinds as links and lack the empty-identity safeguard can collapse unrelated snippets on activation. Current `reconcileDuplicates` requires both `.link` and a nonempty normalized URL.

## Release verification

After a Mac archive, check `pluginkit -mAv | grep BookmarkCollections`. Xcode can register a distribution extension from an archive or a temporary build path. On a Mac with the App Store copy installed, both production extension paths should start with `/Applications/Tucked.app/Contents/PlugIns/`. If they point into the archive, run `pluginkit -a /Applications/Tucked.app/Contents/PlugIns/*.appex` and check again. Leave any separate `.Testing` entries alone.

Scope checks to changed schema, entitlements, sync behavior, signing or explicitly agreed device cases. Before submitting a schema change, confirm Production deployment and relevant distribution and real-device sync evidence. Simulator results, Development signing and earlier releases cannot establish Production readiness. The [archived matrix](docs/superpowers/archive/cloudkit-device-matrix.md) records history. The v1.3 Production deployment and TestFlight sync were confirmed December 12, 2026. Version 1.4 added no schema changes. Unrelated work requires no repeat matrix or new-account pass.

## Data and privacy

The full library remains available locally. CloudKit uses the user’s private database; the app includes no analytics, telemetry, custom account, or third-party sync service. Settings reports iCloud account availability and the last push and pull that Tucked observed on this device. It does not claim that every device has finished syncing. Settings can also run an opt-in "Check for Broken Links" sweep; its results stay in the review sheet and are never saved.

See [DECISIONS.md](DECISIONS.md) for the design rationale and [CHANGELOG.md](CHANGELOG.md) for release contents.
