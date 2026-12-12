# Release Notes — v1.3.0

Theme: Save what you saw — searchable screenshots, easier image import, a compact list view, and a fresh look.

## NEW

- **Search text inside screenshots.** Tucked recognizes text in saved images on your device, so words inside screenshots show up in Search and Spotlight. Open Get Info on any image to copy recognized text or save detected web links.
- **More ways to save images.** Import images from Photos, Files, or your clipboard right from the + menu, or drag and drop images onto your library on iPad and Mac.
- **Compact List view.** Switch between Grid and List from the Sort menu on iPhone and iPad, or from the toolbar and View menu (⌘1 / ⌘2) on Mac.
- **Image backups.** JSON backups (version 2) now include your saved images alongside links and snippets, including items in Recently Deleted. Older versions of Tucked cannot import version 2 backups, so update Tucked on your other devices before restoring.
- **Custom collection icons.** Pick an SF Symbol for any collection in Edit Collection and see it in your sidebar and Get Info.

## IMPROVED

- **Refreshed look.** Updated cards with rounded corners, frosted collection and favorite badges, domain-tinted fallbacks, warm editorial snippet cards, an indigo brand accent, and subtle hover lift on Mac and iPad.
- **Settings within reach.** Open Settings from the sidebar gear on every platform, and with ⌘, on Mac (even when the window is closed).
- **Smarter image storage.** Captured photos are stored as JPEG to save space while images with transparency stay PNG. Untitled images get unique dated titles.
- **Get Info polish.** Wrapping collection chips and an animated Favorite star make organizing faster.

## FIXED

- VoiceOver no longer reads the Favorite button twice in Get Info on iOS.
- Picking multiple image files reads one file at a time and stops cleanly at the free limit without dismissing an open sheet.

## macOS What's New & Description

The App Store Connect connector edits only the iOS version, so the macOS 1.3.0 What's New and Description are in `ASC_LISTING.md` to paste by hand.

## What to Test — 1.3.0 (20)

- **Screenshot search & Get Info:** Save a screenshot with text and a URL. Confirm Search and Spotlight find words inside it, and Get Info shows selectable **Text in Image** (Copy Text) and **Links in Image** (Save as Link).
- **Image capture:** Add images via + menu › Add Photos…, Add Image Files…, and Add from Clipboard (link and image), plus drag-and-drop on iPad and Mac.
- **Grid / List view:** Toggle between Grid and List (Sort menu on iOS/iPadOS; toolbar or ⌘1 / ⌘2 on Mac) and confirm context menu, selection, and drag-and-drop parity.
- **Image backup:** Export a JSON backup, permanently delete an image, and import the backup to confirm the image returns.
- **Collection icons & Settings:** Pick a custom SF Symbol in Edit Collection, confirm it appears in the sidebar and Get Info, and open Settings from the sidebar gear (and ⌘, on Mac, including with the window closed).
- **CloudKit sync (after Production schema deploy):** Confirm custom collection icons (`symbolName`) and recognized screenshot text (`recognizedText`) sync across devices on TestFlight.

---

# Release Notes — v1.2.0

Theme: Use Tucked from Siri, Shortcuts, and Spotlight — without leaving what you are doing.

## NEW

- **Siri and App Shortcuts.** Eight built-in phrases let you save links and snippets, search your library, check recent or favorite saves, or rediscover something with Show Forgotten, Surprise Me, and On This Day.
- **12 Shortcuts actions.** Find, browse, save, favorite, move, and open bookmarks or collections in Shortcuts. Most actions run in the background and show a result card without bringing Tucked forward; on iOS 26 and macOS 26, tapping a card row opens the bookmark directly.
- **Spotlight search.** Your saved links, images, and snippets appear in Spotlight. Tap a result to jump straight to that item in Tucked.
- **Hide the Mac menu bar item** (Mac). Turn off Settings ▸ Menu Bar ▸ Show Tucked in Menu Bar if you prefer to reach Tucked from the Dock only.

## FIXED

- **Readable titles for shared images.** Images shared or imported with random system filenames now get a dated title (like "Image — Dec 3") instead of a UUID string, and existing UUID-named images are repaired automatically.

## macOS What's New & Description

The App Store Connect connector edits only the iOS version, so the macOS 1.2.0 What's New and Description are in `ASC_LISTING.md` to paste by hand. Per the 2026-12-03 decision, this release also updates the macOS Description to match the current full listing. (Update 2026-12-05: pasted into ASC with 1.2.0, per Geoff.)

## What to Test — 1.2.0 (19)

