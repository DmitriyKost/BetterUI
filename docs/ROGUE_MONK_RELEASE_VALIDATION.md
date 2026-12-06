# v2.1 Rogue/Monk live release validation

Rogue and Monk are this release's validation targets. These are **manual,
initially unchecked** gameplay checks, not claims that the automated suite proves
native rendering or combat safety. Record the client build, spec, relevant
talents, enabled BetterUI features and any other UI addons for each test session.

## Confirmed in the author's setup

These confirmations cover the reported behavior, not every checkbox below.

- Subtlety considered ready; Ancient Arts persistent glow works.
- Assassination Envenom bar works; bleed coverage/model presentation accepted.
- RTB cast-triggered glow works after correcting the live cast ID to 1214909.
- Tricks cooldown handoff works after selecting the correct talent variant.
- Liquid Luster's untimed stack icon plus parent-buff duration works.
- Target/Focus aura tooltip input-layer correction works.
- Mistweaver compact cast-above-Mana layout works.
- Pull countdown/final-five audio works; custom intro sounds and their controls
  have been removed at the author's request.

### Latest Outlaw gameplay confirmation

Author explicitly confirmed the following after the Outlaw testing checklist:

- [x] RTB outcomes/glow/sound, including the combat-reset replay correction.
- [x] Opportunity six-stack glow and consumption behavior.
- [x] Tricks behavior, including the restored So Tricky gold sweep and cooldown handoff.
- [x] Charged-spell sweep readability and ready/empty-charge presentation in Outlaw.
- [x] Poison reminder preparation versus active-key thresholds.
- [x] Hover behavior, including the party selection-highlight correction.
- [x] Target/Focus aura presentation, filtering and tooltip behavior.

These are confirmations in the current Outlaw setup. Monk-specific charge
behavior, every frame/instance combination, and the separate lifecycle checks
below are not inferred from this report.

Subsequent author confirmation: **all Outlaw-related and general features work
correctly in normal play**. This includes the remaining Blade Flurry, Spell
History, potion and routine settings/resource checks in that setup. Keep the
explicit packaging/upgrade tests separate.

### Latest charge and Monk gameplay confirmation

Author confirmed the larger cyan charge counts work, followed by confirmation
that the proposed Monk checks pass: WW Chi/Energy/cast/Hit Combo/HotJS; Brewmaster
Stagger/Energy/cast placement and Purifying Brew charge shading; MW compact
Mana/cast placement and Soothing Mist/Vivify transitions; three-spec switching;
full-resource reload/party join; combat resource/label behavior; Edit Mode
placement/preview cleanup; and settings combat closure/open blocking.

This confirms the described gameplay checks, not unmentioned toggle-off modes,
empowered spells on other classes, or upgrade/package validation.

## Shared checks on both classes

- [ ] Full restart and `/reload` with enabled features and no new Lua errors.
- [x] Enter/leave combat; resource values, labels and visibility remain correct.
- [x] Full power on reload, party join, and hover: no disabled `100%` label returns.
- [x] No native full-power flash behind the styled power bar.
- [x] Settings refuse combat opens and close on combat entry.
- [x] Edit Mode enter/exit/save restores configured placement and preview cleanup.
- [ ] Primary-power replacement hides only duplicate Player-frame power and restores it when disabled/hidden.
- [ ] Square icons: cooldown/recharge swipes, range shading, charge labels and timers stay inside/above borders.
- [ ] Custom Utility cooldowns match native action buttons, including Shiv and multi-charge abilities.
- [ ] Target/Focus aura sizes, own/important/CC filtering, removable highlights,
  stack counts and empty-target cleanup work in combat and after target switches.
  Outlaw confirmed; cross-class coverage remains pending.
- [ ] Appearance choices survive reload/profile copying without copying private tracked spells or enabling unrelated features.
- [ ] Stance-bar hiding/restoration works through combat, Edit Mode and native stance keybindings.

## Rogue

- [ ] Confirm targeted square-icon repair after pool/spec/layout changes and
  Tricks armed → redirection → cooldown handoff after cooldown coalescing.
- [ ] Finish city CPU isolation with `/buicdmperf`; remove temporary callback
  capture and probe registrations before release once the source is established.

- [ ] Platynator palette: Target/Focus and their target strips match the saved
  custom base NPC palette across caster/melee/boss/miniboss, tapping and instance
  transitions. Player/own-pet class colors stay unchanged; retarget after profile
  edits, check BBP/native fallback with Platynator disabled. No nameplate polling.

