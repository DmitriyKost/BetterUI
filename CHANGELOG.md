# Changelog

## 2.1.0

- Tricks of the Trade duration overlays on Essential/Utility CDM and Custom
  Utility icons, with a gold sweep and So Tricky-only missing-buff warnings in
  enabled dungeon/raid/PvP contexts. No open-world warning or cast-time estimate.

- Standalone Skyriding HUD: Vigor/recharge, live forward speed, Whirling Surge
  or Lightning Rush cooldown/Static Charge stacks, optional Second Wind,
  movable preview and account-wide sizing. Independent of hidden action bars.

- Optional incoming-whisper notifications: stronger sound presets with preview
  and a three-second badge independent of chat fading, with no message/identity
  reads. Chat hover now fades alpha-independent tab mirrors and Social controls.

- Opt-in Mouseover visibility: individual frame rules and linked groups, each
  with independent instance-specific always-show policies and fade controls.
  Covers action bars, HUD controls, player auras, chat and native Damage Meter.
  Includes per-Custom Utility group and General Utility rules, plus an independent
  always-show-in-combat option on every rule.

- Custom Utility combat-potion icons render active Midnight potion buffs before
  cooldowns, including Light's Potential and Liquid Luster's Lustrous Gleam
  icon, centered duration and native bottom-right stack count.

### Upgrading from v1.6
- This is the next public release after v1.6, with a substantially expanded
  feature set and new settings/storage. There was no public v2.0 release.
- Rogue and Monk are the development and release-validation focus. Gameplay
  testing has been by the author in their own setup, not broad community testing;
  final pre-release checks are still in progress.
- Other classes have not been gameplay-tested by the author or received the same
  class-specific design coverage. Their shared features remain experimental.
- General-purpose features support all classes; dedicated CDM/PRD feature work
  and current-patch maintenance are limited to Rogue and Monk. Deeper support
  for other classes is neither planned nor promised.
- Users preferring the old feature set can remain on v1.6.0. The author reports
  it remains usable in their setup with an updated `.toc` interface marker
  (`120105` for Retail 12.1.5). Changing that marker only bypasses the outdated
  check; it does not update APIs. Keep a SavedVariables backup before upgrading
  if you may downgrade, since v1.6 does not understand the new storage layout.
- Report issues and suggest class-specific improvements at
  https://github.com/DmitriyKost/BetterUI/issues.

### Appearance
- Optional static white center-screen cross: click-through, 16-pixel span and
  two-pixel strokes, account-wide and off by default. Hidden out of combat;
  melee specs use muted-red hostile-target range feedback.
- Optional square cooldown and aura icons, black borders, consistent padding,
  and shared gold highlights across CDM and Custom Utility displays.
- Target/Focus aura replacements with larger important/removable enemy buffs,
  dispel/Enrage highlights, and your debuffs plus important effects/CC from others.
- Shared Flat, Smooth, Soft and Dim bar textures, with per-resource colors.
- Centered incomplete CDM rows and adjustable Edit Mode highlight opacity.
- Optional chat scrollbar hiding; Damage Meter rows reclaim the hidden scrollbar gutter.

### Resources and tracking
- Optional Energy Color Gradient for Rogue/Monk personal resource bars, including
  repositioned Energy: fixed linear red/orange/gold-to-native palette, default off.
  Uses one lazy native curve and existing power/mirror updates, with hidden-bar
  gating, native UnitPowerPercent curve evaluation and native restoration on disable.
- Independent Tracked Buffs: multiple player-buff icon/bar groups, native duration
  and stack rendering, per-buff active/minimum-stack glow with color presets and
  pulse, a dedicated manager, and shared Edit Mode placement/handoff. Per-character
  configuration.
- Configurable Custom Utility groups with per-specialization entries, native
  pings, equipment-slot tracking and a drag-and-drop arrangement editor.
- Independent compact-party defensive/offensive aura displays, audited class
  presets, Edit Mode previews, health-text modes and optional native-indicator replacement.
- Specialization-specific Require/Avoid talent reminders and Dungeon Preparation
  profiles; portable appearance profiles and framed social class icons.
