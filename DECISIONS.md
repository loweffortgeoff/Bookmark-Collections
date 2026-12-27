# Architecture Decisions

The [verification matrix](docs/superpowers/archive/cloudkit-device-matrix.md) records acceptance evidence. Decisions below retain their historical context.

Significant decisions made during development, logged for future reference.

## 2026-12-27 (v1.5.0 browsing controls stay where space is short)

- **Decision** — All Items quick filters appear only while the sidebar is hidden, and Grid density (Compact, Comfortable default, Large) is offered on iPad and Mac only. Get Info has its own button on cards and rows.
- **Why** — A visible sidebar already offers the same destinations. iPhone width leaves no useful density choice. A separate button keeps tap-to-open unchanged.
- **Alternative considered** — Show filters everywhere. That duplicates the sidebar.

## 2026-12-25 (Whole-library item queries stay unsorted in the store)

- **Decision** — Queries that fetch the whole library of `Bookmark` rows do not sort in the store. Callers that need the oldest match pick it with `Bookmark.isOlder`. Callers that need only a number use `fetchCount`.
- **Why** — Rows carry image data. Sorting in the store takes every stored image through SQLite's sorter, and fetching rows just to count them loads the images too.
- **Alternative considered** — Keep store sorting and loading rows to count them. That was the slower behavior this change replaced.

## 2026-12-24 (Mac testing identity)