- **Siri phrases:** Run the built-in phrases (e.g., "Show my recent bookmarks in Tucked", "Surprise me in Tucked", "Save a link in Tucked"). Confirm result cards appear without bringing Tucked forward and rows open on tap.
- **Shortcuts:** Run Find Bookmarks, Show Forgotten, On This Day, and Save Snippet in Shortcuts. Confirm deleted bookmarks in saved shortcuts report a friendly message instead of an empty picker.
- **Spotlight:** Search Spotlight for a saved link, image, or snippet title and tap the result. Confirm Tucked opens to that card.
- **Mac menu bar toggle:** In Settings ▸ Menu Bar, toggle "Show Tucked in Menu Bar" off and back on.
- **Shared image titles:** Share an image with a UUID filename and confirm it saves with a dated "Image — <date>" title.

---

# Release Notes — v1.1.3

Theme: Catch duplicates, clean up dead links, and save from the clipboard.

## NEW

- **Check for Broken Links.** Settings ▸ Library Data checks your saved links and lists the ones that no longer load. Open each one, delete it, or move them all to Recently Deleted. Nothing is checked until you ask.
- **Already tucked.** Add Link tells you when a link is already in your library, and View takes you to its card. On iPhone and iPad, the Share Sheet says so too.
- **Save from the clipboard.** On Mac, Add Link fills in a web address you copied, and the menu bar adds Save Link from Clipboard. On iPhone and iPad, Add Link offers Paste when you have copied a web address.
- **Home Screen Quick Actions** (iPhone and iPad). Touch and hold the Tucked icon for Add Link, Save from Clipboard, New Snippet, or Search.
- **iCloud activity in Settings.** Settings ▸ iCloud shows when this device last sent and received changes.
- **We Also Make.** Settings lists the other Low Effort Apps, and About adds Version and Rate & Review.

## IMPROVED

- **Pan a zoomed image.** Drag to move around a zoomed image; it stops at the edges. On iPhone and iPad, the viewer no longer closes when you drag down while zoomed in.

## FIXED

- **Dropped links save.** Drag links onto an empty library and they save. Links dropped on a collection join it, and one bad address no longer stops the rest. On Mac, dragging from the Safari address bar works.

## macOS What's New

The App Store Connect connector edits only the iOS version, so the macOS 1.1.3 text was pasted by hand. It leaves out the iOS-only items: Home Screen Quick Actions, the Share Sheet notice, the Paste button, and the sheet-dismiss fix.

See `ASC_LISTING.md` ▸ What's New — macOS for the text. Update 2026-12-03: the macOS What's New is pasted and live (public Mac listing, 1.1.3, read 2026-12-03). The macOS Description is still stale: live Mac text is 2,360 characters and ends at "macOS keyboard shortcuts," and it lacks the 1.1.3 Quick Actions, clipboard-command, already-tucked, and "No accounts" lines. Live iOS Description is 2,748 characters and matches `ASC_LISTING.md`. Decision 2026-12-03 (Geoff): update the macOS Description with 1.2.0, not on the live 1.1.3 version. (Update 2026-12-05: the 1.2.0 macOS Description was pasted into ASC and replaced this 1.1.3 live text, per Geoff.)

## What to Test — 1.1.3 (18)

- **Broken links:** In Settings ▸ Library Data, run Check for Broken Links. Confirm dead links are listed and Delete moves one to Recently Deleted.
- **Already tucked:** In Add Link, enter a link you already saved. Confirm the notice shows and View opens its card. On iPhone, re-share a saved link from Safari.
- **Clipboard:** Copy a web address. On Mac, open Add Link and use the menu bar Save Link from Clipboard. On iPhone, use the Save from Clipboard Quick Action.
- **iCloud:** Change a link on one device. Confirm Settings ▸ iCloud updates the push time there and the pull time on the other device.
- **Drop:** Drag a link from Safari onto an empty collection. Confirm it saves into that collection.

---

# Release Notes — v1.1.2

Theme: Find what you came back for, and take your library with you.

## NEW

- **Sort by Last Opened.** Pick Last Opened in the Sort menu to see what you opened most recently at the top. Things you have never opened sit at the end.

## IMPROVED

- **Exports carry the Tucked name.** HTML exports save as "Tucked Bookmarks" and JSON backups as "Tucked Backup", so they are easy to find in Files.
- **Settings says what each export holds.** HTML exports links for other browsers. JSON backs up links and snippets. Image bookmarks are not exported.

## What to Test — 1.1.2 (17)

- **Last Opened:** Open two links, then pick Sort ▸ Last Opened. Confirm the last one you opened is first and never-opened items are at the end. Turn on Ascending and confirm the order flips.
- **Export:** In Settings, export HTML and JSON. Confirm the suggested names are "Tucked Bookmarks" and "Tucked Backup", and the footer under Library Data describes the exports.
- **Import the export:** Import the HTML file into Safari. Confirm the bookmark folder title reads "Tucked Bookmarks".

