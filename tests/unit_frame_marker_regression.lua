local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local cleanup = assert(source:find('local function RestoreNativeRegions()', 1, true))
local cleanupEnd = assert(source:find('local function SetBetterUIFont', cleanup, true))
local marker = assert(source:find('local function HideRaidMarker(region)', 1, true))
local markerEnd = assert(source:find('local function StyleLegacyFrame', marker, true))
local combat = false
local visibleParent, hiddenParent = { shown = true }, { shown = false }
local feature = {}
local env = setmetatable({
	hiddenRegions = {}, reparentedRegions = {}, hiddenParent = hiddenParent,
	Feature = feature, InCombatLockdown = function() return combat end,
}, { __index = _G })
local loader = assert(loadstring(source:sub(cleanup, cleanupEnd - 1) .. '\n' .. source:sub(marker, markerEnd - 1)
	.. '\nreturn HideRaidMarker, RestoreNativeRegions'))
setfenv(loader, env); local hide, restore = loader()
local function Marker()
	local object = { parent = visibleParent, shown = true, alpha = .7, atlas = 'star', writes = 0 }
	function object:IsForbidden() return self.forbidden end
	function object:GetParent() return self.parent end
	function object:SetParent(parent) assert(not combat); self.writes = self.writes + 1; self.parent = parent end
	function object:IsVisible() return self.shown and self.parent.shown end
	function object:Show() self.shown = true end
	function object:Hide() self.shown = false end
	function object:GetPoint() error('Marker anchor should not be inspected or relocated') end
	return object
end
for _, unit in ipairs({ 'target', 'focus', 'boss1' }) do
	local icon = Marker()
	hide(icon); assert(not icon:IsVisible() and icon.parent == hiddenParent and icon.alpha == .7)
	icon:Show(); icon.atlas = 'skull'
	assert(not icon:IsVisible(), unit .. ' marker reappeared after a native raid-target update')
	hide(icon); restore()
	assert(icon.parent == visibleParent and icon:IsVisible() and icon.atlas == 'skull' and icon.alpha == .7)
	hide(icon); icon:Hide(); restore(); assert(not icon:IsVisible(), 'Cleanup resurrected a natively hidden marker')
end
local icon = Marker(); combat = true; hide(icon)
assert(icon.parent == visibleParent and feature._pendingApply and icon.writes == 0)
combat = false; hide(icon); restore(); assert(icon.parent == visibleParent)
local forbidden = Marker(); forbidden.forbidden = true; hide(forbidden); assert(forbidden.writes == 0)
hide(nil); restore()
print('PASS unit markers: Target/Focus/Boss hide, native update persistence, unchanged marker state/anchors, combat deferral and parent restoration')
