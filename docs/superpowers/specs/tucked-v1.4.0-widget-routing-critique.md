# Tucked v1.4.0 — Widget routing critique

**Review date:** December 17, 2026 · **Scope:** read-only design and implementation review  
**Baseline:** `3144805dd812c9bf0e4efa83b07c185227e64b26`  
**Recommendation:** Gate Chapters 2–5 on a small, signed end-to-end routing experiment. Preserve iOS/iPadOS 18.0 and macOS 15.0 as deployment floors. Do not change the approved feature scope to accommodate an unproven transport.

## 1. Evidence and branch status

The December 14 [approved specification][spec], [implementation plan][plan] and [cycle checklist][cycle] have the right sequencing: prove the extension, foreground delivery and scene restoration with Search before adding the rest of the actions. The spec commits to native Mac widgets regardless of Mac control feasibility. It also explicitly requires authentication for controls, preservation of blocked UI, and active-library resolution of widget IDs.

**Verified remotely on December 17:** GitHub's branch listing returned only `main`; separate searches for `widget` and `1.4` branches returned none, and the compare of the supplied [planning commit][commit] against [main][compare] reported identical (0 ahead, 0 behind). The latest visible commit is the planning commit. `CYCLE.md` marks the spec/plan complete, but Chapters 1–6 are unchecked. The [Xcode project][project] defines app, Share Extension, unit-test and UI-test targets, not a widget target, and specifies iOS 18.0/macOS 15.0 minimums. The app [Info.plist][plist] does not register a custom URL scheme.

This means **no committed widget implementation or routing proof is visible in the inspected remote**, not that no work exists on Geoff's Mac. No local checkout or working branch was available in this review. If an implementation branch exists locally, the coding agent should identify its HEAD, compare it with the baseline, and reconcile these findings before making changes. No build, simulator, signing, gallery, authentication or physical-device result is claimed here.

## 2. Release blockers

### B1 — The app router cannot cross the widget process boundary

**Verified:** [MenuBarRouter.swift][router] is an app-local, main-actor observable singleton. `request` sets one optional `pending` value and increments `generation`; `take()` clears it. `consume(blocked:)` consumes even when blocked and returns nil. This is a useful in-app presentation handoff, not an interprocess transport. Compiling the same singleton into another target gives that process its own instance. App Group entitlement does not make an object or its observation shared.

[AppDelegate.swift][delegate] proves how existing Quick Actions reach the *app's* router during scene connection or warm resume. It does not establish WidgetKit or Control Center delivery. [QuickActionRoutingTests.swift][quicktests] instantiate the router directly; a test named cold launch proves pending/consume semantics, not a system launch.

Apple documents a separate widget process, recommends `Link` / `widgetURL` for ordinary widget navigation, and directs control launch actions to `OpenIntent` with membership in both app and widget targets ([A1], [A2], [A3], [A18]). Apple also documents that ordinary control intents can execute in the extension and that execution context depends on intent type and placement ([A4]). Setting `openAppWhenRun = true` is a legacy app-intent option, not a substitute for verifying where `perform()` actually executes ([A5]).

**Required:** Keep the router app-only. Establish a verified system-to-app ingress (two small adapters are fine) and record which executable receives the action. A return of `.result()` from an extension without app-side receipt is a failure, even if Tucked becomes active.

### B2 — Foreground activation is not library-window restoration

**Verified:** [BookmarkCollectionsApp.swift][app] uses a single `Window("Tucked", id: LibraryWindow.id)` on macOS and a `WindowGroup` on iOS. The Mac delegate deliberately keeps the process running when the last window closes. [MenuBarContent.swift][menubar] explicitly queues a request, calls `openWindow(id: LibraryWindow.id)`, and activates the app. The existing Settings command uses the same explicit window-opening approach. By contrast, [OpenIntents.swift][intents] only calls `OpenRoute.request` and has no explicit window restoration. An absent library view has no router observer.

Apple's window API can present the identified single window or order it forward ([A6]). SwiftUI's external event matching and `onOpenURL` can select a scene to receive a URL, including when a new scene must be created ([A7], [A8]). Neither proves that Tucked's existing window will actually become key when a control runs.

