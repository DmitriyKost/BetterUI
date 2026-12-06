local root = (arg[1] or ".") .. "/"
local ns = { Features = {}, InitializePartyAuraFeature = function(feature, offensive) assert(offensive); feature.initialized = true end }
local loader = assert(loadfile(root .. "Modules/UnitFrames/PartyOffensives.lua")); loader("BetterUI", ns)
local feature = ns.Features.PartyOffensives
assert(feature.initialized and feature.catalogueVersion == "12.1.5.70575")
-- Activation IDs from the same pinned SimC export as the defensive catalogue.
-- Auras must belong to players/recipients, not hostile targets or pets.
local current = {
	DEATHKNIGHT = { 51271, 47568 }, DEMONHUNTER = { 191427, 187827 },
	DRUID = { 394013, 102543, 102558, 343223, 50334 }, EVOKER = { 375087, 395152 },
	HUNTER = { 19574, 288613 }, MAGE = { 365350, 190319 }, MONK = { 1249625 },
	PALADIN = { 31884 }, PRIEST = { 10060, 228260 }, ROGUE = { 185313, 13750, 121471 },
	SHAMAN = { 114050, 114051 }, WARLOCK = { 430014 }, WARRIOR = { 1719, 107574 },
}
local entries, auras, count = {}, {}, 0
for _, class in ipairs(feature.classes) do
	local allowed, used = {}, {}
	for _, id in ipairs(assert(current[class[1]])) do allowed[id] = true end
	for _, spell in ipairs(class[3]) do
		local activation = spell.abilityID or spell[1]
		assert(allowed[activation] and not used[activation], "Unverified/duplicate activation " .. activation)
		used[activation], entries[spell[1]], count = true, spell, count + 1
		for _, id in ipairs(spell.auras or spell) do assert(not auras[id], "Duplicate aura " .. id); auras[id] = true end
	end
	for id in pairs(allowed) do assert(used[id]) end
end
assert(#feature.classes == 13 and count == 27)
for spell, aura in pairs({ [191427] = 162264, [19574] = 186254, [365350] = 365362, [228260] = 194249, [185313] = 185422 }) do
	assert(entries[spell].auras[1] == aura and not auras[spell], "Cast ID mistaken for buff " .. spell)
end
for _, id in ipairs({ 360194, 385627, 123904, 265187, 205180, 1122, 12472, 360952, 113858, 113860 }) do
	assert(not entries[id] and not auras[id], "Enemy debuff, summon or retired cooldown added " .. id)
end
print("PASS party offensives: 27 current same-class player/recipient buffs, explicit cast-to-aura aliases, no hostile debuffs, pet-only summons or retired presets")