- [ ] Pull audio: ten-second pull is silent through 10→6, then one
  native tick per 5→1 and natural finish cue. Cancel/combat/disable stop owned
  playback; original player-countdown handlers restore correctly and PvP/M+
  timers remain unaffected. Check locally installed boss mods for their own audio.

- [ ] Pull countdown: enable native timeline + BetterUI bridge; `/buipull 10`
  produces a full-duration Pull bar but only final-five white outlined numbers.
  Group peer receives the native broadcast; peers with the bridge see their bar.
  Cancel/restart/expiry/combat entry remove only the owned event; native PvP/M+
  preparation timers remain intact. Verify native permission denial and existing
  boss-mod `/pull` handling independently; no assumption of universal DBM/BW syncing.

- [ ] Player cast countdown has no `s` in normal and Monk resource modes, including
  channels. Performance Monitor: ordering, per-segment size, 24h clock, compact
  FPS/H/W labels, zero spacing/padding, horizontal/vertical layout and saved position.

- [ ] Target/Focus cast countdown: ordinary casts and channels show remaining
  seconds at the right, including restricted enemy casts; name does not overlap.
  Target changes, delays, interruptions and disable clear/restore correctly.

- [ ] Settings spec switch: Outlaw has Blade Flurry/RTB/Opportunity but no
  Assassination sections or Ancient Arts; Subtlety has Ancient Arts but no Outlaw
  controls; Assassination has Envenom/bleeds/weapon swap. Saved choices survive.
- [ ] Buff CDM guide: actual styled sample icons between PI and the active extra
  tracker, correct square/rounded styling and no gaps left by hidden controls.
- [ ] Centered CDM rows: repeated spec changes and row-count changes never overlap
  icons; both Left/Right orders and toggling centering off restore native spacing.

- [ ] Normal poison reminder: PvE Dragon-Tempered setup does not recommend or
  refresh Crippling; PvP suggestions and duration policy are unchanged.
- [ ] Separate encounter poison reminder: choose encounter + poison + before/after;
  correct spec/location, boss kill versus wipe, missing/present poison, native
  completion/reset and combat deferral; no effect on the default poison setup.
- [ ] Encounter names: exact English name works with Enter/Use exact name even
  without journal suggestions/IDs; partial names never activate a saved reminder.
- [ ] Instance reminders: Talent Reminders instance picker, optional boss and
  before/after defeat; compact icon without gameplay header; apply/dismiss stays
  quiet through refresh/retarget/same-instance loading and rearms on a new visit/run.
- [ ] Named regular add: observed exact name + confirmed death shows the
  display-only notice during combat/chain-pulls; combat dismissal stays quiet
  after combat. Casting-button sibling stays securely hidden; despawning and
  restricted death IDs never trigger a guessed kill.
- [ ] Party/raid target highlight: fades through native color/Show/alpha changes
  and unreadable alpha; restores native behavior on reveal/disable.
- [ ] Ready checks reveal hidden party/raid frames immediately for the full check
  and native result display, including linked groups and enabling mid-check;
  afterward frames/indicators fade together without affecting unrelated rules.
- [ ] Bleed labels after respec: both Garrote and Rupture recover without reload,
  including newly acquired frames whose identity/countdown text initializes late.

- [ ] Assassination: Energy, Combo Points and poison choices remain correct.
- [x] Outlaw: Blade Flurry above Combo Points; live/preview presence and text controls work.
- [x] Roll the Bones: all outcomes, missing warning, brief high-roll glow and selected sound/volume work.
- [x] Opportunity: tracked buff icon/bar glows only at six stacks and clears on consumption/reuse.
- [ ] Subtlety: Energy, Combo Points and supercharged states remain correct.
- [ ] Assassination Envenom: real buff duration/fill updates on refresh, hides
  on expiration, supports Edit Mode and independent font/height/alignment.
- [ ] Bleed model: independent Garrote/Rupture CDM counts, native duration at
  top, matching larger coverage font at bottom, green only for complete coverage.
- [ ] Bleed model: direct applications, pandemic refresh, Crimson Tempest's
  two-recipient spread per bleed, expiration, deaths and nameplate-token reuse.
- [ ] Bleed model: world/dummies, dungeons, raid/PvP scope and spec exit; no
  diagnostic panel or WIP/tilde labels. Settings explain prediction assumptions.