---

# Release Notes — v1.1.1

Theme: Keep what you saved. A fixes-only update for backup restore, imports, and the paywall.

## IMPROVED

- **Restore respects your dates.** A restored backup no longer rewrites Date Modified, and the later Last Opened from either side is kept, so a restore cannot push something back into Forgotten.
- **Opening an item is no longer an edit.** Date Modified stays put when you open a link, so Date Modified order means what it says.
- **Addresses without https:// work.** Add Link and text import accept `example.com` and `www.example.com/page`.
- **Imports that stop at the free limit say so.** You keep the items already saved and get a summary with an Unlock button.
- **New previews arrive while you are in the library.** No backgrounding and reopening to get titles and images.

## FIXED

- **Restoring the same backup on two devices no longer deletes your links.** Each device used to remove the other's copy after sync. Both copies now stay until you delete one.
- **A preview no longer overwrites a title.** A title you edited or restored survives Refresh Preview.
- **Re-saving a link keeps its collection and Favorite.** Text import and URL drops used to clear both.
- **A deleted copy no longer wins.** When Tucked holds two copies of a link and one was deleted, the active copy now stays active instead of disappearing.
- **No crash on a long-press.** A link with a missing or unreadable address no longer takes the app down.
- **Selection ends when you switch views**, and Share is disabled when nothing shareable is selected.
- **Your draft survives the paywall.** Saving at the free limit in Add Link or the snippet editor opens the paywall over the editor, and the text is still there afterwards. On Mac, menu commands leave an open editor alone.
- **Pinch-zoom no longer re-decodes the image** on every frame.
- **The paywall finds its price after an offline launch** instead of showing a disabled button.
- **A library that cannot open shows a recovery message** and a Support link instead of crashing.
- **Removed items are cleared after 30 days**, as the app always said they would be.
- **A backup link cannot erase an image or snippet.** If a link's ID matches a saved image or snippet, the image or snippet is kept and the conflict is reported.

## Known limit

- If you restore the same backup on two devices before they sync, a link can appear twice. The extra copy stays until you delete it. A permanent fix needs a schema change, so it is planned as a later release.

## What to Test — 1.1.1 (16)

- **Restore:** Export a backup, open a few links, then restore the backup. Confirm Date Modified is unchanged and Last Opened keeps the later value.
- **Re-save:** Import a text file containing a URL you already saved in a collection. Confirm the collection and Favorite are unchanged.
- **Title:** Edit a link's title, then Refresh Preview. Confirm the title stays.
- **Paywall:** With the library locked, open Unlock. Confirm a real price appears.
- **Mac share:** Share a link from Safari with Tucked installed. Confirm it saves as a link.

---

# Release Notes — v1.1.0

Theme: Save highlighted text, a calmer library, and Tucked in the Mac menu bar. First shared update for iPhone, iPad, and Mac.

## NEW

- **Save highlighted text.** Select text in Safari or another app, share it to Tucked, and it saves as a snippet. Paragraphs and links stay intact, and the source page comes along when the app provides it. iPhone and iPad show the text before you save.
- **Tucked in the Mac menu bar.** Jump straight to Search, Links, Images, Snippets, or Settings. Closing the window keeps Tucked ready in the menu bar.
- **Get Info shows the preview image** at the top of the sheet.

## IMPROVED

- Refreshed library cards with subtle shadows, and a cleaner sidebar with accent-colored icons.
- Select moved into the toolbar. Selection actions sit on a floating bar instead of over your cards.
- Add Link opens ready to type, with the URL keyboard.
- Smoother scrolling and window resizing. Previews load in the background, and new link previews take less space.
- Cards, the sidebar, and editors fit better at the largest text sizes.

## FIXED (on Mac, from iOS 1.0.1 and 1.0.2)

- Unlock Tucked for Life and Restore Purchases are in Settings, any time.
- Save to Tucked explains the free limit clearly instead of showing an error.
- The free limit applies only once Tucked for Life can be purchased.

## What to Test — 1.1.0 (15)

Build 15 has the same app code as build 14. Spot-check only:

- **Highlighted text:** Share selected text from Safari. Confirm it saves as a snippet.
- **Mac menu bar:** Open Links and Images from the menu bar. Close the window, then reopen Tucked from the menu bar and from the Dock.

---

# Release Notes — v1.0.2

Theme: Easier to unlock, clearer about the free limit.

## NEW

