# Architecture Decisions

The choices that still shape Tucked, and why. Checked against the 1.5.0 (22) code on 2026-12-27.

Each date links to the full entry in the [decision history](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md), which keeps every decision through 1.5.0, including superseded ones and the alternatives considered. If the two disagree, this file is current. Rules live in the [library contract](README.md#library-contract). Past checks are in the [verification matrix](docs/superpowers/archive/cloudkit-device-matrix.md).

Add new decisions at the end, under **New decisions**. Fold them into the sections above when a cycle closes.

## Library and sync

- **Save locally first; CloudKit only mirrors.** Losing the network must never lose a save. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-local-first-swiftdata-with-private-cloudkit-mirroring)
- **If the library cannot open, show an error and no temporary library.** Saves into a temporary one would look safe and then vanish. [2026-11-09](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-09-show-library-open-failures-without-a-fallback-store)
- **Links, images and snippets share one `Bookmark` model.** A second model would duplicate collections, Favorite, deletion, sync and backup. [2026-07-19](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-19-image-bookmarks-ride-the-existing-bookmark-model), [2026-08-28](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-08-28-snippets-reuse-the-bookmark-model-rather-than-getting-their-own)
- **One collection per item, with Favorite separate.** Tags add interface and merge complexity. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-one-collection-per-bookmark)
- **Duplicate links merge into the earliest record.** Every device must reach the same answer without a server. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-normalized-url-identity-and-deterministic-reconciliation)
- **Identical copies from a double import both stay.** Deleting either is a guess, and two devices once deleted each other's copy. The permanent fix needs a new synced field. <a id="2026-11-09-keep-identical-copies-from-a-double-import"></a>[2026-11-09](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-09-keep-identical-copies-from-a-double-import)
- **Deletion is soft, then purged after 30 days.** An expired link stays while an active copy shares its address. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-soft-deletion-before-permanent-removal), [2026-11-09](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-09-purge-expired-deletions-after-duplicate-cleanup)
- **Date Modified means a user edit.** Opens, previews and text recognition must not reorder the library or make a newer backup look older. <a id="2026-11-10-reserve-date-modified-for-user-edits"></a>[2026-11-10](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-10-reserve-date-modified-for-user-edits)
- **Library views do not sort items in the store.** Rows carry image data, so sorting pulls every image through SQLite. [2026-12-25](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-25-whole-library-item-queries-stay-unsorted-in-the-store)
- **Recognized text and collection icons are optional synced fields.** They reach every device and older versions ignore them. Only the app runs recognition. <a id="2026-12-11-store-ocr-text-on-bookmarkrecognizedtext"></a>[2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-store-ocr-text-on-bookmarkrecognizedtext), <a id="2026-12-08-store-collection-sf-symbol-on-bookmarkcollection"></a>[2026-12-08](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-08-store-collection-sf-symbol-on-bookmarkcollection)
- **Settings shows only sync activity seen on this device.** CloudKit gives no trustworthy "everything is synced" signal. [2026-11-23](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-23-show-device-observed-icloud-sync-timestamps-in-settings)

## Capture and previews

- **Mac Share saves at once; iPhone and iPad show a form.** A picker inside Safari's share dialog is awkward. [2026-07-23](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-23-macos-share-uses-capture-first-quick-save)
- **Sharing a saved link again keeps its title and organization.** Share defaults must not erase user data. [2026-10-24](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-24-share-intent-and-accessible-recovery)
- **The iOS Share sheet has no View or Open Tucked button.** Opening the app from an iOS extension is unreliable. [2026-11-02](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-02-paywall-must-be-reachable-without-hitting-the-limit)
- **The Mac Share view sets its own starting frame.** ShareKit does not size it, so failures were once invisible. [2026-10-23](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-23-the-mac-share-view-sets-its-own-size)
- **Shared text becomes a snippet unless all of it is a web address.** Safari sends page titles as text, so descriptions alone cannot decide. [2026-11-03](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-03-share-text-as-snippets-without-guessing-a-source)
- **A dragged web image saves its link.** People mean different things by that drag, so the URL rule stays. <a id="2026-12-11-a-web-page-image-drag-saves-the-link"></a>[2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-a-web-page-image-drag-saves-the-link)
- **Dropped files that are not images go to the link path.** This keeps Safari `.webloc` files working. <a id="2026-12-11-dropped-non-image-files-stay-on-the-link-path"></a>[2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-dropped-non-image-files-stay-on-the-link-path)
- **Untitled images get a date, time and batch number.** A date alone made different photos look like duplicates. <a id="2026-12-11-unique-fallback-titles-for-untitled-images"></a>[2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-unique-fallback-titles-for-untitled-images)
- **Photos and Screenshots use two separate static pickers.** One picker with a changing filter failed on real iPhones. [2026-12-17](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-17-v140-restore-add-screenshots-with-separate-static-photospicker-modifiers)
- **`https://` is added only to text that looks like a web address.** Looser rules saved `v1.2` and email addresses as links. [2026-11-10](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-10-add-https-only-to-text-that-reads-as-a-web-address)
- **Failed previews retry after an hour, and an empty result keeps the old image.** Most failures are temporary. [2026-09-21](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-09-21-failed-metadata-is-retryable-and-empty-metadata-never-clears-a-preview)
- **Previews load one pending link at a time.** Batches restarted mid-fetch. [2026-11-09](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-09-process-one-pending-record-per-library-task)

## Backups

