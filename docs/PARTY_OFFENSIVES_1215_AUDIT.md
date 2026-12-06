# Party damage-buff catalogue: Retail 12.1.5

Uses the same **12.1.5.70575** reference export as Party Defensives:
[SimulationCraft 9a88e797ee47865b3355aaa7358f06dc3f8d9c99](https://github.com/simulationcraft/simc/tree/9a88e797ee47865b3355aaa7358f06dc3f8d9c99/engine/dbc/generated).
Baseline/spec/talent activations were checked in `class_spells.inc`,
`specialization_spells.inc` and `trait_data.inc`. Current tooltip/buff records
at `https://nether.wowhead.com/tooltip/spell/<ID>` support the distinct aura
mappings. The existence of a historical spell name alone is insufficient.

These are **27 curated helpful buffs**, not all possible cooldowns. They are
observed on player/group recipients regardless of caster, using the secure
Blizzard aura filter. No cast inference, enemy debuff queries, pet monitoring,
or estimates of cooldown readiness are added.

| Class | Presets (buff ID where distinct) |
|---|---|
| Death Knight | Pillar of Frost 51271; Empower Rune Weapon 47568 |
| Demon Hunter | Havoc Metamorphosis 191427 (162264); Vengeance Metamorphosis 187827 |
| Druid | Incarnation: Chosen of Elune 102560 from current talent 394013; Avatar of Ashamane 102543; Guardian of Ursoc 102558; Feral Berserk 106951 from current talent 343223; Guardian Berserk 50334 |
| Evoker | Dragonrage 375087; Ebon Might recipient buff 395152 |
| Hunter | Bestial Wrath **player** buff 186254 from 19574; Trueshot 288613 |
| Mage | Arcane Surge 365350 (365362); Combustion 190319 |
| Monk | Zenith 1249625 |
| Paladin | Avenging Wrath 31884 |
| Priest | Power Infusion 10060; Voidform talent 228260 (194249) |
| Rogue | Shadow Dance 185313 (185422); Adrenaline Rush 13750; Shadow Blades 121471 |
| Shaman | Elemental Ascendance 114050; Enhancement Ascendance 114051 |
| Warlock | Malevolence 442726 from current Hellcaller talent 430014 |
| Warrior | Recklessness 1719; Avatar 107574 |

Vengeance Metamorphosis can be selected in either display, independently.
Power Infusion/Ebon Might show on the recipient, not only the casting class.

Excluded examples: Deathmark/Kingsbane are hostile effects; Xuen/Tyrant/
Darkglare/Infernal do not establish a matching player-buff window just from
their summon duration. The old Icy Veins, Coordinated Assault and Dark Soul
presets are not reintroduced without a current activation/buff mapping.
Additional helpful buff IDs can be selected manually in the UI.

Settings and filtering are separate from Party Defensives. Only the defensive
feature manages Blizzard's centered defensive option. Both displays exclude
raids and ordinary party frames, and both have native-flow Edit Mode previews.
