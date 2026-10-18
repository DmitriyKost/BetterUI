# Better UI

Lightweight addon that provides small quality-of-life improvements for the default Blizzard UI.

The addon is modular, so individual features can be enabled or disabled from the in-game settings panel.

---

# Features

## Character Window Improvements

* Displays secondary stat ratings alongside percentages in the character panel.
* Displays Blizzard's equipped average item level and per-item levels on character and inspect frames.
* Displays item levels on equippable items in bags.
* Shows enchant and socket indicators directly on equipped items.
* Adds the same item level, enchant, and socket overlays when inspecting another player.
* Provides separate settings for each overlay type and for character and inspect frames.

---

## Brewmaster Monk Tools

### Personal Stagger Display

Blizzard’s default stagger bar caps the displayed stagger amount at 100% of your maximum health, even though the real stagger pool can grow far beyond that.

BetterUI replaces the Personal Resource Display Stagger bar with a configurable rectangular display, adds the true uncapped percentage and pool value, and hides the duplicate player-frame Stagger bar while enabled. Width, height, and font size are configurable.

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

BetterUI can replace Personal Resource Display's circular Chi points with five or six rectangular segments. Filled segments use the native cyan Chi palette, empty segments use its bronze accents, and width, height, and spacing are configurable.

---

## Rogue and Druid Combo Points

BetterUI can replace Personal Resource Display's Combo Points with configurable rectangular segments. Active points use the classic red palette, Rogue supercharged points use blue, and empty points use a charcoal background.

---

## Rogue Tools

### Poison Reminder

Shows compact clickable poison icons when an applied poison has less than five minutes remaining or a poison from the established setup is removed. The reminder has a lockable drag handle, remembers its position, and keeps poison icons in stable slots while applying them. PvE suggestions use Instant plus Atrophic Poison for Outlaw and Subtlety; PvP mode uses Wound plus Crippling Poison. Assassination suggestions account for Dragon-Tempered Blades and can guide a two-lethal, two-non-lethal setup. Applying one suggestion leaves the remaining setup icons visible, while alternate poison choices still satisfy their matching slots.

---

## Unit Frame Enhancements

### Health Bar Overlays

Adds absorb value to health bars (requires Interface->Display->Status Text to be 'Both'):

* Current HP
* HP percentage
* Absorb values

---

## Player Cast Bar

Optional rectangular styling for Blizzard's player cast bar. The spell name and remaining cast time are placed inside the bar, ornate artwork and the moving spark are removed, and flat semantic cast/channel colors are shown over a charcoal background. Width and height can be adjusted independently. Position and overall scale remain controlled by Blizzard Edit Mode.

---

## Boss Abilities

Optional flat styling for the Boss Abilities Bars view. The fill color is customizable and defaults to a muted red over a charcoal background with outlined text and an exact two-pixel black border. Bar size, position, sorting, and behavior remain controlled by Blizzard Edit Mode.

---

## Totem Frame

Keeps Blizzard's native circular totem display intact while providing an independently movable position that persists across reloads. Unlock mode shows a draggable preview made from native-style totem icons. Position changes are deferred during combat.

---

## Cooldown Manager

Optional refinements for Blizzard's Cooldown Manager:

* Shows tenths of a second on tracked buff cooldowns below ten seconds.
* Tightens proc glow animations around Essential and Utility cooldown icons while preserving Blizzard's animation timing.
* Restyles tracked buff bars with neutral gray flat fills, charcoal backgrounds, black borders, configurable outlined text, and persistent per-buff custom or class-color overrides.
* Fixes Heart of the Jade Serpent countdowns for Windwalker Monks.

Viewer position, icon size, layout, and tracked abilities remain controlled by Blizzard Edit Mode and Cooldown Manager settings.

Whirling Dragon Punch and Unity Within Heart of the Jade Serpent procs are not additive, so they share the upper timer. Unity Within takes visual priority when they overlap and uses a Monk-green countdown because its effect is empowered to 200% of the regular proc. Zenith is additive with either primary proc, so it keeps an independent lower timer. This makes the duration of the strongest overlapping Heart of the Jade Serpent window visible while replacing Blizzard's ambiguous native countdown.

---

## Performance Monitor

Optional movable on-screen performance text showing:

* FPS
* Home latency
* World latency
* Horizontal or stacked layout
* Class-colored or white text
* Configurable font size and refresh interval
* Position reset from settings

---

## Spell History

Optional movable row showing icons for the player's recent successful player-initiated spell casts and item-use spells. Actions are added only after `UNIT_SPELLCAST_SUCCEEDED`, so failed attempts that never succeed are omitted. Each visible action (except the oldest one) shows the elapsed time since the previous action in `0.0` format. Passive proc and damage-tick events are ignored. Entries remain visible for ten seconds; queue length and icon size are configurable. Recording can be toggled independently for the world, dungeons, raids, arenas, and battlegrounds. Unlocked mode previews empty icon slots for positioning.

---

## Merchant Assistant

Optional merchant automation that can:

* Sell poor-quality junk and report the gold earned.
* Repair equipment and report the cost.
* Prefer available guild repair funds before using personal money.

All merchant actions are disabled by default.

---

## Mythic+ Tweaks

- Cast earned dungeon portals directly from Mythic+ dungeon icons; unearned portals are gray and not clickable.
- Shows season-best level, clear time, and dungeon score on each icon.
- Highlights the owned keystone dungeon and adds its level to the tooltip.
- Displays a subtle portal cooldown swipe and exact remaining time in the tooltip.

---

## Action Bar Tweaks

The Action Bar Control Center provides per-bar checkboxes for Action Bars 1-8. Each bar can be configured independently without entering action bar IDs manually.

### Hide Action Bar Borders

Hide button borders on selected action bars.

---

### Hide Macro Text

Hide macro labels on selected action bars.

### Click-Through Action Bars

Prevent selected action bars from receiving mouse clicks while keeping their keybinds functional.

---

# Installation

1. Download or clone the repository.
2. Extract the folder into:

```
World of Warcraft/_retail_/Interface/AddOns/
```

3. Reload UI:

```
/reload
```

---

# Configuration

Settings are available in:

```
Game Menu → Options → AddOns → BetterUI
```

or via slash command:

```
/bui
```

Settings sections are collapsed by default and remember their expanded state between sessions.

---

# License
Beer-Ware License.