- **JSON is the full backup; HTML is links only.** Both are open formats. Version 2 adds images, including Recently Deleted ones, and older apps refuse it instead of dropping them. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-portable-backups-over-proprietary-archives), [2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-json-backup-v2-keeps-recently-deleted-images-and-scanned-text)
- **A backup never replaces a newer edit or an item of another kind.** Restoring must not destroy content. [2026-11-09](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-09-bring-the-f17-newer-record-safeguard-into-chapter-2), [2026-11-10](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-10-preserve-existing-items-on-a-backup-kind-conflict)

## Interface

- **One compiled accent with native sidebar selection.** A color picker forced custom selection and cost keyboard navigation. <a id="2026-12-07-compiled-brand-accent-with-native-sidebar-selection"></a>[2026-12-07](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-07-compiled-brand-accent-with-native-sidebar-selection)
- **The grid sets explicit card widths.** This replaced the `.id()` rebuild, which made resizing shudder. The stretch that remains is iPadOS behavior. [2026-10-29](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-29-explicit-grid-widths-replace-the-width-bucketed-id), <a id="2026-11-04-watch-ipad-resize-behavior-across-beta-updates"></a>[2026-11-04](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-04-watch-ipad-resize-behavior-across-beta-updates), [2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-ipad-resize-movement-is-ipados-behavior-scroll-reset-goes-to-backlog)
- **Hover is visual only.** Menu commands act on the last item clicked, focused or edited. Hover targeting once let ⌘⌫ delete the wrong card. <a id="2026-12-08-hover-lift-is-visual-only"></a>[2026-12-08](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-08-hover-lift-is-visual-only), [2026-10-24](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-24-mac-bookmark-menu-commands-target-the-last-item-acted-on-not-hover)
- **Layout adapts to large text; system bars keep their own sizing.** Shrinking text defeats the setting, and iOS offers Large Content Viewer for bars. [2026-11-03](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-03-polish-adapts-to-maximum-text-size), <a id="2026-10-29-system-bars-keep-system-sizing-at-accessibility-text-sizes"></a>[2026-10-29](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-29-system-bars-keep-system-sizing-at-accessibility-text-sizes)
- **Cards reserve two title lines at standard sizes.** Geoff preferred even rows. [2026-10-29](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-29-card-footers-keep-even-rows)
- **Quick filters show only when the sidebar is hidden; density is iPad and Mac only.** Otherwise they duplicate the sidebar or do nothing useful. [2026-12-27](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-27-v150-browsing-controls-stay-where-space-is-short)
- **Closing the Mac window leaves the menu bar item running.** A request that arrives over unsaved work is dropped, never saved for later. [2026-11-04](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-04-mac-menu-bar-helper-keeps-the-app-running), [2026-11-10](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-10-drop-a-menu-bar-request-that-arrives-while-an-editor-is-open)

## Siri, Shortcuts and widgets

- **Each result-card action has a live type and an older twin.** One action cannot return both card styles. Delete the twins when the minimum OS reaches 26. <a id="2026-11-30-tappable-result-cards-on-ios-26-siri-phrases-follow-them"></a>[2026-11-30](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-30-tappable-result-cards-on-ios-26-siri-phrases-follow-them)
- **Mac uses static cards.** macOS 27.3 drew no live cards. Retest on new macOS versions. <a id="2026-12-03-mac-result-cards-use-the-static-card"></a>[2026-12-03](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-03-mac-result-cards-use-the-static-card)
- **Spotlight items are built by hand.** A tap then selects the item in Tucked instead of opening the link. [2026-11-29](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-29-v120-siri-shortcuts--spotlight-implementation-calls)
- **Widgets read a small snapshot; taps look up the live item.** A widget can outlast the item it shows. Controls require device unlock. [2026-12-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-18-v140-widgets-and-controls)

## Purchases

- **Ten free active items, then one lifetime purchase for all platforms.** It is a real trial with no subscription. [2026-08-29](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-08-29-ten-free-active-bookmarks-then-one-lifetime-unlock), [2026-10-15](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-15-revive-the-paywall-at-499-with-a-new-product-id)
- **The limit applies only when the purchase is available.** iOS 1.0 blocked people who had nothing to buy. [2026-10-31](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-31-ios-101-cap-only-when-tucked-for-life-is-on-sale)
- **A verified transaction unlocks at once.** On Mac, the entitlement list can lag behind a purchase. [2026-10-23](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-10-23-verified-lifetime-transactions-deliver-access)
- **The paywall never replaces an open sheet.** It could discard a draft. [2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-v130-branch-review-paywall-waits-for-open-sheets-large-library-work-to-backlog)

## Build and test

- **System frameworks only; no accounts, analytics or other sync service.** This protects privacy and limits upkeep. [2026-07-18](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-07-18-system-ui-and-no-external-dependencies)
- **Mac Debug builds are a separate app, Tucked Testing.** A test build with the store identity took over launches, Share and widgets. [2026-12-24](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-24-mac-testing-identity)
- **Mac UI tests ignore saved windows and launch with `--`.** Otherwise the library window may not appear. [2026-11-04](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-11-04-mac-ui-tests-ignore-saved-window-state)
- **Mac drag checks are manual.** XCUITest cannot drag out of Finder. <a id="2026-12-11-mac-drag-checks-stay-manual"></a>[2026-12-11](docs/superpowers/archive/2026-12-27-decisions-through-1.5.0.md#2026-12-11-mac-drag-checks-stay-manual)

## New decisions

Use `## YYYY-MM-DD (title)` with **Decision**, **Why** and **Alternative considered**.

## 2027-01-01 (Project verification skills)

Maintain project behavior and helper scripts in `.claude/skills`. The relative links in `.agents/skills` expose the same recipes to Codex. Independent exports had drifted between machines. Keep T3 device controls separate from standalone examples and preserve the existing build and device policies.