**Required:** Make single-window creation/raising part of the route contract, not an accidental result of activation. For widget URLs, test explicit scene matching and app-side `onOpenURL`; retain the single LibraryWindow. Keep any necessary app-owned window opener reachable without a mounted LibraryRootView, and do not rely on the menu bar extra being enabled. A request pending forever in a running Mac app with no window is a failed route.

### B3 — The approved OS floors cannot use OpenBookmarkIntent as the sole item route

**Verified:** [OpenIntents.swift][intents] gates `OpenBookmarkIntent` at iOS 18.2/macOS 15.2 because its two outcomes use a type-erased `.result(opensIntent:)`. For a link, it resolves the active row, marks it opened, and hands off to `OpenURLIntent`. For images/snippets it hands off to `ShowBookmarkInTuckedIntent`, which calls `OpenRoute.request(.showBookmark(id))` and marks the row opened. The latter intent has no 18.2/15.2 annotation, but it is not a general widget-opening solution: in [LibraryRootView.swift][root] the .showBookmark handler focuses a matching item, presents image/text, and does nothing further for .link. It assumes the intent already marked the item opened.

The availability hole is real from the source's explicit annotation, irrespective of whether some earlier intent-result overload might be usable. Apple describes `OpensIntent` as a result that triggers a second intent ([A9]); `OpenURLIntent` is documented for universal links ([A10]), so do not assume it is a generic custom-scheme launch mechanism. Newer `supportedModes`, execution-target restrictions or scene-targeting APIs should not become requirements at the deployment floor ([A4], [A5], [A11]); inspect exact SDK availability with Xcode when implementing.

**Required:** Use one app-owned, ID-only item-open route that works on 18.0/15.0 and all newer OSes. Reuse `IntentLibrary.activeBookmark(id:)` or its active/oldest-row semantics and the library's existing type-specific opening behavior. Do not simply remove availability annotations, forward to the existing .showBookmark case, or require `BookmarkAppEntity`/SwiftData inside the extension. Leave existing Shortcuts intent behavior intact unless a separately justified change is necessary. Prefer a separate .openWidgetBookmark(UUID) request (name illustrative) to keep Spotlight's .focusBookmark and the existing shortcut .showBookmark semantics unchanged.

### B4 — A queued request is not a successful presentation

**Verified:** `OpenRoute.request` checks `MenuBarRouter.isBlocked` at enqueue time. `LibraryRootView` consumes on appear and generation changes; the latter independently checks `sheet?.blocksAppActions`. It sets the sheet to nil before dispatch. [SheetDestination.swift][sheet] classifies draft-capable editors, paywall and drop summary as blocking; Settings and image viewer are replaceable. That protects an editor in ordinary cases. However:

- The router's mirrored flag is updated by a view observation, not synchronously guaranteed with presentation state; a cold/unmounted view may have no accurate flag.
- The root separately tracks Photos and Files presentations, deletion confirmations and errors. These are not part of the existing sheet-only predicate. The new Add Screenshots path introduces more opportunities for collision.
- `onAppear` is not a guarantee of an active/interactive window; the existing clipboard path already defers its clipboard read until the iOS scene is active. Search sets .allItems and `isSearchPresented = true`, but that assignment alone does not prove keyboard focus, especially after cold launch or when the flag was already true.
- `ShowBookmarkInTuckedIntent` marks the item opened after enqueue, before the window has necessarily consumed the request. A route can be dropped or a bookmark deleted in the gap. Even the current link intent marks before the OS handoff.

**Required:** For new widget routes, check live scene readiness and actual presentation state at consumption, immediately before interaction and before a bookmark-open mutation. Extend the predicate to active Photos/Files pickers and conflicting alerts (including deletion confirmations); use the existing replaceability rules for non-blocking sheets. Preserve existing drafts, paywalls and import summaries. A blocked route is terminal: bring the blocker forward, discard the request, and require another tap; never run it when a modal dismisses. Clear or reconcile mirrored blocking state when the window disappears. Keep the check and synchronous UI dispatch on the main actor; recheck if any async work intervenes.

Do not mark an item opened on transport acceptance. Once the active row is resolved and the action is admitted, mark it once via the normal repository method when the viewer/editor is presented or browser request is successfully handed off (use the app's existing URL-opening completion where practical; don't claim the destination webpage loaded). Missing, blocked, invalid and superseded requests must not change lastOpenedAt or remove a Forgotten row. Investigate whether normal opening helpers need a small result-returning extraction for this new route rather than rewriting Shortcuts.

