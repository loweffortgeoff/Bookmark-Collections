# Tucked

Tucked is a native, local-first bookmark manager for iPhone, iPad, and Mac. It captures links, text links, images, and screenshots from the iOS Share Sheet and macOS Share menus, captures selected text as snippets through Share or directly in Tucked, enriches links with webpage metadata, runs on-device text recognition on saved images so screenshot text is searchable in Tucked and Spotlight (with recognized text and detected web links shown in Get Info), organizes every item into zero or one collection plus an independent Favorite state, and mirrors the private library through SwiftData and CloudKit. Links, images, and text can be captured on both platforms, and images can also be added inside Tucked from Photos, Files, the clipboard, or by dropping them onto the library (Mac and iPad); Images/Links/Snippets sidebar filters, a Grid/List view toggle, a full-screen zoomable image viewer, and a Get Info panel on the bookmark context menu keep the mixed library browsable. A Forgotten sidebar destination surfaces never-opened items older than 30 days, and Surprise me opens a random item from the current visible set.

On Mac, **Save to Tucked** is a capture-first action: it saves immediately
with no collection and Favorite off, then dismisses. Collection and Favorite
can be changed later in Tucked. The iPhone and iPad Share Sheet keeps its
interactive Collection and Favorite controls.

The Xcode project, bundle identifier, and internal file/folder names still use `BookmarkCollections` (see Requirements and Architecture below) — that rename is a separate, not-yet-scheduled task.

The project has no third-party dependencies. Reads and writes use the local SwiftData store first; metadata and CloudKit never sit on the save path.

## Project status

1.1.3 (18) is live on iOS (2026-11-27) and macOS (2026-11-28), following 1.1.2 (17) live on 2026-11-20 (tagged `v1.1.2-build17` at `f707290`), 1.1.1 (16) on 2026-11-11, and 1.1.0 (15) on 2026-11-07. v1.2.0 (19) (Siri, Shortcuts & Spotlight) is Ready for Sale on iOS and macOS (per Geoff, 2026-12-05, from ASC). v1.3.0 (20) is merged to `main` (`3b4ff07`), uploaded and `VALID` on iOS and macOS (2026-12-11, not yet attached or submitted; CloudKit Production schema deploy pending). See the active queue in [TODO](TODO.md#next) and [verification records](docs/superpowers/archive/cloudkit-device-matrix.md). The October 24 acceptance package is retired, not passed.

## Requirements

- Xcode 26.6 or later with Swift 6
- iOS 18 or later
- macOS 15 or later
- An Apple Development team with access to:
  - App Group `group.com.loweffortapps.BookmarkCollections`
  - CloudKit container `iCloud.com.loweffortapps.BookmarkCollections`

The app bundle identifier is `com.loweffortapps.BookmarkCollections`; the extension is `com.loweffortapps.BookmarkCollections.ShareExtension`. Both targets must use the same App Group and CloudKit container.

## Build and test

Open `BookmarkCollections.xcodeproj`, select a development team for both app targets, and build the `BookmarkCollections` scheme.

```bash
xcodebuild build \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -destination 'generic/platform=iOS'

xcodebuild test \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -destination 'platform=macOS' \
  -only-testing:BookmarkCollectionsTests

xcodebuild test \
  -project BookmarkCollections.xcodeproj \
  -scheme BookmarkCollections \
  -destination 'platform=macOS' \
  -only-testing:BookmarkCollectionsUITests
```

To install the Mac app rather than just build it, run `scripts/install-mac.sh`.
It installs to `/Applications/Tucked.app` and launches from there, so the app
survives a rebuild and appears in Spotlight. Building alone leaves the only copy
in `build/DerivedData`, where the next build or test run replaces it. Defaults to
`Debug` (Development CloudKit environment, matching the device installs); set
`CONFIGURATION=Release` once the Production schema is deployed.
`scripts/install-all-devices.sh` calls this script for its Mac step.

The Mac needs a local install to be the copy macOS launches. `/Applications/Tucked.app` is the App Store 1.1.0 (15) build and is root-owned, so `scripts/install-mac.sh` cannot replace it; remove it first with `sudo rm -rf /Applications/Tucked.app`. `~/Applications/Tucked.app` is an older 1.0.2 (13) install. Running a new app from Xcode alone does not prove the host uses its extension.

The macOS UI runner must remain code signed. After a clean build, disabling signing can cause XCTest to kill the runner before it bootstraps. If the macOS UI suite starts failing wholesale — element queries timing out even on known-good code — the runner's signature has gone stale; run `scripts/reset-ui-tests.sh` to clear DerivedData and rerun the suite from a clean rebuild.

For iOS simulator tests, replace the destination with an installed simulator, such as `platform=iOS Simulator,name=iPhone 17 Pro`, and run the unit and UI targets separately with `-only-testing` for deterministic CI results.

## Architecture

- `BookmarkCollections/Data`: CloudKit-compatible SwiftData models and shared container setup.
- `BookmarkCollections/Domain`: URL normalization, repository mutations, metadata, import/export, sync health, and shared image downsampling (`ImageDownsampler`, used by both the app and the share extension).
- `BookmarkCollections/Features`: adaptive SwiftUI library, editors, Settings, and Recently Deleted.
- `BookmarkCollections/Commands`: focused macOS menu commands and shortcuts.
- `BookmarkCollections/Intents`: App Intents (12 actions, bookmark and collection entities, result snippets), the 8 App Shortcuts phrases, and Spotlight indexing. Every intent is a thin wrapper over `IntentLibrary`, and all of them share one container (`LibraryStore.shared`). Main app target only, not the Share Extension.
- `BookmarkShareExtension`: immediate Share validation and durable App Group
  save, using Quick Save on macOS and an interactive confirmation form on iOS.
- `BookmarkCollectionsTests` and `BookmarkCollectionsUITests`: domain, persistence, accessibility, and cross-platform UI coverage.

On activation, the app reconciles independently created records for the same normalized URL. The earliest-created record remains canonical, Favorite is preserved if either record is favorited, and the most recently modified title and collection win.

## Import and export

Settings supports:

- UTF-8 text import with one URL per line.
- Versioned JSON backup and restore, preserving UUIDs, titles, collections/order, favorites, dates, text snippets, and image bookmarks with their image bytes (backup version 2; version 1 files still import).
- Netscape-compatible HTML export for browser portability (links only).

Link preview and favicon binaries are deliberately omitted from JSON backups and are fetched again after restore. Image bookmarks are the exception: their stored image bytes are backed up.

Update every device to a build that knows the `text` kind before any snippet
reaches the library. Snippets arrive by two routes: you create them in Tucked,
or you restore them from a backup. An older build reads an unknown kind as a
link. Its reconciliation runs on activation, treats every synced snippet as a
duplicate of every other one, and deletes all but the oldest.

## Data and privacy

The full library remains available locally. CloudKit uses the user’s private database; the app includes no analytics, telemetry, custom account, or third-party sync service. Settings reports iCloud account availability and the last push and pull that Tucked observed on this device. It does not claim that every device has finished syncing. Settings can also run an opt-in "Check for Broken Links" sweep; its results stay in the review sheet and are never saved.

See [DECISIONS.md](DECISIONS.md) for the design rationale and [CHANGELOG.md](CHANGELOG.md) for release contents.
