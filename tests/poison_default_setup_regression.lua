local root = (arg[1] or '.') .. '/'
local auras, dragon = {}, true
local ns = { DB = {}, Features = {}, ReminderStyle = { HEADER_HEIGHT = 22, HEADER_GAP = 4 } }
local env = setmetatable({
	BetterUIDB = ns.DB, UnitClass = function() return 'Rogue', 'ROGUE' end, GetSpecialization = function() return 1 end,
	GetTime = function() return 1000 end,
	C_SpellBook = { IsSpellKnown = function(id) if id == 381801 then return dragon end; return true end },
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end },
	CreateFrame = function() return { RegisterEvent = function() end, RegisterUnitEvent = function() end, SetScript = function() end } end,
}, { __index = _G }); env._G = env
local loader = assert(loadfile(root .. 'Modules/Reminders/RoguePoisonReminder.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.RoguePoisonReminder
local recommendations = feature:GetRecommendedPoisons()
assert(#recommendations == 3)
for _, poison in ipairs(recommendations) do assert(poison.spellID ~= 3408); auras[poison.spellID] = { expirationTime = 4600 } end
auras[3408] = { expirationTime = 1001 }
assert(#feature:GetWarnings() == 0, 'PvE DT still refreshes Crippling or requires a fourth poison')
auras[381637] = nil
local warnings = feature:GetWarnings()
assert(#warnings == 1 and warnings[1].spellID == 381637 and warnings[1].missing, 'Removing Crippling changed normal missing-poison recovery')
ns.DB.roguePoisonUsePvPSuggestions = true
local found; for _, poison in ipairs(feature:GetRecommendedPoisons()) do if poison.spellID == 3408 then found = true end end
assert(found, 'PvP Crippling suggestion was removed')
ns.DB.roguePoisonUsePvPSuggestions, dragon = false, false
assert(#feature:GetRecommendedPoisons() == 2, 'Non-DT baseline changed unexpectedly')
print('PASS default poison setup: PvE DT uses three poisons, no Crippling refresh/recovery, PvP unchanged, original slot/missing logic preserved')
