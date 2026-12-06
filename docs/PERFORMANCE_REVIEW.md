# BetterUI performance reviews

## Energy Color Gradient: incremental operation-count assessment

`lua tests/energy_color_gradient_regression.lua .` runs the real personal-resource
styling and bottom-row mirror together. The baseline is the same update workload
with the new option disabled. One necessary `UpdatePower` post-observer is installed
only on first opt-in; all mirror work uses its existing SetValue/SetStatusBarColor
hooks. No gradient events, timers, polling, frames or per-update Lua tables are
introduced. A single lazy linear ColorCurve is reused, including after toggling.
UnitPowerPercent receives the curve as its fourth argument, performing evaluation
inside the native query. Its returned ColorMixin is unpacked only for rendering;
that native return object is required by the supported secret-safe API. The earlier
EvaluateUnpacked(secretPercent) attempt failed live because that argument is only
allowed during untainted execution. Restricted components are not compared.

| Workload (100 native updates) | Baseline gradient work | Enabled incremental work |
| --- | --- | --- |
| Disabled, including after a previous opt-in | 0 | 0 queries/evaluations/writes |
| Hidden PRD or hidden/alpha-zero bottom row, after one-time tint restoration | 0 | 0 queries/evaluations/writes |
| Visible changed/restricted Energy, native or repositioned | 0 | 100 native curve queries + 100 returned colors + 100 texture writes |
| Repeated identical readable color | 0 | 100 native curve queries; 0 texture writes |
| Changing readable percent within native-color plateau | 0 | one native curve query per power update; 0 redundant writes |

The visible cost is one visibility/type eligibility check and a percentage query
per native Energy update. Hidden source plus visible mirror evaluates only once,
not twice. Secret samples cannot safely participate in Lua equality caches, so
each eligible native update requires evaluation/rendering; public repeated colors
are deduplicated. No extra raw-percent query is added just to maintain an optional
public-percentage cache. Gradient writes target textures, not SetStatusBarColor,
so they do not trigger another mirror sync. Repeated full mirror refreshes also
avoid copying unchanged native color; the preexisting duplicate initial value/range
copy was removed from that same synchronization path.

The fixture counts no extra synchronization calls, frames or queued work in the
hot workload, and covers palette interpolation, native plateau, texture replacement,
latest-native-color restoration, combat, spec/resource transitions and disabled
cleanup. These are synthetic call counts, not measured in-game CPU/ms/frame or
evidence about native C++ allocation cost. Live CPU and visual validation remain
pending; no profiling timers or probes are retained in runtime code.

## 2026-11-26: current Dancingblade audit

Only the latest three `Dancingblade-Shadowsong` challenge-mode snapshots were
used. The SavedVariables file was last written at 18:45:16 +0300 on November 26.
The profiler appends snapshots chronologically, but stores uptime rather than a
wall-clock date for each run; exact individual run dates and BetterUI revisions
cannot be recovered from these records. No older-character baseline is used.

| Run | Recorded time | Frames | BetterUI ms/frame |
| --- | ---: | ---: | ---: |
| Murder Row +12, not completed | 628.3 s | 53,025 | 0.2771 |
| Kings' Rest +12, completed | 1,273.5 s | 124,761 | 0.2292 |
| Voidscar Arena +12, completed | 1,120.1 s | 107,933 | 0.2343 |
| **Weighted total** | **50.4 min** | **285,719** | **0.2400** |

Threshold-counter deltas total 402 frames over 5 ms, 60 over 10 ms, one over
50 ms and none over 100 ms. Sampled peaks conflict with some threshold counters,
so they are not used as complete maximum measurements. These are dungeon
recordings, **not an idle capture or a post-change measurement**. They cannot
attribute a spike to a specific BetterUI module or establish a memory leak.

### Reproduced reductions

Tests count actual calls through the runtime functions, not assumed FPS gains.
The hover case runs at 60 FPS with the existing ~12 Hz hover scan:

