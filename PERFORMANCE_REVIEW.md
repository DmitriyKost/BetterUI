# Blizzard-native update review

## Scope and baseline

Work branch: `refactor/blizzard-native-updates`. `main` remains at `970dbe1`.
The existing uncommitted General Utility implementation was preserved separately
as `09ff86c`; performance comparisons below use that commit, not the older
`main` without the utility layout. Configuration defaults and saved-variable
formats were not changed by the performance commits.

Reviewed against Retail 12.1.5, build 70448, and the matching local Blizzard
FrameXML checkout. No new runtime dependency or production profiling loop was
introduced. Syntax and mocked call counts cannot establish secure execution or
rendering correctness inside WoW.

The supplied Numy's Addon Profiler baseline is:

| Metric | Supplied result |
| --- | ---: |
| Average CPU | 0.067 ms/tick |
| Boss average | 0.059 ms/tick |
| Total CPU | 8,575.981 ms |
| Application time | 0.60% |
| Reported peak | 1.914 ms |
| Over 1 / 5 / 10 / 50 ms | 410 / 32 / 4 / 0 |

There is **no comparable post-refactor in-game measurement**. In particular,
the reported peak and threshold counts need not describe the same aggregation
window. Neither FPS improvements nor a new CPU percentage are claimed.

## Confirmed findings and changes

### UnitFrames.lua — targeted compact styling

`CompactUnitFrame_SetUpFrame` in Blizzard's `CompactUnitFrame.lua` calls
`CompactUnitFrame_UpdateAll(frame)` synchronously after its setup function.
BetterUI observed both: the former queued `QueueApply()` for all legacy and
compact frames; the latter queued `QueueCompactFrame(frame)`. This could style
the same frame twice and restyle unrelated frames for a local setup change.

Removed the redundant **SetUpFrame hook**, retaining the existing **UpdateAll
hook** and its deferred, per-frame queue. Full applies still run for world/load,
settings, UI scale, player/party art changes and Edit Mode recovery. A pending
full apply absorbs targeted work; its traversal deduplicates aliases from the
global frame names, pending set, and raid container. Dynamic pending frames are
included rather than discarded. Combat and Edit Mode guards remain.

Structural work still runs when a real native setup/update resets it. Borders,
fonts, absorbs and cast-bar restoration are not assumed permanently valid just
because a frame was decorated once.

### CooldownManager.lua — distinguish settled refreshes from initialization

`QueueScan` previously scheduled the same 0, 0.2 and 1-second scan wave for
color edits and `CooldownViewerSettings.OnDataChanged` as for initial loading.
Blizzard's data-change callback synchronously rebinds/refreshes its item pools;
one next-tick scan observes the resulting layout without two more timed scans.

Settled data/color refreshes now use one coalesced next-tick scan. Loading,
feature initialization/settings application, world/spec/talent and structural
events retain the existing retry wave. A structural request arriving during a
queued settled scan escalates to initialization retries. Generation-based
disable cancellation remains. The finite two-second Edit Mode settle driver is
retained; no acquire-time hooks were added to secret-state-bearing item frames.

Cooldown/charge events already update only the independent combat-res tracker
in this baseline; they do not trigger full CDM scans. No change was needed there.

### HealthBar.lua — coalesced presentation updates and owned retries

`SetValue`, `SetMinMaxValues`, player health, max-health, aura and absorb events
could repeatedly run the same overlay queries, abbreviation, suppression and
three text assignments. They now request one next-tick `Update`. All event
responsibilities remain; unit events are registered for the player rather than
receiving and rejecting every unit's events in Lua. The final handler relies on
that native filter instead of comparing a potentially restricted unit token.

Disabled events now return instead of repeatedly restoring native HP text.
One bounded attachment ticker replaces a new ticker per failed event. Success
and disable cancel that owned ticker. Native health/power values and formatting
logic are not replaced. Initial enable still refreshes immediately.

### ActionBarBorderHider.lua / ActionBarMacroTextHider.lua

Every slot/layout/scale event previously created its own 0.3-second callback.
The modules now coalesce those callbacks while retaining the delayed native
settling behavior and every original lifecycle event.

`Apply` records the currently wanted regions, reapplies their cosmetic state,
and restores only regions no longer selected. It no longer restores all retained
regions before immediately hiding them again. Original snapshots survive until
deselection/disable, including old regions replaced by new native frames.

Queued events cannot reactivate an explicitly disabled modifier. Combat behavior
uses the same cosmetic-region setters as the original code; frame mutations,
bindings, paging, scripts and secure attributes are not added. A proposed new
combat deferral was removed during final review because it could delay native-art
suppression during paging. In-game combat-toggle validation is still required.

### Resource bars

* `ChiBar.lua`: ignore explicitly unrelated power tokens for power/max-power
  events. Keep Chi, missing/secret tokens, native update hooks and spec recovery.
