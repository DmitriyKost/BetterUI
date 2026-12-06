local f = assert(io.open((arg[1] or '.') .. '/Core/Settings.lua')); local source = f:read('*a'); f:close()
local function Part(first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local active, class, combat = 260, 'ROGUE', false
local function Object()
	local o = { shown = true, height = 0 }
	function o:CreateFontString() return Object() end
	function o:CreateTexture() return Object() end
	function o:SetHeight(value) self.height = value end
	function o:GetHeight() return self.height end
	function o:SetShown(value) self.shown = value end
	for _, method in ipairs({ 'SetPoint', 'SetWidth', 'SetText', 'SetJustifyH', 'SetAllPoints', 'SetColorTexture', 'ClearAllPoints', 'SetScript' }) do o[method] = function() end end
	return o
end
local ns = {}
local env = setmetatable({
	CreateFrame = Object, BetterUIDB = {}, GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return active end,
	UnitClassBase = function() return class end, InCombatLockdown = function() return combat end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring('local NS = ...\n' .. Part('local SECTION_HEADER_HEIGHT', 'local function BuildPanelUI(')
	.. '\nreturn function(panel, root)\n' .. Part('\tpanel._buiRefreshSectionLayout = function()', '\n\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "chat"')
	.. '\nreturn CreateCollapsibleSection\nend'))
setfenv(loader, env)
local panel, root = { _buiSections = {} }, Object()
local create = loader(ns)(panel, root)
local sections = {}
for _, key in ipairs({ 'bladeFlurry', 'envenom', 'assassinationCounter', 'rogue', 'brewmaster', 'monkCastBar' }) do
	sections[key] = create(panel, root, key, key)
end
local function Check(spec, visible)
	active = spec; panel._buiRefreshSectionLayout()
	for _, key in ipairs({ 'bladeFlurry', 'envenom', 'assassinationCounter', 'brewmaster' }) do
		assert(sections[key].shown == (visible[key] == true), 'Wrong section visibility for spec ' .. spec .. ': ' .. key)
	end
	assert(sections.rogue.shown and sections.monkCastBar.shown, 'Spec-neutral section was filtered')
end
Check(260, { bladeFlurry = true })
Check(259, { envenom = true, assassinationCounter = true })
Check(261, {})
class = 'MONK'; Check(268, { brewmaster = true }); Check(269, {}); Check(270, {})
for _, entry in ipairs({ { 'MONK', 269, 270 }, { 'MAGE', 62, 63 }, { 'SHAMAN', 263, 262 } }) do
	class = entry[1]
	local segment = create(panel, root, 'segmentedResources', 'Resources')
	active = entry[2]; panel._buiRefreshSectionLayout(); assert(segment.shown)
	active = entry[3]; panel._buiRefreshSectionLayout(); assert(not segment.shown)
end
assert(next(env.BetterUIDB) == nil, 'Spec visibility changed saved enable/collapse choices')
print('PASS spec settings: Rogue sections switch without reload, Brew/WW/Arcane/Enhancement relevance, shared sections retained and saved settings untouched')
