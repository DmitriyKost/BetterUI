# BetterUI features and configuration

[Project introduction](../README.md) · [Installation](#installation) ·
[Configuration](#configuration) · [Changelog](../CHANGELOG.md)

## Version, coverage and migration

The repository's [manifest](../BetterUI.toc) identifies BetterUI as **2.1.0**,
with Retail interface marker **120107**. The author has revalidated almost all
features on **Retail 12.1.7** in their own setup. Most gameplay use and testing
are on **Rogue and Monk**; other class-specific resource features remain
experimental. This is not an exhaustive class/spec or addon-combination matrix.

The [changelog](../CHANGELOG.md) records the 2.1.0 changes. The latest published
Git version tag is [v1.6.0](https://github.com/DmitriyKost/BetterUI/tree/v1.6.0);
there is no separate GitHub Release for 2.1.0. The earlier **2.0** label was an
internal milestone, not a public release.

### Upgrading from v1.6

The 2.1 feature set adds settings and character/spec storage beyond v1.6.
Keep a SavedVariables backup before upgrading if you may roll back: v1.6 does
not understand the newer storage layout. The v1.6 tag retains the smaller feature
set, but changing its TOC interface marker or allowing out-of-date addons only
bypasses the version check; it does not update APIs or establish current-client
compatibility. The current repository marker is `120107`.

For reports, include class/spec, client version, enabled features, reproduction
steps and any Lua error or screenshot in
[GitHub Issues](https://github.com/DmitriyKost/BetterUI/issues). Detailed validation
notes are kept in the
[Rogue/Monk checklist](ROGUE_MONK_RELEASE_VALIDATION.md); individual
limitations and unconfirmed edge cases below remain relevant.

Top-level features are opt-in on new installations. Existing choices are preserved when defaults or storage change.

## Character-specific settings

Personal resources (PRD, segmented points, and Stagger), Cooldown Manager,
General Utility, Spell History, poison reminders, statue removal, and Totem
positioning are saved per character in `BetterUICharDB`. Their toggles, sizes,
positions, tracked-bar colors, and related options are independent between alts.
General unit/cast-frame styling, objective/damage meters, aura blacklists,
merchant/social tools, and other general options remain account-wide in
`BetterUIDB`.

Custom Utility Displays and Dungeon Preparation use separate specialization
profiles within that character storage. Switching their profiles does not
change the scope of CDM, General Utility, resources, or other class tools.

On first login after this update, each character receives a deep copy of the
previous account-wide class/combat settings. An account-side `characterDefaults`
snapshot preserves those original choices for characters not yet migrated;
subsequent changes never update that snapshot or another character's profile.
Existing character profiles are not overwritten. Fully restart WoW to activate
the new per-character SavedVariables declaration; a cached old manifest keeps
the account-wide behavior until restart rather than moving data into an
unregistered variable.

## Personal resources — class coverage

**Personal Resources & Class Tools → Continuous Resource Bars** adds optional flat styling for
Blizzard's native Health, Primary Power, and Alternate Power bars. Health and
power styling applies to every class, including Mana, Rage, Energy, Focus,
Runic Power, Fury, Insanity, and Maelstrom. Blizzard continues to own values,
power colors, vehicle/form changes, heal/absorb predictions, text, and Edit Mode size,
position, opacity, and combat visibility.

The styled health fill uses the player's class color. Power bars retain their
native resource colors by default; disabling the skin restores native tints.
Health and primary power use the same `Smooth.tga` fill as the unit-frame reskin.

Rogue and Monk have an optional **Energy Color Gradient** checkbox in this section
(off by default, saved per character). It applies whenever the displayed primary
resource is Energy, including the bottom-aligned bar. The fixed linear palette is
deep red `#9D2935` at 0%, terracotta `#BF573B` at 20%, burnt orange `#CE803C` at 35%,
amber `#D9A13C` at 50%, muted gold `#E4CB36` at 65%, then Blizzard's native Energy
color from 80–100%. Mana, Rage, Stagger and all other resource types are unchanged.
Turning the option or primary-bar styling off restores native coloring.
The curve is built once on first visible use; existing native power/mirror updates
drive it, with no new polling, timers or frames. Hidden/disabled bars do not
evaluate the curve.

Primary and secondary bars share Blizzard's Edit Mode bar-width, power-height,
and padding controls.

BetterUI's **Continuous Resource Bars** section also exposes per-character
**PRD width (100–300, in 1-unit steps)**, **Health height (10–30)**, and
**Power / secondary height (10–30)**. These write only the active custom Edit
Mode layout's corresponding size settings through Blizzard's API; they do not
unhide bars, move the display, or change opacity. Native presets must be copied
to a custom layout before these size controls become available. Untouched
controls follow the current native sizes; once customized, the character's
saved sizes are reapplied on login or layout changes. Native Edit Mode size
edits update existing BetterUI overrides when saved. Changes wait for combat
and active Edit Mode editing to finish.

Continuous resources are distinct from segmented points:

| Specialization | Primary resource | Native secondary continuous bar |
| --- | --- | --- |
| Elemental Shaman | Maelstrom | None in this Retail PRD implementation |
| Shadow Priest | Insanity | Mana |
| Balance Druid | Astral Power | Mana stays on the player frame; hidden in PRD |
| Augmentation Evoker | Mana | Ebon Might (Essence remains segmented) |
| Devourer Demon Hunter | Fury | Soul Fragment progress |
| Brewmaster Monk | Energy | Stagger |

Maelstrom is covered by the **Primary resource** option; it is not a separate
alternate-power bar. BetterUI does not invent a duplicate resource or a second
Mana bar for Elemental. Druid primary power follows the native current resource:
Cat Energy, Bear Rage, Balance Astral Power, or caster Mana. The former
Balance-only suppression is removed. Balance can retain a genuinely different
secondary Mana source on the player frame; segmented Cat Combo Points remain
independent. Blizzard remains the data owner and arranges the native bars.
For Monks, Enhanced Stagger is under **Personal Resources & Class Tools → Brewmaster: Stagger & Statue**, independently enabled, with
its uncapped text, severity palette, and existing custom dimensions preserved.

**Personal Resources & Class Tools → Segmented Resources** groups rectangular class-point
displays and their common appearance controls:

| Class | Secondary-resource coverage |
| --- | --- |
| Death Knight | Six independent Rune recharge fills, in native Rune order; duplicate player-frame Runes are suppressed while the replacement is active |
| Druid | Combo Points through the existing Combo Points option; native alternate power when available |
| Evoker | Essence, including partial recharge |
| Mage | Arcane Charges for Arcane specialization |
| Monk | Existing Windwalker Chi and Brewmaster Stagger options |
| Paladin | Holy Power |
| Rogue | Existing Combo Points; empty supercharged slots receive a blue inner outline and fill blue only when occupied |
| Warlock | Soul Shards, including Destruction's fractional shards |
| Demon Hunter, Hunter, Priest, Shaman, Warrior | Native primary/alternate power styling; no invented secondary-point bar |

Only the current class's resource toggle is shown; Monk Stagger/statue and Rogue
poison controls are also shown only for their classes. Continuous-bar controls
distinguish styling from Blizzard Edit Mode visibility, and text/size controls
are disabled with their parent option. Resource size controls refresh without
changing saved values or triggering resource updates.

Chi, Combo Points, Holy Power, Arcane Charges, Shards, Runes, and Essence share
one width, height, and segment-spacing configuration. Their existing enable
choices are preserved. Shared dimensions initialize once from the current
class's previous settings, falling back to another saved segmented layout or
the defaults when none exist. Existing shared values are never overwritten.
Stagger remains separate because it is a continuous bar with its own text.
Rune/Essence refresh work runs only while a visible resource is recharging:
Rune fills update every rendered frame, while Essence retains 20 Hz sampling.
Rune readiness comes from each individual cooldown, including depleted Runes
waiting for a recharge slot, rather than the aggregate `UnitPower` count.
Other resources are event-driven. Restricted secondary-resource values fall
back to Blizzard's native display. This is coverage of native resources, not
new aura/proc trackers such as Icicles or Maelstrom Weapon.

Attachment retries stop at combat entry and resume through the combat-exit
event if setup is still pending. No attachment ticker wakes repeatedly during
combat; active Rune/Essence recharge rendering is independent and continues.

All new master toggles default off. Enabling the corresponding health or power
styling through a checkbox also enables that Blizzard bar once. Hiding it
afterward in Blizzard Edit Mode is respected across reloads, layout updates,
and spec changes. Enabling only secondary resources does not reveal unrelated
health/power bars. Cross-class combat testing is required
before treating this coverage as release-validated.

## Settings window

Individual features can be enabled or disabled from the in-game settings panel.

Type **`/bui`** to open the movable standalone BetterUI editor. It can stay open
beside bags, the character window and spellbook, allowing item/spell drag-and-drop.
**Esc → Options → AddOns → BetterUI** contains an **Open BetterUI settings**
launcher; it closes Blizzard Options when opening the independent editor.
Escape or the close button hides the editor. Controls are built once on first
open and reused, with hidden-panel refresh callbacks suspended.
The editor refits to the current screen on each open; narrow displays scale
the complete layout so fixed-width controls remain accessible. Custom Utility
dragging keeps the moved entry selected at its final group/index, including
when appending to another group.
Both this editor and the Custom Utility group manager are **out-of-combat
only**. Combat entry closes them and cancels editor dragging/focus; open
attempts are rejected until combat ends, without building hidden controls.
They stay closed afterward until explicitly opened. Runtime cooldown/aura
tracking continues independently. Automatic editor refreshes are coalesced
outside combat and skipped when hidden/in combat; reopening reads fresh data.
CDM color-list and aura-list metadata listeners are active only while their
settings section is visible, rather than rebuilding closed panels in combat.

---

## Character Window Improvements

* Displays secondary stat ratings alongside percentages in the character panel.
* Displays Blizzard's equipped average item level and per-item levels on character and inspect frames.
* Displays item levels on equippable items in bags.
* Shows enchant and socket indicators directly on equipped items.
* Adds the same item level, enchant, and socket overlays when inspecting another player.
* Provides separate settings for each overlay type and for character and inspect frames.

---

## Talent Reminders

**Combat & Tracking → Talent reminders** provides opt-in, display-only rules
saved independently for each character specialization:

* Pick one or more **dungeons/raids**, or one specific **raid boss**, from the
  Adventure Guide catalogue. Click encounter rows to select/deselect them;
  selections persist across searches, pages and Dungeon/Raid tabs. A single
  rule can share one requirement across several dungeons and/or raids. Clear
  removes the selection; saved-rule tooltips list every included encounter.
* Require a specific talent from the current class/spec/hero tree, or one of
  your **saved native talent builds**. A talent requires at least one active
  rank. Choose **Require** to warn when the choice is missing, or **Avoid** to
  warn when that talent is taken or that build name is selected. Existing
  rules remain Require rules. Multiple Avoid build names may share the same
  encounters; boss-specific required builds do not suppress raid-wide Avoid
  rules. Build rules check **only the selected saved loadout's name**. Manual
  talent edits and pending point changes do not make a matching build name
  fail; use separate talent rules to require particular talents. A recreated
  loadout with the same name also matches. Rename/update a rule if the expected
  name changes. The tool does not export or compare talent allocations.
* **Add rule**, then use **Check now** to check the current instance. Multiple
  talent requirements can apply together; adding the same requirement updates
  its existing rule. A boss-specific build overrides the instance-wide build.
* Click saved rules to toggle them; **Remove** deletes them. Editing is allowed
  while the feature is disabled without enabling reminders automatically.

Instance checks run after entry, ready checks, talent changes and combat exit.
Boss context is detected before combat from readable target/focus/boss names.
When names are restricted or no boss is targeted, choose **Upcoming boss** in
settings while inside the raid. That choice clears on leaving or ending an
encounter. No boss identity is guessed from hidden information. Preparation and
Talent reminders default to **Mythic/Mythic+ dungeons only**. Enable **Allow
reminders outside Mythic dungeons** in Dungeon Preparation settings to use other
difficulties and raid/world contexts where their existing rules apply. This
account-wide setting does not restrict Rogue Poison or Encounter Poison reminders.
Edit Mode previews remain available anywhere.

The editor uses two visible icon lists: encounters on the left, talents or
saved builds on the right. **Typing filters results immediately**; click a
result to select it, then **Add reminder**. There is no search/choose button
step. Both lists reuse five rows with pagination, filter cached data while
typing, and highlight the selection. Raid-boss mode drills into the chosen
raid's boss list; **Back** returns to raids. Adventure Guide artwork and spell
tooltips provide context. Talent-list refreshes are coalesced and listen only
while the section is visible, with combat/hidden callbacks skipped.

Gold-underlined context/requirement tabs switch each list. Position and width
are edited in Edit Mode, outside the rule-selection workflow. Saved cards show
their enabled state and a separate Remove action.

Warnings are compact clickable icon/text rows with outlined/shadowed text,
without an opaque card, colored stripe, or hover background.
They show the current encounter's artwork/name even for a multi-instance rule.
The compact shared **TALENTS** header remains visible, with a dismiss-all X.
The header's single dismiss-all button shares Preparation's native close-button
style and size through the reminder presentation helper.
Esc → Edit Mode provides a plain Talent Reminder preview for position and width.
Dungeon/raid art uses Blizzard's square journal
search portrait with Blizzard's own UV crop, so its padding does not squash
the image or make it appear small. Encounter artwork is a larger 36-unit
square; the 28-unit talent icon shares its vertical center. Rows anchor
only at their top corners with an explicit height, so multiple rows do not
inherit conflicting center anchors or stretch the artwork.
Click anywhere on a warning to show your configured Talents shortcut in chat.
Open Talents with Blizzard's own button/keybind; the addon deliberately does
not open that window, because opening it from the reminder contaminated native
action-button updates on the tested client. Only the header **X** dismisses
all reminders for this context; there are no individual close buttons.
Dismissal survives ready checks, ordinary refreshes and combat
until the context or committed talent/config changes. **Check now** explicitly
clears dismissal and checks again. It is session-only, not a deleted/disabled
rule. After a Mythic+ key starts, gameplay reminders stay hidden
between pulls, after boss kills and across combat exits. The active-key API
also covers loading/reloading during a run; resetting or leaving the instance
allows checks again. **Check now** cannot bypass active-key suppression.
Edit Mode's independent dim preview works even while solo and does not evaluate
rules or clear dismissal. Width, coordinates and Reset Position are available in
its popup; Advanced opens the rule editor. Gameplay checks resume after editing,
including normal active-key suppression. Talents are never
changed automatically. Pending/staged or unavailable talent data prompts a
recheck rather than claiming a match. Warnings hide and checks pause in combat.
Talent snapshots are cached until native trait changes, and event bursts are
coalesced. No polling, ticker, or per-frame work is added. Profile appearance
copying can transfer the generic reminder layout, but never talent rules.

## Edit Mode Appearance Profiles

Blizzard Edit Mode layouts now select shared BetterUI appearance automatically.
Use the **same account-wide native layout** on your characters: positions, sizes,
fonts and portable presentation follow it, without creating a BetterUI profile
for each character. The first use of an unbound layout seeds its appearance from
the current setup. Apply BetterUI, a native layout save with pending BetterUI
edits, or closing normal advanced settings updates that shared appearance.

Profiles also retain a positive list of selected compatible display features.
Class-independent features (including the Custom Utility framework) can enable
on other classes; class-specific features apply only to the matching class, with
separate class buckets retained in the same layout. Unselected local features
are not disabled. Tracked spells/items, group visibility, acceptable buffs,
poison/encounter choices, reminder rules and per-spell colors stay private.
Custom Utility uses the destination's own entries, not another class's spells.
Custom Utility geometry matches by display order;
destination entries remain intact. Layout switches apply outside combat and
cancel/rebase open placement drafts before changing the appearance. Rename
bindings follow the native rename workflow. Character-specific native layouts
are isolated by character identity even when their names match; built-in presets
have stable preset bindings.

**`/bui → Configuration → Appearance profiles`** shows the active binding. Sharing
is enabled by default and can be paused there. Before the first shared-profile
application on a character/spec, a local appearance-only backup is retained.
For a profile created before feature-selection support, update it once on the
configured character using **Update layout look & selected features**. Normal
settings changes also refresh this selection; automatic geometry saves/logouts
do not replace it with a different character's private choices. Old BUIA1 strings
remain appearance-only.
**Use pre-sync look for this layout** reuses that backup as the current layout's
shared appearance. It does not restore tracked definitions or enable switches.
Blizzard layout export strings still do not contain BetterUI's separate data;
use the appearance export below for another installation.

### Optional copy/import workflow

In the same section, select a saved
character/spec from the compact list, then choose **Copy appearance & reload**.
The destination and copied settings are summarized in the same window.

Only class/spec-independent visuals and BetterUI layouts are copied: shared
resource-bar dimensions, Utility display sizes/spacing/positions, Spell History
layout, preparation-reminder layout, Totem presentation, and CDM readability.
Abilities, items, buff lists, per-spell colors, class-specific tools (such as
Stagger), and feature-enable switches remain unchanged, even when
copying within the same class/spec. Account-wide styling is already shared.

Custom Utility groups match by display order. Their destination entries,
visibility choices and extra groups are preserved; additional source layouts
create empty groups. Other characters and inactive spec profiles are unchanged.

Sources are saved appearance snapshots, not direct reads of other characters'
files. Log into each source character/spec once to register it. They update on
settings changes/close, spec changes and logout. Login placeholders without a
specialization are not listed. Existing source snapshots retain their portable
appearance only.

For sharing between installations, use the secondary **Import / Export strings**
button to switch pages in the **same window**. **Back to profiles** returns to
the source list. **Export current** selects a `BUIA1:` appearance string for Ctrl+C.
Paste it on the destination, choose **Read import** to review the source and
destination, then **Import & reload**. Strings contain the same portable
character/spec appearance as local copying, never tracked abilities, items,
buff selections, feature switches, or class-bound tool settings. Blizzard's
native CBOR/base64 APIs encode data; pasted text is not executed as Lua.
Invalid/oversized payloads are rejected before writes, and editing the text
invalidates a previously read import. The page is cached and combat-blocked
with the profile copier; no overlapping transfer dialog is created. The
appearance window has an opaque background, and the main BetterUI editor
closes when it opens (and vice versa). No compatibility modes or scope
selectors return.

Blizzard Edit Mode layouts, bindings, CVars and other addons' settings are not
copied; use Blizzard's own sharing for native frame placement. The cached
window uses flat charcoal rows, a gold selection marker, paging only when
needed, and screen-size fitting. Combat closes/blocks the window. No polling
or repeating snapshot timer is added.

## Social Window

Class-colors online WoW character names in Blizzard's Friends and Social windows. BattleTags, offline entries, and characters without reliable class data retain Blizzard's native colors. Both legacy and newer Social UI layouts are supported.

The independent **Replace WoW game icons with class icons** option replaces an
online WoW character's game logo with Blizzard's native class icon, circular
portrait mask, and portrait-ring trim when reliable
class data is available. Other games and unknown/offline character data retain
native artwork. Icon dimensions, fading, visibility, summon-button priority and
click behavior remain Blizzard-controlled. Turning the option off restores the
native artwork; no polling, message events, or extra icon files are needed.

---

## Brewmaster Monk Tools

### Personal Stagger Display

Blizzard’s default stagger bar caps the displayed stagger amount at 100% of your maximum health, even though the real stagger pool can grow far beyond that.

BetterUI replaces the Personal Resource Display Stagger bar with a configurable rectangular display, adds the true uncapped percentage and pool value, and hides the duplicate player-frame Stagger bar while enabled. Width, height, and font size are configurable.

Enabling a Personal Resource Display replacement also enables Blizzard's master display setting and the specific Edit Mode component it requires. Existing Always/In Combat visibility is preserved; a fully hidden display changes to Always. Unrelated Health and Power visibility settings are not changed, and enabled prerequisites remain visible in Blizzard settings after the BetterUI feature is disabled.

---

### Black Ox Statue Removal Button

Creates safe clickable buttons that allow quick Black Ox Statue removal using macros.

```
#showtooltip
/click [mod:alt] BUI_Utils_TotemButton1
/click [mod:alt] BUI_Utils_TotemButton2
/click [mod:alt] BUI_Utils_TotemButton3
/click [mod:alt] BUI_Utils_TotemButton4
/cast [nomod,@cursor] Summon Black Ox Statue
```

---

## Windwalker Monk Tools

### Segmented Chi Display

BetterUI can replace Personal Resource Display's circular Chi points with five or six rectangular segments. Filled segments use the cyan Chi palette and empty segments use charcoal. Enable Chi and configure the shared width, height, and spacing under **Personal Resources & Class Tools → Segmented Resources**.

---

## Rogue and Druid Combo Points

BetterUI can replace Personal Resource Display's Combo Points with rectangular segments. Active points use the classic red palette, empty supercharged Rogue slots use a blue inner outline, occupied supercharged slots fill blue, and ordinary empty points use a charcoal background. Enable Combo Points and configure the shared dimensions under **Personal Resources & Class Tools → Segmented Resources**.

---

## Rogue Tools

### Poison Reminder

Shows compact clickable poison icons when an applied poison falls below Dungeon Preparation's minimum duration during dungeon preparation (**34 minutes by default**), below **five minutes during an active Mythic+ run or encounter** (including between pulls in a running key), below five minutes outside dungeons, or a poison from the established setup is removed. Exactly the threshold passes. Dungeon entry/exit, key start/reset and encounter transitions refresh the policy; existing combat deferral and restricted-aura handling remain in effect. Placement uses Edit Mode, and poison icons keep stable slots while applying them. PvE suggestions use Instant plus Atrophic Poison for Outlaw and Subtlety; PvP mode uses Wound plus Crippling Poison. Assassination suggestions account for Dragon-Tempered Blades and can guide a two-lethal, two-non-lethal setup. Applying one suggestion leaves the remaining setup icons visible, while alternate poison choices still satisfy their matching slots.

Under **Personal Resources & Class Tools → Rogue**, configure poison behavior.
Esc → Edit Mode provides position, icon size and gap controls using plain dim
preview slots, even with no warnings. Icons use black borders, centered white
duration text and amber missing-poison markers. Short-duration warnings show
remaining time without an overlapping warning glyph.
Secure click behavior is preserved; appearance and positioning changes wait
until combat ends. Preferences remain per-character.

For **PvE Dragon-Tempered Blades**, Crippling is not recommended or refreshed:
the normal reminder accepts a three-poison setup. PvP suggestions are unchanged.

#### Separate encounter poison reminders

**Personal Resources & Class Tools → Rogue: Encounter poison reminders** is a
separate opt-in display with specialization-keyed rules. Search and
select a dungeon or raid using the **same instance catalog as Talent Reminders**.
By default the reminder applies to the **whole instance**. Optionally choose a
boss inside that instance and **Before encounter / After its defeat**. A boss
missing from the suggestions can also be entered by exact English name with
**Enter / Use exact name**. Select one learned poison icon and **Add reminder**.
No instance/encounter IDs or typed instance names are required. There are no named
loadouts, rule names, talent-build profiles, priorities or generic trigger builder.

For King's Rest, select its second boss, **After its defeat**, and **Wound**.
The separate clickable reminder appears once when that poison is missing; it does not
replace the normal reminder's poison selection or automatically cancel anything.
During normal play it is a compact icon with a small **x** dismiss button, without
a header. Apply the poison or dismiss it and that reminder stays quiet for the
rest of the instance visit/run, even if the poison is later removed. Retargeting,
ordinary refreshes and same-instance loading do not replay it. Leaving/re-entering
the instance, starting/resetting a key, or reloading the UI starts a fresh session.
Use Edit Mode for a non-clickable position/size/spacing preview; the gameplay
casting row and its plain combat notice retain their existing behavior.

Before-encounter reminders use a readable target/focus boss name or the current
encounter name. Names match exactly, ignoring case and surrounding whitespace;
this feature supports **English names only**. After-defeat reminders use
successful encounter events (including their public English names) and, outside
M+, available native completion state. New instance visits and key resets clear observed
progress; a mid-key reload cannot reconstruct unobserved kills. Restricted
identity/aura data does not create guessed reminders. In combat a pre-created,
non-secure notice can appear and be dismissed immediately, including during
chain-pulls. Native secure visibility hides the casting-button sibling in combat;
out of combat an undismissed notice becomes clickable again. Existing preparation/running-key thresholds remain unchanged in
the normal poison reminder.
"Before encounter" does not infer the next boss from dungeon progression:
target/focus the boss before pulling. A match only discovered in combat cannot
create a pre-pull clickable button retroactively.
For a regular add, enter its exact English name and use **After its defeat**.
The reminder remembers configured enemies observed through target, focus or
nameplate tokens and waits for a matching public `UNIT_DIED` GUID. Disappearing
nameplates do not count as deaths. The kill can be recorded during combat, but
the visual poison reminder appears immediately; click-to-apply is available out of combat. Restricted/unobserved
enemy identities cannot establish a kill, and a rule added after a kill cannot
reconstruct it retroactively.

Poison and Dungeon Preparation reminders share one presentation helper:
charcoal header strips, 22-unit headers with a 2-unit gap, opaque black icon
edges, matching icon crops, native fonts and 40%-opacity previews. Icon size,
spacing, saved positions, tracking and lock/header visibility remain controlled
independently by each feature. The shared styling does not add timers or hooks.

---

## Unit Frame Enhancements

### Health Bar Overlays

Adds absorb value to health bars (requires Interface->Display->Status Text to be 'Both'):

* Current HP
* HP percentage
* Absorb values

---

## Bar Textures & Resource Colors

The original Smooth bar texture is also available to other addons through
LibSharedMedia as **BetterUI Smooth**. BetterUI must be enabled, and the receiving
addon must support LibSharedMedia status-bar textures (Platynator does). The
library can come from the receiving addon; BetterUI does not bundle a second copy.

**Icon artwork crop** is an account-wide **0–12% per-edge** slider, default
**8%**, with staged icon previews. Search spell names/IDs or bag item names,
enter `spell:ID` / `item:ID`, or drag an item/spell onto the search field or a
sample. Click a result to compare the same artwork as **native Action bar, CDM,
Custom Utility, and Aura** icons on a neutral gray panel where black borders
remain visible. CDM/Utility/aura samples use the current square/border options;
the native action-bar sample remains uncropped. Search is cached, and the chosen
preview icon is not saved or applied to real spells. For borderless HD packs,
try **0%**. Press **Apply & reload** to save it and rebuild renderer-owned icons.
There is no automatic HD-pack detection. Crop changes only texture coordinates,
not dimensions, spacing, hitboxes, masks, borders or cooldown-sweep bounds.
Applies to square CDM/Custom Utility/tracker icons, styled square auras and Totems,
Spell History and cropped equipment-slot/picker artwork. Native action-bar and
uncropped round icon presentations retain their existing behavior.

**Frames & Visuals → Bar Textures & Resource Colors** offers account-wide
**Default**, **Flat**, **Smooth**, **Soft**, and **Dim** fill presets. Default
preserves each feature's existing mix of flat and shaded fills. Soft is a subtle
original grayscale gradient; Dim is a darker, low-contrast variant. Presets
cover styled unit-frame health/power/absorb bars, PRD bars, segmented resources,
Stagger, Maelstrom Weapon, Blade Flurry, player/attached cast bars, CDM tracked
bars, Damage Meter fills, Boss Abilities, and Objective Tracker progress/timers.
Existing border geometry, icon masks, backgrounds, values and semantic colors
are preserved; this selects fill artwork rather than changing clipping masks.

The resource selector has independent RGB colors for Rogue/Druid Combo Points,
Rogue supercharged points, Chi, Holy Power, Arcane Charges, Soul Shards, Runes,
Essence, Maelstrom Weapon, Blade Flurry and Stagger's three severities. Stagger
thresholds and the distinction between filled/empty supercharged points remain.
Other health/resource/class/reaction and cast-state colors keep their normal
behavior or existing dedicated settings.

Texture and color changes are staged in local previews; **Apply & reload** saves
and rebuilds bars, including secure aura-owned fills, without later touching
their exported regions. **Default color** clears the selected override;
**Restore defaults**, then Apply, restores all appearance defaults. Closing the
section discards drafts. Configuration is shared across characters/specs, with
separate keys for each class/resource. A full client restart is required on
initial installation for the new modules and texture files.
Texture/resource selectors use cached addon-owned lists rather than Blizzard's
shared scrolling-menu implementation. Lists close on outside click, Escape,
combat entry, or settings closure. This avoids that native menu close/reset
path without altering global menu/ScrollBox code.

## Edit Mode highlight opacity

**Frames & Visuals → Edit Mode → Selection highlight opacity (%)** adjusts native
Edit Mode box borders, fill and hover artwork without dimming labels or changing
dragging/selection. It is account-wide, defaults to 100% (native appearance),
and supports 0–100%. Art alpha restores when Edit Mode closes or the setting
returns to 100%; native selected/hover states retain their relative brightness.
No polling or protected layout changes are added. A full client restart is
required when first installing the new module.

## Player Cast Bar

**Appearance → Text size (normal mode)** controls both the spell name and cast
time (8–24, default 12), saved account-wide. **Monk: Resource Cast Bar → Cast
text size** is an independent per-character setting for the resource-positioned
mode. Selecting one mode never replaces the other size. Native alphabet-specific
font faces are retained in cached, uniformly sized outlined families; name/time
alignment is preserved. Changes use the existing combat/empower/Edit Mode
deferral, and native fonts restore with the cast-bar skin.

Optional rectangular styling for Blizzard's player cast bar. The spell name and remaining cast time are placed inside the bar, ornate artwork and the moving spark are removed, and flat semantic cast/channel colors are shown over a charcoal background. Width and height can be adjusted independently. Position and overall scale remain controlled by Blizzard Edit Mode.

Completion cosmetics are reapplied synchronously after the native finish-FX call,
covering native OnUpdate completion and spell-stop ordering. This keeps the full
atlas/white tint or completion glows from flashing through between repair frames,
including in Monk resource placement. Native animation/control state stays owned
by Blizzard; no extra polling or timer is added.

Account-wide controls under **Frames & Visuals → Player Cast Bar** are grouped
into **Appearance** and **Placement**, with a shortcut to Blizzard Edit Mode.
Size controls disable when styling is off without clearing saved dimensions.
Opening or refreshing the settings panel does not save dimensions or restyle
the bar. Manual edits refresh only Player Cast Bar through its existing queued
apply and combat/empower/Edit Mode deferral path; dimensions are local UI units
and Edit Mode scale changes their visible size.

---

## Shared square cooldown icons

Essential/Utility CDM charge counts use the larger native outlined
`GameFontHighlightOutline` font, matching Skyriding's Second Wind counter,
when BetterUI CDM tweaks or square styling is enabled. Custom Utility and the
General Utility battle-res charge count use the same font. Charge counts are
cyan (`#00FFFF`), including Skyriding; duration text is unchanged. Existing corner
anchors are retained. Native CDM counts also receive a non-compounding 7/6 local
scale multiplier (12pt becomes approximately 14pt before viewer scaling), since
switching native font faces alone does not enlarge their Roman glyphs. Existing
anchors, count visibility and charge calculations are unchanged. Native CDM
counts restore their previous FontObject when this styling is disabled.

Under **Combat & Tracking → Cooldown Manager → Icon readability**, enable
**Square icons — CDM & Custom Utility (reload)**. This account-wide appearance
option is independent of the CDM-enhancements switch and defaults off. It
applies to Essential/Utility CDM, Buff CDM, tracked buff-bar icons, BetterUI's
additional CDM/General Utility trackers, and Custom Utility live/editor icons.

The style removes rounded masks/trim and uses the shared artwork crop (8% by default) to conceal
the artwork's missing corners. Native icon grids deliberately use a negative
padding offset (`padding - 4`); square art compensates by insetting half that
offset on each side (normally 2 UI units). This makes padding 1 retain a gap
instead of touching. Grid offsets and artwork scale together. Custom Utility
uses the same two-unit inset and negative grid offset; other addon-owned and
tracked-bar artwork use a 1.5-unit inset where that grid offset does not apply.
**Black borders on square icons (reload)** is a separate optional
four-screen-pixel border, off by default, drawn inside those same inset bounds.
Border thickness compensates for effective icon scale. Native charge/stack
counter frames draw above square borders and glows, while their
font and corner anchors remain unchanged. Custom Utility counts and editor
numbers use a separate top text layer for the same reason. In square mode,
range shadows and cooldown widgets follow the cropped icon bounds. Swipes and
edges use square artwork; Blizzard still owns range visibility/color, timer
values, charge counts and swipe direction. Charge recharges retain a square swipe even when
native CDM normally displays only its decorative edge; native icon tint and
desaturation remain unchanged, so available charges can stay colored. The
black recharge swipe uses **50% opacity while at least one charge remains**;
at zero charges it retains the normal darker cooldown shading. The same rule
applies to Custom Utility in either icon style. Restricted numeric counts are
never evaluated by a Lua curve. Native CDM's charge-display boolean (or Custom
Utility's ordinary cooldown predicate) selects opacity through the explicitly
secret-safe Boolean color API; absent usable state retains normal shading. Single-charge
bookkeeping records and colored buff-duration sweeps are left unchanged. The
decorative edge is transparent to avoid an opaque rotating white square.
Rounded finish-flash artwork is
suppressed in this mode, separately from proc glows. General Utility and added
aura trackers apply the same cooldown geometry before renderer ownership.
Active glows use those same four-pixel edges in gold, drawn over the black
border, plus Blizzard's feathered eight-piece rectangular `GlowBorder` halo.
The native corner/edge artwork has a six-screen-pixel outer falloff at 75%
opacity, with the solid gold core dimmed to 30% so the effect reads as light
instead of paint. This halo does not change icon layout or padding.
RTB and Custom Utility retain their
pulse timing with 20–100% brightness in square mode; Opportunity and steady CDM
procs remain steady. No chasing-edge animation is used. CDM procs retain native
proc visibility. No new glow artwork or animation
sheets are used. Turning square mode off restores the rounded glow artwork.
It does not stretch artwork, resize native frames, or
change Edit Mode layout. Native countdowns, range feedback and proc effects
continue to operate. Newly acquired native items during combat wait until
combat ends for mask changes.

Both enabling and disabling intentionally reload the UI: custom aura icons are
styled before native renderer ownership, and rounded restoration uses fresh
native frames rather than touching renderer-owned objects live. Fully restart
WoW when first installing the new module. Visual and combat/taint validation
in the client remains necessary.

## Centered cooldown rows

Enable the per-viewer controls under **Combat & Tracking → Cooldown Manager →
Icon row alignment**. Essential, Utility and Buff CDM have independent choices,
saved per character and off by default. CDM enhancements must be enabled.

For example, a six-icon row followed by three icons keeps those three centered
beneath the six. The widest populated row defines the center; full rows,
single rows and native spacing remain intact. Native anchor writes invalidate previous
centering snapshots, including when a spec switch reuses an icon at coordinates
equal to its old centered position. No-op layouts do not discard restoration data.
Blizzard's Left/Right setting still determines
icon order. This adds a BetterUI alignment override, not a third native enum.

Horizontal icon grids only: vertical layouts and tracked buff bars are not
rearranged. Buff CDM currently uses one native row/column, so its centering
choice has no visible effect until a supported multirow layout exists.
Icon dimensions, padding, viewer anchors and native Edit Mode settings are
unchanged. A synchronous native layout post-hook applies the offset before
the native Left/Right result is rendered, including during combat for public,
unprotected icons. Protected layouts still defer atomically until combat ends. No native
layout/dirty/update calls, layout-table writes, polling or new recurring timer
are added. Disabling restores anchors still owned by BetterUI and preserves
newer native/pool positions. Initial installation requires a full restart.
Live combat/Edit Mode/taint validation remains necessary.

## Outlaw Roll the Bones tracker

Under **Combat & Tracking → Cooldown Manager → Additional trackers**, enable
**Roll the Bones — right of buff icons (Outlaw)**. Requires CDM enhancements.
One box follows Buff CDM size/scale in Hit Combo's position. Active outcomes
(**One of a Kind, Double Trouble, Triple Threat, Jackpot**) display their native
icon and duration; with no matching aura, a dim red Roll the Bones icon and `!`
warn that the buff is missing. Outlaw only,
saved per character, default off. No tooltip or extra aura polling is added.

Uses verified self-buff aura IDs **1214933 / 1214934 / 1214935 / 1214937**, rather
than requiring CDM to link them to its Roll the Bones cast entry. Blizzard owns
active-aura selection, icon and cooldown rendering. In-game validation of the
four outcomes remains necessary.

Triple Threat and Jackpot show a golden edge glow matching Custom
Utility's native artwork and pulse intensity (45–100%, 0.8 seconds per phase),
without an additional orange tint. Two pulses finish at transparent after
3.2 seconds. A successful player Roll the Bones cast opens one finite animation
window on an addon-owned parent. The current cast ID **1214909** was verified
from live SENT/SUCCEEDED events; legacy/base ID 315508 is also accepted. Duplicate
public cast GUIDs are ignored. Native slots reveal the glow only for Triple
Threat/Jackpot, without exposing aura state. Vanish, Keep It Rolling, combat
resets and native frame rebuilds do not open another window. Existing buffs on
enable, or outcomes gained outside a new roll, do not trigger it. Buff removal
hides its native glow; disable stops the window. One of a Kind and Double Trouble do not glow. No
addon aura-state reads, polling, or glow-expiration timers are added. Sound
alerts can be enabled independently for **Triple Threat** and **Jackpot** in
the same settings group. Both use the selected 1.2-second vintage cash-register
edit (CapsLok, CC0; see [sound attribution](../Sounds/README.md)). The **RTB alert volume (%)** slider
offers 0–100 in 10% steps; **Preview RTB sound** plays at the selected level.
Volume is specific to these alerts, not a global audio-setting change. Master
volume/mute still applies. Volume zero unregisters the sounds. Sound choices
and volume are saved per character; sound toggles default off.

`C_UnitAuras.AddAuraSound` registers native **Added** triggers, without Lua
reading active aura identities. Changes replace old registrations rather than
duplicating them; leaving Outlaw, disabling the tracker, or disabling CDM clears
them (protected refreshes defer until combat ends). Preview playback stops when
the group is hidden, another preview starts, or combat begins. Fully restart
WoW when installing the new audio module/assets for the first time.

### Opportunity at six stacks

Enable **Opportunity — steady glow at 6 stacks** in CDM's Additional trackers.
It adds a persistent native-gold Custom Utility-style edge glow to Opportunity
**only when already tracked in Buff CDM**, either as an ordinary buff icon or
the icon beside a tracked buff bar. It recognizes public linked-aura metadata
and both verified self-buff variants (`195627`, `473192`); tracking Pistol Shot
is not required. It does not add an icon,
sound, pulse or timer. Below the current six-stack cap, or without the aura,
the glow is hidden. Blizzard's application-bar renderer owns the stack threshold;
BetterUI never reads or compares restricted stack values. The overlay follows
native icon visibility and scale, and is reused safely when CDM pools/reorders
frames. Outlaw only, per-character, disabled by default; requires CDM enhancements.

## PRD Health and Power text

**Continuous Resource Bars → Text** provides independent **Health text size**
and **Power text size** sliders (8–24, default 12), plus Left/Center/Right
alignment for each (default Right). Power settings also cover secondary power
bars and the shared primary-power replacement. Existing number/percentage toggles
are preserved. Text stays inside a four-unit inset; when number and percentage
are both enabled, each uses its own half-width cell to prevent overlap.
Fonts preserve Blizzard's alphabet-specific faces with a white outline.
Native text fonts, alignment and anchors restore when styling is disabled;
no resource amounts are read or combined to apply the layout.

## Shared bottom-aligned primary resource

Under **Personal Resources & Class Tools → Continuous Resource Bars**, enable
**Bottom-aligned primary resource; hide duplicate player power**. It is opt-in,
saved per character, and available to every class. The existing Energy-layout
preference is preserved under the broader label. Personal bar styling and
primary power styling must also be enabled; enable segmented resources
separately. When segments are present, power follows their shared width;
otherwise the PRD width control sizes the power row. The native power-height
control applies in either case. Edit Mode-hidden bars are not forced visible.

While native PRD power is actually visible, an addon-owned power bar sits below
the segmented bar with a four-unit anchor gap. Rogues and Druids keep their
original combo-point anchor; Monks use the shared bounded rows described below.
Neither the PRD root nor its native bars are resized or moved.
The sibling forwards native range/value/color updates without Lua arithmetic.
Native power artwork is alpha-suppressed, including its full-power
flash; the sibling uses the same two-unit outward borders as the point/Blade
Flurry bars. Native PRD Health retains its own layout. With Unit Frame styling enabled,
the player's duplicate primary-power row/text/divider hide and the owned health
fill expands into its space. Hiding PRD or disabling the layout restores that row
and the normal health bounds. Native source updates cannot expose a hidden
power mirror. No power bar is reparented or assigned zero height.

This includes Fury, Rage, Focus, Mana, Runic Power, Insanity, Maelstrom and
Astral Power, not just Energy. Druid Cat → Bear → Balance changes reuse the
same row during combat. Mistweaver Mana uses the shared Monk slot and hides
duplicate player Mana. Elemental/Balance secondary Mana remains when it is a
different resource. The row is prepared while a combat-only PRD is hidden so
its first combat requires no allocation. Visibility/form/spec hooks coalesce
updates without polling; protected geometry waits for combat exit.

Native full-resource alert frames remain transparent while PRD styling is
active, including native animation restarts; their alpha restores on disable.
Text visibility is also enforced after font/color resets so disabled fallback
percentages cannot reappear on refresh and then disappear on hover.
The shared layout choice, PRD text sizes and alignments participate in appearance
copy/import/export. Refresh an older source snapshot to include these new keys.

## Monk Resource Cast Bar

Under **Personal Resources & Class Tools → Monk: Resource Cast Bar**, enable
**Cast bar above personal resources (all Monk specs)**. This opt-in is saved per
character and works in Brewmaster, Mistweaver and Windwalker. The existing
Blizzard player cast bar moves into the resource slot instead of creating a
second cast tracker: casts, channels, interruptions and empowered casts retain
their native timing and state. Its normal screen position has no duplicate.

Monk resources share a fixed-height presentation frame at the PRD's bottom
edge, using the same baseline as Rogue Combo Points. Energy (or Mana
in Mistweaver with the resource layout enabled) occupies its bottom row;
Chi/Stagger use the shared upper resource row; the cast bar is four units above
that row in Brewmaster/Windwalker, even if their resource replacement is disabled.
Mistweaver has no upper resource: its cast bar sits four units directly above
Mana instead, without moving the Mana row. This applies both to the shared
bottom replacement and the native Mana bar when the bottom layout is disabled.
No Energy row
extends below the shared layout into CDM. Native PRD anchors/sizes stay untouched.
The upper resource row's bottom coincides with PRD bottom; primary power starts
four units below it. No copied center/top Edit Mode anchor or compensating
screen offset is used. Native height changes therefore cannot introduce a
different gap relative to the PRD bottom. Rogue layout is unchanged.
Brewmaster additionally compensates for the native Stagger alternate-power row
that Blizzard still includes in PRD height while its art is hidden. This is
the alternate row's actual height plus native padding, weighted by the PRD's
vertical anchor (full for Top, half for Center, zero for Bottom). Windwalker's
accepted position is unchanged. This adjusts only the owned presentation frame.
Width and upper-row height are shared with
Segmented Resources (width 100–400/default 200, row height 6–30/default 14);
the section exposes both and an independent cast-bar height (6–30/default 10).
Stagger's standalone width/height are preserved but inactive in this shared mode.
The rectangular player
cast-bar appearance applies while selected, even if ordinary player cast-bar
styling is off. Ordinary width/height controls are disabled during this mode.

Edit Mode temporarily restores the normal cast-bar location and captures its
new position on exit. Disabling the resource mode restores that position and
the saved ordinary styling choice without changing either preference. Combat
and empowered-cast layout changes defer through the existing cast-bar lifecycle.
Enabling requests only the PRD master prerequisite, not Health/Power visibility.
No additional cast events, polling loop or duration calculation is introduced
by the placement helper. A client restart is required for its new TOC entry;
cross-spec, casting/channeling and combat appearance still need live validation.

## Subtlety Ancient Arts glow

**Combat & Tracking → Cooldown Manager → Additional trackers → Ancient Arts —
steady proc glow (Subtlety)** adds a persistent gold highlight to the existing
Ancient Arts buff icon, including the icon beside a tracked buff bar. It is
per-character, off by default, and requires CDM enhancements and the aura tracked
in Buff CDM. No extra icon, timer bar or pulse is created.

The actual proc aura (1269163) drives native visibility, not talent selection
or Shadow Techniques stacks. Square mode uses the shared soft square gold halo;
rounded mode retains native proc-glow artwork. The owned host is prepared out
of combat and can follow unprotected CDM icons on first combat acquisition.
Protected moves defer; pooling, proc consumption and feature/spec disabling
clear the highlight. No restricted aura reads, stack calculations or polling.

## Tricks of the Trade

**Personal Resources & Class Tools → Rogue: Tricks of the Trade** is a per-character opt-in
overlay for the spell's existing **Essential CDM**, **Utility CDM**, and
**Custom Utility** spell icons. It does not create a standalone reminder icon.

Three presentations distinguish the native player aura states:

- **Missing:** dim, desaturated red Tricks artwork (45% opacity, matching RTB
  and Hit Combo) with a red **!** when ready. No opaque backing. Shown only
  with the warning gates below; while cooldown runs, its timer replaces the !.
- **Armed / waiting for damage (57934 or 1224098):** blue-tinted icon with a blue
  remaining-duration sweep and centered native arming-window countdown.
  Gold is reserved for actual threat redirection.
- **Actively redirecting (59628):** normal icon, **gold remaining-duration sweep**
  matching Bloodlust for regular Tricks, and centered native seconds/minutes/hours
  countdown. The gold sweep also applies with **So Tricky**, using the actual
  extended duration with a centered countdown. The blue armed sweep is
  retained for both variants.

Live player snapshots identified armed aura **57934 without So Tricky** and
**1224098 with So Tricky** (ContextuallySecret). Both use the same native slot;
the talented version is user-confirmed working. The non-talented mapping and
latest same-identity refresh correction still require live confirmation.

Live cooldown probes confirmed that 1224098 is held before the first hit
(`isEnabled=false, isActive=false`) and starts afterward (`true, true`), while
57934 reports no active cooldown in that talented setup. Without So Tricky,
57934 itself is held before damage (`duration=0.001`, both flags false);
the fallback ignores that placeholder instead of treating it as a cooldown.
Custom Utility resolves public spell overrides
before querying cooldown/charges; no synthetic 30-second timer or native
action-button changes are used.

Active redirection takes priority if both phases are present. An addon-owned
dark cooldown beneath the aura layers follows the equipped variant's native
spell duration: 57934 without So Tricky, 1224098 with it. An active timer from
the other variant never overrides that selection. If talent knowledge is
unavailable, a public spell override is used instead.
Native base icon/cooldown alpha is suppressed while the overlay owns the icon,
independently of So Tricky/warning scopes, and restored on pooling or disabling.
The fallback is visible when no aura layer covers it. Other Rogues'
applications do not count. No cast-based estimate determines the phase.
Normal/armed/active presentation inherits the containing CDM/Custom Utility
frame's opacity, without extra cooldown-icon dimming. Running cooldowns remain
desaturated. Only the missing warning applies the custom dim red artwork.
The optional gold sweep uses a separate native aura container beneath an
external opacity gate. No refresh accesses its renderer-owned button subtree;
the active timer is rendered independently and remains visible with So Tricky.

Same-identity CDM refreshes retain the overlay and original-art suppression,
instead of exposing regular artwork until a delayed reattachment. Verified
reuse for a different spell still clears the overlay immediately.

A red **!** marks a missing buff only when **So Tricky (441403) is selected**
and the corresponding location warning is enabled. Dungeon and raid warnings
default on; arena and battleground warnings are individually opt-in. There is
never an open-world missing-buff warning. Active duration is independent of
these warning gates and works without So Tricky.

Uses native helpful-aura filters rather than addon aura queries or estimated
cast timers. CDM identities are cached by public cooldown ID for restricted
updates, with deferred protected attachment and pooled-frame cleanup. Custom
Utility entry/group/spec changes clear their old overlays. Full restart required
for the module; actual armed/redirecting IDs, one-hour behavior, initial-combat
acquisition and warning masking still require in-game confirmation.

## Assassination bleed coverage

**Personal Resources & Class Tools → Assassination: Bleed coverage**
offers character-specific opt-in coverage in **all locations**, including open
world/dummies, every dungeon difficulty, raids and PvP. There is no instance gate.

### Gameplay display: CDM bleed icons

Track **Garrote and Rupture** in Essential, Utility, or Buff Icon CDM. Their
native duration text is moved to **top-center** and the gold aura sweep is
suppressed. Actual black ability-cooldown sweeps remain unchanged. Each icon has
its own smaller **bottom-center** coverage text, such as `4/6`, matching the
native duration's font face, outline and local scale at **85% of its size**:

- **Green:** this bleed covers all currently engaged enemies (nonempty set).
- **Red:** coverage is incomplete, or there are no engaged enemies.

Garrote and Rupture totals are independent, rather than repeating the paired
coverage count on both icons. Native timers remain native; this layer does not
query restricted auras or inspect rendered widgets to derive bleed presence.
Pooled reuse/disable restores native timer anchors and aura swipe color.

### Prediction model

**This is a predictor/modeler, not a conventional bleed tracker.** It models
applications and spreading from successful casts instead of directly observing
every server aura. Its denominator consists of living, attackable nameplate units with a readable threat-table
  entry for the player, a party/raid member or their pet (including status 0), or
  an unexpired modeled own bleed application. This lets a dummy with no threat
  entry count after your successful application. An untouched scripted NPC fight
  still does not qualify. Without readable threat, untouched nearby enemies are
  not assumed hit merely because you cast an AoE.
An unknown threat state alone is not counted as engagement.

**BleedPrediction:** live dungeon testing confirmed direct Garrote and
Rupture queries are restricted. A separate model now tracks successful casts:

- Pre-cast target and CP snapshots bind direct applications to the correct unit.
  Garrote lasts 18 seconds, or 24 with Razor Wire; Rupture uses `4 + 4 * CP`.
  Restricted CP assumes a readable maximum (the perfect-play assumption); if
  neither is readable, a Rupture duration is not invented. CP bonuses not exposed
  in that snapshot are not currently modeled.
- Direct refreshes add remaining time capped at 30% pandemic carryover.
- Current Crimson Tempest **1247227** assumes all engaged enemies are in range.
  It copies the longest predicted remaining Garrote/Rupture to **up to two**
  recipients per bleed, preferring missing/shortest coverage. Actual recipients
  are not observable; the two bleeds are modeled independently.
- Readable own aura expiration/absence updates correct model entries. Predictions
  expire through one cancellable next-expiration timer, not recurring polling.
- Unexpired predictions survive nameplate disappearance by public enemy GUID.
  Returning enemies recover remaining timers, even with a different plate token;
  hidden enemies do not participate in visible counts or new spread selection.
  Expiration continues offscreen, confirmed deaths clear the cache, and private
  identities are never used to guess which cached enemy returned.
- Reload or instance/spec exit clears the model; hidden applications cannot be
  reconstructed. Immunities, missed/restricted cast identities, queued
  target/resource changes and additional application mechanics such as
  Indiscriminate Carnage are not fully modeled in this first version.

This assumes deliberate spreading but is not an exact server hit counter, even
with perfect play. Exact
spell getters are preflighted with `ShouldSpellAuraBeSecret`; forbidden spell
lookups are skipped. Secret aura/caster data and another Rogue's first matching
instance are inconclusive. Two readable absences or a confirmed missing required
bleed establish incomplete coverage; both own applications establish full coverage.
No indexed aura enumeration, protected-widget inspection or Scent of Blood cap.
It observes nameplate
add/remove and unit state events, coalesces bursts, and ignores ordinary damage
events when the dead/alive state hasn't changed. Threat updates sample only the
affected plate when its token is available; roster/global changes refresh all.
Aura changes update only the affected unit; restriction changes invalidate cached
coverage on the next frame. No nameplate-frame access or repeating polling.
Enable enemy nameplates; compare the counters before/after hitting dummies,
then a dungeon pack. The count covers available plate tokens, not every mob in a pull.
The new module needs a full client restart.

## Assassination Envenom

**Personal Resources & Class Tools → Assassination: Envenom → Show Envenom
duration bar** tracks the actual Envenom buff (32645) in the Blade Flurry slot,
four units above Combo Points. It follows PRD visibility and hides when the
buff is absent. Blizzard handles the duration, refreshes and expiration; there
is no CP-based duration estimate, aura query or repeating timer.

Uses shared Segmented Resources width, with independent per-character height
(6–30, default 10), font size (8–24, default 12) and Left/Center/Right text
alignment. Countdown is numeric without a seconds suffix. The default poison
green is customizable under **Bar Textures & Resource Colors**. Edit Mode
shows a static preview. Enabling it does not change the Outlaw preference;
switching specs hides the previous bar. Defaults off.

## Outlaw Blade Flurry

When enabled for Outlaw, Edit Mode shows a static orange Blade Flurry preview
even without the buff. It uses the live bar's position, dimensions and font
settings; exiting restores native aura rendering and removes the preview.

Under **Personal Resources & Class Tools → Outlaw: Blade Flurry**, enable
**Show Blade Flurry duration bar** for an orange remaining-duration bar directly
above the segmented combo points. It shares their width, has an independent
height control (6–30, default 10), and follows Personal Resource Display
visibility. It disappears when Blade Flurry is absent. Outlaw only, saved per
character, disabled by default. Blizzard renders the actual buff duration and
countdown; no aura enumeration, polling, or addon-side duration arithmetic.
**Countdown font size** is independently adjustable from 8–24 (default 12).
The numeric countdown omits a seconds suffix. **Text alignment** offers Left,
Center and Right (default Right), with a four-unit inset at either edge. It
draws above the border, including on thin bars, and keeps a four-unit anchor
gap above Combo Points even with the Energy layout enabled.
Live font updates change only addon-owned multilingual FontObjects, never the
renderer-owned countdown region.
Enabling requests PRD visibility without revealing native health/power bars.
Fully restart WoW when first installing the new module.

## Enhancement Maelstrom Weapon

**Personal Resources & Class Tools → Segmented Resources → Show Maelstrom
Weapon (Enhancement)** adds blue stack segments inside the Personal Resource
Display. Shares width, height, and spacing with Chi/Combo Points. Blizzard's
native aura renderer supplies the stack fill; the client-reported stack limit
determines the segment count, including talent changes. Empty segments remain
charcoal when the buff is absent, with transparent gaps and no continuous
background strip. Each segment uses Blizzard's native application-bar renderer;
Lua never compares the stack count.
If BetterBlizzPlates is installed, disable its **Shaman: Maelstrom Weapon Combo
Points** option to avoid a second, circular stack display. Enhancement only,
per character, defaults off.
Visibility follows the PRD. No aura-value queries, polling, or recharge ticker.
A full client restart is required when first installing the new module.

## Copy Chat

**`/buicopy`** opens a selectable plain-text snapshot of the currently selected
chat tab (fallback: default chat). Select with the mouse or **Ctrl+A**, then
**Ctrl+C**. Hyperlink labels, typed URLs and Unicode are preserved; visual markup
is removed and restricted/encoded identities are omitted or redacted. The copy
window has **Select all** and **Refresh snapshot** controls. It does not modify
native history or send messages. Escape/close clears its text and keyboard focus.
Copies up to the newest 2,000 buffered messages / 200 KB, showing copied and
unavailable-line counts. Only already-buffered accessible messages are included;
no message listener, polling or saved history is added.

## Mouseover visibility

**Frames & Visuals → Mouseover visibility** is an account-wide opt-in replacement
for grouped hover fading. **Disable Mouseover Action Settings before enabling it**
so two addons do not control the same alpha. No settings are imported automatically.

Use **Configure frames and groups**:

- **Individual frames:** enable a rule for any ungrouped frame. Unconfigured
  frames retain their existing behavior.
- **Linked groups:** create up to eight groups and select their members. Hovering
  any member reveals all members; moving between them preserves visibility.
  A frame belongs to at most one group, whose rules replace its individual rules.
- Both individual frames and groups have independent **Always show in** choices
  for open world, dungeons/M+, raids, delves/scenarios, arenas and battlegrounds.
  Unchecked instance types use hover visibility.
- Each rule has hidden opacity, hide delay, fade-in and fade-out controls. Defaults
  are 0% opacity, 2.5 seconds of grace, 0.16-second reveal and 0.25-second fade.
- **Always show in combat (any location)** is available on every individual and
  group rule. It reveals immediately in combat, independently of the instance
  checkboxes; after combat the usual instance/hover/delay policy resumes.
- Supported roots: action bars 1–8, stance/shapeshift and pet bars, minimap, bags,
  micro menu, XP/reputation bars, Objective Tracker, player buffs/debuffs, chat
  windows, native Damage Meter windows, **General Utility**, and each configured
  **Custom Utility group** separately. Utility groups can also join linked hover
  groups. Their rules bind to stable group keys, not temporary frames or list
  positions; reordering and spec changes don't transfer a rule to another group.
- **Party / raid control panel:** covers expanded and collapsed presentations,
  including the narrow collapsed toggle tab outside the offscreen panel bounds.
- **Unit frames:** Player, Target, Focus, Pet, target-of-target/focus, regular and
  compact Party, Raid, Boss and Arena frames. All use the same individual/group,
  combat and instance rules. Attached cast bars are included; native selection
  highlights inherit parent opacity while faded, restoring their native
  ignore-parent behavior when revealed/disabled; ready-check art fades separately. Native unit
  visibility, targeting clicks, secure attributes and frame layout stay intact.
  **Ready checks automatically reveal Party/Raid rules** for the full native
  check, plus Blizzard's compact result-display period (currently 11 seconds).
  Your usual hover grace/fade resumes afterward. Linked groups reveal together;
  unrelated configured frames do not. Enabling mid-check detects native time
  remaining. No additional ticker or simulated check-duration countdown is added.

Settings, the hover editor, Edit Mode, keybinding mode and Talents temporarily
reveal configured frames. Close these windows to test hover behavior. The editor
cannot open in combat and closes on combat entry without reopening automatically.
Native hidden/disabled frames stay hidden; bindings and mouse input are unchanged.

The native minimap's marker renderer ignores alpha. At **0%** hidden opacity,
the unprotected map renderer is hidden after fading; its containing cluster
remains hoverable. Hover/Edit Mode/always-show contexts and disabling restore
only maps hidden by this feature. Protected renderer changes defer in combat.
At nonzero hidden opacity, native markers remain rendered.

Chat fades only root alpha and the existing BetterUI tab-mirror alpha. It never
changes/restores fonts, routing, message scripts or conversation identity. Typing
reveals the chat's group. Temporary styled windows are discovered and reused.
Disabling hover restores original opacity without toggling ChatStyle.

A bounded 12.5-Hz hit-test scan runs only for enabled configured rules; alpha
updates are per-frame only during fades. Dynamic roots are rediscovered at 2 Hz.
Actual native alpha read-back prevents quantization from compounding fades.
Full client restart required for the new modules. Live combat, action-bar
bindings, chat whispers/pooling, Edit Mode and late Damage Meter windows need
in-game validation before relying on this replacement.

## Skyriding HUD

**Frames & Visuals → Skyriding HUD** offers an account-wide opt-in flight display
independent of action bars and their hover rules:

- **Vigor segments:** uses the client-reported charge maximum, with native
  charge-duration progress for the next charge. Falls back to alternate-mount
  power where available; inaccessible values show `?` rather than guesses. No
  redundant Vigor label or numeric counter. Uses the shared texture preset and
  **Skyriding: Vigor** color in Bar Textures & Resource Colors (Apply & reload).
- **Speed:** native forward speed relative to normal 7 yd/s running speed.
- **Whirling Surge / Lightning Rush:** follows the current spell override, with
  known-spell fallback, and uses the native cooldown-duration object. Lightning
  Rush also displays **Static Charge** (418590) stacks through native aura
  rendering; a ready cooldown alone does not satisfy its ten-stack requirement.
- **Second Wind:** optional separate icon with its charges and native recharge.

Below the segments, the surge icon is left-aligned, speed is centered, and
Second Wind is right-aligned. Speed stays centered when Second Wind is hidden.

Shows on Skyriding mounts even while grounded; hides on dismount/steady flight.
Use Esc → Edit Mode for a static on-foot placement preview. Width 120–400
and pip height 8–24; position/appearance are account-wide. Locked display is
click-through. Does not hide Blizzard's Vigor widget, change flight controls,
cast spells or alter action bars. Speed/progress update at 10 Hz only while the
HUD/preview is active; no recurring on-foot work when locked. Charge/cooldown,
mount/flight-mode and talent events refresh the display. Native Static Charge
text is initialized before ownership and never read or restyled afterward.

Full restart required for the module. Mount/ground/flight/dismount, Vigor
regeneration modes, choice-node switching and actual Static Charge rendering
still need in-game validation.

## Chat

### Whisper notifications

**Frames & Visuals → Whisper notifications** is an account-wide opt-in feature,
independent of ChatStyle and mouseover visibility. Enable either or both:

- **Stronger sound:** choose Alarm Clock 3, Raid warning or Ready check using the
  sound button, then **Preview**. Plays on Master; game Master volume/mute still
  applies. At most one sound per two seconds during message bursts. Existing
  game whisper sounds are unchanged.
- **Three-second badge:** an independent **NEW WHISPER** button above main chat
  remains visible even when chat is faded. It hides three seconds after the
  latest whisper, or earlier on click. This does not mark native conversations read.

When notifications **and** the visual badge are enabled, Esc → Edit Mode shows
a persistent placement preview. Drag it or set X/Y; Reset position restores its
default chat-relative anchor. The saved position participates in shared native
layout appearance. Sound-only configurations create no selection. Editing does
not generate notifications/sounds, consume a live notice, or let its timer hide
the preview. On exit, a real notification retains its original expiry.

Uses incoming character and Battle.net whisper events without inspecting their
message or sender arguments. It never opens chat, changes message routing, reads
conversation identity, restores fonts or polls. Preview is out-of-combat only
and stops when settings close. Full restart required for the new module.

**Hide chat scrollbar** is a separate account-wide option, off by default,
available while chat styling is enabled. It hides slider visuals in regular
and pop-out whisper windows while preserving native mouse-wheel scrolling,
scrollbar visibility logic and the jump-to-bottom button. Unchecking restores
the latest native opacity live without reloading or restoring fonts. Native
combat fades remain visually suppressed; pooled windows restore and reapply
the setting through their normal lifecycle.

**Frames & Visuals → Chat → Style chat windows** is an opt-in,
account-wide presentation layer: joined charcoal background/header and input artwork,
simplified native tab/border artwork, bright tab labels and
outlined BetterUI text. Message fonts use a cached multilingual family at your
chosen native chat size; alphabet members have the same explicit height.
Bundled font choices are **BetterUI default (Friz Quadrata)**, **Arial Narrow**,
**Morpheus**, and **Skurri**, under **Frames & Visuals → Chat → Font**. The choice
is account-wide and applies to messages, tab labels, and input. Input size follows
its message pane, and its Roman fallback uses the face's Cyrillic-capable variant
so editable Latin/Cyrillic text does not depend on a language-slot switch; Korean
and Chinese family members remain available. Changes defer in combat;
the selector disables with the skin without clearing its saved choice.
Normal chat, inline whispers, and character/Battle.net pop-out conversations are
supported automatically by the same toggle. Pop-outs match panels, borders, tab labels, and the selected
message/input font, including dynamically created and recycled windows. Native
message text sizes and alignment are preserved; input matches its pane's size.
Restricted fonts are left untouched and
restricted tab names retain native labels. No whisper targets, messages, or input text are queried.
This does not change the game's whisper mode, routing, unread alerts, or input.
New-window setup waits until combat ends.
Closing a conversation never restores fonts live or reloads the UI; Blizzard
copies fresh source-window settings when it reuses that conversation frame.
Turning **Style chat windows** off **immediately reloads the UI**.
The disabled preference is saved first; rebuilding the UI restores Blizzard's
chat without live font restoration, which froze the tested client. Enabling
and font selection still apply without an automatic reload.
Native text alignment is preserved. Tabs use addon-owned labels with one fixed size,
independent of native button-state fonts, plus a thin gold selected-tab underline.
Selected labels are bright gold; inactive labels are light gray. The
replacement label and underline live in an addon-owned layer under UIParent,
outside both native Button and dock parenting. The layer follows the native
container's bounds and visibility, with its own child clipping; scrolling tabs
use the scroll viewport, not the full scroll child. The native tab keeps
click/menu/drag behavior, while visibility and docking changes synchronize the
noninteractive visual mirror.
The native label is explicitly hidden while the public replacement is shown, preventing
font inheritance from exposing overlapping text. Its latest native visibility
is restored on disable or restricted-label fallback.
Native labels still determine layout; public name changes are mirrored and
restricted labels fall back to native rendering. Native button fonts are untouched,
and the header matches the input panel's padded height (28 units at 16px input
font) and meets the body directly rather than following
the Combat Log's expanded native background. There is no black header separator.
The body/header boundary matches the text viewport with no native-art overscan;
Blizzard retains its normal clipping of partially visible oldest message rows.
The lower message clip edge extends by 2 UI units for outline/descender pixels;
body padding uses the same 2 units, meeting the input without the former
6-unit blank strip. Native clip anchors are captured only when public and
restored on disable or temporary-frame reuse; message baselines/history are
not moved or rebuilt.
Custom tab labels remain above the chat panels' frame levels as windows are
selected or docked, with a minimum MEDIUM stratum
for the noninteractive header mirror. Native message fonts get a reversible
2-unit line gap in addition to existing spacing so outlined descenders have
room between rows; restricted spacing leaves message typography unchanged.
Blizzard still controls message colors, native background opacity/fading, tabs, alerts,
docking, hyperlinks, input behavior and Edit Mode placement. No message-event filters, CVar
changes, chat-frame field writes or recurring updates are used. Changes defer
during combat, and disabling restores the latest observed native art alpha.
Unsupported temporary windows (such as pet-battle logs) retain native styling.
Input changes are cosmetic:
a compact background joined directly to the body, no black underline,
and no focus/text/geometry queries or script/mixin hooks. A full client
restart is needed when first installing the new module.
Header, body and input artwork share exact left/right bounds and meet without
overlap or an input gap; native edit-box placement and hit area are unchanged.

For missing whispers, verify Blizzard's whisper mode independently of styling.
`/console whisperMode inline` followed by `/reload` keeps whispers in normal
chat tabs; `popout` deliberately suppresses them there in favor of temporary
conversation windows. Existing chat-tab message filters still apply in inline
mode. Changing this CVar is a manual troubleshooting step, not an automatic
effect of enabling BetterUI's chat appearance.

## Unit Frames

### Square aura icons

**Frames & Visuals → Unit Frames → Aura icon styling → Square buff/debuff icons
with black borders (reload)** is an independent account-wide opt-in. Accessible
player Buff/Debuff icons, Target/Focus/Boss aura icons, regular party/pet aura
pools and BetterUI's player-blacklist/party defensive/offensive aura displays
use the shared artwork crop (8% by default) and four-physical-pixel black borders. The border follows the
actual icon, not the taller duration-label frame. Icon dimensions, count text,
timers, tooltip behavior and aura ordering remain native.
Accessible duration/count labels use the normal BetterUI font family at 12px,
outlined white with no shadow; native color/font refreshes retain this style.
Temporary weapon enchantments use four straight purple edges instead of the
rounded temporary-enchant bitmap, following its native show/hide behavior.
Native alpha refreshes cannot restore the rounded bitmap. Other
dispel/stealable borders remain untouched.

Black edges sit on ARTWORK below native OVERLAY functional artwork. Dispel-type
colors and symbols (including other addons' curse/poison/bleed indicators) and
stealable/soothe highlights retain their assets, tint, visibility and animation.
This styling does not invent new aura classifications or read restricted aura
data. A square cooldown swipe is configured before native ownership transfer.

Target and Focus use original BetterUI `CustomAuraContainerTemplate` replacements,
so their forbidden native buttons are not inspected or restyled. Native code
still evaluates aura data and owns icon, duration and application-count updates.
Target/Focus show stack counts and native duration swipes, without numeric
duration text. Replacement icons sit above the invisible original aura grid;
a motion-only input shield blocks that grid's old tooltip hitboxes without
stopping native aura/layout processing. The shield follows native visibility
and is removed on disable; replacement hitboxes match their 21/28-unit sizes.
Player buff/debuff duration labels are unaffected.
Public filter strings remain the base rules. On hostile targets, native
`IMPORTANT` buffs render first at 28 units, followed by other `DISPELLABLE`
buffs at 28 units. Ordinary buffs and all debuffs use 21-unit icons. Hostile
debuffs show your player/pet/vehicle effects, plus other casters' important
effects and crowd control. Routine debuffs from others are hidden. These
three debuff groups are mutually exclusive; an important CC aura appears once,
and friendly targets retain their original debuff filter. "Other casters" is
not a guaranteed friendly-player-only classification. The three
helpful groups are mutually exclusive, so important dispellable buffs do not
appear twice. Friendly targets retain one 21-unit helpful group. The native
buff/debuff maximum applies separately to each corresponding category.
All groups use a three-unit gap. Styled-frame auras sit
below the attached cast-bar row (or above the frame when Blizzard's buffs-on-top
option is enabled). Original containers remain running but transparent to
preserve native layout/cast-bar bookkeeping. Disabling restores their opacity.

Harmful auras have square, native-colored type edges; helpful auras retain
native-rendered stealable and Enrage indicators. Hostile priority-buff icons
also use the shared steady square gold halo for dispel types (including Magic
and Enrage), without requiring Spellsteal specifically. Native dispel-type
visibility owns every halo/edge texture; important buffs without a dispel type
do not glow. The halo is independent of the CDM square-icon toggle and leaves
stack counts in front. There are no addon-side aura
queries, spell-ID filtering, or copied BBF assets/implementation. Target/Focus
setup and geometry changes defer in combat, but already-enabled containers
continue updating and style newly allocated buttons before ownership transfer.
Hostile/friendly transitions update only native group filters and enable states,
including in combat; owned geometry is not changed by those transitions.

Other private/forbidden frames, including many native compact party/raid aura
displays, remain unchanged. New public pooled icons style outside combat,
with combat work deferred until combat exit. Both setting
transitions reload the UI to restore renderer-owned artwork safely. A full
client restart is required when first installing the new module. Live visual,
glow/type-indicator and combat validation remain necessary.

Under **Frames & Visuals → Unit Frames**, account-wide controls are grouped into
**Player text**, **Level labels**, **Party visibility**, and **Party label**. Child controls are
disabled when the reskin is off, retaining all saved choices. Hiding your level
applies at any level on the Player frame; the 90+ filter applies across styled
frames. Hiding your compact party frame also hides its ready-check indicator,
without hiding your main Player frame. Manual edits refresh only Unit Frames;
opening the panel or refreshing its dependency states does not apply styling.

Target, Focus and Boss-frame raid-target markers are hidden while styled.
Their native marker assignment, visibility state and anchors remain untouched;
disabling styling restores their original parents and display behavior.

The Unit Frames settings include separate options to hide the Player frame's name or level, to hide your own compact frame while in a party, and to hide numeric levels 90 and above across reskinned unit frames (including level 91–93 enemies). These options are off by default; lower levels remain visible with only the 90+ filter enabled. The party option uses an alpha-only hide and leaves the slot reserved so Blizzard remains the sole owner of compact-frame ordering and anchors. Raid groups are unaffected.

**Party label** can replace compact-party nicknames with **Health %**, an
abbreviated **Health value**, or **Health value + %**. **Name** is the default.
The label retains the nickname's position, alignment and font. Native health
and name callbacks update an addon-owned label, with opaque health data passed
directly to native formatters rather than calculated in Lua. No polling or
combat-time label creation is added. Name mode, Edit Mode, raid membership and
disabling the skin restore native names; raid, arena and regular party frames
are unaffected. Blizzard's separate status-text option remains independent.

For Elemental Shaman and Balance Druid, the styled Player power row shows the
primary resource while the PRD power bar is hidden, then switches to Mana while
PRD displays Maelstrom or Astral Power. The separate native Mana strip is
suppressed. Cat/Bear/Travel forms fall back to their normal player-frame
resource while PRD continuous bars stay hidden. Routing follows PRD visibility,
uses addon-owned mirrors, and preserves native values and unit bindings. Other
classes/specs and Target/Focus frames retain their normal resource selection.

Styled **Target and Focus cast bars** also show remaining cast/channel time at
the right edge, to one decimal place. Spell names reserve space beside it. The
countdown uses native duration objects and the secret-safe native text formatter;
BetterUI does not subtract restricted timestamps or add `CastTimeText` fields to
Blizzard's bars. Updates run only while the attached bar is visible, and timers
clear on interruption, target changes, completion and styling disable. If the
duration API is unavailable/restricted, no duration is invented. Boss/Pet/Arena
cast bars retain their existing presentation.

Names, levels, values, status labels, and attached cast names use white outlined text. Leader and combat indicators align within the bars' horizontal bounds, just above and below the content. When the Player frame's name and level are both hidden, its health readouts are vertically centered with symmetric left/right insets.

Compact Party/Raid/Arena frames retain Blizzard's native health-color decisions. Their styling is queued after native setup and pauses during Edit Mode rebuilds; BetterUI does not replace their native health-color update function.

**Dim Native Health Colors** (formerly **Dim Class Colors**), under
**Frames & Visuals → Unit Frames**, optionally scales class-colored health-fill
RGB to **65%** on Player, Pet, Target, Focus, Target-of-Target and Focus-Target frames. It
defaults off and uses the existing account-wide unit-frame appearance settings.
Styled Damage Meter class-colored bar fills follow the same toggle and factor.
Native fallback NPC health colors are also dimmed after palette inheritance fails;
successfully inherited Platynator/BBP colors are never scaled again. Only readable
RGB is multiplied; inaccessible components retain native rendering. Compact party
and raid health fills use the same factor on Blizzard's final chosen hue, including
class, reaction, custom/override and disconnected colors, without rerunning native
color selection. No-setter native updates cannot compound the tint. Disabling restores native tint.
PRD, text, cast bars, absorbs and borders are excluded. The existing saved toggle
is retained across the rename.

Friendly palette lookup follows the assigned friendly design. A name-only design
with no health bar (such as the current **BUI Friendly**) supplies no health palette;
the original Platynator → BBP → native fallback order still applies. BetterUI does
not substitute the hostile design's palette or text colors for that missing bar.

Alongside it, **Dim Power Colors** optionally applies the same **0.65 RGB** factor
to existing Player, Pet, Target, Focus and party power-fill colors. It defaults off
and preserves the original power-color resolver, override priority, alpha and
selected-source routing. Only readable RGB is multiplied; restricted color
components retain native rendering. Repeated updates do not compound the factor,
and disabling restores the native tint. PRD, segmented resources, utility bars,
cast bars, text and borders are excluded. It is independent of native health dimming.

Other full-bright class-color uses remain in PRD health, CDM tracked bars explicitly
set to **Class**, Performance labels, Friends/Social names and Monk Unity stack
text. Native compact arena health also keeps its previous scope.
Resource-specific/custom segment colors are independent
palettes, not raw Blizzard class colors.

Optional portraitless styling for Blizzard's player, target, focus, target-of-target, focus-target, pet, party, boss, raid, and arena frames. Legacy frames use compact flat health and power bars while compact group frames retain their Blizzard-managed layout with matching textures, fonts, charcoal backgrounds, and four-pixel black borders. The Player frame's role icon is hidden. Legacy frames mirror Blizzard's damage-absorb fill with a pale blue overlay and a right-edge indicator for shields exceeding the available health-bar space, including at full health. Compact party/raid frames use matching flat blue shields, muted red heal absorbs, and small overflow indicators; Blizzard's debuff overlays render above character names. Attached Target, Focus, Boss, Pet, and Arena cast bars use the player cast bar's solid fill texture and color palette, minimalist chrome, and two-pixel borders. Non-interruptible casts render gray through Blizzard's secret-safe boolean color API. Unit binding, values, clicks, positioning, scaling, auras, and update timing remain Blizzard-owned; ornate heal-prediction artwork is suppressed on legacy frames.

### Nameplate palette inheritance

Styled legacy unit frames (including Target, Focus and their target strips)
inherit base NPC health colors from **Platynator**, when its active profile has
a saved custom health-bar design. The adapter reads the profile's main/base
design assignment, rather than a temporary target/combat/range design override.
It supports boss/miniboss/caster/melee/trivial palettes, reactions, tapped units,
rarity and fixed colors, honoring applicable rule order, category toggles and
instance-only restrictions. Player and own-pet class colors retain priority.

This is original, read-only configuration interoperability. It does not invoke
Platynator's private functions, inspect nameplate frames or add polling/hooks to
their updates. Combat, threat, quest, aura, execute and target-emphasis overrides are not
mirrored. Built-in designs without saved palette data or unavailable public unit
metadata fall back to existing BBP/native rules. Compact Party/Raid colors remain
native. Profile/color edits are read on the next native color refresh; retarget
or reload to refresh an otherwise idle Target/Focus frame.
An NPC being in combat with someone else does not replace its inherited neutral
base color with an in-combat emphasis color; the adapter does not track engagement.

The Pet frame's health fill uses **your player's class color**, independently
of either nameplate addon's NPC/reaction palette. Pet power colors remain native.

Damage shields that overflow the space after current health (including at full
health) show their complete amount as a right-aligned pale-blue overlay inside
the health bar. Shields that fit retain the normal native after-health fill.
Native StatusBars clamp shield amounts to max health; restricted amounts and
overflow booleans are passed directly to C setters without Lua calculations.
Player/legacy and compact frames update through native prediction post-hooks,
without additional polling/timers. Compact shield fills use BORDER/5 at the
health bar's frame level, above its native BORDER/0 fill but below names/dispel
overlays. An unreadable native absorb alpha no longer blocks creation; public
alpha is preserved when available, otherwise the native default 1 is used.
Native health layers are untouched, and absorb alpha restores on disable.
`/bui absorbdebug` reports
compact overlay creation, layering and visibility with restricted values redacted.

Talking Head dialogue can be dismissed independently in outdoor world content, dungeons, raids, delves, and instanced PvP. Cancellable cinematics, cancellable in-game scenes and movies can also be skipped independently in dungeons and raids. Scene skipping requires Blizzard's CanCancelScene check and uses CancelScene; vehicle rides and non-cancellable scenes remain untouched. Ordinary scenarios retain Blizzard's default behavior.

---

## Player Aura Blacklist

The independent **Tooltip details** checkbox adds **Spell ID** and **Aura secrecy**
lines to your Player buff/debuff tooltips, even when filtering is off.
It defaults off and is account-wide. Restricted/unknown identities show as
unavailable. The native tooltip's public spell ID is used first; fallback aura
queries require explicit permission from global and per-aura secrecy checks.
The secrecy value is Blizzard's base classification (NeverSecret,
ContextuallySecret, AlwaysSecret or Unknown), not a live filterability guarantee.

Account-wide settings are grouped into **Active filtering** and **Saved lists**.
The master toggle controls whether filtering runs; the Buff/Debuff application
toggles are disabled while it is off, retaining their saved choices. Both list
editors remain available, including Add, Remove, Clear and Restore defaults.
Editing a disabled list never enables filtering. The selected list's status
explains whether it is configured to apply and its restriction limits; it is
not a live aura-access diagnostic. Checkbox changes refresh only the blacklist
feature, and browsing/refreshing the editor does not apply filters or save values.

Filters the default Player Buff and Debuff frames using independent lists and toggles. Find it under **Player Aura Blacklist** in BetterUI settings, then select **Buff blacklist** or **Debuff blacklist**. Entries show spell icons, localized names, secondary spell IDs, and hover tooltips. Add a spell by name or ID, or remove individual entries with **Remove**. Changes save immediately. **Restore defaults** and **Clear list** affect only the selected list.

Disabled by default on new installations. The Buffs list starts empty. The configured Debuffs list covers Bloodlust-family lockouts (Exhaustion, Sated, Temporal Displacement, Insanity, and Fatigued variants) plus PvP/Dungeon Deserter penalties; the previously configured list is retained here. Active Bloodlust buffs, resurrection sickness, and encounter mechanics are not excluded by default.

Player debuffs use Blizzard's native aura container with an `excludeSpellIDs` list containing only `NeverSecret` spells. Blizzard evaluates these exclusions inside its secure aura renderer, so Bloodlust lockouts stay filtered during combat, encounters, active keys, and PvP restrictions without addon-side indexed aura queries. The filtered grid retains Blizzard's icon artwork, duration text, stack counts, dispel borders, tooltips, and Edit Mode position, scale, spacing, and growth directions. Private and restricted debuffs remain Blizzard-rendered in the grid; the original deadly-debuff warnings remain active. The original debuff grid and private anchors return when filtering is disabled or Edit Mode opens. Initial setup and display/layout changes wait until combat ends; an already configured container keeps tracking auras during combat.

Buff filtering changes only ordinary rendered buttons' opacity, mouse input, and placement. It pauses while Blizzard locks general aura access, restores hidden buttons, and resumes when restrictions lift. Blizzard's buff lists, collapse counters, update methods/scripts, right-click cancellation bindings, weapon enchants, and private anchors remain native-owned. Ordinary visible buff icons are packed without changing their aura bindings; the native collapse counter may still include blacklisted buffs. Edit Mode examples are not filtered. Addon-side refreshes are coalesced from native buff icon assignments, Player aura events, settings, and restriction-state changes, with no polling. Target/Focus and nameplate auras are unaffected.

Each Debuffs entry shows a secrecy badge: green **Filterable** (`NeverSecret`), amber **Context-dependent** (kept visible by this filter), red **Restricted** (`AlwaysSecret`), or gray **Unknown**. Buffs show advisory base-secrecy labels, since actual field availability also depends on context. Hover a row for its spell tooltip and an explanation of the status. Listed entries are not necessarily filterable; restricted identities are never used to infer a match.

---

Hostile unit-frame cast bars also reflect the player's interrupt cooldown: red
when no known interrupt is ready, ignoring the global cooldown. Any ready
interrupt preserves the normal gold cast/green channel color. Non-interruptible
casts stay gray, and confirmed interruptions retain their red finish. Friendly
and player cast bars are unaffected. Readiness uses native Boolean color APIs,
including restricted predicates; cooldown events repaint active bars without
nameplate access, extra idle polling, or native action-button hooks.

**Target/Focus interrupt-ready tick**, under `/bui → Frames & Visuals → Unit
Frames → Cast bars`, adds a white marker at the point where your interrupt's
cooldown ends during the enemy cast. The marker stays at that projected point as
the cast progresses, mirrors direction for channels, and is clipped away if the
cooldown ends after the cast. Ready interrupts and uninterruptible casts show no
marker. Multiple learned interrupts can show separate markers; all disappear if
any is ready. This account-wide option defaults on with Unit Frames styling and
does not affect player, boss or pet cast bars. Native renderer geometry handles
opaque durations without addon-side timestamp arithmetic.
Readiness includes live expiration of a cached cooldown window, so a finished
cooldown cannot leave the marker following the cast edge like a spark. Hidden
fill/tick artwork uses unsnapped, immediate positioning. A single native bar maps
the fixed ready timestamp within the cast's start/end timestamp range instead of
adding two moving fill edges; readiness colors update during an active cast even
without another cooldown event.

## Center-screen cross

`/bui → Frames & Visuals → Center-screen cross` enables a small white **+** at
the screen center. It is account-wide and off by default, click-through, with
a 16-pixel span and two-pixel strokes. It is **hidden outside combat** and stays
centered across resolution/UI-scale changes. For melee specs it turns muted red
**#B32E29** when a living hostile target is outside a known melee attack's range
(including the target's hitbox). This is an ability-range check, not an exact
distance meter. No target, an invalid check or an unsupported spec keeps it white.
It samples range at most ten times per second only in combat with an eligible
target; no range polling runs while hidden, on ranged specs, or while disabled.

## Boss Abilities

Optional flat styling for the Boss Abilities Bars view. The fill color is customizable and defaults to a muted red over a charcoal background with outlined text and an exact two-pixel black border. Bar size, position, sorting, and behavior remain controlled by Blizzard Edit Mode.

**Separate upcoming abilities** under `/bui → Frames & Visuals → Boss Abilities`
shows the **nearest three** events in an independent view (choose **1–6** in its
Edit Mode popup). The original list retains only **remaining Long-track** events:
selected events are not duplicated, and Short/queued warnings belong to the
separate view. The nearest events stay there as they cross the normal 15-second
boundary; completing/canceling one promotes the next event. Native Bars view is
required; enable long countdowns to populate the original long-range queue.
This option requires Boss Abilities styling and defaults off.
The original upcoming-section divider is suppressed while the split is enabled.
Finishing native warnings retain their presentation mask through outro/pool
cleanup; native timer identity, layout and animation lifecycle stay Blizzard-owned.

Move **BetterUI Upcoming Boss Abilities** in Blizzard Edit Mode. Its popup offers
row count, bar width/height and text size, with Apply/Discard, Reset, and Advanced
options. Its position/geometry participate in shared layout appearance; the
selected feature flag can follow compatible layouts. Static previews don't add
timeline events or audio.

The upcoming view follows the native horizontal flip (including icon side,
countdown placement and fill direction), uses the same physical-pixel border
helper, and constrains names to a single line. Public countdowns use the native
seconds formatter; opaque time values go directly to a native numeric formatter.

The upcoming view uses public native ordering/track IDs. Spell names and icon
assets go directly to permitted renderers, while native duration objects preserve
pause behavior. Selected/non-Long entries and the divider are visually masked without
reparenting, reanchoring, or editing native sorting; disabling restores them.
Blizzard continues to own warning sounds and timing. No extra prediction engine,
boss-mod messages, or out-of-combat idle polling is added.

---

## Damage Meter

Styled session and spell-detail windows hide the scrollbar and reclaim its
horizontal gutter (15 native UI units for sessions, 20 for details), so player
and spell rows use the available width even when the list overflows. Mouse-wheel
scrolling and vertical anchors remain native. Data/layout updates retain full
width; disabling the skin restores scrollbar visibility and gutter width from
the current scrollable extent.

Player labels use nickname-only text and the native value column's text scale,
controlled by Edit Mode. Latin and Cyrillic names use the same sizing rules;
there are no alphabet-specific size boosts or per-name glyph measurements.

Optional lightweight styling for every Blizzard Damage Meter window, including secondary meters and spell-detail windows. Bars use smooth textured class/source-color fills, exact-bounds charcoal row backgrounds, outlined text, and two-pixel black borders. Headers use the Objective Tracker's subtle charcoal-strip treatment, while the full-window background follows Blizzard Edit Mode's background setting. Blizzard Edit Mode continues to control default, bordered, and thin layouts; frame and bar sizes; spacing; opacity; number formats; icons; class colors; and visibility.

When **Dim Native Health Colors** is enabled under Unit Frames, confirmed native
class-colored Damage Meter fills use 65% RGB. Native creature, team/source and
custom-color decisions keep priority; text and backgrounds are unaffected.
Pooled entries restore their latest native color when dimming/styling is disabled.

**Enemy Damage Taken** uses a fixed dimmed-red fill (`#951414`) with native alpha,
independently of the class-health dim toggle. Other tabs and player/spell-detail
colors retain their existing behavior. The fixed tint reads only the public tab
and source-row kind; no creature identity, nameplate palette or secret pet/mob
predicate is involved. Switching tabs, reusing rows or disabling styling restores
the current native color.

Secondary meter windows automatically inherit the primary Edit Mode frame's width and height when created and whenever the primary size changes. Their positions, tracked categories, sessions, lock state, and visibility remain independent.

---

## Totem Frame

Provides an independently movable position for Blizzard's Totem Frame, saved
per-character. Optional square-icon styling uses black borders and centered,
outlined white duration text. Uncheck **Style icons** to retain Blizzard's
circular visuals. Native timers, tooltips, and right-click dismissal remain
Blizzard-owned; BetterUI does not query totem durations or replace their update
logic. Esc → Edit Mode provides a static preview, position/reset controls,
square/circular style and duration font size. It uses the shared editor rather
than a separate unlock handle. Native icons are temporarily alpha-suppressed
behind the preview and restored on exit/combat. Moving the root
frame and protected appearance changes wait until combat ends. Newly acquired
unprotected Totem icons receive cosmetic styling immediately, including in
combat, without changing native timers, layout or dismissal. Pooled buttons restore their native
appearance when styling or the feature is disabled.

---

## Party Defensives

**Frames & Visuals → Party Defensives** adds an opt-in selected defensive grid
inside compact (raid-style) party-member frames. Regular party frames and raid
groups are excluded. Choices are account-wide and
independent of the unit-frame reskin. Presets cover all 13 classes and include
Rogue **Cloak of Shadows, Evasion and Feint**, selected by default. Pick a class,
toggle individual effects, or use **Select all / Select none** for that class.
The built-in list's recorded audit uses **12.1.5.70575** class/spec/talent data,
with explicit cast-to-buff mappings. Retired talents and old variants are
excluded; current talent-triggered effects such as Shield of Vengeance and
Renewing Blaze retain their actual buff IDs. This is a curated current-effect
list, not every possible racial/item/proc. Audit details and pinned sources
are in the [defensives audit](PARTY_DEFENSIVES_1215_AUDIT.md). This is the
data-audit version, not the current client/interface marker.
Your combined selection applies to every party member, including externally
applied defensives. Add missing helpful effects under **Additional spells**
using a spell name, link or ID. These are active-buff indicators, not cooldown
availability trackers; instant effects without a lasting buff cannot appear.

With the feature enabled, enter **Edit Mode** and check **Party Frames** to see
sample defensive rows even while solo. The preview uses selected buff icons,
the configured size/offsets, columns/fill order and maximum icon count, plus static example duration
labels. It shares the live artwork and does not apply/query buffs or generate
a fake party. Native live aura containers are disabled during preview. Samples
are cached, noninteractive, and vanish on exit/disable; combat-time exit hides
them immediately without protected layout changes.

Blizzard's secure `CustomAuraContainer` filters **HELPFUL** auras using
`includeSpellIDs`. Its native policy expressly permits helpful-aura identity
selection for group members, including restricted auras. BetterUI does not
enumerate party auras, read secret spell IDs/durations, inspect private aura
buttons, or replace Blizzard's native buff/debuff lists.

**Hide Blizzard's large centered defensive icon** defaults on. It suppresses only
the compact party member's public `show-big-defensive` renderer attribute,
without changing the global raid-frame preference. Native settings rebuilds
are observed and suppression is reapplied outside combat. Each change notifies
the private renderer using a changing public `update-settings` marker, including
changes inside a native settings post-hook, so its consumed state is refreshed.
Disabling/releasing
the feature restores the last native boolean/nil preference; combat-time
changes defer. Normal buffs, debuffs, dispel/encounter indicators remain native;
a defensive may still qualify for a normal buff slot under Blizzard's filters.
This replaces the dedicated center indicator, not all native aura slots.

**Columns** (1–12) limits grid width. **Fill order** chooses **Row first**
(across, then down) or **Column first** (down, then across). Column-first rows
per column are `ceil(maximum icons / columns)`, so the layout never requires
reading restricted live aura counts. Both native and Edit Mode preview use
the same dimensions and 2-unit spacing. Defaults preserve the previous single
row; use e.g. 3 columns with an 8-icon maximum for a compact grid. Layout edits
defer during combat, and preview changes update immediately outside combat.

**Placement** selects **Inside** (centered grid), **Outside left**, or **Outside right**.
Icon size, maximum simultaneous icons (default 8, configurable 1–12) and offsets
from the selected placement are adjustable. Choose size/columns appropriate
to your party-frame dimensions. Edit Mode previews each placement. Native cooldown widgets render
duration text; icons inherit parent visibility/alpha and do not intercept unit
clicks. Hidden party styles and raid groups stop the corresponding containers.
Unit reassignment uses public party tokens and the native container delegate;
unknown tokens disable tracking until a public binding returns. Layout/filter
edits and cleanup defer in combat. Native aura updates drive the row; there is
no addon aura polling, ticker or per-frame callback. Size changes scale the
same host instead of repeatedly allocating forbidden button pools. Combat and
cross-class live testing are still required.

## Party Damage Cooldowns

**Frames & Visuals → Party Damage Cooldowns** adds a separate, opt-in grid for
selected **active offensive buffs**, outside the **left edge** of compact party
frames by default. It has independent class selections, additional buff IDs,
icon size, offsets, maximum icons, columns/fill order and placement. The initial
layout is a one-column list of up to four icons; it does not reuse or move the
defensive grid. Settings are account-wide, and the feature defaults off.

**Alignment** defaults to **Right aligned (grow left)**, keeping active icons
against the party-frame side even with a partially filled grid. Choose
**Left aligned (grow right)** to retain left-origin growth. This is independent
of placement and row/column fill order, and Edit Mode previews use the same
alignment. Defensive-grid alignment is unchanged.

The catalogue recorded in the 12.1.5 audit contains 27 buffs across 13 classes, including
Zenith, Combustion, Arcane Surge, Shadow Dance, Ascendance, Power Infusion and
Avenging Wrath. It uses actual helpful aura IDs, including separate cast/buff
IDs for Arcane Surge, Bestial Wrath and Voidform. External buffs show on the
recipient. See the [offensives audit](PARTY_OFFENSIVES_1215_AUDIT.md)
for the data snapshot's sources and scope.

This shows an effect **while its buff is active**, not the cooldown's ready time.
Enemy debuffs, pet-only buffs and summons without a player buff are excluded;
additional helpful effects can be added manually. The display has its own
solo Edit Mode preview and shares the native secret-safe aura rendering engine
with defensives, but never changes the native defensive indicator. Raids and
regular party frames remain excluded. There are no new polling loops or
repeating timers. Creation/layout/cleanup defer during combat.

`/bui partydefdebug` prints read-only, restricted-value-redacted state for the
defensive replacement setting on each compact party slot if troubleshooting
the native centered indicator is needed.
Live and preview icons use one-unit black borders at their base size. Layout
and roster refreshes reuse unchanged aura filters rather than requesting full
native aura rebuilds; native center-setting notifications are also change-only.

---

## Cooldown Manager

Optional refinements for Blizzard's Cooldown Manager:

* Shows tenths of a second on tracked buff cooldowns below ten seconds.
* Replaces expanding/animated proc flashes on Essential and Utility CDM icons with a steady, icon-local glow. Native proc visibility is preserved; action-bar buttons are unchanged. Disable **Steady proc glow** to restore Blizzard's animation.
* Restyles tracked buff bars with neutral gray flat fills, charcoal backgrounds, black borders, configurable outlined text, and persistent per-buff custom or class-color overrides.
* Fixes Heart of the Jade Serpent countdowns for Windwalker Monks.
* Adds active Power Infusion on the left of Buff CDM and talented Windwalker
  Hit Combo stacks/missing-buff warning on the right.

Under **Combat & Tracking → Cooldown Manager**, settings are grouped into
**Icon readability**, **Tracked buff bars**, and **Additional trackers**.
Preferences are per-character. RTB/Opportunity controls are Outlaw-only, Ancient
Arts is Subtlety-only, and Hit Combo/HotJS controls are Windwalker-only.
The placement guide shows three spec-appropriate sample buff icons between PI
and the applicable extra tracker, using current square/rounded artwork styling.
It is an illustration, not a live aura preview. Disabled
trackers are dimmed in the guide, and no buff needs to be active to see it.
Tracked-bar font size and color controls depend on bar styling, independently
of additional trackers. Default resets a bar to neutral gray; Class uses your
class color, and its swatch selects a custom fill. Bloodlust and combat
resurrection remain under the separate **General Utility** section.

Viewer position, icon size, layout, and tracked abilities remain controlled by Blizzard Edit Mode and Cooldown Manager settings.
Native CDM icon shapes, borders and countdown fonts are not replaced. Added
trackers follow the viewer's icon scale with matching side gaps. Power Infusion
samples native countdown font metrics during its permitted aura-button setup;
BetterUI does not reconfigure restricted aura buttons afterward.

Whirling Dragon Punch and Unity Within Heart of the Jade Serpent procs are not additive, so they share the upper timer. Unity Within takes visual priority when they overlap and uses a Monk-green countdown because its effect is empowered to 200% of the regular proc. Zenith is additive with either primary proc, so it keeps an independent lower timer. This makes the duration of the strongest overlapping Heart of the Jade Serpent window visible while replacing Blizzard's ambiguous native countdown.

Square mode keeps the regular/Zenith HotJS timer layers swipe-free; Unity alone
uses one native-style reversed swipe inside its cropped icon. The regular
timer stays below Unity's opaque icon, while Unity/Zenith text stays readable
above its borders. Added tracker artwork (including Hit Combo) uses the same
two-unit icon inset as native Buff CDM, and Hit Combo counts sit above borders.
First-combat aura construction styles fresh regions before secure export;
existing protected/renderer-owned regions are not rearranged in combat.

---

## Independent Tracked Buffs

Under **Combat & Tracking → Tracked Buffs**, enable the feature and open
**Manage tracked-buff groups**. Add up to eight independent player-buff groups,
each containing up to 16 configured buffs. Choose **icons** or **bars** for each
group; Blizzard's regular buff viewers remain independent. Preferences and buff
definitions are saved per character (shared across that character's specs).

Search the current CDM buff catalogue by name, or enter an aura spell ID. Click
a result to add it. The manager uses the same two-column icon boards and scrolling
inspector as Custom Utility: click a group header or icon, drag to reorder/transfer,
and use **+** to browse the picker for that group. Search results scroll through
the full catalogue. Select a configured buff to choose **off**, **active**, or
**stacks** glow. Stack rules use an adjustable minimum, with six color presets
and optional pulsing. Format, glow condition and color use named selection menus;
appearance and stack thresholds use sliders. Only empty groups can be removed.
In bar mode the glow surrounds the buff icon. Countdown,
stacks, presence, compact layout and glow gates are rendered natively; BetterUI
does not inspect restricted aura values.
Countdown text uses compact numeric formatting for both formats: tenths below
ten seconds (`5.0`, `4.9`), whole seconds above that, then minute/hour/day labels.
Seconds have no `s` suffix.
Live icons and Edit Mode previews share a cropped icon with a three-physical-
pixel black edge. Saved buff order controls the compact live layout; absent buffs
do not occupy a slot. Columns and spacing use the same footprint as the preview.
Each group's **Group opacity (%)** slider, available in the manager and Edit Mode,
fades its entire display (icons, bars, text and glows) from 0–100%, defaulting to 100%.
The manager's **Alignment: Left / Center / Right** menu chooses where the compact
live display stays anchored as buffs appear or disappear. Left grows rightward,
right grows leftward, and center expands around the group's center. Rows retain
the configured buff order. **Fixed positions (keep empty slots)** instead reserves
each buff's configured slot, so absent buffs leave gaps and other icons stay put.
The default remains left-aligned and compact. Fixed-position partial rows and
Edit Mode previews use the chosen alignment too.

Each group has its own **Edit Mode** selection, size/spacing/column or bar-width
controls, position and Advanced route back to its manager. Edit Mode uses plain
previews rather than fake aura state. Closing the manager or pressing Escape
returns to the session; combat closes it without reopening it afterward.
Configured lists and glow rules are destination-owned, outside shared layout
profile copying. A **full client restart** is required to load this new module.

## Custom Utility Displays

### Active combat-potion overlay

The **Combat potions** category and recognized individual Midnight combat-potion
items show their active buff over the same icon, returning to the underlying
cooldown on expiration. The independent Blizzard aura renderer handles presence,
icon, countdown and stacks; this does not wait for CDM's consumable assignment or
read secret aura data in addon Lua. The cooldown continues updating underneath.
The active remaining-duration sweep matches Bloodlust's gold highlight
(1, 0.82, 0.15 at 55% opacity). Its widget is clipped to the icon bounds in both
rounded and square modes; centered duration text lives outside the clipping
frame and above the border. No rotating edge or completion bling is added.

Supported effects are Light's Potential, Draught of Rampant Abandon, Potion of Recklessness, Potion
of Zealotry, Alluring Nostrum and Liquid Luster. For **Liquid Luster**, the higher
layer uses the actual **Lustrous Gleam** buff icon (1295147) and bottom-right
stacks, including one stack. Gleam is untimed: the centered duration and gold
sweep come from the **Liquid Luster parent aura** (1295132) and render above
Gleam's artwork, with the sweep below its border and stacks in front. No duration
is inferred from stack count. Rounded/square
styling is applied before native ownership. Switching entries, hiding groups,
spec changes and disable stop old bindings (deferred subscription cleanup in
combat). No polling or duration estimates. A full restart loads the new module;
in-game activation/stack growth/expiration and immediate display need validation.

**Combat & Tracking → Custom Utility Displays → Manage groups and cooldowns**
opens one editor for display-only spells/items. It starts with **Group 1** and
**Group 2**, with **Add group** supporting up to eight groups. It is opt-in and saved
per specialization on each character, independently of the CDM tweaks and Bloodlust/CR utility row.
Each group supports up to 16 entries, chosen from bags/equipment, the active
spellbook, or **CDM presets**; bag/spellbook drag-and-drop is also supported. The integrated
picker searches names or IDs, shows icons/quantities/equipped labels and native
tooltips, and reuses six visible rows when scrolling. Use **Refresh** to reload
bag/spellbook choices. External ID lookups are unnecessary.

Spells you have not learned (for example, an unselected Shiv or Gouge talent)
are hidden from the live display, and remaining icons close the gap. The saved
entry stays in the manager and returns in its original order when learned again.
Known spell overrides remain eligible; unknown/restricted availability alone does
not remove an icon. A group with no available entries hides outside Edit Mode.

The **Items** list includes **Trinket 1 / Trinket 2** equipment-slot choices,
even when a slot is empty. These track inventory slots 13/14: swapping gear
updates the icon, tooltip and inventory cooldown automatically. Missing or
restricted slot identities never produce a Ready glow, and a swap does not
manufacture a brief-ready transition. Bag selections remain specific item IDs.
For an existing item-based equipped trinket, select its icon and choose
**Track equipped trinket slot…** to convert it without losing order/glow settings.

All Custom Utility preferences—including enable state, groups, entries, glows,
appearance, positions and global options—are independent per specialization.
The current setup is deep-copied into a frozen character baseline for each
spec's first visit; later edits never seed another spec. Existing profile data,
false/zero values, and the last valid profile during login API gaps are preserved.
Equipment-slot readiness ignores GCD-only timers: they do not desaturate a
ready trinket or generate brief-ready notifications. Restricted GCD/enabled
flags suppress guessed notifications while native timing is retained.

The manager identifies the active spec. A switch cancels old timers/dragging,
hides the old displays and refreshes only Custom Utility's runtime/editor.
Combat-time structural setup waits until combat ends. Other modules retain
their existing storage scope.

**CDM consumables** uses Blizzard's own shared categories for **Combat potions**,
**Health potions**, **Healthstones**, and **Demonic Healthstones**. There is no
maintained item/rank catalogue: category cooldowns follow the native last-source
API and native duration objects even when the source spell identifier is secret.
Like native generic categories, these show the shared cooldown, not inventory
stock/individual-item quantities. Pick a specific item if stock-sensitive glow
or quantity display is needed. Existing specific item entries remain unchanged.

Select a group header in the manager to adjust its visibility, size, spacing and column count:

Live icon spacing uses CDM's `spacing - 4` grid pitch rather than adding an
extra gap outside its inset artwork. In square mode, Custom Utility icons have
the same two-unit artwork inset as native CDM icons, so spacing zero touches
and spacing one leaves a one-unit gap. Group bounds and row/column positions
use the same pitch. Existing saved spacing values are preserved.
One column is vertical; enough columns creates a single row. Esc → Edit Mode
provides a separate selection for each enabled group, including empty placement
slots. Position, size, spacing and columns can be changed there. Groups initially
anchor beside Essential CDM when available; dragging saves independent UIParent
offsets. Reset position restores that placement. The content manager still edits
entries, order and glow rules; appearance Discard never undoes those definitions.
Changing specialization ends an active group-editing draft before switching
profiles, preventing old-spec appearance from leaking into the new profile.
Each group's **Advanced options** opens the manager directly, selecting and
scrolling to that group. During Edit Mode, the manager preserves previews while
suppressing outlines and the grid. Closing it with Escape or its close button
returns to selection mode; if BetterUI settings is still open, selection mode
waits until that window closes too. Manager changes are immediate saved edits.

There is no separate Left/Right switch or duplicate list editor. Group boards,
search, appearance and selected-icon glow controls live together in one manager.
The inspector scrolls independently, keeping the search results at a usable
height on shorter screens. Browsing scrolls to the picker; selecting an icon
returns to its controls. The cached window refits to the available UI width
and height when opened.
Drag icons to reorder or transfer; **+** and empty group space append. Click
**+** to select a group for adding entries on the right. Full destinations
reject moves without data loss. Drop outside or close to cancel. Click an icon
for glow/removal controls. The fixed arrangement grid does not replace
your in-game column settings. Changes can be saved while displays are disabled;
live layout changes still defer during combat.

Dragging uses an addon-owned visual ghost with native frame movement, without
Lua OnUpdate or game item/spell cursor operations. Only the custom configuration
is changed, not Blizzard CDM layouts, spells, action slots or keybinds. The cached
editor supports Escape and hides its drag preview on close. Hit-testing uses
the supported frame `IsMouseOver()` method; a `GLOBAL_MOUSE_UP` listener exists
only while dragging to finalize or cancel even when release misses a button.
Original `left`/`right` saved IDs remain internal, preserving existing items,
positions and legacy appearance values. Added empty groups can be removed;
the original groups can be hidden instead of deleting their configuration.

The selected entry's inspector controls glow: **Off**, **Ready**,
**Ready in combat**, or **Always**, with a steady or gentle-pulse style. For a
combat potion, select **CDM presets → Combat potions** and choose **Ready** or
**Ready in combat**. Specific missing items do not glow; generic category Ready
does not assert ownership. Ready describes cooldown/available charges, not mana,
range or valid targets. A spell counter is shown only for a readable maximum
greater than one; single-use bookkeeping records (such as Shiv without extra
charges, or Cheap Shot) do not display fake stacks. One remaining charge out
of two still displays. Secret current counts can display through native
widgets when that multi-charge policy is public; an unknown maximum leaves
the label blank. Unknown charge availability does not produce a Ready glow.
One-charge bookkeeping records do not supersede an active ordinary cooldown.
Each icon receives one selected cooldown duration per refresh, not successive
ordinary/recharge assignments. Inactive recharges and full-charge records cannot
erase a real cooldown. Public recharge activity selects a live recharge; private
single-charge state retains an active ordinary cooldown, falling back to
recharge when the ordinary source is absent or known inactive. Restricted
duration predicates are never branched on in addon Lua.
Cooldown/charge durations are passed to Blizzard's native widgets; potentially
secret readiness booleans go directly to native alpha setters without Lua
comparisons. GCD is ignored for spell-ready checks.

Icons desaturate on active cooldowns like CDM; known usable charges retain
color while the next charge recharges. Restricted cooldown flags are forwarded
directly to native desaturation, never read back. **Show icon tooltips** is a
separate checkbox, off by default; icons remain click-through.

Custom Utility icons also accept **Blizzard's native contextual ping gesture**,
independently of tooltips. Spells identify their spell, specific items identify
their item, equipped trinket slots resolve the current item when pinged, and
generic consumables use the same shared spell category as CDM. Normal clicks
still pass through; these remain display-only icons, not action buttons.
Empty previews, hidden/disabled displays and empty/restricted equipment slots
do not supply ping targets. Blizzard decides whether a spell/item/category is
eligible and owns sending, cooldown messages, group rules and throttling. No
radial wheel, direct ping-sending API calls, extra events or timers are added.

**Briefly when ready** glows only after becoming ready, not merely on enabling
or refreshing the display. **Brief ready glow (seconds)** defaults to 3, with
a 1–10 second range. Public cooldown transitions and native cooldown-completion
notifications arm one cancellable timer; restricted readiness remains gated
through native alpha. The timer stops on a readable cooldown restart, removal/rebinding,
group hiding, or disable; pulse animations stop after the brief window too.

Generic potions default to Midnight artwork: **Silvermoon Health Potion** for
health and **Light's Potential** for combat. Uncheck **Use Midnight potion icons** for Blizzard's
generic icons. This only changes presentation, not tracked categories.

Runtime updates coalesce cooldown, charge, bag and equipment events. Native
cooldown completion refreshes availability without a Lua ticker/OnUpdate.
Gentle pulse is an optional native animation; steady glow is the default.
Layout/entry edits defer during combat while existing displays keep updating.
Disabling unregisters events, hides groups and stops animations/cooldowns.
No casts, item uses, keybind changes, action-slot changes, or native CDM frame
mutations are performed. Fully restart WoW when first installing this module.

## General Utility

### Shared Edit Mode pilot

**Performance Monitor, General Utility, Spell History, Custom Utility groups,
Skyriding HUD, Pull Countdown, Talent Reminders, Dungeon Preparation, Rogue
Poisons, Encounter Poisons, Totem Frame and the enabled visual Whisper Badge**
use **Esc → Edit Mode** for placement.
Enable the feature in `/bui` first, then select its labeled
outline to drag it or open appearance and numeric X/Y controls. The old unlock
checkboxes and gameplay drag handles are hidden for these three elements.

Edits preview live. **Apply BetterUI** saves the current pilot edits; **Discard
edits**, closing Edit Mode without applying, or logging out/reloading without
applying restores the last applied state. A native layout save also commits the
pilot edits. Addon-only changes do not enable Blizzard's Save button, so use
Apply BetterUI when only changing our elements. Existing position/settings scopes
are preserved for private tracking, with portable appearance selected by the
shared Edit Mode profiles above. Grid snapping and BetterUI data inside native
layout export strings are not supplied. Combat pauses editing, rolls back
unapplied drafts and defers protected module restoration until safe. A one-time
chat/on-screen warning explains the interruption. On combat exit, selection
handles return if native Edit Mode remains active; settings popups stay closed
and no drag resumes. Closing native Edit Mode prevents automatic resumption.
Apply and Discard are gray/inactive until saved settings actually differ from
the draft. Reverting all values disables them again; selecting a segment or
moving a popup does not count as an edit.
Each popup also offers **Advanced options...** (or **Apply & advanced options...**
when edits are pending). It saves pending drafts and opens/expands the matching
`/bui` section. Previews remain visible, but selection outlines and the popup are
temporarily suppressed. Native outlines are cosmetically hidden and made
non-interactive without invoking Blizzard's frame setup/reset or lock lifecycle.
The native grid is temporarily suppressed too, preserving its saved setting.
Closing advanced settings, including with Escape, restores dragging and the same
selected popup if the native editing session is still active.
Native settings/CDM menus likewise suppress BetterUI outlines until Blizzard
restores its selections; this does not discard an unapplied BetterUI draft.
Advanced edits are normal immediate settings and remain saved, including if
combat or native Edit Mode exit interrupts the handoff. Custom Utility groups
open their group directly in the manager instead of the general settings section.

The adapter reuses native selection/dialog artwork on addon-owned widgets and
does not insert fake systems into Blizzard's protected layout registries. It has
no gameplay update loop. Other BetterUI features retain their existing editors.
The reminder family uses independent non-secure preview proxies: no spell/item
actions, aura queries or once-only reminder evaluation are needed for preview.
Placement/size previews do not reset dismissal or change chosen consumables,
poisons or talent rules. Gameplay rows hide while editing and restore afterward;
the existing encounter-poison combat notice remains independent. Talent and
Preparation editing drafts end before their specialization profiles switch.
The pilot panels also expose Spell History's World/dungeon/raid/arena/battleground
recording choices, Performance's refresh interval and General Utility's tracker
toggles. These behavior settings participate in the same Apply/Discard snapshot.
Combat interruption prints one closure message, noting discarded drafts when
applicable; blocked addon entry is rate-limited to one warning per combat.

Independent, movable utility row for shared group cooldowns:

* **Combat resurrection:** available shared charges and recharge time in raids and active Mythic+ runs.
* **Bloodlust:** active buff duration, then the lockout cooldown, then a ready icon.

Configure tracker choices under **Combat & Tracking → General Utility**. Use
**Esc → Edit Mode**, then select **BetterUI General Utility** to drag the row or
edit icon size, spacing and coordinates. Missing tracker slots preview there.
Enabled trackers keep stable slots as their visibility changes. The row works
independently of the Cooldown Manager tweaks and Blizzard's Utility viewer.

Controls are grouped into **Trackers**, **Appearance**, and **Placement**.
Preferences are per-character. Opening or refreshing these controls does not
write saved values or refresh trackers; manual edits refresh General Utility
only, without reapplying other BetterUI modules.

Bloodlust and combat-resurrection icons use Blizzard Utility CDM mask/trim,
icon-sized cooldown swipes, native Utility countdown typography, and small
bottom-right charge text above the swipe. Artwork scales with the row's own
icon size; the native cooldown widget manages countdown font rendering without
manual glyph stretching. Previews use the same artwork. Bloodlust retains its gold active
buff swipe, gray lockout state, drum fallback window and full-color ready state.

---

## Dungeon Preparation

An opt-in, specialization-specific consumable check under **Combat & Tracking → Dungeon
Preparation**. Five stable clickable slots cover **Food**, **Flask**, **Augment
Rune**, **Main-hand coating**, and **Off-hand coating**. Each slot uses your chosen inventory item; no
expansion-specific consumable catalogue is required. Unconfigured slots are
ignored. These reminders do not check other players or raid/class buffs.

**Clickable item and acceptable buffs are different controls:** the selected
item is used only when you click its reminder. The acceptable-buff list decides
whether that reminder hides. Any accepted buff can satisfy the check, including
one from a different consumable, provided it meets the minimum remaining
duration. Selecting a buff never changes the item used by the button.

### Specialization profiles

The section identifies the current specialization. Its enable state, items,
acceptable buffs, Eating override, independent MH/OH coating selections, duration target,
triggers, appearance and position are saved independently for each spec on
this character. Other modules keep their existing account/character scope.
Existing character-wide preparation settings become a frozen initial setup;
each new spec receives its own deep copy, preserving current choices without
inheriting later edits from another spec. Returning to a spec restores its
saved setup, including explicit disabled options and a zero-duration target.

Changing spec ends the previous check, cancels its timer, reloads placement
and bindings, and starts the new spec's entry check only when applicable.
An already-open settings section refreshes to the new profile; unsaved item
input from the old spec is discarded. Protected changes still defer in combat.

### Setup

1. Use **Choose from bags** to pick a consumable by icon, name and quantity;
   hover a menu item for its native tooltip. Slot filters use native item
   metadata: food/drink, flasks/phials, runes/miscellaneous consumables, and
   coatings/item enhancements. Rune/enhancement categories are broader than an
   exact buff-type classification. The currently selected item and unknown
   metadata remain accessible; **Show all bag items** bypasses category filters.
   Or **drag an item from your
   bags onto its icon or input field** to select and save it. No item ID lookup
   is needed. Alternatively paste an item link or
   enter an ID and click **Save item**. The selected item's name and ID appear
   above the input; hover its icon for an item tooltip with the ID. Leave the
   item field empty and save to disable that slot. Non-item cursor drops are
   rejected without clearing your cursor.
2. For Food/Flask, use **Add acceptable buffs** to check one or more active
   effects. **Any** accepted buff meeting the remaining-duration requirement
   satisfies the slot, even if it came from a different consumable. The
   **Click reminder to use** selection remains independent
   and is still the item a reminder click uses. Only add genuine Well Fed or
   Flask effects; BetterUI does not infer their category from arbitrary buffs.
   Buff menus and saved accepted lists show spell icons alongside names.
   Visible accepted lists have Remove controls, including for inactive buffs.
   Existing single-buff selections are retained as the first accepted entry.
   Rune keeps its single **Select active buff** choice. For food, select final
   Well Fed effects, not temporary Eating/Drinking. Choosing effects once is
   necessary because item-use spells and resulting buff IDs can differ. List
   choices require readable Player aura data.
   Eating duration is detected automatically from the item-use effect and
   generic **Food / Food & Drink** effects. Same-name variants are matched
   using client-localized names, only when global and per-aura access permits.
   No per-food Eating setup is normally required. **Select Eating effect** is
   an optional override for an unrecognized effect and does not change the
   final Well Fed selection.
3. Configure **Main-hand coating** and **Off-hand coating** separately, choosing
   an item for each hand you want checked. Each has its own **Learn current
   coating** button: apply that hand's desired coating first, then learn its
   enchant ID for exact matching. Without a learned ID, any temporary coating
   on that hand is accepted. Empty hands and non-weapons (such as shields) are
   ignored; permanent enchants are not included. Reminders are labeled **MH**
   and **OH**, and their secure clicks always target their respective weapons.
   The previous single coating setup stays on its previously selected hand;
   the other hand starts unconfigured. Simply opening settings does not rewrite
   existing saved profiles.
4. Open Edit Mode to preview all five slots and adjust placement/size; Apply to save.
   Icon size, spacing and Reset position are available. Setup remains editable
   while the feature is disabled.

### Checks and states

Dungeon entry (party instances before an active key) and group ready checks
are independently selectable. **Check now** opens a manual check and shows
its result beneath the button: all configured checks satisfied,
missing/unverifiable effects, incomplete setup, or combat deferral. No icons
are expected when all selected buffs meet the duration requirement. Saving an item is
required to activate a slot; selecting a matching buff alone is not enough.
While a check is open,
Player aura, inventory and enchant events update it; there is no repeating
timer. By default these checks appear only in Mythic/Mythic+ dungeons. With
**Allow reminders outside Mythic dungeons** enabled, a ready check can also open
the row outside dungeons, including in raids. Poison reminders are exempt from
this shared Preparation/Talent difficulty setting.
Leaving an instance, starting a key or clicking **X** ends the current check.

Applied buffs meeting the duration requirement hide their reminder. Missing buffs show **!**; **0** means the
buff is missing and the chosen item is absent from your bags. **?** means setup
is incomplete or the buff cannot be verified under Blizzard's current aura
restrictions—it is not a claim that the buff is missing. Inventory checks do
not include bank supplies. **Required buff duration (minutes)** defaults to
**34:00**, a configurable preparation target rather than an automatically
detected dungeon timer. Present buffs and matching temporary coatings with
less time remaining still warn; exactly the required duration passes. Food
and Flask use the longest-lasting accepted buff, so a short alternative does
not override a longer one. Buffs with no expiry satisfy the requirement;
restricted or unavailable duration data shows **?**, not a missing-buff claim.
Set the requirement to **0** to restore presence-only checks. Too-short effects
replace the warning glyph with a native countdown of the actual remaining
buff/coating duration; this is not the configured minimum or an item cooldown.
Missing effects keep **!** or **0**; unverifiable effects keep **?** without a
countdown. Hovering compares remaining and required duration.
While a check is active, one cancellable timer targets the next duration
threshold crossing, without periodic polling. It cancels on combat entry,
disable, dismissal or the end of the check, and is recalculated after combat.
While the selected food's Eating effect is active, its
icon instead shows a native countdown and an **Eating** label, even if Well
Fed is gained before eating ends. This is the Eating effect's remaining
duration, not an assumed time until Well Fed. Interrupting the meal restores
the missing-food reminder if Well Fed was not gained. Native fixed font
objects are used without manual glyph stretching. Item usage requires a real
player click.

The PREPARATION header has the same subtle charcoal strip as the Objective
Tracker and Damage Meter. Opaque black edges render above each icon and its
cooldown to cover corner bleed; food cooldown completion bling is disabled.

The secure row hides during combat. Protected creation, movement, action
changes and show/hide operations defer until combat ends. A disabled pending
check cannot reactivate itself after combat. Appearance, triggers, selected
items/buffs, target hand and position are saved per specialization on this character.

## Pull countdown

**Combat & Tracking → Pull countdown → Minimal final-five countdown** is an
account-wide opt-in style for native player pull timers. It uses small white
outlined numbers (`5`, `4`, `3`, `2`, `1`), default size 32 (16–64 adjustable),
with position/font controls in Esc → Edit Mode and a static `5` preview there.
Timers stay silent until the final five seconds, then use the native countdown tick for
`5 → 1` and the normal completion cue. Short timers start directly with ticks.
BetterUI handles the native player-countdown presentation locally while enabled,
restoring prior event subscriptions on disable (including other addons' explicit
ownership changes). No global sound muting, sound-kit edits or volume changes are
used. Battleground timer presentation is unchanged. The optional **Style Mythic+
preparation** control replaces the bubble's classic gold 10-to-1 numbers with
the same white outlined text. It listens to the separate native challenge timer;
Blizzard's START_TIMER handler, animation timing and audio remain running.
Preparation creates no extra Boss Timeline event or countdown sounds. Stop,
reset, zoning, disable and reuse restore/clear only our presentation.

- `/buipull` starts a native ten-second group countdown.
- `/buipull 5` starts five seconds; `/buipull 0` or `/buipull cancel` cancels it.
- `/pull` is also registered if no existing addon owns that alias at login.
  Use `/buipull` to explicitly select BetterUI when a boss mod already owns `/pull`.
- `/countdown N` remains Blizzard's equivalent native command. Group permissions
  and countdown limits are enforced by Blizzard; BetterUI never bypasses them.

The command sends `C_PartyInfo.DoCountdown` and waits for the authoritative
`START_PLAYER_COUNTDOWN` event. Incoming native countdowns from other members
are handled too. The central number only appears for the last five seconds.
**Show pull in Blizzard's Boss Timeline** adds one local `Pull` event for the
full received remaining duration; it is removed on cancellation, replacement,
completion, combat entry or zoning. This only cancels BetterUI's own event,
never another addon's timers. Appearance edits reuse the active countdown.
The timeline entry uses Grand Melee's fixed artwork (spell 193358), independent
of your equipped main-hand weapon.

Use **Enable Blizzard Boss Timeline** to enable the native Combat Warnings and
Boss Timeline switches, then position Boss Abilities in Edit Mode. This action
does not change other people's settings. Native countdown broadcasts reach the
group without BetterUI; each recipient needs a bridge such as BetterUI plus an
enabled timeline to see this custom timeline entry. BigWigs/DBM have their own
timer/display systems; they do not share Blizzard's timeline as a universal
source. **Current BigWigs uses the native countdown API for `/pull`**, so its
group countdowns reach BetterUI without BigWigs installed locally (subject to
the game's normal permissions/restrictions). Other/older addons that only send
private addon-message timers are not covered by this native-event bridge.
BetterUI sends no fake boss-mod messages.

The bridge and minimalist display run out of combat, using public remaining
time only and ignoring sender names/GUIDs. One-shot wake/finish callbacks avoid
running a visible countdown update before the final five seconds. Restricted
timing is not guessed. Native presentation ownership is restored during combat
or chat-messaging lockdown; BetterUI's pull display/audio stay out of combat.

## Performance Monitor

Placement is now edited through **Esc → Edit Mode → BetterUI Performance Monitor**.
Its contextual panel includes segment selection, Earlier/Later ordering,
visibility, individual font size, class color, vertical layout, spacing and
padding. Settings retain the advanced builder and refresh-interval control.

Optional movable on-screen performance text showing:

* FPS as `100fps`
* Home and World latency: `H 22ms` / `W 33ms` when both are enabled, otherwise
  just `22ms` / `33ms`
* Optional **24-hour local clock** (`23:07`)
* Horizontal or stacked layout
* Class-colored or white text
* Independently configurable segment font sizes (8–32) and Up/Down ordering
* Configurable inter-segment spacing and outer padding, with no `|` separators
* Configurable refresh interval
* Position reset from settings

Configure it under **Character & Utility → Performance Monitor**, grouped into
**Segments**, **Appearance**, and **Placement**. Enable, size and reorder each
segment in its own compact builder row. These preferences are
account-wide. Refresh interval accepts 0.25–2.00 seconds in 0.01-second steps;
sampling stops when disabled or when no metrics are selected. Its controls
refresh only the monitor. Appearance edits reuse the existing sampling timer;
changing the interval replaces it.
The native font face remains unchanged (the same Friz Quadrata face used by
other Roman-alphabet UI text); existing global font-size choices are retained
as the fallback until a segment size is customized. Disabled segments retain
their order and size. Only enabled metrics are sampled; latencies share one
query per update. Each segment reserves a stable-width box, so digit-count changes
and clock ticks never shift its neighbors or resize the frame. Text is rendered
as one normal, right-justified string, with its text block centered inside the
fixed segment cell. This balances visible gaps while retaining native font
spacing/kerning; there is no per-character grid. Metric updates fit only that
segment's inner text block, leaving all cell centers and monitor bounds fixed.
Appearance/order/visibility changes rebuild the overall geometry.

---

## Spell History

Optional movable row showing icons for the player's recent successful player-initiated spell casts and item-use spells. Actions are added only after `UNIT_SPELLCAST_SUCCEEDED`, so failed attempts that never succeed are omitted. Each visible action (except the oldest one) shows the elapsed time since the previous action in `0.0` format. Passive proc and damage-tick events are ignored. Entries remain visible for ten seconds; queue length and icon size are configurable. Recording can be toggled independently for the world, dungeons, raids, arenas, and battlegrounds. **Esc → Edit Mode → BetterUI Spell History** shows empty-slot previews, placement, icon size and history length controls, even outside selected recording content.

Elapsed time is centered at the **top** of each icon; combo-point information
is centered at the **bottom**. Rogue finishers snapshot available player combo
points instead of the advertised spell cost, so seven points aren't capped at
six or reduced by a cost modifier. Damaging finishers include Supercharger's
two effective bonus points, plus one for Forced Induction. Fang Strike
(`1301405`) makes Dispatch/Coup use the maximum-point baseline when its presence
can be verified. Coup de Grace (`441776`) is explicitly recognized, including
Dispatch/Eviscerate overrides, and includes its five additional effective points.
For example, 7 points plus Supercharger shows 9; Coup with both shows 14.

Only public snapshots are used in those calculations. The set-bonus aura is
queried only when its spell-specific secrecy predicate explicitly permits it;
unknown resource/charge/tier state leaves the combo-point label **blank**, rather than displaying a guessed count. At
maximum points the tier override cannot change the baseline, so no tier query
is needed. These are pre-cast effective-point snapshots attached to successful
casts, not server-confirmed expenditure records; queue-time state changes can
still differ. Druid actions retain the native pre-cast combo-point-cost display
(including native secret-number formatting). Non-spenders stay blank. No
resource polling or new recurring timers are added.

Under **Combat & Tracking → Spell History**, per-character options are grouped
into **Recording**, **Appearance**, and **Placement**. Unlock to position the
row using dim placeholder slots; lock to hide it when empty or outside selected
content. The size and count sliders preserve existing values during panel
construction/reopening and refresh only Spell History on manual changes.

---

## Merchant Assistant

Optional merchant automation that can:

* Sell poor-quality junk and report the gold earned.
* Repair equipment and report the cost.
* Prefer available guild repair funds before using personal money.

All merchant actions are disabled by default.

---

## Objective Tracker

- Applies the same minimalist reskin to quest and campaign headers, objective lists, achievements, bonus objectives, scenarios/delves, and tracked progress and timer bars.
- Uses outlined text, white active labels, muted completed objectives, square markers, flat fills, charcoal backgrounds, and two-pixel black borders.
- Separates tracker sections with subtle charcoal header strips and fine separators.
- Follows Blizzard Edit Mode's text-size and background-opacity controls, and inherits the tracker's native positioning, height, and scale.
- Preserves native quest interactions, links, item actions, widget colors, and timer warnings. Changes only rendered regions, with no native layout/dirty calls or addon polling.
- Available under **Frames & Visuals → Objective Tracker** and disabled by default on new installations. Mythic+ timer enhancements remain independently configurable under **Combat & Tracking → Mythic+**.
- **Combat & Tracking → Mythic+ → Show elapsed / time limit** optionally changes
  the key clock from remaining time to `12:34 / 34:00`. Requires Mythic+ timer
  enhancements; defaults off. The bar starts empty and fills in elapsed mode;
  remaining mode starts full and drains. Elapsed time continues past the limit
  with a full bar, retaining
  Blizzard's red expired warning. The preparation countdown is unchanged. Uses
  existing native timer updates, without an extra ticker or layout changes.

---

## Mythic+ Tweaks

- Restyles the active Mythic+ objective tracker with flat timer and enemy-forces bars, two-pixel borders, and outlined BetterUI fonts.
- Gives boss objectives and the enemy-forces list compact white text, simple square markers, and muted completed rows with green markers.
- Shows the initial countdown below the dungeon heading, temporarily using the objectives' existing space during prep. Restores the objectives when Blizzard's dungeon timer starts, without changing tracker layout state.
- Displays enemy-forces progress in `XX.XX%` from Blizzard's raw weighted count divided by its total. Weighted criteria can encode `5` force points as `"5%"`; with a total of `729`, that correctly displays `0.69%`. No MDT dependency, NPC tables, or local kill counter is needed, including after a reload or joining mid-run. Unavailable or restricted counts retain Blizzard's native rounded progress.
- Cast earned dungeon portals directly from Mythic+ dungeon icons; unearned portals are gray and not clickable.
- Shows season-best level, clear time, and dungeon score on each icon.
- Highlights the owned keystone dungeon and adds its level to the tooltip.
- Displays a subtle portal cooldown swipe and exact remaining time in the tooltip.

---

## Action Bar Tweaks

The Action Bar Control Center provides per-bar checkboxes for Action Bars 1-8. Each bar can be configured independently without entering action bar IDs manually.

**Hide stance / shapeshift bar** is a separate account-wide option, default off.
It moves the native bar beneath an addon-owned hidden parent outside combat,
hiding both artwork and click targets without rewriting action fields, secure
attributes, visibility drivers or native button methods. Native form/stance
keybindings remain available. Changes wait until combat ends; unchecking
restores the original parent and native placement. A full client restart is
needed when first installing the module.

### Hide Action Bar Borders

Hide button borders on selected action bars.

---

### Hide Macro Text

Hide macro labels on selected action bars.

### Click-Through Action Bars

Prevent selected action bars from receiving mouse clicks while keeping their keybinds functional.

---

## Installation

Runtime sources are organized under `Core/` and `Modules/`; the TOC remains the
only loader. Upgrading from the former flat layout requires replacing the addon
folder and fully restarting WoW to load the changed manifest paths. Settings and
SavedVariables are not migrated by this reorganization. Textures/icons at the
addon root and audio under `Sounds/` retain their original paths, including the
external **BetterUI Smooth** media registration and persisted texture choices.

1. Download or clone the desired repository version.
2. Put the addon folder, named **BetterUI**, into:

```
World of Warcraft/_retail_/Interface/AddOns/
```

3. Start or fully restart WoW after installation or changes to the TOC/module
   list. A restart is also required for cached media changes. For ordinary
   settings or Lua updates without manifest/media changes, use `/reload`.

---

## Configuration

Settings are available in:

```
Game Menu → Options → AddOns → BetterUI
```

or via slash command:

```
/bui
```

Settings sections are collapsed by default and remember their expanded state between sessions.
Dedicated spec sections only appear for the active specialization (for example,
Envenom/bleed coverage/weapon swap for Assassination and Blade Flurry for Outlaw).
Settings reflow on specialization changes without changing saved preferences.

---

## License

[Beer-Ware License](../LICENSE). Asset provenance and third-party attribution are
in [ASSETS.md](../ASSETS.md).