### B5 — Pending is one slot, and stale IDs currently fail silently in the view

**Verified:** `generation` changes for identical requests, but multiple requests before consumption overwrite the single slot; generation observation can coalesce. `take()` prevents the same pending slot being consumed twice, not duplicate delivery of a system event. `focusBookmark(id:)` takes the oldest active matching row from the query; a missing ID silently returns to All Items and clears search. [IntentLibrary.swift][library] has active-ID lookup that excludes soft-deleted records and chooses the oldest active duplicate. Neither supplies the spec's stale-item unavailable message and refresh.

**Required:** Make the single-slot policy explicit. I recommend latest valid navigation request wins while no scene is ready; sequential taps after consumption remain new actions. Coalesce burst duplicates while they are pending or presenting, but never deduplicate forever by action or UUID. Once a capture editor is up, subsequent taps are blocked, not queued. A duplicate callback for the *same delivery* must not replay; choose a single OS callback ingress per transport, and add event identity/dedup only where instrumentation demonstrates need. Do not put a static per-timeline nonce in a URL and treat every repeat tap as a duplicate.

If the bookmark is missing, hard-deleted, currently in Recently Deleted, or unavailable after sync, do not open cached content or another bookmark; show the approved brief unavailable message and request cache rebuild/timeline refresh. If the library itself failed to load, show the existing storage failure experience rather than treating every ID as deleted. A changed URL or item kind must be resolved from current app data at execution; do not trust a previously displayed item type or cached URL. A collection ID that no longer exists must not silently resolve by name or to another collection; keep the widget's edit-required state (spec §4). WidgetKit refresh is scheduled, not an immediate visibility guarantee ([A12]).

## 3. Minimal routing experiment (Chapter 1 only)

**Hypothesis:** Control Center/Lock Screen can deliver one authenticated Search intent to the application, and a regular widget deep link can create/raise the library and deliver a typed request on both deployment floors. The same app-side receiver can later open live bookmark IDs without `OpenBookmarkIntent`.

Do this before screenshot filtering, the five production controls, final Quick Tuck layouts, cache projections, or My Tucks UI.