- [ ] Bleed model: an enemy leaving/re-entering view recovers unexpired coverage
  by public GUID, including on a different nameplate token. Hidden timers expire,
  deaths clear state, different/private identities never inherit coverage, and
  hidden enemies do not inflate the visible denominator. Reload resets the model;
  no restricted identity/aura errors.
- [ ] Enable both Rogue bars and switch Assassination/Outlaw/Subtlety: only
  the current spec's duration bar is visible; resource alignment stays stable.
- [x] RTB pulse: new rolls show qualifying Triple Threat/Jackpot outcomes;
  Vanish/combat resets and viewer rebuilds don't restart a completed window.
  No pulse for One of a Kind/Double Trouble or simply restoring an old buff.
- [ ] Ancient Arts: tracked buff icon or bar icon glows steadily only while
  the actual proc is active; first combat, consumption, pooling and spec exit clear correctly.
- [x] Spell History: known effective finisher snapshots display; restricted snapshots stay blank.
- [ ] Preparation: main/off-hand coatings independently target and check the correct weapon.
- [x] Poison warnings use preparation duration before a dungeon and five minutes during an active key.
- [x] Tricks: normal/So Tricky armed blue duration, active gold duration,
  correct cooldown handoff, gray only during cooldown, no artwork flash/errors.
- [ ] Tricks: missing warning only with So Tricky and enabled content scopes;
  parent CDM/Custom Utility opacity inherited; disable/pool reuse restore visuals.

## Monk

- [x] Windwalker: Chi, Energy, cast bar, Hit Combo and HotJS retain accepted geometry/layering.
- [x] Brewmaster: Stagger, Energy and cast bar do not overlap CDM or leave unintended space.
- [x] Mistweaver: cast bar sits four units above Mana, with no unused Chi/Stagger slot.
- [ ] Mistweaver with bottom-power layout off: cast bar follows native Mana.
- [x] Switch Brewmaster → Mistweaver → Windwalker → Brewmaster; no stale anchors, duplicate bars or removed Mana Tea display.
- [ ] Normal and resource cast modes retain independent font sizes and restore normal placement when disabled.
- [x] Monk casts/channels, including Soothing Mist/Vivify transitions and finish/interruption behavior, remain correct.
- [ ] Native empowered casts on applicable other classes remain correct (not covered by Monk confirmation).
- [x] Purifying Brew: with one usable charge, 50% recharge swipe is readable and
  the icon stays colored; at zero, normal dark/desaturated state returns. Repeat
  in combat without secret-value errors; verify CDM and Custom Utility.

## Recent class-independent additions

### Repository directory reorganization (structural only; live smoke test reported)

The pre-move baseline is `2ab035b`. All 75 runtime Lua implementations and their
Git executable modes are preserved, with the same basenames and byte-identical
contents under Core/ and two-level Modules/ domains. The TOC differs only in those
file paths: headers, SavedVariables, dependencies and all 75 relative load positions
are unchanged, with no additions or duplicates. No runtime code, loader, feature
registration, settings/migration data or namespace contract was rewritten.

Technical reviews/validation records moved into docs/. Current-path fixtures and
documentation were updated; historical Git baseline reads retain the filenames
that existed at their referenced commits. Complete standalone regressions, the
three additional Lua fixtures, recursive Lua syntax and documentation links pass.
Media-generator checks and SharedMedia regression retain the root asset paths
and BetterUI Smooth registration; all media bytes and license text are unchanged.

`tools/package_addon.py --output /tmp/opencode/BetterUI-2.1.0-structure.zip
--baseline 2ab035b` builds/verifies a 95-file package, including exactly one copy
of every runtime file, unchanged media/license/attribution and the changelog.
docs, tests, tools, skills, instructions and local diagnostics are excluded by
packaging rules. ASSETS.md only updates the moved SharedMedia source reference.
Author subsequently reported that loading the addon preserved their configuration.
Enabling/disabling every high-level feature checkbox and brief training-dummy
combat produced no errors. They explicitly did not test every individual feature.
This is a live smoke test, not exhaustive gameplay validation; a full client
restart was recommended but not separately confirmed in the report.

### Player cast completion flash (pending live recheck)

Author reports occasional finish animation/flash leakage. Installed Retail
12.1.7.71319 matches source `440c243e0`, updated via the existing clean checkout.
Native FinishSpell (OnUpdate) and HandleCastStop both restore the full atlas and
white fill, show Flash, then play fade/finish FX. StandardFinish's OnPlay also
shows its animation targets. Those native writes can follow BetterUI's event or
runtime cosmetic pass in the same frame; a later repair cannot prevent that frame.

