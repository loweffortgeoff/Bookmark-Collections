# Card Hover Lift Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bookmark cards in the library grid lift under the pointer on Mac and iPad.

**Architecture:** `BookmarkCard` tracks hover with `.onHover` and changes its scale and shadow with a short spring. `LibraryGridView` turns the effect off in Select mode. Visual only: no command targeting changes.

**Tech Stack:** SwiftUI (iOS 26+, macOS), Xcode 27.2.

**Spec:** `docs/superpowers/specs/2026-12-08-card-hover-lift-design.md`

## Global Constraints

- Hover is visual only. It must not call `onCommandSelection` or change focus (DECISIONS.md 2026-10-24).
- Reduce Motion: no scale. The shadow change still happens.
- No lift in Select mode.
- No hover lift on sidebar rows (Phase 2–3 spec non-goal).
- Both schemes build: `BookmarkCollections` and `BookmarkShareExtension`.

## Review Focus

- Pointer rests on a card, then ⌘⌫: the last clicked card moves to Recently Deleted, not the hovered one.
- Scaled card at a grid edge or under the Select toolbar: no clipping by the `ScrollView` or neighbor cards drawn on top. Raise `zIndex` on the hovered card if neighbors overlap its shadow.
- Fast pointer sweep across many cards: no stuck lifted card after the pointer leaves the grid.
- Enter Select mode while a card is lifted: the card settles back.
- Keyboard focus ring (`LibraryGridView.swift:64-71`) still lines up with the card when the card is lifted.

None of these has an automated test. Hover cannot be driven reliably in the existing UI tests, and the values are tuned by eye. Each one is a manual check in Task 1, Step 4.

---

### Task 1: Hover lift on `BookmarkCard`

**Files:**
- Modify: `BookmarkCollections/Features/Library/BookmarkCard.swift` (init, body around line 93)
- Modify: `BookmarkCollections/Features/Library/LibraryGridView.swift:58-63` (call site)

**Interfaces:**
- Produces: `BookmarkCard.init(..., liftsOnHover: Bool = true, ...)` — new parameter after `showsFavoriteBadge`, default `true`.

- [ ] **Step 1: Add the parameter and state to `BookmarkCard`**

Add `let liftsOnHover: Bool`, `@State private var isHovered = false`, and `@Environment(\.accessibilityReduceMotion) private var reduceMotion`. Lift is active when `liftsOnHover && isHovered`.

- [ ] **Step 2: Apply the lift**

On the card's styled container (the view that has `.shadow`, inside the `Button` label):
- Shadow: rest = `TuckedTheme.cardShadow`, radius 8, y 3 (unchanged). Lifted = radius 14, y 6, color one step stronger (add `TuckedTheme.cardHoverShadow(_:)` next to `cardShadow`, about 0.36 dark / 0.12 light).
- Scale: lifted = 1.02, else 1.0. Always 1.0 when `reduceMotion`.
- `.onHover { isHovered = $0 }` on the `Button`.
- `.animation(.spring(duration: 0.2, bounce: 0), value: isHovered)` scoped to the lift values only.

At the call site in `LibraryGridView`, pass `liftsOnHover: !isSelecting`. If neighbor cards draw over a lifted card's shadow, add `.zIndex` on the cell based on hover; that needs the hovered state at the cell level, so prefer leaving it out unless the overlap is visible.

- [ ] **Step 3: Build both schemes**

Run:
```
xcodebuild -project BookmarkCollections.xcodeproj -scheme "BookmarkCollections" -destination 'generic/platform=iOS Simulator' build
xcodebuild -project BookmarkCollections.xcodeproj -scheme "BookmarkShareExtension" -destination 'generic/platform=iOS Simulator' build
xcodebuild -project BookmarkCollections.xcodeproj -scheme "BookmarkCollections" -destination 'platform=macOS' build
```
Expected: `** BUILD SUCCEEDED **` for all three. (MacBook: add `-allowProvisioningUpdates` to the macOS build.)

- [ ] **Step 4: Check in the running Mac app**

Run the Mac app with `-ui-testing` (seeded library). Check, in dark mode, then light mode:
- Pointer over a card: it lifts; pointer off: it settles.
- Every Review Focus line above.
- Reduce Motion on (System Settings → Accessibility → Display): shadow changes, no scale.

Tune values by eye if needed; record final values in the commit body.

- [ ] **Step 5: Commit**

```bash
git add BookmarkCollections/Features/Library/BookmarkCard.swift BookmarkCollections/Features/Library/LibraryGridView.swift BookmarkCollections/Features/Library/TuckedTheme.swift
git commit -m "feat(library): lift bookmark cards on hover"
```