- **Unlock Tucked for Life** and **Restore Purchases** now live in Settings, so you can buy or restore without waiting to hit the limit.
- Settings → About links to the Privacy Policy, Support, and the Low Effort Apps website.

## IMPROVED

- When Save to Tucked reaches the 10 free bookmarks, the Share Sheet now says so plainly and explains how to unlock, instead of showing a red error with a Retry button that could not work.

## FIXED

- The 10-bookmark limit applies only once Tucked for Life can be purchased, so nobody hits a paywall they cannot pay through.

## What to Test — 1.0.2

- **Settings unlock:** With a locked library, open Settings and tap Unlock Tucked for Life. Confirm the paywall opens, then try Restore Purchases.
- **Share at the limit:** With 10 bookmarks saved and Tucked locked, share a link from Safari. Confirm the message explains the limit and only Cancel is offered.
- **After unlocking:** Share a link again and confirm it saves.

---

# Release Notes — v1.0

Theme: Save links, images, and text snippets in one native library across iPhone, iPad, and Mac, with tools that bring forgotten saves back into view.

## NEW

- Save links, images, screenshots, and text snippets in a single library for iPhone, iPad, and Mac.
- Save from anywhere with **Save to Tucked**: the iPhone and iPad Share Sheet lets you pick a Collection and mark Favorite before saving, while the macOS Share menu saves immediately in one click.
- Import images directly on Mac with `File ▸ Add Images…` and view any saved image in a full-screen zoomable viewer.
- Create text snippets in the app with an optional source URL, a card excerpt preview, full-text search across snippet bodies, and one-tap Copy Text.
- Organize items with single-membership Collections and an independent Favorites filter, with live item counts in the sidebar for All Items, Images, Links, Snippets, Favorites, and each collection.
- Surface neglected saves with **Forgotten** (never-opened items older than 30 days) and **Surprise me** (opens a random item from your current view).
- Inspect item metadata in the **Get Info** panel: title, URL, collection, Favorite status, and added, modified, and last-opened dates.
- Keep your library portable with versioned JSON backup and restore (including snippets and open history), plain-text URL import, and Netscape-compatible HTML bookmark export.
- Recover removed items from **Recently Deleted** for up to 30 days before permanent removal.
- Mirror your library across iPhone, iPad, and Mac with local-first storage and automatic duplicate URL reconciliation.

## IMPROVED

- Unified the responsive card grid across iPhone, iPad, and Mac, with smooth cell relayout during continuous iPadOS window resizing.
- Adopted native system accent colors and standard sidebar selection across platforms, paired with full Light and Dark appearance, Dynamic Type scaling, VoiceOver card labels, and macOS keyboard shortcuts.
- Simplified the multi-select bottom bar to evenly spaced icon-only actions so labels never stack or wrap on compact screens.

## FIXED

- Link metadata fetches now retry after temporary network failures and preserve existing preview images when a refresh returns no image.
- Enabled outbound network access in the sandboxed Mac app so links saved on Mac fetch titles and preview images directly.
- Share Extension storage errors now present a clear recovery message and log diagnostic details locally.
- Packaged the Mac app as `Tucked.app` and updated the macOS application menu title so Finder, Spotlight, Launchpad, and TestFlight all display **Tucked**.

## What to Test — 1.0

- **iOS/iPadOS Share Sheet:** Share a webpage from Safari and an image from Photos. Pick a Collection, toggle Favorite, and tap Save. Confirm both appear immediately in Tucked.
- **macOS Quick Save:** Share a link from Safari and an image from Finder using **Save to Tucked**. Confirm the save completes immediately with no Collection and Favorite off, even when Tucked is closed.
- **Mac Image Import:** Use `File ▸ Add Images…` (`⌘⇧I`) on Mac to import one or more images, then open an image card to test the full-screen zoomable viewer.
- **Snippets:** Create a text snippet with and without a source link. Test searching for a word inside the snippet body, copying the snippet text, and opening the source link.
- **Untuck flows:** Confirm **Forgotten** lists only never-opened items older than 30 days. Open an item (link, image, or snippet) and verify `Last Opened` updates in **Get Info** and removes the item from Forgotten. Tap **Surprise me** in the toolbar to open a random visible item.
- **Backup & Export:** Export a JSON backup from Settings, restore it, and verify collections, Favorites, snippets, and dates remain intact. Test plain-text URL import and HTML export.
- **iCloud Sync:** Verify cross-device sync across iPhone, iPad, and Mac. Remaining manual checks from `docs/verification/cloudkit-device-matrix.md` include Mac-originated create-bookmark sync, offline conflict resolution, airplane-mode Share Sheet capture, and the fresh-account Production sync check.