TryAttach now installs one deduplicated secure PlayFinishAnim post-observer that
reuses ApplyRuntimeCosmetics after native fill/FX writes. Native playCastFX,
casting/channel state, animation Play/Stop and lifecycle methods are not changed
or invoked by the observer. Existing enable/snapshot/Edit Mode gates still apply;
the fix adds no frame, polling or timer and preserves resource placement geometry.

The new fixture executes the actual cosmetic and attachment functions, models
native completion after the addon pass, and checks the result immediately without
advancing another frame. It fails against the pre-fix implementation with the
native full atlas still visible; the correction passes for normal/craft/channel,
native stop, combat and resource-height reuse. It verifies native animation/control
ownership, latest-native-fill capture, single hook, disabled/Edit Mode and no-snapshot
isolation. Related timer/font/Monk placement fixtures pass. These mocks do not prove
native rendering or taint safety; actual completion appearance remains pending.

### Enemy Damage Taken: fixed dimmed red; inheritance abandoned

Author diagnostics confirmed `cache=0; target=restricted` before combat and three
enemy rows with three restricted IDs in combat. No permitted identity key existed
for joining frame colors to those rows. The author explicitly abandoned this
feature and requested removal while retaining dimmed red. All observation/cache,
creature-ID matching, acquisition events, shared resolver bridge, diagnostic
command and experiment fixture were removed. Existing unit-frame Platynator/BBP
inheritance remains independent and unchanged.

Enemy Damage Taken source rows now use a fixed `.585, .078, .078` RGB (`#951414`)
with native alpha, independent of the optional class dimmer. Only public tab
metadata and source-row kind are read. Creature IDs, names, pet/mob flags and
native IsCreature methods are not queried. The secret-predicate correction for
class-colored spell details is retained. Row style/color/Init callbacks and the
existing ScrollBox lifecycle apply/restore this simple tint without new events,
polling, frames or timers.

The replacement fixture covers fixed red, no compound writes, native alpha,
opaque/forbidden metadata, other-tab/detail/player isolation, texture changes,
class-color reuse and native restoration. It rejects identity/nameplate/timer/
frame access. The fixed red was accepted in the earlier live feedback; the
simplified code and rare restricted-state transitions still need a live recheck.

### Unit-frame power-color dimming (new; pending live)

Dim Power Colors is a separate account-wide, default-off option beside Dim Class
Colors. Legacy mirrors use the existing ApplyPowerColor selection (overrideInfo,
token, numeric type, native status color), multiply only readable RGB by .65 for
the requested unit scope, and preserve the existing selected-source guard/alpha
rules. Target unit metadata stays in an addon-owned weak map; no native fields,
power detection or visibility logic are changed. The source itself is never tinted,
including when the Player power row reads from PRD through the existing routing.

Compact-party fills observe native CompactUnitFrame_UpdatePowerColor only after
first opt-in. That native method writes the selected color before the post-hook;
external state stores its latest RGBA for restoration. Styling refreshes cannot
compound an already-applied tint. Unknown RGB remains native; texture replacement,
option/styling disable and Edit Mode restore the saved native tint. No polling,
timer, frame, power-value hook or extra UpdatePowerType invocation is introduced.

The fixture executes the real legacy resolver/hooks and compact power post-hook:
tests default-off, .65 scaling across requested units, override/token/type/native
priority, native alpha, opaque RGB/alpha, selected/unselected source isolation,
unchanged existing setter frequency, native power hue changes, disconnected color,
no compound updates or duplicate hooks, texture replacement and restoration.
Settings tests verify dependency/default state and a Unit Frames-only callback;
Meter refresh remains limited to the Class Colors option. Existing player power
routing, pet resource, party/class-color and cast fixtures pass. These checks do
not establish native rendering/taint behavior; live confirmation remains pending.

- [ ] Enable Dim Power Colors on Player/Pet/Target/Focus/party and verify the
      original power hues/alpha at 65% RGB. Toggle off and change power type/spec
      during normal play; no compounded tint or stale color.
- [ ] PRD/segmented resources, custom utility, casts, text and borders retain their
      prior colors; health-class dimming remains controlled by its own checkbox.

### OLED class-health dimming / external NPC palette (pending live)

