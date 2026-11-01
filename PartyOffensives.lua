local _, NS = ...
local Feature = { catalogueVersion = "12.1.5.70575" }
NS.Features.PartyOffensives = Feature

-- Helpful buffs on the player/recipient, not enemy debuffs, summons or pet
-- cooldown estimates. Cast-to-buff mappings are intentional. See the audit.
Feature.classes = {
	{ "DEATHKNIGHT", "Death Knight", { { 51271 }, { 47568 } } },
	{ "DEMONHUNTER", "Demon Hunter", { { 191427, auras = { 162264 } }, { 187827 } } },
	{ "DRUID", "Druid", { { 102560, abilityID = 394013 }, { 102543 }, { 102558 }, { 106951, abilityID = 343223 }, { 50334 } } },
	{ "EVOKER", "Evoker", { { 375087 }, { 395152 } } },
	{ "HUNTER", "Hunter", { { 19574, auras = { 186254 } }, { 288613 } } },
	{ "MAGE", "Mage", { { 365350, auras = { 365362 } }, { 190319 } } },
	{ "MONK", "Monk", { { 1249625 } } },
	{ "PALADIN", "Paladin", { { 31884 } } },
	{ "PRIEST", "Priest", { { 10060 }, { 228260, auras = { 194249 } } } },
	{ "ROGUE", "Rogue", { { 185313, auras = { 185422 } }, { 13750 }, { 121471 } } },
	{ "SHAMAN", "Shaman", { { 114050 }, { 114051 } } },
	{ "WARLOCK", "Warlock", { { 442726, abilityID = 430014 } } },
	{ "WARRIOR", "Warrior", { { 1719 }, { 107574 } } },
}
NS.InitializePartyAuraFeature(Feature, true)