- Shared bottom-aligned primary resource layout across classes, including
  Cat Energy, Bear Rage and Balance Astral Power; duplicate player power hides
  while the PRD replacement is visible.
- Monk resource-positioned native cast bar, with independent normal/resource
  font sizes; configurable Health/Power text size and alignment.
- Outlaw Blade Flurry bar with Edit Mode preview, configurable text, and
  Roll the Bones outcome tracking with brief glow and optional CC0 sound alerts.
- Assassination Envenom buff bar in the same resource slot, with independent
  height/text controls, customizable green fill and Edit Mode preview.
- Opt-in Assassination bleed coverage in all locations, including dummies:
  BleedPrediction models direct applications, pandemic refreshes and
  two-recipient Crimson Tempest spreading when aura queries are restricted;
  coverage is explained as a prediction model in settings. Tracked Garrote/Rupture CDM
  icons show top-centered duration and smaller green/red coverage at the bottom,
  with no gold aura sweep. This is a predictor/modeler, not a conventional
  tracker of every server aura.
- Steady six-stack Opportunity highlight and effective Rogue finisher points
  in Spell History; unavailable point snapshots leave the label blank.
- Optional persistent Ancient Arts highlight on tracked Subtlety buff icons,
  driven by the actual Apex proc with no additional icon or pulse.
- Independent main-hand/off-hand preparation coatings and corrected in-run poison thresholds.
- Optional stance/shapeshift-bar hiding; native stance keybindings remain available.
- Account-wide icon artwork crop (0–12% per edge, default 8%), with staged preview
  and Apply & reload; 0% accommodates borderless HD icon packs without changing geometry.
- Searchable/drag-and-drop preview artwork with native action-bar, CDM, Custom
  Utility and aura comparisons on a gray background for visible border contrast.
- Bleed predictions retain unexpired public-GUID records when nameplates leave
  view, restoring remaining coverage on return without adding hidden enemies to counts.
- PvE Dragon-Tempered poison suggestions omit Crippling, including its refresh
  warnings. Separate per-spec encounter-to-poison reminders support one learned
  poison before a boss or after its defeat, without a profile/trigger builder.
- Instance-wide poison reminders use the Talent Reminders instance list with an
  optional boss restriction. Compact, dismissible icons show once per visit/run;
  the move handle is only visible while unlocked.
- Shared resource layout and text appearance participate in profile copying.

### Fixes and removals
- Player cast-bar completion repairs the flat fill/tint and hidden FX immediately
  after the native finish call, preventing late full-atlas/white flashes between
  cosmetic repair frames. Uses one secure post-observer without changing native
  cast-FX flags or animation lifecycle.
- Damage Meter tinting no longer calls native IsCreature predicates, avoiding
  secret pet/mob Boolean tests in spell-detail rows. Enemy Damage Taken keeps a
  fixed dimmed-red fill; the abandoned NPC palette-matching/cache experiment and
  its events/diagnostics were removed.
- Compact party/raid health dimming applies to final native class, reaction and
  custom colors; no-setter/float-rounded refreshes cannot compound the multiplier.
- Platynator base-palette inheritance skips dynamic in-combat emphasis, matching
  its existing threat/target-override exclusions. Neutral training dummies no
  longer inherit red merely because they are fighting someone else.
- Optional Dim Power Colors beside Dim Native Health Colors scales existing Player/Pet/
  Target/Focus/party power-fill RGB to 65%, default off. Retains native power-color
  selection, alpha, restricted-value fallback, source routing and restoration;
  excludes PRD, segmented resources, utility bars, text, casts and borders.
- Optional Dim Native Health Colors (renamed from Dim Class Colors, saved value
  retained) scales readable class-colored health-fill RGB on Player/Pet/Target/
  Focus/Target-of-Target/Focus-Target/party and styled Damage Meter class
  fills to 65%, default off. Preserves
  native compact-party color decisions, secret-color fallback and restoration;
  also dims native fallback NPC health colors while successfully inherited NPC
  palettes and other regions remain outside the multiplier.
- Preparation and Talent reminders default to Mythic/Mythic+ dungeons, with an
  account-wide other-difficulties opt-in under Dungeon Preparation. Rogue Poison
  and Encounter Poison reminders retain their existing unrestricted contexts.