* `ComboPointBar.lua`: likewise ignore unrelated Energy/Mana notifications,
  retaining combo-point updates and all charged-point notifications. Druid
  form/display-power and maximum-point responsibilities are preserved.
* `StaggerBar.lua`: the native PRD calls SetValue every rendered frame, while
  UnitStagger publishes server-confirmed samples. After the existing secrecy
  check, equal Stagger/max-health samples skip repeated formatting, status value
  setters and tint. Geometry/visibility/native-art reconciliation and data reads
  remain. Invalid/secret samples and restoration invalidate the cache.

### Other confirmed duplicate work

* `MythicPlusTweaks.lua`: spell-cooldown events refresh portal cooldown widgets
  without restyling stats, keystone borders or secure portal attributes. Spell
  knowledge/map/settings updates retain full refreshes; bag changes use
  `BAG_UPDATE_DELAYED`. Combat recovery still performs a full pending refresh.
* `DamageMeter.lua`: remove the second source-window row traversal already
  performed by `HookScrollBox`; pooling, row-setting hooks and size sync remain.
* `ObjectiveTracker.lua`: visit the main container once even when it is also in
  the manager registry. Native text/marker/visibility and layout hooks remain.
* `CharacterEquipmentAudit.lua`: hide its addon-owned driver when disabled so
  its OnUpdate does not execute at all. Hidden frames still receive events.
  Enabled 0.2-second visibility polling is unchanged.

## Mechanisms deliberately retained / remaining candidates

* **Unit-frame StatusBar and text mirrors:** setters forward Blizzard-processed
  values, including opaque secret values and interpolation, without queuing
  structural scans. Native compact bars already use direct visual styling.
  Directly resizing/reparenting the legacy native bars would require reworking
  secure geometry, masks, absorbs, text visibility and class/spec artwork.
  No equivalent safe replacement was established, so mirroring is retained.
* **Compact UpdateAll hook:** native UpdateAll resets absorb/health visuals.
  Removing it or observing only setup would miss subsequent resets. Its callback
  remains targeted and outside the native stack, not a new per-unit event engine.
* **PlayerCastBar.lua:** runtime cosmetics do run each active cast/channel frame.
  Native OnUpdate changes finish fills, colors, textures and glows after event
  processing; historical one-shot approaches produced visible flashes. A cached
  addon state alone would not detect those native resets. The driver stops when
  the cast and short post-stop window finish. The separate structural driver
  only checks dimensions for a bounded 1.25-second settle window. Both remain;
  changing them needs controlled in-game ordering/rendering evidence.
* **Stagger/Chi/combo native hooks:** native PRD visibility and power mechanics
  remain the authority. No raw-value comparison was introduced before secrecy
  checks. Native art enforcement is a possible further hotspot, not removed on
  the assumption that Blizzard never reapplies it.
* **Equipment visibility polling:** direct character/inspect/container hooks
  previously caused combat Escape/UIPanel taint. Replacing safe polling solely
  to reduce timer counts is not justified. Refresh requests already coalesce.
* **BetterBlizzPlatesCompat.lua:** its existing per-visible-cast-bar OnUpdate
  preserves the interrupted-color override after BBP's animation passes. No
  documented equivalent lifecycle callback was established. Left unchanged.
* **Performance.lua:** configurable FPS/latency polling is intrinsic to the
  display; it already caches rendered text and stops its ticker when disabled
  or when no metrics are selected.
* **RoguePoisonReminder.lua:** Rogue-only 10-second polling catches the
  time-based five-minute warning threshold without an aura event; secure-button
  and combat deferrals remain. A replacement needs expiry/secret-aura evidence.
* **SpellHistory.lua:** already has one cancellable expiration timer, not a
  recurring poll. Player initiation/success correlation remains unchanged.
* **PlayerAuraBlacklist.lua:** native CustomAuraContainer handles debuff
  filtering. Existing coalescing and restriction/Edit Mode events are needed;
  indexed aura restrictions make speculative callback replacements unsafe.
* **BossAbilities / SocialFriends / TotemFrame / secondary ratings:** focused
  native acquisition/display hooks or coalesced layout notifications; no
  demonstrated high-frequency redundant global scan requiring a rewrite.
* **ActionBarClickThrough.lua:** already coalesces delayed work and defers combat
  mutation. Its restore/reapply path affects mouse interaction, so it was not
  changed merely to match the cosmetic-only action-bar modules.
* **MerchantAssistant / statue removal:** user interaction/login/settings-driven
  work, with no ongoing frame scan needing a performance rewrite.
* **Core/settings:** some checkboxes reapply feature settings and notify listeners.
  This is UI-time work shared across different module contracts. No broad
  interface change was made to chase a negligible startup/settings-only saving.

## Verification and measured scope

Run from this repository with Lua 5.1 and Git available:

