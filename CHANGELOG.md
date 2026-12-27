# Changelog

All notable project changes are recorded here. Dated entries retain their historical context.

## Release history

### 1.5.0 — 2026-12-27 (iOS and macOS, build 22)

Browsing and detail: quick filters, Grid density, richer Get Info, a refreshed Quick Tuck widget, and faster large libraries with incremental Spotlight updates. No schema change. Marketing version set to 1.5.0 and build to 22 in the release pass.

#### Changed (2026-12-26, Quick Tuck)

- Quick Tuck uses larger icons and softly colored tiles. A filled photo and a phone in a frame distinguish Photos from Screenshots, even in a single tint.
- The medium widget has larger capture labels and a quieter, centered Search button.

#### Changed (2026-12-26, Get Info)

- Get Info separates GitHub repository names from their descriptions when the name matches the URL. Long titles use smaller type.
- Use the Info button in Grid or List to inspect a saved item without leaving your results.
- Get Info now shows a preview for each kind of save. Open a link, view an image, or expand and copy a snippet. See when you last opened an item, if available.

#### Changed (2026-12-26, browsing)

- In All Items, filter links, images, snippets or favorites while the sidebar is hidden. Clear the filter to see the full search again.
- Choose Compact, Comfortable or Large from the Sort menu in Grid on iPad and Mac.
- Links without artwork and saved snippets have new backgrounds in Grid and List.

#### Changed (2026-12-26, Spotlight)

- Tucked updates changed saves in Spotlight without resubmitting every unchanged item and thumbnail.

#### Changed (2026-12-25, performance)

- Large libraries open faster and respond sooner after changes such as tapping Favorite. Saving with the free limit on is much faster, as is the cleanup that runs when Tucked becomes active.
- Whole-library item queries no longer sort in the store, the free limit counts items without loading them, title repair and purge fetch less, and the library and sidebar share one query. No schema change.
- Measured (2026-12-25, Mac mini, Release, iPhone 18 Pro simulator, iOS 27.3, synthetic libraries):

  | Measure | 500 items | 3,000 items |
  | --- | --- | --- |
  | Launch | 1.74 to 1.44 s | 3.48 to 1.92 s |
  | Main-thread hangs after tapping Favorite | 0.26 s to none reported | 3.43 to 1.24 s |
  | One save with the free limit on | not listed | 170 to 1.2 ms |
  | Title repair | not listed | 154 to 1.2 ms |
  | Purge | not listed | 154 to 5.9 ms |

- Peak launch memory is unchanged at about 800 MB at 3,000 items.
- Tests (2026-12-25): iOS 27.2 iPhone 18 Pro 466 unit (16 expected skips); iOS 27.3 iPhone 18 Pro 29 UI (1 expected skip); macOS 470 unit (16 expected skips). Both schemes build.

### 1.4.0 — 2026-12-20 (iOS and macOS, build 21)

Widgets Everywhere: Quick Tuck and My Tucks widgets, five controls, and Add Screenshots. Merged into `main` from `codex/v1.4-my-tucks` (includes `feature/v1.4-routing-spike`, `-add-screenshots`, `-controls` and `-quick-tuck`). No schema change. Marketing version set to 1.4.0 and build to 21 in the release pass.

#### Delivery

- Pre-merge (2026-12-20, Mac mini, macOS 27.3, Xcode 27.3, at `e01262c`): code review found no blockers. Full suites pass: `BookmarkCollections` iOS (iPhone 18 Pro, 27.3) 462 unit (16 expected skips) and 29 UI (1 expected skip); `Tucked Audit` iOS 462 unit (1 expected skip) and 29 UI; macOS 466 unit (16 expected skips) and 29 UI (1 expected skip). The macOS UI runner first needed Automation Mode enabled on the mini.
- Delivery (2026-12-20, same machine): archived `Tucked Release` for iOS and macOS. App, Share Extension and Widgets Extension read 1.4.0 (21) with team `2R5TZD4XAH` and valid signatures. Both uploads succeeded. App Store Connect lists iOS build 21 (`minOsVersion: 18.0`, `403c832a-8050-467c-acf8-16eadc0fa76b`) and macOS build 21 (`minOsVersion: 15.0`, `cae8ab92-f999-4c80-a7bf-2884b3d32265`), both processed as `VALID`.
- ASC copy (2026-12-20): iOS 1.4.0 `en-US` Promotional Text, What's New, Description and Keywords saved and read back. macOS 1.4.0 copy is recorded in `ASC_LISTING.md` for Geoff to paste.

#### Fixed (2026-12-18, Chapter 6)

- Search from a widget or control accepts typing in wide iPad layouts, including at the largest text size.
- Opening a widget or control during a Settings import or export keeps the file panel or import summary in place. Tap again after dismissing it to start a new action.

#### Added (2026-12-18, Chapter 5: My Tucks)

- Fixed a Mac crash after opening a web link from My Tucks.

- My Tucks shows one, three or six saved items from Recently Added, Favorites, a collection or Forgotten. Each widget has its own Show Previews setting, off by default. Tap an item to open it against the current library.
- The app refreshes a local widget snapshot after saves, sync imports and activation. Shares made while Tucked is closed and newly eligible Forgotten items may appear after the next activation and WidgetKit refresh.

#### Added (2026-12-18, Chapter 4: Quick Tuck)

- Added: Quick Tuck Home Screen and Mac desktop/Notification Center widget (`QuickTuckWidget`, replacing the Chapter 1 `RouteProbeWidget`). Small shows a 2×2 grid of Add Link, Add Photos, Add Screenshots, and New Snippet; Medium adds Search and displays all five localized labels. Shares action definitions (`TuckedControlTarget`) and custom-scheme URL routes with controls, plus an explicit `openLibrary` (`com.loweffortapps.tucked://route/v1/open`) background-tap route that brings or reopens Tucked without disturbing open sheets. Branch `feature/v1.4-quick-tuck`.

#### Added (2026-12-17, Chapter 3 controls)

- Control Center now offers Add Link, Add Photos, Add Screenshots and New Snippet alongside Search Tucked. Each control opens its editor, picker or search field and requires device authentication when locked.

#### Added (2026-12-17, Chapter 2: Add Screenshots)

- Added: Add Screenshots… beside Add Photos… in the Add menu and the Mac File menu. Uses separate static PhotosUI pickers (`.images` and `.screenshots`) with multi-selection and captured target collections (`ImagePickerPresentation`), importing through the existing image path (limits, partial failures, OCR). Branch `feature/v1.4-add-screenshots`.
- Verified (2026-12-17): macOS unit suite 455 passed (16 expected skips, 0 failures), iOS Simulator focused unit tests 29/29 (`ScreenshotPickerTests`, `ImageImportTests`, `WidgetRouteTests`, `QuickActionRoutingTests`), `testAddMenuOffersPhotosFilesAndClipboard` passed on macOS and iOS Simulator, signed iOS and native macOS Debug builds pass. Geoff verified the full plan 2.4 pass on iPhone 17 Pro (iOS 27.4) and Mac (alternating pickers, cancel, collection target, reselection, multi-import, OCR search + Get Info, Mac File/Add menus and Files import outside Photos).

### 1.3.0 — 2026-12-11 (iOS and macOS, build 20)

Visual tuck, image capture, list view, image backups, and visual polish. Merged into `main` at `3b4ff07`. Adds two optional persisted fields (`BookmarkCollection.symbolName: String? = nil` and `Bookmark.recognizedText: String? = nil`), so v1.3.0 requires one additive CloudKit Production schema deploy before release. Marketing version set to 1.3.0 at `9e3c35e`; build set to 20 in the release pass.

#### Delivery

- Delivery (2026-12-11, Mac mini, macOS 27.3, Xcode 27.2): archived `Tucked Release` for iOS and macOS. App and Share Extension read 1.3.0 (20) with team `2R5TZD4XAH` and valid signatures. Both uploads succeeded. App Store Connect lists iOS build 20 (`minOsVersion: 18.0`, `b6a4d068-8ab6-4da7-9bf2-8cf9dd66703a`) and macOS build 20 (`minOsVersion: 15.0`, `cd3233b1-feec-4d12-b19d-6602615f1d67`) under 1.3.0, both processed as `VALID`. Geoff confirmed the production schema deployment and TestFlight sync check on 2026-12-12.
- ASC copy (2026-12-11): iOS 1.3.0 `en-US` Promotional Text, What's New, and Description saved and read back; Keywords already matched. macOS 1.3.0 copy is recorded in `ASC_LISTING.md`.

#### Changed (2026-12-11, Chapter 6: iPad pass and merge prep)

