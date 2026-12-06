local sourcePath = assert(arg[1], "Pass Modules/UnitFrames/UnitFrames.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find("unitFramesHidePlayerPartyFrame", 1, true), "Party-player visibility setting is not used")
assert(source:find("IsInRaid() or not IsInGroup()", 1, true), "Raid and solo states are not excluded")
assert(source:find('name:find("^CompactPartyFrameMember")', 1, true), "Visibility is not restricted to compact party members")
assert(source:find('unit == "player"', 1, true), "Visibility is not restricted to the player unit")
assert(source:find("frame:EnableMouse(false)", 1, true), "Invisible party frame remains mouse-interactive")
assert(source:find("HideNativeRegion(party.title)", 1, true), "Party title is not hidden by the reskin")
assert(source:find("HideNativeRegion(frame.readyCheckIcon, true)", 1, true),
	"Ready check ignores the hidden player frame's alpha")
assert(source:find("RestoreNativeRegion(frame.readyCheckIcon)", 1, true),
	"Ready check is not restored with the player party frame")
assert(not source:find("CompactUnitFrame_UpdateAuras%(", 1), "BetterUI drives native compact-frame aura updates")
assert(not source:find("LayoutCompactPartyMembers", 1, true), "BetterUI still competes with Blizzard party layout")
assert(not source:find('hooksecurefunc(party, "updateLayoutFunc"', 1, true),
	"BetterUI still reacts to native party relayouts by changing layout")
assert(not source:find("member:ClearAllPoints()", 1, true), "BetterUI clears protected party anchors")
assert(not source:find("CompactUnitFrame_SetUnit%(", 1), "BetterUI rebinds protected compact unit frames")
assert(not source:find("CompactPartyFrame:UpdateLayout%(", 1), "BetterUI drives protected party layout")
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function Region(name)
	local region = { alpha = 1, name = name, mouse = true }
	function region:SetAlpha(value) self.alpha = value end
	function region:GetAlpha() return self.alpha end
	function region:GetName() return self.name end
	function region:Show() end
	function region:SetShown() end
	function region:IsMouseEnabled() return self.mouse end
	function region:EnableMouse(value) self.mouse = value end
	return region
end
local raid = false
local feature = { _enabled = true }
local db = { unitFramesHidePlayerPartyFrame = true }
local env = setmetatable({
	Feature = feature, BetterUIDB = db,
	Scrub = function(value) return value end,
	IsInGroup = function() return true end,
	IsInRaid = function() return raid end,
	IsEditModeActive = function() return false end,
	hooksecurefunc = function(region, method, hook)
		local native = region[method]
		region[method] = function(self, ...) native(self, ...); hook(self, ...) end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring('local hiddenRegions, partyPlayerVisibilityStates = {}, {}\n'
	.. Section('local function HideNativeRegion(', 'local function RestoreNativeRegions(')
	.. Section('local function ShouldHidePartyPlayerFrame(', 'local function LayoutCompactBorder(')
	.. '\nreturn UpdatePartyPlayerFrameVisibility, RestorePartyPlayerFrameVisibility'))
setfenv(loader, env)
local update, restore = loader()
local frame = Region('CompactPartyFrameMember3'); frame.unit = 'player'
frame.readyCheckIcon = Region('ReadyCheck'); frame.readyCheckIcon.Icon = Region('ReadyCheckTexture')
frame.selectionHighlight = Region('SelectionHighlight')
local selection = frame.selectionHighlight
local icon = frame.readyCheckIcon.Icon
update(frame)
assert(frame.alpha == 0 and frame.readyCheckIcon.alpha == 0 and icon.alpha == 0,
	'Ready-check texture bypasses both hidden ancestors via ignoreParentAlpha')
frame.readyCheckIcon:Show(); icon:Show(); icon:SetAlpha(0.7)
assert(icon.alpha == 0, 'Native ready-check update revived the hidden texture')
selection:Show(); selection:SetShown(true); selection:SetAlpha(0.8)
assert(selection.alpha == 0, 'Selecting self revived the hidden party selection highlight')
frame.unit = 'party1'; update(frame)
assert(frame.alpha == 1 and frame.readyCheckIcon.alpha == 1 and icon.alpha == 0.7,
	'Slot reuse for a teammate did not restore native ready-check alpha')
assert(selection.alpha == 0.8, 'Teammate slot reuse left selection highlight suppressed')
frame.unit = 'player'; update(frame)
raid = true; update(frame)
assert(icon.alpha == 0.7 and frame.alpha == 1, 'Raid transition retained party-only suppression')
assert(selection.alpha == 0.8, 'Raid transition left selection highlight suppressed')
raid = false; update(frame); restore(frame)
assert(icon.alpha == 0.7 and frame.alpha == 1 and frame.mouse, 'Explicit restoration left the icon hidden')
assert(selection.alpha == 0.8, 'Explicit restoration left selection highlight suppressed')
db.unitFramesHidePlayerPartyFrame = false; update(frame)
icon:Show(); icon:SetAlpha(1)
assert(icon.alpha == 1, 'Disabled hide option still suppressed ready checks')
selection:Show(); selection:SetAlpha(1)
assert(selection.alpha == 1, 'Disabled hide option still suppressed selection highlights')
-- Root OVERLAY textures still sit below a higher-frame-level power child.
-- Only party member borders get a raised addon-owned drawing surface.
local function BorderObject(name, level)
	local object = { name = name, level = level, textures = {} }
	function object:GetName() return self.name end
	function object:GetFrameLevel() return self.level end
	function object:SetFrameLevel(value) self.level = value end
	function object:SetAllPoints(parent) self.anchor = parent end
	function object:CreateTexture()
		local texture = { parent = self }
		function texture:SetColorTexture() end
		self.textures[#self.textures + 1] = texture
		return texture
	end
	return object
end
local creations = 0
env.CreateFrame = function(_, _, parent)
	creations = creations + 1
	local layer = BorderObject(nil, parent.level + 1)
	layer.parent = parent
	return layer
end
local borderLoader = assert(loadstring(Section('local function EnsureCompactBorder(',
	'local function IsSupportedCompactFrame(') .. '\nreturn EnsureCompactBorder'))
setfenv(borderLoader, env)
local ensureBorder = borderLoader()
local member = BorderObject('CompactPartyFrameMember1', 1)
member.powerBar = BorderObject(nil, 5)
local borderState = {}
ensureBorder(member, borderState)
assert(borderState.borderLayer.level > member.powerBar.level, 'Mana can draw over the party border')
for _, edge in ipairs(borderState.edges) do assert(edge.parent == borderState.borderLayer) end
member.powerBar.level = 8
ensureBorder(member, borderState)
assert(creations == 1 and borderState.borderLayer.level > member.powerBar.level,
	'Restyling duplicated the border layer or failed to follow native layering')
for _, name in ipairs({ 'CompactRaidGroup1Member1', 'CompactArenaFrameMember1', 'CompactPartyFramePet1' }) do
	local sibling = BorderObject(name, 1)
	local siblingState = {}
	ensureBorder(sibling, siblingState)
	assert(siblingState.borderLayer == nil and siblingState.edges[1].parent == sibling,
		'Party fix changed a sibling frame border: ' .. name)
end
print("PASS party player visibility: ignoreParentAlpha texture suppression, native ready updates, slot reuse, raid/disable restoration, native layout ownership")
print('PASS party border: above native power, reused layer, native level changes, raid/arena/pet isolation')