Latest party/raid report: removed native-class eligibility/lookup from compact
health tinting; all readable final native health colors now use .65 in compact
party and raid frames, including class-off custom/reaction/disconnected hues.
Raid standalone/grouped member names are explicitly covered; arena and pet-frame
scope remains unchanged. The existing native health-color post-hook is reused.
Native color-chooser no-setter exits and float-rounded already-tinted getters are
recognized without compounding; public explicit-override changes invalidate that
deduplication and preserve the new native hue for disable restoration.
Fixtures cover all native modes, both raid naming families, private unit/class
metadata with readable RGB, no-setter repeated calls, float rounding, alpha,
texture/setting/Edit Mode restoration. Inaccessible RGB remains native. Live
party/raid appearance and secret-state validation remain pending.

Latest scope update: renamed UI to **Dim Native Health Colors**, retaining the
existing unitFramesDimClassColors key/value. Added ToT/focus-target class fills and
native fallback NPC health tinting at .65. Legacy resolution remains class/pet →
Platynator → BBP → native; inherited RGB returns before the native dimming branch,
so no palette is scaled twice. Unknown/restricted NPC identity or RGB remains
native. Compact party NPC native colors reuse the existing native health-color
post-hook and tint/restoration storage, with no new hooks/events/timers.

Friendly-NPC investigation: current DEFAULT assigns cannot-attack to BUI Friendly,
whose saved bars table is empty (name-only design). No health palette exists on
that matching route. The adapter correctly returns no color; using the hostile
design's palette would change selection priority, so no inheritance fix or saved
configuration change was made. Native fallback is now optionally dimmed instead.
The real-adapter fixture models that saved assignment end-to-end, plus an actual
friendly health palette, BBP fallback, unchanged inherited RGB/no native query,
native fallback alpha and restricted NPC identity. Scope/compact fixtures cover
nested class fills, private RGB, NPC non-compounding and restoration. Live checks
for the expanded scope remain pending.

Neutral-dummy follow-up: source tracing found the adapter honored the dynamic
inCombat rule using UnitAffectingCombat(unit), whereas Platynator's live rule uses
its player/group-engagement cache. The author clarified that inheritance is the
saved base palette. The adapter now skips inCombat emphasis like its existing
threat/target overrides, with no engagement engine, external cache reads or new
events/hooks/timers. The real resolver fixture inserts red inCombat before neutral
reaction and verifies neutral yellow remains selected even when the dummy is in
combat; hostile base colors still resolve normally. Live dummy recheck pending.

Latest author feedback confirms the final base-palette correction is good and
approves the local commit. This confirms the reported dummy-color correction;
the broader rare/restricted-state and multi-frame validation matrix remains open.

Dim Native Health Colors is an account-wide, default-off Unit Frames appearance option.
Legacy health mirrors multiply RGB by .65 only after the existing class-color
branch wins, only for Player/Pet/Target/Focus/party tokens, and only if all RGB
components are readable. NPC resolver priority and returned colors are untouched.
Compact party uses one optional secure post-observer of the complete native
CompactUnitFrame_UpdateHealthColor decision; no native lifecycle method is called.
It verifies class-color eligibility and matching readable native RGB before tinting
the fill alone. Latest native RGBA is stored externally and restored on disabling,
Edit Mode handoff or texture replacement. No timers, frames, polling or text/
cast/absorb/border/PRD changes are introduced.

The fixture covers default-off behavior, exact RGB factor/hue, pet-owner priority,
Platynator→BBP→reaction fallback without dimming, secret-class/RGB native fallback,
compact-only scope, no compounded tint/duplicate hook, native explicit-override/
custom/disconnected priority, alpha preservation, disable and replacement. It
models the native no-setter transition from dim Priest white to an equal-valued
native custom gray, so disabling cannot incorrectly restore white. Opt-in defaults are covered too.
Actual restricted rendering/taint behavior still needs live confirmation.

Platynator was closed-game edited after process verification and byte-identical
backup to `SavedVariables/Platynator.lua.before-oled-palette-20261205`. Saved
characters all select DEFAULT; its active design assignments identify BUI,
BUI Simplified and BUI Friendly. Only BUI/BUI Simplified have health palettes:
36 existing colors / 106 RGB scalar values were changed to the requested OLED
palette. A full recursive comparison against the backup confirms all other
settings, alpha, order, flags, casts, textures and designs are identical. Original
line endings were preserved. No new Focus health rule was added per clarification;
the existing focus highlight remains configured as before, and BetterUI Focus
continues inheriting the selected NPC palette through its existing resolver.

