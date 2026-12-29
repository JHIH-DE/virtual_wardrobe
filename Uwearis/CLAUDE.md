# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository. It is the **binding engineering standard** for this project — new code and refactors must follow it. If a rule here conflicts with existing code that hasn't been migrated yet, the rule wins for new code; migrating old code to match is tracked separately (see [Migration debt register](#migration-debt-register-flutter) below), not silently done as a side effect of unrelated work.

Several rules below distinguish **current state** (what the codebase actually looks like right now, evidence-checked), **target pattern** (what new or substantively-touched code must follow), and **migration debt** (existing code that doesn't yet match the target — not to be mass-migrated as a side effect of unrelated work). Where a rule doesn't make this distinction explicitly, it's because current state and target already match.

## Meaning of substantively touched

A file is **substantively touched** when the current task changes its behaviour, data flow, provider/service interaction, state handling, navigation, or visible layout. A comment edit, typo fix, import cleanup, generated-code update, mechanical rename, or unrelated one-line correction does not trigger a full migration of every debt item in that file.

When a trigger fires, fix the relevant local debt that can be safely verified within the same task. Do not turn a small feature or bug fix into an unbounded file-wide rewrite. Widget reuse is the exception to this narrow-scope rule: before adding a new visual component, always perform the reuse search in [Widget reuse and extraction](#widget-reuse-and-extraction), because creating another near-duplicate makes the codebase permanently harder to converge.

## Language

Respond to the user in Traditional Chinese (繁體中文). Code, identifiers, and commit messages stay in English as usual.

## Related repository

This is the Flutter frontend ("Uwearis" / "virtual wardrobe"). The FastAPI backend lives in a separate sibling repository (`virtual-wardrobe-backend` — ask for its local path if it isn't already known in this environment), which has its own `CLAUDE.md`. That document is the sole source of truth for backend architecture, layering, naming, and feature behavior — this file does not duplicate it. Read it before working on any backend code. When the two disagree on anything backend-related, the backend repo's own `CLAUDE.md` wins; this file only governs the Flutter code below and the [Shared contract](#shared-contract-both-stacks) section at the end.

## Commands

```bash
# Run the app (env vars required)
flutter run --dart-define-from-file=dart_defines/dev.json

# Build
flutter build apk --dart-define-from-file=dart_defines/dev.json
flutter build ios --dart-define-from-file=dart_defines/dev.json

# Lint
flutter analyze

# Tests
flutter test
flutter test test/services/garment_service_test.dart   # single test file

# Opt-in end-to-end tests against a local seeded backend (never run by `flutter test`)
# see integration_test/README.md
```

`dart_defines/dev.json` is gitignored — copy from `dart_defines/dev.json.template` and fill in the Google OAuth client ids. The backend URL is **not** in the JSON: it lives as `Env.baseUrl`'s `defaultValue` (`lib/core/config/env.dart`), the single source of truth — override per-build with `--dart-define=BASE_URL=…` if needed. `flutter test` runs without `--dart-define-from-file`, so the service tests rely on that `defaultValue`.

---

# Flutter Frontend Rules

## Architecture

**Layer structure:**

- `lib/data/` — plain Dart model classes (`Garment`, `Outfit`, `Trip`, ...). Each has `fromJson`/`toJson`; models with nullable fields that are genuinely mutated in place also get `copyWith` with `clearX` bool flags (see [Data models](#data-models) below — not every model needs this).
- `lib/core/services/` — REST API clients. All mix in `BaseService`, which provides `authHeaders()`, `decodeMap()`, `throwIfAuthExpired()`, `withAuth()`, and `sessionGuard()` (binds a multi-step flow to its session — see [Session-bound async flows](#session-bound-flows)). Most services are plain classes instantiated per call. `GarmentService` and `OutfitService` are the current cache-backed singletons (via `factory` + `_internal()`); do not make another service singleton unless it holds equivalent shared mutable state.
- `lib/core/providers/` — Riverpod providers over services. Stateful collections/profiles use `AsyncNotifierProvider`; a few parameterized reads use `FutureProvider.family`. `tripDetailProvider` (`AsyncNotifierProvider.family`, per trip id) is the session cache behind Trip Details / Suitcase — a `TripOutfitCollection` (the trip's date-free outfit collection plus its suitcase). Every backend trip-outfit endpoint returns the whole collection; apply it with `setCollection`. Today's plan (`dailyOutfitProvider`) may point at a trip's outfits and re-reads on `TripDetailNotifier.collectionChanges`: `setCollection`, a `reloadTripDetail` whose outfit ids changed, and `announceCollectionChanged` (a deleted trip, a trip outfit confirmed gone) all fire it. Any action that changes a trip's outfits or suitcase must write its result back through the notifier's mutation methods, since those pages no longer re-fetch on return. Missing garments are derived locally from the suitcase (`TripOutfit.missingGarments`), so a suitcase change needs no outfit patching. Network-backed future providers must use the shared `appRetryPolicy` (see [Async provider retry policy](#async-provider-retry-policy)). Providers expose `refresh()` and verb+noun mutation methods (`addGarment`, `removeGarment` — see [Naming](#naming-conventions)).
- `lib/core/config/` — `Env` reads `String.fromEnvironment` values; `AppConfig` exposes `fullApiUrl`.
- `lib/core/utils/` — cross-cutting helpers: `debug_log.dart` (logging), `signed_url.dart` (GCS signed-URL expiry), `crash_handler.dart`, `route_observer.dart`, `image_cache_bust.dart`, `try_on_mixin.dart`, `auto_save_controller.dart` (see [Auto-save vs. explicit Save](#auto-save)).
- `lib/app/` — app shell. `wardrobe_shell.dart` hosts `WardrobeShell`, the persistent 4-tab (`Home`/`My Closet`/`Outfits`/`Trips`) `IndexedStack` shell — see [Navigation](#navigation). `explore_shell.dart` hosts `ExploreShell`, the same shape for the Explore side (pushed from Home's `SpaceSwitchButton`; tabs `Explore`/`Search`/`Bag`/`Saved`/`Inbox`, each its own `Scaffold`; `ExploreHomePage`'s The Edit (issue masthead + story carousel, men/women `SegmentedSwitch`) is the latest published magazine issue from `magazineHomeProvider` (edited in the CMS), and Read opens `MagazineStoryPage`; the sections below it (The Selection, Lifestyle, Match Your Wardrobe) are still a static mock-up, their hearts visual only; `Search` puts its search bar in the `AppToolBar`, `Bag`/`Saved`/`Inbox` use the wardrobe tabs' left-aligned title bar). `lib/app/theme/` has `AppColors`, `AppTextStyle`, `AppDimens`, `AppGlass` (glass materials — bar, panel, icon disc, action disc — as fills, sheens and blurs built from `AppColors.glass*`), `AppDurations` (`fast` 150ms / `standard` 200ms animation durations), `AppTheme` (Material 3).
- `lib/features/pages/` — one file per screen, grouped flat: `wardrobe/` (the `WardrobeShell` side), `explore/` (the `ExploreShell` side), `settings/` (Settings and the pages it leads to; `SettingsButton` opens it from both sides' toolbars), `common/` (app-level or side-independent: login, camera, image editor, location picker, debug tools). `test/pages/` mirrors the same groups. A non-page file beside a page holds pure state logic for that page (or the pages that share it), not another screen: `wardrobe/create_outfit_selection.dart` (`OutfitSelection` / `OutfitSlot` — the in-progress picks of `CreateOutfitPage` and `OutfitEditPage`: slot capacities, the accessory add-slot rule, placement; immutable, no `setState` / context / provider / API) is unit-tested on its own. Everything else stays in each page: `CreateOutfitPage` keeps locks, Match a Look's picks, adjustments and its `setState`s; `OutfitEditPage` keeps its fixed suitcase pool, invalid-garment badges and its `setState`s; each page still builds its own picker candidates (`_addGarmentCandidates`). Don't change `OutfitSelection`'s behaviour to fit one page — both depend on it. A page owns route arguments, provider/service coordination, navigation, screen-level loading/error handling, and composition of the screen's major sections. It should not reimplement reusable visual objects that already exist under `lib/features/widgets/`.
- `lib/features/widgets/` — reusable UI components, organized `common/{buttons,cards,fields,images,overlays}` plus per-domain `garment/`, `outfit/`, `trip/`. `magazine/` (Explore's magazine: `MagazineStoryView` (an `article`'s blocks), `MagazineSlideView` / `MagazineCoverSlideView` (one full-screen slide of a `story`; the reader owns paging and chrome), `MagazineItemCard`, `MagazineItemGrid`, `MagazineNetworkPhoto`, over the models in `lib/data/magazine.dart`) is also rendered by the magazine CMS (Flutter Web, its own git repo at `~/Documents/uwearis_cms`, GitHub `JHIH-DE/uwearis_cms`; it depends on this package via `path: ../../StudioProjects/Uwearis`, so moving either folder breaks it), so everything it imports must stay web-safe: no `dart:io`, no services/providers/auth (hence `MagazineNetworkPhoto` instead of `AppImage`). Similar UI objects across pages must converge on one canonical Widget whenever they represent the same product concept and behaviour; see [Widget reuse and extraction](#widget-reuse-and-extraction).
- `lib/l10n/` — ARB source files (`app_en.arb`, ...); `flutter gen-l10n` generates `lib/l10n/generated/app_localizations.dart` (`AppLocalizations`). There is no `AppStrings` class — all user-facing strings go through ARB.
- `test/helpers/` — shared test harness. `seeded_notifiers.dart` has provider fakes whose `build()` serves a fixed list (`SeededGarmentsNotifier`, `SeededOutfitsNotifier`, `SeededDailyOutfitNotifier`, `SeededTripsNotifier`; everything else is the real notifier). `outfitsProvider` holds `OutfitGroup`s: `SeededOutfitsNotifier(outfits)` makes each outfit its own one-version group (`singleVersionGroup`), `SeededOutfitsNotifier.groups(...)` seeds groups as they are. For Garments / Outfits, `refreshReseeds: true` makes `refresh()` put the seed back without fetching; left `false`, `refresh()` — and a `refreshIfNeeded()` that calls it — is the real one and goes to the network. Pick the one the test means: a fake with the wrong setting silently skips (or adds) a refresh request. A fake that delays, fails, counts calls or stubs another method stays local to its test file.

### Navigation

Imperative throughout (`Navigator.push`/`MaterialPageRoute`). No named-route or go_router setup. The 4 wardrobe tabs are never pushed as routes — `WardrobeShell` (`lib/app/wardrobe_shell.dart`) keeps them alive in one `IndexedStack` and swaps the visible index via `setState`, so switching tabs preserves scroll position/filters and never re-runs `initState`. `WardrobeShellScope` (`lib/features/widgets/common/wardrobe_nav_bar.dart`) is an `InheritedWidget` exposing `selectTab`/`setLoading` down to any descendant — a wardrobe-tab page calls `WardrobeShellScope.of(context).setLoading(true, tab: WardrobeTab.home)` instead of showing its own loading overlay (see [Loading/empty/error state](#loadingemptyerror-state)). `WardrobeNavBar` (same file) is built once by `WardrobeShell`, not per-page. Its raised center button is the assistant's entry (no quick-action menu since 2026-12-22; My Closet / Outfits / Trips each have a ＋ as their toolbar's last action instead; Outfits' toolbar has no calendar button, the Outfit Schedule sheet opens only from the assistant): `AgentAvatar` (`widgets/agent/`) draws `agentStatusProvider`'s `AgentStatus` (idle / newSuggestion dot in `emphasis` / working arc / ready check), and a tap pushes `AssistantPage` after `markAgentSeen()`. Without a conversation the page shows shortcuts into existing flows (Create Outfit, the Outfit Schedule sheet, New Trip, Add Clothing) and its Insights section, which opens Wardrobe Insights and, once there is an outfit, Outfit Insights (after AI consent; neither has a toolbar button any more); Insights rows are `AppListCard`s like Settings' (label `AppListCard.labelStyle`, glyph `AppListCard.leadingIconSize`). The chat (backend contract: `docs/requirements/assistant_api.md` in the backend repo) shows while `AppConfig.enableAssistantChat` is on (all builds since 2026-12-26, when the backend reached staging); the backend's `assistant.enabled` flag pauses it (`FEATURE_DISABLED`: the field is disabled and says so once above it, the refused message only reads Not Sent; old conversations stay readable). With no API to read the flag, opening the page and app resume lift the pause (`clearPause`), so the next send finds out. `assistantChatProvider` (`AssistantChatNotifier`) holds the open conversation and the reply in flight; it is kept alive with the app, so a reply keeps streaming after the user leaves the page, and only Stop (`stopReply`) or switching conversation cancels it. `AssistantService.sendMessage` streams the reply over SSE through `BaseService.withAuthStreamed` (same session binding and 401 refresh as `withAuth`; no overall timeout, a 45s idle timeout against the backend's 15s pings). Each new message gets its own `client_message_id`; a resend after a lost connection reuses it (the backend replays the stored reply, uncharged), while the user's Retry is a new message with a new id, since a replay repeats a stored failure too. A reply that breaks off is never retried by sending again: the conversation is re-read (`syncConversation`, also on app resume). Error copy comes from `assistant_error_text.dart` by `error_code`; the backend's own `message` is never shown. The toolbar has one button: New Chat once the conversation has messages, History on a blank one (none while the last conversation loads; both when a conversation picked from History fails to open). History opens `AssistantHistoryPage` (grouped by day; searched by the backend, `?q=` over titles and the user's own messages, since the list is paged; swipe to rename, or to delete after confirming). A reply's cards (`AssistantCardList`, `widgets/agent/`) reuse `GarmentCard` / `OutfitCard` (the closet's or Outfits' copy when loaded, a copy built from the card otherwise) and `PillButton` for navigation; `assistant_navigation.dart` maps each `screen` to the App's page (Garment Details via `openById`, Outfit Details reading the group when Outfits hasn't it, Create Outfit with `initialGarmentIds` / `startMatchALook` through `openAddOutfit`). A wardrobe tab (closet / outfits / trips) pops back to the shell and switches tab through `AssistantPage.onSelectTab`, which only `WardrobeShell` passes; without it those buttons are hidden. `daily_outfit` opens Today's Outfit only for today's date; any other date shows no button (opening a given day was decided against, 2026-12-26). The mic (`AppConfig.enableAssistantVoice`, debug builds only until it has been tried on real phones and the privacy policy names Apple's / Google's speech recognition) runs `VoiceDictation` (`lib/core/utils/voice_dictation.dart`, over `speech_to_text`): the phone's own recognition types into the field at the cursor, in the app's language, and nothing is sent until Send. It ends on a tap, 4s of silence, 55s, or any other change to the text (typing, sending), after which late words are dropped; leaving the page or the app ends it too. iOS reports ready with the microphone refused, so it checks `hasPermission` itself and a refusal points to Settings. Android asks for `RECORD_AUDIO` only (no Bluetooth permission). The field's "+" (`showAssistantAttachmentSheet`) shows only in debug builds (`AppConfig.enableAssistantAttachments`) until the backend that reads attachments is deployed: an older one ignores them and answers as if nothing had been attached. Closet / Outfits open `AssistantGarmentPickerPage` / `AssistantOutfitPickerPage` (multi-select over `GarmentGrid` / `OutfitGrid`, with their own category, filter and scroll, never the tabs'), which start on what is attached and pop the whole new pick. `AssistantAttachment` (`lib/data/assistant.dart`) is a reference to a saved garment / outfit, a local photo, or a deleted one; the page keeps up to six (`AssistantChatNotifier.maxAttachments`), `AssistantAttachmentStrip` previews them above the text, and adding one never uploads, analyses or charges. A message sends them as `attachments: [{type, id}]` and shows them above its bubble (`AssistantMessage.attachments`; one the backend reports unavailable shows Deleted); Retry resends them; once one is gone (`ASSISTANT_ATTACHMENT_UNAVAILABLE`, whose `params.attachments` marks which, and which refreshes the closet and Outfits lists) Edit message takes its place, putting the text and the attachments left back in an empty field. Camera / Photos (`enableAssistantPhotosPreview`) can't be sent yet: a message with a photo is refused and keeps both, never sent without it. The page caps `AssistantInputBar` at the body's height, so on a short screen its text scrolls instead of overflowing. A proposed action (`pending_action`) is an `AssistantActionCard` (summary, price or Free, state; Confirm / Cancel while pending or failed), its `result_cards` under it once it succeeded. `AssistantChatNotifier.confirmAction` sends one `Idempotency-Key` per attempt: kept while the outcome is unknown (timeout, dropped connection, bare 5xx) so the next tap replays it, dropped on any answer, and on a re-read showing the run failed, since a failed run is retried with a new key. An unknown outcome or `409 ASSISTANT_ACTION_IN_PROGRESS` is followed by re-reading the conversation (`actionPollInterval`, up to `actionPollLimit`), never by confirming again; `ALREADY_HANDLED` re-reads, `410 EXPIRED` marks it expired. A try-on or advice confirm first goes through `ensureAiConsent` (and a try-on through `ensureVirtualModelReady`) on the page. A succeeded action refreshes what it changed (`_refreshAfter`: Outfits for a try-on, pins / today's plan for daily actions, the trip's `tripDetailProvider` if alive, the closet and `GarmentService`'s cached copy for a garment edit); points refresh through the service. Sending a message (and Retry) first goes through `ensureAiConsent`; declining keeps the typed text. `AgentStatusNotifier` follows `assistantChatProvider`: `working` while a reply streams or a confirm is in flight, then `ready` if that left a new pending proposal or an action's outcome while the assistant wasn't on screen (`setAssistantVisible`, from `AssistantPage`'s mount and `RouteAware`), else `idle`. Sign-in invalidates it before the chat. Nothing sets `newSuggestion` yet.

### Virtual try-on

`generate`/`regenerate` on the backend's `OutfitGroup`/`Outfit` API are synchronous — the AI render finishes before the HTTP call returns. `TryOnMixin` (`lib/core/utils/try_on_mixin.dart`) reflects this: a single `await OutfitService().generateOutfit(...)`, no `Timer`/`Completer` — the only polling is recovery of a *lost reply* (below), never the normal path. `TripService.tryOnTripOutfit` is a second, separate try-on path (used from Trip Outfit Details, opened from Trip Details' outfit grid; first render or in-place re-render on one endpoint) that follows the same synchronous single-call shape — don't reintroduce polling in either path; there is no async job/queue on the backend to poll. `TryOnMixin` also owns the new-outfit *draft group* and the attempt's `Idempotency-Key`, which the backend enforces (one render and at most one quota unit per key; see its `outfit_generation_requests`). A reply that never arrives (timeout, dropped connection, gateway 502/503/504) or a `409 TRY_ON_GENERATION_IN_PROGRESS` is recovered by polling `GET /outfit/generations/{key}` — never by rendering again; still running after ~5 minutes of checks shows `tryOnStillRendering` and keeps the key, so the next tap replays the result. A definitive failure is final for its key (the backend replays it), so the retry gets a new key in the same draft group. **A finished render is never deleted for the user having stopped waiting**: Create Outfit's overlay action is *Stop Waiting* (with a confirm stating the render continues and counts if it finishes), a render landing after the page is gone is kept and handed to `performTryOn`'s `onLandedAfterLeave` (Create Outfit refreshes `outfitsProvider`), and a draft group is only deleted when its outcome is known to be empty. Don't decide to delete a backend result from a widget's `mounted` state. Status checks go through `checkTryOnStatus()` (`lib/core/utils/try_on_status.dart`), which separates *known* outcomes (succeeded / failed / not received) from *unknown* ones (running / unreachable / `unavailable` — a backend without the status endpoint answers 422/404 without `TRY_ON_GENERATION_NOT_FOUND`): an unknown outcome is never shown as a failure, never deletes anything, and never triggers a new request by itself. Against such a backend the copy is `tryOnOutcomeUnknown` (no promise that a retry is free), and a retry first checks the draft group for a landed render, then asks (`confirmRetryWhileUnknown`) before sending — as a new key in a new draft. Every generate sends `X-Try-On-Protocol: 2` (ignored by backends that don't know it). Each attempt's key is stored in `PendingTryOnStore` (SharedPreferences, cleared at sign-out, 30-minute limit) until its outcome is known; `WardrobeShell` runs `recoverPendingTryOns()` at startup and on resume — status reads only, refreshes `outfitsProvider` when something landed, deletes a draft only when confirmed failed/never-received *and* empty, skips keys the running process is still handling. Create Outfit routes a system back mid-render through the same Stop Waiting confirm (`PopScope`). **All three render paths share this** through `lib/core/utils/try_on_request.dart`: `sendKeyedTryOn` (Create Outfit via `TryOnMixin`, and Outfit Details' regenerate — which reuses its key for a retry of the same outfit while the outcome is unknown) and `sendTripTryOn` (Trip Outfit Details: its endpoint takes no key and has no status, so a lost reply is recovered only by re-reading the trip until that outfit's image marker — outfit id + stored object path — changes; a retry while unknown re-reads first, then asks via `showRetryWhileUnknownDialog`). Each page shows *Stop Waiting* on its render overlay and routes a system back mid-render through `showStopWaitingDialog` (`common/overlays/try_on_dialogs.dart`); a result landing after the user left is still applied (provider write-back, image cache bump, Outfits refresh). `PendingTryOn.kind` tells relaunch recovery how to check each record (`keyed` by status, `trip` by the trip's image marker); `WardrobeShell` writes recovered trip collections back only into a `tripDetailProvider` that's alive. After a render that used a try-on succeeds — Create Outfit / Create Version, Outfit Details' regenerate, Trip Outfit Details' try-on — `announceRemainingPoints()` (`lib/core/utils/remaining_points.dart`) re-reads the balance through `pointsProvider` and shows it via `showAppSnackBarOn` on whatever screen is up by then (the root overlay and the notifier are taken before the render's `await`). Nothing after a failure (refunded), when the read fails, or for a Create Outfit render that lands after the user left. A new render path calls the same helper. Note: `Outfit.errorMessage` (`lib/data/outfit.dart`) is parsed from and serialized to JSON but not read anywhere in `lib/` — a leftover from an earlier job-based design. `Outfit.status` is read only to decide whether an outfit can be used: `daily_outfit_provider.dart` treats only `status == 'completed'` outfits as daily-outfit candidates, Manual outfits without a try-on photo included (the backend's own candidate rule); Outfit Details offers Schedule (the ⋯ menu item; its date sheet is titled Wear on a Day) only for a completed version; and `OutfitVersionPickerPage` won't plan an unfinished one (the backend refuses it with `OUTFIT_NOT_PINNABLE` / `not_completed`). Neither is a job state to poll or build try-on logic on.

### Manual outfits (no try-on photo)

Create Outfit opens with `TryOnSettingsCard` (`widgets/outfit/`, version mode too): a "Generate AI try-on image" switch and, while on, the background row; off is Manual. The switch's last value is kept on the device (`GenerateTryOnPreference`, on by default, cleared by `clearSignedInSession`). The toolbar's "⋮" `AppPopupMenu` (as on Outfit Details) offers AI Styling and Match a Look; AI Styling opens a dialog with temperature band and style `PickerField`s (as on Garment Details), and its Done keeps the picks and runs AI Styling (Cancel discards them). Manual (switch off) hides the background row and the adjust swipe action (AI Styling and lock stay, since they only pick garments), and Create calls `OutfitService.createManualOutfit` (`POST /outfit/{group_id}/manual`: free, no render; the backend names and styles it from the garments) instead of `performTryOn`, then opens the result like a try-on (`OutfitDetailsPage(isNew: true)`, or pops it back in version mode). An outfit with an empty `imageUrl` is shown as `OutfitGarmentCollage` (garments from `garmentsProvider`, laid out by the shared `GarmentCollage`, which Trip's outfit tile also uses) — through `OutfitImage(garmentIds:)` or, where a page renders the photo itself (Outfit Details, Today's Outfit, Home), by checking `imageUrl.isEmpty`. Such an outfit is a Daily candidate and has no Share. Outfit Details puts nothing under the image: its try-on action is the ⋯ menu's item (or, without a menu, the corner badge, whose tooltip names it) and opens the regenerate flow's confirm and charge — Generate Try-On (✦) on the board, Regenerate Try-On (↻) over a try-on. That confirm is `showTryOnConfirmDialog` (`widgets/outfit/try_on_confirm_dialog.dart`): a Background row (`OutfitBackgroundField` → `showBackgroundPickerSheet`, as in Create Outfit) starting on the outfit's own `backgroundId` while it's still listed, else the Fitting Room default; the shown background goes out as `background_id`, or none when the list never loaded (the backend keeps the outfit's own). A retry of an attempt whose outcome is unknown shows no picker and resends the background that attempt was sent with (`_regenerateBackgroundId`), since a replayed key must carry the same body; a `BACKGROUND_NOT_FOUND` reloads `backgroundsProvider`. There is no Change Image sheet: uploading the user's own photo and going back to the board (Use Outfit Board) were both removed on 2026-12-13.

### Moving a version to another outfit {#outfit-move}

Outfit Details' photo ⋯ menu offers Move Version for a saved `general` version (a group's only version too). `OutfitGroupPickerPage` (`purpose: moveVersion`) lists the other `general` groups from `outfitsProvider` (`OutfitGrid` of covers); a full group (`OutfitGroup.maxVersions`, 10) answers a tap with a dialog, and the toolbar's ＋ (only when the group has other versions) asks for a name (`showTextInputDialog`, starting blank) and moves it into a new group of that name. `OutfitService.moveOutfits` (`POST /outfit/{target}/move`, `delete_empty_sources: true`) keeps the outfit id, image and pins; a source left empty is deleted by the backend in the same call. `moveOutfitsToNewGroup` creates the group and names it before the move (the move only names a target that has none). A failure before the move deletes the still-empty group (a `SessionChangedException` deletes nothing); once the move is sent, only a definite refusal does (`OutfitService.isRequestRefused`: a 4xx, or a 5xx carrying one of the backend's business `error_code`s — not its catch-all `INTERNAL_SERVER_ERROR`), since after a lost reply or a bare gateway 5xx the outfit may already be in it, and deleting the group would delete it. `garmentLinkChanges` fires after every move attempt, answered or not. When the outcome is unknown, Details refreshes `outfitsProvider` and treats the version as moved if the list shows it in another group; if the list can't tell, it shows `versionMoveOutcomeUnknown`. The reply goes into `outfitsProvider.moveOutfitVersion`; `garmentLinkChanges` makes Daily, pins and garment lists drop the old `group_id`. Details stays on the rest of the group, or reopens on the target when the last version left. `OUTFIT_GROUP_VERSION_LIMIT` shows `outfitVersionLimitReached`.

### Copying a trip outfit into My Outfits {#trip-outfit-copy}

Trip Outfit Details' ⋯ menu offers Save to My Outfits, except for an unedited `saved_outfit` that still has its source and no try-on of the trip's own (`outfitId == null`; it is already there). It opens `OutfitGroupPickerPage` (`purpose: copyTripOutfit`): a tap on a group confirms adding it as a new version, the toolbar's ＋ asks for the new outfit's name, pre-filled with the trip outfit's own name and confirmable unchanged (`showTextInputDialog(requireChange: false)`); an unnamed trip outfit starts blank, never with the local "Outfit N" fallback, which would overwrite the backend's name. The backend names a new group after the trip outfit, so a different name is set with `updateGroup` after the copy; if that fails the copy stays under the backend's name, which the snack bar shows. `OutfitService.copyTripOutfit` (`POST /trip_plans/{trip}/outfits/{id}/copy-to-outfits`, `target_group_id` null = new group) is free and leaves the trip unchanged, so nothing is written to `tripDetailProvider`; the reply's group goes into `outfitsProvider.upsertOutfitGroup`. Like every `outfitsProvider` edit, it never writes over a list that isn't loaded: during a load the edit is replayed onto its reply, and after a failed load it re-fetches instead (one group would otherwise pass for the whole list). It runs inside `runCollectionAction` (the page's one-action lock). One `Idempotency-Key` per trip + trip outfit + target + content (sorted garment ids + `tripOutfitImageMarker`) is kept in `OutfitService` (`tripCopyKey` / `forgetTripCopyKey`, memory only, at most `tripCopyKeyMaxAge` = 30 min, cleared by `clearSignedInSession`) while the outcome is unknown, so it survives leaving and reopening the page. The backend's replay ignores content and returns wherever the old copy is now, hence the content and the age limit; and a new-group name is only set when the reply is that new group (one version, `created_outfit_id`), never on a replay that came back in another group. The request times out at 60s, above the backend's 30s analysis deadline (timeout, transport error, bare 5xx → `tripOutfitCopyOutcomeUnknown` and an `outfitsProvider` refresh), so a retry replays the copy; it is dropped on success or a refusal (`isRequestRefused`: a 4xx or a 5xx with a business `error_code` — never a 2xx, a bare 5xx or the catch-all `INTERNAL_SERVER_ERROR`, which can follow the commit, so those count as unknown). A 404 `TRIP_NOT_FOUND` leaves the page with `tripNoLongerExists`; `TRIP_OUTFIT_NOT_FOUND` drops it from `tripDetailProvider` (`removeTripOutfit`) and leaves with `tripOutfitNoLongerInTrip` at once, re-reading the trip quietly in the background — a failed re-read can't keep the page. `TRIP_OUTFIT_CHANGED_DURING_COPY` (409: the outfit's garments or image changed mid-copy, nothing was created) re-reads the trip quietly and says so; the page stays, and the next tap's key follows the re-read content. Deleted garments are refused locally before sending (and by the backend's `TRIP_OUTFIT_GARMENTS_DELETED`); a stale target (`OUTFIT_GROUP_NOT_FOUND`, `TARGET_GROUP_NOT_GENERAL`) or a full one refreshes `outfitsProvider` and says so.

### Virtual model gate and free generation

Every try-on renders onto the user's base model; the backend refuses one without it (`BASE_MODEL_REQUIRED`, no body-photo fallback since 2026-11-28). So **every action that sends a try-on calls `ensureVirtualModelReady(context, ref)`** (`my_outfit_profile_page.dart`) right before it — Create Outfit's AI-mode Create (`_startTryOn`), Outfit Details' Regenerate / Generate Try-On, Trip Outfit Details' try-on — which offers My Outfit Profile instead and returns false; a new try-on action does the same. Since 2026-12-01 the entry points that only *open* Create Outfit (`openAddOutfit`, Outfits' and Home's Create Outfit, Garment Details' Try It On, Outfit Details' Add Version) don't check it: Manual mode needs no model, so a user without one can still make outfits for free. Home's "My Virtual Model" step means a generated model (`ProfileData.hasBaseModel`), not just the photos. Only the account's first model generation is free (`ProfileData.baseModelFreeAvailable`, since 2026-12-07); after that it costs `costs.base_model` points: `BaseModelGenerationMixin` picks the mode at tap time and always confirms, and sends it explicitly — the backend never turns a free request into a charge (409 `BASE_MODEL_FREE_USED` instead). Triggers take their label from `baseModelGenerateLabel`.

### Points

Every AI call except a Manual outfit's text-only analysis is charged in points before it runs and refunded server-side on failure (`/api/v1/points`; costs come from `GET /points`' `costs` — never hard-code a price). Garment analysis (analyze-instant + re-analyze together) gets the daily free uses in `free_per_day` (3, Plus included) before its cost applies, so its calls go through `PointsService.charged` like the rest. Once today's free uses are spent (`GET /points`' `free_left_today`), `GarmentUploadHelper.confirmGarmentAnalysis` names the cost and balance before analyze-instant and in Re-analyze's confirm (not enough → says so, sends nothing); a 402 offers no Retry. Prices can be changed in the CMS at any time (2026-12-25), so **every dialog that names a price or checks the balance re-reads first** with `PointsNotifier.readFreshPoints()` (cached value only when the re-read fails; `GarmentUploadHelper.readFreshPoints` wraps it) — never the cached `pointsProvider`: trip packing, garment analysis, flat-lay, base model. A price of 0 reads as free (`pointsCostFree` / the `…Free` strings) and needs no balance. A 402's copy names the backend's `params.required` when the response carries it (`sharedErrorCodeMessage(params:)`, also from `MatchLookException` / `ClosetAnalysisException`), since the price may have changed between the dialog and the charge. `pointsProvider` holds the balance shown on Settings and the Points page; it re-reads itself whenever `PointsService.balanceChanges` fires, on app resume (`WardrobeShell`) and just after the next daily grant. **A service method that calls a charged endpoint wraps its request in `PointsService.charged(() => withAuth(...))`** so the balance refreshes on success and failure alike. `charged` logs `points_insufficient` only for a returned `http.Response`; a keyed send (`sendKeyedRequest`) decodes inside, so it calls `Analytics.pointsInsufficient` itself on a 402. A charged request's `Idempotency-Key` kept after an unknown outcome (base model, trip packing / outfits, Closet Match, a whole Match a Look operation with its finished reference) stands for `keptKeyMaxAge` (30 min, `idempotency_key.dart`) from when it was made, and is dropped as soon as a re-read shows that run landed (`forgetPendingBaseModel`, `forgetLandedPackingAnalysis`, `TripDetailNotifier.reloadAfterUnknownGenerate`), so a later tap is a new request, never a replay of an old result. For every keyed charged call, anything but the backend's own answer (`isKeyedAnswer`: an `error_code` or a 4xx) — a bare 5xx, the catch-all `INTERNAL_SERVER_ERROR`, an unreadable 2xx — is an unknown outcome, never "failed": the key stays. Removing Match a Look's reference also drops its kept operation (`MatchLookOperation.forgetKept`). The daily grant needs no call — the backend applies it on the day's first request; `WardrobeShell` shows "today's N points" once per Taipei day (`DailyPointsNotice`). A 402 `INSUFFICIENT_POINTS` goes through `apiErrorMessage`. Trip outfit generation answers 200 instead (`ai_status: insufficient_points`: saved outfits were still added); a kept key answered this way is resent once under a new key in the same session, since nothing was charged and the user may have points by then — never for any other `ai_status`; that answer's saved outfits are added to the resend's counts; a resend the backend refuses returns that answer, while a resend with an unknown outcome or a 409 `TRIP_OUTFIT_GENERATION_IN_PROGRESS` is thrown as such). **A flat-lay is never made without asking**: analyze-instant returns `flat_lay_token` for a worn photo (the backend keeps the photo), and `GarmentUploadHelper.analyzePhoto` asks with `costs.flat_lay` and the balance (not enough → only the original). Create → `GarmentService.generateFlatLay(token)`, which resends the *same* token on a lost reply or 409 `FLAT_LAY_IN_PROGRESS` (the backend charges a token at most once and replays a finished result); Use Original Photo, a failure, or any other path that won't use it → `discardFlatLay(token)`. **Trip packing analysis is paid and on request only** (2026-12-01): nothing runs it automatically, and a `PATCH` that sends `legs` / `days` clears the stored one (so Trip Details sends `legs` only when they changed — a rename keeps it). `TripService.getTripSuggestion` returns null for 404 `PACKING_ANALYSIS_NOT_FOUND`; the suitcase garment picker's tips card then offers it, and `_runAnalysis` asks (AI consent, then `costs.trip_packing` and the balance; not enough → only says so) before the charged `analyzeTrip` POST.

### Outfit temperature (V2.2, frozen 2026-12-12) {#outfit-temperature-v2}

Backend contract: `docs/requirements/outfit_temperature_v2.md` in the backend repo (§10; first on staging revision `vw-backend-staging-00127-5w9`). The feature is frozen: change it only for a bug or a new contract.

**Deployment order: the Production backend with Advice Idempotency (and the rest of V2.2) goes out first, then this Flutter release.** An app sending `Idempotency-Key` to a backend that ignores it would have every resend charged as a new advice.

- **Daily plan** (`dailyOutfitProvider`, state `DailyOutfitPlan` in `lib/data/daily_outfit_plan.dart`: 1–3 options, the evaluated and generated temperatures, `shortage`, `refreshRequired` / `refreshReason` / `refreshContext`).
  - `GET /daily_outfits/{yyyy-MM-dd}`: `data: null` means no plan yet; options with `temperature_fit: outside` are dropped, **except a pinned one**.
  - **Pins** (a day planned with one outfit version, `PUT|DELETE /daily_outfits/{date}/pin`): the pinned option (`is_pinned`) is kept even when `outside`, comes first, and shows Planned plus its temperature warning (`DailyOptionTags`). `pin_status: unavailable` (the pinned version has a deleted or not-owned garment) shows `dailyOutfitPinUnavailableNote` on Home's card. A pin reply's plan is applied at once, unless it is empty or `refresh_required`: then today is revalidated like any other input change.
  - `POST /daily_outfits/generate` sends `allow_partial: true`.
    - A 422 `INSUFFICIENT_OUTFIT_DATA` with `params.reason` / `need` becomes `DailyOutfitShortage` (Home's empty state).
    - One without `params.reason` comes from an older backend. It gets the old primary-only request instead.
  - `refresh_required` re-picks once per `day|refresh_context` (`_refreshAttempts`). The context is opaque and only compared for equality; a missing one means once per day. The GET's options stay on screen, and are kept if the re-pick fails.
  - An empty plan generates once per day and candidate set (`_refused`).
  - Each attempt records a `_GenerateOutcome`:
    - `pending`, `succeeded`;
    - `rejected` (422);
    - `transient` (no connection, `http.ClientException`, timeout, 5xx);
    - `terminal` (anything else).
    - A 401 / 403 is not recorded.
  - What reopens an attempt:
    - `_revalidate` (a garment change, an outfit temperature change, an offset change) clears both guards and re-picks an *improvable* plan (fewer than 3 options or any `near`) once.
    - A weather reading from the network (`WeatherNotifier.freshReadings`) re-reads today at most every 15 min (`weatherRecheckInterval`). It never compares temperatures itself.
- **Manual retry**: Home's pull to refresh (normal mode only; Getting Started has none) calls `refresh(userInitiated: true)`.
  - It shows no `AsyncLoading`: today's options stay on screen, and a failed read keeps them.
  - It clears only `transient` outcomes, then re-reads through the same coalescing loop. Pulls in a row share one pass and send at most one generate.
  - It never clears `rejected` / `succeeded` / `terminal` / `pending` outcomes and never forces a re-pick.
  - Every automatic path stays non-user: resume, day change, Home's timer, `refreshIfNeeded`, weather readings. So a transient failure is retried by a pull, a revalidation or the next day, never by these.
- **Cross-day**: `DailyOutfitNotifier.now` (default `DateTime.now`, device-local date) is the provider's only clock.
  - A pass that crosses midnight isn't written. It queues a pass for the new day, which generates at most once.
  - Both guards are keyed by date, so yesterday's refusal or context never blocks today.
- **Temperature bands**: `OutfitOut.temperature_bands` → `Outfit.temperatureBands`, read by `OutfitTemperatureBand.includes`:
  - a list → those bands;
  - `[]` → no band;
  - `null` / missing → the legacy range-overlap rule;
  - unknown keys → ignored.

  Effects in the app:
  - A manual temperature edit writes the returned bands back (Outfits, Outfit Details, Daily).
  - A temperature offset change refreshes `outfitsProvider`, its group cache and `garmentOutfitsProvider`.
- **Advice** (`GarmentRecommendationService.completeOutfit`, `POST /outfit/advice`, charged).
  - **One key per operation**: Create Outfit keeps an `_AdviceOperation` (key + payload snapshot) per page.
    - The same choices after an unknown outcome or Stop Waiting reuse its key and body.
    - A final error ends the operation, and the next attempt gets a new key. Final errors: 409 `IDEMPOTENCY_KEY_REUSED`, 500 `OUTFIT_ADVICE_FAILED`, 504 `OUTFIT_ADVICE_EXPIRED` (refunded server-side), 402, other 4xx.
    - Two pages are two operations, charged separately.
  - **409 `OUTFIT_ADVICE_IN_PROGRESS`** resends the same key and body.
    - Pauses before each resend: 2, 2, 4, 6, 8, then 10 s, each made up to 20% longer at random.
    - The deadline is 200 s from the first request, counting the requests' own time. A pause or request timeout is cut to what's left, and nothing is sent at or after the deadline. That is at most 23 requests.
    - A 200 returns at once.
  - **Lost replies**: one (timeout, dropped connection, 502/503/504) is resent only after a 409 `IN_PROGRESS` has shown that the backend honours keys. Otherwise the outcome is `OutfitAdviceOutcomeUnknown`, never a resend, since an older backend would charge again.
  - **Stop Waiting** (`showStopWaitingDialog`, which closes itself if the result lands) or leaving the page stops any further request.
  - **Points**: the whole loop is one `PointsService.charged`.
  - **Tests**: `now` / `sleep` / `random` are `@visibleForTesting`, so tests run on a fake clock.

### Wardrobe Insights {#wardrobe-insights}

Backend contract: `docs/requirements/wardrobe_insights.md` in the backend repo. The assistant's Insights section (`AssistantPage`) pushes `WardrobeInsightsPage`; My Closet has no entry since 2026-12-22. The page is read-only `GET /garments/insights`: free, no AI, no consent. It shows Wardrobe Overview, Color Palette and Unstyled Garments (`GET /garments/insights/unstyled`, titled Not Yet Styled). Opportunities (B4) isn't built yet; don't add a placeholder for it.

- **No socks or accessories.** The backend leaves Socks and Accessory out of every count (Overview, Color Palette, Not Yet Styled; `rules_version` 2), and neither section offers their chips (`paletteCategories`). Both sections show only the categories that hold a garment (`categoriesIn`, from `by_category`); a picked category that empties is dropped for All and stays dropped if it fills again.
- **Not a lazy list.** The page body is a `SingleChildScrollView` + `Column`, not a `ListView`: a card scrolled off a lazy list is disposed, dropping the palette's category and the auto-disposed Unstyled pages already read.
- **No shared UI state with My Closet.** The page shares data with it, never its category, filter, sort, search or scroll. It never pops a result back, and the palette's category (All + My Closet's order) is local to its card.
- **Freshness.** `wardrobeInsightsProvider` (auto-disposed, so alive only with the page) re-reads in the background on three events:
  - `GarmentService.garmentAdditions`: a new garment, fired by `completeUpload`. It is separate from `garmentChanges` so that stream's outfit and pin consumers don't re-read for something no outfit holds.
  - `garmentChanges`.
  - `OutfitService.garmentLinkChanges`.

  A re-render in place (`outfitImageChanges`) isn't counted.
- **Reloads.**
  - One reload runs at a time and a burst queues one more, so an older reply can't land last.
  - A reload keeps the counts on screen. A failure keeps them too and marks them stale; `didPopNext` re-reads stale counts.
  - Only `AuthExpiredException` becomes an error state.
  - The page renders nothing of a loading state, because after a sign-in's invalidate it can still carry the previous account's value.
- **Percentages.** `_formatPercent` never shows 0% for a share above 0 (`<1%`) nor 100% for one below 1 (99%), so a share can't contradict the counts beside it. Colour rows use `wholePercentages` (they add up to 100).
- **Colours.** The palette lists the backend's `color` keys (flattened out of `families`, which the UI doesn't show) through `GarmentColorX.fromColorKey`. An unknown or new key is shown as Unidentified. The page shows no neutral share (removed 2026-12-15: a bare percentage said nothing the user could act on); `ColorDistribution.neutralCount` / `neutralRate` still parse the backend's `neutral_count` for when Opportunities (B4) needs it.
- **Multicolor.** `GarmentColor.multicolor` (stored label `Multicolor`) is a pickable colour. It is last in the enum, so `tryParse` reads "Black & White" as before. Its swatches paint `GarmentColor.gradient`: Garment Details, and the filter chips via `FilterGroup.swatchGradientOf`.
- **Unstyled Garments.**
  - `unstyledGarmentsProvider` is an auto-disposed family keyed by category (null = All). Each category is its own list, so a switch can't show another category's items or total. A category left behind is dropped and starts again at page 1. It never uses `garmentsProvider`'s data.
  - **Pages.** Pages hold 20 items, ordered `created_at ASC, id ASC`, and are filtered by the backend. The carousel asks for the next page 5 cards before the end, only while `hasMore`, and one at a time. Ids are de-duplicated on append. A failed page stays on the list (`loadMoreError`) and is retried only by its tile.
  - **Reloads.** It listens to the same three events as `wardrobeInsightsProvider`, plus `GarmentService.garmentImageChanges` (a flat-lay replacing a saved garment's image, fired by Garment Details; not `garmentChanges`, since no outfit data depends on an image), and coalesces them the same way. A reload re-reads everything loaded as page 1 with `size = pages × 20` (at most 100, the backend's limit, so past 5 pages it keeps the first 100). That is one request with consistent offsets. A reload bumps `_epoch`, which drops any next page in flight. Pull to refresh awaits both providers; it, `didPopNext` and a "no longer available" re-read only reach a list that is alive (`ref.exists`), never create one.
  - **Scroll position.** `UnstyledCarousel` is keyed by category, so a switch starts at the first card. A reload keeps the first card on screen in place by garment id, or the next one still there. Appending a page doesn't move anything.
  - **Items.** `UnstyledGarment` is a card summary, not a `Garment`. A tap opens Garment Details with the loaded closet's copy when `garmentsProvider` exists, otherwise `getGarment(id)`. A 404 shows "no longer available" and re-reads the list. A re-entry flag ignores double taps.
  - **Cards.** A card's name has one line, or two from `GarmentListCard.twoLineNameScale` (the threshold `OutfitGarmentRow` uses), then an ellipsis. Its slot is always as tall as that many lines, so every card in the carousel has the same height and the colour rows line up. The card's width doesn't depend on the text scale. When the backend couldn't sign an image, `image_url` is null and the card shows `AppImage`'s placeholder, with no request.
  - **Empty states.** An empty list tells "No items in this category" (Insights' `colorsIn(category).garmentCount == 0`; Color Palette uses the same sentence) apart from "All items are styled". Both are fixed sentences, never built from the category name.
  - **Malformed rows.** Only a row without a usable `id` is dropped; an unknown category or colour, a missing name and a null image are kept. Dropped rows are counted (`UnstyledGarmentPage.skipped`) and reported with `GlobalErrorHandler.recordNonFatal`, with counts only and no row fields. Only a non-number `id` drops a row: a wrongly typed colour, family or count reads as unknown / 0, so one odd value never fails the response. Paging counts pages, never `items.length`, so a dropped row can't end it: with no readable item yet but more pages, the carousel still shows its tail tile, which reads on. When every row was unreadable (`total > 0`, nothing more to read) it shows the load failure with Retry, never "All items are styled".
  - **Copy.** It never says "never worn": the list is about outfits, not wear.
- **Riverpod invalidate risk.** After `invalidate`, an `AsyncNotifier` is loading but still carries its previous value, which after a sign-in is the previous account's. Both Insights providers therefore render nothing of a loading state (`isLoading ? null : value`). Reuse this pattern for any new signed-in provider; it is not enforced globally.
- **Known limitation (future, separate).** AI colour text such as "Black & White" still pre-fills Black through `tryParse`, not Multicolor.
- **`Garment.colorKey` / `colorFamily`.** These are the backend's derived fields, null from an older backend and dropped by a local colour edit (`copyWith` with a different colour, or `clearColor`; passing the same colour back keeps them). Nothing outside Insights reads them yet: Closet's filter and Garment Details still match `color` / `tryParse`.

### Garment image upload

Three-step flow — `initUpload()` → PUT to signed GCS URL → `completeUpload()`, run as one session-bound call by `GarmentService.uploadNewGarment` (Garment Details' add mode calls it; see [Session-bound async flows](#session-bound-flows)). `analyzeGarment()` is a separate multipart POST called during the add-garment flow to pre-fill metadata (category, color, style, versatility score). Its `analysis_token` (null when the upload was already a cut-out) travels with the add flow (`ImageEditResult` → `GarmentDetailsPage.analysisToken`) and goes out with `complete`, so the backend keeps that original photo on the garment (backend-only, never in a response); a re-analysis in add mode never replaces it, and a missing or expired token only means the original isn't kept. Garment Details' View Original Photo (shown only when `Garment.hasOriginalPhoto`) reads it through `GarmentService.getOriginalPhoto` (signed URL cached in memory until `expires_at`, plus the backend's `cache_key`) into `OriginalPhotoCache` — its own disk cache, emptied by `clearSignedInSession` because originals are often photos of the user; never show an original through the shared image cache.

Closet Match (`GarmentService.closetAnalysis`, cached per garment without TTL) gets its outfit idea titles in the account's backend locale, so Garment Details calls `ensureBackendLocale` first and the cache records that `locale`; `cachedClosetAnalysis(locale:)` drops the titles of an entry from another locale (or one without it), and the sheet then numbers the ideas (`outfitIdeaNumber`) in the app's language.

### Auth expiry

See [Error handling (UI)](#error-handling-ui) below for the full request-to-recovery flow and the current/target distinction for how pages should catch it.

## Naming conventions

- **Files**: `snake_case.dart`, matching the primary class inside (`garment_service.dart` → `GarmentService`).
- **Service classes**: `XxxService`. Define `static final String _baseUrl = '${AppConfig.fullApiUrl}/segment';` at the top and build every endpoint URL off it — never inline a URL string in a method body.
- **Provider classes**: `XxxNotifier` + `xxxProvider` (the `AsyncNotifierProvider` instance).
- **Data model classes**: bare noun (`Garment`, `Outfit`), no suffix.
- **Page classes**: `XxxPage`, State class `_XxxPageState`.
- **Private State fields**: always `_`-prefixed, no exceptions (`_uploading`, `_errorMessage` — not `uploading`, `errorMessage`).
- **Build-helper methods**: `_buildXxx()`, ordered in the file as field declarations → `initState` → `build` → helpers (top to bottom, roughly matching call order from `build`).
- **Dialogs**: `_showXxxDialog()` — a rename action is `_showRenameDialog`, not `_showEditNameDialog`; name dialog methods after the user-facing verb (matches the l10n string), not "edit"-as-generic-verb.
- **Provider mutation methods**: verb + noun, never a bare verb — `addGarment`/`updateGarment`/`removeGarment`, not `add`/`update`/`remove`. This matters because these are called from other files, several layers away from the provider's own import; the noun disambiguates at the call site. (Every provider follows this now — `trips_provider.dart` and `outfits_provider.dart` were migrated to `addTrip`/`removeTrip`/`addOutfit`/… in the page-layer consistency slice.)
- **Debug logging**: see [Logging](#logging) below.
- **Categorical API values**: any fixed vocabulary of string values coming from the API (e.g. an outfit group's `type`) gets a Dart enum with `apiValue`/`fromApiValue(String)`, matching `GarmentCategory`/`StyleType`/`TripActivity`/`MatchALookRole`/`OutfitGroupType`. Never compare a raw string literal against an API field.
- **Cache keys / repeated literal strings**: if the same string template is built in more than one place (e.g. an outfit's image cache key), extract one small helper/constant next to the model it belongs to — don't let each call site re-derive it.

## Service layer rules

- **Singleton policy**: plain class by default. Only use `factory` + `_internal()` when the service holds real shared mutable state (an in-memory cache, a live connection) — not for DI convenience, not "for consistency." `GarmentService` and `OutfitService` are the only services that qualify — the latter's `_groupCache` caches `getOutfitGroup(groupId)` per group, invalidated by every one of its own mutation methods (`generate`/`regenerate`/`update`/`delete`, on either an outfit or its group, and `moveOutfits`, which drops the source and target even after a lost reply).
- **HTTP errors**: for ordinary `BaseService` calls, route non-2xx responses through `BaseService.decodeMap`; it throws `ApiException` with `statusCode` plus parsed `errorCode`/`message` when the backend envelope is valid, and safely falls back when the body is malformed. Never interpolate `res.body`, `response.body`, or a backend `message` into a user-visible exception/string. Error logging must follow [Logging](#logging): log sanitized status/code/context, not an unfiltered response body that may contain signed URLs, identifiers, or personal data. A feature with an established specialized typed decoder (`ClosetAnalysisException`, `MatchLookException`) may keep that path rather than being forced through `decodeMap`. If a status code needs special handling (e.g. treat 404 as success for an idempotent delete), check `res.statusCode` *before* calling `decodeMap`, don't catch and reformat its exception. Idempotent `DELETE`s go through `BaseService.deleteIdempotent` (404/2xx = success, everything else routed through `decodeMap` or a passed-in `errorDecode`) rather than each service re-rolling the branch. When the backend answers a missing resource with its own `error_code` (e.g. `TRIP_NOT_FOUND` — check the backend route), pass it as `goneErrorCode`: then only a 404 carrying that code counts as "already gone", and any other 404 (a missing route, another resource's not-found) fails through `errorDecode` like any error. Use it for every new idempotent DELETE whose endpoint has such a code, so a misrouted request can't pass as a successful delete; omit it only where a bare 404 itself means "already gone" (`TripService.deleteTrip` uses it; the older garment / profile-reference / match-look deletes still accept any 404). 401 is never affected — `throwIfAuthExpired` runs first.
- **JSON numeric parsing**: always `(json['x'] as num?)?.toDouble()` / `.toInt()` — never a raw `as int?`/`as double?` cast on a field that comes from an external API. APIs can serialize the same field as an int or a float depending on the value; a raw cast crashes the first time it doesn't match.
- **Signed URLs**: use `lib/core/utils/signed_url.dart`'s expiry helper rather than re-deriving "is this URL stale" inline at each call site.

## Provider layer rules

- `ref.watch` in `build`, `ref.read` in callbacks — no exceptions.
- `refresh()` follows the standard `AsyncNotifier` shape: `state = const AsyncLoading(); state = await AsyncValue.guard(...)`. This is idiomatic Riverpod and is expected to look the same in every provider — don't extract a shared base class for it.
- Mutation methods use the verb+noun naming from [Naming conventions](#naming-conventions) above.

### Async provider retry policy {#async-provider-retry-policy}

Network-backed `AsyncNotifierProvider` and `FutureProvider` declarations use the shared `appRetryPolicy` from `lib/core/providers/retry_policy.dart`. Do not rely on Riverpod's default retry policy for app HTTP work.

- **Exception — `styleTasteProfileProvider`** declares no retry: its GET can run a paid AI analysis on the backend, and a retry after a timeout or 5xx would start another while the first may still be running. Its timeout is 60s for the same reason, and Outfit Insights doesn't invalidate it while a fetch is still in flight.
- The policy is a **whitelist**: retry only errors known to be transient — `TimeoutException`, `SocketException`, `http.ClientException`, and `ApiException` with `statusCode >= 500`.
- Retry at most 3 times, using the project's short backoff schedule (currently 300ms → 800ms → 1800ms; ~2.9s total pure backoff). Do not silently widen this to Riverpod's default 10 retries.
- Never retry `AuthExpiredException`, `ApiException` 4xx, known business exceptions such as `ClosetAnalysisException` / `MatchLookException`, deterministic permission/service-disabled errors, unknown ordinary `Exception`s, or Dart `Error`s. Unknown errors fail closed (no retry).
- `AuthExpiredException` already means the normal token-refresh-and-one-request-retry recovery path failed. Provider retry must not delay `AuthExpiredHandler`.
- The provider `retry:` hook governs failures from provider evaluation/recomputation. An explicit provider `refresh()` that catches into `AsyncValue.guard(...)` owns its own resulting `AsyncValue`; do not assume the declaration-level retry hook will retry that method's caught error.
- Do **not** assume `ref.read(provider.future)` by itself is sufficient to drive scheduled retries. If a flow depends on provider retry, keep a real active `watch`/`listen` for the lifetime in which retries are expected. Do not add a fake production listener merely to keep retry alive.
- If a workflow is purely imperative/one-shot and has no reactive consumer, prefer calling the service/repository directly instead of creating a provider solely to await `.future`.
- Retry-related provider tests must keep the provider actively listened to for the duration of the retry assertion; otherwise a `.future`-only test can stall for scheduler/lifecycle reasons rather than policy logic.

When a page renders a provider with `.when(...)`, make sure unrecoverable auth expiry has a real listener/handler path. `ErrorStateWidget` intentionally renders nothing for `AuthExpiredException` because recovery UI belongs to `AuthExpiredHandler`; a page must not rely on the error widget itself to handle session expiry.

## Data models

- `fromJson` parses every numeric field defensively (see [Service layer rules](#service-layer-rules)); prefer a small local parsing closure or inline cast, whichever the file already uses — don't introduce a third idiom into a file that has one.
- Add `copyWith` with `clearX` bool flags for nullable fields **only when the app actually mutates that model's fields in place** (matches `Garment`). A model that's only ever read, never locally patched, doesn't need one — don't add `copyWith` speculatively.

## UI / page rules

### Comments on layout/spacing/alignment changes

When a change only adjusts layout, spacing, alignment, or which layout widget is used (e.g. swapping a `Row` for a `Stack`, adding a `Positioned`, tweaking padding/alignment to fix spacing), don't add a comment narrating the technique or why it was chosen. The widget tree itself already shows what was done; explaining "a Row would grow taller than X, so use a Stack instead" or similar is noise, not a non-obvious WHY. Keep comments in this area only for a genuinely non-obvious *constraint* that isn't visible from the code — e.g. a fixed number that must match another screen (see "Section headers and field labels" below) — never for describing the layout mechanism itself.

### Widget reuse and extraction

The default design goal is **one canonical Widget per recurring UI concept**. Pages compose those Widgets; they do not create local look-alikes. Reuse is preferred over copying, renaming, or creating a second Widget with slightly different padding, colors, labels, or callbacks.

Throughout this section "**Widget**" is shorthand for any reusable UI unit: a `StatelessWidget` / `StatefulWidget` class, *and* a shared `showXxxDialog()` / `showXxxSheet()` function of the kind already in `common/overlays/` (`showTextInputDialog`, `showPickerSheet`, `showFeedbackOverlay`). The reuse search, canonical-location, duplicate-use, and test rules below apply to both forms — a rename dialog copied into a fourth page is exactly the kind of duplication this section forbids, whether it is a class or a function.

#### Required reuse search before creating UI

Before adding a new Widget class, a new `showXxxDialog()` / `showXxxSheet()` helper, or a non-trivial `_buildXxx()` block:

1. Search `lib/features/widgets/`, `lib/features/pages/`, and call sites for the intended product concept, visible label, layout shape, and likely class names.
2. Inspect existing candidates' constructors and behaviour; filename or class-name differences are not proof that a new Widget is needed.
3. Check `common/` and the relevant domain folder (`garment/`, `outfit/`, `trip/`, etc.).
4. State in the change plan which existing Widget will be reused or why none is compatible.
5. If a compatible Widget exists, reuse it. Do not copy its implementation into the page.

A new Widget is allowed only when the existing candidates cannot represent the required product or behavioural contract without becoming misleading or overly configurable.

#### Canonical Widget rule

When multiple pages show the same product concept — for example the same garment card, outfit grid, section header, empty state, selection row, image frame, action area, or loading treatment — they must use the same canonical Widget.

- Cosmetic differences should normally be expressed through existing theme tokens, a small named variant enum, a slot such as `leading`/`trailing`, or one clearly-scoped optional parameter.
- Prefer a semantic variant enum over clusters of booleans such as `dense`, `smallImage`, `hideSubtitle`, and `flat`. The existing example is `ActionButtonVariant` (`common/buttons/action_button.dart`): `primary` (the screen's main action — always what `BottomActionButton` shows), `secondary`, the button's secondary form for a full-width in-page action that must not compete with a primary one on the same screen (no screen uses it yet; section-sized actions are `PillButton`), and `destructive`, the main action of a delete / can't-be-undone confirmation (`AppDialog(destructive: true)`). Name variants for their role, not their look. (Widget-child slots are fine too — e.g. `AppCardShell`'s `trailing`. `ActionButton` / `BottomActionButton` deliberately have no icon slot: they are text-only.)
- Add a variant only when at least one real call site needs it. Do not add speculative variants.
- A visual fix to the canonical Widget should reach every caller that shares the same contract.
- If two existing Widgets are substantially identical, prefer consolidating callers onto the better-named/better-tested one and removing the duplicate in a dedicated, reviewable change.

Do not merge Widgets merely because they look similar. Separate implementations are justified when selection rules, refresh behaviour, navigation, state ownership, accessibility semantics, or product meaning genuinely differ. Record a short reason in code or the migration debt register when the distinction is not obvious.

#### Placement

- Put genuinely domain-independent components in `lib/features/widgets/common/` (`buttons/`, `cards/`, `fields/`, `images/`, `overlays/`).
- Put reusable domain components in `lib/features/widgets/<domain>/`, such as `garment/`, `outfit/`, or `trip/`.
- Keep a single-page component as a private Widget class in the page file when it has a clear independent responsibility but no reuse case yet.
- Do not move a page-specific component into `common/` merely because it has more than one visual element.
- Do not create parallel `common`, `shared`, `base`, and `generic` versions of the same concept. One canonical location wins.

#### Keep a private `_buildXxx()` helper when

A private helper is appropriate when the block is page-specific, short, visually simple, has no independent interaction/loading/error state, and mainly makes `build()` easier to scan. A private helper is not debt merely because it returns a Widget.

Do not use a large `_buildXxx()` helper to hide a reusable card, list item, selector, grid, action area, or stateful section that appears elsewhere. Those belong in a Widget.

#### Use a private page-local Widget when

Extract a block into a private Widget class in the same page file when it has a clear visual responsibility, meaningful conditional layout or local UI state, can rebuild independently, or would benefit from focused testing — even if only one page uses it today. Keep screen-level provider/service orchestration and navigation in the Page.

Do not move business logic into a presentational Widget merely to shorten a Page. A presentational Widget may render data, own purely local UI state (focus, expansion, animation, temporary selection), and emit user intent through named callbacks; it should not call REST services directly, know auth/token-refresh details, or mutate unrelated providers.

#### Duplicate-use threshold

- **First use:** a page-local helper or private Widget is acceptable.
- **Second substantially-identical use:** the trigger is *adding* the second copy. If this change is what introduces it, reuse or extract a shared canonical Widget in the same change instead — “faster for now” is not sufficient, and keeping two copies requires a concrete documented product/behaviour difference. If the second copy *already exists* and you are only editing near it for an unrelated reason, you are not required to extract it in that change — that is [migration debt](#migration-debt-register-flutter) (item 4), revisited on its own trigger — but you must not let your change add a third.
- **Third substantially-identical use:** duplicate implementations are forbidden. Consolidate them before adding the third caller unless the documented contracts genuinely differ.

Similar names are not enough to establish duplication, and different names do not prove uniqueness. Compare structure, product meaning, interaction, data source, loading/error states, refresh behaviour, accessibility, and future change ownership.

#### Avoid parameter explosion and false reuse

Do not create a “universal” Widget whose constructor mirrors most of the parent State. Warning signs include many unrelated primitive parameters, several independent mode booleans, numerous implementation-detail callbacks, or controllers passed only to move code out of the Page.

When extraction causes parameter explosion, prefer in this order:

1. Reuse an existing cohesive domain model.
2. Pass a small immutable view-data object when presentation data genuinely differs from the domain model and has multiple meaningful fields.
3. Use a small semantic variant or slot.
4. Keep the component page-local if its contract is genuinely page-specific.
5. Move orchestration into a provider/controller if the real problem is state ownership, not rendering.

Do not create a one-use view-data class or abstraction solely to make a constructor appear shorter.

#### Page complexity review

Line count alone does not make a Page a god object. Review a Page when it coordinates unrelated business flows, owns several independent mutation/loading flags, contains multiple large interactive sections, hides substantial conditional behaviour in `_buildXxx()` methods, or requires reading most of the file to understand one section.

When a Page needs decomposition:

1. Inventory existing shared Widgets first.
2. Reuse them before extracting anything new.
3. Extract independent leaf UI sections one at a time.
4. Keep screen-level orchestration in the Page.
5. Move business/state logic to the appropriate provider/service rather than into a visual Widget.
6. Keep each extraction independently testable and reviewable; do not rewrite the whole Page merely to reduce line count.

#### Naming

- Reusable classes use a product-facing noun: `GarmentCard`, `TripOutfitTile`, `OutfitGrid`.
- A shared dialog or sheet exposed as a function is named for the user-facing verb, matching the `_showXxxDialog()` convention in [Naming conventions](#naming-conventions): `showTextInputDialog`, `showPickerSheet` — not `textInputWidget` or `renameDialogHelper`.
- Private page-local classes use an underscore: `_TripSummaryCard`, `_PreferenceSection`.
- `_buildXxx()` names describe the rendered responsibility: `_buildPackingSummary()`, not `_buildSection2()`.
- Avoid vague or parallel names such as `CommonCard`, `CustomWidget`, `ReusableContainer`, `NewGarmentCard`, or `GarmentCardV2`. Extend or replace the canonical Widget instead.

#### Tests and visual verification

Add or update a Widget test when a shared/extracted Widget has conditional states, interaction, selection behaviour, loading/empty/error presentation, callbacks whose arguments matter, or layout shared by multiple screens.

After creating, consolidating, or changing a shared Widget:

1. List every caller found by repository-wide search.
2. Run the focused Widget/page tests and the full test suite.
3. Run `flutter analyze` and `git diff --check`.
4. Manually verify every affected screen that lacks render coverage, including spacing, scrolling, navigation, loading overlays, empty/error states, accessibility labels, and bottom actions.
5. Confirm that the change did not create a second near-duplicate Widget elsewhere.

### Loading/empty/error state

- **Wardrobe-tab pages** (`WardrobeHomePage`, `ClosetPage`, `OutfitsPage`, `TripsPage`): route a tab-scoped fetch's loading state through `WardrobeShellScope.of(context).setLoading(...)` — the shell paints one overlay above the nav bar. A cross-tab shared action helper that doesn't know which tab it's running under (e.g. `trips_page.dart`'s `handleCreateTrip`/`handleDeleteTrip`, called from both Home and Trips, or `wardrobe_shell.dart`'s `openAddOutfit`) may use a modal overlay route instead (`ModalLoadingOverlay`, below), since `setLoading` is keyed per-`WardrobeTab`. Outside of that carve-out, don't build a page-local loading overlay on a wardrobe tab.
- **Modal loading over an `await` that can change the route** (`ModalLoadingOverlay`, `common/overlays/loading_overlay.dart` — `openAddOutfit`, `handleCreateTrip`, `GarmentUploadHelper.analyzePhoto`): `ModalLoadingOverlay.show(context, label: …)` pushes the overlay as its own route on the root navigator and returns the controller that alone closes it. Close it with `loading.close()` on every exit path (success, `AuthExpiredException` *before* calling the handler, `SessionChangedException`, generic `catch`) — never with `Navigator.pop`: after the `await`, whatever is on top may be Session Expired, the login page, or a dialog pushed over the overlay. `close()` pops the route only while it is on top, otherwise removes that route by identity from under whatever covers it, and does nothing once it is gone (a system back, or a sign-out that replaced the stack). The barrier never dismisses it. Without `onAction` it shows no button, and a system back closes it — the flow keeps running and its later `close()` does nothing (`openAddOutfit`, `handleCreateTrip`). With `actionLabel` + `onAction` it shows that action under the spinner, and a system back runs `onAction` instead of popping; `onAction` must `close()` it itself (`GarmentUploadHelper.analyzePhoto`). So "no cancel button" does not mean "back can't close it": `ModalLoadingOverlay` has no mode that blocks back without showing an action. Keep whichever behaviour the flow already has. New code uses `ModalLoadingOverlay`. The one exception is `handleDeleteTrip` (`trips_page.dart`). Its existing UX shows no cancel button and a system back doesn't close the overlay (`PopScope(canPop: false)`), which `ModalLoadingOverlay` can't express. So it pushes its own `DialogRoute` on the root navigator and closes that route by identity, the same way `close()` does: `pop` while it is on top, `removeRoute` from under whatever covers it, nothing once it is gone. It never closes another dialog or page.
- **Pushed pages**: `Stack` with `Positioned.fill(child: LoadingOverlay(...))`, conditionally shown.
- **Brief in-place fetches**: `AppSpinner`.
- **Empty lists**: `EmptyStatePlaceholder` — never hand-roll an empty-state `Text`.
- **A full "start doing the thing" empty state** (icon + bold title + subtitle + a `PillButton` call-to-action, centered across the whole tab body): still `EmptyStatePlaceholder`, with `fillAvailableSpace: true` (Closet/Outfits/Trips/Trip Suitcase's own empty states all use this — don't hand-roll a `Center`/`SingleChildScrollView` wrapper at the call site, the widget does it internally). Pass `bottomInset: AppDimens.navBarClearance` only on a wardrobe tab — its `WardrobeNavBar` is a floating overlay `WardrobeShell` paints on top, not a `Scaffold.bottomNavigationBar`, so the tab's own body isn't actually shortened for it, and without `bottomInset` the centered content reads as sitting below true-center. A pushed page (no floating nav bar) leaves it at the default `0`. Pass `pinnedTop` when a sibling above the centered content can change height on its own (e.g. Trip Suitcase's collapsible packing-advice card) — it sits in its own layer so that resizing never shifts the centered content, which a plain scrolling layout can't guarantee.
- **Provider `.when()` error branches**: `ErrorStateWidget`.
- **Short bottom messages** ("Added to this trip", the try-ons left after a render): `showAppSnackBar` / `showAppSnackBarOn` (`common/overlays/app_snack_bar.dart`) — a dark full-width bar with centred text at the very bottom of the screen, *over* `BottomActionButton`, 4s or until tapped. Never `ScaffoldMessenger.showSnackBar` directly: Scaffold always lays a SnackBar out above its `bottomNavigationBar`, which is the placement this replaced. When the message comes after an `await` that may change the route, take `Overlay.of(context, rootOverlay: true)` first and use `showAppSnackBarOn`.

### Guarding costly / mutating actions against double-invocation {#double-invocation-guard}

A handler that starts an AI render, creates/copies a record, or makes any other backend call that is expensive or wrong to run twice must hold a **synchronous re-entrancy guard**: a `bool` field set as the handler's first statement — *before any `await`* — and cleared in a `finally`.

```dart
Future<void> _doCostlyThing() async {
  if (_thingInFlight) return;
  setState(() => _thingInFlight = true);
  try {
    // ... awaits, dialogs, the actual call ...
  } finally {
    if (mounted) setState(() => _thingInFlight = false);
  }
}
```

This is a plain local flag, not a job/queue — it does not reintroduce the polling this codebase deliberately removed (see [Virtual try-on](#virtual-try-on)).

Hiding or disabling the trigger button is **not** a substitute:

- A flag the operation only raises *after* its first `await` — a pre-flight suitcase fetch, a `SharedPreferences` read, a confirm dialog, or a loading flag set inside a helper (e.g. `performTryOn` raising `isOutfitLoading`) — leaves the button live during that first `await`, so a double-tap lands two calls before the flag is ever set.
- A full-screen `LoadingOverlay` only absorbs taps from the frame *after* `setState`, and `BottomActionButton`'s `AnimatedSwitcher` keeps the outgoing button hit-testable for ~200ms after it is told to hide.

When the action has a pre-flight phase, keep the **guard flag distinct from the visual "generating" flag** — drive the overlay off the latter so it doesn't show over the confirm dialog — and wire the guard flag into the trigger's own disabled/hidden condition so the button also *looks* unavailable during the pre-flight phase.

**Current state.** `_setCover` (`outfit_details_page.dart`), `runCollectionAction` (`TripCollectionActions`, `widgets/trip/trip_collection_actions.dart` — Trip Details and Trip Outfit Details) and `_reanalyzeGarment` (`garment_details_page.dart`, a guard kept distinct from its visual flag) raise their flag synchronously and are the pattern to copy. `_startTryOn` / `_completeWithAi` (`create_outfit_page.dart`) and `_generatePlan` (`trip_suitcase_page.dart`) were brought in line with it. `_regenerateImage` (`outfit_details_page.dart`) has two separate guards:

- **`_isRegenerateFlowActive`** is the outer flow guard. `_regenerateImage` raises it synchronously, before its first `await`, then runs `_confirmAndRegenerate()` and clears the flag in a `finally`. It covers the whole flow: the confirm dialog (or `showRetryWhileUnknownDialog`), the AI-consent check and the render. So a tap while any of them is pending opens no second confirm, including a tap during the consent check after the user has already confirmed.
- **`_isRegenerating`** is the inner render guard and visual flag, unchanged. It is still set only after the confirm and consent `await`s, just before the request. `_confirmAndRegenerate` re-checks it after consent, and it drives the render overlay, the hidden actions and the Stop Waiting back handling.

The outer guard is a plain field. It isn't wired into the regenerate badge's visibility, which would change the UI: the confirm dialog covers the badge, and a tap during the brief consent check is simply ignored. Neither guard changes the regenerate's key handling (a retry while the outcome is unknown reuses its `Idempotency-Key`), its silent `SessionChangedException` clause, or its points behaviour.

### Error handling (UI) {#error-handling-ui}

**Actual request-to-recovery flow.** A `BaseService`-mixed-in call that gets HTTP 401 does not throw immediately:

```
HTTP 401
  → BaseService.withAuth: silent token refresh + retry the original request once
  → refresh/retry unrecoverable (no stored refresh token; the refresh call times out, fails in transport, answers non-200 or a 200 without a complete token pair; or the retry 401s again)
  → AuthExpiredException thrown
  → either caught by an imperative page flow, or surfaced in provider AsyncValue.error
  → AuthExpiredHandler.handle(context) from the page catch/listener
  → static _isHandling flag dedupes concurrent triggers (e.g. several tabs' listeners firing at once)
```

**Session isolation.** `withAuth` binds each request to `AuthStorage.sessionEpoch` when it starts; the epoch changes at every sign-in (`AuthStorage.startSession`, the only way to store a new session's tokens) and sign-out (`AuthStorage.clear`), never on a token refresh. Once a request's session has ended it throws `SessionChangedException` — no refresh with the next account's refresh token, no retry under its access token, no timeout resend, and a late reply (200 included) is not handed back. A refresh that lands after its session ended writes nothing (`AuthStorage.saveRefreshedTokens` checks the epoch inside the serialized token-write queue, so access and refresh tokens are always replaced as a pair), and the single-flight refresh is shared only within one epoch. `SessionChangedException` is deliberately not an `AuthExpiredException`: the current session is fine and must not be signed out over it.

So "`AuthExpiredException` on 401" really means *unrecoverable* 401 — most transient 401s never reach a page's `catch` at all because `withAuth` already recovered from them. A timeout or transport error on an *ordinary* API request (not the refresh call) propagates as itself (`TimeoutException` / `ClientException`), so a page's generic `catch` handles it as "network/server unavailable".

**A sent refresh token is never sent again.** Refresh tokens rotate (single use), and the backend treats a reused one as theft and revokes every session of that user. So once `/auth/refresh` has been sent, any outcome other than a 200 carrying a complete token pair that is then stored — a timeout, a transport error, a non-200 (5xx included: the backend may have rotated before failing), an unparseable or incomplete body — ends the current session: `AuthStorage.distrustSession(epoch)` synchronously stops that epoch's tokens from being read or refreshed again, and the call throws `AuthExpiredException`. If the epoch has already changed it throws `SessionChangedException` instead and leaves the new session alone. Never retry, resend or "recover" a refresh whose outcome is unknown, and don't wrap the refresh call in a retry — a lost reply costs the user a sign-in, a resend can cost every device's session. `AuthStorage.refreshTokenForRotation` persists an untrusted-tokens marker before the token is handed out (and refuses to hand it out when that fails, leaving the session usable), cleared only once the new pair is stored, so a restart mid-refresh doesn't resend it either. A successful refresh is unchanged: single-flight per epoch, rotated pair stored through the token-write queue, original request retried once.

**Target pattern — required for new code and any method being substantively touched:**

```dart
try {
  ...
} on AuthExpiredException {
  // roll back / close this flow's own loading first
  if (!mounted) return;
  await AuthExpiredHandler.handle(context);
  return;
} on SessionChangedException {
  // only this flow's own cleanup: roll back, close its loading — no UI
} catch (e) {
  debugLog('...: $e');
  // user-facing fallback (SnackBar / inline error state)
} finally {
  // reset in-flight flags
}
```

The three outcomes are different contracts:

- **`AuthExpiredException`** — the session signed in *now* can't be recovered (see the flow above). The page hands it to `AuthExpiredHandler`, which signs out and shows Session Expired once (its static guard dedupes concurrent reports).
- **`SessionChangedException`** — the session this operation belonged to has already ended (signed out, expired and cleared, or another account signed in). Whatever ended it owns the UI: the old operation shows **no** error, dialog or snackbar, and must **not** call `AuthExpiredHandler` — the current session (or the login page) is fine, and a second handler run could sign the next account out. It must not fall into the generic `catch` either, which would show "failed" copy over the login page or the next account's screen. The clause is still the entry point's job: each flow keeps its own cleanup there — roll back an optimistic change, close its `ModalLoadingOverlay` / `setLoading(false)`, keep a try-on key as *outcome unknown* (see [Session-bound async flows](#session-bound-flows)). An empty clause is correct when there is nothing to undo; it needs no comment — this section is the explanation.
- **Anything else** (`ApiException`, timeouts, transport errors) — the ordinary fallback: `debugLog` + `apiErrorMessage`, and the provider retry policy where a provider owns the call.

`on AuthExpiredException` and `on SessionChangedException` are their own clauses, checked before the generic `catch` for **imperative page/feature-layer network calls**. Don't fold them into one helper: the cleanup in each clause differs per flow (many of the ~50 current `SessionChangedException` clauses roll something back, close a loading state or keep a try-on key). A bare `try { ... } finally { ... }` around such a call is a bug because it hides the user-facing fallback path. Provider `build()` methods are different: they intentionally allow errors to propagate into Riverpod so `AsyncValue` + `appRetryPolicy` can own retry/error state; provider `refresh()` methods may intentionally capture errors with `AsyncValue.guard(...)`.

For generic API failures, keep technical detail in `debugLog` and derive user-facing copy through `apiErrorMessage(_l10n, e, fallback: ...)` when applicable. The backend `message`, raw response body, HTTP operation label, storage object path, and exception `.toString()` are not UI copy. Cross-cutting `error_code` mappings belong in `lib/core/utils/api_error_text.dart`; do not recreate the same `switch (errorCode)` in multiple pages.

**Current state.** Every page/feature-layer `catch` site uses the target `on AuthExpiredException` clause — the old `if (e is AuthExpiredException)` shared-`catch` shape has been fully migrated out, and `8036b16` removed the last `if (e is AuthExpiredException)` catch-guard (the one inside `BaseService.withAuth`; `withAuth` now has no `try`/`catch` at all). Every page/feature-layer flow whose request can outlive its session also has an `on SessionChangedException` clause; `auto_save_prompts.dart` inspects the handed-over error value instead (`error is SessionChangedException` → no error dialog; a leave attempt neither prompts nor pops, since whatever ended the session is replacing the screen).

Every listener that routes a provider's `AsyncValue` to `AuthExpiredHandler` tests it with `isSettledAuthExpiry(next)` (`auth_handler.dart`), never `next.error is AuthExpiredException`: after a sign-in's `invalidateSignedInProviders`, a rebuilding provider is still loading and carries the *previous account's* error, which would sign the new account out. Keep each listener's own registration and cancellation; a listener registered from a post-frame callback checks `mounted` first.

Remaining `is AuthExpiredException` checks in `lib/` are **error-value inspections**, not generic `catch` branches, and are legitimate. They appear in `isSettledAuthExpiry` itself (used by the listener/reporting paths in `wardrobe_tab_async.dart`, `wardrobe_home_page.dart`, `settings_page.dart`, `my_outfit_profile_page.dart`, `outfit_insights_page.dart`, `points_page.dart`, `trip_suitcase_page.dart`, `outfit_picker_page.dart` and `garment_outfits_page.dart`), plus `error_state_widget.dart` (which renders nothing for auth expiry because the listener owns recovery UI), and `auto_save_prompts.dart` (which receives a failed auto-save's error from `AutoSaveController` — the page's `onSave` deliberately lets every exception propagate to the controller, so there is no `catch` to put an `on` clause on).

These inspect an `AsyncValue.error` / handed-over error *value*; they are not the handle-vs-fallback `catch` shape. Don't reintroduce `if (e is AuthExpiredException)` inside a generic `catch` (it's in [Forbidden patterns](#forbidden-patterns-flutter)). Any new page that uses `.when(...)` with `ErrorStateWidget` must also have a reachable auth-expiry listener/handler unless a parent shell already guarantees one for that exact provider.

### Session-bound async flows {#session-bound-flows}

Work that started under one sign-in must never act for the next one. These guards are load-bearing and test-pinned — don't remove or merge one because another layer "already covers it", and don't shorten them for line count.

- **`AuthStorage.sessionEpoch`** (in memory) identifies the sign-in. `startSession` and `clear` bump it synchronously; a token refresh doesn't; a relaunch starts over (nothing in flight survives one). `withAuth` binds **one request** to it.
- **Multi-step flows bind every step.** A flow of several requests opens with `final ensureSession = sessionGuard();` (`BaseService`) — it captures `AuthStorage.sessionEpoch` synchronously, at that line, before any `await` — and calls `ensureSession()` before each further step, which throws `SessionChangedException` once that session ended (a later sign-in, even of the same account, never makes it pass again). That is the standard shape for a `BaseService` service; don't hand-roll the comparison there. A page-level async flow can't reach `sessionGuard()` (it lives on the service mixin): it captures `final session = AuthStorage.sessionEpoch;` when it starts, before any `await`, and checks `AuthStorage.sessionEpoch != session → throw SessionChangedException()` before each charged or account-specific call — Create Outfit's `_completeWithAi` (weather wait → charged advice) is the one current case. Either way the check stays; never drop it to simplify a flow. Current service users: `GarmentService.uploadNewGarment` (init → PUT → complete), `GarmentService.reanalyzeGarment` (read → photo download → analyze), `ProfileService._uploadRef` (avatar / body / face reference: init → PUT → complete), `MatchLookService.uploadReference` (init → PUT → charged `/reference`). Each `withAuth` call only protects itself, so without the check the *next* step would go out under the next account's token — a `complete` carrying the previous account's object, or a charge on the wrong account. A PUT already under way can't be stopped; the check stops what follows it. A new multi-step flow does the same.
- **Provider generation guards.** Riverpod keeps a notifier instance across `invalidate` (the next sign-in) and `ref` is always the newest build's, so `ref.mounted` can't tell an earlier build's work from the current one. `_generation` is bumped in `ref.onDispose`, and work captured under another generation drops its result: `refresh()` in `tripsProvider`, `profileProvider`, `styleProfileProvider`, `styleTasteProfileProvider`; `pointsProvider`, `dailyOutfitProvider` and `weatherProvider` extend it to their reloads, listeners, timers and read loops. This is still needed although `withAuth` refuses a stale reply: `refresh()` catches that `SessionChangedException` into `AsyncValue.guard`, and without the guard it would write an error (or `AsyncLoading`) into the next account's state.
- **`ListRefetchGuard`** (`garmentsProvider`, `outfitsProvider`) is the list version: `reset()` from `onDispose` starts a new generation; a fetch reply is dropped when it belongs to an older generation or is older than one already applied, and local edits made while it was in flight are replayed onto it.
- **`PendingTryOnStore.session` is a separate counter from `AuthStorage.sessionEpoch`.** It is bumped only by `PendingTryOnStore.clear()` (from `clearSignedInSession`, i.e. sign-out / expiry), and gates the persisted pending-try-on store's writes (`forSession:`), relaunch recovery (`pending_try_on_recovery.dart`) and the try-on pages' after-the-render side effects (`TryOnMixin`'s `sameSession` / `_discardDraft`, a landed regenerate's cache bump and refresh). `try_on_request.dart`'s `_sessionCheck` checks **both**, which is why it does not use `sessionGuard()` — keep it separate. They change on different events and guard different things, so don't merge one into the other or substitute one for the other: that changes when a draft group is deleted and when a late render is applied.
- **A try-on whose session ended has an unknown outcome, not a failure.** `sendKeyedTryOn` / `sendTripTryOn` rethrow `SessionChangedException` without removing the pending record; `TryOnMixin` keeps the key and draft as outcome unknown, and Outfit Details keeps its regenerate key, so a retry replays rather than renders and charges again. Never delete a draft, a render or a key, or show a failure, because a session ended (see [Virtual try-on](#virtual-try-on)).

### Auto-save vs. explicit Save {#auto-save}

**Editing something that already exists saves itself; creating something new keeps an explicit button.** No "Save" button, no "unsaved changes" prompt on a page that edits an existing record, setting, or classification — the change is persisted as the user makes it. A page that *creates* a record (Garment Details' add mode → Add to Closet, Add Outfit's freshly-rendered outfit → Save, Personal Details' onboarding step → Done, back to Home's checklist) keeps its button.

- **Exception — a costly side effect**: an edit that triggers expensive or AI work (Trip Details' Edit Itinerary dialog re-resolves weather and re-runs the packing analysis) keeps an explicit Save so the user decides when that runs.
- **Timing**: a discrete choice (picker, chip, toggle, date, stepper, rename dialog) saves immediately; a text field saves after an 800ms pause *and* on blur / keyboard Done. Trigger saves from user-edit callbacks (`onChanged`, picker results) — never from a `TextEditingController` listener, which also fires on programmatic text sets and cursor moves.
- **Feedback**: success is silent (no "Changes Saved" overlay). A failure shows `showErrorDialog` with `onRetry`; leaving with a change still unsaved goes through `showSaveChangesDialog` (Save = retry / Don't Save / Cancel = stay).
- **Invalid input** (an emptied required field, an unparseable number): don't send it — keep the saved value in the payload, and flag the field inline where the form has validators. Never send a blank that the backend would store.
- **Wiring** — a page with several fields uses `AutoSaveController` (`lib/core/utils/auto_save_controller.dart`) + the two helpers in `common/overlays/auto_save_prompts.dart`; `personal_details_page.dart` is the reference shape (pickers + text fields), `garment_details_page.dart` adds an add/edit mode split:
  - `onSave` reads the page's *current* state and persists all of it, letting exceptions propagate. The controller keeps at most one save in flight and coalesces anything newer into one follow-up, so a slow older PATCH can't land after a newer one.
  - `onError: (e) => showAutoSaveErrorDialog(context, _autoSave, e, fallback: ...)`.
  - `ListenableBuilder(listenable: _autoSave)` around `PopScope(canPop: !_autoSave.hasPendingChanges, ...)` — keeps iOS swipe-back working whenever nothing is pending.
  - `AppToolBar(onBack: _leave)` — the default back button calls `Navigator.pop`, which bypasses `PopScope`. `_leave` holds a synchronous re-entrancy guard (a double-tap must not pop twice) and calls `confirmLeaveAfterAutoSave`, showing a `LoadingOverlay(savingEllipsis)` via its `onFlushingChanged` while it waits on the network.
  - Any provider sync inside `onSave` reads the notifier *before* the `await` and applies the result even if the page has since been disposed.
- **A one-shot edit** (one request per user action, e.g. Outfit Details' tag sheet saving on close) doesn't need the controller: update the UI optimistically, PATCH, roll back + `showErrorDialog(onRetry:)` on failure, and disable the trigger while the request is in flight — same shape as Today's Outfit's `_saveTags`.

### Button hierarchy {#button-hierarchy}

Pick a button by the action's **role on that screen**, not by what powers it — an AI-backed action is not automatically primary, and a non-AI action is not automatically secondary.

| Role | Widget | Use for | Not for |
|---|---|---|---|
| The screen's final action | `BottomActionButton` (renders `ActionButton.primary`) | The one action that completes the screen's flow: Create Outfit, Save on a new record, onboarding Done, Plan / Find More Outfits on Trip Suitcase | A helper that only prepares input (Create Outfit's AI Styling, in its "⋮" menu); a second commit beside another one |
| In-page primary / secondary | `ActionButton` `primary` / `secondary` / `destructive` | `primary`: the main action of a dialog/sheet, or of a page with no bottom bar. `secondary`: a full-width in-page action that must not compete with a visible primary (no screen uses it yet). `destructive`: in place of `primary` when that action deletes or can't be undone | Two `primary`s on one screen |
| Section-level supporting action | `PillButton` | An action scoped to one card/section (except Closet Match's Outfit Ideas card, whose Try It On is a `TextActionButton` beside the card title): Analyze with AI, Trip Outfit Details' Generate Outfit, Find More Outfits, New Version, an empty state's call-to-action, `ErrorStateWidget`'s Retry. Inside Explore's magazine (`widgets/magazine/`: Shop, Match Your Wardrobe) it takes `variant: PillButtonVariant.editorial` (near-black), never elsewhere. Everywhere else it is a frosted pill (2026-12-17): `AppColors.pillFill` (white @60%) over `AppGlass.pillBlur` (10), a `glassActionDiscRim` hairline with white highlights fading in from the top and bottom edges (2026-12-20, after iOS 26's glass buttons), a `shadowResting` shadow painted only outside the pill (a `BoxShadow` would grey the translucent fill), icon and label always in `AppColors.accent` (2026-12-20; no per-call-site colour); under Increase Contrast an opaque `surface` fill, no blur and a `glassRimHighContrast` rim, so it never competes with the screen's primary action; its `icon` is required and sits before the label (`EmptyStatePlaceholder.actionIcon`, `OutfitGrid.emptyActionIcon` and `GeneratedImageCard.generateIcon` pass it through). Named `AccentPillButton`, then `IconPillButton`, until 2026-12-17, when the old white `PillButton` (Explore's Read on a photo) was merged into it | The screen's final commit; destructive actions |

- One primary per screen: while a `BottomActionButton` is showing, nothing else on the screen is `primary`.
- The same action can play different roles on different screens — Plan Trip Outfits is Trip Suitcase's final action (`BottomActionButton`) but a call-to-action inside Trip Details' plan card (`PillButton`). That is correct, not drift.
- Width follows the widget: `ActionButton` fills its slot and grows taller rather than truncating (a label too long for the slot wraps — so its height depends on the label and the available width, and nothing should estimate it from the text scale alone); `PillButton` hugs its label. Don't wrap either one to fake the other's shape.
- Two `ActionButton`s side by side: the **parent** stacks them (primary on top) when either label needs more than its half on one line — compare `ActionButton.oneLineWidthFor(context, label)` against the half width. No screen does this yet; the Component Gallery's `_ActionButtonPair` is the reference shape.
- States: an unavailable `BottomActionButton` hides itself — except Create Outfit's Create Outfit / Create Version, which stays visible and answers a tap that can't create with a dialog naming what's missing (core items, or no change in version mode), since a hidden button gave no hint why; `ActionButton` with `onPressed: null` renders its disabled style (primary: `borderSubtle` fill + `hintText` label; `AppDialog`'s primary is this same button); `PillButton` takes `enabled: false`, plus `disabledMessage` when the reason isn't obvious. There is no in-button spinner — in-flight work disables or hides the trigger and the screen shows `LoadingOverlay` (see [Loading/empty/error state](#loadingemptyerror-state)).
- **Add / Edit labels**: a button names its verb and object in Title Case (Add Garment, Add to Closet, Edit Outfit, Edit Name) and uses an `ActionButton` / `PillButton` / menu item, never a hand-styled Material button. A bare `add` / `edit` is only for an action inside a card or row whose own title already names the object (My Outfit Profile's Virtual Model card, Reference Photos' face / full-body rows). The page it opens names the object in its title (Add Virtual Model / Edit Virtual Model), never a bare verb. An ARB key reads like its English value (`addAiOutfits`, `addDestination`).
- **Text-only actions** (no fill or pill; one is `TextActionButton` and a centred row of them is `TextActionBar`, both in `common/buttons/text_action_bar.dart` — Trip Details' Outfit Planner; Closet Match's Outfit Ideas card puts one `TextActionButton` beside its title through `AdaptiveSideLayout`, so it moves under the title once they don't fit): one that does something or goes somewhere — Trip Details' Add Manually / Refresh AI Outfits, Trip Outfit Details' Edit beside its missing-garments notice (error icon + count + hint, `AdaptiveSideLayout`, white card above the garments divider), Reference Photos' Add / Edit / Re-upload, the Points page's View Activity, the colour sheet's Clear, the itinerary editor's + Add Destination, Trip card's View Plan — uses `AppColors.accent` for label and icon (`hintText` when disabled). Only dismissive ones (Cancel, `AppDialog`'s secondary) stay `textSecondary`. Never a raw `TextButton` for either kind: a dialog that can't use `AppDialog` takes its Cancel from `AppDialog.secondaryButton` and its main action from `ActionButton` (the trip leg date picker). Explore's magazine keeps its own editorial colors.
- Debug Tools → Component Gallery (`lib/features/pages/common/component_gallery_page.dart`, debug builds only) previews every variant and state on both backgrounds at 1.0 / 1.3 / 2.0 text scale; check a button/tag/chip/card change there before the affected screens.

### Enlarged text {#enlarged-text}

Every screen must stay readable at system text scale 1.3 and 2.0, at 390 and 320 logical px wide, in English and Traditional Chinese.

- **Minimum height, not fixed height**, on anything holding text: `constraints: BoxConstraints(minHeight: …)` / `AppListCard(minHeight:)`, never `SizedBox(height: …)` / `Container(height: …)` around a text stack. Rows keep their default-size height and grow only when text needs it (`GarmentListCard`, Create Outfit / Outfit Edit's Add Garment and garment rows).
- **When two things share a row and stop fitting, the parent changes the arrangement** instead of squeezing either one: a title beside its action → `Wrap(alignment: WrapAlignment.spaceBetween)` inside a full-width `SizedBox`; two tiles/buttons → a `Column` when a measured representative content width no longer fits half the row (My Outfit Profile's stepper via `NumberStepper.tileWidthFor`; the gallery's `_ActionButtonPair`). Measure a fixed representative value, not the live one, so the layout doesn't jump while the value changes.
- **Words don't break; decorations and side actions move instead**: `AdaptiveSideLayout` (`common/adaptive_side_layout.dart`) keeps a side widget beside its text until the text's widest Latin word no longer fits next to it, then moves it above (`AppListCard`'s leading icon) or below (the garment rows' lock / remove badges) — the user's text size is never reduced and tap targets keep their size. CJK wraps between any characters and never triggers it. (`getMinIntrinsicWidth` can't drive this: it reports a whole CJK run as one word; use `longestWordWidth`.)
- **Truncation is for secondary text only, and never to a fragment**: names/descriptions get a second line before an ellipsis (`GarmentListCard`'s name from 1.5× text scale — `GarmentListCard.twoLineNameScale`); an `AppListCard`'s trailing `summary` moves under the title once the title (measured at the current text size) no longer fits on one line beside it — not merely because text is enlarged. Primary action labels and titles are never ellipsized.
- **Tests**: a layout that changes with text scale gets a test over `layoutCases` from `test/helpers/text_scale_harness.dart` (`loadAppFont()` so widths are real, not Ahem). Let overflow errors fail the test — never swallow them — and also assert readability: `renderedLineCount`, `isTruncated`, `expectWithin`, `expectNoBrokenWords`. Exercise real page states (garments in the outfit, locked and unlocked), not just empty ones.

### `BottomActionButton`

Every page with a bottom action button follows this exact shape (see `image_editor_page.dart`, `garment_details_page.dart`, `personal_details_page.dart`):

```dart
Scaffold(
  extendBody: true,
  bottomNavigationBar: _buildActionButton(), // returns BottomActionButton
  body: Builder(
    builder: (bodyContext) => ListView(
      padding: EdgeInsets.only(
        bottom: _showsBottomActionButton
            ? BottomActionButton.scrollClearance(bodyContext)
            : 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [...],
    ),
  ),
)

bool get _showsBottomActionButton => /* same condition that controls the button's own visibility/enabled state */;
```

The hidden-state gap could only be a bare `0` when the body already keeps clear of the bottom system inset (e.g. it sits inside a `SafeArea`). A `ListView` with an explicit `padding:` gets no automatic safe-area inset, so its hidden-state bottom padding must be a real gap plus `MediaQuery.paddingOf(context).bottom` (see `create_outfit_page.dart`) — with `0`, the last field ends up under the home indicator and can't be scrolled clear of it.

`BottomActionButton.scrollClearance(bodyContext)` is the visible-state gap: the bottom bar's **actual laid-out height** + 8, never less than `AppDimens.bottomActionBtnClearance`. Pass a context *inside* the Scaffold body (a `Builder` around the scroll view, as above; it asserts on a context outside one): with `extendBody: true`, Scaffold gives the body a `MediaQuery.padding.bottom` of `max(inset, bottom bar height)`, and the bar's height already includes a wrapped label and the home indicator — so the clearance follows the real button at any text scale, label length or width, and nothing adds the inset a second time. The hidden-state gap still adds the inset (`MediaQuery.paddingOf(context).bottom`, page or body context alike — with the bar hidden both equal the inset). `image_editor_page.dart` keeps the bare constant: its body is a non-scrolling `Column`, where a taller spacer could only cause an overflow.

Never place `BottomActionButton` inline inside the scrollable body as a sibling widget — it must go through `Scaffold.bottomNavigationBar`. All current call sites in the app follow this shape.

### Section headers and field labels

- A card whose content opens with a title goes through `AppCardShell(title:, subtitle:, trailing:)` — the same `SectionHeader` (bold16 title with trimmed line height, 10px to the subtitle) used outside cards, an optional trailing action beside them, then `cardHeaderGap` to `child`. Don't hand-build that header inside `child`. A card-level icon action (info, more, edit) goes through `actionIcon` / `onAction` / `actionTooltip`, which renders the glass-disc `CircleIconButton` pinned 12 from the card's top and right edges (the same spot as `TripCard`'s "⋮") and keeps the header text clear of it — never a hand-rolled `GestureDetector` + `Icon` passed as `trailing`. `trailing` is for a non-icon action such as an `PillButton`. A text action that belongs on the title's own line, with the subtitle below it, goes through `titleAction` (a `TextAction`: My Outfit Profile's Virtual Model Edit), laid out by `CardTitleLine`: the action's tap box sits 4 from the card's top and right edges (`CardTitleLine.inset`; `OutfitGarmentList`'s Add uses the same right inset), while the title keeps the card's padding and its 10 gap to the subtitle, centred on the action while they share a line; once the title's longest word no longer fits beside it, the action moves under the title. Rows that paint their own shape edge to edge (Create Outfit's `OutfitGarmentList`, whose rows swipe) pass `childFullWidth: true` instead of hand-building the header.
- A section title outside a card is `SectionTitle` (bold16, normal case), or `SectionHeader` with a subtitle. A field label above a form input is `FieldLabel` (small-caps). Never hand-build `Text(title, style: AppTextStyle.bold16)` as a substitute for `SectionTitle`.
- If two pages need the same card chrome (border, padding, shadow), reuse or extract one shared Widget in `lib/features/widgets/common/cards/`; do not create two private `_buildCardShell` copies. Follow the full decision rules in [Widget reuse and extraction](#widget-reuse-and-extraction).
- A field's own caption is `LabeledField` (`lib/features/widgets/common/fields/labeled_field.dart`) — label + a fixed 8px gap + the field, matching Garment Details/Personal Details/AI Model's forms. When a dialog or form stacks more than one `LabeledField`, the gap *between* them is `20` (see Garment Details' Category → Product Type → ...; Plan a Trip's Trip Name → Destination & Dates matches this). Don't re-derive or re-justify either number with a fresh comment — this bullet is that record.

### Corner badges (`CardCornerBadge`)

`CardCornerBadge` (`lib/features/widgets/common/cards/card_corner_badge.dart`) has two established, deliberately different treatments. Match whichever one applies and don't add a new comment re-justifying the color/size/border choice at the call site — this section is that explanation.

- **Photo-overlay family** — a badge floating on a photo/full-bleed image: `RemovableCard`, Garment Details' hide toggle, Outfit Details' try-on badge and "⋮" menu trigger, Trip Details' regenerate icon (via `GeneratedImageCard`), the image editor's reset, the magazine item's save heart. Always `CardCornerBadge.photoOverlay(icon:, onTap:)`, never the base constructor with the style spelled out: it fixes `surfaceTranslucent` fill, a `borderSubtle` hairline, no shadow, a 36 disc and a 20 glyph, top-right in its tap target (pass `discAlignment: Alignment.center` where the badge sits flush in a corner, as Garment Details' hide toggle and the magazine's save heart do). A trigger handed to `AppPopupMenu` uses it too (Outfit Details' ⋯). Color: the **neutral/resting state is always `AppColors.iconSubtle`** — an active/toggled-on state gets its own color (hidden garment → `visibility_off` in `AppColors.primary`) — the resting state is never `AppColors.icon` (reads too dark/heavy against this family), never `hintText` (below 3:1), and never a raw color.
- **List-row action-badge family** — a badge on a plain card row, not a photo: Add Outfit's lock/remove, Outfit Edit's remove. Shape: `backgroundColor: AppColors.placeholderSurface`, no `border`, default shadow, `hitTargetSize: Size(24, AppDimens.minTouchTarget)`. Color: `AppColors.icon` — this family is a deliberately distinct treatment for a different surface, not "the photo-overlay family done slightly wrong," so its darker icon color is correct here and must never be changed to match the photo-overlay family above.
- A badge that's inherently a warning/alert rather than a toggle (e.g. `garment_list_card.dart`'s soft-deleted-garment badge, `AppColors.error`) is its own case outside both families above.

### Dialog buttons

`AppDialog` has no close X. Its buttons come in two kinds: **primary** (`primaryLabel`/`onPrimary` — `ActionButton.primary`, the same button `BottomActionButton` shows; the call to action: OK, Save, Generate) and **secondary** (`secondaryLabel`/`onSecondary` — text button, `medium14` `textSecondary`, for a real alternative outcome: Don't Save, Decline, Keep Waiting). Pass `destructive: true` when the primary deletes something or can't be undone (Delete, Delete My Account, Clear Trip, Remove from trip, Withdraw) — it renders `ActionButtonVariant.destructive` (`AppColors.error` fill).

The button that only closes the dialog pops `null`, which every caller reads as cancel (`confirmed != true`, never a third outcome). `AppDialog` adds it itself — never pass a Cancel/OK as `primaryLabel`/`secondaryLabel`:

- `dismiss: AppDialogDismiss.auto` (default): no primary → an **OK** primary (informational dialogs, an error without Retry, session expired); a primary but no secondary → a **Cancel** secondary (confirmations, forms); both set → none, the secondary already is the way out (AI consent's Not Now, Keep Waiting).
- `dismiss: AppDialogDismiss.cancel`: a **Cancel** text button under every other button. For a dialog whose choices are option cards in `content` (photo source, shared photo) — a filled Cancel would outweigh the cards — and for one whose two buttons are both real outcomes yet the user may also want to back out (`showSaveChangesDialog`: Save / Don't Save / Cancel = stay on the page).

OK / Cancel come from `MaterialLocalizations`. Tests close a dialog with `find.byKey(AppDialog.dismissButtonKey)`.

### Dialog primary button disabled state

`AppDialog`'s `onPrimary` (`lib/features/widgets/common/overlays/app_dialog.dart`) is nullable — pass `null` for a form dialog whose action only makes sense once required fields are filled in (e.g. `TripCreateDialog`'s Create button, gated on a name + at least one destination) **or** once the field(s) actually differ from their starting value (e.g. `showTextInputDialog`'s Save button, gated on the trimmed text being non-empty and different from `initialValue` — a rename dialog with nothing to rename is the same "nothing to submit" case as a required field left blank). It renders as `disabledBackgroundColor: AppColors.borderSubtle` / text `AppColors.hintText`, staying visible but unpressable — unlike `BottomActionButton`, which hides entirely when unavailable (see [Guarding costly / mutating actions against double-invocation](#double-invocation-guard)); a form dialog wants its buttons visible at all times, `BottomActionButton`'s async-action triggers don't. Don't reintroduce the pre-flight `showSnackBar`-on-submit validation this replaced — the disabled button already prevents the invalid submit. To make the gate reactive to a `TextEditingController`, wrap the `AppDialog` in a `ValueListenableBuilder<TextEditingValue>` listening to the same controller (see `showTextInputDialog`) rather than a `StatefulWidget` — the controller already is the state.

### Dialog content directly under the title

A plain `body: String` always renders as `AppTextStyle.medium16` (black, `AppColors.textPrimary`), centered — `AppDialog` controls this internally (see `auth_handler.dart`'s session-expired dialog, every delete/regenerate confirmation, `settings_page.dart`'s logout confirm). A dialog that instead passes a custom `content: Widget` and opens it with its own hand-written explanatory sentence (a description sitting directly under the title, before any field/list) must style that sentence identically — `AppTextStyle.medium16`, centered, no color override — so every dialog's title-adjacent text reads the same regardless of whether it came through `body:` or the first line of a `content:`. This rule is about that opening sentence only — it doesn't prescribe how a dialog styles its actual form fields/list rows further down `content:`, which are a different concern.

Exception: a long multi-sentence disclosure (the AI consent dialog, `ai_consent_dialog.dart`) is left-aligned — a centered paragraph that long is hard to read. Short confirmations and prompts stay centered.

### Localization

- **Target (new code, and any page you substantively touch):** define `AppLocalizations get _l10n => AppLocalizations.of(context);` once and use `_l10n.xxx` throughout — never call `AppLocalizations.of(context).xxx` inline more than once in the same file.
- **Current state:** about half of `lib/features/pages/` follows this; ~14 pages still call `AppLocalizations.of(context)` inline (see [Migration debt register](#migration-debt-register-flutter) item 1). This is the accessor idiom only — those pages' strings are already all ARB-sourced. Don't batch-migrate the 14; add the getter to a file when you're editing it for another reason.
- No hardcoded `Text('...')` literals for user-facing copy — this part *is* fully current across the app. Every string, including nouns interpolated into a template string (`_l10n.tryOnStillRendering(_l10n.regenerateTryOn)`), goes through ARB.

### Design tokens

These are the **target for new and substantively-touched code**. `lib/features/` is only partially migrated — see [Migration debt register](#migration-debt-register-flutter) item 2.

- Never `Color(0x...)` in the **UI / theme layer** — always `AppColors.*`. Exception: `garment.dart`'s `GarmentColor.color` swatch map is a *domain* palette (the real-world colour of a garment), not a theme token — its hex literals are intentional and are **not** a violation of this rule.
- `AppColors.accent` is for what can be tapped or is a control's selected/active state (buttons, text actions, switches, radios, selection marks, the calendar's picked days). Highlighted content that can't be tapped — values, chart fills, progress bars, the Plus badge, the filter's active dot — uses `AppColors.emphasis` (`emphasisTint` for its 12% fill). Exception: `LoadingOverlay`'s spinner and label use `accent` (product decision 2026-12-15).
- Contrast on the cream background (2026-12-16): readable text is at least `textSecondary` (4.5:1); `hintText` is only for placeholders and disabled states; a secondary icon (chevron, clear button, a badge's resting icon) is `iconSubtle` (3:1). `emphasis` (4.5:1) is the app's one orange, for text, icons and fills alike. `error` and `success` were darkened to pass on cream.
- **Increase Contrast** (`MediaQuery.highContrastOf(context)`, iOS Settings → Accessibility → Display & Text Size): every glass surface (`NavBarGlass`, `DialogGlassPanel`, `CircleIconButton`, `ActionDisc`) uses its `HighContrast` fill, drops its sheen and draws its rim in `glassRimHighContrast` (3:1); a translucent `CardCornerBadge` turns opaque; a frosted `LoadingOverlay` uses `scrimFrostHighContrast`; the nav bar's inactive tab and `AppSearchBar`'s placeholder use `textSecondary`. A new glass or translucent surface does the same. `test/widgets/high_contrast_test.dart` covers it.
- The app is light-only: iOS locks it with `UIUserInterfaceStyle = Light` in `Info.plist`, so system sheets (photo picker, share sheet) don't turn dark while the app stays light. Remove it only together with a dark palette.
- Prefer an `AppDimens` constant over a raw pixel literal that duplicates one (`16`/`12` for spacing, `EdgeInsets.fromLTRB(16, 16, 16, 24)` for page grid padding — use `AppDimens.sectionSpacing`/`AppDimens.cardSpacing`/`AppDimens.pageGridPadding`). If a new spacing/radius value is genuinely needed in more than one place, add it to `AppDimens` rather than repeating the literal.
- Editorial Stories (the story reader, `MagazineSlideView` / `MagazineCoverSlideView`, the editorial `MagazineItemCard`, credits, the editorial `PillButton`) set text only through `EditorialTypography`'s roles (`lib/app/theme/editorial_typography.dart`), rendered with `EditorialText` and measured with `EditorialTextMeasure` (`widgets/magazine/editorial_text.dart`) — one role per purpose across all layouts, colour via `.on(EditorialSurface)`, no per-layout font sizes. A role's CJK runs get their own face/weight/tracking per run, never by the paragraph's language. Only `coverTitle` / `quote` may shrink (to `minFontSize`) for a too-wide Latin word.
- A picker / filter sheet's title, and each section title inside one, is `PickerSheetHeader` (`common/overlays/picker_sheet.dart`; `dragHandle: false` for a section), so size and spacing stay the same across sheets; never a hand-built title row.
- Dialogs and bottom sheets use `AppDimens.dialogRadius`; a fully rounded (pill) shape uses `AppDimens.pillRadius`, never an ad-hoc `999` / `100`. A 150ms / 200ms animation uses `AppDurations.fast` / `standard`.
- `BorderRadius.circular(AppDimens.cardRadius)` for cards — check `AppDimens` before writing a raw `circular(N)`; only use a raw literal when the value is deliberately different from every existing token. Note: `lib/features/` still contains many raw `circular(N)` literals not yet reconciled against the tokens — fix them in a widget when you're already editing its chrome, not as a sweep.

## Logging

- Every public service method that performs an HTTP call opens with `debugLog('--- methodName: relevant params ---');`, placed *after* any early-return cache check or parameter resolution needed to make the logged values meaningful — e.g. `GarmentService.getGarment` and `OutfitService.getOutfitGroup` both log only once past their cache-hit fast path, and `OutfitService.generateOutfit` resolves `groupId` before logging so the line carries a real value, not `null`. `withAuth` does not add a second entry log. `decodeMap` may emit a failure-only diagnostic, but it must be sanitized (status / error code / safe operation context), never a blanket dump of the raw response body. Methods that don't perform an HTTP call (pure getters, trivial wrappers) aren't required to log.
- **Never log**: access tokens, `Authorization` header values, signed URLs, photo/image bytes or data URIs, email addresses, or any other personally-identifying data. A log line naming *which* garment/outfit/trip id was involved is fine; logging the credential or the payload that proves who the user is, is not. Also don't log a local filesystem path to a user-picked image — it isn't a credential, but it exposes device directory layout for negligible debugging value.

## Canonical example files (Flutter)

Each file below is canonical **only for the specific things listed** — it is not a "copy the whole file" template, and known violations elsewhere in the same file are called out so they aren't copied along with the good parts.

| Category | File | Demonstrates | Known violations — do not copy these parts |
|---|---|---|---|
| Service | `lib/core/services/trip_service.dart` | Canonical **for these concerns only**: `_baseUrl` convention, `decodeMap`-based error handling, the "one `debugLog` per HTTP method" habit | Not to copy: the `debugLog` lines omit the colon separator ([Logging](#logging) specifies `'--- updateTrip: id=$tripId ---'`; the file writes `'--- updateTrip id=$tripId ---'`). The full-request-body / day-by-day-summary logging this file used to carry was removed in `6255da9` (see the *Recently resolved* note in the [Migration debt register](#migration-debt-register-flutter)) — every method now logs only the `--- method id/params ---` line |
| Service (singleton) | `lib/core/services/garment_service.dart` | Cache-backed singleton shape, `.timeout()` on every call, cache kept coherent after a successful mutation, `deleteIdempotent`-based delete | — |
| Service (minimal shape) | `lib/core/services/daily_outfit_service.dart` | Minimal stateless (non-singleton) service shape | — |
| Provider | `lib/core/providers/garments_provider.dart` | `AsyncNotifier` `refresh()` shape, verb+noun mutation naming, `retry: appRetryPolicy` on a network-backed provider | — |
| Data model | `lib/data/outfit.dart` / `lib/data/outfit_group.dart` | `Outfit` is one version and `OutfitGroup` is the backend group (name, cover, every version) — group-level fields live only on the group; extracted cache-key helper (`outfitImageCacheKey`), `num`-tolerant `parseId`, `OutfitGroupType` enum with `apiValue`/`fromApiValue` | — |
| Page | `lib/features/pages/wardrobe/outfit_details_page.dart` | Field→`initState`→`build`→helper ordering, `_l10n` alias getter, `BottomActionButton` wiring, pushed-page `Positioned.fill(LoadingOverlay)` loading, `on AuthExpiredException` / `on SessionChangedException` clause shape, synchronous re-entrancy guard on costly actions (`_setCover`; and for a flow with a pre-flight phase, `_regenerateImage`'s outer flow guard `_isRegenerateFlowActive`, kept separate from its inner render guard `_isRegenerating` — see [Guarding costly / mutating actions against double-invocation](#double-invocation-guard)) | `_regenerateImage`'s outer flow guard isn't wired into the regenerate badge's visibility (a deliberate no-UI-change exception); a new pre-flight guard still disables or hides its trigger |
| Shared widget | `lib/features/widgets/common/buttons/bottom_action_button.dart` | Full compliance — colors via `AppColors`, no hardcoded text, documented literals | — |
| Shared grid | `lib/features/widgets/outfit/outfit_grid.dart` / `lib/features/widgets/garment/garment_grid.dart` | Canonical grid per product concept: shared delegate + padding + (for `OutfitGrid`) empty state / refresh; per-screen item wrappers stay at the call site via `itemBuilder`. `GarmentGrid.gridDelegate` is exposed for the one raw `SliverGrid` call site | — |
| Shared filter state | `lib/features/widgets/common/buttons/garment_color_type_filter.dart` / `outfit_temperature_style_filter.dart` | Non-widget state class that owns a `FilterButton`'s data: derives the option lists, holds the selected sets, `apply()`s the filter. The "move orchestration to a controller" resolution for repeated filter blocks | — |
| Shared dialog helper | `lib/features/widgets/common/overlays/text_input_dialog.dart` | `showXxxDialog()` function form of a shared overlay: one canonical single-field-input dialog behind every rename flow (trip / outfit / garment), callers differ only in `title`/`hint` and result handling | — |
| Auto-save page | `lib/features/pages/settings/personal_details_page.dart` | `AutoSaveController` + `auto_save_prompts.dart` wiring: `onSave`/`onError`, `ListenableBuilder` + `PopScope`, `AppToolBar(onBack:)`, `_leave` guard, saving overlay (see [Auto-save vs. explicit Save](#auto-save)) | — |

When adding a new page/service/provider/model, start from the primary example above for the property you need and follow its shape for that property — don't assume the rest of the file is equally clean.

## Forbidden patterns (Flutter)

- Raw `Color(0x...)` instead of `AppColors`.
- A hardcoded `Text('...')` for user-facing copy instead of `_l10n.xxx`.
- Hand-rolled empty/error state widgets when `EmptyStatePlaceholder`/`ErrorStateWidget` exist.
- `try { ... } finally { ... }` around a network call with no `catch`.
- A service building its own HTTP-error message string instead of going through `BaseService.decodeMap`.
- A raw `as int?`/`as double?` cast on a JSON field sourced from an external API.
- A bare provider mutation-method verb (`add`/`remove`) instead of verb+noun (`addGarment`/`removeGarment`) in new code.
- Copy-pasting a substantially-identical private helper, Widget (class *or* `showXxx()` dialog/sheet function), filter-option list, dialog builder, or card/list/grid implementation into a second file. When your change adds the second copy, reuse or extract a canonical shared component instead unless a concrete product/behaviour difference is documented; a third equivalent implementation is forbidden (see [Widget reuse and extraction](#widget-reuse-and-extraction)).
- Creating a new Widget without first searching existing common/domain Widgets and their call sites for a compatible canonical component.
- Creating parallel near-duplicates distinguished only by vague names (`CommonX`, `CustomX`, `NewX`, `X2`, `XCardV2`) or cosmetic defaults that should be a semantic variant/theme token.
- Expanding a shared Widget into a boolean-heavy universal component instead of keeping genuinely different product contracts separate.
- A new abstraction layer, base class, or wrapper introduced for something used in exactly one place "for future flexibility."
- `BottomActionButton` placed inline in the body instead of via `Scaffold.bottomNavigationBar`.
- An AI-render / create / copy / paid-call handler with no synchronous re-entrancy guard before its first `await` — relying only on a later-set loading flag, a hidden/disabled button, or the loading overlay to stop a double-tap (see [Guarding costly / mutating actions against double-invocation](#double-invocation-guard)).
- A network-backed `AsyncNotifierProvider` / `FutureProvider` that falls back to Riverpod's default retry instead of declaring `retry: appRetryPolicy`, unless a concrete exception is documented next to the provider.
- Depending on a `.future`-only read as the sole mechanism that keeps a retry-dependent provider alive. Use a real reactive watcher/listener for reactive state, or call the service directly for a one-shot imperative workflow.
- Showing `e.toString()`, `error.toString()`, raw `res.body` / `response.body`, backend `message`, HTTP operation labels, signed URLs, bucket/object paths, or other technical exception detail as user-facing UI copy.
- Logging an access token, `Authorization` header, signed URL, image payload, email, or other personal data (see [Logging](#logging)).
- Letting a `SessionChangedException` reach a generic `catch` (error copy over the next screen) or `AuthExpiredHandler`, or dropping a flow's rollback / loading cleanup from its `on SessionChangedException` clause (see [Error handling (UI)](#error-handling-ui)).
- A multi-step request flow that doesn't re-check `AuthStorage.sessionEpoch` before each step, or removing / merging a provider generation guard, `ListRefetchGuard` or `PendingTryOnStore.session` (see [Session-bound async flows](#session-bound-flows)).
- The `if (e is AuthExpiredException)` shape inside a `catch` (use the `on AuthExpiredException` clause instead — see [Error handling (UI)](#error-handling-ui)). The codebase is fully migrated; the only `is AuthExpiredException` uses left are legitimate error-value inspections (`AsyncValue.error` checks in build/listener callbacks, and `auto_save_prompts.dart`'s handling of a failed auto-save), which are not `catch` blocks.
- A "Save" button or "unsaved changes" prompt on a page that edits an existing record/setting, or a "Changes Saved" success overlay after an auto-save (see [Auto-save vs. explicit Save](#auto-save)).

## Migration debt register (Flutter)

Known gaps between the current code and the rules above. Each is deliberately **not** mass-fixed as a side effect of unrelated work — touch it only when its *trigger* fires, or in a dedicated pass. New code still follows the rule.

**Recently resolved — no longer debt, listed only for cross-reference:**

- **Widget-reuse slice (5 batches):** the 5 hand-rolled garment grids collapsed onto `GarmentGrid` (`lib/features/widgets/garment/garment_grid.dart`, + its `gridDelegate` constant for the one sliver call site); the colour/product-type and season/style filter state (option lists + `apply` + the 2-group `FilterButton`) moved into `GarmentColorTypeFilter` / `OutfitSeasonStyleFilter` (now `OutfitTemperatureStyleFilter`: Season became the backend's temperature bands, 2026-11-23) (`lib/features/widgets/common/buttons/`) — `closet_page.dart` deliberately keeps its own colour filter (enum-ordered, category-scoped); the "label + 8px gap + field" scaffold became `LabeledField` (`lib/features/widgets/common/fields/`); the outfit/version carousel dots became `CarouselDotsIndicator` (`lib/features/widgets/common/`); and `SelectAccessoryPage` was folded into `SelectGarmentPage` (now takes a nullable `category`), so the file is gone.
- `BaseService.withAuth`'s `/auth/refresh` POST had no timeout → fixed in `8036b16`: 15s cap. (That commit also let a refresh timeout / transport error propagate unchanged; superseded — a refresh with an unknown outcome now ends the session with `AuthExpiredException`, see [Error handling (UI)](#error-handling-ui).)
- `Garment.fromJson` / `fromTripItemJson` cast `id` / `garment_id` with a raw `as int?` → fixed in `894d31e`: all three sites go through `Garment._parseNullableId` (int / integer-valued double → int; `null` → `null`; fractional / `NaN` / `Infinity` → `FormatException`; numeric string / bool → `TypeError`, unchanged).
- `TripService` logged full request / response payloads → **removed in `6255da9`**. `createTrip` no longer logs `jsonEncode(body)` (which had carried the trip name, `legs` / location names, dates and free-text activity strings); `getTrip` no longer logs a day-by-day response summary (which had included the trip's dates); the private `_summarizeDays` helper that built that summary was deleted. Every `TripService` HTTP method is back to a single id-only `--- method id=… ---` line. Endpoints, request bodies, response parsing, exception behaviour, timeouts and public signatures were untouched by that change.
- **Frontend API-error leakage**: `BaseService.decodeMap` now throws safe `ApiException` values instead of embedding the raw HTTP body in `Exception.toString()`; page catches log technical detail only in debug builds and show ARB copy via `apiErrorMessage(...)`. `FACE_REFERENCE_NOT_FOUND`, `BODY_REFERENCE_NOT_FOUND`, and `FILE_NOT_FOUND` have shared localized mappings; unknown codes fall back safely.
- **Points / offline copy (former item 6)**: the daily try-on quota and user tiers were replaced by points (backend 2026-11-08). `apiErrorMessage` maps `INSUFFICIENT_POINTS` (402) to `insufficientPoints`, naming the next daily grant (00:00 Asia/Taipei, shown in device-local `HH:mm` via `nextDailyPointsGrant`); feature exceptions (`MatchLookException`, `ClosetAnalysisException`) fall back to `sharedErrorCodeMessage` for it. Any other 429 → `errorTooManyRequests`; `SocketException` / `http.ClientException` → `errorNoConnection`. 5xx and timeouts deliberately keep the caller's action-specific fallback. Login endpoints now surface a 401 as `ApiException` (rejected provider token), not `AuthExpiredException`.
- **Profile fetch / reference-image isolation**: `profileProvider` now fetches `/users/me` once through `getMyProfileData()` instead of three parallel calls to the same endpoint. Face/body signed-URL load failures stay card-local in the reference photos page (My Outfit Profile → Edit Photos) and offer the existing re-upload action; they do not fail the provider or erase the rest of the profile.
- **Riverpod retry policy**: all current network-backed Future-based providers use the shared whitelist `appRetryPolicy` (max 3 retries / ~2.9s pure backoff). `AuthExpiredException`, 4xx, business errors, permission errors, unknown exceptions and Dart `Error`s do not retry; Style Taste and Trip Suitcase auth-expiry listener gaps were closed.
- **Debug-log payloads (former items 9 & 10)**: `BaseService.decodeMap` logs a failure as `op` + status + `error_code` + request id only (byte count / JSON type for a malformed body), never the body; `MatchLookService.uploadReference` logs `--- uploadReference ---` without the local image path; `ProfileService.getMyStyleProfile` no longer dumps the response data.
- **`GarmentService.uploadImage` wrapper (former item 3)**: deleted; `garment_details_page.dart`'s add flow now goes through `GarmentService.uploadNewGarment` (init → PUT → complete, session-bound), which calls `putJpegToSignedUrl` like the other upload sites.
- **Weather timeouts / place-name language (former item 8)**: `weather_provider.dart`'s Open-Meteo fetch now has a 15s `.timeout()`. The Home place name comes from BigDataCloud's `reverse-geocode-client` with `localityLanguage` (`en` / `zh-Hant`), falling back to the platform geocoder — both platform geocoders ignore a requested locale (Android also rejects the plugin's `zh_TW` tag), so the name followed the device language instead of the app's.
- **`location_picker_page.dart` Chinese-search / debt items 8 & 9**: `_search`'s Open-Meteo request had no `language` param, so it only matched a place's English/default GeoNames name — any Chinese input (e.g. `東京`, `北京`) returned an empty result set, which read as "Chinese isn't supported." Fixed by passing `language=${Localizations.localeOf(context).languageCode}` (and `Uri.encodeQueryComponent` on the query text). In the same pass, the two items this file tracked individually are resolved: a `.timeout(const Duration(seconds: 15))` was added (former item 8, which now only covers `weather_provider.dart`), and `latitude`/`longitude` parsing switched to `(r['latitude'] as num).toDouble()` (former item 9, removed — `trip.dart`'s convention). Follow-up: Open-Meteo matches alternate names *exactly* (no CJK prefix/fuzzy match), and GeoNames' Chinese names are usually the full administrative form in one script (`台北市`, `臺中市`), so bare `台北` / `台中` still returned nothing. `_queryVariants` now fans CJK input out to the 台/臺 swap + a trailing `市`, merges by id and ranks by population (so `高雄` → 高雄市 TW, not the Sichuan village). Names with no GeoNames Chinese alias at all in any of those forms (e.g. `首爾`, `墾丁`) are still third-party data coverage.

### 1. `_l10n` getter not adopted in ~14 pages

- **Scope**: ~14 files in `lib/features/pages/` call `AppLocalizations.of(context)` inline instead of the `AppLocalizations get _l10n =>` alias — e.g. `trips_page.dart`, `closet_page.dart`, `outfits_page.dart`, `wardrobe_home_page.dart`, and the `select_*` / `trip_*` selection pages. Strings are already all ARB-sourced; this is the accessor idiom only.
- **Risk**: Low — readability only, no behaviour or localization-correctness impact.
- **Deferred reason**: Each conversion is a whole-file edit, and most of these pages have no test coverage, so a batch rename is high-churn and hard to review for zero functional gain.
- **Trigger for revisiting**: When you substantively touch one of these pages for another reason, add the getter and convert that file then. A dedicated sweep is acceptable but low priority.

### 2. Design-token migration incomplete in `lib/features/`

- **Scope**: Dozens of raw `BorderRadius.circular(<literal>)` calls and a few raw spacing literals remain across `lib/features/pages/` and `lib/features/widgets/`. Only files touched by the consistency-refactor slices were cleaned. (Not `Color(0x...)` — those are already absent from the UI layer; the `garment.dart` swatch palette is an intentional domain exception, see [Design tokens](#design-tokens).)
- **Risk**: Low — visual constants; a stale value is a design nit, not a bug.
- **Deferred reason**: Needs a judgement call per literal (stale duplicate of a token vs. deliberately distinct value), so it can't be mechanically swept.
- **Trigger for revisiting**: When editing a widget's chrome, replace that widget's literals with `AppDimens.*` (adding a token if the value recurs in 2+ places).

### 3. *(resolved — see Recently resolved above)*

### 4. Widget-level duplicate `_buildXxx` helpers and loading/empty/error shape drift

- **Scope**: Copy-pasted private `_buildXxx` blocks and slightly divergent hand-rolled loading/empty/error layouts remain in `lib/features/` beyond the widgets the refactor extracted (`OutfitGrid`, `GarmentGrid`, `wardrobe_tab_async`, `ExpandableInsightBody`, `CarouselDotsIndicator`, …). Known remaining: the single-select bottom sheet (`RadioGroup` + `PickerSheetHeader` + `ListTile`s) now has a canonical `showSingleChoiceSheet` (`common/overlays/picker_sheet.dart`, used by `garment_details_page.dart`) (and by `personal_details_page.dart`'s gender picker) but is still open-coded in `settings_page.dart` — move it onto it when touched; `create_outfit_page.dart`'s `_buildOutfitGarmentRow` is a ~110-line row helper.
- **Risk**: Low-medium — maintainability; a fix applied to one copy can miss the others.
- **Deferred reason**: Cross-cutting; each extraction needs its own design and visual QA.
- **Trigger for revisiting**: When any listed page/helper is substantively touched, perform the required reuse search from [Widget reuse and extraction](#widget-reuse-and-extraction). At the **second** substantially-identical use, reuse or extract a canonical shared Widget in that change unless a concrete product/behaviour difference is documented. A **third** equivalent implementation is not allowed. When a loading/empty/error state is edited, align it with `EmptyStatePlaceholder`, `ErrorStateWidget`, or the standard shapes in [Loading/empty/error state](#loadingemptyerror-state).

### 5. UI render-test gaps

- **Scope**: Many page files and shared widgets still have no render/widget test. Coverage has expanded across services, data models, providers (including retry policy), several large/detail pages, My Outfit Profile and its reference photos page, Style Taste, Trip Suitcase auth handling, and shared widgets, but it is still not comprehensive.
- **Risk**: Medium — `flutter analyze` + `flutter test` do **not** catch a layout / navigation / loading regression on an untested page.
- **Deferred reason**: Page render tests need per-page harness setup (preloaded providers, mock HTTP, real l10n delegates); they're being added opportunistically, not in one batch.
- **Trigger for revisiting**: Any change to an untested page's visual layout, loading state, or navigation flow — do manual QA of that screen before commit (step 3 of [Pre-change / post-change checks](#pre-change--post-change-checks-flutter)), and add at least a smoke test for that page if feasible.

### 6. *(resolved — see Recently resolved above)*

### 7. Backend consistency work — out of scope for this repo

- **Scope**: `virtual-wardrobe-backend` has its own layering / naming debt (service-layer `db.query`, a route-layer violation in `analyze_instant`, dead job-era code). Tracked in that repo against its own `CLAUDE.md`.
- **Risk**: N/A here — no Flutter code involved.
- **Deferred reason**: The consistency refactor was explicitly scoped to the Flutter frontend only.
- **Trigger for revisiting**: A dedicated backend pass, driven from the backend repo — never from frontend work.

### 8. *(resolved — see Recently resolved above)*

### 9. *(resolved — see Recently resolved above)*

### 10. *(resolved — see Recently resolved above)*

### 11. Outfit temperature V2.2 — known limits

- **Scope**: see [Outfit temperature](#outfit-temperature-v2).
  - A transiently failed Daily generate is retried only by the user's pull, a revalidation or the next day; nothing automatic retries it.
  - A first load (provider build) that crosses midnight shows yesterday's plan briefly before the new day's.
  - The date is the device-local date; there is no timezone handling.
  - AI Styling still charges when the result is `outside` (left as a product recommendation).
  - The backend proposals on weather-driven refresh and band consistency are still awaiting approval.
  - Settings doesn't re-read the points balance itself; resume and the Points page do.
  - Real staging E2E has not been run with a dedicated test account. The 23 on-device acceptance checks passed.
- **Risk**: Low–medium. A user offline at first load sees the fallback until they pull.
- **Deferred reason**: V2.2 is frozen, and each item needs a product or backend decision.
- **Trigger for revisiting**: a V2.3 contract, a bug report about one of these, or a dedicated staging test account.

## Pre-change / post-change checks (Flutter)

Before committing any change under `lib/` or `test/`:

1. `flutter analyze` — zero issues.
2. `flutter test` — all passing; if you touched a service or data model with existing coverage in `test/services/` or `test/data/`, its tests must still pass, and a behavior change needs a matching test update, not just a passing run.
3. If you touched a page's visual layout, loading state, or navigation flow, manually run the app (`flutter run --dart-define-from-file=dart_defines/dev.json`) and exercise the changed screen. Automated coverage includes services, data models, providers/retry policy, several pages, and shared widgets, but render coverage is still incomplete (see [Migration debt register](#migration-debt-register-flutter) item 5), so analyzer + unit tests alone do not catch every UI regression.
4. If you added or changed a visual object, record the repository-wide search used to find existing Widgets and list every affected caller. Confirm that the result reuses the canonical Widget and does not introduce a near-duplicate.
5. A rename of a public method/class (service, provider, or otherwise) requires grepping the whole `lib/`/`test/` tree for the old name before considering the change done.

---

# Shared contract (both stacks)

- **Response envelope**: the backend's own REST endpoints return `BaseResponse[T]` (`success`, `message`, `data`, `error_code`). Direct third-party calls (e.g. Open-Meteo) and signed-URL PUTs to GCS are outside this envelope. For backend calls, `BaseService.decodeMap` handles 401 separately through the auth flow; for other non-2xx responses it safely parses `error_code`/`message` when present and throws `ApiException`, while malformed/non-JSON error bodies fall back without rethrowing parsing detail. On success it validates that the body is a JSON object, and individual services destructure `envelope['data']`. `data` is load-bearing at essentially every call site. Cross-cutting user-facing mappings for selected backend codes live in `api_error_text.dart`; feature-specific paths such as `MatchLookException` / `ClosetAnalysisException` may keep specialized decoding. Backend `message` is diagnostic/contextual data, not default UI copy. `success` is not currently relied on for ordinary branching, but it remains part of the backend contract. Do not change the envelope shape from either side without coordinating both repos in the same change.
- **Auth expiry**: backend unrecoverable 401 → Flutter's `AuthExpiredException` — see [Error handling (UI)](#error-handling-ui) above for the full flow, including the silent-refresh-and-retry step that happens first. Any backend change to when/how 401 is returned must be checked against this mapping.
- **Error codes**: the backend's `ErrorCode` enum is the intended full taxonomy; Flutter does not re-declare it as a parallel enum. Cross-cutting mappings belong in `api_error_text.dart`; a feature-specific code may be handled by that feature's established typed exception path. Do not duplicate the same `switch (errorCode)` across pages, and never display the backend `message` merely because a code is unknown — fall back to localized operation-specific copy. Note the backend's own 500 catch-all currently emits a literal `"INTERNAL_SERVER_ERROR"` that isn't itself an `ErrorCode` member — treat that value as a special case if it ever needs matching, not proof the enum is incomplete elsewhere.