1. **Scaffold:** Add one native, signed WidgetKit extension to iOS/iPadOS and native macOS. Match app-group configuration and embed the extension in both products. Guard the controls bundle member for macOS 26+ while keeping regular widgets available on macOS 15.0. No second persistent store; no StoreKit, clipboard, library queries, or model objects in the extension. Verify target membership, intent metadata and gallery discovery.
2. **Control probe:** One Search `ControlWidgetButton` using a tiny `OpenIntent` with an `AppEnum` target (Search). Make the intent definition visible in both targets as Apple specifies; set `authenticationPolicy = .requiresLocalDeviceAuthentication` ([A2], [A13]). Hide a control-only intent from unrelated discovery if compatible with gallery/Action button discovery; verify this rather than accidentally exposing new Shortcuts. Type-check the implementation and legacy foreground mechanism (`openAppWhenRun` if necessary) in the minimum-target build. Ensure the app-target execution path calls the app-side dispatcher on the main actor. An extension-target implementation must not mutate its own copy of the router or report a successful launch that did not deliver. Record auth cancel, process receipt and OS handoff behavior.
3. **Regular-widget probe:** One static widget with a single Search `widgetURL`; register a namespaced custom scheme in the app (illustrative: `com.loweffortapps.tucked://route/v1/search`). Use an allowlisted parser with exact scheme/host/version/action/path shape, no free-form URL or other payload. Handle URL delivery once, ideally at the library scene root with `onOpenURL`; verify scene selection when the library is closed (SwiftUI scene-level `handlesExternalEvents(matching:)` plus view-level preference/allowance if necessary). Do not simultaneously enqueue from both UIKit scene delegates and SwiftUI. Apple prefers universal links where supported; the closed, narrow custom-scheme experiment does not need a web deployment ([A8]). Any external app can fabricate a custom URL; no URL grants privileges or bypasses device/security state. No destructive operations or direct data reads/saves through URL ingress.
4. **Small-family risk probe:** Add a second temporary target in the same small test widget (e.g., New Snippet or an inert diagnostic route) using a separate `Link`. Apple's current linking article and strategy document include .systemSmall, while another extension-creation guide lists only medium/larger for Link ([A1], [A14], [A15]). Treat docs as a design lead, and prove independent hit areas from the oldest iOS/iPadOS and Mac support before approving the four-action small layout. Do not solve this by blindly using multiple widgetURL modifiers or using Button intents for pure navigation.
5. **App adapter:** Both paths result in normal typed requests into the existing app-owned router; initial enqueue may precede mounting. Confirm the scene is attached, foreground/interactive and ready; consume once from appearance/generation/activation as needed. On Mac, use the explicit library-window open/order-front pattern or system URL scene selection. For an app-resident control on Mac, if activation does not restore a window, test an app-owned way to request opening the same library window independent of the root view; alternatively route through the verified URL ingress exactly once, not both. If the only surviving control execution is extension-side, stop and reassess rather than pretending its singleton can communicate. Use the full current blocking predicate and clear terminal requests. Ensure error/store-failure view does not leave work waiting to fire later. If multiple iPad scenes can exist, select the receiving/foreground library scene, not whichever observer happens to consume first; verify actual scene configuration before widening support.
6. **ID route probe:** Add only debug/test fixtures for one link, image and snippet; the regular widget can expose an ID-only link or inject the exact same parser input. Example route shape: `com.loweffortapps.tucked://route/v1/bookmark/<UUID>`. Resolve against active local data in the app immediately before opening. The permitted external browser URL is obtained only from the resolved, validated saved link, not the deep-link query; preserve the app's supported web URL restrictions and reject malformed or unsafe schemes. Use the existing viewer/editor, browser handoff and store mutation. Test a deleted ID as well. No production My Tucks cache needed for this proof.
7. **Instrumentation:** In debug builds log a per-delivery correlation ID, action name (or redacted ID), source, OS/build, process/bundle, scene ID and transitions: received → enqueued → window ready → admitted → presented/handed off, or terminal blocked/missing/invalid/superseded. Never log actual URLs, titles, snippet content, clipboard, or preview bytes. User-visible success means focused field/presentation/browser handoff, not a successful `perform()` return. Log window count and event count for cold, closed and repeated cases.

**Decision after the probe:** Prefer direct system delivery and app-only transient state. Avoid an App Group mailbox, queues, notifications or universal-link infrastructure upfront. If direct control delivery demonstrably cannot reach the app on an OS, test a documented alternative for that control; a shared mailbox is a last-resort experiment only if an independent, supported foreground trigger exists. A mailbox alone cannot activate or create a window. If required later, use an atomic, versioned one-shot envelope with unique delivery ID, short expiry, consume/clear on terminal outcomes, no sensitive data, and cancellation/replay tests. Never execute a stale mailbox entry on an unrelated app launch. No deployment bump or silently omitted committed widget functionality; escalate unsupported mandatory surfaces to Geoff. Mac controls remain a feasibility check, independently of native Mac widgets.

## 4. Acceptance criteria

These are **proposed release gates**, not verified results. Record OS version, hardware/simulator, build/commit, source surface, initial window/lock state, terminal log outcome, and visible result. For the chapter-one probe, Search plus a representative blocking draft and ID route are enough. Repeat the applicable cases for all five actions and My Tucks before release.