Follow-up: author requested 0.65 instead of 0.5, Damage Meter coverage and a
bright-class-color audit. The latest saved file was backed up again, while WoW
was confirmed closed, to `Platynator.lua.before-oled-065-20261205`. Its same 36
existing BUI/BUI Simplified NPC colors now equal the ORIGINAL pre-OLED saved RGB
multiplied by .65 (not a second multiplier on the darkened palette). A recursive
comparison with the latest backup verifies exactly 106 RGB channel changes and
no changes to alpha, rules/order, flags, Focus highlight, casts or other settings.

Damage Meter uses the same default-off checkbox and .65 factor, with a targeted
refresh only when that checkbox changes. Existing row acquisition/style paths and
one optional post-observer per entry's native UpdateStatusBarColor cover native
ColorMixin-cache no-ops, pooled class/source changes and detail rows. Selection is
confirmed against the actual native class ColorMixin; creature/source/custom and
restricted identities remain native. No native selection methods are invoked or
cache fields written. Texture-only writes retain alpha and do not compound.
The new fixture tests public/secret gates, native-cache no-ops, latest-class/source
restoration, component secrecy, texture replacement and unitClassFilename detail
rows. Settings coverage checks immediate targeted refresh and no meter refresh
from unrelated Unit Frames controls. Live Damage Meter appearance remains pending.

Audit: remaining full-bright class uses are PRD health (`Modules/Resources/PersonalResourceBars.lua`),
opt-in class-mode tracked fills and Monk Unity text (`Modules/Cooldowns/CooldownManager.lua`),
Performance labels (`Core/Performance.lua`), friend/social names (`Modules/Social/SocialFriends.lua`),
and health frames outside the dim scope (native compact raid/arena).
Resource segments use their independent configured palettes. These were inspected
and retain their prior scopes/appearance; no global class table is modified.

- [ ] Enable Dim Native Health Colors and check class-colored Player/Pet/Target/Focus/ToT/focus-target and
      party health fills; toggle off to restore original hue/brightness. Inherited
      NPC palettes, native party-player non-class states and excluded regions retain their colors.
- [ ] Friendly NPCs with no inherited health palette use dimmed native fallback;
      successfully inherited Platynator/BBP palettes remain exactly their saved RGB.
- [ ] Start WoW to load the updated external Platynator palette and verify normal
      NPC health rendering, including BetterUI Target/Focus inheritance.

### Energy Color Gradient (new; pending live validation)

Optional Rogue/Monk Energy-only appearance in Continuous Resource Bars, default
off. Fixed linear points 0/.20/.35/.50/.65/.80/1 use the requested palette and
Blizzard's Energy color at the final two points. One lazy C_CurveUtil ColorCurve
uses UnitPowerPercent with the curve as its fourth argument; returned RGB components
only enter permitted native renderers. Existing native UpdatePower and mirror
forwarding drive updates, with no new timers/polling/frames or layout passes.

The real-module fixture verifies palette/midpoint, native plateau, disabled/hidden
zero evaluation, public-color deduplication, secret sinks with failing
arithmetic/comparisons, texture replacement, restoration of the latest native
color and real bottom-row integration through combat/resource transitions.
Settings tests cover Rogue/Monk-only controls, disabled dependencies and targeted
toggle dispatch without global refresh. Character storage and shared-appearance
allowlisting retain the setting. Incremental call counts are in [PERFORMANCE_REVIEW.md](PERFORMANCE_REVIEW.md);
standalone fixtures cannot establish native visual/taint safety or live CPU cost.

First live attempt failed: EvaluateUnpacked rejected a secret percentage from
addon-tainted execution. The correction moves evaluation inside UnitPowerPercent,
using its supported curve argument, and forwards the returned ColorMixin's RGBA
components to the texture. The fixture now rejects secret direct curve inputs and
requires a supplied curve on the native query. The necessary native color return
is included in the revised overhead assessment; no extra raw-percent query is used.
The corrected path was initially pending live validation.

Subsequent author feedback confirmed the corrected Energy gradient works. The
operation-count/automated coverage above remains distinct from live CPU profiling.

- [ ] Rogue/Monk: opt in and verify smooth Energy palette/80% plateau both in
      ordinary PRD placement and the repositioned bottom row during normal use.
