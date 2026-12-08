# Card hover lift — short design

Date: 2026-12-08 · Branch: `dev/v1.3.0` · Size: small change

## Intent

Tucked feels lifeless, "like a digital cork board." When you move the
pointer over the app, nothing reacts. The goal is a Fantastical-like feel:
things you point at answer a little, quickly and softly, and never block you.

## Goals

- Bookmark cards in the library grid lift when the pointer is over them.
- Works on Mac and on iPad with a pointer (one `.onHover` code path).

## Non-goals

- Quick actions on hover (approach B). Revisit after Geoff tries this.
- Sidebar collection previews (approach C).
- iPhone press feedback. No hover exists there.
- Collection cards. They do not exist yet (Phase 2 spec, section 4.1).
  When they land, they reuse the same modifier.

## Anti-goals

- Motion that slows scanning or clicking.
- Hover that changes what a command acts on. DECISIONS.md 2026-10-24
  removed hover targeting after ⌘⌫ deleted the card under the pointer.
  Hover here is visual only.
- Custom sidebar row chrome (Phase 2–3 spec non-goal).

## Approaches

- **A. Cards lift on hover (picked).** Small scale-up, deeper shadow,
  fast spring. Visual only, low risk, one modifier.
- **B. A plus quick actions on hover.** More useful, but adds clickable
  controls and an action-choice decision. Deferred: Geoff decides after A.
- **C. A plus sidebar preview panel.** AppKit `NSPanel`, timers, and
  dismiss handling. Most work, and adds information more than feel.
  Source: the "macOS Hover Preview Support and Limits" thread.

## Design

- `BookmarkCard` gets an `@State isHovered` set by `.onHover`.
- On hover: scale about 1.02, card shadow goes from radius 8 / y 3 to
  about radius 14 / y 6 with a slightly stronger color. Spring about
  0.2 s, no bounce.
- Reduce Motion: no scale. The shadow change still happens.
- No hover lift while the grid is in Select mode. The checkmark overlay
  is the feedback there.
- The keyboard focus ring (`LibraryGridView`) stays as it is.

## Left to the builder

- Exact scale, shadow, and spring values, tuned by eye in dark and light
  mode on Mac.
- Whether the effect lives in a small `ViewModifier` or inline in
  `BookmarkCard`. Prefer inline unless a second user exists.

## Check

- Both schemes build.
- Run the Mac app: pointer over cards lifts them; scrolling and clicking
  feel the same as before; ⌘⌫ still acts on the last clicked card.
- Reduce Motion on: no scale.
