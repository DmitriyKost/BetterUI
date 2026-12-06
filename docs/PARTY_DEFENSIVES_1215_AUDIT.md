# Party defensive catalogue: Retail 12.1.5

Audited 2026-10-28. Target data: **12.1.5.70575**, hotfix date 2026-10-27.

## Evidence

SimulationCraft commit **9a88e797ee47865b3355aaa7358f06dc3f8d9c99**:

- [Client version](https://github.com/simulationcraft/simc/blob/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated/client_data_version.inc)
- [Active class spells](https://github.com/simulationcraft/simc/blob/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated/class_spells.inc)
- [Specialization spells](https://github.com/simulationcraft/simc/blob/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated/specialization_spells.inc)
- [Current talent records](https://github.com/simulationcraft/simc/blob/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated/trait_data.inc)
- [Linked spell/effect records](https://github.com/simulationcraft/simc/blob/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated/sc_spell_data.inc)

Each of the 72 retained effects was checked against a **same-class** baseline,
specialization or talent record. Buff-only entries have an explicit `abilityID`
to record their current producer. Current buff tooltips were checked through
`https://nether.wowhead.com/tooltip/spell/<aura ID>` for the separate aura
mappings below. The generated spell table is supporting evidence, not a list
of everything players can currently learn: it also contains triggered effects
and historical spells still referenced elsewhere. Likewise, a successful
`C_Spell.GetSpellInfo()` response alone does **not** establish current availability.

No network requests or database checks are added to the running addon.

## Current preset inventory

Numbers in parentheses are the actual helpful aura when different from the
displayed cast/selection ID. This is a curated active-effect list, not a claim
to cover every racial, item, hero-talent proc or future hotfix.

| Class | Retained/current effects |
|---|---|
| Death Knight | Anti-Magic Shell 48707; Icebound Fortitude 48792; Lichborne 49039; Vampiric Blood 55233; Dancing Rune Weapon 49028 (81256); Bone Shield 195181, produced by current Marrowrend 195182; Anti-Magic Zone 51052 (145629) |
| Demon Hunter | Blur aura 212800, cast by current Blur 198589; Darkness 196718 (209426); Demon Spikes 203720 (203819); Vengeance Metamorphosis 187827; Soul Barrier 263648 from current talent 1265924 |
| Druid | Barkskin 22812; Survival Instincts 61336; Ironfur 192081; Frenzied Regeneration 22842; Ironbark 102342 |
| Evoker | Obsidian Scales 363916; Renewing Blaze talent 374348's healing effect (374349); Time Dilation 357170; Zephyr 374227 |
| Hunter | Aspect of the Turtle 186265; Survival of the Fittest 264735; Roar of Sacrifice 53480; Feign Death 5384 |
| Mage | Ice Block 45438; Ice Cold 414658; Mirror Image 55342; Alter Time 342245 (110909); Greater Invisibility 110959 (113862); Ice Barrier 11426; Prismatic Barrier 235450; Blazing Barrier 235313 |
| Monk | Fortifying Brew base 115203/current talent 388917 (120954); Celestial Brew 322507; Celestial Infusion 1241059; Life Cocoon 116849; Touch of Karma 122470 (125174) |
| Paladin | Divine Shield 642; Divine Protection 498; Ardent Defender 31850; Guardian of Ancient Kings 86659; Shield of Vengeance absorb 184662 from current talent 1261562; Blessing of Protection 1022; Blessing of Spellwarding 204018; Blessing of Sacrifice 6940; Shield of the Righteous 53600 (132403) |
| Priest | Desperate Prayer 19236; Dispersion 47585; Fade 586; Pain Suppression 33206; Guardian Spirit 47788; Power Word: Barrier 62618 (81782); Power Word: Shield 17 |
| Rogue | Cloak of Shadows 31224; Evasion 5277; Feint 1966; Crimson Vial 185311; Cheating Death buff 45182 from current Cheat Death talent 31230; Vanish 1856 (11327) |
| Shaman | Astral Shift 108271; Spirit Link Totem 98008 (98007) |
| Warlock | Unending Resolve 104773; Dark Pact 108416 |
| Warrior | Shield Wall 871; Die by the Sword 118038; Enraged Regeneration 184364; Rallying Cry 97462 (97463); Spell Reflection 23920; Ignore Pain 190456; Shield Block 2565 (132404); Intervene 3411 (147833) |

## Removed or corrected entries

| Old entry | Reason |
|---|---|
| Rune Tap 194679 | [Removed in 12.0.0](https://warcraft.wiki.gg/wiki/Rune_Tap); absent from current Blood talents. |
| Rage of the Sleeper 200851 | Legion artifact activation, not a current Druid ability/talent. Neither this artifact spell nor a current playable replacement is in the target class/talent lists. |
| Fortitude of the Bear 388035 | Current database record is a permanent passive 3% damage reduction, not the former timed defensive. Excluded from active reminders. |
| Dampen Harm 122278 | [Removed in 12.0.0](https://warcraft.wiki.gg/wiki/Dampen_Harm). |
| Zen Meditation 115176 | [Removed in 11.2.0](https://warcraft.wiki.gg/wiki/Zen_Meditation). |
| Standalone Diffuse Magic 122783 | Current talent 1243287 modifies Fortifying Brew; it is not the old independently activated six-second defensive. Fortifying Brew remains tracked. |
| Fortifying Brew alias 243435 | Historical variant, not in the target linked class-spell export. Current Brew uses aura 120954. |
| Eye for an Eye 205191 | Old activated Retribution defensive; current same-name talent 469309 is passive retaliation during other defensives. [Current design](https://warcraft.wiki.gg/wiki/Eye_for_an_Eye). |
| Greater Fade 213602 | [Removed in 10.0.0](https://warcraft.wiki.gg/wiki/Greater_Fade); ordinary Fade remains. |
| Rapture 47536 | [Retail active removed in 11.1.0](https://warcraft.wiki.gg/wiki/Rapture); do not confuse with the older Classic passive sharing the name. |
| Stone Bulwark Totem 108270 / shield 114893 | [Removed in 12.0.0](https://warcraft.wiki.gg/wiki/Stone_Bulwark_Totem). Spirit Link's current protective aura is included instead. |
| Dark Bargain 110913 | [Removed in 7.0.3](https://warcraft.wiki.gg/wiki/Dark_Bargain). |
| Greater Invisibility alias 113860 | Not in the target linked export; current protective aura is 113862. |
| Barrier alias 81781 | Tooltip lookup returns 404; current Power Word: Barrier protection is 81782. |
| Duplicate Blur | 198589 is the cast, 212800 its active defensive aura. There is now one selectable effect, retaining the original aura's selection ID 212800. |
| Havoc Metamorphosis 191427 / 162264 | Still exists, but the sustained aura is offensive Haste/form, not the Vengeance health/armor defensive. Vengeance Metamorphosis remains. |
| Shield of Vengeance | Not removed just because old activated-cast availability changed: current talent 1261562 explicitly triggers the still-current absorb 184662. |
| Renewing Blaze | Not an independent defensive button in the target data. Current talent modifies Obsidian Scales; track the actual healing aura 374349 instead of passive 374348. |

User-added custom spells and saved per-spell choices are not deleted. Removed
presets no longer feed the native filters or Edit Mode samples. The test locks
the curated inventory to the audited class activation set and guards known
retired IDs and corrected cast/aura mappings. It does not substitute for live
party/combat testing of buff delivery, range or private aura rendering.