- [ ] Hide/show and spec switches retain native visibility; Mana and other power
      keep native colors. Disabling gradient/styling restores native Energy tint.

### Target/Focus interrupt-ready marker (new; pending live)

Latest author feedback confirms the absolute-timestamp marker works correctly
after the final tremor correction. Remaining less-common lifecycle cases below
were not separately confirmed.

Follow-up report: the marker trembled and became a spark at cooldown completion
instead of restoring normal colors. Cached IsZero-only readiness did not account
for a nonzero duration window that has expired. Native HasExpired is now folded
alongside IsZero each update; active Target/Focus colors also refresh at 0.1s
without extra spell-cooldown queries. The hidden fill textures and tick disable
pixel snapping/texel bias and explicitly use immediate value interpolation.
The fixture now reproduces expiry with IsZero still false and no cooldown event,
verifying hidden marker plus gold/green recovery, and checks the unsnapped native
setters. Live tremor/readiness recheck remains pending.

Author next reported reduced but persisting tremor. The moving-fill projection
has now been replaced: each marker is a single native StatusBar with cast
GetStartTime/GetEndTime as its min/max and cooldown GetEndTime as its value.
All three opaque timestamps pass directly to permitted native setters; no Lua
timestamp arithmetic is performed. The bar anchors to the full live cast bounds,
so there is no independently sampled moving edge or cached-width discrepancy.
Channel reversal and the existing clipping/readiness gates remain in place.
The strengthened fixture rejects elapsed/remaining/total projection samples and
passes with opaque timestamp ranges, static ready point, resize, channel-duration
updates and long-cooldown edge clipping. It fails on the previous moving-fill
implementation. This models the geometry, not the native render engine; live
stability still needs confirmation.

### Reminder difficulty default (pending live)

Preparation and Talent reminders now default to party-instance difficulties 23
(Mythic) and 8 (Mythic+). The account-wide Allow reminders outside Mythic dungeons
option restores their earlier contexts; existing key/combat and rule checks still
apply. Per author clarification, Rogue Poison and Encounter Poison reminders are
exempt and keep their original contexts. Edit Mode proxies remain available
outside gameplay-allowed difficulties.

The shared real policy and real Preparation/Talent entry guards are exercised
against world, normal, heroic, timewalking, raid (including Mythic raid), unknown/
secret context, Mythic and Mythic+. Tests verify forced checks cannot bypass the
gate, blocked prep cancels its timer/visibility driver, opt-in restores the prior
matrix, and poison modules do not use this gate. Existing reminder behavior
fixtures explicitly opt into the prior all-context mode. Live defaults, opt-in
and poison availability remain pending confirmation.

### Interrupt marker implementation

Boss-warning divider correction was committed as `ef7a426` after author
confirmation. The cast-bar marker is part of the subsequent presentation work.

The marker maps the fixed ready timestamp inside the native cast endpoint range,
with BetterUI's shared GCD-free cooldown snapshots, existing colors and
Target/Focus lifecycle.
Installed/source 12.1.7.71263 exposes the used duration, status-bar
secret-value setters and Boolean alpha/color APIs. No native control state is
written and no restricted timestamp math/geometry readback is used.

The fixture makes duration arithmetic/comparisons fail, verifies direct native
timestamp value/min/max sinks and a stationary projected point across repeated
updates, then checks resize, genuine deadline changes, channel mirroring and the native clip mask,
and verifies secret-ready/uninterruptible gates, multiple interrupts, friendly/
unknown isolation, combat reuse and end/disable cleanup. Existing cast-color and
duration fixtures still pass; none models WoW's security or rendering engines.

- [ ] Hostile Target and Focus: interrupt on cooldown shows a white marker when
      it returns before cast end; it stays stable as the cast progresses. When
      ready, marker disappears and normal gold/green returns. GCD alone has no effect.
- [ ] Cooldown beyond cast end is clipped out. Channels drain with a mirrored
      marker; delayed casts/channel updates refresh its geometry correctly.
- [ ] Uninterruptible casts remain gray with no marker. Target/focus changes,
      completion, interruption, pet/talent changes and disabling the option leave
      no stale marker. Player/boss/pet bars are unaffected. Test normal combat use.

### Earlier additions

- Author confirmed the new interrupt-cooldown cast coloring "works fine" after
  testing. This records the requested behavior, not every class/priority case in
  the broader matrix below.
