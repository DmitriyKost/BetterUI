# BetterUI repository guide

## Runtime and scope

BetterUI is a Retail WoW addon. `BetterUI.toc` is the load-order/dependency and
SavedVariables contract; don't infer the installed client build from its interface
number. Rogue/Monk have the strongest live coverage; other class resources remain
experimental. Forever is a separately parked port/installation, not this runtime.

For WoW security/rendering work, use the `wow-addon-lua` skill under
`.opencode/skills/`. For CPU/spike/leak work, use `wow-addon-performance`. Both use
portable Agent Skills metadata; project conventions stay here. The skill entry
points link to optional references rather than requiring the whole library.

The local Blizzard source checkout is `/home/dkost/some_code/wow-ui-source`.
Check its revision against the installed `.build.info` before relying on it;
update the existing clean checkout with `git pull --ff-only` instead of recloning.

## Architecture boundaries

- Runtime infrastructure, settings, shared media and configuration sharing live
  in `Core/`. Gameplay/presentation implementations live in two-level functional
  domains under `Modules/`; class-specific implementations share `ClassFeatures/`
  rather than adding another class/spec directory level. File placement does not
  determine execution order: `BetterUI.toc` remains the sole runtime loader.
  Public features, technical reviews and validation records live in `docs/`;
  standalone fixtures and build/media tools stay in `tests/` and `tools/`.
- `Core/Core.lua` registers `NS.Features` lifecycle and routes `NS.DB`/`BetterUIDB`
  through a metatable to account, character, and specialization storage. Read
  effective settings via normal field access, not `rawget`/`pairs` on the facade.
  Raw access is appropriate only for explicitly account-owned backing data.
- `BetterUIDB` is account storage; `BetterUICharDB` owns character settings.
  Preparation, Talent Reminders, and Custom Utility have spec profiles seeded
  once from frozen legacy defaults. Preserve nil-only defaults and explicit false.
- `Modules/EditMode/AddonEditMode.lua` owns shared editing sessions, transactions,
  selections, controls, advanced handoff and combat resume. Its sibling pilots and
  reminder adapters adapt modules; module code owns gameplay rendering.
  Reminder previews are plain non-secure proxies, not fake actionable reminders.
- `Core/ConfigSharing.lua` is the appearance allowlist/codec. `Modules/EditMode/EditModeProfiles.lua`
  binds it to native layouts with a separate positive compatible-enable list.
  Group presentation copies by display order; spells/items, glow rules, reminder
  rules and consumables remain destination-owned. Same-class enable buckets must
  survive saves from another class; absence from a profile doesn't disable locals.
- `Core/Settings.lua`, Custom Utility's manager, and other configuration windows are
  out-of-combat only: reject before creating controls, close/cancel focus/drag on
  combat entry, never auto-reopen. View listeners stop on hide; queued work checks
  visibility/combat again. Live tracking must not depend on an open settings view.
- Edit Mode handles are different: they may resume after combat **only if native
  Edit Mode remains active**, without reopening a popup or resuming a drag.
  Native layout lookup must handle presets and temporarily stale selection data.

## Safeguards from actual regressions

- Store addon state externally to Blizzard frames. Do not write native control
  fields such as cast-bar `playCastFX`: this caused secret-value taint. Keep
  cosmetic mutation separate from native frame/layout state.
- Advanced Edit Mode handoff must not call native hide/lock/show lifecycle methods:
  they write native lock state and rebuild compact-party previews, exposing later
  secret-health comparisons to addon execution. Suppress selection presentation
  only; discover systems through the public lookup, not the protected registry.
- `Modules/MythicPlus/ObjectiveTracker.lua` must not invoke native `BeginLayout`, `LayoutBlock`, or
  dirty/update methods to inject a preview. Those calls entered restricted aura
  code. Use only existing geometry and addon-owned presentation.
  Weighted enemy-forces `quantityString` can contain raw counts with a `%` suffix;
  the accepted parser uses current force / total force, not that text as percent.
- Chat disable saves the preference and reloads immediately. Do not restore
  native chat fonts live: it caused a fatal native recursion/hang. Reporting chat
  senders still has an **unresolved** BetterUI-attributed secret `lineID` failure;
  don't label it fixed by unrelated font changes. Don't manufacture reports for
  reproduction or request `/console taintLog 2` (known client instability).
- Talent reminders must not open Talents through addon callbacks, wrappers, or
  `RunBinding`. That path caused action-button taint; point users to their native
  shortcut instead. A `securecallfunction` wrapper did not fix it.
- Keep the equipment visibility poll until a safer lifecycle path is proven.
  Reintroducing native UIPanel/container script hooks regresses combat Escape.
- PRD activation must not force-reveal native-hidden bars on routine login or
  refresh. Native PRD remains positioning authority; attached resources share
  stable geometry across specs. Don't zero native power height to hide a row.
- Battle-res and similar displays need group/raid visibility checks, not only solo
  mocks. Rune readiness uses individual `GetRuneCooldown`, not aggregate power.
- Native aura exports can forbid whole subtrees; keep later controls outside.
  Never traverse forbidden aura tables, infer restricted state via widgets, or
  pass `nil` to an aura container's `SetUnit`.
- Rendering experiments should return to the last accepted appearance when a
  mismatch appears. Avoid piling on compensating masks/geometry guesses.

## Verification and packaging

See `tests/AGENTS.md` for test commands, model limitations and suite selection.
Live evidence belongs in the existing validation docs:
`docs/ROGUE_MONK_RELEASE_VALIDATION.md`, `docs/CHAT_POPOUT_VALIDATION.md`,
`docs/ADDON_EDIT_MODE_VALIDATION.md`, `docs/EDIT_MODE_PROFILES_VALIDATION.md`.
Record only what the user actually confirmed, leaving rare/untested cases open.
Profiling findings and retained mechanisms live in `docs/PERFORMANCE_REVIEW.md`.

New runtime files need TOC ordering and a full client restart for live validation.
Use a full restart for manifest changes and cached media tests; don't treat a disk
TOC edit plus `/reload` as proof that the process loaded an isolation build.

Keep agent instructions, skills, tests, tools and diagnostics out of release ZIPs
per `.pkgmeta`; retain `LICENSE`, `ASSETS.md`, and required sound attribution.
`Smooth.tga` is independently generated by `tools/generate_smooth_texture.py`.
Textures/icons at the addon root and audio under `Sounds/` deliberately retain
their locations: runtime references, persisted appearance paths and the external
LibSharedMedia registration depend on them. Lua source directory moves do not
change those media paths or the registered name **BetterUI Smooth**.
Do not reintroduce unlicensed third-party artwork or copy neighboring addon code.
BBP/Platynator palette adapters read saved configuration, not nameplate frames or
external source patches. Release/tag/push and version bumps are separate actions,
not implied by a request for a local commit/merge.
