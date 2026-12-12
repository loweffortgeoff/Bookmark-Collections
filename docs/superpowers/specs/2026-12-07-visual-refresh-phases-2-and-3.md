# Visual Refresh — Phases 2 & 3 Concept Spec

Date: 2026-12-07  
Status: Draft concept (not yet scheduled for implementation)  
Target releases: **v1.4.0** (Phase 2) and **v1.5.0** (Phase 3), or combined into **v1.4.0** if desired  
Schema impact: **None** (zero SwiftData or CloudKit schema changes)

---

## 1. Context & Design Direction

Phase 1 (on `dev/v1.3.0`) established Tucked's visual foundation: the indigo-violet brand `AccentColor` and `TuckedTheme` surface tokens, clipped `16pt` elevated cards, cached favicons, frosted collection/favorite badges, domain-tinted gradient fallbacks, editorial serif snippet cards, branded paywall, and desktop-sized macOS grid bounds — all while keeping the native `List(selection:)` sidebar untouched.

Phases 2 and 3 build on that foundation using a blend of the five App Store references Geoff reviewed:

- **BasicClips & Linkeeper:** crisp editorial list density, clear typographic hierarchy, and a rich detail/action sheet instead of a stock `Form`.
- **Trace & DoubleMemory:** frictionless in-view filtering, visual collection covers, and natural-aspect visual browsing for mixed links and screenshots.

### Architectural invariants (apply to both phases)