- Push-readiness recheck: installed client and local source both identify
  Retail 12.1.7.71240 (`b74298639`); interface marker is now `120107`.
  Boss Timeline source and the cooldown-duration/Boolean-color APIs used by the
  recent changes are unchanged from the previously checked 12.1.5 source.
  All standalone regressions, cast alignment, secondary-name-frame checks,
  73-module manifest, Lua syntax and whitespace checks passed. This is not a
  claim that the entire addon has been gameplay-validated on the new patch.

- [ ] Hostile Target/Focus/Boss cast bars: Kick/Spear Hand Strike on cooldown
  makes interruptible casts/channels red, then normal gold/green when ready.
  GCD-only activity must not turn them red. Uninterruptible casts remain gray;
  friendly/pet/player casts and confirmed-interruption finishes stay unchanged.
  Native Boolean/unknown/cached-query behavior is automated, not live-confirmed.

- [ ] Hover rules: grouped/ungrouped frames, instance choices and combat reveal;
  edits apply without reload after closing configuration windows.
- [ ] Unit-frame hover: player/target/focus/pet, compact/regular party, raid,
  boss/arena and attached casts fade/reveal without changing native visibility.
- [ ] Party selection/ready-check indicators stay faded through native updates;
  selection-highlight correction confirmed in Outlaw; ready-check lifecycle
  and other class/frame combinations remain separate checks.
- [ ] Group control panel: expanded panel and collapsed tab reveal on hover.
- [ ] Chat: tab mirrors and Social fade on initial reload without forced hover;
  typing reveals chat. Pop-out delivery/reuse checklist: CHAT_POPOUT_VALIDATION.md.
- [ ] Chat copying: `/buicopy` selectable text/links and Ctrl+C; Escape/focus cleanup.
- [ ] Reporting chat senders: unresolved BetterUI-tainted native `lineID` comparison
  in FCF_RemoveAllMessagesFromChanSender. Recurred after reporting three players
  from General or a custom party/raid tab (exact tab uncertain), 48 recorded
  occurrences, on installed Retail 12.1.5.70961. Not limited to whisper pop-outs.
  Previous `/bui chatdebug` snapshot found zero insecure checked fields; repeating
  it is not a substitute for identifying callback/argument taint. No verified
  runtime fix. Do not manufacture reports to reproduce; retain natural captures.
  Remove temporary diagnostics after isolation.
- [ ] Whisper sound/visual: character and Battle.net whispers, preview, sound
  throttling and three-second badge expiry, including while chat is faded.
- [ ] Minimap: markers disappear at zero opacity; hover restores the map.
- [ ] Potion overlays: Light's Potential and Liquid Luster active timers/sweeps,
  Gleam stacks, unchanged icon footprint/border ordering and cooldown fallback.
- [ ] Skyriding: grounded/flying/dismount/steady-flight visibility, Vigor recharge,
  speed, Whirling Surge/Lightning Rush selection, Static Charge, Second Wind;
  layout/texture/color settings, header dragging and nonwhite cooldown swipes.

## Performance recordings

- [x] Review available Addon Profiler saved M+ snapshots:
  BetterUI average ms/frame, boss average, peak and counts above 5/10/50 ms.
- Saved-file review (file written 2026-11-20): 48 M+ snapshots; 30 with usable
  frame-count totals, totaling 9.74 recorded hours / 3,407,940 frames. Weighted
  BetterUI average 0.1428 ms/frame; >5/10/50/100 ms counters 2400/362/6/0.
  Eighteen snapshots lack frame-count totals and were excluded from averages.
  Sampled peak fields underreport some threshold events; do not treat them as
  exact maxima. Per-run feature sets, build IDs and absolute capture dates are
  absent, so these are observed historical costs, not a current-build A/B test.
- [ ] Distinguish addon-time share from total game CPU/FPS impact; record run,
  spec, enabled features and capture date before drawing comparisons.
- Saved data: `_retail_/WTF/Account/<account>/SavedVariables/!!AddonProfiler.lua`.
  Stop a recording and reload/logout to flush in-memory data before disk review.

## Upgrade/release checks

- [ ] Upgrade a backed-up v1.6 configuration; verify expected settings migration.
- [ ] Verify the install ZIP contains runtime dependencies and sound/asset licenses, excluding developer files.
- [ ] Confirm the project page states Rogue/Monk author-testing scope, experimental
  other-class support, the legacy v1.6 option, known issues and the issue tracker.
- [ ] Update testing claims with actual completed sessions before publishing.