Mac Debug builds use Tucked Testing. A renamed test bundle previously competed with the store app for launches, Share, widgets and links. The app and extensions now have distinct IDs, an independent App Group, a separate route scheme and distinct widget and control kinds. The shared CloudKit container keeps Development sync available across platforms. iOS, Beta and Release retain their existing identities. The [Mac testing instructions](README.md#mac-testing-alongside-the-app-store-app) supersede earlier local installation and registration workarounds.

## 2026-12-18 (v1.4.0 widgets and controls)

- **Decision** — Controls require local authentication. Widgets send allowlisted actions or stable IDs. The active library resolves items and checks for blockers at delivery. Settings remains replaceable except during file operations and their import summaries. Blocked actions are discarded.
- **Why** — A timeline can outlive a bookmark or its old address. A tap must use the current record and leave ongoing work intact. The app publishes one atomic display snapshot with bounded thumbnail data. Each widget strips private details before building a preview-off entry. Share saves and aging into Forgotten may need the next activation and WidgetKit refresh.
- **Alternative considered** — Sharing a router singleton across processes cannot deliver a request. Reading SwiftData from the widget would require another store client. The snapshot keeps display work independent of local saves.

## 2026-12-17 (v1.4.0: restore Add Screenshots with separate static `.photosPicker` modifiers)

- **Decision:** Keep Add Screenshots in v1.4.0 (Add menu, Mac File menu, all five controls, and Quick Tuck's original 4-small / 5-medium layout). Present Photos and Screenshots through two separate static `.photosPicker` modifiers (`matching: .images` and `matching: .screenshots`) in `ImageImportPickers` rather than switching `matching:` dynamically on one modifier. Supersedes the earlier 2026-12-17 hold-out decision below.
- **Why:** Re-investigation showed the earlier simulator failure was a false negative: the simulator test image lacked `PHAssetMediaSubtype.photoScreenshot` (`mediaSubtypes = 0`, `smartAlbumScreenshots = 0`) even though Photos labeled it "Screenshot" in accessibility. With a genuine `photoScreenshot` asset, `PHPickerFilter.screenshots` works on both iOS 27.2 and iOS 27.3 simulators (including with zero Photos permissions). Replacing the single dynamic `.photosPicker` modifier from `427d5fc` with two separate static modifiers fixed physical-device behavior: Geoff verified on both his iPhone 17 Pro (iOS 27.4) and iPhone 17 that Add Screenshots… shows his screenshots specifically.
- **Alternative considered:** Leave Add Screenshots held out or wrap UIKit `PHPickerViewController`. Not needed now that separate static SwiftUI `.photosPicker` modifiers work on both iPhones.

## 2026-12-17 (v1.4.0: hold Add Screenshots out of the release — superseded)

- **Decision:** Remove Add Screenshots from v1.4.0. Do not ship the menu item, the control or the Quick Tuck target. Geoff files Apple Feedback; retest the filter on each new iOS build.
- **Why:** `PHPickerFilter.screenshots` shows the picker titled "Screenshots" with "No Photos" on Geoff's iPhone 17 Pro (iOS 27.4) and on the iOS 27.2 simulator, while the Photos app lists 22 screenshots and the unfiltered picker labels an item "Screenshot". `.all(of: [.images, .screenshots])` and `photoLibrary: .shared()` fail the same way. No public report found. Most likely Apple's side, not confirmed.
- **Follow-up (Geoff, 2026-12-17):** Search takes the Add Screenshots slot in small Quick Tuck (Add Link and Add Photos above Search and New Snippet). Medium shows the same four with labels. Four controls ship: Add Link, Add Photos, New Snippet and Search.
- **Alternative considered:** Ship it as is (an always-empty picker), or read the Screenshots album with PhotoKit (needs a Photos access prompt and limited-access handling; spec §3 rules it out). Both rejected by Geoff.

## 2026-12-11 (v1.3.0 release pass: build 20 and CloudKit Production schema deploy)

- **Decision:** Cut v1.3.0 as build 20 (`CURRENT_PROJECT_VERSION = 20`) from merged `main` (`3b4ff07`) for iOS and macOS. Deploy the additive CloudKit Production schema (`BookmarkCollection.symbolName` and `Bookmark.recognizedText`) and verify sync on TestFlight before App Store submission.
- **Why:** Both new persisted fields are optional and backward-compatible with live v1.2.0 installs, but CloudKit Production must include them before App Store builds sync those fields. Geoff confirmed the remaining real-device check (iOS paste prompt for Add from Clipboard under "Ask") passed on 2026-12-11.
- **Alternative considered:** Hold archiving until after Production schema deploy. Not needed: archiving and uploading to TestFlight can proceed while the schema deploy is verified before App Store submission.

## 2026-12-11 (v1.3.0 branch review: paywall waits for open sheets; large-library work to Backlog)

- **Decision:** Three calls from the whole-branch review. (1) When an image import reaches the free limit while another sheet is open, the paywall does not open; the saved images stay and the user sees no paywall that time (Geoff's call). (2) The Spotlight sync pauses during the OCR backfill and reindexes once at the end; an item saved during the backfill reaches Spotlight only when the backfill ends. (3) Picking files from Files reads one file at a time (Geoff's call); the other large-library paths (JSON import on the main thread, export in memory, drop loading, main-thread downsampling) go to Backlog (Geoff's call).
- **Why:** A slow Photos import could replace an Add Link sheet and lose the draft. One reindex per scanned image re-read every image many times on upgrade. The Files change is small and a v1.3 regression; the rest touches four paths and cannot be verified this session.
- **Alternative considered:** Queue the paywall until the open sheet closes. Not adopted: more state for a rare case; the next save at the limit shows it.

## 2026-12-11 (iPad resize movement is iPadOS behavior; scroll reset goes to Backlog)

- **Decision:** The v1.3.0 proctored iPad pass ends in outcome A2 (supplemental spec §3.3). The resize stretch is iPadOS behavior. Tucked layout code stays unchanged, and the 2026-11-04 Watch item is closed. The grid's scroll reset when the sidebar collapses goes to Backlog, not into v1.3.0 (Geoff's call). The pass ran on an iPad mini, not the iPad Pro of the original Watch item; Geoff closed the item on that evidence (2026-12-11).
- **Why:** In the same recording, Settings and Files stretch the same way as Tucked when a Stage Manager window grows, and Files is the worst (iPad mini, iPadOS 27.2.1). The scroll reset is real but small, probably older than v1.3.0, and a fix touches the shared library view late in the release.
- **Alternative considered:** Fix the scroll reset now as an A3 task before the final suites. Not adopted.

## 2026-12-11 (JSON backup v2 keeps Recently Deleted images and scanned text)

- **Decision:** Backup version 2 includes images that are in Recently Deleted. On import, a backup record with no `recognizedText` never erases scanned text the library already has.
- **Why:** Recently Deleted items are still part of the library until they are purged, and links already back up that way. A backup made before a scan would otherwise wipe the OCR text, and the scan would have to run again.
- **Alternative considered:** Skip deleted images, or let the backup value always win. Rejected for the reasons above. Older builds refuse a version 2 file by design (spec §8).

## 2026-12-11 (Store OCR text on `Bookmark.recognizedText`)

- **Decision:** Persist on-device Vision OCR output as an optional `recognizedText: String? = nil` property on `Bookmark` (`nil` = not yet scanned; `""` = scanned with no text or unreadable bytes, keeping backfill finite). Scanning runs only in the main app (`ImageTextScanner`, off the main actor, never in the Share Extension) and never advances `modifiedAt`.
- **Why:** Syncing `recognizedText` via SwiftData/CloudKit lets screenshots scanned on one device become immediately searchable in Tucked and Spotlight on iPhone, iPad, and Mac without re-running Vision everywhere, while staying additive and backward-compatible with older builds. The 13-screenshot 1,200 px spike confirmed 93–99% word recall (91–100% under forced JPEG 0.8), so the existing stored image size needs no change.
- **Cost / Release gate:** Joins `BookmarkCollection.symbolName` in the single additive CloudKit Production schema deploy required before shipping v1.3.0 (safe for older builds, which ignore the new field).
- **Alternative considered:** Raise stored image size above 1,200 px or run OCR on full-size originals only on in-app imports. Rejected after the spike gate passed at 1,200 px.

## 2026-12-11 (A web-page image drag saves the link)

- **Decision:** Dragging an image out of a Safari web page saves a link, not the picture. The drag carries a URL, and a URL wins over image data in one drop (spec §5.3). Geoff's call.
- **Why:** Users mean different things by this drag. Some want the picture, some the page. Neither choice satisfies everyone, so the existing rule stays.
- **Alternative considered:** Save the picture when a drag carries image data. Not adopted.

## 2026-12-11 (Mac drag checks stay manual)

- **Decision:** The Mac Finder and Safari drag checks stay manual. Only "copy a Finder PNG, then Add from Clipboard" is automated (`MacClipboardUITests`). Geoff's call (option 2).
- **Why:** XCUITest's press-and-drag never moved the pointer out of Finder (11 runs on the MacBook, macOS 27.2). Raw `CGEvent` mouse events need the test runner to hold the Accessibility permission. Geoff has since granted it on the MacBook, but the drag tests were not rerun or kept.
- **Alternative considered:** Keep raw-event drag tests. Possible later on a Mac that grants the runner Accessibility. Two traps: Finder's column view scrolls after a click, so use list view (⌘2), and the file name also matches the path bar and preview pane, so take the topmost match.

## 2026-12-11 (Unique fallback titles for untitled images)

- **Decision:** An image with no title gets "Image — <date> at <time>". When one batch holds several untitled images, the second and later ones get " (2)", " (3)" and so on. Geoff's call.
- **Why:** A date alone gave three Photos cards the same title, so they looked like duplicates. Time makes most titles differ, and numbering covers images saved in the same minute.
- **Alternative considered:** Naming images with AI. Not now. A later "Rename with AI" idea is filed in the Backlog on `main`.

## 2026-12-11 (Dropped non-image files stay on the link path)

- **Decision:** When a dropped file is not an image, the drop code does not discard it. It stays on the link path. A Safari `.webloc` file still saves as a link. Other files are skipped without a message.
- **Why:** Throwing every non-image file away would break dragging a `.webloc` from Safari, which works today. A message for each skipped file would be noise.
- **Alternative considered:** Skip every non-image file, as plan Task 2.4 said. This is a small deviation from the plan's wording.

## 2026-12-11 (Mac sidebar Settings gear uses a safe-area bar)

- **Decision:** The Mac sidebar's Settings gear sits in `safeAreaBar(edge: .bottom)` on macOS 26 and later. Earlier versions use `safeAreaInset(edge: .bottom)` with a `.bar` background. The gear is still a footer button, not a `List` row, so the native sidebar decision (2026-12-07) holds.
- **Why:** With the plan's plain `safeAreaInset`, the list scrolls under a see-through footer. In a short window the gear was drawn over the "Recently Deleted" row (seen on the MacBook, macOS 27.2). A safe-area bar adds the system's scroll-edge effect, so rows fade out under the gear.
- **Alternative considered:** `safeAreaInset` with a material background on every version. Rejected because on macOS 26 and later it would not match the sidebar's glass look. The macOS 15–25 path has been built but not run.

## 2026-12-11 (v1.3.0 scope)

- **Decision:** v1.3.0 is Geoff's push to make Tucked a viable App Store product, built around one theme: save what you saw. It holds:
  - the finished Phase 1 polish, collection icons and hover lift;
  - Settings discoverability (sidebar gear, Mac ⌘,);
  - Offshoots retired from We Also Make;
  - Photos, Files, clipboard and drop image capture, with photos stored as JPEG;
  - on-device text recognition in images, with a new synced `Bookmark.recognizedText`;
  - a Grid/List view (pulled forward from v1.4);
  - JSON backup v2 with images;
  - the supplemental spec's proctored iPad pass.

  The work runs as six chapters, one session each ([spec](docs/superpowers/specs/2026-12-11-v1.3.0-spec.md)).
- **Why:** Geoff accepts high ambition for this cycle and prefers several sessions to one large one. Each piece answers a gap the Stash reference shows (Photos import, clipboard, list view, a visible Settings gear). Each also strengthens the screenshot bet.
- **Smaller calls (Geoff, 2026-12-11):**
  - F1 stays deferred: no field reports, and it changes sync reconciliation.
  - Clipboard capture covers links and images only. Clipboard snippets stay canceled.
  - Animated GIFs save as still images.
- **Recommended, pending Geoff's review of the spec:**
  - The supplemental iPad pass (Track A) is in.
  - F15 and the remote-launch item stay out.
  - Documents and videos are not added: an older app shows an unknown `Kind` as a blank link.
  - Settings leaves the + menu on iPad and Mac but stays there on iPhone, which opens on All Items.
  - An image dragged out of a web page saves as a link when the drag carries a web URL.
- **Engineering calls:**
  - `recognizedText` is `String?`. `nil` means not scanned, and `""` means scanned with no text, so the backfill ends.
  - Text recognition runs in the app, never in the Share extension, and it does not change Date Modified.
  - `recognizedText` joins `symbolName` in the single Production schema deploy.
  - A Tucked older than v1.3 refuses a version 2 backup with its existing "unsupported version" error. A clear refusal is better than silently dropping the images.
- **Alternative considered:** Keep v1.3.0 to visual tuck plus Phase 1 (the 2026-12-07 split), and leave Grid/List in v1.4. Rejected: the list view is cheap, needs no schema change, and helps the release stand out.

## 2026-12-08 (Hover lift is visual only)

- **Decision:** Bookmark cards lift on hover (scale, deeper shadow, short spring) on Mac and iPad. The lift changes appearance only. It never calls `onCommandSelection` or moves focus, so menu commands and ⌘⌫ still act on the last card clicked.
- **Why:** Geoff found the app "lifeless, like a digital cork board" and named Fantastical as the feel to aim for: everything answers the pointer, quickly and softly. A visual-only lift adds that without bringing back the 2026-10-24 hover-targeting bug.
- **Alternative considered:** (B) quick actions that fade in on hover, and (C) a floating sidebar panel that previews a collection's items (non-activating `NSPanel`; see the "macOS Hover Preview Support and Limits" research thread). Deferred: Geoff tries the lift first. B needs a decision about which actions appear. C is the most work and adds information more than feel.
- **Known risk:** The lift is now the only per-card highlight in the grid, so a user may read it as the selection. Geoff approved the feel on Mac (2026-12-08). No one has yet confirmed that ⌘⌫ with the pointer resting on another card feels safe. If it does not, a visible Finder-style selection (deferred on 2026-10-24) is the fix.

## 2026-12-08 (Store collection SF Symbol on `BookmarkCollection`)

- **Decision:** Persist custom collection icons as an optional `symbolName: String? = nil` property on `BookmarkCollection` (normalizing empty strings and `"folder"` to `nil`, with `resolvedSymbolName` falling back to `"folder"`) and include optional `symbolName` in `BackupDocument.CollectionRecord`. Icons use Tucked's compiled brand accent with no per-collection color picker.
- **Why:** Storing `symbolName` on the SwiftData model lets collection icons sync across iPhone, iPad, and Mac via CloudKit and round-trip cleanly in JSON backups while keeping existing collections on the default `"folder"` icon and keeping legacy v1 JSON backups backward-compatible.
- **Cost / Release gate:** This is an additive CloudKit schema change, so v1.3.0 requires deploying the updated schema to CloudKit Production before shipping (safe for older builds, which ignore the new field).
- **Alternative considered:** Store a `collectionID -> symbolName` map in App Group `UserDefaults` (no schema change, but icons would not sync across devices or survive a backup restore) or `NSUbiquitousKeyValueStore` (requires adding a KVS entitlement). Rejected by Geoff in favor of the single optional SwiftData field.

## 2026-12-07 (Compiled brand accent with native sidebar selection)

- **Decision:** Restore a single compiled `AccentColor` (indigo-violet, light/dark, pulled from the app icon) via `.tint(TuckedTheme.accent)` at the app root while keeping native `List(selection:)` in `CollectionListView` with no runtime theme picker or custom sidebar row backgrounds.
- **Why:** Phase 1 visual polish introduces a cohesive brand identity across toolbar controls, sidebar icons, cards, snippets, and the paywall without giving up native macOS/iOS sidebar keyboard navigation, hover states, vibrancy, or Liquid Glass.
- **Alternative considered:** Keep the sidebar and chrome on the platform system accent and apply the Tucked palette only inside cards, snippets, and the paywall. Geoff chose to stand pat with the compiled brand accent and native sidebar.
- **Supersedes:** [2026-08-12 (Native system accent)](#2026-08-12-native-system-accent) for the single compiled accent; the rejection of a runtime color picker and custom sidebar pill selection still stands.

## 2026-12-03 (Mac result cards use the static card)

- **Decision:** On macOS 26 and later, the six list and rediscovery intents (Find, Recent, Favorites, Forgotten, On This Day, Surprise Me) return the static card with tappable rows (`result(view:)` with `Button(intent:)` rows) instead of the live `SnippetIntent` card. iOS 26 keeps the live card. The split is an `#if os(macOS)` branch in each `perform()`.
- **Why:** On the Mac mini (macOS 27.3 beta, 26C5056a), Shortcuts, Siri, and Spotlight drew no live card at all. Tucked ran every `SnippetIntent.perform()` with no error, and a test live card holding only `Text` also drew nothing. A static card with the same rows drew, and a row click opened the link (Geoff, 2026-12-03). Static cards were never broken on the Mac; they draw with no frame, so they read as "dialog only".
- **Cost:** a Mac card shows the result as it was when the action ran. It does not redraw after a row opens or a bookmark is deleted.
- **Alternative considered:** keep the live card and wait for an Apple fix. Rejected: the Mac would show no card at all until then.
- **Follow-up:** file an Apple Feedback report with the Text-only live card as the repro. Retest on each new macOS build; when live cards draw, remove the macOS branches.

## 2026-11-30 (Tappable result cards on iOS 26; Siri phrases follow them)

- **Decision:** On iOS 26 / macOS 26, the rows of the six result cards (Find, Recent, Favorites, Forgotten, On This Day, Surprise Me) open the bookmark when tapped. Each intent has two types: the plain name returns a live `SnippetIntent` card, and a `…LegacyIntent` twin, deprecated at 26, draws the static card on iOS 18 / macOS 15. Shortcuts hides the deprecated twins on 26 (checked on iOS 27.2). The six Siri and Spotlight phrases point at the iOS 26 types, so iOS 18 / macOS 15 keep only Save Link and Save Snippet as phrases. There the six stay Shortcuts actions.
- **Why:** One `perform()` cannot return both a static card and a live card, because the result types differ. `AppShortcutsBuilder` has no `else`, rejects `#unavailable`, and counts every branch toward the 10-shortcut limit (a test layout hit 14). So the phrases cannot split by OS. Geoff accepted the phrase loss on older systems in exchange for tappable cards. App Intents had not shipped, so the type names could still change.
- **Follow-up:** Delete the legacy twins when the deployment target reaches 26.

## 2026-11-29 (v1.2.0 Siri, Shortcuts & Spotlight implementation calls)

Made while building v1.2.0 on `dev/v1.2.0` ([plan](docs/superpowers/plans/2026-11-27-v1.2.0-siri-shortcuts.md), [design](docs/superpowers/specs/2026-11-27-v1.2.0-siri-shortcuts-design.md)). Geoff approved each stop.

- **Approach A stays (intents in the main app target).** The Mac background check passed: a Tucked that Shortcuts starts runs as a `BackgroundOnly` process with no window, no Dock icon, and no app-switcher entry. The design's fallback (a separate App Intents extension) is not needed.
- **The Mac menu bar icon shows during a background intent run.** Geoff accepted it. The `MenuBarExtra` scene is created whenever Tucked starts.
- **Open Bookmark needs iOS 18.2 / macOS 15.2.** One intent that hands a link to the browser and an image or snippet to Tucked needs the type-erased `result(opensIntent:)`, which starts in 18.2 / 15.2. The deployment floor stays iOS 18.0 / macOS 15.0; on 18.0–18.1 and 15.0–15.1 the action does not appear. No App Shortcut uses it, and Spotlight taps use the router. Geoff kept the limit over routing links through Tucked (breaks design item 11) or adding a URL scheme (breaks item 3).
- **A bookmark passes to other actions as its web address or as text.** `BookmarkAppEntity` conforms to `URLRepresentableEntity` (its `url` property), and its `Transferable` form is text only (snippet text, else the address, else the title). A `Transferable` URL proxy made Open URLs fail, then open a temp file in Safari (iOS 27.2 simulator).
- **A deleted or purged bookmark or collection in a saved shortcut shows "…is no longer in Tucked."** The entity queries resolve an id with no active row to a placeholder, and every intent checks the live row before acting. Geoff chose this over Shortcuts' picker, which looked broken. Amends product spec §2 "lookup by ID (active bookmarks only)": lookups still never return a Recently Deleted row's data.
- **Spotlight items are built by hand,** not with `indexAppEntities`, so a tap selects the bookmark in Tucked (design item 14) instead of opening the link. The index refreshes on launch, foreground, every save, and after an iCloud import, debounced to one run per 2 seconds. It writes current items first and removes only ids that are gone, with thumbnails built off the main actor (review finding).
- **Result cards take the system appearance.** A card is drawn in Tucked's process, which often runs in the background with no window and gets the light default; on a dark card the text drew dark on dark (iPad device, iOS simulator).
- **Copy and naming:** Tucked's "Find Bookmarks" keeps its name even though Safari has an action with the same name. Recent Bookmarks reads "Get 5 recent bookmarks from Tucked", with Kind in the options. Show Forgotten's empty dialog reads "Nothing forgotten right now."
- **Execution mode:** the two foreground intents use `openAppWhenRun` only; `supportedModes` (26+) was not added.

## 2026-11-27 (Backlog triage after v1.1.3)

- **Decision:** Sort the 13 Backlog features and ideas. None joins v1.2.0, which stays Siri, Shortcuts and Spotlight only.
  - **v1.3 (Visual tuck and image import):** Visual tuck OCR, Photos-picker import, drag & drop image import, image-capable backup. JPEG/HEIC encoding ships with them.
  - **Trigger-gated:** F15 (real host-app payloads first), Untuck hub sheet (intent usage shows a discoverability gap), On-device smart tuck (after Visual tuck), Why I tucked this (schema batch).
  - **Parked:** Private boards.
  - **Canceled:** clipboard snippet capture, configurable Forgotten threshold, "not opened in 30 days" re-entry, `pageDescription`.
- **Why:** One product bet per feature release. Image import makes OCR more useful, so the four v1.3 items form one set. The v1.2.0 `Show Forgotten` intent fixes the 30-day rule, so the two rule changes are canceled now and not left to change the intent later. `pageDescription` alone does not justify a Production CloudKit deploy.
- **Spec changes:** Image-capable backup leaves the schema batch. `Bookmark` already stores image bytes (`previewImageData`), so only the `BackupDocument` file format changes. `pageDescription` is canceled. The schema batch has no trigger of its own; it opens on the first F1 field report. Geoff approved the triage as proposed.

## 2026-11-26 (Separate macOS What's New for 1.1.3)

- **Decision:** Ship 1.1.3 with two What's New texts: the iOS text, and a macOS text without the iOS-only items (Home Screen Quick Actions, the Share Sheet "Already tucked" notice, the Paste button, and the sheet-dismiss fix). The macOS text names the Mac-only clipboard behavior: Add Link fills in a copied URL, and the menu bar adds Save Link from Clipboard. The Description stays shared because each platform-specific line starts with "On iPhone and iPad" or "On Mac".
- **Why:** 1.1.3 is the first shared update where the platforms differ in visible features. Mac users should not read about features they cannot find. The App Store Connect connector edits only the iOS version, so the macOS text lives in `ASC_LISTING.md` for Geoff to paste.
- **Alternative considered:** One What's New with "On iPhone and iPad" labels. Rejected; four of eight bullets would not apply on Mac.

## 2026-11-26 (Rate & Review opens the App Store review page)

- **Decision:** The Settings Rate & Review row links to `https://apps.apple.com/app/id6792490401?action=write-review` instead of calling `requestReview()`. Amends 2026-11-23 Q5, which specified `requestReview()`.
- **Why:** The system limits `requestReview()` to about three prompts a year and never shows it in TestFlight, so a button that calls it can silently do nothing. A link always opens the review page. Raised in the v1.1.3 whole-branch review; Geoff approved.
- **Alternative considered:** Keep `requestReview()`. Rejected; a tap that does nothing reads as a bug.

## 2026-11-23 (Show device-observed iCloud sync timestamps in Settings)

- **Decision:** Amend the [2026-07-18 Honest sync health](#2026-07-18-honest-sync-health) decision to display visible device-observed iCloud sync activity timestamps (last push / last pull) in Settings alongside iCloud account availability, sourced from real CloudKit mirroring events.
- **Why:** Geoff wants a visible sync time in Settings (helpful for user confidence and two-device checks). Reporting actual CloudKit import/export event completion times observed on the current device stays truthful as long as copy clearly describes local device-observed activity rather than claiming global multi-device completion.
- **Precondition:** Confirm during v1.1.3 implementation that SwiftData’s underlying Core Data/CloudKit stack surfaces `NSPersistentCloudKitContainer.eventChangedNotification` events reliably on iOS and macOS.
- **Alternative considered:** Keep Settings strictly at account availability only. Rejected by Geoff in favor of visible sync timestamps.
- **Precondition result (2026-11-26):** Met on both platforms. With Debug builds of `dev/v1.1.3` (CloudKit Development), SwiftData delivered `eventChangedNotification` for import and export, and `SyncHealthMonitor` stored real push and pull dates on the MacBook Pro (macOS 27.2) and the iPhone 17 Pro (iOS 27.3). The observer registers before the `ModelContainer` opens, so launch-time sync is recorded. Geoff's cross-device check (2026-11-26) showed push and pull working; a side-by-side recheck waits for all devices to run the 1.1.3 TestFlight build.
- **Scope note:** The Share Extension mirrors to CloudKit in its own process. Its exports are not recorded in the app's `UserDefaults.standard`, so the Settings rows show sync activity observed by the Tucked app on this device. The footnote says so.

## 2026-11-23 (Split the next two updates into v1.1.3 and v1.2.0)

- **Decision:** Group backlog fixes (`F20`, `F22`), capture polish ("Already tucked" notice, clipboard URL assist, iOS Home Screen Quick Actions), and Settings/library-health work ("We Also Make", visible sync timestamps, ephemeral manual "Check for Broken Links" sweep) into **v1.1.3**, and keep **v1.2.0** purely focused on Siri, Shortcuts, and Spotlight (App Intents in the "show without opening" model). See [spec](docs/superpowers/specs/2026-11-23-v1.1.3-and-v1.2.0-spec.md).
- **Why:** Moving broken-link checking and visible sync timestamps into v1.1.3 consolidates all Settings and maintenance changes into one release and lets v1.2.0 ship as a single-narrative system-integration update. Keeping broken-link results ephemeral means neither release changes persisted SwiftData models or requires a CloudKit Production schema deploy; schema-bearing items (`F1` permanent fix, `pageDescription`, image backup) remain batched for a later release.
- **Alternative considered:** Keep v1.1.3 local-only and place broken-link checking in v1.2.0. Rejected by Geoff in favor of a cleaner v1.2.0 scope.

## 2026-11-18 (Ship 1.1.2 as a small UI-only update)

- **Decision:** Package Last Opened sort and F23 export cleanup as 1.1.2 (17) from `main`, for iOS and macOS. Frame the thin release under one theme instead of adding more work.
- **Why:** Both changes need no persisted model, entitlement, or StoreKit change, so Production CloudKit already matches and no deploy is needed. Last Opened sorts on the existing synced `lastOpenedAt` field. Geoff chose to ship the two changes with a theme over pulling in another item.
- **Sort rule:** In the default descending order, never-opened items sort last. Opened items lead, most recent first.
- **Export naming:** Export files are "Tucked Bookmarks.html" and "Tucked Backup.json". The HTML title reads "Tucked Bookmarks". Settings states that image bookmarks are not exported; image-capable backup stays in Backlog.
- **Status (2026-11-18):** Archived and uploaded both platforms; build 17 is `VALID` for iOS and macOS. No build is attached to either 1.1.2 version and nothing is submitted. Build 17 export compliance is unanswered.
- **Update (2026-11-20):** iOS and macOS 1.1.2 (17) are live in the App Store per Geoff; export compliance and submission completed.
- **Alternative considered:** Pull F20 image-viewer panning into 1.1.2. Not chosen; it needs gesture work and device checks.

## 2026-11-10 (Ship 1.1.1 as build 16 with the interim clone-pair rule)

- **Decision:** Package the merged review fixes as 1.1.1 (16) from `main` and disclose the F1 clone-pair limit in the release notes. No Production CloudKit deploy is part of this release; the permanent F1 fix stays on the Watch List.
- **Why:** This is a fixes-only update that repairs data handling, purchase recovery, and UI behavior. It adds no feature and changes no persisted model, entitlement, or StoreKit configuration, so Production already matches the schema. Geoff's 2026-11-09 condition on the interim F1 rule requires the disclosure once no permanent fix follows; the release notes and App Store What's New carry it.
- **Accepted limits:** Candidate acceptance ran on locally installed Release builds, which use the Development CloudKit environment, so Production sync stays a TestFlight check. The CloudKit gate rows still open from 1.1.0 — schema inspection, the fresh-account Production sync check, and the matrix sign-off — remain open and are not closed by this release.
- **Status (2026-11-10):** Archived and uploaded both platforms; build 16 is `VALID` for iOS and macOS. No build is attached to either 1.1.1 version, nothing is submitted, and no tag or push has happened. Build 16 export compliance is unanswered.
- **Alternative considered:** Hold 1.1.1 for the permanent F1 fix. Rejected because that needs a new synced field and a Production deploy, while the interim rule already stops the data loss.

## 2026-11-10 (Reserve Date Modified for user edits)

- **Decision:** Opening an item updates `lastOpenedAt` only. Automatic enrichment and Refresh Preview update metadata and its refresh date without advancing `modifiedAt`; user edits, including collection changes and deletion, still advance it.
- **Why:** Opens and preview fetches must not change Date Modified sorting or make a newer backup edit look older. Geoff approved this Chapter 4 F21 policy.
- **Restore safeguard:** Keep the later local/backup Last Opened value for links and snippets. Without this, an equal-date backup can erase a later open and return the item to Forgotten after the edit-date change.
- **Integration:** Geoff approved merging F17/F21 into local `main` on 2026-11-10; fast-forward completed at `72b8260`. No push or release was authorized.
- **Alternative considered:** Treat every write as an edit. Rejected because usage and derived metadata do not represent a user edit. Existing dates are retained; no schema migration is needed.

## 2026-11-10 (Preserve existing items on a backup kind conflict)

- **Decision:** If an incoming backup link has the same ID as an existing image or snippet, preserve the existing item, skip the incoming record, and report the conflict in the import summary. Apply the same skip in capacity preflight, regardless of dates or deletion state. Geoff approved this Chapter 4 F17 policy.
- **Why:** Restoring a backup must not erase an image or snippet by converting it into a link.
- **Alternative considered:** Let the incoming link replace the existing item. Rejected because it destroys content of another kind.

## 2026-11-10 (Drop a menu bar request that arrives while an editor is open)

- **Decision:** When Add Link, a link or snippet editor, or a collection editor is open, a menu bar choice brings the window forward and is otherwise ignored. While any sheet is open, menu commands that would open another sheet or act on the item behind it do nothing.
- **Why:** Each of these replaced the open sheet and lost the typed text (review finding F14). Cmd+Delete in a sheet's text field also reached "Move to Recently Deleted" (F16, confirmed by a Mac UI test on `bffbf0b`).
- **Alternative considered:** keep the request and run it when the editor closes (the plan's wording). Rejected in review: nothing ran it at close, so it fired on the next window appearance, when the user no longer expected it.

## 2026-11-10 (Add https:// only to text that reads as a web address)

- **Decision:** Add Link and text import add `https://` when the text has no scheme, no `@`, no whitespace, and a host that ends in a letters-only label of two or more letters. Text with another scheme, such as `mailto:`, stays as typed and gets the unsupported-scheme message. Share capture does not use this rule.
- **Why:** `example.com` was rejected (F13). A looser rule saved `v1.2`, `3.14` and `user@example.com` from a pasted list as links, and each one used a free slot.
- **Cost, accepted:** a bare IP address or `localhost` needs a typed scheme. A line such as `notes.txt` still saves as a link.

## 2026-11-09 (Show library-open failures without a fallback store)

- **Decision:** Attach SwiftData and run library work only after the store opens. On failure, log safe error codes with private details and show restart/support guidance; keep the store unopened.
- **Why:** A throwaway store would make new saves appear durable. The Debug-only `-ui-testing -simulate-store-open-failure` seam stops before any store opens and permits safe visual checks.
- **Alternative considered:** Crash or fall back to an in-memory library. Rejected because the first gives no recovery guidance and the second risks silent data loss.

## 2026-11-09 (Bring the F17 newer-record safeguard into Chapter 2)

- **Decision:** Skip same-ID links, snippets, and collections when the local `modifiedAt` is newer than the backup. Count skipped bookmarks as duplicates; equal/newer backups keep existing semantics, with the same rule in capacity preflight.
- **Known limit at Chapter 2:** `modifiedAt` also changed after metadata fetches, opens, and collection deletion. Chapter 4 F21 removes the open/metadata bumps; collection deletion remains a user edit, so restoring an older collection can still restore it empty.
- **Why:** Geoff approved this part of F17 during purge review. An older tombstone must not replace a later restore and make it eligible for permanent deletion; an older record must not erase newer edits or free capacity.
- **Alternative considered:** Keep unconditional overwrite or include the remaining kind-collision change. Rejected; the date safeguard is brought forward, while the kind-collision decision remains in Chapter 4.

## 2026-11-09 (Retry missing paywall products within Storefront isolation)

- **Decision:** Reload a missing product when the paywall opens. Reject overlapping loads and ordinary UI-test loads; retain the `-storekit-audit` exception. Show only a StoreKit price, with progress while a missing product loads.
- **Known limit:** A request during another load, purchase, or restore returns without queuing a retry. If no product arrives, reopening the paywall retries.
- **Why:** A failed launch lookup needs a retry, but paywall appearance must preserve UI-test isolation and must not invent a price.
- **Alternative considered:** Keep the fixed price fallback or retry directly through StoreKit in the view. Rejected because these bypass the product state or the UI-test guard.

## 2026-11-09 (Purge expired deletions after duplicate cleanup)

- **Decision:** Run the accepted 30-day purge on activation, after reconciliation. Retain an expired link while any active link shares its normalized URL; apply the age rule normally to images and snippets.
- **Why:** Geoff accepted scheduled hard deletion on 2026-11-09. The active-copy guard narrows the race where purge deletes a canonical record while another device revives it and removes the active duplicate.
- **Accepted limit (Geoff, 2026-11-09):** A local-only check cannot protect a remote restore that CloudKit has not delivered. Geoff reported the [two-device purge/restore check](docs/superpowers/archive/cloudkit-device-matrix.md#chapter-2-purgerestore--2026-11-09) passed on 2026-11-10; this observed outcome does not remove the local-only limit.
- **Existing date limit:** When both independent duplicates are deleted, reconciliation can retain the older canonical deletion date. The 30-day purge uses that date; reconciliation semantics are unchanged here.
- **Alternative considered:** Purge every expired record without checking active links. Rejected because concurrent cleanup could remove both copies. Keep deterministic reconciliation and its revive policy unchanged.

## 2026-11-09 (Process one pending record per library task)

- **Decision:** Key the library task by the oldest active pending link's `persistentModelID` and URL, and enrich only that record. A URL change restarts the task and invalidates the old result. Activation retries only due failed links, up to 20; the existing batch API keeps its default behavior for other callers.
- **Why:** Count changes restart batches mid-fetch and miss same-count replacements. Clone UUIDs are shared. Keep cancellation and liveness guards; discard late results after another refresh or a saved deletion in another context.
- **Known limit:** A store-query error can leave the first pending link queued until the library reopens. An older imported or synced link can cancel one in-flight fetch; ordinary provider failures leave the queue and retain the hourly retry.
- **Alternative considered:** Keep the original count-keyed 20-link batch from `a6151f9`. Rejected after Task 2.1 review because it can repeat fetches and overlap activation work.

## 2026-11-09 (Save each metadata result before the library task restarts — superseded)

Historical decision from `a6151f9`, superseded by the review correction above. The original activation path also selected pending links; its stated separation below was not implemented until the correction.

- **Decision:** Start a 20-link batch when the active pending-link count changes. Save each result; skip UI-test launches and leave hourly failed retries in the activation task.
- **Why:** The count changes as previews finish, so SwiftUI can cancel and restart the task. Cancellation must keep unfinished links pending and preserve completed saves.
- **Alternative considered:** Save only at the end of a batch. Rejected because a task restart can interrupt the batch before that save.

## 2026-11-09 (Keep identical copies from a double import)

- **Decision:** Duplicate cleanup never deletes a record it cannot tell apart from the one it keeps. Two links with the same `id` and `createdAt` both stay, and a group made only of such copies is not touched. The record kept in a group is always the earliest by `createdAt`, then `id`; `deletedAt` never decides it.
- **Why:** In 1.1.0, importing one backup on two devices made each device hard-delete the other's copy, so the links vanished on both after sync. A rule that depends on local fetch order or on a field that syncs late cannot be safe across devices.
- **Cost, accepted by Geoff as an interim fix:** the copies stay visible until the user deletes one. An import updates only one copy of a snippet pair. The free-limit preflight counts an equal-id pair once, so a free user who holds such pairs can pass the cap by that number.
- **Condition (Geoff):** if no permanent fix follows, record that here and say it in the release notes. The permanent fix needs a new synced field and a Production CloudKit deploy; it is on the TODO Watch List.
- **Alternative considered:** choose the survivor by "earliest active record". Rejected in review: two devices can see different `deletedAt` values and delete different records.
- **Update 2026-11-11:** 1.1.1 shipped this interim fix, and its release notes disclose the limit. The trigger occurred, so the permanent fix moved from the TODO Watch List to Backlog.

## 2026-11-06 (Ship 1.1.0 as build 15 with menu bar checks open)

- **Decision:** Archive and upload 1.1.0 (15) from merged `main` for iOS and macOS. Accept the 2026-11-04 Mac mini test runs as the pre-merge suite. Ship with five Mac menu bar checks unchecked (Links and Images items, Open Tucked with the window open, Dock-click reopen, light mode, window close in a Release build).
- **Why:** Geoff's call. Build 15 is built from the merged `main` that the tag will name. App code is the same as TestFlight build 14, which carries the device validation; only UI-test files changed after build 14. The open menu bar checks are not 1.1.0 gates.
- **Alternative considered:** Reuse build 14 for the App Store version. Rejected by Geoff in favor of a build cut from `main`.

## 2026-11-04 (Watch iPad resize behavior across beta updates)

- **Decision:** Leave Tucked's layout code unchanged. Track the iPad Pro resize symptom as suspected iPadOS behavior and repeat the comparison after the next beta. Geoff agrees on 2026-11-04.
- **Why:** The physical iPad Pro 11-inch M5 comparison recording shows similar movement in Files and Settings on iPadOS 27.3 Developer Beta. It does not establish a beta-specific regression.
- **Alternative considered:** Add a Tucked layout workaround now. Rejected because the evidence does not isolate a fault in our code.

## 2026-11-04 (Mac UI tests ignore saved window state)

- **Decision:** Every Mac UI test launch starts with `--` and ends with `-ApplePersistenceIgnoreState YES`, through `XCUIApplication.tucked()` in `BookmarkCollectionsUITests/TuckedLaunch.swift`. The app launch path is unchanged.
- **Why:** Saved window state belongs to the bundle ID, so the Debug test build shares it with the `~/Applications` and TestFlight copies. A copy that closes its window and stays in the menu bar leaves state with no window. XCTest launches restore it and show no window. A bare value after a flag (`YES`, `NO`, `0`) without a leading `--` also suppresses the initial window under XCTest (symptom proven, AppKit mechanism not confirmed). Evidence is in the [1.1.0 validation note](docs/superpowers/archive/2026-11-04-1.1.0-validation.md#mac-ui-suite-failure-2026-11-04-root-cause-found-harness-fixed).
- **Alternative considered:** `.restorationBehavior(.disabled)` or opening the window at launch in the app. Rejected because it changes shipped behavior for a test-only problem. Normal `open` launches still show the window with the same state.

## 2026-11-03 (Use the current installed Mac Share extension)

- **Decision:** Install the current Mac Release build in `~/Applications/Tucked.app` and register its extension. Keep the protected App Store copy in `/Applications` unchanged.
- **Why:** Safari was running the old extension despite the new app running from Xcode. macOS denied replacing or moving the protected copy. PlugInKit selects the user-installed extension, and Geoff confirms Mac text sharing works (2026-11-03).
- **Alternative considered:** Change capture logic for the old error message. Rejected because the running extension predated highlighted-text support.

## 2026-11-03 (Share text as snippets without guessing a source)

- **Decision:** Explicit text attachments become snippets unless the whole value is a web URL. Preserve a separate URL from the same extension item as the source. Content text alone is supported; URL-only descriptions remain link metadata.
- **Why:** Live Safari shares use `public.plain-text` for a selection and `public.url` plus page-title content text for an ordinary page. The tested selection supplies no source URL. Image attachments retain precedence over captions.
- **Alternative considered:** Prefer every item description over URLs, or replace the capture model with an enum. Rejected because the first misclassifies normal Safari shares and the second adds unnecessary changes. Mac keeps Quick Save.

## 2026-11-03 (Close the Share report without a speculative storage fix)

- **Decision:** Close Step 3 after Geoff confirms sharing works. Keep the old free-limit block as the likely Save/Retry cause. The separate historical container-open error remains unexplained.
- **Why:** The November 2 fix explains the ineffective Save/Retry behavior, and all 48 targeted tests pass. Original failure logs are absent.
- **Alternative considered:** Change storage or entitlements without a current failure. Rejected because no current evidence supports that change.

## 2026-11-03 (Large-text sidebar rows give titles their own line)

- **Decision:** At accessibility text sizes, place the icon and count above the full-width destination title. Keep native selection and the standard-size row layout.
- **Why:** The iPad mini recordings show icons and count badges taking space from labels, which splits words in the narrow sidebar.
- **Alternative considered:** Reduce the font or truncate destination names. Rejected because the row can adapt while retaining the requested text size and full labels.

## 2026-11-03 (Polish adapts to maximum text size)

- **Decision:** Use three selection-action columns at accessibility sizes and five otherwise. Stack the Collections add button when the heading needs room. Use a grouped Mac Info form.
- **Why:** Keep the grid within its viewport and keep controls readable. Native accessibility menus hide SF icons, so the compact `New 📁` title retains the full `New Collection` accessibility label.
- **Alternative considered:** Cap accessibility fonts or shrink labels. Rejected because layout can adapt without reducing the requested text size.

## 2026-11-03 (UI tests preserve launch state and target visible cards)

- **Decision:** Mac paywall tests put `--` before value arguments. iPhone context-menu tests require the whole card on screen before a long press.
- **Why:** Mac value arguments suppress the initial window without the separator. XCTest can report a partly visible card as hittable while its center is offscreen.
- **Alternative considered:** Extend timeouts or change app startup. Rejected because both failures come from test setup and gestures.

## 2026-11-04 (Mac menu bar helper keeps the app running)

- **Decision:** Closing the Mac library window no longer quits the app. The menu bar item stays, and Open Tucked reopens a single-instance library window. Menu items open the library window on that view; they do not show an inline list.
- **Why:** A menu bar helper is useless if closing the window quits. Open Tucked and the Dock icon keep a visible way back, which preserves the guideline 4 fix. Reusing the library window keeps scope small and needs no new UI.
- **Alternative considered:** A Settings toggle for the menu bar item, or an inline popover list. Rejected for scope; revisit if users want to hide the item. The "Stash menu" reference was not available, so item behavior is an assumption.

## 2026-11-03 (One shared 1.1.0 update)

- **Decision:** Reconcile `main` into `dev/visual-polish` before polish acceptance. Then diagnose Share failures, add highlighted-text capture, and add the Mac menu bar helper. Package iOS and Mac as 1.1.0.
- **Why:** Both iOS hotfixes must remain in the combined source. A separate Mac 1.0.2 is outside the current queue. Clipboard capture depends on the highlighted-text result.
- **Alternative considered:** Test the old polish branch or schedule a separate Mac 1.0.2. Rejected because the branch lacks the hotfixes and the shared update aligns the platforms.


## 2026-11-02 (Paywall must be reachable without hitting the limit)

- **Decision:** Settings shows Unlock and Restore Purchases while Tucked for Life is locked. The iOS Share sheet explains the free limit as a neutral message with no Save/Retry. Ship as 1.0.2 before the `dev/visual-polish` merge, which becomes 1.1.0.
- **Why:** The IAP was approved with the Mac review, so the cap now applies everywhere. The paywall appeared only after a failing in-app save, Restore existed only inside the paywall, and the Share sheet's red error looked like a bug. A device test found no purchase path outside a failing save.
- **Alternative considered:** An Open Tucked button in the iOS Share sheet, and bundling visual-polish into 1.0.2. Rejected: opening the app from an iOS extension is unreliable, and visual-polish is a large, device-untested change that would sit under a revenue fix.

## 2026-10-31 (iOS 1.0.1: cap only when Tucked for Life is on sale)

- **Decision:** Enforce the free cap only after StoreKit has returned the Tucked for Life product. The app's Storefront writes `tuckedForLifeProductAvailable` to the app group; the repository default and JSON import preflight read `PaywallConfiguration.isEnforced`. Ship as iOS 1.0.1 from `v1.0-build10` with nothing from `main` or `dev/visual-polish`.
- **Why:** iOS 1.0 went live while the IAP sat in the Mac review, so users hit the paywall at link #11 with nothing to buy. This lifts the cap now and restores it with no further update when the IAP is approved.
- **Alternative considered:** Turn the cap off in 1.0.1 and turn it back on in a later update. Rejected because it needs a second review, and its timing depends on two separate App Review queues.

## 2026-10-29 (Explicit grid widths replace the width-bucketed `.id()`)

- **Decision:** The library grid computes its column count and cell width from the `GeometryReader` width, uses `.fixed` `GridItem`s, and gives each card `.frame(width:)`. The `.id(Int(width / 20))` reset is removed. Column bounds (160–210pt) and spacing are unchanged.
- **Why:** Geoff reported the grid shuddering during iPad resize. Every 20pt the `.id()` reset tore down the grid, reset its scroll state, and re-decoded every visible preview. An explicit width is a view input, so cells re-render at the new width instead of depending on LazyVGrid re-proposing size, which was the original stale-geometry bug.
- **Alternative considered:** Keying `.id()` on column count only — rejected, it would keep the stale-geometry bug for every resize that stays within one column count.
- **Status:** Physical iPad mini resize accepted with Step 2 per Geoff on 2026-11-03. The iPad Pro report on 2026-11-04 is now a watch item for suspected iPadOS behavior, following the comparison with Files and Settings. See the November 4 decision above.

## 2026-10-25 (Settings links for review)

- **Decision:** Settings → About opens three live pages: Privacy Policy (`https://www.loweffortapps.app/privacy/`), Support (`https://www.loweffortapps.app/support/`), and the company site (`https://www.loweffortapps.app/`). The marketing version stays 1.0.
- **Why:** App Review can reject a build whose Settings screen has no way to reach the privacy policy, support, or the developer site. The pages already exist. Leaving the version at 1.0 means the same change can resubmit with 1.0 or land as the first 1.1 merge.
- **Alternative considered:** A Tucked product page, a `mailto:` support row, or a 1.1 version bump now. Rejected because the product page is not the launch page yet, Support is the page already used as the support URL, and a version bump would force this onto 1.1 before Review asks.

## 2026-10-24 (Share intent and accessible recovery)

- **Decision:** Keep Share-specific preservation in repository mutations. Quick Save preserves organization; interactive controls load existing values. Fill only missing title/image fields in the durable primary save.
- **Why:** Share defaults and missing metadata must not erase saved user data or consume a second slot. Generic import/editor defaults keep their current semantics.
- **Alternative considered:** Change every repository save default. Rejected because explicit None/off and imports must still work.

- **Decision:** Use one full-width card column at accessibility text sizes. Start the Mac Share surface at 420 x 320 with a scrolling message; typed free-limit recovery opens the exact containing app and cancels the unsaved request.
- **Why:** Running iPhone captures showed word fragments in narrow cards. Mac recovery must keep actions reachable and must not report an unsaved item as complete. Live Mac host sizing/opening remains an acceptance gate.
- **Alternative considered:** Shrink fonts, retain fixed 360 x 200 content, or open by display name. Rejected because each weakens accessibility or can select another build.


## 2026-10-23 (Verified lifetime transactions deliver access)

- **Decision:** Apply verified lifetime purchase/update transactions before finishing them. Use the latest verified transaction, including its revocation state, for startup and restore. Close the paywall when access becomes unlocked.
- **Why:** Local Mac testing exposed an empty `currentEntitlements` projection for about 0.7 seconds after a verified purchase. Reading that projection once left access locked; product-catalog availability must also remain independent of ownership.
- **Alternative considered:** Wait or retry the projection before granting access. Rejected because the verified lifetime transaction already provides the required ownership evidence.

## 2026-10-23 (The Mac share view sets its own size)

Historical: the 2026-10-24 accessible recovery decision above supersedes the fixed 360 x 200 frame and free-limit Retry behavior.

- **Decision:** The macOS `ShareViewController.loadView` creates its view with an explicit 360 x 200 frame. Mac failure screens use a plain-stack `MacShareFailureView` inside that frame. One `Color(nsColor: .windowBackgroundColor)` background is applied where the controller hosts SwiftUI content. The iOS `ShareStoreFailureView` stays under `#if os(iOS)`.
- **Why:** Mac Share ▸ "Save to Tucked" looked like a silent failure. Two causes. First, the free-bookmark limit (10 active) blocked the saves: the TestFlight build read Pro as locked. The likely reason is that the earlier test purchase went through the local `Tucked.storekit` file, which does not carry to TestFlight (not confirmed). After a TestFlight sandbox purchase, saves worked, so the share code had not regressed. Second, the failure was invisible: `loadView` created `NSView()` with a zero frame and set only `preferredContentSize`, and ShareKit does not size the view from it. The log showed `view={{0, 0}, {0, 0}}`, so nothing was visible and Safari only dimmed. With the frame set, the log shows `{{0, 0}, {360, 200}}` and the failure card draws. `MacShareFailureView` is the version seen drawing and fits 200 pt. `ContentUnavailableView` was never tried at that size and would probably need more height.
- **Alternative considered:** Raising or floating the share window. Rejected, and do not retry: ShareKit resets the window level within 0.3 ms, the extension window reports not-on-screen even on a normal share, and the view is drawn remotely in Safari. An offscreen `ImageRenderer` test suggested `ContentUnavailableView` draws nothing, but that was a limit of `ImageRenderer`, not the cause.

## 2026-09-21 (The Mac app needs outgoing network access)

- **Decision:** Set `ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES` for the
  `BookmarkCollections` target. Xcode then emits
  `com.apple.security.network.client` for the sandboxed macOS app.
- **Why:** The main app fetches link metadata with `LPMetadataProvider`. With
  outgoing network disabled, every Mac fetch failed, so Mac-created bookmarks
  showed a blank preview and a domain-only title. The previews that did appear
  on Mac came from iOS enrichment or the Share Extension over CloudKit. The
  Share Extension already declared the entitlement, which is why share-sheet
  saves kept their previews.
- **Alternative considered:** Let iOS own all enrichment and keep the Mac app
  offline — rejected because the Mac is a first-class platform and must
  populate its own previews.

## 2026-09-21 (Failed metadata is retryable, and empty metadata never clears a preview)

- **Decision:** `MetadataEnricher` retries a `.failed` link after one hour, and
  it fetches never-fetched `.pending` links before retries. A successful fetch
  that returns no preview or favicon keeps the stored image instead of clearing
  it.
- **Why:** LinkPresentation fails transiently (timeouts, `LPErrorDomain`
  "Frame load interrupted", rate limits). The old code marked such a link
  `.failed`, and `enrichPending` only selected `.pending`, so one temporary
  failure left the bookmark blank permanently. In a real library, six of seven
  blank link previews fetched successfully on the next attempt. Many pages also
  have no `og:image`, so a nil image is a normal result, not a reason to erase a
  good preview.
- **Alternative considered:** Retrying every failed link on every scene
  activation — rejected because it refetches dead URLs on each launch and
  rewrites `lastMetadataRefreshAt` each time. An `og:image` HTML fallback for
  pages LinkPresentation cannot preview is a separate change, not part of this
  retry fix.

## 2026-08-30 (Distribution product uses the public app name)

- **Decision:** Keep the Xcode target, bundle identifier, and Swift module as
  `BookmarkCollections`, but set the app product name and executable to
  `Tucked`. The archive now contains `Tucked.app`.
- **Why:** macOS TestFlight and LaunchServices use the packaged application
  name for the Applications/Launchpad entry. `CFBundleDisplayName` and
  `CFBundleName` already said Tucked, but the package was still
  `BookmarkCollections.app`.
- **Alternative considered:** Change only another Info.plist name — rejected
  because the archive path would remain `BookmarkCollections.app`.


## 2026-08-29 (Share storage failures are safe for people, detailed for debugging)

- **Decision:** Keep the underlying shared-store error in local logs. Show a safe recovery message in the Share extension instead of raw storage details.
- **Why:** Raw SwiftData and CloudKit errors are not useful in a Share Sheet. The local log preserves the evidence needed to diagnose a real failure.
- **Alternative considered:** Expose the technical error in the Share Sheet. Rejected because it leaks implementation details without telling the person what to do.

## 2026-07-18 (Local-first SwiftData with private CloudKit mirroring)

- **Decision:** Every supported device keeps a complete local SwiftData library. User mutations save to SwiftData before metadata enrichment or CloudKit work begins. CloudKit mirrors the private store rather than acting as an online API dependency.
- **Why:** Losing connectivity can't lose a valid URL if the write path never depends on the network.
- **Alternative considered:** Treating CloudKit as the source of truth (online-first) — named directly in the original design ("rather than an online API dependency") and rejected; it would make the app unusable offline and couple every save to network/CloudKit availability, unacceptable for a bookmark-capture tool meant to work instantly from the Share Sheet.

## 2026-07-18 (One collection per bookmark)

- **Decision:** A bookmark belongs to zero or one collection. Favorite is a separate, independent boolean rather than a pseudo-collection.
- **Why:** Keeps the library's organizational model predictable while still covering the primary ways people sort bookmarks.
- **Alternative considered:** Multi-label tags — rejected for v1, deferred to the Backlog in TODO.md. Multi-membership adds real UI and reconciliation complexity for a v1 that already covers the primary organization flows with single-collection + Favorite.

## 2026-07-18 (Normalized URL identity and deterministic reconciliation)

- **Decision:** Normalize tracking parameters, fragments, host casing, and default ports before comparing URL identity. Ordinary saves update or restore an existing normalized URL. When separate offline devices create conflicting records, reconciliation keeps the earliest-created UUID, ORs the Favorite flags together, takes the most recently modified title/collection, and removes the redundant record.
- **Why:** Normalization prevents the same link with different tracking params from creating duplicate bookmarks. The reconciliation rule set gives a deterministic outcome for the offline-multi-device conflict case without a server-side authority, and OR-ing Favorite means a favorite can't be silently lost by a merge.
- **Alternative considered:** none recorded — decision predates this format.

## 2026-07-18 (Soft deletion before permanent removal)

- **Decision:** Deletion first writes a `deletedAt` timestamp and moves the bookmark to Recently Deleted. Permanent deletion is a separate, explicit, confirmed action. Aged deleted records auto-purge after 30 days.
- **Why:** A soft-delete timestamp is what makes deletion synchronizable and recoverable across devices — an immediate hard delete can't be undone or safely merged if two devices see conflicting delete/edit events.
- **Alternative considered:** none recorded — decision predates this format.

## 2026-07-18 (Portable backups over proprietary archives)

- **Decision:** Two export formats: JSON as the lossless full backup (preserves identifiers and collection/Favorite structure), and Netscape bookmark HTML for interoperability with other bookmark tools. Neither includes cached preview images.
- **Why:** JSON round-trips everything the app needs to fully restore state; HTML is the de facto universal bookmark interchange format other apps can read. Preview images are derived/cache data, not source of truth, and would bloat the export for no durable benefit.
- **Alternative considered:** A proprietary/binary archive format — rejected in favor of these two open, portable formats (the decision's own title: portable backups over proprietary archives).

## 2026-07-18 (Share Extension uses the shared durable store)

- **Decision:** The Share Extension writes to the same App Group SwiftData store and CloudKit container as the main app. It reports completion only after the local repository save succeeds; metadata enrichment starts concurrently but never delays Save.
- **Why:** Guarantees the extension's "saved" confirmation is truthful — it really is in the durable store, not just queued — and keeps the save path instant even though metadata fetch can be slow or fail.
- **Alternative considered:** none recorded — decision predates this format.

## 2026-07-18 (System UI and no external dependencies)

- **Decision:** Use only system SwiftUI/Apple frameworks for navigation, forms, import/export, sharing, alerts, commands, and accessibility. No third-party libraries, analytics/telemetry SDKs, custom accounts, or non-CloudKit sync servers.
- **Why:** Matches the standing Low Effort Apps privacy-first, no-dependency policy — smaller maintenance surface, no vendor lock-in, no data leaves Apple's ecosystem.
- **Alternative considered:** none recorded — decision predates this format (mirrors a standing cross-project policy rather than a one-off in-project tradeoff).

## 2026-07-18 (Honest sync health)

- **Decision:** Settings shows CloudKit account availability and actionable lookup errors only — never a fabricated "last synced at" timestamp.
- **Why:** CloudKit doesn't expose a trustworthy app-level "everything is synced" signal, so displaying one would just be a plausible-looking lie.
- **Alternative considered:** Displaying an approximate/best-guess last-sync timestamp anyway — named directly in the original text ("never invents last-sync evidence") and rejected.

## 2026-07-19 (Width-bucketed `.id()` to defeat stale LazyVGrid cell geometry on iPadOS resize)

- **Decision:** Wrap the library grid's `ScrollView` in a `GeometryReader` and key `.id(Int(proxy.size.width / 20))` on it, forcing `LazyVGrid` to fully discard and rematerialize its cells once available width crosses a ~20pt bucket, instead of relying on `LazyVGrid` to relayout existing cells in place.
- **Why:** iPadOS 26's continuous freeform window resizing does not reliably re-propose a fresh width to already-materialized `LazyVGrid` cells; mid-drag, cells retain stale geometry. Because `BookmarkCard`'s preview area is `Color.clear.aspectRatio(16/9, contentMode: .fit).overlay { preview }.clipped()`, that stale geometry gets clipped against the new cell bounds, producing a torn "window shade" artifact. Confirmed iPadOS-only (not Mac) on a physical iPad Pro 11" (M5) running iPadOS 26.5, and confirmed pre-existing — not a regression from the same-day column-band unification (see git history / user confirmation, 2026-07-19).
- **Alternative considered:** A coarser bucket — rejected, risks visible bucket-boundary snapping. Invalidating on every width change — rejected, defeats the purpose of `LazyVGrid` cell reuse. The 20pt bucket is a conservative, untested-at-finer-granularity starting point; revisit if resize still feels janky (tracked in TODO.md Backlog).

## 2026-07-19 (Image bookmarks ride the existing Bookmark model)

- **Decision:** Image-kind bookmarks reuse the existing `Bookmark` model via a `kind` field (`link`/`image`) rather than a separate `SavedImage` model. Image bytes live in the existing `previewImageData` field; `urlString`/`normalizedURLString` are empty for image bookmarks.
- **Why:** Collections, favorites, soft delete, CloudKit sync, and existing queries work unchanged. `kind` is a CloudKit-safe additive field with a default, so it doesn't require a schema migration story beyond the usual additive-field handling.
- **Alternative considered:** A separate model for images — rejected for duplicating the entire lifecycle machinery (collection membership, favorite, soft delete, CloudKit mirroring, query/sort plumbing) for a second time.
- **v1 consequence:** JSON/HTML export and import predate `kind` and only handle URLs, so image bookmarks are excluded from both export formats until an image-capable backup format is designed (tracked in TODO.md Backlog).

## 2026-07-19 (Curated accent palette)

- **Decision:** Ship a curated 7-swatch accent system (Grape, Coral, Amber, Cherry, Fern, Teal, Graphite) — swatch key stored, `{dark, light}` pair resolved per theme, text stays neutral — with Graphite as the default and native `List` selection for v1.
- **Why:** Free color wells let users pick unreadable accents; pre-tuned pairs guarantee contrast in both themes; Graphite is the understated, most-native default.
- **Alternative considered:** A free color well with a per-theme contrast clamp (lighten on dark / darken on light) — rejected as more machinery for a worse curated feel. Also deferred: custom pill+left-bar sidebar selection styling from the Tucked mockups (tracked in TODO.md Backlog).

## 2026-07-19 (v1 image capture is iOS-only)

- **Decision:** v1 image capture is iOS-only via the share extension; the Mac views synced images but cannot capture them.
- **Why:** The share extension target is iOS-only (always has been), Mac capture paths (drag-and-drop, file importer) are separate work, and shipping a clean iOS capture path now beats holding the feature.
- **Alternative considered:** Adding Mac drag-and-drop import to the branch — deferred to Backlog to keep v1 tight.

## 2026-07-19 (Grape as default accent)

- **Decision:** The out-of-box accent default is Grape, not Graphite.
- **Why:** Device verification confirmed the code-review concern — Graphite's gray tint makes button text read as disabled. Grape is the on-brand icon purple and reads unambiguously interactive.
- **Alternative considered:** Keeping Graphite (the design frame's "most-native" pick) — rejected after seeing it on device; Graphite remains available in the picker.

## 2026-07-19 (Sidebar pill selection)

- **Decision:** Replace native sidebar selection with the custom accent pill (Buttons writing the selection binding inside `List(selection:)`, custom `listRowBackground`); also retire the stale blue `AccentColor` asset in favor of the Grape pair.
- **Why:** macOS native selection paints from the compiled asset accent and can't follow the runtime accent, so any non-blue accent clashed; owning the row background is the only way selection follows `AppAccent`.
- **Alternative considered:** Keeping native selection and only updating the asset to Grape — rejected because selection would still ignore the user's chosen accent. Accepted losses (macOS sidebar keyboard nav, pressed/hover affordance) tracked in TODO.md Backlog.

## 2026-07-23 (One multiplatform Share extension)

- **Decision:** The existing Share extension target supports both iOS and macOS. It keeps platform-specific UIKit/AppKit hosting and signing configuration around one shared capture model, form, repository save path, App Group store, and CloudKit container. This supersedes the 2026-07-19 decision that v1 image capture is iOS-only: links, text links, and images can now be captured from Share surfaces on both platforms.
- **Why:** The accepted inputs and durable local-first save semantics are the same on both platforms. Sharing the target keeps URL normalization, image downsampling, Collection/Favorite behavior, and completion-after-persistence rules aligned without duplicating product logic.
- **Alternative considered:** Separate iOS and macOS Share extension targets — rejected because their only meaningful differences are host-controller and platform-signing details; separate targets would duplicate the capture UI and create two persistence paths that could drift.

## 2026-07-23 (macOS Share uses capture-first Quick Save)

- **Decision:** On macOS, choosing **Save to Tucked** immediately saves the
  shared link or image with no collection and Favorite off. The extension may
  show brief progress and exposes Retry/Cancel only after failure. iOS and
  iPadOS retain the interactive Collection and Favorite form.
- **Why:** Safari hosts the extension in a ShareKit-owned system dialog, so
  the Collection picker becomes a native menu nested inside Safari's Share
  interaction. Live verification showed that the menu functions but the
  layered interaction is awkward and is not Debug-specific. Tucked already
  persists directly into the shared App Group store, so capture can finish
  without launching the containing app.
- **Alternative considered:** Keep full cross-platform UI parity — rejected
  because the macOS host interaction is needlessly layered. Add a preference
  or a second Share action — rejected as extra settings/target complexity for
  a capture path intended to be immediate.

## 2026-07-25 (The Mac gets its own install script, installing to /Applications)

- **Decision:** macOS installs through `scripts/install-mac.sh`, which builds,
  copies the product to `/Applications/Tucked.app`, prunes dead LaunchServices
  registrations, re-registers the installed path, and launches from there.
  `scripts/install-all-devices.sh` calls it instead of carrying its own Mac
  branch. The bundle is installed as `Tucked.app`, not `BookmarkCollections.app`.
- **Why:** The Mac branch built and then `open`ed the product in place from
  `build/DerivedData`. That is a launch, not an install: it is the same shape as
  the iPhone/iPad branch minus the `devicectl device install` step. The only
  copy therefore sat in a build directory, where the next rebuild, a macOS UI
  test run, or `scripts/reset-ui-tests.sh` removed or replaced it — which is why
  the Mac app "stopped running after about a day" and had to be relaunched from
  Xcode. Nothing was expiring; the signing certificate and provisioning profile
  were valid for another year. The `Tucked.app` file name is required separately:
  Finder and Spotlight match applications on the bundle's file name, and
  `CFBundleDisplayName` alone does not make "Tucked" findable.
- **Alternative considered:** Parameterizing the combined script's Mac branch —
  rejected, the branch was structurally wrong rather than mistuned. Building the
  Mac install as Release to escape the bundle-id collision with the macOS UI test
  suite — rejected for now because Release signs into the Production CloudKit
  environment, whose schema is not yet deployed; `scripts/reset-ui-tests.sh` was
  scoped to DerivedData paths instead. Revisit `CONFIGURATION=Release` once the
  Production schema ships.

## 2026-07-30 (Untuck: lastOpenedAt + Forgotten filter destination)

- **Decision:** Approach A — additive `lastOpenedAt`, Forgotten as `LibraryDestination`,
  Surprise me from current visible set; pure `UntuckRules` for membership/candidates.
- **Why:** Anti-hoard surface with minimal architecture; expandable to a hub sheet later.
- **Alternative considered:** Untuck hub sheet first (B); age-only without open tracking.

## 2026-08-12 (Native system accent)

- **Decision:** Remove the curated accent palette, Settings → Appearance, and custom sidebar pill selection. Use the platform accent and native `List` selection.
- **Why:** The picker forced custom selection chrome that felt less native than the rest of the app.
- **Alternative considered:** Keep Grape as a compiled `AccentColor` with no picker — rejected; that is still an app-owned color rather than the system accent.
- **Supersedes:** 2026-07-19 Curated accent palette, Grape as default accent, and Sidebar pill selection. Leave those entries in place and treat this one as current.

## 2026-08-28 (Snippets reuse the bookmark model rather than getting their own)

- **Decision:** A snippet is a `Bookmark` with `kind == .text`, a `snippetBody`, and an empty `normalizedURLString`. It is not a separate SwiftData model.
- **Why:** Every library behavior a snippet needs already exists on `Bookmark`: collections, Favorite, soft delete, Recently Deleted, Forgotten, search, sorting, and CloudKit mirroring. A second model would have had to reimplement all of it and then be merged back at every destination. The empty normalized URL is what keeps snippets out of link de-duplication, and image bookmarks already rely on the same trick.
- **Alternative considered:** A separate `Snippet` model with its own repository. Rejected: it doubles every destination, every sort, and every backup path for one differing field.

## 2026-08-28 (Opening a snippet opens its editor, and that counts as opening it)

- **Decision:** Opening a snippet presents `SnippetEditorView` and calls `markOpened`.
- **Why:** A snippet has nowhere else to open. Making the editor the viewer avoids a read-only surface that duplicates the editor's layout. The `markOpened` call is not cosmetic: without it, a snippet read every week still falls into Forgotten after 30 days and can never leave, because Forgotten keys on `lastOpenedAt` being nil.
- **Alternative considered:** A separate read-only snippet viewer, matching `ImageViewerView`. Rejected: an image viewer earns its own surface because zoom and full-screen are not editing affordances. Text has no equivalent.

## 2026-08-29 (A custom selection-bar "container" that looks oversized is the background, not the buttons)

- **Decision:** `LibraryGridView`'s multi-select bottom bar (`selectionBar`) dropped its `.background(...)` entirely and switched from fixed `HStack(spacing:)` to `Spacer()`-separated full-width icons. It also switched to icon-only labels (`.labelStyle(.iconOnly)`) and `.buttonStyle(.plain)`, fixing an earlier bug where text labels wrapped into a letter-stack ("Fa/vo/rit/e") under space pressure.
- **Why:** Once the labels were icon-only, the bar still looked "too large" to the eye. Four rounds of shrinking the outer `.padding()` (18/10 → 14/6 → 10/4) and adding `.buttonStyle(.plain)` produced **zero visible change on a live device**, each verified on the correct branch with a clean build and fresh install. That null result was the actual signal, not noise: a diagnostic swap to an extreme `.padding(40)` + `Color.red` background *did* visibly balloon, proving the build pipeline was fine and ruling out "stale build" as the explanation. A follow-up diagnostic (same small padding, `.bar` material swapped for a plain `Color`) rendered identically, ruling out the material itself. The real cause was never padding, button style, or background material — it was that a `.background(...)` on the HStack draws a visible card sized to the group's total footprint (which includes each button's own ~44pt minimum tap target), and *any* visible card around correctly-sized icon buttons reads as "a big gray box." Removing the background outright, so the icons float directly over content with no card to look oversized, fixed it immediately — no button-level frame override needed.
- **Alternative considered:** Overriding each button's `.frame()` below Apple's 44pt minimum touch-target guideline to force the visible box smaller — this was raised as the last remaining lever once padding/style/material were eliminated, but rejected as an accessibility trade-off, and turned out to be unnecessary once the actual culprit (the background itself) was found.
- **Note for next time:** This exact "custom icon toolbar looks oversized" symptom was suspected to have been hit and fixed before in another Low Effort Apps project (Task(ed), AisleWise/List-Happens, or Muzzletoff/EveryPaw), but a search of all three repos' current code, docs, and full git history turned up no matching fix or even a bottom selection toolbar at all. This entry exists so the next occurrence — in this repo or another — has an actual example to find: check for an unnecessary `.background(...)` behind icon-only buttons before touching padding, spacing, or tap-target size.

## 2026-08-29 (Ten free active bookmarks, then one lifetime unlock)

- **Decision:** Tucked allows 10 active bookmarks for free, then offers Tucked for Life as a $4.99 universal non-consumable purchase. Links, images, and snippets share the same cap; deleting frees a slot. Export and existing-bookmark access remain free.
- **Why:** Ten saved items gives a practical trial without a subscription or a time-limited trial. A single purchase keeps the product and support surface small across iPhone, iPad, and Mac.
- **Alternative considered:** A one-week free trial or separate per-platform unlocks — rejected. The free library already lets people evaluate the app, and universal purchase avoids asking the same customer to buy Tucked for Life again on another device.
- **Release handling:** Beta archives compile with the cap disabled. Release archives compile with it enabled. The app does not infer TestFlight status from a receipt.

## 2026-10-15 (Revive the paywall at $4.99 with a new product ID)

- **Decision:** The paywall branch is rebased onto v1.0 `main`. The price drops from $7.99 to $4.99. The product ID changes to `com.loweffortapps.BookmarkCollections.tuckedforlife`. "Tucked Pro" wording becomes "Tucked for Life".
- **Why:** The first IAP was deleted in App Store Connect, and Apple does not let a deleted Product ID be created again. v1.0 has no users other than the owner, so nobody needs an existing-user exemption and the paywall can land before the first public release.
- **Alternative considered:** Keep $7.99. Rejected by the owner in favor of an impulse-friendly one-time price.
- **Also:** The paywall copy leads with support for an independent developer (a fifth row) and adds a footnote that existing bookmarks stay accessible. The App Store Connect IAP review screenshot is the iPhone 6.9" paywall captured with `Tucked.storekit` attached to a run of `Tucked Release`.

## 2026-10-24 (Mac Bookmark menu commands target the last item acted on, not hover)

- **Decision:** On Mac, Open, Share, Copy Text, and Move to Recently Deleted act on the item the user last clicked, focused with the keyboard, or used Edit or Get Info on. The card under the pointer no longer becomes the target.
- **Why:** With hover targeting, moving the pointer to the menu bar crossed other cards and retargeted the command, and ⌘⌫ moved whatever card the pointer rested on to Recently Deleted. The spec requires commands to use the selected item.
- **Alternative considered:** A visible Finder-style selection (click selects, double-click opens) — deferred. It changes grid click behavior and is a redesign outside the bug block. The current target has no visible indicator.

## 2026-10-29 (System bars keep system sizing at accessibility text sizes)

- **Decision:** Leave the searchable "Search bookmarks" placeholder and the toolbar Cancel/Save buttons at system sizing. They do not grow with accessibility text sizes. Rely on the system's Large Content Viewer for these controls.
- **Why:** iOS caps the size of navigation and toolbar controls on purpose and offers Large Content Viewer instead. Overriding them would fight the system and risk clipped bars.
- **Alternative considered:** Replace the system search field and toolbar buttons with custom scaling views. Rejected because it breaks native behavior and adds layout risk for little gain.

## 2026-10-29 (Card footers keep even rows)

- **Decision:** Keep reserving a second title line on library cards at standard text sizes, so every grid row is the same height and the domain or date sits on the same line across a row.
- **Why:** Geoff compared both layouts on iPhone and iPad (`Visual Verification/Tucked/2026-10-29-1.1.0-review/final/footer-even-*` and `footer-tight-*`) and chose the uniform grid.
- **Alternative considered:** Tight footers: drop the reserved line and stretch each card to its row height, so the domain or date sits under the title and spare space moves to the card bottom. Rows of one-line titles get shorter, so row heights vary. Not adopted.