- **No SwiftData or CloudKit schema changes.** Every feature derives from existing `Bookmark` and `BookmarkCollection` fields (`previewImageData`, `faviconData`, `kind`, `isFavorite`, `collection`, `snippetBody`, `createdAt`, `modifiedAt`, `lastOpenedAt`).
- **Native sidebar stays native.** `CollectionListView` keeps `List(selection:)` with no custom row backgrounds or runtime theme picker ([DECISIONS.md](../../../DECISIONS.md#2026-12-07-compiled-brand-accent-with-native-sidebar-selection)).
- **iPad resize stability preserved.** Multi-column layouts continue to compute explicit column widths from `GeometryReader` rather than relying on `.id()` resets.
- **System frameworks only, full accessibility.** VoiceOver labels/values, Dynamic Type (including Accessibility XXXL), Light/Dark appearance, and existing accessibility identifiers remain intact.

---

## 2. Release Split Recommendation

Tucked's product rule favors **one clear bet per release** rather than dumping many UI changes at once:

| Release | Scope | Product narrative |
| --- | --- | --- |
| **v1.3.0** *(active)* | Visual tuck (OCR, image import, image backup) + **Phase 1** visual polish | Save what you saw, in a sharper library |
| **v1.4.0** | **Phase 2 — Browsing & Detail** (Grid/List toggle, Quick Filter Strip, Rich Info Sheet, optional Mac/iPad density) | Browse dense libraries faster and inspect items cleanly |
| **v1.5.0** | **Phase 3 — Visual Collections & Boards** (Visual Collections overview + Natural-Aspect / Masonry Board mode) | Turn collections into private visual boards (directly leverages v1.3's image/screenshot growth) |

**Why splitting 1.4 and 1.5 works well:**
- Phase 2 has zero layout-engine risk (standard SwiftUI list rows, horizontal chip bar, scroll-based detail sheet) and immediately helps link- and text-heavy users.
- Phase 3 introduces custom masonry/natural-aspect geometry and stacked collection covers, which benefit from dedicated iPad resize, scrolling, and real-device polish — and pairs naturally with libraries that now have more screenshots and photos after v1.3.0.
- If Phase 2 ends up feeling small once prototyped, Phase 3.1 (Visual Collections) can still be pulled into v1.4.0 without changing any data models.

---

## 3. Phase 2 — Browsing Density & Rich Detail (Target: v1.4.0)

### 3.1 Grid / Compact List View Toggle *(moved to v1.3.0, 2026-12-11)*

Inspired by **BasicClips** and **Linkeeper**, give users a compact list alternative for scanning large link or snippet libraries quickly.

- **Preference:** `@AppStorage("libraryViewMode")` (`grid` | `list`), defaulting to `grid`.
- **Control:** View-mode toggle in `LibraryToolbar` (inside the Sort/View menu on compact widths, or a segmented/icon button on wide widths) plus macOS `View` menu commands (`View ▸ As Grid`, `View ▸ As List`).
- **Compact List row anatomy:**
  - **Leading thumbnail (`56×56pt`, `10pt` continuous corners):**
    - Links/images with preview: `PreviewThumbnail` scaled to fill with subtle hairline border.
    - Links without preview: domain-tinted gradient tile with centered favicon or monogram.
    - Snippets: warm paper-tinted mini quote tile with indigo quote glyph.
  - **Center stack:**
    - Title (`.subheadline.weight(.semibold)`, 1–2 lines).
    - Metadata line: `14×14pt` `FaviconThumbnail` + domain (or `"Snippet"` / image date) + optional compact collection pill (hidden when viewing that collection).
    - For snippets: optional 1-line serif excerpt preview in `.secondary`.
  - **Trailing:**
    - Subtle warm-gold `star.fill` when favorited.
    - Relative or abbreviated date (`createdAt`) on wider widths.
- **Full parity:** Context menu (`BookmarkActions`), Selection mode checkmarks, drag-and-drop URL/image target, focus highlight (`focusedBookmarkID`), and Accessibility XXXL stacking.

### 3.2 Optional Card Density Control (Mac & iPad)

Now that macOS uses desktop-sized `240–300pt` cards, a simple `@AppStorage("libraryGridDensity")` (`compact` | `comfortable` | `large`) in the View/Sort menu lets users on 21:9 ultrawides, 13" MacBooks, or iPad split views dial density up or down without per-window hacks.

- **Compact:** smaller min/max cell widths (closer to dense browsing).
- **Comfortable (default):** current Phase 1 bounds (`240–300pt` Mac, `160–210pt` iOS/iPadOS).
- **Large:** hero-sized previews (`300–380pt` Mac, `220–280pt` iPad).

### 3.3 In-Library Quick Filter Strip

Inspired by **Trace** and **DoubleMemory**, reduce sidebar round-trips — especially on iPhone where `NavigationSplitView` pushes/pops between the sidebar and the grid.

- **Placement:** Horizontal scrollable capsule bar pinned cleanly at the top of `LibraryGridView` (below the navigation title, above the grid/list).
- **Behavior:**
  - In `All Items`, offers one-tap filter pills: `All`, `Links`, `Images`, `Snippets`, `Favorites` (with counts hidden to keep pills calm and compact).
  - Tapping a pill filters the visible set in place without losing scroll/toolbar context; active pill uses `TuckedTheme.accent` fill with white text, inactive pills use `TuckedTheme.cardBackground` + `TuckedTheme.cardBorder`.
  - Scoped cleanly: on iPhone this is always helpful; on iPad/Mac where the sidebar is already visible side-by-side, it can either appear only in compact horizontal size classes (`horizontalSizeClass == .compact`) or act as a secondary kind-filter inside a Collection (e.g., showing only `Images` or `Links` inside `"Dev Work"`).

### 3.4 Rich `BookmarkInfoView` Detail Sheet

Inspired by **BasicClips** and **Linkeeper**, upgrade [BookmarkInfoView.swift](../../../BookmarkCollections/Features/Bookmark/BookmarkInfoView.swift) from a stock SwiftUI `Form` to a clean, content-first detail sheet.

- **Layout (ScrollView on `TuckedTheme.canvasBackground`):**
  1. **Hero card:** Rounded `16pt` preview image (16:9 for links, natural aspect up to a height cap for images; warm editorial quote card showing full snippet text for `.text`; domain-tinted gradient + favicon/monogram badge for preview-less links).
  2. **Header block:** Favicon + domain (or kind badge) above a bold `.title3.weight(.bold)` title.
  3. **Prominent Action Bar:** Equal-width rounded action buttons (`TuckedTheme.accent` primary button for **Open** / **View Image** / **Edit Snippet**, paired with tonal buttons for **Copy**, **Share**, **Favorite** toggle, and **Edit**).
  4. **Organization card:** Elevated `TuckedTheme.cardBackground` container with `CollectionPicker` and `Favorite` toggle (instant save, matching current behavior).
  5. **Details card:** Elevated container with `URL` (tappable/selectable), `Added`, `Modified`, and `Last Opened` (when non-nil).
- **Invariants:** Keeps `.accessibilityIdentifier("bookmarkInfo")`, Done button, and macOS sheet frame sizing.

---

## 4. Phase 3 — Visual Collections & Natural-Aspect Boards (Target: v1.5.0)

Phase 3 directly realizes the parked **"Private boards (presentation, not new model)"** Backlog item in [TODO.md](../../../TODO.md#L186) without changing the data model or replacing the native sidebar.

### 4.1 Visual Collections Overview

Inspired by **Trace**, give Collections a visual browsing surface in the detail pane while keeping the native `List(selection:)` sidebar intact.

- **Entry point:** A `Collections` destination (or header button on iPhone/iPad/Mac) that opens a multi-column grid of visual Collection cards in the detail pane.
- **Collection card anatomy:**
  - **Cover art collage:** Pulls up to 3 most-recent active bookmarks in the collection that have `previewImageData` (or falls back to snippet/monogram tiles) and renders them as either a **fanned 3-card stack** (Trace-style) or a clean **2+1 bento collage** inside a `16:10` rounded frame.
  - **Empty collection fallback:** Soft tinted card with a centered `folder.fill` emblem and subtle dashed/hairline frame.
  - **Footer:** Collection name (`.headline`), item count badge (`"12 items"`), and optional kind micro-summary (e.g., `"8 links · 4 images"`).
- **Interactions:** Tap opens `.collection(id)`; context menu supports Rename and Delete (with existing confirmation alert); supports dropping URLs/images directly onto a collection card to file them in one gesture.

### 4.2 Natural-Aspect / Masonry "Board Mode"

Inspired by **DoubleMemory** and **Trace**, let visual items keep their natural proportions instead of cropping portrait screenshots, book covers, and vertical photos into 16:9 boxes.

- **Mode:** Adds `.board` alongside `.grid` and `.list` (either globally or remembered per destination — e.g., defaulting `Images` or visual collections to Board mode while keeping `All Items` in Grid).
- **Layout:**
  - Custom lightweight SwiftUI `Layout` (or balanced multi-column `HStack` of `LazyVStack`s with explicit `cellWidth` from `GeometryReader`, preserving the iPad continuous-resize guarantee).
  - Each item's preview uses its decoded image aspect ratio, **clamped to `[0.65, 1.8]`** (height-to-width) so extreme vertical screenshots or ultra-wide banners never dominate a column.
  - Links without previews and text snippets render at a compact, natural height (no wasted whitespace), with an optional **"All preview, minimal chrome"** card style for image-only items (caption/date revealed cleanly at the bottom or via subtle hover/long-press).
- **Performance:** `ThumbnailCache.Entry` stores the image's pixel `CGSize` alongside `CGImage` (already available from `CGImage.width` / `CGImage.height`), so column balancing never decodes images on the main thread.

---

## 5. Explicit Non-Goals

- No tags or multi-collection membership (single collection + Favorite stays canonical).
- No custom sidebar row chrome or runtime color-theme picker.
- No reader mode, offline webpage archiving, or third-party dependencies.
- No CloudKit Production schema deploy required.

---

## 6. Open Decisions Before Starting v1.4.0

1. **Quick Filter Strip scope:** Should the horizontal filter pills appear only in compact layouts (iPhone / narrow split view), or also inside Collections on iPad/Mac to filter a collection by `All / Links / Images / Snippets / Favorites`?
2. **Card Density control:** Include Compact / Comfortable / Large density in v1.4.0 alongside Grid/List, or keep v1.4.0 strictly to Grid vs. List?
3. **Info sheet reachability:** Keep `BookmarkInfoView` on the context menu (`Get Info`) only, or add a subtle info affordance in List rows / macOS inspector (`⌘I`)?
4. **Phase 3 bundling:** Keep v1.4.0 (Phase 2) and v1.5.0 (Phase 3) as two separate updates, or fold Visual Collections (3.1) into v1.4.0 and save Masonry Board Mode (3.2) for v1.5.0?