- Target/Focus cast bars gain an optional interrupt-ready tick, projected through
  native status-bar geometry and clipped to the enemy cast window. Mirrors for
  channels, supports multiple learned interrupts, and retains existing cooldown
  readiness colors and uninterruptible-gray priority.
  Uses live cooldown-expiry predicates so an expired window hides the marker and
  restores normal colors without waiting for another cooldown event; disables
  independent fill/tick snapping and forces immediate marker interpolation.
  The marker uses one native absolute-timestamp range rather than cancelling
  two continuously moving fills, avoiding their residual position tremor.
- Boss upcoming split preserves native outro/pool masks through encounter cleanup,
  synchronously reclassifies acquired frames and prevents stale queued refreshes
  after view deactivation. The obsolete native upcoming divider stays suppressed
  through its own fade animations while the split is enabled.
- Tracked Buffs now uses the Custom Utility manager's icon boards, scrolling
  inspector/picker, sliders and named menus, with drag reorder/cross-group moves.
  Its catalogue no longer queries the settings-only HiddenPassive category.
  Countdown text now uses numeric seconds with tenths below ten rather than the
  generic `5 s` duration format. Layout changes use supported native delegates;
  cached immutable renderer variants replace the nonexistent RemoveAuraGroup call.
  Fixed doubled live inter-buff spacing that wrapped icons before the configured
  column limit, and unified live/preview icons with a three-pixel edge.
  Added whole-group opacity (0–100%) in its manager and Edit Mode controls.
  Added left/center/right alignment for dynamic growth and a fixed-position mode
  that reserves configured buff slots instead of closing absent-buff gaps.
- Custom Utility group Advanced options opens the manager with the selected
  group in view. The manager shares Edit Mode outline/grid suppression and
  Escape-to-selection behavior, including nested settings-window handling.
- Unlearned Custom Utility spells hide and the live layout compacts; saved entries
  remain available in the manager and return when the talent is learned again.
- BetterUI Edit Mode outlines now follow native temporary selection suppression
  for settings/CDM menus. Advanced options cosmetically suppresses native outlines
  without invoking native hide/lock/show methods that rebuild party-frame previews
  in addon execution. Previews/drafts survive; only an active editor resumes.
  The grid is temporarily suppressed too; Escape closes BetterUI settings and
  returns to selection mode without also exiting native Edit Mode.
- Hostile unit-frame cast bars turn red while the player's known interrupts are
  all cooling down (GCD excluded), retaining gray non-interruptible casts and
  normal friendly/player colors. Updates are event-driven and secret-safe.
- Added opt-in separate Upcoming Boss Abilities view: nearest 1–6 native events,
  remaining Long-only original queue, shared Edit Mode placement/appearance,
  physical-pixel borders and native flip direction/duration objects, with
  original list restoration on disable.
- Matched chat input size to its message pane and used Cyrillic-capable primary
  input font variants while retaining the multilingual family, including pop-outs.
- Migrated Totem Frame and the optional visual Whisper Badge into shared Edit
  Mode. Added portable badge placement, static previews, native Totem restoration
  and real-whisper timer preservation across editing.
- Applied native layout selections directly from dropdown/update notifications
  rather than waiting for a fresh active-layout snapshot. Shared layouts now
  enable selected compatible displays, with separate class-specific selections
  and private tracking definitions preserved.
- Bound portable BetterUI appearance to Blizzard Edit Mode layouts for automatic
  cross-character/spec reuse, preserving private tracking and enable choices.
  Added pre-sync backups, native rename handling and old copy/import integration.
- Moved Talent, Preparation, Rogue Poison and Encounter Poison placement into
  shared Edit Mode using non-secure previews. Preserved gameplay dismissal,
  once-per-visit offers and secure actions; added encounter-poison icon controls
  shared with its combat-safe notice.
- Expanded shared Edit Mode editing to independent Custom Utility groups,
  Skyriding HUD and Pull Countdown, with appearance-only group undo and safe
  specialization boundaries. Mythic+ preparation uses optional white outlined
  10-to-1 text while retaining native timing/audio.
- Added a shared Blizzard Edit Mode pilot for Performance Monitor, General
  Utility and Spell History: native-style selections, drag/numeric placement,
  contextual appearance controls, preview state and apply/discard handling.