| Case | Setup and action | Pass condition |
| --- | --- | --- |
| C1 Cold iOS/iPadOS | Terminate Tucked, tap Search widget; separately Search control | App receives one request, library becomes interactive, All Items search genuinely accepts typing; no second presentation on scene appearance or activation. |
| C2 Warm/resume | Background with prior query/destination; tap Search; repeat while search is already visible but focus has moved | Focus returns, typing works. Preserve current query unless product owner chooses reset; no duplicate scene; each isolated tap is honored. |
| C3 Cold Mac | Quit Tucked completely; click native widget | One library window opens, becomes key/front, Search accepts typing; exactly one consume. Test with menu bar item on and off. |
| C4 Closed Mac | Leave process alive, close last library window, click widget | Single existing window identity is reopened, raised and focused; no manual Dock/menu-bar action, no second window or pending request left behind. Repeat for already open/minimized/background window. |
| C5 Mac controls | macOS 26+ control gallery, control from Control Center and menu bar if offered | Discoverable native control, authenticated where relevant; C3/C4 parity. On macOS 15, widgets still work with no unsupported control registration. If unsuccessful, record exact limitation; do not claim support. |
| C6 Locked/control auth | Physical iPhone/iPad locked, trigger Search; cancel unlock; unlock normally later | No request, launch action, clipboard read, presentation, save or opened mutation after cancellation; no delayed execution. Authenticate on a fresh tap and get exactly one Search. Repeat with Action button iPhone and Lock Screen/Control Center where offered. |
| C7 Blocked | Seed unsaved Add Link, snippet, edit/collection draft; separately paywall, drop/import summary, Photos/Files picker, delete confirmation | Tap control/widget while blocker exists. Raise current UI without losing typed content, changing destination/import target, adding a second modal or opening browser. Consume and discard, no action on dismissal. Fresh tap after dismissal succeeds. |
| C8 Repeated taps | Two sequential identical Search taps after first consumption; rapid taps during cold launch; two different actions before readiness; duplicate delivery | Fresh sequential events work. Proposed single-slot policy: latest valid pending route wins, superseded routes do not execute later; same-event duplicates do not double-present. While a capture editor/picker is displayed, next conflicting action is blocked. No double saves or navigation loops. |
| C9 Mixed item opening | Widget/ID probe for a real active link, image, snippet on 18.0/15.0 and recent OS | Current valid link opens in default browser; image viewer and snippet editor appear in Tucked, each once. One normal opened-state mutation per accepted action; no availability crash or dependency on newer OpenBookmarkIntent. |
| C10 Stale ID | Render then soft-delete, permanently delete, sync-remove, or edit URL; tap old ID | Missing/soft-deleted → brief unavailable feedback, refresh requested, no external launch or lastOpenedAt mutation. Changed URL → only current valid URL opens. Restore same UUID → active record opens. No other row substituted. |
| C11 Blocked item race | Tap an ID while draft exists or simulate blocker/deletion between delivery and scene readiness | No browser/viewer launch, no premature markOpened, no cache mutation asserting success, no delayed opening. |
| C12 Invalid routes | Wrong scheme/host/version, unknown action, malformed/noncanonical UUID, extra components, encoded external URL, query/fragment, arbitrary http/file/javascript payload | No actionable request or data mutation. Strict parser rejects, no launch of arbitrary destination. Existing library remains usable. |
| C13 Failed store / multiple scenes | Simulate store-open failure; if multiwindow enabled exercise two iPad windows | Failure UI, no route replay later. Active/selected scene consumes once; other window does not dismiss its UI. |
| C14 Quick Tuck hit areas | Temporary 2-target small probe, then final 4-target small and 5-target medium on all devices | Each target, including first/last or edge, opens only its own action; background has defined harmless behavior. Test real widget surfaces, not preview hit testing. |
| C15 Capture parity | Chapter 2+ each of Add Link, Add Photos, Add Screenshots, New Snippet | Existing clipboard assistance runs in the active app only; empty draft/editor, correct picker filter and snapshotted target; cancel saves nothing. No silent save, auth bypass or conflicting picker. |
| C16 Refresh and regression | Open Forgotten item; tap old row before refresh; open existing Shortcuts, Spotlight, Home Screen Quick Actions and Mac commands | Opened item leaves Forgotten on rebuilt timeline; until then ID validation remains live. Widget navigation doesn't change the existing Spotlight focus-only semantics or Shortcuts behavior. Existing window reopen and purchase rules pass. |

### Minimum evidence matrix