| Work | Before | After |
| --- | ---: | ---: |
| Always-revealed player-frame mouse tests per second | 24 | 0 |
| Same unit appearing in fade/hit lists: mouse tests per scan | 2 | 1 |
| Stable, quantized partial-opacity alpha writes per second | 12 | 0 |
| Alpha reads for that stable frame per second | 24 | 12 |
| CDM pool traversals during 20 coverage-only updates | 20 | 0 |
| Coverage callbacks from 20 unrelated public death events | 20 | 0 |

`Core/MouseoverFrames.lua` skips hit testing when reveal is already forced, checks
overlapping hit/fade targets once and retains the actual stored alpha instead of
repeatedly submitting an equivalent quantized value. Native alpha changes are
still detected. Fade timing, ready checks, linked groups, secret-value handling
and restoration remain covered.

`Modules/ClassFeatures/BleedCoverageIcons.lua` separates count repainting from discovery/layout. Only
attached labels update when counts change. Native viewer data/acquisition,
cooldown-ID assignment and combat-exit events still handle pooling, missing or
late countdowns, specialization changes and retrying deferred allocations.
`Modules/ClassFeatures/BleedPrediction.lua` ignores deaths that affect neither a current identity nor
a retained prediction; tracked deaths still clear coverage and notify listeners.

### Retained recurring work and limits

- Hover discovery remains at 0.5 s, with 0.08 s hit scans and per-frame active
  fades. Late windows, utility groups and recycled raid members need recovery.
- Equipment visibility detection remains at 0.2 s. Prior native-frame script
  hooks caused taint; no such hooks were reintroduced to remove this poll.
- Performance Monitor remains at the saved 0.5 s sampling interval.
- Player cast cosmetics run only during active casts/bounded settling; attached
  enemy countdowns update while their native cast bars are visible.
- Skyriding has no update script on foot and rejects cooldown/charge events
  while hidden. Prediction expiry uses one owned timer, and retained GUID
  predictions are pruned on expiry/death/reset. No unbounded leak was established
  in these inspected paths; frame-memory and allocation growth need live data.

Live follow-up: compare the same idle scene and similar Dancingblade pulls after
reload, checking hover responsiveness, native alpha refreshes, ready checks,
Garrote/Rupture labels after respec, and retained predictions. Do not interpret
the synthetic call reductions as an already measured reduction in CPU percent.

## Follow-up: CDM / Outlaw city cost

The reported post-reload city reading remained around 0.8–1%. Its module source
is not established by the aggregate meter. Two additional call-count reductions
were reproduced before modification:

- Square styling formerly scanned four viewer pools when any one icon's native
  coordinates changed. Cosmetic setters now dirty only that item. Twenty separate
  repair bursts avoid **80 pool traversals** and restyle **20 rather than 80 icons**
  in the four-viewer fixture. Native acquisitions, enable and lifecycle recovery
  still request full scans; combat corrections retain their prior deferral.
- Tricks formerly reread the same ability state per display for every global
  cooldown event. Twenty events with CDM and Custom Utility copies now coalesce
  into **one native cooldown query**, with a snapshot shared across the copies.
  Aura rendering remains native; the talent-specific cooldown source, protected
  deferral, private booleans and post-redirection handoff remain covered.

Temporary `/buicdmperf [5–120 seconds]` diagnostics (default 30) allow module-level
investigation without the global `scriptProfile` CVar. Registration only stores
getter/setter references. While inactive, originals remain untouched and no
capture timer or wrappers execute. A capture temporarily wraps registered addon
callbacks, then restores originals automatically, preserving newer callbacks if
normal lifecycle code replaces one during capture. `/buicdmperf stop` also stops
and reports. Nested self times exclude measured child time; inclusive columns
must not be added together. Timing includes instrumentation overhead, and the
registered paths do not cover every hook, native aura renderer or C++ animation.