- Hover rules that are forced visible release alpha ownership and skip ongoing
  frame discovery/maintenance. Native out-of-scope raid frames are excluded,
  without parking unrelated members of mixed groups.
- Removed the BetterBlizzPlates cast-color override, nameplate listeners and
  per-cast-bar update hooks. Read-only BBP/Platynator palette inheritance for
  BetterUI unit frames remains available; saved BBP colors are not reset.
- Hover scans reuse verified hidden-ancestor visibility instead of querying
  each hidden party/raid descendant independently; visible hit testing resumes
  at the existing scan interval.
- Hover alpha maintenance reuses visibility checks and skips settled hidden,
  fully revealed and hook-maintained highlight states, retaining native changes
  on visibility recovery and disable.
- Settled hover rules no longer run the full fade updater every rendered frame;
  active fades and exact grace-expiry wakeups retain frame-rate updates.
- Square CDM coordinate repairs target the affected icon instead of rescanning
  every viewer. Tricks cooldown-event bursts share one snapshot across displays.
- Reduced hover overhead by skipping forced-visible hit tests, deduplicating
  shared hit targets and avoiding repeated quantized-alpha writes. Bleed count
  updates repaint their labels without rescanning CDM; unrelated deaths no
  longer trigger a prediction/coverage refresh.
- Styled legacy unit frames can inherit Platynator's saved base NPC color palette
  through a read-only adapter; player class colors and existing fallbacks remain.
- Exposed the original Smooth texture to LibSharedMedia consumers as BetterUI Smooth.
- Removed the obsolete standalone player HP text overlay; current Unit Frames
  health text and absorb displays remain supported.
- Pull audio remains silent until native ticks
  during the final five seconds, and the normal completion cue, with no global
  audio muting or changes to PvP/Mythic+ preparation timers.
- Native pull commands and incoming group countdowns can use a smaller white
  final-five display and a local Boss Timeline entry, with out-of-combat cleanup,
  adjustable font/position and no boss-mod command takeover.
- Party/raid hover fading reveals group frames throughout ready checks and the
  native result-display period, then resumes the configured hover delay/fade.
- Performance Monitor uses fixed segment widths and normal right-aligned text,
  preventing neighboring segments from shifting while retaining native font spacing.
- Player cast countdowns omit the seconds suffix in both normal and Monk
  resource-positioned modes. Performance Monitor now has reorderable segments,
  independent text sizes, spacing/padding, compact FPS/latency labels and an
  optional local 24-hour clock, retaining existing font/position preferences.
- Styled Target/Focus cast bars show right-aligned one-decimal remaining time
  through native duration objects and secret-safe formatting, without native-field injection.
- Centered CDM rows retain correct native anchors across spec/pool rebuilds,
  including recycled icons whose new position equals an old centering offset.
- Encounter poison notices can display/dismiss during combat using a non-secure
  visual sibling; native state visibility gates the out-of-combat casting buttons.
- Party/raid selection highlights inherit their frame's hover fade instead of
  depending on readable native alpha snapshots.
- Spec-specific settings now follow the active specialization and reflow on spec
  changes. Buff CDM placement previews use styled sample icons instead of a text placeholder.
- Corrected charged-spell cooldown sources, square recharge swipes, range
  overlays, and count/countdown layering.
- Corrected HotJS/Hit Combo presentation and Monk resource anchoring.
- Mistweaver's resource-positioned cast bar sits directly above Mana, without
  reserving an empty Chi/Stagger row; Brewmaster/Windwalker positions are unchanged.
- Prevented stale Target/Focus aura icons after switching to empty units.
- Suppressed returning PRD fallback percentages and native full-resource alerts.
- Removed the Mana Tea bar in favor of the Monk resource cast-bar layout.
- Disabled aura containers retain valid unit bindings on spec changes.

### Validation notes
- All-class resources remain experimental until live combat/form coverage is
  complete. Automated regressions do not establish native taint safety.
- Maelstrom Weapon's previously reported first-combat segment flash remains
  unresolved. Native dropdown secret-extent failures require live confirmation
  after replacing the appearance selectors.