- **Compile/sign:** iOS/iPadOS 18.0 and macOS 15.0 deployment targets; no unguarded 18.2/15.2 or 26+ API. Verify the native extension embeds and registers. Record SDK and target membership.
- **Runtime floors:** iOS 18.0/18.1 and macOS 15.0/15.1 where available, plus 18.2/15.2 or later and current OS. The floor matters; a current-OS pass does not prove baseline behavior. If no floor runtime is accessible, keep the runtime cell explicitly unverified (not passed) and record the release decision with Geoff.
- **Physical surfaces:** iPhone and iPad Home Screen/Control Center, supported Lock Screen controls, actual Action button, native Mac desktop and Notification Center; optional controls on Mac 26+. Simulator/unit coverage complements rather than replaces these. Verify authentication cancellation on actual hardware.
- **Automated:** parser table tests; pending-before-attach, actual readiness transition, latest-pending policy, repeated identical consumed requests, terminal blocked discard and dismissal, duplicate event delivery, failure cleanup; in-memory repo tests for active/deleted/restored/missing ID, typed dispatch, invalid URL and one opened mutation, no mutation on block. Add UI tests for search typing and close-window restoration. Existing router tests remain useful as invariants.
- **Exit rule:** Chapter 1 stays open until supported minimum and current target builds pass and a real Search control and widget demonstrate cold/warm routing and closed-Mac-window restoration. Keep unavailable device checks explicitly open in Tucked Testing. Chapter 5 must additionally demonstrate the mixed-item and stale-ID cases independent of the newer intent. Treat Mac-control feasibility as its own recorded result, not a requirement to raise deployment floors.

## 5. Recommendations (not independent release blockers)

- Keep Quick Tuck and My Tucks as navigation-only widgets. `widgetURL` is appropriate for one featured item; separate `Link` elements for rows/actions avoid needing a separate App Intent handoff per item. WidgetKit permits only one `widgetURL` per hierarchy; define background-tap behavior intentionally. A link can launch Tucked briefly before handing off to the browser; the spec commits to the correct destination, not keeping the app invisible.
- Keep app group display cache and routing mechanics distinct. The widget cache is not the source of truth for item resolution, authentication or opened state. No sensitive payload in the route even when previews are enabled.
- Preserve the existing Search query semantics unless Geoff decides otherwise (the current .search handler sets .allItems but does not clear searchText). Test focus restoration rather than introducing arbitrary sleeps or resetting every time.
- Do not expand the legacy router into a generic durable navigation service or refactor all previous intent paths during this release. Extract only the admission/dispatch/opened-state behavior actually needed for new routes; protect existing Quick Actions, Spotlight, menu commands and Shortcuts with regression tests.
- Apple explicitly introduced third-party controls on Mac in macOS 26, including menu-bar placement ([A16], [A17]). The open question is Tucked's discovery, authentication and closed-window behavior, not whether the OS has controls in principle. Retain the approved Mac widget commitment even if Mac controls fail.

**Suggested coding-agent handoff:** First inspect the actual local branch, then perform the Chapter 1 spike and write a small evidence note showing process delivery, selected scene/window and terminal outcomes per OS. If the probe disproves direct routing, report what failed and ask for a scope/transport decision before proceeding; do not mark the cycle complete on a compile-only pass. Do not modify the repo based on this critique alone without Geoff's instruction.

## 6. Copy-ready coding agent prompt

Before proceeding with Tucked v1.4.0 widget implementation, read the December 14 approved spec, implementation plan, and widget routing critique.

Run a minimal, reversible Chapter 1 routing experiment:

- Inspect the current working branch and reconcile any progress against the critique.
- Prove an authenticated Search control and a deep-link widget using the existing app-side MenuBarRouter.
- Verify cold and warm launches, closed Mac window restoration, authentication cancellation, blocked presentations, and repeated taps.
- Prove ID-based bookmark opening and stale-ID handling without relying on APIs newer than iOS 18.0 or macOS 15.0.
- Record automated and device-tested results separately. Identify any unverified cases.

Avoid architectural refactoring, production widget layouts, and deployment target changes. Do not merge into main.

Report findings, limitations, and the recommended routing architecture. Stop for my approval before proceeding with full widget implementation.

## Sources

### Repository (pinned to reviewed commit, except comparison)

- [Planning commit][commit] and [main comparison][compare].
- [Approved spec][spec], [implementation plan][plan], [CYCLE.md][cycle].
- [App][app], [router][router], [menu-bar content][menubar], [app delegate][delegate], [library content/Spotlight handler][content], [library root][root], [sheet predicate][sheet], [OpenIntents][intents], [IntentLibrary][library], [QuickActionRoutingTests][quicktests], [Xcode project][project], [Info.plist][plist].