Covered paths include CDM scans/proc styling, RTB/Opportunity attachment, square
styling/scans, row alignment, Custom Utility refresh/slots, Tricks scans/cooldowns,
Bloodlust/battle-res refresh and hover updates. First capture: reload, let startup
settle, stay in the city with settings closed, run `/buicdmperf` and retain the
printed results. Remove temporary probe registration/command after isolation.

### Live city capture: hover dominates the measured paths

The author's first 30-second city capture reported:

| Callback | Calls/s | Self ms/s | Inclusive ms/s | Largest call |
| --- | ---: | ---: | ---: | ---: |
| Hover update | 106.8 | 8.508 | 8.508 | 1.738 ms |
| Custom Utility slots | 0.6 | 0.010 | 0.010 | 0.033 ms |
| Bloodlust refresh | 0.1 | 0.003 | 0.003 | 0.038 ms |
| Custom Utility refresh | 0.1 | 0.002 | 0.012 | 0.195 ms |
| Battle res refresh | 0.1 | 0.001 | 0.001 | 0.010 ms |
| Tricks cooldown | 0.1 | rounded 0.000 | rounded 0.000 | 0.006 ms |

Hover represented approximately 99.8% of the reported self time. Its 8.508 ms/s
is 0.8508% of elapsed time, close to the observed city reading. This attributes
the dominant *captured* idle work to hover, not RTB/Opportunity/CDM scans. It does
not account for all unregistered hooks or native rendering, and timing includes
the temporary capture's overhead.

The full hover updater previously ran at render FPS even when every rule had
settled. It now runs only at the existing 0.08-second scan cadence while idle,
or every frame during an active fade. A cached earliest grace deadline wakes
fades between scans without adding timers or reducing responsiveness. The
120-FPS regression reproduces **120 -> 12 full updates/s** for a settled scene,
and checks that short grace periods and active fades still advance per frame.
Ready-check event refreshes, native-alpha recovery and discovery are retained.

Two extra temporary probes (`Hover discovery` and `Hover alpha`) break down the
remaining work. Compare **Hover update inclusive time** with the original 8.508
ms/s, not its new self column after measured child time is excluded. A second
live capture after reload is required before claiming CPU savings.

The second city capture had 18.2 full updates/s, but **10.009 ms/s inclusive**:
5.845 self, 2.747 in 1,522 alpha calls/s, and 1.417 in 38 discovery calls/s.
It did not establish a CPU improvement; the newly instrumented child callbacks
also add overhead, so the timing difference is not a clean regression measure.
The excess alpha traffic motivated a second reduction:

- Reuse visibility results from the same hover scan instead of processing
  hidden unit frames/effects again. Hidden states are still primed once and on
  opacity transitions, so setter observers already know the current policy.
- Skip stable full-opacity maintenance: no fade is being imposed, so native
  alpha is allowed to change. Capture any unscanned native change on restoration
  rather than overwriting it with an old baseline.
- Skip stable inherited-highlight maintenance; its guarded native setter hook
  enforces inheritance immediately. Ready-check effects retain their own native
  setter observers and receive policy changes, rather than changing strategies.

Tests assert zero alpha-handler calls for hidden-settled and fully revealed
fixtures, safe reappearance after a hidden native-alpha change, and preservation
of native alpha on disable. Per-frame fades and delayed wakeups still pass.
Another identical live capture remains necessary; discovery was not removed or
slowed and no new region hooks or timers were introduced for these reductions.

The third capture included ordinary hovering (as had the previous captures):
hover 16.4 calls/s, 4.710 self / **7.283 inclusive ms/s**, max 2.473 ms;
alpha **433.3 calls/s**, 1.136 ms/s; discovery 37.3 calls/s, 1.437 ms/s.
This is approximately 27% less observed inclusive time and 72% fewer alpha calls
than capture two, but not an identical-input A/B measurement. Active fades explain
updates above the idle scan cadence. The largest single call did not improve.

