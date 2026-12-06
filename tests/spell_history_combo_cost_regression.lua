local root = (arg[1] or ".") .. "/"
local now, class, costs, queries = 100, "ROGUE", nil, 0
local points, maximum, charged, forced, fang, auraRestricted, spec = 7, 7, nil, false, false, false, 260
local coupOverride = false
local secret = {}
local objects, timers = {}, {}
local function Object(parent)
	local o = { parent = parent, shown = true, events = {}, scripts = {} }
	objects[#objects + 1] = o
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:RegisterEvent(key) self.events[key] = true end
	function o:RegisterUnitEvent(key, unit) assert(unit == "player"); self.events[key] = true end
	function o:CreateTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:SetPoint(...) self.point = { ... } end
	function o:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
	function o:SetText(text) self.text, self.nativeNumber = text, nil end
	function o:SetFormattedText(format, number)
		assert(format == "%d")
		-- Model the native formatter accepting an opaque numeric value. Lua
		-- deliberately never formats/compares that value in this fixture.
		self.nativeNumber = number
	end
	function o:GetText() error("History must not read back rendered text") end
	function o:GetFont() return "native.ttf", 10, "" end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(value) self.shown = value end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "RegisterForDrag" or key == "ClearAllPoints" then return function() end end
	end })
end
local db = { spellHistoryRecordWorld = true, spellHistoryLocked = true, spellHistoryIconSize = 38, spellHistoryQueueSize = 6 }
local ns = { Features = {}, DB = db, OnSettingChanged = function() end }
local env = setmetatable({
	BetterUIDB = db, UIParent = Object(),
	CreateFrame = function(_, _, parent) return Object(parent) end,
	GetTime = function() return now end,
	UnitClassBase = function() return class end,
	IsInInstance = function() return false, "none" end,
	issecretvalue = function(value) return value == secret end,
	UnitPower = function(unit, power) assert(unit == "player" and power == 4); return points end,
	UnitPowerMax = function(unit, power) assert(unit == "player" and power == 4); return maximum end,
	GetUnitChargedPowerPoints = function(unit) assert(unit == "player"); return charged end,
	IsPlayerSpell = function(id) assert(id == 470668); return forced end,
	GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return spec end,
	C_Secrets = { ShouldSpellAuraBeSecret = function(id) assert(id == 1301405); return auraRestricted end },
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
		assert(id == 1301405 and auraRestricted == false, "Queried a restricted aura")
		if fang then return {} end
	end },
	C_Spell = {
		GetOverrideSpell = function(id) return coupOverride and 441776 or id end,
		GetSpellInfo = function(id) assert(id ~= secret); return { iconID = id + 100, name = tostring(id) } end,
		GetSpellPowerCost = function() queries = queries + 1; return costs end,
	},
	C_Timer = { NewTimer = function(delay, fn)
		local timer = { delay = delay, callback = fn, Cancel = function(self) self.cancelled = true end }
		timers[#timers + 1] = timer; return timer
	end },
}, { __index = _G }); env._G = env
local file = assert(io.open(root .. "Modules/Combat/SpellHistory.lua")); local source = file:read("*a"); file:close()
local chunk = assert(loadstring(source)); setfenv(chunk, env); chunk("BetterUI", ns)
local feature, driver = ns.Features.SpellHistory, objects[#objects]
local function Sent(guid, id) driver.scripts.OnEvent(driver, "UNIT_SPELLCAST_SENT", "player", secret, guid, id) end
local function Done(guid, id, event) driver.scripts.OnEvent(driver, event or "UNIT_SPELLCAST_SUCCEEDED", "player", guid, id) end
feature:Enable()
assert(feature.icons[1].timeText.point[1] == "TOP" and feature.icons[1].timeText.point[5] == -2)
assert(feature.icons[1].comboText.point[1] == "BOTTOM" and feature.icons[1].comboText.point[5] == 2)
costs = { { type = 3, cost = 30 }, { type = 4, cost = 6, requiredAuraID = 0 } }
Sent("finisher", 2098)
costs[2].cost, points = 1, 1 -- Refund/post-cast changes must not rewrite the snapshot.
Sent("finisher", 2098)
Done("finisher", 2098)
assert(feature.entries[1].comboPointsSpent == 7 and feature.icons[1].comboText.nativeNumber == 7,
	"Seven points were capped at the six-point advertised cost")
costs = { { type = 3, cost = 40 } }
now = now + 1.2; Sent("builder", 1002); Done("builder", 1002)
assert(not feature.icons[1].comboText.shown and feature.icons[2].comboText.nativeNumber == 7)
assert(feature.icons[1].timeText.shown and feature.icons[1].timeText.text == "1.2")
points = 7; charged = { 3 }
Sent("charged", 2098); Done("charged", 2098)
assert(feature.icons[1].comboText.nativeNumber == 9, "Supercharged point didn't add two effective points")
forced = true; Sent("induction", 2098); Done("induction", 2098)
assert(feature.icons[1].comboText.nativeNumber == 10, "Forced Induction bonus was omitted")
points, charged, forced = 3, { 7 }, false
Sent("bankedCharge", 315341); Done("bankedCharge", 315341)
assert(feature.icons[1].comboText.nativeNumber == 5, "An unfilled charged slot was treated as an exact-point requirement")
charged, forced, fang, points = nil, false, true, 5
costs = { { type = 4, cost = 0, requiredAuraID = 0 } }
Sent("tier", 2098); Done("tier", 2098)
assert(feature.icons[1].comboText.nativeNumber == 7, "Fang Strike used the reduced cost instead of maximum effective points")
charged = { 1 }; Sent("tierCharged", 2098); Done("tierCharged", 2098)
assert(feature.icons[1].comboText.nativeNumber == 9)
fang, charged, points = false, nil, 7
costs = nil; Sent("coup", 441776); Done("coup", 441776)
assert(feature.icons[1].comboText.nativeNumber == 12 and feature.entries[1].spellID == 441776,
	"Coup de Grace without a cost-table row wasn't counted")
Sent("replacement", 2098); Done("replacement", 441776)
assert(feature.entries[1].spellID == 441776 and feature.icons[1].comboText.nativeNumber == 12)
charged = { 1 }; Sent("chargedCoup", 441776); Done("chargedCoup", 441776)
assert(feature.icons[1].comboText.nativeNumber == 14, "Coup's five bonus points and Supercharger didn't combine")
charged, coupOverride = nil, true
Sent("clientOverride", 2098); coupOverride = false; Done("clientOverride", 2098)
assert(feature.entries[1].spellID == 441776 and feature.icons[1].comboText.nativeNumber == 12,
	"Coup override disappeared before success and lost the action identity/bonus")
charged = { 1 }; Sent("utility", 408); Done("utility", 408)
assert(feature.icons[1].comboText.nativeNumber == 7, "Non-damaging finisher consumed a supercharge")
charged = nil; points = secret; Sent("private", 2098); Done("private", 2098)
assert(feature.entries[1].comboPointsUnknown and feature.icons[1].comboText.text == "" and not feature.icons[1].comboText.shown)
points, auraRestricted = 5, true; Sent("privateAura", 2098); Done("privateAura", 2098)
assert(feature.icons[1].comboText.text == "" and not feature.icons[1].comboText.shown, "Restricted tier state was guessed or displayed")
points = 7; Sent("irrelevantTier", 2098); Done("irrelevantTier", 2098)
assert(feature.icons[1].comboText.nativeNumber == 7, "A tier query blocked an already-maximum baseline")
auraRestricted, points = false, 7; charged = secret; Sent("privateCharges", 2098); Done("privateCharges", 2098)
assert(feature.icons[1].comboText.text == "" and not feature.icons[1].comboText.shown); charged = nil
local count = #feature.entries
Sent("failed", 1005); Done("failed", 1005, "UNIT_SPELLCAST_FAILED")
assert(#feature.entries == count and feature.pendingCasts.failed == nil)
costs = { { type = secret, cost = 7 }, { type = 4, cost = 5, requiredAuraID = 123, hasRequiredAura = false } }
Sent("inactive", 1006); Done("inactive", 1006); assert(not feature.icons[1].comboText.shown)
costs = secret; Sent("unknown", 1007); Done("unknown", 1007); assert(not feature.icons[1].comboText.shown)
class = "DRUID"; costs = { { type = 4, cost = 5, requiredAuraID = 123, hasRequiredAura = true } }
Sent("feral", 1008); Done("feral", 1008); assert(feature.icons[1].comboText.nativeNumber == 5)
class = "MONK"; local before = queries
Sent("monk", 1009); Done("monk", 1009); assert(queries == before and not feature.icons[1].comboText.shown)
class = "ROGUE"; before = queries
Sent(secret, 1010); Sent("secretSpell", secret); assert(queries == before)
local retained = #feature.entries
ns.AddonEditMode = { IsEditing = function() return true end }
db.enableSpellHistory, db.spellHistoryRecordWorld = true, false
feature:RefreshSettings()
assert(#feature.entries == retained, 'Previewing a recording-filter change discarded real history before Apply')
ns.AddonEditMode = nil; db.spellHistoryRecordWorld = true
db.spellHistoryLocked = false; feature:Clear()
for _, icon in ipairs(feature.icons) do assert(not icon.comboText.shown and icon.comboText.nativeNumber == nil) end
local editing = true
ns.AddonEditMode = { IsEditing = function(_, id) assert(id == 'spellHistory'); return editing end }
db.spellHistoryRecordWorld = false; feature:ApplyLock()
assert(feature.frame.shown and feature.icons[1].shown and not feature.frame.handle.shown,
	'Edit Mode did not preview an empty restricted-content history or retained its legacy handle')
editing = false; feature:Refresh()
assert(not feature.frame.shown and not feature.icons[1].shown and db.spellHistoryLocked == false,
	'Edit preview escaped into gameplay or changed the saved legacy lock preference')
feature:Disable(); before = queries; Sent("disabled", 1011); assert(queries == before)
for _, object in ipairs(objects) do assert(not object.scripts.OnUpdate, "Spell history added per-frame polling") end
print("PASS Spell History: 7-point finishers, Fang Strike max-point override, Supercharger/Forced Induction, Coup de Grace replacement, restricted-state unknowns, cast correlation and cleanup")
