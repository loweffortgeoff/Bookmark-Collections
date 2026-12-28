# Tucked

Use the global Low Effort Apps conventions in `~/.codex/AGENTS.md`. Leave `CLAUDE.md` unread and unchanged unless Geoff explicitly asks. The shared [library contract](README.md#library-contract), [architecture](README.md#architecture) and [backup rules](README.md#import-and-export) apply to both agents.

Keep `promo/whats-new-card` local and permanent for screenshots. Update it in place for each release instead of creating per-version promo branches. Never merge it into `main`, push it or propose deleting it.

## Product boundaries

Tucked is a local-first SwiftUI library on iOS/iPadOS 18+ and macOS 15+. Keep Swift 6, system frameworks, existing BookmarkCollections names, identifiers and target memberships. Get Geoff's decision before adding dependencies, accounts, hosted services, telemetry, new monetization, tags, multiple collections per item, offline webpage archives, browser extensions, collaboration or alternative sync. Review compatibility before adding kinds.

## Data integrity

- SwiftData is authoritative. Save locally before reporting capture success, including in Share. Metadata and private CloudKit mirroring must never block saving, browsing or opening. Keep metadata providers replaceable for tests and fall back to the URL or domain on failure.
- Preserve Mac's immediate share capture with no collection and Favorite off for new items. Preserve organization on Quick Save matches. Keep interactive controls on iPhone and iPad. Each item has zero or one collection and an independent Favorite flag.
- Use `BookmarkRepository` and `CollectionRepository` for mutations. Reuse existing import/export services and `NormalizedURL` for HTTP(S) identity. Ignore fragments, default ports and known tracking parameters. Saving a matching link updates or restores it from Recently Deleted.
- Reconcile only links with nonempty normalized identity. Retain the earliest record's UUID, preserve any Favorite and use the latest modified title and collection.
- Images and text snippets have independent UUIDs. Preserve stored image bytes, OCR and snippet bodies in JSON v2. Keep v1 import and links-only HTML. Run OCR only in the app.
- Soft deletion sets `deletedAt` without extra confirmation. Confirm destructive collection deletion and permanent deletion. Preserve the 30-day purge policy.
- Keep CloudKit-compatible defaults, optionality and relationships, with large images in external storage. Use existing SwiftData and environment dependencies. Avoid a new global store or service locator.
- Preserve Tucked for Life and its availability-dependent ten-item cap across kinds. Share reads shared purchase state. Widgets read only the bounded snapshot. Keep authenticated controls, allowlisted routing and separate Photos and Screenshots pickers.

## Interface and verification

Prefer native controls, system fonts, semantic colors, SF Symbols and localizable copy. Preserve keyboard commands, focus, Dynamic Type, VoiceOver, usable tap targets and both appearances. Card labels convey title, domain, collection and Favorite where applicable.

Keep Grid/List, the compiled brand accent, native sidebar selection and visual-only hover. Check compact and wide layouts after geometry changes. Keep the grid's explicit card widths and do not bring back the old `.id()` rebuild. Verify any replacement with live iPad resizing.

Follow [build and test](README.md#build-and-test) for platform cautions. Verify both `BookmarkCollections` and `BookmarkShareExtension` for shared changes. The app embeds `TuckedWidgetsExtension`. Start with relevant tests and expand to unit and UI suites for cross-layer changes. XCTest and `-ui-testing` use an in-memory store. For local Mac work use [Tucked Testing](README.md#mac-testing-alongside-the-app-store-app) (Debug). Its normal launches use the testing App Group. Leave the installed store app and its registrations in place. Reserve Beta and Release for distribution. Use a dedicated simulator by UDID.

## Cycle and release records

Use approved active specs and current implementation over superseded plans. Root `CYCLE.md` exists only during an agreed cycle. Draft at kickoff, tick checks immediately with evidence and retire at close after reconciling open work. Never recreate a rolling TODO. Preserve CHANGELOG and DECISIONS history. The release pass owns ASC_LISTING and RELEASE_NOTES. Include only customer-visible changes supported by the changelog and diff.

Geoff owns hardware acceptance. A release-ready statement or packaging request counts as sign-off except for checks he leaves open. Record agent results separately. Follow [release verification](README.md#release-verification) for schema, entitlement, sync or signing changes. The archived matrix is historical evidence.