A further fixture exposed repeated visibility queries for all 40 members of a
hidden raid container. Discovery already verifies ancestry while deduplicating
fade roots; the resolver now retains those relationships in addon-owned tables.
Each scan memoizes visibility: a known hidden ancestor makes its descendants
invisible without additional native visibility/forbidden checks. Hit-only
descendants are linked only after a public `IsDescendantOf` result, not assumed
from their anchors. Standalone cast bars and outlying hover areas remain separate.
Relationships rebuild at the unchanged discovery cadence. A 40-member hidden
fixture now makes zero child-visibility queries, and resumes child hit tests and
hover reveal as soon as the container becomes visible at the next regular scan.
Runtime/editor, ready-check, restoration and callback-capture regressions pass;
the next live capture is still needed to establish the actual additional saving.

The fourth capture (normal hovering) reported 19.9 updates/s, **7.720 inclusive
ms/s**, with 38.7 discovery calls/s (1.515 ms/s) and 485.3 alpha calls/s
(1.174 ms/s). This remains broadly similar to capture three rather than proving
another improvement. Bloodlust refresh was the only other reported active path.

The next diagnostic breakdown follows **actual configured rules**, not fixed
chat/unit/action-bar categories. A probe provider snapshots the current compiled
rules only when `/buicdmperf` starts, with one `Hover Group N [members]` row per
linked group and one `Hover Ungrouped key` row per independent rule. Mixed groups
stay mixed; one all-frame group produces one rule row. Existing discovery/alpha
rows remain nested breakdowns. No configuration changes or regrouping are needed.
Providers register once; settings/spec rebuilds do not accumulate registrations
or retain old rules between captures. Tests cover mixed groups, runtime dispatch,
snapshot timing, bounded registration, reporting and restoration. These are
temporary diagnostics to remove after identifying the remaining cost.

### Forced-visible and inapplicable rules

The 120-second combat capture reported hover 7.747 inclusive ms/s (max 2.469
ms), including raid 2.181, chat 2.139 and party 1.294 ms/s. Rule rows cover all
maintenance, not just mouse tests: forced-visible rules still ran discovery and
traversed their cached frames, and out-of-scope raid rules still found reserved
frames. No captured callback exceeded 2.5 ms; native per-frame >10 ms counter
deltas were not captured for that window, so spike attribution remains open.

Forced-visible rules now release their alpha ownership once through the existing
cleanup pass and bypass discovery/hit/alpha work. They reacquire on the next
regular scan after the visibility override ends. Raid eligibility uses Blizzard's
read-only `ShouldShowRaidFrames()` (including its arena/Edit Mode handling), not
an assumption based solely on instance type. Explicit false parks a raid-only
rule or excludes the raid member of a mixed group; unavailable/restricted results
retain conservative discovery. The existing eligibility scan remains, so a
parked rule can still appear as a near-zero guard row in captures.

Tests verify zero discovery/alpha calls for always-visible and out-of-scope raid
rules, recovery without waiting for the slower discovery cadence, mixed-group
continuation, native-opacity restoration, ready-check results and Edit Mode
reveal behavior. Actual combat cost after this change still needs live capture.

## Historical Blizzard-native update review

### Scope and baseline

Work branch: `refactor/blizzard-native-updates`. `main` remains at `5cdef4d`.
The existing uncommitted General Utility implementation was preserved separately
as `ae1019b`; performance comparisons below use that commit, not the older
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

### Modules/UnitFrames/UnitFrames.lua — targeted compact styling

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

### Modules/Cooldowns/CooldownManager.lua — distinguish settled refreshes from initialization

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

### Retired legacy player HP overlay

The standalone overlay was optimized during this audit, then removed during
2.1 release scope cleanup. Its old synthetic fixtures are no longer maintained.
Current player text and absorb presentation belong to `Modules/UnitFrames/UnitFrames.lua`.

### Modules/ActionBars/ActionBarBorderHider.lua / Modules/ActionBars/ActionBarMacroTextHider.lua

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