- Changed: `MARKETING_VERSION` is 1.3.0 in all six build configurations. The build number stays for the release pass.
- Fixed: on iOS, VoiceOver read the Get Info star button as "Favorite, Favorite". `LabeledContent` in an iOS `Form` merged the row label into the button. The row is now an `HStack` with the label hidden from accessibility. The full iOS suite caught it (`testInfoSheetMovesCollectionViaChipsAndTogglesFavoriteStar`).
- Fixed: the OCR backfill saved once per image, and each save started a full Spotlight reindex. `SpotlightSync` now pauses during the scan and reindexes once at the end (`7df0c4b`).
- Fixed: picking image files reads one file at a time and stops reading at the free limit, instead of loading every file first.
- Fixed: a slow Photos import that reaches the free limit no longer replaces an open sheet (and its draft) with the paywall.
- Fixed: the Settings UI test scrolls to the sync rows on iPad (test only).
- Verified: proctored iPad pass on iPad mini, iPadOS 27.2.1, outcome A2 (iPadOS behavior). See TODO and DECISIONS.
- Verified (2026-12-11, Mac mini, Xcode 27.2; iPhone 18 Pro on iOS 27.2, at `c672950`): full suites pass — `BookmarkCollections` iOS 463 tests (0 failures, 17 expected skips), macOS 469 tests (0 failures, 17 expected skips), `Tucked Audit` iOS 463 tests (0 failures, 1 expected skip).

#### Changed (2026-12-11, Chapter 5: image backup)

- Added: JSON backup version 2 (`BackupDocument.currentVersion = 2`) with an `images` array: stored bytes as base64, title, `recognizedText`, favorite, collection and dates. Recently Deleted images are included. Version 1 files import unchanged. Older Tucked builds refuse a version 2 file with their "unsupported version" error.
- Added: image import follows the link and snippet rules. An equal-ID kind conflict keeps the existing item and reports it. A newer library record wins. Empty image data is skipped. Bytes are not downsampled again. Re-importing a backup made before a scan keeps the scanned text.
- Changed: the free-limit preflight counts images.
- Changed: export reads image bytes off the main actor. Settings disables both export buttons while an export is being prepared.
- Changed: the unsupported-version error reads "This backup was made by a newer version of Tucked. Update Tucked, then import it again."
- Changed: Settings footer reads "HTML exports links for other browsers. JSON backs up links, snippets, and images."
- Fixed: Chapter 5 review findings (`a5308cc`): guard against a double export, and keep scanned text on re-import.
- Verified (Mac mini, Xcode 27.2): 89 focused unit tests pass on iPhone 18 Pro (iOS 27.2) (`ImportExportTests`, `JSONImportKindCollisionTests`, `PaywallImportAuditTests`, `JSONImportNewerRecordTests`, `PaywallGateAuditTests`, `CollectionRepositoryTests`); `PreparedJSONFixtureTests` and `ImportExportTests` pass on macOS (30); both schemes build. Simulator check with `-ui-testing`: the export is version 2 with the seeded image; after that image was permanently deleted, importing the file brought it back.
- Known limits: the whole export is held in memory, so a very large image library could use a lot of memory. A hand-edited file with non-image base64 imports as a blank card. Not checked: whether an equal-date re-import re-uploads image assets to CloudKit.

#### Changed (2026-12-11, Chapter 4: Grid/List view)

- Added: compact List view (`LibraryViewMode`, `BookmarkRow`) as a global alternative to the card grid (`@AppStorage("libraryViewMode")`, default `grid`). On Mac, switched via a segmented toolbar picker or **View ▸ as Grid ⌘1 / as List ⌘2**; on iPhone and iPad, via a **View** picker inside the Sort menu.
- Added: full list parity inside `LibraryGridView`'s existing `ScrollView` (`LazyVStack` with hairline dividers, shared context-menu modifier, selection bar, drag-and-drop target, focus highlight, visual-only hover, and Accessibility XXXL stacking). Image rows with derived date titles display the first line of `recognizedText` when available; wide widths show aligned trailing dates.
- Added: `BookmarkRowTests` (4 unit cases) and `BookmarkCollectionsUITests` (`testListModeShowsRowsAndKeepsContextMenu`, `testListModeSelectionBarWorks`). Verified on the MacBook (Xcode 27.2): focused unit and UI tests pass on iPhone 18 Pro (iOS 27.2) and macOS; both `BookmarkCollections` and `BookmarkShareExtension` schemes build; Light/Dark, iPhone XXXL, Mac window, and iPad full + narrow-resize captures verified; Geoff approved look and feel across iPhone, iPad, and Mac (2026-12-11).

#### Changed (2026-12-11, Chapter 3: visual tuck)

