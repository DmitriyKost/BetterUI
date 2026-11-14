# Changelog

## 2.1.0

### Appearance
- Optional square cooldown and aura icons, black borders, consistent padding,
  and shared gold highlights across CDM and Custom Utility displays.
- Target/Focus aura replacements with larger important/removable enemy buffs,
  dispel/Enrage highlights, and your debuffs plus important effects/CC from others.
- Shared Flat, Smooth, Soft and Dim bar textures, with per-resource colors.
- Centered incomplete CDM rows and adjustable Edit Mode highlight opacity.
- Optional chat scrollbar hiding; Damage Meter rows reclaim the hidden scrollbar gutter.

### Resources and tracking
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
- Steady six-stack Opportunity highlight and effective Rogue finisher points
  in Spell History; unavailable point snapshots leave the label blank.
- Independent main-hand/off-hand preparation coatings and corrected in-run poison thresholds.
- Optional stance/shapeshift-bar hiding; native stance keybindings remain available.
- Shared resource layout and text appearance participate in profile copying.

### Fixes and removals
- Corrected charged-spell cooldown sources, square recharge swipes, range
  overlays, and count/countdown layering.
- Corrected HotJS/Hit Combo presentation and Monk resource anchoring.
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