[commit]: https://github.com/loweffortgeoff/Bookmark-Collections/commit/3144805dd812c9bf0e4efa83b07c185227e64b26
[compare]: https://github.com/loweffortgeoff/Bookmark-Collections/compare/3144805dd812c9bf0e4efa83b07c185227e64b26...main
[spec]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/docs/superpowers/specs/2026-12-14-v1.4.0-spec.md
[plan]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/docs/superpowers/plans/2026-12-14-v1.4.0.md
[cycle]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/CYCLE.md
[app]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/BookmarkCollectionsApp.swift
[router]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Features/MenuBar/MenuBarRouter.swift
[menubar]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Features/MenuBar/MenuBarContent.swift
[delegate]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/AppDelegate.swift
[content]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Features/Library/LibraryContentView.swift
[root]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Features/Library/LibraryRootView.swift
[sheet]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Features/Library/SheetDestination.swift
[intents]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Intents/OpenIntents.swift
[library]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Intents/IntentLibrary.swift
[quicktests]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollectionsTests/QuickActionRoutingTests.swift
[project]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections.xcodeproj/project.pbxproj
[plist]: https://github.com/loweffortgeoff/Bookmark-Collections/blob/3144805dd812c9bf0e4efa83b07c185227e64b26/BookmarkCollections/Info.plist

### Official Apple documentation

[A1]: https://developer.apple.com/documentation/widgetkit/linking-to-specific-app-scenes-from-your-widget-or-live-activity
[A2]: https://developer.apple.com/documentation/widgetkit/creating-controls-to-perform-actions-across-the-system
[A3]: https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities
[A4]: https://developer.apple.com/documentation/appintents/configuring-the-runtime-behavior-of-your-app-intents
[A5]: https://developer.apple.com/documentation/appintents/appintent/openappwhenrun
[A6]: https://developer.apple.com/documentation/swiftui/openwindowaction
[A7]: https://developer.apple.com/documentation/swiftui/system-events
[A8]: https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app
[A9]: https://developer.apple.com/documentation/appintents/opensintent
[A10]: https://developer.apple.com/documentation/appintents/openurlintent
[A11]: https://developer.apple.com/documentation/appintents/appintent/supportedmodes
[A12]: https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
[A13]: https://developer.apple.com/documentation/appintents/intentauthenticationpolicy/requireslocaldeviceauthentication
[A14]: https://developer.apple.com/documentation/widgetkit/developing-a-widgetkit-strategy
[A15]: https://developer.apple.com/documentation/widgetkit/creating-a-widget-extension
[A16]: https://developer.apple.com/videos/play/wwdc2025/278/?time=1092
[A17]: https://developer.apple.com/documentation/widgetkit/controls-collection
[A18]: https://developer.apple.com/documentation/appintents/openintent

- [A1] Linking to specific app scenes from your widget or Live Activity.
- [A2] Creating controls to perform actions across the system (OpenIntent, target membership).
- [A3] Adding interactivity to widgets and Live Activities (separate processes; navigation recommendation).
- [A4] Configuring the runtime behavior of your app intents.
- [A5] AppIntent.openAppWhenRun (legacy compatibility and extension restrictions).
- [A6] OpenWindowAction (single Window ordering).
- [A7] SwiftUI system events (including external event matching).
- [A8] Defining a custom URL scheme for your app (registration, scene delivery, input validation).
- [A9] OpensIntent.
- [A10] OpenURLIntent.
- [A11] AppIntent.supportedModes.
- [A12] Keeping a widget up to date.
- [A13] IntentAuthenticationPolicy.requiresLocalDeviceAuthentication.
- [A14] Developing a WidgetKit strategy.
- [A15] Creating a widget extension.
- [A16] WWDC25 — What's new in widgets (macOS controls).
- [A17] WidgetKit Controls.
- [A18] OpenIntent (foreground behavior and target).

**Evidence boundaries:** Apple documentation establishes supported API patterns, not Tucked-specific execution order or minimum-OS runtime behavior. The observed repository is a remote snapshot; signing, target compilation, process logs, actual authentication, window lifecycle and taps must be confirmed by the coding agent on the relevant builds and devices. The custom scheme, separate item route, coalescing and readiness policy are recommendations, not already-approved implementation details.
