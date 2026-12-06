-- lua tests/party_health_text_regression.lua .
local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/UnitFrames/UnitFrames.lua")); local source = file:read("*a"); file:close()
local first = assert(source:find("local function EnsureCompactPartyText(", 1, true))
local last = assert(source:find("local function LayoutCompactBorder(", first, true))
local db, feature, states, hooks = { unitFramesPartyTextMode = "name" }, { _enabled = true }, {}, {}
local raid, editing, combat, allocations, reads = false, false, false, 0, 0
local function Opaque()
	return setmetatable({}, { __tostring = function() error("Formatted private health in Lua") end,
		__add = function() error("Health arithmetic") end, __div = function() error("Health arithmetic") end,
		__mul = function() error("Health arithmetic") end })
end
local health, percent, abbreviation = Opaque(), Opaque(), Opaque()
local function Frame(name, unit)
	local frame = { name = { alpha = 0.65, GetJustifyH = function() return "LEFT" end }, unit = unit }
	function frame:GetName() return name end
	function frame:CreateFontString(_, layer, _, sublevel)
		assert(not combat, "Party text allocated during a combat health update"); allocations = allocations + 1
		local text = { layer = layer, sublevel = sublevel }
		function text:SetAllPoints(region) self.anchor = region end
		function text:SetJustifyH(value) self.justify = value end
		function text:SetTextColor() end
		function text:Hide() self.shown = false end
		function text:Show() self.shown = true end
		function text:SetText(value) self.value, self.format = value, nil end
		function text:SetFormattedText(format, ...) self.format, self.arguments = format, { ... } end
		return text
	end
	states[frame] = {}; return frame, states[frame]
end
local env = setmetatable({ BetterUIDB = db, NS = {}, Feature = feature, compactStates = states,
	IsInRaid = function() return raid end, IsEditModeActive = function() return editing end,
	Scrub = function(value) return type(value) == "string" and value or nil end,
	SetBetterUIFont = function(text, native) text.fontSource = native end,
	HideNativeRegion = function(region) if region.original == nil then region.original = region.alpha end; region.alpha = 0 end,
	RestoreNativeRegion = function(region) region.alpha = region.original or region.alpha; region.original = nil end,
	CurveConstants = { ScaleTo100 = {} },
	UnitHealth = function(unit, predicted) assert(unit == "party1" or unit == "player"); assert(predicted == false); reads = reads + 1; return health end,
	UnitHealthPercent = function(unit, predicted, curve) assert(unit == "party1" or unit == "player"); assert(predicted == false and curve); reads = reads + 1; return percent end,
	AbbreviateNumbers = function(value) assert(value == health); return abbreviation end,
}, { __index = _G })
env._G = env
local loader = assert(loadstring(source:sub(first, last - 1) .. "\nreturn EnsureCompactPartyText, UpdateCompactPartyText, RestoreCompactPartyText"))
setfenv(loader, env); local ensure, update, restore = loader()
local frame, state = Frame("CompactPartyFrameMember2", "party1")
ensure(frame, state); update(frame); assert(allocations == 0 and reads == 0, "Default Name mode allocates or queries health")
db.unitFramesPartyTextMode = "percent"; ensure(frame, state); update(frame)
local text = state.partyHealthText
assert(allocations == 1 and text.anchor == frame.name and text.layer == "BORDER" and text.sublevel == 7)
assert(text.fontSource == frame.name and text.justify == "LEFT" and text.format == "%.0f%%" and text.arguments[1] == percent)
assert(frame.name.alpha == 0 and text.shown)
combat = true; db.unitFramesPartyTextMode = "both"; update(frame)
assert(text.format == "%s | %.0f%%" and text.arguments[1] == abbreviation and text.arguments[2] == percent)
db.unitFramesPartyTextMode = "value"; update(frame); assert(text.value == abbreviation and text.format == nil)
frame.unit, frame.displayedUnit = "party2", "player"; update(frame) -- Vehicle/displayed-unit routing is authoritative.
frame.displayedUnit, frame.unit = nil, "party1"
local unstyled = Frame("CompactPartyFrameMember3", "party1"); update(unstyled); assert(allocations == 1, "Health callback allocates a new label")
db.unitFramesPartyTextMode = "name"; update(frame); assert(not text.shown and frame.name.alpha == 0.65)
db.unitFramesPartyTextMode = "both"; update(frame); raid = true; update(frame)
assert(not text.shown and frame.name.alpha == 0.65)
raid = false; update(frame); editing = true; update(frame); assert(not text.shown and frame.name.alpha == 0.65)
editing = false; update(frame); feature._enabled = false; update(frame); assert(not text.shown and frame.name.alpha == 0.65)
feature._enabled = true; update(frame); env.UnitHealthPercent = nil; update(frame)
assert(not text.shown and frame.name.alpha == 0.65, "Missing native percent API leaves the name hidden")
for _, name in ipairs({ "CompactRaidFrame1", "CompactRaidGroup1Member2", "CompactArenaFrameMember1", "PartyFrameMember1" }) do
	local other = Frame(name, "party1"); ensure(other, states[other]); update(other); assert(not states[other].partyHealthText)
end
combat = false; ensure(frame, state); assert(allocations == 1, "Reapplying the style duplicates labels")
restore(frame, state); assert(frame.name.alpha == 0.65 and not text.shown)
-- Install and execute the actual observer registrations. Forbidden/nameplate
-- callbacks have no known styled state and must return before frame methods.
env.CompactUnitFrame_UpdateHealth = function() end
env.CompactUnitFrame_UpdateName = function() end
env.UpdateCompactPartyText = update
env.hooksecurefunc = function(name, callback) hooks[name] = callback end
local hookFirst = assert(source:find('\tif not Feature._partyHealthTextHooked', 1, true))
local hookLast = assert(source:find('\tif not Feature._compactUpdateHooked', hookFirst, true))
local install = assert(loadstring(source:sub(hookFirst, hookLast - 1))); setfenv(install, env); install()
local forbidden = setmetatable({}, { __index = function() error("Touched forbidden frame") end })
hooks.CompactUnitFrame_UpdateHealth(forbidden); hooks.CompactUnitFrame_UpdateName(forbidden)
assert(hooks.CompactUnitFrame_UpdateHealth and hooks.CompactUnitFrame_UpdateName)
env.UnitHealthPercent = function() return percent end
db.unitFramesPartyTextMode = "both"; update(frame)
-- Roster reuse restyles the native font/name without invoking SetAlpha. The
-- already-active suppression flag must not prevent hiding it again afterward.
frame.name.alpha = 1
hooks.CompactUnitFrame_UpdateName(frame)
assert(frame.name.alpha == 0 and text.shown, "Roster name/color refresh exposes a nickname above the replacement health label")
frame.name.alpha = 1; update(frame, true)
assert(frame.name.alpha == 0, "Full style refresh fails to re-hide an already-active native name")
restore(frame, state); assert(frame.name.alpha == 0.65, "Re-enforcement overwrote native alpha restoration metadata")
print("PASS party health labels: native opaque value/percent formatting, no combat allocation, name/raid/Edit Mode/disable restoration, pooled scope and observation-only updates")
