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