```sh
luac -p *.lua
lua tests/native_updates_regression.lua
git diff --check
```

The test executes production functions in mock frame/event environments against
the preserved baseline. It asserts callback/setter counts and relevant retained
state; it does not emulate WoW taint or render a UI. Results for synthetic
coalescing windows (not a representative gameplay event distribution):

| Case | Baseline → refactor |
| --- | --- |
| 20 compact setups, same frame | legacy sweeps 1 → 0; target styles 2 → 1 |
| Settled CDM request burst | scans 3 → 1; initialization retries still 3 |
| 20 groups of HP setters + health/absorb events | overlay updates 80 → 1 |
| 8 failed HP attachment events | retry tickers 8 → 1; cancelled on disable |
| 20 action slot events, each cosmetic module | delayed callbacks 20 → 1; region writes 40 → 1 |
| 20 unrelated energy events, Chi/combo | display refreshes 20 → 0 |
| 20 unchanged public Stagger samples | data redraws 20 → 1 |
| Damage-detail existing rows | traversals 2 → 1 |
| Objective root in global and manager registry | header style visits 2 → 1 |
| Portal cooldown event, four icons | full icon refreshes 4 → 0; cooldown refreshes remain 4 |

Tests also cover scan cancellation/escalation, pending/full compact-pass merging,
power-token secrecy fallback, Stagger restriction/max-health changes, action-bar
deselection, disabled events and retained combat cosmetics. Existing local focused checks
for General Utility and empty-tracker Edit Mode visibility also passed.

Expected benefits are fewer redundant callbacks/setters and cleaner ownership of
attachment timers. Loading retries are deliberately not counted as steady-state
CPU savings. The equipment-driver change only saves disabled-feature callbacks.

## Manual WoW regression checklist

- [ ] Initial login and `/reload`, with modules enabled and disabled; no errors.
- [ ] Toggle affected modules and each action-bar selection in and out of combat;
      existing deferrals/restore complete correctly and saved choices persist.
- [ ] Edit Mode enter/exit/save/cancel, UI scale, dimensions and empty tracker;
      compact preview frames and post-exit styling remain correct.
- [ ] Party/raid/arena join/leave, pets, frame reuse and layout/profile changes;
      names, HP/power, dispel overlays, shields and heal absorbs remain correct.
- [ ] Continuous combat: values/absorbs/max health update, World Map closes with
      Escape, bags and character/inspect frames behave normally.
- [ ] Normal casts, channels, movement interruption, non-interruptible channels,
      empowered casts and finish/fade visuals; castbar appearance unchanged.
- [ ] CDM load/login/spec/talent changes, reorder tracked buffs, change bar colors,
      Edit Mode size changes and hidden-viewer recovery; no stale HotJS/PI/Hit Combo.
- [ ] General Utility dragging/locking, size/spacing sliders, BL states, CR charges
      and raid/key transitions; no state/ticker left behind after disable.
- [ ] Action bars: slot/macro changes, paging, bindings, stance/vehicle changes,
      deselection/restoration and default Blizzard recreation/reset behavior.
- [ ] Monk Stagger/Chi, Rogue and Druid combo points, charged points and form/spec
      changes; correct values after aura restrictions lift.
- [ ] Damage Meter primary/secondary/detail windows, styles, font/text scale,
      background opacity, minimize and disable restoration.
- [ ] Mythic+ window: portal clicks/cooldowns, map scores, keystone change during
      bag activity and return from combat; no stale enabled/disabled visuals.
- [ ] BetterBlizzPlates target/focus/class/NPC and interrupt-helper behavior;
      third-party font/action-bar styling and native interaction remain compatible.
- [ ] Reprofile comparable gameplay with the same Numy settings, module flags,
      class/spec/group/activity. Separate load/login/Edit Mode from steady-state
      combat. Compare averages, totals, durations and counts using like windows.

## Performance commits

* `42702da` — targeted compact updates and traversal deduplication.
* `9712cdb` — one settled CDM scan, retaining initialization recovery.
* `4260395` — coalesced HP overlays and bounded owned attachment retry.
* `391cfa6` — batched action-bar cosmetics and selective restoration.
* `e596b4b` — relevant-power filtering and public Stagger-sample deduplication.
* `96e310f` — targeted portal cooldown and batched bag updates.
* `2f14933` — duplicate visual traversals and disabled equipment driver.
* `30de187` — retain original action-bar combat cosmetic timing during final review.
* `5c9289b` — reproducible development-only regression checks and this report.
* `d1b3d65` — rely on native player-event filtering rather than re-testing unit tokens.

The final review additionally preserves action-bar combat cosmetic timing rather
than imposing a new post-combat deferral.

`09ff86c` is the separate pre-existing feature baseline, not a performance claim.
The test/report artifacts are excluded from addon packaging. Later documentation
updates only clarify the completed review and verification.
