local root = (arg[1] or ".") .. "/"
local ns = { Features = {} }
local env = setmetatable({ CreateFrame = function() return { SetScript = function() end } end }, { __index = _G })
local loader = assert(loadfile(root .. "Modules/UnitFrames/PartyDefensives.lua")); setfenv(loader, env); loader("BetterUI", ns)
local feature = ns.Features.PartyDefensives
assert(feature.catalogueVersion == "12.1.5.70575")
-- Same-class activation IDs verified in SimC's pinned 12.1.5 export. Triggered
-- buff entries must point to one of these producers instead of being guessed
-- current just because an old name/tooltip still exists.
local current = {
	DEATHKNIGHT = { 48707, 48792, 49039, 55233, 49028, 195182, 51052 },
	DEMONHUNTER = { 198589, 196718, 203720, 187827, 1265924 },
	DRUID = { 22812, 61336, 192081, 22842, 102342 },
	EVOKER = { 363916, 374348, 357170, 374227 },
	HUNTER = { 186265, 264735, 53480, 5384 },
	MAGE = { 45438, 414658, 55342, 342245, 110959, 11426, 235450, 235313 },
	MONK = { 388917, 322507, 1241059, 116849, 122470 },
	PALADIN = { 642, 498, 31850, 86659, 1261562, 1022, 204018, 6940, 53600 },
	PRIEST = { 19236, 47585, 586, 33206, 47788, 62618, 17 },
	ROGUE = { 31224, 5277, 1966, 185311, 31230, 1856 },
	SHAMAN = { 108271, 98008 }, WARLOCK = { 104773, 108416 },
	WARRIOR = { 871, 118038, 184364, 97462, 23920, 190456, 2565, 3411 },
}
local removed = { 194679, 200851, 388035, 122783, 122278, 115176, 243435, 205191, 213602, 47536,
	108270, 114893, 110913, 113860, 81781, 191427, 162264 }
local catalogue, auras, count = {}, {}, 0
for _, class in ipairs(feature.classes) do
	local allowed, used = {}, {}
	for _, id in ipairs(assert(current[class[1]], "Unreviewed class")) do allowed[id] = true end
	for _, spell in ipairs(class[3]) do
		local id, activation = spell[1], spell.abilityID or spell[1]
		assert(allowed[activation] and not used[activation], "Unverified/duplicate class activation " .. activation)
		assert(not catalogue[id], "Duplicate selectable preset " .. id)
		used[activation], catalogue[id], count = true, spell, count + 1
		for _, auraID in ipairs(spell.auras or spell) do
			assert(not auras[auraID], "Duplicate aura across selectable presets " .. auraID)
			auras[auraID] = true
		end
	end
	for id in pairs(allowed) do assert(used[id], "Verified class coverage lost " .. id) end
end
assert(#feature.classes == 13 and count == 72)
for _, id in ipairs(removed) do assert(not catalogue[id] and not auras[id], "Retired/invalid effect reintroduced " .. id) end
for display, expected in pairs({ [49028] = 81256, [51052] = 145629, [196718] = 209426, [203720] = 203819,
	[374348] = 374349, [342245] = 110909, [110959] = 113862, [115203] = 120954, [122470] = 125174,
	[53600] = 132403, [62618] = 81782, [1856] = 11327, [98008] = 98007, [97462] = 97463,
	[2565] = 132404, [3411] = 147833 }) do
	assert(catalogue[display].auras[1] == expected and #catalogue[display].auras == 1 and not auras[display],
		"Cast/talent ID used instead of actual helpful aura " .. display)
end
assert(auras[212800] and auras[45182] and auras[184662] and auras[1241059] and auras[263648]
	and auras[31224] and auras[5277] and auras[1966], "Current triggered/active buffs were incorrectly discarded")
print("PASS party defensive catalogue: 72 effects tied to current 12.1.5 same-class activations, retired-ID exclusions, no duplicate Blur, explicit current aura mappings")