- Added: on-device Vision text recognition (`ImageTextRecognizer`, app-only) using `RecognizeTextRequest` (`.accurate`, language correction on). Passed the 13-screenshot 1,200 px spike gate (**GO**, 93–99% word recall; 91–100% under forced JPEG 0.8).
- Added: optional synced `Bookmark.recognizedText: String? = nil` (`nil` = unscanned, `""` = scanned with no text) and off-main-actor `ImageTextScanner` that scans active images oldest-first in batches of 3 on launch, foreground, image save, CloudKit import, and Mac refocus without changing `modifiedAt` ([decision](DECISIONS.md#2026-12-11-store-ocr-text-on-bookmarkrecognizedtext)).
- Added: library search (and App Intents search) matches `recognizedText`; Spotlight sets `CSSearchableItemAttributeSet.textContent` for scanned images.
- Added: Get Info for images shows **Text in Image** (selectable text + Copy Text) and **Links in Image** (`NSDataDetector` HTTP/HTTPS links, bare domains upgraded to `https://`, deduplicated via `NormalizedURL`, each with **Save as Link** opening pre-filled Add Link). Hidden when no text was found.
- Fixed: Chapter 3 code review findings (`7e32c59`): HTTPS upgrade and normalized deduplication in `webLinks(in:)`, safe 1-row fetch in `ImageTextScanner.storedImageData`, non-cancelling scan trigger + macOS refocus observer, and additional edge-case tests.
- Verified on the MacBook (Xcode 27.2): 80/80 focused unit tests (`ImageTextRecognizerTests`, `ImageTextScannerTests`, `LibraryFilteringTests`, `SpotlightIndexerTests`, `ModelContainerTests`, `BookmarkRepositoryTests`) pass on macOS and iPhone 18 Pro (iOS 27.2); both `BookmarkCollections` and `BookmarkShareExtension` schemes build; simulator end-to-end check (import fixture, background OCR, search, Get Info, Save as Link) passes in Dark mode and XXXL Dynamic Type; Geoff confirmed OCR search and Get Info working on 2026-12-11. Real-device CloudKit sync and Production schema deploy remain release-pass checks.

#### Changed (2026-12-11, Chapter 2: image capture)

- Changed: captured images are stored as JPEG unless they have transparency (`ImageDownsampler.downsampleForStorage`). Transparent images stay PNG.
- Added: the + menu gains **Add Photos…**, **Add Image Files…** (now on iPhone and iPad too, not only Mac), **Add from Clipboard** and **Add from Clipboard to Collection ▸**. A copied link opens Add Link; a copied image saves as an image.
- Changed: the Mac File menu item is renamed **Add Image Files…** and gains the two clipboard items.
- Added: drop images onto the library (Mac and iPad). The result summary reads "Items Dropped" when a drop holds an image. A dropped file's kind is decided by its own type; a non-image file stays on the link path ([decision](DECISIONS.md#2026-12-11-dropped-non-image-files-stay-on-the-link-path)).
- Changed: untitled images are titled "Image — <date> at <time>". The second and later untitled images in one batch get " (2)", " (3)" and so on ([decision](DECISIONS.md#2026-12-11-unique-fallback-titles-for-untitled-images)).
- Fixed: review findings for Chapter 2 images (`ef1f651`).
- Added: `MacClipboardUITests` copies a Finder PNG and uses Add from Clipboard. It passes on the MacBook (macOS 27.2): the saved image is the file, not its Finder icon. Mac drags stay manual ([decision](DECISIONS.md#2026-12-11-mac-drag-checks-stay-manual)).
- Fixed: a picture dragged from Finder on the Mac is titled with its file name. Finder sends the picture with no name, so the name now comes from the file URL on the drag pasteboard (`LibraryGridView.nameUntitledImages`).
- Checked: Geoff's Mac drags (Finder PNG, Finder PDF, Safari site icon, `.webloc`, mixed drop at the limit) and Add Photos… on the Mac pass. A web-page image saves as a link ([decision](DECISIONS.md#2026-12-11-a-web-page-image-drag-saves-the-link)). The drop log's item types moved to debug level.
- Checked (2026-12-11, Geoff, real device): iOS paste prompt for Add from Clipboard under "Ask" passed during casual testing.

#### Changed (2026-12-11)

- Added: Mac **Tucked ▸ Settings… ⌘,** (`CommandGroup(replacing: .appSettings)` in `BookmarkCommands`). It calls `MenuBarRouter.request(.settings)` and then `openWindow(id: LibraryWindow.id)`, so it works after the window is closed. `BookmarkCommands` now takes the router.
- Added: a Settings gear in the sidebar (`CollectionListView.onSettings`, identifier `sidebar.settings`). On the Mac it is a footer button: `safeAreaBar` on macOS 26 and later (rows fade under it), and `safeAreaInset` with a `.bar` background on earlier versions. On iPhone and iPad it is a `topBarLeading` toolbar item.
- Changed: the + menu shows Settings only when the horizontal size class is `.compact` (iPhone). It no longer shows it on iPad or Mac.
- Removed: Offshoots from Settings › We Also Make (`LowEffortApps.otherApps`), and the unused `offshoots.imageset` asset.

#### Tests and Verification (2026-12-11)

- Added: `QuickActionRoutingTests.testSettingsRequestRoutesWhenWindowClosed` (router side), and `MacCommandSharingUITests.testSettingsCommandReopensClosedWindow` (⌘W, then ⌘,, then Settings shows). The Settings paths in `testSettingsExposesImportExportAndICloudStatus`, `AccessibilityLayoutTests.testLargestTextDarkLinkEditorAndSettingsRemainReachable` and `PaywallFlowAuditTests` now use the sidebar gear. `AboutLinksTests` expects four apps.
- Verified on the MacBook (Xcode 27.2):
  - iPhone 18 Pro (iOS 27.2): routing, Settings, largest-text and paywall audit tests passed (14 passed, 1 expected skip).
  - macOS 27.2: routing, Settings, paywall audit, the new ⌘, test and `testPrimaryLibraryDestinationsAreReachable` (15 passed, 1 expected skip).
  - `AboutLinksTests` passed 4/4 on iPhone and on macOS.
  - Both schemes build.
- Known issue: on iPad Pro 11-inch (M5), iOS 27.2, `testSettingsExposesImportExportAndICloudStatus` fails at `settings.syncLastPush`. It fails the same way before this change (see TODO).

#### Changed (2026-12-08)

- Added: hover lift on `BookmarkCard` (Mac and iPad pointer). Under the pointer the card scales to 1.02 and the shadow deepens from radius 8 / y 3 to radius 14 / y 6 (`TuckedTheme.cardHoverShadow`), with a 0.2 s spring and no bounce, scoped to the shadow and scale only. Reduce Motion drops the scale. `LibraryGridView` passes `liftsOnHover: !isSelecting`. Hover never sets the command target. Spec: `docs/superpowers/specs/2026-12-08-card-hover-lift-design.md`.
- Added: SF Symbol picker (`CollectionSymbolCatalog` + `CollectionEditor`) with live icon preview, search, category filters (`All`, `Suggested`, `Work`, `Media`, `Life`, `Travel`), and a `Use Default` reset action to clear back to `folder`. Stored as optional `BookmarkCollection.symbolName` (default `nil`, backward-compatible JSON backup support).
- Changed: `CollectionListView` renders each collection's chosen SF Symbol in place of `folder` while keeping existing collections on `folder` and preserving the native sidebar; renamed the sidebar context menu action from `"Rename"` to `"Edit"` and the editor sheet title to `"Edit Collection"`.
- Changed: `BookmarkInfoView` replaces the plain Collection dropdown with wrapping icon-and-name chips (`CollectionChipPicker`, including a `None` chip and tap-to-deselect) and replaces the Favorite `Toggle` with an animated gold star button (`FavoriteStarButton`, `.symbolEffect(.bounce)`, with `"Favorite"` + `"On"`/`"Off"` VoiceOver semantics).

#### Tests and Verification (2026-12-08)

- Verified: macOS `BookmarkCollectionsTests` (391 passed, 16 expected skips, 0 failures — including new unit tests for create/edit/clear icon, on-disk store reopen persistence for collection icon and Favorite on/off, JSON backup round-trip and legacy backup decoding, and symbol catalog filtering), targeted macOS UI tests (`testBookmarkCardExposesOrganizationAndFavoriteState`, `testSeededCardOpensInfoPanelFromContextMenu`, `testInfoSheetMovesCollectionViaChipsAndTogglesFavoriteStar`, `testCollectionEditorCreatesEditsAndClearsIcon`: 4 passed, 0 failures), signed generic iOS build (`generic/platform=iOS`), and macOS Light/Dark visual captures of `Edit Collection`, `Info` with collection chips + Favorite star on, and `Info` with Favorite star off.

#### Changed (2026-12-07)

- Added: Tucked brand `AccentColor` (indigo-violet, light/dark) and `TuckedMark` image asset, backed by `TuckedTheme` surface tokens applied from `BookmarkCollectionsApp`.
- Changed: redesigned `BookmarkCard` with `16pt` clipped continuous corners (rounding top preview corners), hairline border, elevated shadow, off-main-thread cached `FaviconThumbnail` beside domains, frosted top-left collection badge (hidden inside collection views), frosted top-right gold Favorite badge (hidden in selection mode), and deterministic domain-tinted gradient fallbacks with a centered favicon/monogram badge.
- Changed: `SnippetExcerpt` now renders on a warm paper-tinted surface with an indigo quote glyph and serif excerpt typography.
- Changed: `LibraryGridView` uses a grouped canvas background so cards lift cleanly in Light and Dark modes, with matching `16pt` focus highlight corners.
- Changed: `PaywallView` uses the Tucked app icon with an ambient brand glow and an elevated feature card with tinted rounded-square icon tiles.

#### Tests and Verification (2026-12-07)

- Verified: macOS `BookmarkCollectionsTests` (387 passed, 16 expected skips, 0 failures), targeted macOS UI tests (`testBookmarkCardExposesOrganizationAndFavoriteState`, `testSelectionModeOffersBulkActions`: 2 passed, 0 failures), signed generic iOS build (`generic/platform=iOS`), and iOS Simulator visual check on iPhone 18 Pro (iOS 27.2) covering Light mode, Dark mode, snippet cards, collection/favorite badges, and Paywall.

### 1.2.0 — 2026-12-03 (iOS and macOS, build 19 — Ready for Sale on iOS and macOS; per Geoff, 2026-12-05, from ASC)

Siri, Shortcuts & Spotlight. Merged into `main` at `31cc174` (plus `fe541fa` to silence an unused-result warning). No persisted model, entitlement, or StoreKit configuration change, so no CloudKit Production deploy is needed. Marketing version set to 1.2.0 and build set to 19 in the release pass.

#### Delivery

- Delivery (2026-12-03, MacBook Pro, macOS 27.2.1, Xcode 27.2): archived `Tucked Release` for iOS and macOS. App and Share Extension read 1.2.0 (19) with team `2R5TZD4XAH` and valid signatures. Both uploads succeeded. App Store Connect lists iOS build 19 (min OS 18.0) and macOS build 19 (min OS 15.0) under 1.2.0, both `VALID` and not expired, with export compliance (`usesNonExemptEncryption`) unset. Neither build is attached to the `PREPARE_FOR_SUBMISSION` 1.2.0 versions and nothing is submitted. (Update 2026-12-05: Ready for Sale on iOS and macOS, per Geoff, from ASC.)
- ASC copy (2026-12-03): iOS 1.2.0 `en-US` Promotional Text, What's New, and Description saved and read back; Keywords already matched. macOS 1.2.0 What's New and Description are in `ASC_LISTING.md` for Geoff to paste (the connector edits only iOS). (Update 2026-12-05: pasted into ASC with 1.2.0, per Geoff.)

#### New

- Added: 12 App Intents in the main app target. Ten run in the background and never bring Tucked forward: Find Bookmarks, Recent Bookmarks, Show Favorites, Save Link, Save Snippet, Set Favorite, Move Bookmark to Collection, Show Forgotten, Surprise Me, and On This Day. Two open Tucked: Open Collection and Open Bookmark. Open Bookmark sends a link to the browser and opens an image or snippet in Tucked; it needs iOS 18.2 / macOS 15.2.
- Added: `BookmarkAppEntity` and `CollectionAppEntity`, with Shortcuts properties and string search that matches library search. A bookmark passes to Open URLs as its web address and to text actions as text.
- Added: result cards and lists in Siri and Shortcuts, and friendly dialogs for empty results, the free limit, a missing bookmark or collection, and a blocked route.
- Added: 8 App Shortcuts phrases ("Save a link in Tucked", …).
- Added: Spotlight indexing of active bookmarks. It refreshes on launch, on return to the foreground, on every save, and after an iCloud import. A tap selects the bookmark in Tucked.
- Added (Mac): Settings ▸ Menu Bar ▸ "Show Tucked in Menu Bar" toggle (on by default) to hide the menu bar item while keeping Tucked in the Dock (`3b3d442`).

#### Fixed (review and device pass, 2026-11-29)

- Fixed: a saved shortcut naming a bookmark or collection deleted later says "That bookmark is no longer in Tucked." (or the collection message) instead of showing a picker.
- Fixed: result cards in Siri and Shortcuts are readable in dark mode (iPad drew dark text on the dark card).
- Fixed: Spotlight refresh builds thumbnails and indexes off the main actor, writes current items before removing stale ones, and never overlaps runs.
- Changed: Show Forgotten's empty dialog reads "Nothing forgotten right now."; Recent Bookmarks reads "Get 5 recent bookmarks from Tucked" with Kind in the options.

#### Result cards and image titles (2026-11-30)

- Added: result cards show a small preview for images and for links that have one. Only the visible rows are downsampled (120 px).
- Added: on iOS 26 / macOS 26, a tap on a result-card row opens the bookmark: a link opens in the browser, and an image or snippet opens in Tucked. The six list intents each have a `…LegacyIntent` twin for iOS 18 / macOS 15, which Shortcuts hides on 26.
- Changed: the six result-card Siri phrases need iOS 26 / macOS 26. iOS 18 / macOS 15 keep Save Link and Save Snippet ([decision](DECISIONS.md#2026-11-30-tappable-result-cards-on-ios-26-siri-phrases-follow-them)).
- Fixed: an image saved from the share sheet or file import with a UUID file name is titled "Image — <date>" instead of "Text <UUID>". Existing images with an empty or UUID title are renamed the same way when the app becomes active.

#### Mac result cards (2026-12-03)

- Fixed: on macOS 26, Find Bookmarks, Recent Bookmarks, Show Favorites, Show Forgotten, On This Day, and Surprise Me showed only their dialog ("Found 5 bookmarks.") with no card. macOS 27.3 draws no live `SnippetIntent` card, even a plain Text one. On macOS these six now return the static card with tappable rows, which the Mac draws and whose rows open the bookmark. iOS keeps the live card ([decision](DECISIONS.md#2026-12-03-mac-result-cards-use-the-static-card)).

#### Changed

- Changed: the library container is opened once per process (`LibraryStore`), shared by the app scene and every intent.
- Changed: `BookmarkRepository.saveKeepingUnsetFields` saves a link and changes only the collection or favorite value that is set.

#### Tests and Verification

- Added: `LibraryStoreTests`, `IntentLibraryTests`, `IntentEntityMappingTests`, `IntentWriteTests`, `IntentUntuckTests`, `IntentMissingEntityTests`, `SpotlightIndexerTests`, and new cases in `BookmarkRepositoryTests`, `QuickActionRoutingTests`, and `SyncHealthMonitorTests`.
- Verified (2026-12-03, Mac mini, macOS 27.3 beta, Xcode 27.2; iPhone 18 Pro clone on iOS 27.2, at `965a3ee`): `BookmarkCollections` iOS 403 tests (0 failures, 17 expected skips), macOS 407 tests (0 failures, 17 expected skips); `Tucked Audit` iOS 403 tests (0 failures, 1 expected skip), macOS 392 + 15/15 StoreKit audit re-run (0 failures).
- Verified (2026-11-29 to 2026-12-03, Geoff, devices): iPhone 17 Pro, iPad mini, and Mac mini passes (dark-mode cards, tappable cards on iPhone/iPad, all six Mac static clickable cards, Spotlight, live Mac menu bar toggle, and Siri voice phrases on `main`). iOS 18 / macOS 15 hardware checks skipped (no devices on those OS versions).

> **Platform note:** 1.0.1 and 1.0.2 shipped on iOS only. The approved Mac 1.0 (2026-11-02) carries the 1.0 source plus the Mac App Review fix (window reopen, unused entitlements; `4931b3a`). 1.1.0 is the first shared iOS and macOS update, so it brings the 1.0.1 and 1.0.2 changes to Mac.

### 1.1.3 — 2026-11-26 (iOS build 18 — live Nov 27, 12:15 PM ET; macOS 1.1.3 approved and live Nov 28)

Fixes, capture polish, and library health. Merged into `main` at `f9839f5`. No persisted model, entitlement, or StoreKit configuration change, so no CloudKit Production deploy is needed. Marketing version set to 1.1.3 at `a4a4860`; build set to 18 in the release pass.

#### Delivery

- Delivery (2026-11-26, Mac mini, macOS 27.2, Xcode 27.2): archived `Tucked Release` for iOS and macOS. App and Share Extension read 1.1.3 (18) with team `2R5TZD4XAH` and valid signatures. Both uploads succeeded. iOS build 18 is VALID, export compliance reads false, attached, and live on the App Store since Nov 27, 12:15 PM ET (ASC read 2026-11-27). macOS 1.1.3 approved and auto-released 2026-11-28 (approval email, reported by Geoff).
- ASC copy (2026-11-26): iOS 1.1.3 en-US What's New and Description saved and read back; Promotional Text and Keywords already matched. The macOS What's New and Description were prepared in `ASC_LISTING.md` (the connector edits only iOS). macOS What's New was pasted and is live (public Mac listing, 1.1.3, read 2026-12-03). The macOS Description was not updated: live Mac text is 2,360 characters and ends at "macOS keyboard shortcuts," and it lacks the 1.1.3 Quick Actions, clipboard-command, already-tucked, and "No accounts" lines. Live iOS Description is 2,748 characters and matches this file. Decision 2026-12-03 (Geoff): update the macOS Description with 1.2.0, not on the live 1.1.3 version. (Update 2026-12-05: the 1.2.0 macOS Description was pasted into ASC and replaced this 1.1.3 live text, per Geoff.) iOS build 18 is attached and released (ASC read 2026-11-27). macOS 1.1.3 approved and auto-released 2026-11-28.

#### New

- Added: an inline "Already tucked" notice in Add Link (with View, which focuses the existing card) and the iOS Share Sheet (no View button), for active or Recently Deleted matches.
- Added: clipboard URL assist. macOS Add Link pre-fills a copied web URL, selected; iOS Add Link offers a Paste button only when the clipboard probably holds a URL; the Mac menu bar adds "Save Link from Clipboard".
- Added: iOS and iPadOS Home Screen Quick Actions: Add Link, Save from Clipboard, New Snippet, and Search.
- Added: Settings "We Also Make" section with the five other live Low Effort Apps, plus Version and Rate & Review under About.
- Added: device-observed "Last iCloud push" and "Last iCloud pull" in Settings → iCloud.
- Added: opt-in "Check for Broken Links" in Settings → Library Data, with an ephemeral review sheet.

#### Fixed

- Fixed: the image viewer pans while zoomed, clamped to the image edges, and no longer drags the sheet closed while zoomed (F20).
- Fixed: dropping URLs onto an empty library or collection now saves them; new links join the open collection; invalid URLs no longer abort the batch (F22).
- Fixed: on Mac, dragging from the Safari address bar now saves (`e296bed`, `516d76f`, 2026-11-26).

#### Tests

- Added: unit tests for sync timestamps, image-viewer math, URL drops, existing-link matches, clipboard filtering, Quick Action routing, the broken-link checker, and We Also Make; a UI test for the Already-tucked View action; Settings UI test checks for the new rows.
- Changed: the paywall purchase audit asserts the StoreKit price and an enabled Unlock, waits for Add to be hittable, and closes the Add Link draft the paywall returns to.
- Fixed (review, 2026-11-26): the broken-link sweep confirms internet access with a captive-portal probe before trusting "Server not found", treats a single connection reset as uncertain instead of offline, and skips findings whose bookmark row is gone.
- Changed (2026-11-26): Rate & Review opens Tucked's App Store write-review page instead of calling `requestReview()`, which the system may silently skip.
- Fixed (2026-11-26): the sweep confirms a HEAD 404 or 410 with a ranged GET before flagging the link, and after the last finding is moved the sheet says "Moved N links to Recently Deleted" instead of "All checked links look reachable".
- Fixed (2026-11-26): Broken Links row buttons read "Open" and "Delete" (VoiceOver keeps the full names), stack vertically at accessibility text sizes instead of breaking labels mid-word, and show red trash icons. A Mac "Couldn't Reach the Internet" report came from a build older than `4457b3a`; current code passes a live 49-link sweep in the macOS sandbox.
- Verified (2026-11-26, MacBook Pro): macOS unit suite 321 tests, 0 failures (16 audit and screenshot-seed skips), after the last fixes then on the MacBook Pro. Pre-merge rerun on the Mac mini at `9575aba` was 322 (16 skipped); see TODO.
- Verified (2026-11-26, Geoff, devices): Save from Clipboard pre-fills Add Link on the iPhone 17 Pro (iOS 27.3) after the system paste prompt; macOS shows no paste prompt before the clipboard read (Mac mini); iCloud push and pull appear to work across devices; pinch while zoomed works.
- Verified (2026-11-26, MacBook Pro): macOS unit 318, iOS unit 309, macOS UI 20, iOS UI 20, all 0 failures (audit and screenshot-seed skips only).
- Verified: the paywall item is not a bug. Under `Tucked Audit` with `-free-limit 0`, `$4.99` shows and Unlock is enabled (iPhone 18 Pro, iOS 27.2).

### 1.1.2 — 2026-11-18 (iOS and macOS; build 17 — live; confirmed 2026-11-20)

Small UI-only update. Version settings changed to 1.1.2 (17) on 2026-11-18. No persisted model, entitlement, or StoreKit configuration changed, so this release needs no CloudKit Production deploy.

#### New

- Added: "Last Opened" sort option in the Library Sort menu. Never-opened items sort last in the default (descending) order.

#### Changed

- Changed: export files use the Tucked name ("Tucked Bookmarks.html", "Tucked Backup.json"), and the HTML bookmark file title reads "Tucked Bookmarks".
- Added: a Library Data footer in Settings that says what each export holds and that image bookmarks are not exported (F23).

#### Delivery

- Delivery (2026-11-18, Mac mini, macOS 27.3, Xcode 27.2): archived `Tucked Release` for iOS and macOS. App and Share Extension read 1.1.2 (17) with team `2R5TZD4XAH` and valid signatures. Both uploads succeeded. App Store Connect lists two build 17 records, iOS and macOS, both `VALID` and `APP_STORE_ELIGIBLE`. Export compliance is unset on both. iOS 1.1.2 en-US What's New and Description saved and read back; macOS copy not transferred. No build is attached to either 1.1.2 version and nothing was submitted.
- Release (2026-11-20): iOS and macOS 1.1.2 (17) are live in the App Store (confirmed by Geoff; App Store Connect was not queried directly). Export compliance and submission completed. Tag `v1.1.2-build17` is on origin at `f707290`.
- macOS copy (2026-11-23): Geoff pasted the 1.1.2 What's New into the macOS version before submission, so macOS no longer shows the understated 1.1.1 "On Mac" text (confirmed by Geoff; the App Store Connect connector reads iOS only).

#### Tests

- Fixed: the iOS Settings UI test scrolls to the About rows before checking them. It failed on 1.1.1 `main` too, because the iPhone list creates rows lazily.
- Full suite passed on 2026-11-18 (Mac mini, Xcode 27.2): iOS 27.2 unit 269 (16 skipped) and UI 19 (1 skipped); macOS unit 273 (16 skipped) and UI 19 (1 skipped); 0 failures.

### 1.1.1 — 2026-11-10 (iOS and macOS; build 16 — live 2026-11-11)

Fixes-only update from the 2026-11-09 adversarial review ([plan](docs/superpowers/archive/2026-11-09-adversarial-review-fixes.md), findings F1–F21). Chapters 1–4 are merged into `main` and pushed; there is no Chapter 5. Version settings changed to 1.1.1 (16) on 2026-11-10. No persisted model, entitlement, or StoreKit configuration changed, so this release needs no CloudKit Production deploy.

#### Fixed — data loss (Chapter 1)

- Fixed: the same JSON backup imported on two devices no longer makes each device delete the other's copy of every link. Identical copies now stay; duplicate cleanup leaves them alone.
- Fixed: JSON import no longer crashes when the library holds two records with the same id.
- Fixed: duplicate cleanup no longer keeps a deleted record over an active copy. The earliest record stays and becomes active again.
- Fixed: fetching a preview no longer replaces a title. Restored and edited titles stay; Refresh Preview does not rename.
- Fixed: text import and URL drop no longer clear the collection and Favorite of a link that is already saved.
- Changed: at the free limit, a JSON import of an active copy of a deleted link now stops at the limit. In 1.1.0 it reported success and left the link deleted.

#### Fixed — previews, purge, purchase, and recovery (Chapter 2)

- Fixed: new links start metadata enrichment while the library is open. Each result saves separately; cancelled fetches stay pending, and deleted links are skipped before and after fetching.
- Changed: activation now purges items deleted more than 30 days ago, after duplicate cleanup. Expired links stay if an active link has the same normalized URL; images and snippets purge normally.
- Fixed: JSON import preserves newer same-ID links, snippets, and collections; capacity checks use the same date rule, including repeated records within a backup.
- Fixed: opening the paywall retries a missing product without overlapping an active load. Show the StoreKit price when available, progress while loading, and no invented price.
- Fixed: a library-open failure shows recovery text and a Support link instead of crashing. Log safe error codes and private details; do not create a fallback store.

#### Fixed — UI traps (Chapter 3)

- Fixed: a long-press on a link with an empty or unreadable address no longer crashes.
- Fixed: selection mode ends when you change to another view. Done shows whenever selection is on. Bulk Share is disabled when the selection has no web address.
- Fixed: Add Link and text import accept `example.com` and `www.example.com/page`. Tucked adds `https://`. Text that is not a web address, such as `v1.2` or an email address, stays an invalid line.
- Fixed: at the free limit, Save in Add Link or the snippet editor opens the paywall over the editor. The typed text is still there when the paywall closes.
- Fixed: with a sheet open on the Mac, Cmd+Delete in a text field no longer moves the item to Recently Deleted. Add Link, New Snippet, New Collection, Add Images, and Surprise Me do nothing while a sheet is open. A menu bar choice made while an editor is open is ignored.
- Changed: a text or image import that meets the free limit keeps the items it saved and shows a summary with "Stopped at the free limit" and an Unlock button. Before, it showed the paywall with no summary.
- Fixed: the image viewer decodes the image once, not on every pinch frame.

#### Fixed — import conflicts and edit dates (Chapter 4)

- Fixed: JSON restore skips a link whose ID belongs to an existing image or snippet and reports the conflict. Skipped conflicts do not change the free-limit calculation. Applies on iOS and macOS.
- Fixed: opening an item updates Last Opened without changing Date Modified. Preview fetches also preserve Date Modified; user edits and collection changes still advance it. Existing dates are retained.
- Fixed: JSON restore keeps the latest Last Opened value for links and snippets, so a backup cannot erase a later open or return an opened item to Forgotten.

#### Known limit

- Identical copies from a double import stay visible until the user deletes one ([decision](DECISIONS.md#2026-11-09-keep-identical-copies-from-a-double-import)). The permanent fix needs a new synced field and a Production CloudKit deploy, and is in the TODO Backlog (moved from the Watch List on 2026-11-11, when its trigger occurred). The release notes disclose this.

#### Verification

- Full suites at `92cb26a` (Mac mini, macOS 27.2, Xcode 27.2): Mac unit 270 and UI 19, iPhone 18 Pro iOS 27.0 unit 266 and UI 19, with 15 unit and one UI audit skip per platform and zero failures. The earlier merge gates at `411b8e8`, `bffbf0b`, `db57eeb`, and `aedc0c1` also passed. [Chapter 1](docs/superpowers/archive/cloudkit-device-matrix.md), [Chapter 2](docs/superpowers/archive/2026-11-09-review-chapter2.md), [Chapter 4](docs/superpowers/archive/2026-11-10-review-chapter4.md).
- Two-device purge/restore check passed on both physical iPhones at `126b913` (2026-11-10); see [matrix](docs/superpowers/archive/cloudkit-device-matrix.md#chapter-2-purgerestore--2026-11-09).
- Visual checks (import-summary Unlock row, image-viewer zoom) and the Mac Release menu bar checks passed at `93431c8` (2026-11-10). Zoom artifacts `zoom-3` and `zoom-4` record a bad double-tap input; `zoom-6` and `zoom-7` are the valid results.
- Signed iOS Release build passes at 1.1.1 (16); app and Share Extension read 1.1.1 (16), team `2R5TZD4XAH`.
- Candidate acceptance on one iPhone, one iPad, and the Mac passed all six checks on 2026-11-10, reported by Geoff: restore dates and Last Opened, kind-conflict preservation and reporting, text-import collection and Favorite, edited-title survival, paywall price, and a live Safari share. See [matrix](docs/superpowers/archive/cloudkit-device-matrix.md#candidate-acceptance--111-16--2026-11-10). That run used locally installed Release builds on the Development CloudKit environment; Production sync is covered by TestFlight, not by this pass.
- Delivery (2026-11-10, MacBook, macOS 27.2, Xcode 27.2): archived and uploaded both platforms as 1.1.1 (16) through Xcode distribution. Both archives read 1.1.1 (16) for the app and Share Extension with team `2R5TZD4XAH`. App Store Connect lists two build 16 records, iOS and macOS, both `VALID` and `APP_STORE_ELIGIBLE` under the 1.1.1 pre-release version, with no expiry and minimum OS 18.0 (iOS) and 15.0 (macOS). No build is attached to either 1.1.1 version and nothing was submitted.
- Copy (2026-11-10): Promotional Text and What's New were saved and read back on both the iOS and macOS versions. Subtitle and Keywords were unchanged. Build 16 export compliance reports unset, so Apple has no answer yet on non-exempt encryption; 1.1.0 answered it, and this build answers it before submission.
- Release (2026-11-11): iOS and macOS 1.1.1 (16) are live in the App Store. App Store Connect reads iOS 1.1.1 `READY_FOR_DISTRIBUTION`. macOS is live per Geoff; the App Store Connect connector reads iOS versions only. Both build 16 records report no non-exempt encryption, so export compliance was answered before submission. Tag `v1.1.1-build16` is on origin at `c22a8d7`.
- Release-note scope (2026-11-11): the shipped What's New (`ASC_LISTING.md`) and the first `RELEASE_NOTES.md` draft said the backup-conflict fix was "On Mac". The fix is in shared import code, and Settings › Import Links reaches it on iOS too. The four `JSONImportKindCollisionTests` cases pass in the iPhone unit suite at `92cb26a`. `RELEASE_NOTES.md` is corrected. The live What's New understates the fix and stays until the next version. No test is missing. Resolved in 1.1.2: iOS and macOS both shipped the 1.1.2 copy.

### 1.1.0 — 2026-11-06 (iOS and macOS; build 15)

Merged `dev/visual-polish` to `main` at `b4075c2` on 2026-11-06. Build 15 has the same app code as TestFlight build 14, which carries the device validation; only UI-test files changed after build 14. The Mac menu bar items for Links, Images, Open Tucked with the window open, Dock-click reopen, light mode, and window close in a Release build were not checked; Geoff chose to ship with them open.

- Delivery (2026-11-06, MacBook Pro, macOS 27.2, Xcode 27.2): archived `Tucked Release` for iOS and macOS; app and extension read 1.1.0 (15). Both uploads succeeded through Xcode distribution. ASC processing, export compliance, and the copy transfer were not checked: the ASC API rejected this Mac's credentials. Not attached to a version or submitted.

#### Investigated 2026-11-04 (iPad Pro resize)

- The iPad Pro 11-inch M5 comparison recording shows similar resize movement in Files, Settings, and Tucked on iPadOS 27.3 Developer Beta. Geoff agrees to track suspected iPadOS behavior and recheck after the next beta. App code is unchanged. The earlier acceptance covered iPad mini only. See [current evidence](docs/superpowers/archive/2026-11-04-1.1.0-validation.md#ipad-pro-resize-reopened-2026-11-04).

#### Fixed 2026-11-04 (Mac UI test harness)

- Mac UI tests no longer launch into a menu bar with no window. Cause: saved window state is shared by every Tucked copy with the same bundle ID, and a copy that closed its window left state with no window. Also, a bare launch-argument value without a leading `--` suppresses the initial window. Every Mac UI launch now starts with `--` and adds `-ApplePersistenceIgnoreState YES` (`TuckedLaunch.swift`). App code is unchanged.
- Sidebar tests scroll the sidebar before they click a row that is clipped at the bottom (likely cause of one rare Recently Deleted flake; not proven).
- Verification (Mac mini, macOS 27.2, Xcode 27.2): with windowless state written on purpose before each run, two consecutive full Mac UI runs pass, 17 cases each with one expected purchase-audit skip. Without the fix, the same state fails `testAppLaunches` and the snippets test with the same errors as the 06:12 failing run. iOS UI test target builds. Share extension not rebuilt; app code is unchanged. Details in the [1.1.0 validation note](docs/superpowers/archive/2026-11-04-1.1.0-validation.md#mac-ui-suite-failure-2026-11-04-root-cause-found-harness-fixed).

#### Added 2026-11-04

- Mac menu bar helper: Search, Links, Images, Snippets, Open Tucked, Settings, and Quit. Each item opens or raises the library window on that view; Search focuses the search field and Settings opens the Settings sheet. No clipboard capture added.
- Closing the Mac library window now leaves Tucked running in the menu bar instead of quitting. The Mac library is a single-instance window so the menu can reopen it.
- Verification: iOS app, share extension, and macOS builds pass. Mac unit suite runs 196 cases (13 expected skips) and Mac UI suite 17 cases (1 expected skip), zero failures. Live menu checks (close, reopen on Snippets, Settings, Search, Quit) are in the Visual Verification folder `Tucked/2026-11-04-menubar-helper`. Links, Images, light mode, and a signed Release build are unchecked.

#### Added 2026-11-03

- Share selected text into a snippet on iPhone, iPad, and Mac. Keep paragraphs, embedded links, and a separately supplied source URL. iPhone and iPad show the text before saving; Mac retains Quick Save.
- Ordinary Safari page shares remain links. Image captions do not replace images. Snippets use the existing local save, free limit, Collection, and Favorite behavior without a schema change.
- Verification on macOS 27.2 with Xcode 27.2: signed iOS Release build passes; Mac unit suite runs 196 cases and iPhone unit suite runs 192, each with 13 expected StoreKit audit skips and zero failures.
- Full UI suites pass on Mac and iPhone 18 Pro with iOS 27.0: 17 and 18 cases, each with one expected purchase-audit skip and zero failures. Final Mac and simulator builds pass.
- Live Safari selection capture, Cancel, Save, and relaunch persistence pass on iPhone 18 Pro with iOS 27.0. Geoff confirms iOS and native Mac text sharing; Step 4 is closed. iPad and source-bearing host combinations remain integrated 1.1.0 checks. Evidence is in Tucked Testing and `build/highlight-*`.

#### Mac Share installation corrected 2026-11-03

- Geoff confirms iOS snippet capture. Mac Safari invoked the old `/Applications/Tucked.app` extension while the new app ran from Xcode. Installed current Release in `~/Applications/Tucked.app`; signature and binary match pass, and PlugInKit selects that copy. Geoff confirms Mac text sharing works after the installation correction.

#### Share diagnosis closed 2026-11-03

- Geoff confirms sharing works on the current polish build. The old free-limit UI likely explains the Save/Retry symptom; original device logs are absent. No app-code or storage change is needed.
- All 48 targeted Share and limit tests pass on iPhone 18 Pro with iOS 27.0, using macOS 27.2 and Xcode 27.2. Highlighted-text capture is next.

#### Polish acceptance closed 2026-11-03

- Geoff confirms Step 2 testing and verification complete, including the physical iPad sidebar retest and remaining combinations. Share failure diagnosis is next; integrated 1.1.0 packaging checks remain separate.

#### Appearance checks 2026-11-03

- Accessibility-size sidebar rows place the icon and count above the title and reclaim horizontal row space. Built-in labels stay whole in the 260-point simulator reproduction. Geoff accepted the physical iPad retest on 2026-11-03.
- Sidebar verification passes on macOS 27.2 with Xcode 27.2 and iPhone 18 Pro with iOS 27.0. Mac and simulator builds pass. Three focused UI cases pass with zero failures.
- Maximum-text selection uses two action rows without widening the library. Collections stacks its add button when needed. The Add menu uses a compact folder label with the full accessibility name.
- Mac Get Info uses a native grouped form so previews and labels stay inside the sheet. Light and dark appearance checked on Mac and iPhone 18 Pro with iOS 27.0.
- Signed iOS Release build and full UI suites pass. Mac ran 17 cases and iPhone ran 18, each with one expected purchase-audit skip and zero failures.
- Physical iPad mini recordings on iPadOS 27.2 cover resize, rotation, light/dark sheets, URL and snippet keyboards, and large-text snippet editing. Geoff confirms the remaining Step 2 checks complete. Integrated-candidate purchase/restore checks remain in packaging.

#### Fixed 2026-11-03

- UI tests restore the Mac paywall window with a launch-argument separator. iPhone context-menu tests scroll the target card fully on screen before pressing. App behavior is unchanged.
- Full UI suites pass on macOS 27.2 with Xcode 27.2 and iPhone 18 Pro with iOS 27.0. Mac ran 17 cases and iPhone ran 18, each with one expected purchase-audit skip and no failures.

#### Reconciled 2026-11-03

- Merged current `main` into `dev/visual-polish`, retaining both iOS hotfixes. Signed iOS build and Mac/iPhone unit suites pass. Existing Mac paywall-launch and iPhone context-menu UI failures remain in 1.1.0 polish acceptance.

#### Fixed — 2026-10-29

- The library grid no longer rebuilds itself every 20pt during an iPad window resize. Fixed columns and an explicit card width resize cells in place, which should stop the resize shudder.
- Card previews decode off the main thread at card size and stay cached, so scrolling and resizing no longer decode full-size stored images on every render.
- The library list is filtered and sorted once per redraw instead of up to five times, and search trims its text once rather than once per bookmark. Surprise Me's enabled state stops at the first match instead of building the full candidate list.
- Link preview refresh on launch and return to the app saves once per batch instead of once per bookmark, so the library no longer redraws up to 20 times in a row. It also loads only unfinished bookmarks instead of the whole library.
- Sidebar counts come from one pass over the library instead of one pass per row.
- New link previews are stored as JPEG (quality 0.8) instead of PNG, which is usually several times smaller for photos. Previews with transparency stay PNG. Saved images are unchanged: they stay lossless PNG, since share and export hand them back as stored. Existing previews are not converted.

#### Changed — 2026-10-29

- Cards no longer reserve a second title line at accessibility text sizes (one-column grid), which removes the gap between title and subtitle.
- Add Link, Edit, Get Info, and the snippet editor share one collection picker. At accessibility sizes it stacks the label over a flush-leading menu instead of the system row's indented wrap.
- The snippet source field uses a short "Source link" placeholder at accessibility sizes, so it no longer shrinks.
- The dark-mode editor accessibility test now submits its search so the keyboard does not cover context-menu items. Both accessibility UI tests pass.
- Add Link focuses its address field when it opens and uses the URL keyboard, with autocapitalization and autocorrection off. Return saves when the field has text.
- Select/Done moves from its own row under the large title into the library toolbar, next to Add.
- The Select-mode action bar (Favorite, Unfavorite, Move, Share, Delete) now sits on a floating material capsule instead of directly over the cards.
- Get Info shows the bookmark's preview image at the top, using the same cached thumbnail as the card. Snippets and links without a preview skip it.
- Left as is: the "Search bookmarks" placeholder and toolbar Cancel/Save do not scale at accessibility sizes. See [the decision](DECISIONS.md#2026-10-29-system-bars-keep-system-sizing-at-accessibility-text-sizes).

#### Changed — 2026-10-26

- Added subtle card shadows and refined the native sidebar with accent-colored icons and section spacing.

### 1.0.2 — 2026-11-02 (iOS; build 13 approved by App Review on 2026-11-03)

- Settings has a "Tucked for Life" section while locked: **Unlock Tucked for Life** opens the paywall and **Restore Purchases** works without hitting the limit first. Unlocked users still see the badge.
- The Share sheet at the free limit explains it in plain text instead of a red error, and hides Save and Retry, which cannot succeed there. Mac keeps its Open Tucked and Cancel buttons.
- Settings → About links to the Privacy Policy, Support, and the Low Effort Apps website.
- Includes the 1.0.1 free-cap change. Device-checked on iPhone: Settings row, paywall, sandbox purchase, Restore, and a saved link after unlock.

### 1.0.1 — 2026-10-31 (iOS hotfix, build 12)

- The free ten-bookmark cap applies only after the App Store returns Tucked for Life. Until then the app and the Share extension save without a limit. The app records the answer in the app group, and the extension reads it from there. An empty catalog answer lifts the cap; a failed lookup (offline) keeps the last answer. Bookmarks saved past ten while the product was unavailable are kept. When the product loads, only new saves past ten reach the paywall, and existing items can still be edited and re-shared.
- Version 1.0.1 (12). The live iOS build 11 has the same source as build 10 (no Settings About links).

### 1.0 fixes before 1.0.1 (builds 10 and 11, iOS)

#### Fixed — 2026-10-24 (in TestFlight 1.0 (10); device acceptance pending)

- Re-sharing keeps saved titles, organization, and previews. Interactive Share loads existing choices; explicit None/off still applies. Suggested names no longer mark metadata complete.
- iOS Share offers Retry when it cannot read an already-saved link. Retry reads the saved values again before it saves, so the form's defaults never clear them.
- Accessibility text sizes use full-width cards. The link editor applies its minimum width only on Mac. Mac failure messages scroll; free-limit failures offer Open Tucked and Cancel.
- Mac menu Share uses the selected link, image, or snippet. Missing images show an image error; stale selection disables commands. Extension paywall values and test deployment floors are explicit.
- Mac Bookmark menu commands act on the item last clicked, focused, or used with Edit or Get Info. The card under the pointer no longer becomes the target.

#### Added — 2026-10-24

- TestFlight 1.0 (10) from `a17ab86` is available internally on iPhone and native Mac with the Release paywall enabled. Both builds are `VALID` and In Beta Testing in the internal group, with What to Test and export compliance saved. Not attached to an App Store version or submitted. See [the matrix](docs/superpowers/archive/cloudkit-device-matrix.md#testflight-candidate--2026-10-24).

#### Changed — 2026-10-24

- UI-test launches without `-storekit-audit` no longer query StoreKit, so a Mac that owns Tucked cannot unlock the test library. The Mac StoreKit audit cannot run on a Mac whose Apple Account owns Tucked for Life.
- Added a [first-time tester checklist](docs/superpowers/archive/2026-10-24-testflight-fresh-tester-checklist.md) for the next TestFlight build.

#### Fixed — 2026-10-23

- Verified lifetime purchases unlock the active Mac app before transaction completion. Ownership checks survive product-catalog failures; successful purchase, approval, and restore clear obsolete errors and close the paywall.
- JSON import checks reconciled capacity before changing data. Duplicate-only updates remain free, rejected imports preserve collections and pending edits, and sync duplicates cannot hide new growth past ten.

- Mac Share ▸ "Save to Tucked" no longer fails silently. The Mac share view was created with a zero-size frame, so nothing the extension showed was visible and Safari only dimmed. The view now has a 360 x 200 frame, and the failure card appears with its title, message, Cancel, and Retry.
- Mac share failure screens use a plain-stack `MacShareFailureView` that fits the fixed frame. The iOS `ShareStoreFailureView` is unchanged.
- The Mac Share controller applies one window background where it hosts SwiftUI content.

#### Added — 2026-10-23

- Draft spec and full-send plan scope the remaining bug block. No app changes or device-gate completion are claimed.
- TestFlight 1.0 (9) from `f34b8c6` is available internally on iPhone and native Mac with the Release paywall enabled. Five validated JSON fixtures cover capacity, duplicate updates, rejection without mutations, and unlocked expansion.
- Release audit adds gate, import, StoreKit, and UI regression coverage. Confirmed defects and submission gaps are recorded in [the branch audit](docs/superpowers/archive/2026-10-23-branch-paywall-audit.md). The initial audit preceded the approved fixes above.
- Share diagnostics: a `ShareSave` log category. `ShareStorageDiagnostics.logSummary` logs the error domain and code down the underlying-error chain. The full error is logged as private. A notice records when the free-bookmark limit blocks a save. Item type identifiers are logged when a share holds nothing to save. A "Share view appeared" entry logs the view and window frames.
- Unit tests for the free-limit failure and `logSummary`.

#### Added — 2026-10-15

- Tucked for Life paywall: save 10 active bookmarks free, then unlock unlimited links, images, and snippets with a $4.99 lifetime non-consumable purchase (`com.loweffortapps.BookmarkCollections.tuckedforlife`). Existing bookmarks, export, and deletion remain free.
- Paywall lists an "independent developer" support row and a footnote that existing bookmarks stay put.
- `Tucked Beta` bypasses monetization for ordinary TestFlight builds. `Tucked Release` enables the paywall for release and sandbox-purchase testing.
- `Tucked.storekit` local configuration for purchase testing.
- Settings shows a "Tucked for Life" seal row at the top once the purchase is unlocked.

---

### 1.0 — 2026-10-14

#### Added

- Universal SwiftUI bookmark library for iPhone, iPad, and Mac.
- Local-first SwiftData storage with private CloudKit mirroring.
- Share Extension with immediate validated URL saving through the shared App Group.
- Visual preview cards, Favorites, single-membership Collections, search, sorting, drag-and-drop, context menus, and bulk actions.
- Recently Deleted with restore, confirmed permanent deletion, and 30-day purge behavior.
- Link metadata enrichment with durable URL fallback when metadata fails.
- UTF-8 text import, portable HTML export, and versioned JSON backup/restore.
- Settings with honest iCloud account availability and import/export summaries.
- Native macOS commands, keyboard focus behavior, semantic accessibility labels, and adaptive light/dark Dynamic Type layouts.
- Duplicate reconciliation for independently saved normalized URLs after CloudKit merges.
- New Tucked app icon: a curious star peeking from a pocket in the Dusk Candy palette.
- Get Info panel on the bookmark context menu (URL, title, collection, favorite, added/modified dates).
- Save images and screenshots via the Share Sheet; new Images and Links sidebar filters; full-screen image viewer.
- Sidebar shows item counts for All Items, Images, Links, Favorites, and each collection.
- Forgotten library destination: never-opened items older than 30 days.
- Surprise me toolbar action: opens a random item from the current visible set.
- Track `lastOpenedAt` when opening links or the image viewer; include it in JSON backups.
- Text snippets: a third bookmark kind holding a piece of text with an optional source link, its own Snippets sidebar destination, a text-excerpt card, and Copy Text. Search matches snippet bodies.
- JSON backup carries snippets under a top-level `snippets` key. A backup written before this change still restores.
- `File ▸ Add Images…` on macOS adds images from a file picker rather than only through the Share menu.

#### Changed — 2026-08-12

- Removed the in-app accent picker and custom sidebar pills. Tint and
  sidebar selection now follow the system (macOS system accent; iOS
  default blue).

#### Fixed — 2026-09-21

- Link previews recover after a temporary metadata failure. A failed fetch now
  retries after one hour instead of staying blank forever. New saves are always
  fetched before old failures. A metadata fetch that returns no image no longer
  erases a preview that is already stored.
- Fixed blank link previews and domain-only titles on Mac. The sandboxed Mac app
  had outgoing network access disabled, so it could not fetch any link metadata.
  The app target now enables outgoing network connections, matching the Share
  Extension.

#### Fixed — 2026-08-29

- Share-extension storage failures now show a clear recovery step and log the
  underlying local error instead of showing an unexplained Retry action.
- Fixed the macOS application menu name. It used `CFBundleName`, which still
  expanded to the internal `BookmarkCollections` target name despite the
  display name already being Tucked.
- Fixed the multi-select bottom bar's action labels wrapping into a
  letter-stack ("Fa/vo/rit/e") under space pressure — switched to icon-only
  buttons, spread full-width with `Spacer()`s, with the surrounding
  background removed (see DECISIONS.md, 2026-08-29).

#### Fixed — 2026-08-30

- Renamed the packaged app product to `Tucked.app` while keeping the internal
  target, bundle identifier, and Swift module names unchanged. macOS
  TestFlight installs now use Tucked in Applications and Launchpad instead of
  the internal `BookmarkCollections` name.

#### Fixed — 2026-07-25

- Fixed the Mac never actually installing. `scripts/install-all-devices.sh`
  built the Mac app and launched it in place out of `build/DerivedData`, so the
  only copy lived in a build directory that the next rebuild, macOS UI test run,
  or `scripts/reset-ui-tests.sh` deleted — the app stopped running with nothing
  left to relaunch, and Spotlight had no installed app to find. The Mac now
  installs to `/Applications/Tucked.app` via `scripts/install-mac.sh`, which the
  combined script calls. iPhone and iPad installs are unchanged.
- Installed the Mac app as `Tucked.app` rather than `BookmarkCollections.app`.
  Finder and Spotlight match applications on the bundle's file name, not
  `CFBundleDisplayName`, so searching "Tucked" previously found nothing.
- Scoped `scripts/reset-ui-tests.sh`'s `pkill` pattern to DerivedData paths so
  resetting the UI suite can no longer kill the installed `/Applications` copy.

#### Added — 2026-07-23

- Added Save to Tucked to macOS Share menus using the existing multiplatform Share extension, with link, text-link, and image capture.

#### Changed — 2026-07-23

- Changed the macOS **Save to Tucked** Share action to Quick Save: shared
  links and images now save immediately with no collection and Favorite off,
  avoiding the nested Collection menu inside Safari's Share surface. The
  interactive iPhone and iPad Share Sheet is unchanged.

#### Added — 2026-07-19

- Curated 7-swatch accent palette (Grape, Coral, Amber, Cherry, Fern, Teal, Graphite), each a `{dark, light}` hex pair resolved per OS appearance via dynamic NSColor/UIColor (`AppAccent.swift`). Swatch key stored in `@AppStorage("accentKey")` (default Grape) and applied as `.tint` at the app root; sidebar counts now use `.tint` instead of `.secondary`. New `AccentPickerView` sheet (swatch grid, tuned-for-both-themes footnote, preview rows) reachable from a new Appearance section in Settings.
- Custom sidebar selection styling: the selected row now draws a soft accent pill (accent at 0.16 opacity, rounded rect) plus a 3pt left accent capsule bar via `listRowBackground`; row icons and counts render in the resolved `AppAccent`, titles stay `.primary` (semibold when selected). Rows are plain `Button`s writing the selection binding, kept inside `List(selection:)` so `NavigationSplitView` still pushes detail on compact iPhone widths. Fixes native macOS selection painting from the compiled asset accent instead of the runtime-picked accent by owning the row background directly. Also replaced the stale blue `AccentColor` asset (#2E86FF) with the Grape pair (#8A4FE0 light / #B388FF dark). UI-test `destinationElement` helper updated to wait on Button rows.

#### Fixed — 2026-07-19

- Unified the library grid's adaptive column band across platforms. Mac and iOS/iPad previously used divergent ranges (Mac 220–320, iOS/iPad 160–260), producing a ~100pt "sawtooth" in card size as the window resized and making Mac/iPad density feel inconsistent. Both platforms now share `.adaptive(minimum: 160, maximum: 210)`; spacing stays platform-specific (14 iOS / 18 Mac). The minimum floor is held at 160 to preserve 2-column layout on iPhone SE (375pt width), so the band was narrowed by lowering the max rather than raising the min.
- Fixed a torn/cropped "window shade" artifact in the library grid during live iPadOS window resizing. `LazyVGrid` cells were retaining stale geometry mid-drag, which `BookmarkCard`'s clipped preview area then rendered against new cell bounds. The grid's `ScrollView` is now wrapped in a `GeometryReader` with a width-bucketed `.id()` that forces `LazyVGrid` to fully rebuild cells when available width crosses a ~20pt threshold, rather than relying on in-place relayout.
- Image viewer title is now inline; image cards show their added date instead of an empty domain line.
- Viewer and Get Info sheet minimum-size frames are macOS-only; they previously forced content wider than iPhone screens, clipping toolbars. Convention going forward: min-size frames on sheets belong in `#if os(macOS)`.
- Mac Settings sheet now uses grouped form style with a larger frame (520x480, was 440x360) so sections aren't cramped.
- Bookmark menu Share sheet now has an explicit Cancel toolbar button, so the window can be dismissed without Force Quit.
- App display name now reads "Tucked" and the Share Extension reads "Save to Tucked" on device home screens; both `Info.plist` files still had the pre-rename names ("Bookmarked Bookmarks" / "Save to Bookmark Collections") hardcoded, which silently overrode the `INFOPLIST_KEY_CFBundleDisplayName` build setting since both targets have `GENERATE_INFOPLIST_FILE = NO`. Removed the now-dead, mismatched build setting from `project.pbxproj` rather than leaving it as misleading cruft.

#### Verification

- Fresh 2026-07-23 verification: 52 unit tests and 10 UI tests pass on native macOS.
- Fresh 2026-07-23 iPhone 17 Pro simulator regression: the focused 14-test `ShareCaptureModelTests` suite passes. The complete iPhone simulator unit and UI suites were not rerun for the macOS Share extension work.
- Earlier, pre-2026-07-23 full-suite iPhone simulator results recorded 47 unit tests and 10 UI tests passing.
- Signed iOS app and Share Extension build and validate with matching App Group and CloudKit entitlements.
- Real-device CloudKit, Production schema, and TestFlight checks remain release gates; see `docs/verification/cloudkit-device-matrix.md`.