* `Modules/Resources/ClassResourceBars.lua`: the shared Chi/Combo engine ignores explicitly
  unrelated power tokens while retaining missing/secret tokens, native update
  hooks, charged points, and form/spec recovery.
* `Modules/ClassFeatures/StaggerBar.lua`: the native PRD calls SetValue every rendered frame, while
  UnitStagger publishes server-confirmed samples. After the existing secrecy
  check, equal Stagger/max-health samples skip repeated formatting, status value
  setters and tint. Geometry/visibility/native-art reconciliation and data reads
  remain. Invalid/secret samples and restoration invalidate the cache.

### Other confirmed duplicate work

* `Modules/MythicPlus/MythicPlusTweaks.lua`: spell-cooldown events refresh portal cooldown widgets
  without restyling stats, keystone borders or secure portal attributes. Spell
  knowledge/map/settings updates retain full refreshes; bag changes use
  `BAG_UPDATE_DELAYED`. Combat recovery still performs a full pending refresh.
* `Modules/Combat/DamageMeter.lua`: remove the second source-window row traversal already
  performed by `HookScrollBox`; pooling, row-setting hooks and size sync remain.
* `Modules/MythicPlus/ObjectiveTracker.lua`: visit the main container once even when it is also in
  the manager registry. Native text/marker/visibility and layout hooks remain.
* `Modules/Character/CharacterEquipmentAudit.lua`: hide its addon-owned driver when disabled so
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
* **Modules/CastBars/PlayerCastBar.lua:** runtime cosmetics do run each active cast/channel frame.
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
* **BBP cast-color patch (now retired):** the original review retained its
  per-visible-cast-bar OnUpdate to preserve the interrupt color after BBP's
  animation passes. Subsequently removed for release at the author's request;
  read-only unit-frame palette inheritance remains independent and supported.
* **Core/Performance.lua:** configurable FPS/latency polling is intrinsic to the
  display; it already caches rendered text and stops its ticker when disabled
  or when no metrics are selected.
* **Modules/Reminders/RoguePoisonReminder.lua:** Rogue-only 10-second polling catches the
  time-based five-minute warning threshold without an aura event; secure-button
  and combat deferrals remain. A replacement needs expiry/secret-aura evidence.
* **Modules/Combat/SpellHistory.lua:** already has one cancellable expiration timer, not a
  recurring poll. Player initiation/success correlation remains unchanged.
* **Modules/Auras/PlayerAuraBlacklist.lua:** native CustomAuraContainer handles debuff
  filtering. Existing coalescing and restriction/Edit Mode events are needed;
  indexed aura restrictions make speculative callback replacements unsafe.
* **BossAbilities / SocialFriends / TotemFrame / secondary ratings:** focused
  native acquisition/display hooks or coalesced layout notifications; no
  demonstrated high-frequency redundant global scan requiring a rewrite.
* **Modules/ActionBars/ActionBarClickThrough.lua:** already coalesces delayed work and defers combat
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

* `37f99c6` — targeted compact updates and traversal deduplication.
* `8e66d31` — one settled CDM scan, retaining initialization recovery.
* `a47931b` — coalesced HP overlays and bounded owned attachment retry.
* `4163cc9` — batched action-bar cosmetics and selective restoration.
* `d1e62f6` — relevant-power filtering and public Stagger-sample deduplication.
* `a0a1fd0` — targeted portal cooldown and batched bag updates.
* `6d7f284` — duplicate visual traversals and disabled equipment driver.
* `0ea044e` — retain original action-bar combat cosmetic timing during final review.
* `4aee5a4` — reproducible development-only regression checks and this report.
* `4ccbd66` — rely on native player-event filtering rather than re-testing unit tokens.

The final review additionally preserves action-bar combat cosmetic timing rather
than imposing a new post-combat deferral.

`ae1019b` is the separate pre-existing feature baseline, not a performance claim.
The test/report artifacts are excluded from addon packaging. Later documentation
updates only clarify the completed review and verification.
