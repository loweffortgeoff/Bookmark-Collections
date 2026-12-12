# Tucked TODO

Next holds the agreed work queue. Deferred holds work with a soft target date. Backlog holds unscheduled work. Watch List items move only when their stated trigger occurs. Canceled items need a new product decision before they return.

Start here for current work; [decisions](DECISIONS.md), [change history](CHANGELOG.md), and the [device matrix](docs/superpowers/archive/cloudkit-device-matrix.md) explain why, what landed, and what still needs verification. If TODO and changelog disagree, TODO is the queue authority.

## Next

### v1.3 — Visual tuck and image import (after v1.2.0)

Approved 2026-11-27 in the Backlog triage ([decision](DECISIONS.md#2026-11-27-backlog-triage-after-v113)). One product bet: save what you *saw*. Collection icon polish (2026-12-08) and Visual tuck OCR (2026-12-11) add two optional persisted fields (`BookmarkCollection.symbolName: String? = nil` and `Bookmark.recognizedText: String? = nil`), so v1.3 will need one additive CloudKit Production schema deploy before release ([collection icon decision](DECISIONS.md#2026-12-08-store-collection-sf-symbol-on-bookmarkcollection), [OCR decision](DECISIONS.md#2026-12-11-store-ocr-text-on-bookmarkrecognizedtext)).

Scope set 2026-12-11 ([decision](DECISIONS.md#2026-12-11-v130-scope)). [Spec](docs/superpowers/specs/2026-12-11-v1.3.0-spec.md) and [plan](docs/superpowers/plans/2026-12-11-v1.3.0.md): six chapters, one session each. Settings, then image capture, visual tuck, list view, image backup, and last an iPad pass with merge prep. Start each session at the plan's next unchecked task.

- [x] **Make Settings easy to find** (Chapter 1; done 2026-12-11, on `dev/v1.3.0`). A gear in the sidebar on every platform, and Settings… ⌘, in the Mac app menu. ⌘, also works after the window is closed. On iPad and Mac, Settings left the + menu; it stays there on iPhone. Checked on the MacBook (macOS 27.2, iOS 27.2 simulator): focused tests pass on iPhone and Mac, plus dark captures of the Mac, iPhone, iPad and iPhone-at-largest-text sidebars. Not checked: the Mac sidebar footer on macOS 15–25 (no such Mac here).
- [x] **Retire Offshoots from We Also Make** (Chapter 1; done 2026-12-11, on `dev/v1.3.0`). We Also Make lists four apps. The Offshoots icon asset is deleted (Geoff said yes, 2026-12-11).
- [x] **iPad: fix the Settings UI test's scrolling** (done 2026-12-11, Chapter 6). It was a test problem: on the iPad Pro 13-inch (M5) simulator, iOS 27.2, the sync rows sat below the fold of the short form sheet. The test now scrolls to each one. Passes on iPad and iPhone. Original note: `testSettingsExposesImportExportAndICloudStatus` fails on the iPad Pro 11-inch (M5) simulator, iOS 27.2. Settings opens, but the test cannot scroll the Settings sheet down to the iCloud sync rows. The same failure happens on the commit before the Chapter 1 work, so the Settings gear did not cause it. It is likely a test problem (swiping the app does not scroll an iPad form sheet); confirm that, then fix the test or the layout. iPhone and Mac pass.
- [ ] **Add from Clipboard in the + menu** (Chapter 2; code done 2026-12-11. The Mac path passes: copying a Finder picture saves the picture, not its icon. Still open: the iOS paste prompt on a real device, because the simulator showed no prompt under "Ask"). A copied link opens Add Link. A copied image saves as an image. Optionally files it into a collection. Copied text stays out (clipboard snippets are still canceled).
- [x] **Grid/List view** (Chapter 4; done 2026-12-11, on `dev/v1.3.0`). Moved here from the v1.4 visual refresh plan. Compact horizontal list rows (`BookmarkRow`) toggled globally via `@AppStorage("libraryViewMode")` (`grid` | `list`), using a segmented toolbar picker and **View ▸ as Grid ⌘1 / as List ⌘2** on Mac and a **View** picker in the Sort menu on iOS/iPadOS. Keeps full grid parity (context menu, selection bar, drop target, focus highlight, visual-only hover, and XXXL stacking); image rows with derived date titles show the first line of `recognizedText` when available. Verified on the MacBook (Xcode 27.2): `BookmarkRowTests`, `URLDropImportTests`, and list/card UI tests pass on iPhone 18 Pro (iOS 27.2) and macOS; both schemes build; Light/Dark, XXXL, and iPad narrow-resize captures reviewed; Geoff approved look and feel across iPhone, iPad, and Mac (2026-12-11).
- [ ] **Release-pass handoff for v1.3.0** (written 2026-12-11, Chapter 6). For the release pass to pick up:
  - Deploy the CloudKit Production schema for `BookmarkCollection.symbolName` and `Bookmark.recognizedText` before the App Store build. Check sync on TestFlight.
  - What's New themes (spec §12): searchable screenshots, Photos import and drop, list view, image backups, Settings in reach, and the refreshed look. The Offshoots removal needs no copy.
  - v1.2 (already live) refuses a version 2 JSON backup with a generic error (about "The operation couldn't be completed"). The clearer message is only in 1.3. Consider a line in the notes if backups move between devices on different versions.
  - Still open on a real device: the iOS paste prompt for Add from Clipboard under "Ask" (one prompt, not several). See the Add from Clipboard item above.
  - Known limits filed to Backlog: grid scroll reset on sidebar collapse (iPad), and large-library import/export memory and speed.
  - The merge to `main` and the push are Geoff's calls.
  - Full suites on `c672950` (2026-12-11, Mac mini, Xcode 27.2; iPhone 18 Pro on iOS 27.2): `BookmarkCollections` iOS 463 tests, 0 failures, 17 skipped; macOS 469, 0 failures, 17 skipped; `Tucked Audit` iOS 463, 0 failures, 1 skipped. Skips match the expected 16 unit and 1 UI. An earlier `Tucked Audit` run on `5519492` failed `StorefrontAuditTests` once with "Local StoreKit history did not clear" (known leftover StoreKit state); the final run passed.
- [x] **Proctored iPad pass** (Chapter 6; done 2026-12-11). Geoff ran it on an iPad mini, iPadOS 27.2.1, with touch and a mouse, at `f663322`. Outcome **A2, iPadOS platform behavior**: when a Stage Manager window grows, Tucked, Settings and Files all stretch the same way, and Files is the worst. Tucked cards resize in place with no stale sizes. The Safari address-bar link drop and ⌘⌫ with the pointer on another card pass. Not all checks passed: mid-scroll resize fails (below), scroll smoothness was not compared with Files or Settings, and the 2026-11-04 baseline recording was not compared (not found on the Mac mini). Gemini 4 Neon reviewed the five recordings; Claude confirmed the main findings in extracted frames. The 2026-11-04 iPad Pro resize Watch item is closed and removed from the Watch List: Geoff closed it on this iPad mini evidence. Reopen only if Tucked looks worse than Apple's apps on a later iPadOS ([original evidence](docs/superpowers/archive/2026-11-04-1.1.0-validation.md#ipad-pro-resize-reopened-2026-11-04)). One Tucked bug went to Backlog: the grid loses its scroll position when the sidebar collapses. Small cosmetic notes, not filed: "Bookm…" and "All Ite…" titles truncate in portrait split windows, the gear draws over the sidebar title for about one frame at the start of a resize, and Select and the search icon overlap for about 0.2 s at the search-bar width. Details in [Tucked Testing](/Users/geoffreysilva/Documents/Dev%20Workstation/The%20Notebook/Tucked%20Testing.md).

- [x] **Cards lift under the pointer (Mac and iPad)** (2026-12-08, on `dev/v1.3.0`). Bookmark cards rise a little when you point at them, so the grid feels less like a static cork board. Look only: the card under the pointer never becomes the target of a command. Geoff checked it on Mac and approved the feel. Quick actions on hover and sidebar collection previews stay unbuilt until the lift alone proves not enough ([decision](DECISIONS.md#2026-12-08-hover-lift-is-visual-only)). Not checked: whether iPad adds its own pointer highlight on top of the lift.
- [x] **Collection & item editing polish (icon picker, Info chips, Favorite star)** (2026-12-08, on `dev/v1.3.0`). Added optional `BookmarkCollection.symbolName` (default `nil`, preserved in JSON backup) and a searchable, categorized SF Symbol picker in `CollectionEditor` (`Edit Collection` / `New Collection`) with `Use Default` reset; `CollectionListView` renders custom collection symbols in the native sidebar (`Edit` context menu); `BookmarkInfoView` uses wrapping `CollectionChipPicker` icon chips and an animated `FavoriteStarButton` with VoiceOver label/value. Verified on macOS (391 unit tests, 4 card/editor UI tests, signed generic iOS build, and Light/Dark captures).
- [x] **Visual polish — Phase 1 (brand palette, cards, snippets, paywall)** (2026-12-07, on `dev/v1.3.0`). Added indigo-violet `AccentColor` and `TuckedMark` assets plus `TuckedTheme` surface tokens; redesigned `BookmarkCard` with `16pt` clipped squircle corners, hairline border, elevated shadow, off-main-thread cached `FaviconThumbnail`, frosted top-left collection pill and top-right gold Favorite star, and domain-seeded gradient fallbacks; upgraded `SnippetExcerpt` to a warm editorial quote card; added grouped canvas background to `LibraryGridView`; branded `PaywallView` with the Tucked icon and elevated feature card. Phases 2 & 3 (list/grid toggle, quick filter pills, rich detail sheet, visual collection cards, masonry) remain candidates for later update cycles if Phase 1 passes muster.
- [x] **Visual tuck (OCR / screenshot search)** (Chapter 3; done 2026-12-11, on `dev/v1.3.0`). Passed the 13-screenshot 1,200 px spike gate (**GO**, 93–99% word recall vs full-res; 91–100% under forced JPEG 0.8; table in [plan](docs/superpowers/plans/2026-12-11-v1.3.0.md#chapter-3-notes)). Added app-only Vision `ImageTextRecognizer`, synced optional `Bookmark.recognizedText` (never changes `modifiedAt`, `""` seals unscannable/text-free images), off-main-actor `ImageTextScanner` (batches of 3, cancels on background, rescans on launch/foreground/save/CloudKit import/Mac refocus), library Search + Spotlight `textContent` indexing, and Get Info **Text in Image** (selectable + Copy Text) and **Links in Image** (HTTP/HTTPS via `NSDataDetector`, bare domains upgraded to `https://`, Save as Link opens pre-filled Add Link). Verified on MacBook (Xcode 27.2): 80/80 focused unit tests on macOS and iPhone 18 Pro (iOS 27.2), both schemes build, simulator Dark and XXXL checks pass, and Geoff confirmed it working (2026-12-11). Production schema deploy and real-device CloudKit sync remain release-pass checks.
- [x] **Photos-picker in-app image import** (Chapter 2; done 2026-12-11). The + menu has Add Photos… and Add Image Files… (now on iPhone and iPad too). Untitled images get a unique title ([decision](DECISIONS.md#2026-12-11-unique-fallback-titles-for-untitled-images)).
- [x] **Drag & drop image import onto the library grid (Mac/iPad)** (Chapter 2; done 2026-12-11). Geoff checked it on the Mac: a Finder picture, a Safari site icon, a link file and a mixed drop at the free limit all work. A picture dragged from a web page saves its link ([decision](DECISIONS.md#2026-12-11-a-web-page-image-drag-saves-the-link)). Dropped non-image files stay on the link path ([decision](DECISIONS.md#2026-12-11-dropped-non-image-files-stay-on-the-link-path)).
- [x] **Image-capable backup** (Chapter 5; done 2026-12-11). JSON backup is now version 2 and includes image bookmarks with their image bytes, including images in Recently Deleted. Version 1 files still import. An older Tucked build refuses a version 2 file with its "unsupported version" message. HTML export still holds links only. No SwiftData schema change. Details in the [plan](docs/superpowers/plans/2026-12-11-v1.3.0.md#task-51-backup-v2-8). Known limits: the whole export is built in memory, so a very large image library could use a lot of memory; and it is not checked whether re-importing an equal-date image re-uploads it to CloudKit.
- [x] **Encode shared photos as JPEG/HEIC instead of PNG** (Chapter 2; done 2026-12-11). Captured images are stored as JPEG unless they have transparency, which stays PNG.

### Monitor / Unscheduled

- [ ] **Low priority, investigate: Release build window did not appear under remote launch.** On 2026-11-10 Claude launched the same build with the same `open -n … --args -ui-testing -ApplePersistenceIgnoreState YES` command from the agent session (MacBook, macOS 27.2). It happened twice. The second run had screen recording granted and a screenshot confirms it: Tucked is frontmost with its menu bar and status item, but no window opens in 20 s. The same command from Geoff's T3 terminal opens the window. Cause not known; it may be how a background agent process launches the app. Recheck only if a user sees a window-less launch.
- [ ] **When the deployment target reaches iOS 26 / macOS 26: delete the `…LegacyIntent` twins.** v1.2.0 ships each result-card intent (Find, Recent, Favorites, Forgotten, On This Day, Surprise Me) twice. The plain name has a live, tappable card. The deprecated `…LegacyIntent` draws the static card on iOS 18 / macOS 15. When the floor is 26: delete the twins and `BookmarkListOutcome.staticCard`, and remove the `if #available` around the six phrases in `TuckedShortcuts`. Background: `DECISIONS.md` 2026-11-30 (filed 2026-11-30).


Clipboard *snippet* capture still has no demonstrated gap; v1.1.3 shipped URL clipboard assist only.

## Done — v1.2.0 (2026-12-03, build 19 — Ready for Sale on iOS and macOS)

Spec for the v1.1.3 and v1.2.0 cycles: [v1.1.3 and v1.2.0 spec](docs/superpowers/specs/2026-11-23-v1.1.3-and-v1.2.0-spec.md). Both cycles keep the persisted SwiftData schema unchanged (no CloudKit Production deploy). Merged into `main` at `31cc174` (plus `fe541fa`).

- [x] **Release 1.2.0 (19)** for iOS and macOS. Archived and uploaded 2026-12-03 (MacBook Pro, macOS 27.2.1, Xcode 27.2). Both builds are `VALID` in App Store Connect with export compliance unset (`usesNonExemptEncryption: null`), not attached, and not submitted (both 1.2.0 versions are `PREPARE_FOR_SUBMISSION`). iOS `en-US` Promotional Text, What's New, and Description saved and read back (Keywords matched); macOS What's New and Description are in `ASC_LISTING.md` to paste. Remaining: answer export compliance, paste macOS copy, attach builds, and submit. (Update 2026-12-05: Ready for Sale on iOS and macOS, per Geoff, from ASC. The remaining submit steps above are closed.) (Update 2026-12-05: pasted into ASC with 1.2.0, per Geoff.)
- [x] **App Intents, App Shortcuts, and Spotlight indexing** (2026-12-03). Shipped the first Siri, Shortcuts, and Spotlight suite in the "show without opening" model (background by default for read, rediscovery, and write intents; floor stays iOS 18 / macOS 15), with typed `BookmarkAppEntity` / `CollectionAppEntity`, inline SwiftUI result snippets, Untuck rediscovery intents (`Show Forgotten`, `Surprise Me`, `On This Day`), navigation intents (`Open Collection`, `Open Bookmark`), 8 curated `AppShortcutsProvider` phrases with full Siri AI descriptions, and CoreSpotlight indexing. See [spec](docs/superpowers/specs/2026-11-23-v1.1.3-and-v1.2.0-spec.md#cycle-2--v120-siri-shortcuts--spotlight) and [engineering design](docs/superpowers/specs/2026-11-27-v1.2.0-siri-shortcuts-design.md) (2026-11-27).
  - Implemented on `dev/v1.2.0` (2026-11-29, five stops of the [plan](docs/superpowers/plans/2026-11-27-v1.2.0-siri-shortcuts.md)), merged to `main` at `31cc174` (2026-12-03). Code review done 2026-11-29 (Spotlight reindex moved off the main actor). Fixes after Geoff's review (2026-11-29): deleted-item message, dark-mode result cards, Show Forgotten and Recent Bookmarks wording. Mac checks passed (window closed, app quit, Spotlight). iPad dark-mode cards pass on the latest build (Geoff, 2026-11-29). iOS 18 / macOS 15 device checks skipped: Geoff has no device on those versions (2026-11-29). Recent Bookmarks wording in the Shortcuts editor passes (Geoff, 2026-11-29). Siri voice phrases passed on `main` (Geoff, 2026-12-03). Open Bookmark needs iOS 18.2 / macOS 15.2 (Geoff kept this limit, 2026-11-29).
  - Folded in 2026-11-30: result-card thumbnails (`c06a5c0`), tappable rows on iOS 26 / macOS 26 with deprecated `…LegacyIntent` twins (`ae80a1a`, [decision](DECISIONS.md#2026-11-30-tappable-result-cards-on-ios-26-siri-phrases-follow-them)), and the "Text <UUID>" image title fix plus repair (merge `853015a`). Checked on the iOS 27.2 simulator: link and image taps, Surprise Me from its App Shortcut, one entry per action in Shortcuts. Geoff's device pass holds on iPhone 17 Pro and iPad mini (2026-11-30). Pre-iOS 26 behavior can be checked only in a simulator. Geoff has no older device, and this Mac has no iOS 18 runtime.
  - Mac result cards (2026-12-03). On the Mac mini (macOS 27.3 beta), the list and rediscovery actions (Find, Recent, Favorites, Forgotten, On This Day, Surprise Me) showed only "Found 5 bookmarks." and Done. The Mac draws no live card from any app, so this is on Apple's side: a test live card with only the word "Hello" also drew nothing. Save, Favorite, and other static cards always worked. They draw with no frame, which made them look like dialog only. Fix: on the Mac these six now show the static card, and its rows still open the bookmark ([decision](DECISIONS.md#2026-12-03-mac-result-cards-use-the-static-card)). iPhone and iPad keep the live card. Both schemes build. Geoff confirmed all six show clickable cards on the Mac (2026-12-03), and Recent Bookmarks works from Spotlight. Apple Feedback report filed by Geoff (2026-12-03), with a screen recording and sysdiagnose.
  - Full suite on `965a3ee` (2026-12-03, Mac mini, macOS 27.3 beta, Xcode 27.2; iPhone 18 Pro clone on iOS 27.2). `BookmarkCollections`: iOS 403 tests, 0 failures, 17 skipped; macOS 407, 0 failures, 17 skipped. `Tucked Audit`: iOS 403, 0 failures, 1 skipped. On macOS the first run failed all 15 StoreKit audit tests at setup ("Local StoreKit history did not clear"); the other 392 passed. A re-run of that class passed 15/15. This branch does not change StoreKit code, so the failure is likely leftover local StoreKit state. The skips match the expected 16 unit and 1 UI. First recorded `Tucked Audit` run on macOS.
- [x] **Mac: setting to hide the menu bar item** (folded into v1.2.0, 2026-11-29; done 2026-11-29). Settings › Menu Bar › "Show Tucked in Menu Bar", on by default. The Dock icon always stays, so Tucked stays reachable; a Dock-hide option is not planned. Checked on the Mac mini (macOS 27.2): both schemes build, and a launch with the setting off shows no menu bar item. Geoff confirmed the live toggle hides and restores the item (2026-11-29).

## Done — v1.1.3 (iOS live 2026-11-27; macOS live 2026-11-28)

- [x] **Recheck iCloud push/pull side by side** (from the 2026-11-26 two-device check) — ticked 2026-11-28 (`8bbae9d`) on iPhone 17 and iPhone 17 Pro (per Geoff, 2026-12-03); date and result were not recorded.

- [x] **Release 1.1.3 (18)** for iOS and macOS. Archived and uploaded 2026-11-26 (Mac mini, macOS 27.2, Xcode 27.2). iOS ASC copy saved and read back.
  - [x] **iOS:** build 18 is VALID, export compliance reads false, attached, and live on the App Store since Nov 27, 12:15 PM ET (ASC read 2026-11-27). — 2026-11-27
  - [x] **macOS:** 1.1.3 approved and auto-released (approval email, reported by Geoff). — 2026-11-28

Implemented on `dev/v1.1.3` (2026-11-26, MacBook Pro, macOS 27.2, Xcode 27.2). Merged into `main` at `f9839f5` (2026-11-26, Mac mini); both schemes and macOS build on the merge. All real-device checks from the plan's release checklist passed (Geoff, 2026-11-26).

- [x] **F20, image viewer panning while zoomed** (2026-11-26). Clamped panning above `1×`, re-centering at `1×`, re-clamp on resize, no sheet dismissal while zoomed; the image still decodes once. Simulator: a 900-point pan stays clamped and downward drags while zoomed keep the sheet open (iPhone 18 Pro, iOS 27.2).
  - [x] Real device: portrait and landscape images, pinch `1×–8×`, rotate or resize while zoomed (iPhone, iPad, Mac). Passed (Geoff, 2026-11-26).
- [x] **F22, URL drag-and-drop fixes** (2026-11-26). Drops land on an empty library, new links join the open collection, saved links keep their organization, Finder file URLs are skipped silently, other invalid URLs are reported in a "Links Dropped" summary, and a free-limit stop keeps saved links.
  - [x] Mac (Geoff, 2026-11-26, Mac mini, macOS 27.2, Release build of `dev/v1.1.3`): page links save into the open collection; a `mailto:` link opens the "Links Dropped" summary; Finder files are skipped with no message; a Finder `.webloc` plus an image saves the link and skips the image; the Safari address bar saves after the fix below.
  - [x] iPad: drag valid, invalid, mixed, and Files batches. All four pass (Geoff, 2026-11-26, build of `dev/v1.1.3` with `516d76f`).
  - [x] **Safari address-bar drop saved nothing** (found and fixed 2026-11-26, Mac mini). The green + showed, but nothing saved and no summary opened. Cause: on macOS, SwiftUI delivers Safari's address-bar drag (`public.url` plus a promised `.webloc` file) as an item with no types; `dropDestination(for: URL.self)` produced an empty list (Apple side; diagnosed with temporary drop logging). Fix (our code): the drop now uses `onDrop(of: [.url])`, reads `public.url` from each item, and on macOS falls back to the drag pasteboard when no item carries a URL. A dropped `.webloc` file is also read for its link (`testDropReadsLinkFromSafariWeblocFile`). Verified on the Mac: the address-bar drop saved `twit.tv/episodes/reviews` into Test.
- [x] **Low priority, verify only: paywall under test launch arguments** (2026-11-26). Not a bug. With the local StoreKit configuration (`Tucked Audit`), the paywall shows `$4.99` and Unlock is enabled under `-free-limit 0`; `StorefrontAuditTests` 15/15 and `PaywallFlowAuditTests` 5/5 pass on iPhone 18 Pro (iOS 27.2). Without `-storekit-audit`, UI tests skip StoreKit by design, which disables Unlock. The headline stays static (Geoff, 2026-11-23).
- [x] **Capture-time "Already tucked" notice** (2026-11-26). Add Link shows the notice with View (focuses the exact card by row); the iOS Share Sheet shows it with no View button. Pickers stay blank (Q2).
  - [x] Real device: Safari Share Sheet re-share on iPhone and iPad. (Geoff, 2026-11-26)
- [x] **Clipboard URL assist** (2026-11-26). macOS Add Link pre-fills a copied URL (selected); the menu bar adds "Save Link from Clipboard"; iOS Add Link shows a PasteButton row only for a probable URL.
  - [x] macOS: no paste prompt before the clipboard read (Geoff, 2026-11-26, Mac mini, Debug build of `dev/v1.1.3`).
  - [x] Real iPhone: no paste banner with plain text, image, or empty clipboard. (Geoff, 2026-11-26)
- [x] **iOS/iPadOS Home Screen Quick Actions** (2026-11-26). Simulator: all four show; cold-launch New Snippet and warm Save from Clipboard route correctly.
  - [x] **Save from Clipboard pre-fill** (Geoff, 2026-11-26, iPhone 17 Pro, iOS 27.3, Debug build): iOS shows "Tucked would like to paste from Safari"; after Allow Paste, Add Link opens with the copied URL, and the Already-tucked notice appears for a saved link. The empty field seen on the iPhone 18 Pro simulator (iOS 27.2) is simulator-only.
  - [x] Pre-filled address is not selected on iOS (cursor at the end). Geoff, 2026-11-26: not an issue; no change.
  - [x] Real device: all four from cold launch and warm resume; dropped while a draft, paywall, or drop summary is open. (Geoff, 2026-11-26)
- [x] **Settings: We Also Make section** (2026-11-26). Five live apps, Tucked excluded, IDs checked against the App Store lookup (Weather in Words `6806063498`; `6760272161` returns nothing). About adds Version and Rate & Review (Q5).
  - [x] Visual: light and dark icons, XXXL text; tap each row to open the App Store. (Geoff, 2026-11-26)
- [x] **Settings: visible device-observed iCloud sync timestamps** (2026-11-26). Precondition met: SwiftData delivers `NSPersistentCloudKitContainer.eventChangedNotification` on macOS 27.2 (MacBook Pro) and iOS 27.3 (iPhone 17 Pro), Debug builds, CloudKit Development. Both devices stored real push and pull dates.
  - [x] Two-device check (Geoff, 2026-11-26): push and pull appear to work. Hard to read side by side because his devices run different app builds; the recheck is closed; see Done, "Recheck iCloud push/pull side by side" (ticked 2026-11-28, `8bbae9d`).
- [x] **Settings: manual "Check for Broken Links" sweep** (2026-11-26). Library Data entry (Q6); ephemeral review sheet; 8 deterministic checker tests.
  - [x] Real network: a real `404`, an unreachable domain, a bot-walled site, Cancel mid-sweep, Airplane Mode, Open in Browser, single and Move All soft-delete. Simulator (2026-11-26): a sweep of the seeded library finished, found real 404s, skipped the image and snippet, and one soft-delete removed its row.
    - Device (Geoff, 2026-11-26, iPhone, Debug build): all checks pass. httpbin `404` and `410` and a `.invalid` host are listed; `403`, `429`, `503`, and slow `delay/8` links are skipped. Cancel mid-sweep, Airplane Mode (offline screen, Retry), Open, single Delete, Move All, and restore from Recently Deleted work. Open shows a blank page for the httpbin links because they return an empty body (expected).
- [x] **Branch verification** (2026-11-26, MacBook Pro). All four suites pass with 0 failures: macOS unit 318 (16 skipped), iOS unit 309 (16 skipped), macOS UI 20 (1 skipped), iOS UI 20 (1 skipped), iPhone 18 Pro on iOS 27.2. The skips are the StoreKit audit tests (they run under `Tucked Audit`) and the screenshot seed. Both schemes build for iOS Simulator and macOS, and a signed generic iOS build passes. A fresh whole-branch review found three broken-link sweep defects; all three are fixed with tests (`4457b3a`). The unit counts were taken before the fix commit added 5 tests, except macOS unit (318), which was rerun after it.
  - [x] **Pre-merge rerun** (2026-11-26, Mac mini, macOS 27.2, Xcode 27.2, at `9575aba`). All four suites pass with 0 failures: iOS unit 318 (16 skipped), iOS UI 20 (1 skipped) on iPhone 18 Pro, iOS 27.2; macOS unit 322 (16 skipped), macOS UI 20 (1 skipped). Skips are the expected ones. A fresh review of the five later code commits (`86429ba`, `faf6dd0`, `2a28f1a`, `e296bed`, `516d76f`) found no blockers. Nits, not fixed: "Moved 1 links" has no plural form; a drop that saves nothing still reports accepted. Rate & Review on macOS: the `https` link opened the Mac App Store product page without the review sheet; it now uses `macappstore://`, which opens Write a Review (Mac mini, macOS 27.2, checked with `open`; `AboutLinksTests` 4/4 on macOS and iOS).
- [x] **Review follow-ups (decide before release).** All decided (2026-11-26).
  - [x] Rate & Review opens the App Store write-review page instead of `requestReview()`, which the system limits to about three prompts a year (Geoff approved, 2026-11-26).
  - [x] After Move All, the review sheet now says "Moved N links to Recently Deleted" instead of "All checked links look reachable" (2026-11-26).
  - [x] `http://` bookmarks fail App Transport Security, so the sweep reports them as "couldn't be confirmed". Geoff, 2026-11-26: acceptable; no change.
  - [x] Sheets opened inside Settings close when a Quick Action or menu bar request arrives. Geoff, 2026-11-26: accepted; it needs a deliberate action and loses no data.
  - [x] A HEAD 404/410 is now confirmed with a ranged GET before the link is flagged (2026-11-26).
  - [x] Pinch while already zoomed works on a device (Geoff, 2026-11-26).
  - [x] iOS Paste row can appear for prose that contains a URL; Paste then does nothing. Geoff, 2026-11-26: accepted (rare; does not affect snippets).

## Done — v1.1.2 (live; confirmed 2026-11-20)

- [x] **Release 1.1.2 (17)** (live on iOS and macOS, confirmed by Geoff 2026-11-20). Uploaded 2026-11-18; export compliance and submission completed. App Store Connect was not queried directly. Tag `v1.1.2-build17` is on origin at `f707290`.

- [x] **F23, export cleanup** (2026-11-18). Export files are named "Tucked Bookmarks.html" and "Tucked Backup.json"; the HTML title reads "Tucked Bookmarks". A Library Data footer says HTML holds links, JSON holds links and snippets, and image bookmarks are not exported. Image-capable backup and HTML import remain Backlog scope.
- [x] **Sort by last opened** (2026-11-18). New "Last Opened" option in the Sort menu. Default (descending) shows the most recently opened first; never-opened items come last. UI only: uses the existing synced `lastOpenedAt` field.

## Done — v1.1.1 (live 2026-11-11)

- [x] **Release 1.1.1 (16)** (live 2026-11-11). iOS and macOS 1.1.1 are live in the App Store. iOS: App Store Connect reads `READY_FOR_DISTRIBUTION` (read 2026-11-11). macOS: live per Geoff; the App Store Connect connector reads iOS versions only. Export compliance is answered: both build 16 records report no non-exempt encryption. Tag `v1.1.1-build16` is on origin at `c22a8d7`. The shipped What's New says the backup-conflict fix is "On Mac", but the fix applies on iOS and macOS — see [change history](CHANGELOG.md#111--2026-11-10-ios-and-macos-build-16--live-2026-11-11).

**Release context (2026-11-07):** Geoff confirms 1.1.0 is live on iOS and macOS. The release/submission task is closed.

- [x] **Review-fix acceptance for the 1.1.1 candidate.** Open [the plan handoff](docs/superpowers/archive/2026-11-09-adversarial-review-fixes.md#after-chapter-4--next-session). Visual checks and Mac menu bar checks passed 2026-11-10. No Chapter 5 is planned.
  - [x] **Acceptance for 1.1.1 (16)** (2026-11-10): Geoff reports all six checks pass on real hardware — restore dates and Last Opened, kind-conflict preservation and reporting, text-import collection and Favorite, edited-title survival, paywall price, and a live Safari share. Device models, OS versions, and an evidence folder were not supplied. Locally installed Release builds use the Development CloudKit environment, so Production sync stays a TestFlight check. The signed iOS Release build passes and both products read 1.1.1 (16). [Record](docs/superpowers/archive/cloudkit-device-matrix.md#candidate-acceptance--111-16--2026-11-10).
  - [x] Import-summary Unlock row (2026-11-10): pass, light and dark. A text import stopped at the free limit after 1 of 3 links; header, Unlock row, and footer show; Unlock opens the paywall; All Items 7 → 8. iPhone 18 Pro, **iOS 27.2** (MacBook has no iOS 27.0 runtime), `93431c8`. Evidence: `~/Documents/Dev Workstation/Visual Verification/Tucked/2026-11-10-review-fix-acceptance/`.
  - [x] Image-viewer zoom (2026-11-10): pass. Pinch to 3x, pinch-out clamps at 1x, double-tap 1x ↔ 2x. Not checked: the 8x cap, and sharpness (the seeded image is a solid color). Panning is still F20 in Backlog. Same device and evidence folder. Files `zoom-3` and `zoom-4` are from a bad double-tap input and show no change; `zoom-6` and `zoom-7` are the valid double-tap results.
  - [x] Chapter 2 staged two-device purge/restore check (2026-11-10): Geoff reports pass on iPhone 17 and iPhone 17 Pro, Build 15 / `126b913`; restored link appears in `Dev Work` on both. [Evidence](docs/superpowers/archive/cloudkit-device-matrix.md#chapter-2-purgerestore--2026-11-09).
  - [x] **Check the remaining Mac menu bar items** on a Release build (2026-11-10): all pass. Links and Images items, Open Tucked with the window already open, Dock-click reopen, light mode, and window close keeps Tucked running. Geoff ran them at the MacBook (macOS 27.2) on a local Release build of `main` at `93431c8`, the 1.1.1 candidate. Rows are in the [1.1.0 validation](docs/superpowers/archive/2026-11-04-1.1.0-validation.md#a-local-checks-claude-no-upload).

- [x] **Implement the approved 2026-11-09 review-fix Chapters 1–4.** All approved code is merged into `main` and pushed. Deferred findings remain in Backlog and Watch List. See the [plan](docs/superpowers/archive/2026-11-09-adversarial-review-fixes.md).
  - [x] Chapter 1, data loss: built and reviewed on `fix/review-data-loss` (2026-11-09). Mac unit suite passed 213 tests (13 skipped); Mac UI suite passed 17 tests (1 skipped), both with zero failures on Mac mini, macOS 27.2, Xcode 27.2. Merged to `main` at `411b8e8` with Geoff’s authorization on 2026-11-09.
  - [x] Chapter 2, previews, purge, purchase: implemented on `fix/review-enrichment-purchase`; final review passed; failure, no-product paywall, and live-preview visuals passed. Merged to `main` at `bffbf0b` with Geoff’s authorization on 2026-11-10, after all four full suites passed at that commit (Mac unit 254, Mac UI 17, iPhone unit 250, iPhone UI 18; zero failures). See [verification](docs/superpowers/archive/2026-11-09-review-chapter2.md).
    - [x] Task 2.1 (2026-11-09) implementation and review correction: one pending record per task, separate failed retries, and stale-result/deletion guards. Focused iPhone verification is in the task report; live preview confirmation and full suites pass; the final URL guard passes 30 metadata tests on both platforms.
    - [x] Task 2.2 (2026-11-09): activation purges expired deletions after reconciliation; the F17 newer-date import safeguard was brought forward into Chapter 2. All 58 focused import/purge tests and both simulator builds pass; the [two-device purge/restore check](docs/superpowers/archive/cloudkit-device-matrix.md#chapter-2-purgerestore--2026-11-09) passed per Geoff on 2026-11-10.
    - [x] Task 2.3 (2026-11-09): the paywall retries missing products and shows only a StoreKit price. All 28 focused audit tests pass with zero skips; ordinary UI-test isolation is preserved. No-product layout and full suites pass; product loading has local audit coverage.
    - [x] Task 2.4 (2026-11-09): show library-open recovery text and Support without a fallback store. All 13 container tests, both simulator schemes, and the native Mac build pass. Failure/success visuals, full suites, and final review pass.
  - [x] Chapter 3, UI traps: built and reviewed on `fix/review-ui-traps`, `456b450`..`db57eeb` (2026-11-10). Merged to `main` at `bf083a4` with Geoff’s authorization on 2026-11-10. All four full suites pass at `db57eeb` on Mac mini, macOS 27.2, Xcode 27.2 (Mac unit 261, Mac UI 19, iPhone unit 257, iPhone UI 19; zero failures). Visual checks of the import-summary Unlock row and the image viewer came later, in the acceptance run above.
    - [x] Task 3.1 (2026-11-10): the card menu no longer force-unwraps the share URL (F11).
    - [x] Task 3.2 (2026-11-10): selection mode ends when the destination changes; bulk Share is disabled with no web address selected (F12, F19).
    - [x] Task 3.3 (2026-11-10): Add Link and text import accept an address typed with no scheme (F13).
    - [x] Task 3.4 (2026-11-10): the paywall, menu commands, and menu bar requests no longer discard an editor draft (F14). F16 confirmed and closed with a Mac UI test.
    - [x] Task 3.5 (2026-11-10): text and image imports that stop at the free limit report what was saved (F18).
    - [x] Task 3.6 (2026-11-10): the image viewer decodes once (F20).
  - [x] Chapter 4 F17 policy (2026-11-10): Geoff chose to preserve an existing image or snippet when a backup link has the same ID; skip the incoming link and report the conflict.
  - [x] Chapter 4 F17/F21 (2026-11-10): built on `dev/chapter4-import-edit-dates` (`aedc0c1`, `92cb26a`), merged to `main` at `72b8260` with Geoff’s approval. Incoming link ID conflicts preserve images/snippets, opens/metadata fetches preserve Date Modified, and restore keeps the latest Last Opened. Final Mac unit/UI 270/19 and iPhone unit/UI 266/19 cases, zero failures; 15 unit and one UI audit skip per platform. Signed iOS and both simulator scheme builds pass; review follow-up fixed. [Evidence](docs/superpowers/archive/2026-11-10-review-chapter4.md).

## Done — v1.1.0 (merged to `main` 2026-11-06)

Older completed work is under [Done](#done) at the end of this file.

- [x] **Release 1.1.0 (15).** Uploaded for iOS and macOS on 2026-11-06; Geoff confirms both versions are live on 2026-11-07. This closes the earlier processing, copy, and submission follow-up; no App Store Connect checks were repeated in this reconciliation. The remaining Mac menu bar checks passed on 2026-11-10 (see the 1.1.1 Done section).

- [x] Reconcile current `main` into `dev/visual-polish`, preserving both iOS hotfixes and resolving the committed TODO conflict markers (2026-11-03). Signed iOS build and Mac/iPhone unit suites pass. UI failures were resolved during completed polish acceptance below.
- [x] Finish polish acceptance (2026-11-03). Geoff confirms Step 2 testing and verification complete. Share diagnosis is complete below. Step 4 highlighted-text capture is closed after Geoff confirmed iOS and Mac sharing on 2026-11-03. Step 5, the Mac menu bar helper, is built and verified locally on 2026-11-04.
- [x] Check Mac light/dark grid, selection, preview Info, editors, Settings, and paywall. Check iPhone standard/maximum text in both modes. Fix selection overflow, Collections wrapping, and Mac Info margins (2026-11-03).
- [x] Fix large-text sidebar word breaks (2026-11-03). Icons and counts stack above full-width titles with reduced row insets. Built-in labels stay whole in the 260-point simulator reproduction. Physical iPad retest accepted by Geoff on 2026-11-03.
- [x] Finish physical iPad mini polish acceptance (2026-11-03). Geoff confirms the remaining Step 2 checks complete on iPad mini. The iPad Pro resize symptom is on the Watch List. Evidence and report limits are in [Tucked Testing](/Users/geoffreysilva/Documents/Dev%20Workstation/The%20Notebook/Tucked%20Testing.md).
- [x] Resolve the Mac paywall launch and iPhone Edit/Get Info test failures (2026-11-03). Mac tests use a launch-argument separator. iPhone tests scroll the card fully into view. Full UI suites pass on Mac and iPhone 18 Pro with iOS 27.0, with no failures and one purchase-audit skip per platform.

Approved work queue (2026-10-21). Things: Tucked area, Bug Fixes and Feature Work projects. Original Things task numbers remain unchanged. Task 2 is done and task 3 was dropped.

- [x] **1. Diagnose the iOS Share storage failure** (2026-11-03). Geoff confirms sharing works on the current polish build. The former free-limit UI likely explains the Save/Retry symptom; original device logs are absent. All 48 targeted Share and limit tests pass on iPhone 18 Pro with iOS 27.0. No storage or entitlement change is needed.
  The November 2 fix `811c1c6` explains the free limit and hides ineffective Save/Retry controls. The older "could not open its shared library" report is a separate storage path and cannot be a limit block. Reopen for a fresh failure with its exact message and `ShareStorage`/`ShareSave` logs. Highlighted-text capture remains separate below.

1.1.0 includes card shadows, sidebar changes, the 2026-10-29 leftovers (`bee97be` and later), highlighted-text capture, and the Mac menu bar helper. See [change history](CHANGELOG.md#110--2026-11-06-ios-and-macos-build-15) and the [testing note](/Users/geoffreysilva/Documents/Dev%20Workstation/The%20Notebook/Tucked%20Testing.md).

- [x] **4. Save highlighted text as a snippet** (2026-11-03). Closed after Geoff confirmed iOS and Mac text sharing. Simulator capture and relaunch persistence also pass on iPhone 18 Pro with iOS 27.0. Source remains empty when the host does not supply one.
  Geoff confirms iOS and native Mac capture on 2026-11-03. iPad and source-bearing host combinations passed in the integrated 1.1.0 checks on build 14. The Mac initially invoked an old installed extension; current Release is now installed in `~/Applications/Tucked.app` and selected by PlugInKit. Check selected prose with and without an accompanying source URL. Clipboard capture has no demonstrated gap and is not added here.
- [x] **5. Fix Larger Text layout problems** (Things: Bug Fixes). Check the grid, cards, sidebar, and editor sheets at the largest accessibility text sizes on iPhone and iPad. Fix broken layouts, then reassess the Mac claim.
  Closed with Step 2 acceptance per Geoff on 2026-11-03. The 1.0 Larger Text claim covers iPhone and iPad only.
  2026-10-24: iPhone grid, link editor, snippet editor, and Settings pass at accessibility XXXL in light and dark (simulator). iPad and Mac host checks from the Oct-24 package were retired with that matrix (2026-10-31); they were not marked Passed. Layout acceptance criteria remain in the [spec](docs/superpowers/archive/2026-10-23-remaining-bug-fixes-design.md#b3-accessible-layouts-and-mac-failure-recovery).
  2026-10-29: a visual review on iPhone 18 Pro Max and iPad Pro 13" M5 (iOS 27.0) found layout leftovers. Screenshots are in `~/Documents/Dev Workstation/Visual Verification/Tucked/2026-10-29-1.1.0-review/`. Fixed in `e7f6eec`: cards no longer reserve a second title line at accessibility sizes, the collection picker is shared across the editors, and the snippet source field keeps its size. See [change history](CHANGELOG.md#changed--2026-10-29). The search placeholder and toolbar Cancel/Save do not scale by design ([decision](DECISIONS.md#2026-10-29-system-bars-keep-system-sizing-at-accessibility-text-sizes)).

**1.1.0 visual polish leftovers (2026-10-29 review):**

- [x] **Show the preview image in Get Info.** The Get Info sheet shows the URL, title, and metadata, but not the bookmark's preview image. Done 2026-10-29 in `3b31022`: the cached card thumbnail heads the sheet; snippets and links without a preview skip it.
- [x] **Decide card footer spacing (needs Geoff).** One-line titles leave a blank band above the domain and date, because `lineLimit(2, reservesSpace: true)` keeps grid rows even. Choose: even rows, or tight footers. Decided 2026-10-29: keep even rows ([decision](DECISIONS.md#2026-10-29-card-footers-keep-even-rows)); no code change.
- [x] **Move "Select" into the toolbar.** On every list, "Select" sits alone on its own row under the large title. Consider moving it into the toolbar. Done 2026-10-29 in `ca39de2`: Select/Done is in the library toolbar next to Add.
- [x] **Focus the Add Link URL field and use a URL keyboard.** The field is not focused when the sheet opens, and it shows the default keyboard. Done 2026-10-29 in `ca39de2`: focused on open, URL keyboard, no autocapitalization or autocorrection, Return saves.
- [x] **Give the selection action bar a background.** In Select mode the Favorite, Unfavorite, Move, Share, and Delete bar floats over the last card and the search field with no background. Seen 2026-10-29; predates moving Select. Done 2026-10-29 in `b663635`: floating material capsule; the last row scrolls clear of it.
- Low-priority paywall check under test launch arguments moved to Next.
- Settings shows "iCloud temporarily unavailable" under the in-memory test store. This is expected; no action.
- iPad captures show the real status-bar clock. This is a simulator capture setting, not an app bug; no action.

- [x] **6. Add the Mac menu bar helper** (done 2026-11-04; the Links/Images items, light mode, and Release-build window checks passed 2026-11-10) (Things: Feature Work). After highlighted-text capture is settled, add Search, Links, Images, Snippets, Open Tucked, Settings, and Quit. Use the Stash menu as the reference; no tags.
  Add clipboard snippet capture and its keyboard shortcut only if Share capture leaves a real gap. This replaces the deferred Glaze-style quick-capture panel.

- [x] **Validate the shared 1.1.0** (Step 6, 2026-11-04 to 2026-11-06). TestFlight 1.1.0 (14) passed Mac purchase and restore, cross-platform access, both hotfix behaviors on Mac, Production sync, and iPad and source-bearing highlighted text. The last row closed on 2026-11-06 (`b4075c2`). Evidence: [1.1.0 validation](docs/superpowers/archive/2026-11-04-1.1.0-validation.md). The remaining menu bar checks passed 2026-11-10.

## Watch List

- [ ] **Revisit Share extension CloudKit only if storage errors return (F24).** Capture the exact error and ShareStorage/ShareSave logs first; then assess the device-pair experiment in [Chapter 4](docs/superpowers/archive/2026-11-09-adversarial-review-fixes.md#chapter-4--decisions-for-geoff-no-code-until-chosen). No mirroring-policy change is approved.
## Backlog

Triaged 2026-11-27 ([decision](DECISIONS.md#2026-11-27-backlog-triage-after-v113)): four items moved to `## Next` › v1.3, four are trigger-gated, one is parked, and four are canceled (see `## Canceled`). No Backlog item is in v1.2.0.

**Schema batch.** F1 and "Why I tucked this" need a new synced field and a Production CloudKit deploy. The batch has no trigger of its own: it opens on the first field report of duplicate pairs (F1). Until then, items behind it are shelved in practice.

- **F1, permanent fix for identical clone pairs.** Moved from the Watch List on 2026-11-11: its trigger, the release that ships Chapter 1, occurred when 1.1.1 went live. Importing one JSON backup on two devices before sync finishes makes two records with the same `id` and `createdAt`; both stay visible until the user deletes one. The interim conditions are met: the [decision](DECISIONS.md#2026-11-09-keep-identical-copies-from-a-double-import) is recorded and the 1.1.1 release notes disclose the limit. A clean merge needs a new synced field and a Production CloudKit deploy. No release is chosen; raise its priority on the first field report of duplicate pairs. See [Chapter 4, item 1](docs/superpowers/archive/2026-11-09-adversarial-review-fixes.md#chapter-4--decisions-for-geoff-no-code-until-chosen).
- **Why I tucked this** — Trigger: the schema batch opens. Optional one-line intent at capture or edit (“gift idea”, “for the trip”); filter/search by it. Complements single-collection + Favorite without tags. Adds a persisted field. Rough size: 3–5 days.

**Bugs.**

- **iPad: the grid loses its scroll position when the sidebar collapses** (found 2026-12-11 in the v1.3.0 iPad pass). Scroll partway down the library, then make the Stage Manager window narrow enough that the sidebar collapses. The grid jumps back to the first row and stays there when the window grows again. At that width the split view turns into a stack, and the grid is built again. Not yet checked: whether Files keeps its place in the same case, and whether v1.2.0 does the same. Geoff chose Backlog over a v1.3.0 fix (2026-12-11). A fix must keep the scroll position across the collapse, which touches the shared library view.
- **Large image libraries: import and export can freeze Tucked or use a lot of memory** (found 2026-12-11 in the v1.3.0 branch review). Restoring a JSON backup decodes and saves every image on the main thread, so a restore of a few hundred images can freeze the screen for seconds. Exporting holds every image in memory at once. A drop of many images loads them all before saving the first. Image downsampling runs on the main thread. Picking files from Files was fixed in v1.3.0 (one at a time). Geoff chose Backlog for the rest (2026-12-11). Raise it on a report of a slow restore or a memory crash.
- **Mac: a failed OCR scan does not restart until the next launch** (found 2026-12-11 in the v1.3.0 branch review; low confidence). If the scanner's save fails, the error is hidden, and the Mac restart triggers fire only when no image is pending, so the pending images wait for the next launch. iOS recovers on the next return to the foreground. Needs a real save error to matter.

**Trigger-gated.** Start only when the trigger occurs.

- **F15, Share URL/title classification.** Trigger: payloads captured from 3–4 real host apps. Then choose a heuristic. Preserve selected prose as snippets; implementation is not yet chosen.
- **Untuck hub sheet (approach B)** on top of `UntuckRules` (~1–2 days). Trigger: usage of the v1.2.0 Forgotten and Surprise Me intents shows that people cannot find these features in the app.
- **On-device smart tuck.** Trigger: Visual tuck ships. Local-only helpers: similar saves, collection suggestions from title/OCR, automatic dead-link checks on open (the manual sweep shipped in v1.1.3). Apple frameworks only; no third-party AI APIs. Rough size: 2+ weeks.
- **Rename with AI** (Geoff, 2026-12-11). Trigger: Visual tuck ships. Offer a better title for an image that has a generated title ("Image — Dec 11, 2026 at 9:14 AM", plus " (2)" in a batch, from v1.3.0). Build the suggestion on device from the image's recognized text. Apple frameworks only, as with on-device smart tuck. Open: an explicit "Rename with AI" action or an automatic suggestion; one image or a batch. Rough size: not estimated.

**Parked.**

- **Private boards (presentation, not new model)** — Collections as mixed-media boards (links + screenshots). Full-bleed / collage browse per collection; private Pinterest energy without social. Mostly UX on the existing `kind` model. Rough size: 1–2 weeks. A later bet, behind Visual tuck.

**Watch.**

- Watch for the same stale-cell-geometry pattern (iPadOS 26 continuous window resize not re-proposing width to already-materialized cells) if other adaptive/resizable grid or list layouts are added later.

### Product differentiation rule (2026-07-30)

Prefer one clear bet at a time over a feature pile. Full design only when one is picked. Untuck (Forgotten + Surprise me) shipped first; Visual tuck is the next bet (v1.3).

**Deprioritize / skip for now** (crowded or fights brand): multi-label tags as the main differentiator, browser extensions, collaborative/social collections, full offline page archives, cloud “AI summarize every page.”

## Canceled

Canceled 2026-11-27 in the Backlog triage ([decision](DECISIONS.md#2026-11-27-backlog-triage-after-v113)). Each needs a new product decision before it returns.

- **Clipboard snippet capture.** URL clipboard assist shipped in v1.1.3. Nobody has shown a gap for snippets.
- **Configurable Forgotten threshold / Settings control.** The v1.2.0 `Show Forgotten` intent is built on the fixed 30-day rule (`UntuckRules.forgottenAge`). Keep that rule fixed.
- **“Not opened in 30 days” re-entry** (opened once, then stale again). Same reason: a rule change after v1.2.0 would change what the intent returns.
- **`pageDescription` field + og:description fetch for the info panel.** A small info-panel gain is not worth a new synced field and a Production CloudKit deploy.

## Deferred Beyond v1

Historical v1 exclusions, not firm deadlines or committed work:

These items were explicitly excluded from v1 and are not release blockers or committed roadmap work:

- Tags and multi-label organization.
- Offline webpage archives, reader mode, and standalone image storage.
- Shared or collaborative collections.
- Browser extensions.
- Custom accounts or non-CloudKit sync servers.
- Analytics or telemetry SDKs.

## Done

- [x] Implement and submit iOS 1.0.2 (13). Settings Unlock/Restore, Share limit messaging, and About links include the 1.0.1 cap hotfix. iPhone checks passed on November 2. App Review accepted November 3, eligible for distribution (auto-release; public availability may lag up to 24h; submission `f6471180-6877-42a4-b797-975e02b8c0b9`); Mac remains at 1.0 until the shared 1.1.0 update.

- [x] **Device-test the approved paywall and JSON fixes.** Marked complete on `main` before reconciliation. Keep the [JSON fixtures](docs/verification/fixtures/2026-10-23-testflight/README.md) as historical instructions. The integrated 1.1.0 build has separate acceptance.

_Earlier v1 work landed before TODO.md tracked completions with dates._

- [x] Oct-24 remaining-bug-package device acceptance retired (2026-10-31). Geoffrey retired the checklist; Pending rows were not marked Passed. Visual/performance work continued on `dev/visual-polish` (not merged). iOS Build 11 is App Store live; macOS Build 11 is Waiting for Review.

- [x] **Merge Settings → About links** ✅ 2026-10-25 (`b33aecd` on `main`). Privacy Policy, Support, and the Low Effort Apps website. Marketing version stays 1.0 so a rejection can ship them in a new 1.0 build. Active 1.1 visual work is on `dev/visual-polish`.

- [x] **Finish verifying the Mac share failure card** (unnumbered; follow-up to the 2026-10-23 Mac share fix). On a Mac, check four things: the free-limit message text in the share sheet, light mode, the largest accessibility text size (the fixed 360 x 200 frame could clip the buttons), and the storage-failure screen. The window background is unverified: if the card looks doubled, remove the one `.background` line in `ShareViewController.host`.

  2026-10-23 audit: live Safari at the free limit shows readable message text, Cancel, and Retry in light and dark mode. Retry remains blocked; Cancel dismisses. Largest text and a live storage-failure screen remain open.

  2026-10-24: the fixed 360 x 200 frame is gone; the card now scrolls. The free-limit card offers Open Tucked and Cancel instead of Retry. Typed recovery tests pass. Oct-24 leftover real-host checks are retired (2026-10-31); they were not marked Passed.

  Previously seen working: a plain-text share shows "Share a web link or an image." in dark mode with the window background. To repro the limit, edit the App Group prefs plist (`~/Library/Group Containers/group.com.loweffortapps.BookmarkCollections/Library/Preferences/group.com.loweffortapps.BookmarkCollections.plist`, key `tuckedProUnlocked`) with `plutil -replace tuckedProUnlocked -bool NO`, then `killall cfprefsd`. `defaults write` edits the wrong file because the CLI is not sandboxed. Do not open Tucked before sharing; launch rechecks StoreKit and can reset the flag. Read logs with `/usr/bin/log show --last 5m --info --predicate 'subsystem == "com.loweffortapps.BookmarkCollections"'` (full path; plain `log` is a zsh built-in). Categories: `ShareSave`, `ShareStorage`.

  `fix/mac-save-to-tucked` was merged before `158fbb3`. Oct-24 leftover host checks are retired, not still queued.

- [x] **2. Restore the macOS UI test runner** (Things: Bug Fixes). Confirm the current empty accessibility tree, check permissions, rerun the suite, and record the actual cause and result.

  2026-10-23 follow-up: all 15 Mac UI cases pass. Numeric free-limit launch arguments suppressed the initial window under native XCTest; filling the real ten-item cap through UI saves resolves that harness gap. Local purchase closes the paywall and shows the unlocked Settings badge.

  Prior tooling investigation: the macOS UI test suite failed wholesale (11 of 11).
  Merged `main` is byte-identical to the tree whose UI suite passed on
  2026-08-28 at 09:50, the app launches and stays alive under `-ui-testing`,
  and all code signatures are valid. The runner attaches to the app and gets a
  pid, but reads zero accessibility identifiers from it — an empty tree, not a
  missing element. Ruled out: stale runner signature, leftover processes, a
  clean DerivedData rebuild, and moving `/Applications/Tucked.app` aside.
  Leading explanation is macOS withholding Accessibility/Automation permission
  after a second binary claimed the same bundle identifier. First thing to try:
  `tccutil reset All com.loweffortapps.BookmarkCollections`, re-run the suite,
  and grant control when macOS prompts. Then check System Settings → Privacy &
  Security → Accessibility for Xcode and Terminal. Release builds drop
  `get-task-allow`, so installing Release may clear this on its own.

- [x] Remaining bug block implemented, verified locally, and merged to `main`. [Spec](docs/superpowers/archive/2026-10-23-remaining-bug-fixes-design.md), [plan](docs/superpowers/archive/2026-10-23-remaining-bug-fixes.md) (2026-10-24).
- [x] Mac menu Open/Share for links, images, and snippets, plus Cancel and stale selection, pass the native Mac UI test. Commands now target the last item acted on, not hover (2026-10-24).
- [x] Mac Share free-limit Open Tucked/Cancel and failed-open recovery pass typed recovery tests. Oct-24 leftover real-host checks are retired (2026-10-31); they were not marked Passed.

- [x] Privacy policy on loweffortapps.app covers the Tucked for Life purchase, and 1.0 was submitted for review with the IAP (2026-10-15). Tucked's own product page waits for launch (2026-10-16).
- [x] Tucked for Life paywall merged to `main`; Restore Purchases confirmed on a second device (2026-10-15).
- [x] Sandbox test purchase of Tucked for Life succeeded (2026-10-15).
- [x] Verified after macOS TestFlight upload that Applications and Launchpad
      entries show `Tucked` (2026-10-14).
- [x] Files-importer image import (Mac) — shipped as `File ▸ Add Images…` (2026-08-28).
- [x] Text snippets, the `snippets` key in JSON backup, and Mac image import —
      brings the Swift app back to parity with the Glaze port (2026-08-28).
- [x] Production CloudKit schema carries `lastOpenedAt` and `snippetBody`.
      Verified on device: a snippet created on the Mac reached the iPhone and
      iPad, and Get Info showed a correct Last Opened date (2026-08-28).
- [x] Release configuration installs cleanly to Mac, iPhone, and iPad via
      `CONFIGURATION=Release scripts/install-all-devices.sh` (2026-08-28).

- [x] Give the Mac a real install step: `scripts/install-mac.sh` installs to
      `/Applications/Tucked.app` instead of launching the build product in
      place, so the app survives a rebuild and shows in Spotlight (2026-07-25).

- [x] Restore native sidebar selection (keyboard nav + hover) by dropping custom pills (2026-08-12).
- [x] Decide accent default: moved from Graphite to Grape after device verification — gray-tinted buttons read too close to disabled (2026-07-19).
- [x] Custom sidebar selection styling (soft tinted pill + left accent bar) from the Tucked mockups (2026-07-19).
- [x] Reconsider the accent picker's Preview rows if pill styling never ships — resolved: pill styling shipped, so the picker preview now matches the real sidebar (2026-07-19).
