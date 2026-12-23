# Tucked

Use the global Low Effort Apps conventions. This guide is self-contained for Codex. Leave `CLAUDE.md` alone unless Geoff asks.

## Product boundaries

Tucked is a local-first SwiftUI library for links, images and snippets on iOS/iPadOS 18+ and macOS 15+. Keep Swift 6, system frameworks and the existing `BookmarkCollections` identifiers, folders and target names. Preserve the app and Share Extension's shared App Group and CloudKit container.

Require an explicit product decision for dependencies, accounts, hosted services, analytics, monetization or expanded scope such as tags, multiple collections per item, offline webpage archives, browser extensions, collaboration or alternative sync.

## Data integrity

- SwiftData is authoritative. Save locally before reporting capture success, including in the Share Extension. Metadata and private CloudKit mirroring must never block saving, browsing or opening. Keep metadata providers replaceable for tests and fall back to the URL or domain on failure.
- Preserve Mac's immediate share capture with no collection and Favorite off. Keep interactive controls on iPhone and iPad. Each item has zero or one collection and an independent Favorite flag.
- Use `BookmarkRepository` and `CollectionRepository` for mutations. Reuse existing import/export services and `NormalizedURL` for HTTP(S) identity. Ignore fragments, default ports and known tracking parameters. Saving a match updates or restores it from Recently Deleted.
- When reconciling duplicates, retain the earliest record's UUID, preserve any Favorite and use the latest modified title and collection.
- Soft deletion sets `deletedAt` without extra confirmation. Confirm destructive collection deletion and permanent deletion. Preserve the 30-day purge policy.
- Keep CloudKit-compatible defaults, optionality and relationships, with large images in external storage. Preserve IDs, titles, dates, collection order, Favorites, snippets and original image bytes in JSON backups. Keep version 1 imports working. Exclude derived previews and favicons. Keep Netscape HTML portable.
- Use existing SwiftData and environment dependencies. Avoid a new global store or service locator.

## Interface and verification

Prefer native controls, system fonts, semantic colors, SF Symbols and localizable copy. Preserve keyboard commands, focus, Dynamic Type, VoiceOver, usable tap targets and both appearances. Card labels convey title, domain, collection and Favorite where applicable.

Check compact and wide layouts after geometry changes. Keep the width-bucketed grid `.id()` workaround unless live iPad resizing verifies a replacement.

See README for `BookmarkCollections` build and test commands. Include the Share Extension in signed iOS builds. Start with relevant tests and expand to unit and UI suites for cross-layer changes. Keep the macOS UI runner signed. XCTest and `-ui-testing` use an in-memory store. Normal launches use the shared library.

For sync and release work, distinguish real-device CloudKit evidence, production schema deployment and TestFlight/new-account checks. Consult `docs/superpowers/archive/cloudkit-device-matrix.md` for historical evidence only. Use the agreed release scope for current requirements.
