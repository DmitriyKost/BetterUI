-- lua tests/personal_resource_bars_regression.lua
local root = (arg[1] or '.') .. '/'
local pending, hooks, events = {}, {}, {}
local combat, stagger, requirements = false, false, nil
local activeClass, activeSpec = 'MONK', 269
local function Object()
	local obj = { alpha = 1, shown = true }
	function obj:SetAlpha(alpha)
		self.alpha = alpha
		if hooks[self] and hooks[self].SetAlpha then hooks[self].SetAlpha(self, alpha) end
	end
	function obj:GetAlpha() return self.alpha end
	function obj:Show() self.shown = true end
	function obj:Hide() self.shown = false end
	function obj:SetAllPoints() end
	function obj:SetColorTexture() end
	function obj:SetPoint() end
	function obj:ClearAllPoints() end
	function obj:SetHeight() end
	function obj:SetWidth() end
	function obj:GetEffectiveScale() return 1 end
	function obj:CreateTexture() return Object() end
	return obj
end
local function Texture(atlas)
	local texture = Object()
	texture.atlas = atlas
	texture.vertex = { 0.1, 0.7, 0.2, 1 }
	function texture:GetAtlas() return self.atlas end
	function texture:GetTexture() return self.asset end
	function texture:SetAtlas(value) self.atlas, self.asset = value, nil end
	function texture:SetTexture(value) self.asset, self.atlas = value, nil end
	function texture:GetTexCoord() return 0, 1, 0, 1 end
	function texture:SetTexCoord() end
	function texture:GetVertexColor() return unpack(self.vertex) end
	function texture:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a or 1 } end
	return texture
end
local function Text()
	local text = Object()
	text.points = { { 'CENTER', 'native', 'CENTER', 0, 0 } }
	function text:GetNumPoints() return #self.points end
	function text:GetPoint(index) return unpack(self.points[index], 1, 5) end
	function text:ClearAllPoints() self.points = {} end
	function text:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function text:GetFont() return 'font', 10, '' end
	function text:GetFontObject() return nil end
	function text:GetTextColor() return 1, 1, 1, 1 end
	function text:GetShadowOffset() return 1, -1 end
	function text:GetJustifyH() return 'CENTER' end
	function text:GetJustifyV() return 'MIDDLE' end
	function text:SetFont() end
	function text:SetFontObject() end
	function text:SetAlphaFromBoolean(shown, yes, no) self:SetAlpha(shown and (yes or 1) or (no or 0)) end
	function text:SetTextHeight(value) self.size = value end
	function text:SetJustifyH(value) self.alignment = value end
	function text:SetJustifyV() end
	function text:SetShadowOffset() end
	function text:SetTextColor()
		self.alpha = 1
		if hooks[self] and hooks[self].SetTextColor then hooks[self].SetTextColor(self) end
	end
	function text:SetVertexColor()
		self.alpha = 1
		if hooks[self] and hooks[self].SetVertexColor then hooks[self].SetVertexColor(self) end
	end
	return text
end
local function Bar()
	local bar = Object()
	bar.fill = Texture('UI-HUD-CoolDownManager-Bar')
	bar.background = Texture('UI-HUD-CoolDownManager-Bar-BG')
	bar.TextString, bar.LeftText, bar.RightText = Text(), Text(), Text()
	bar.FullPowerFrame = Object()
	function bar:GetStatusBarTexture() return self.fill end
	function bar:GetRegions() return self.fill, self.background end
	function bar:SetValue() error('Skin attempted to drive native values') end
	function bar:SetMinMaxValues() error('Skin attempted to drive native ranges') end
	function bar:SetStatusBarColor() error('Skin attempted to change native colors') end
	function bar:SetStatusBarTexture() error('Skin attempted to change native frame state') end
	return bar
end
local health, power, alt = Bar(), Bar(), Bar()
local prd = { HealthBarsContainer = { healthBar = health }, PowerBar = power, AlternatePowerBar = alt, powerType = 3 }
alt.powerName = 'MANA'
local function Drain()
	local count = 0
	while #pending > 0 do
		count = count + 1; assert(count < 20, 'Unbounded deferred restyling')
		table.remove(pending, 1)()
	end
end
local db = {
	personalResourceHealth = true, personalResourcePower = true, personalResourceAltPower = true,
	personalResourceHealthShowValue = true, personalResourceHealthShowPercent = false,
	personalResourcePowerShowValue = true, personalResourcePowerShowPercent = false,
}
local env = setmetatable({
	_G = false, BetterUIDB = db, PersonalResourceDisplayFrame = prd,
	InCombatLockdown = function() return combat end,
	UnitClassBase = function() return activeClass end,
	GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return activeSpec end,
	Enum = { PowerType = { LunarPower = 8 } },
	C_ClassColor = { GetClassColor = function() return { GetRGB = function() return 1, 0.9, 0.1 end } end },
	PixelUtil = { GetPixelToUIUnitFactor = function() return 1 end },
	issecretvalue = function(value) return type(value) == 'table' end,
	CreateFrame = function()
		local obj = Object()
		function obj:RegisterEvent() end
		function obj:RegisterUnitEvent() end
		function obj:SetScript(_, callback) events.callback = callback end
		return obj
	end,
	hooksecurefunc = function(object, method, callback)
		hooks[object] = hooks[object] or {}; hooks[object][method] = callback
	end,
	C_Timer = {
		After = function(_, callback) pending[#pending + 1] = callback end,
		NewTicker = function() error('Unnecessary attachment retry') end,
	},
	EventRegistry = { RegisterCallback = function() end },
}, { __index = _G })
env._G = env
local ns = {
	Features = { StaggerBar = { IsEnabled = function() return stagger end } },
	EnsurePersonalResourceDisplay = function(required) requirements = required; return true end,
	OnSettingChanged = function(callback) events.settings = callback end,
}
local loader = assert(loadfile(root .. 'Modules/Resources/PersonalResourceBars.lua'))
setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.PersonalResourceBars
feature:Disable()
assert(health.background.alpha == 1 and not next(hooks), 'Disabled startup mutated native bars')
health.shown, power.shown = false, false
feature:Enable()
assert(requirements == nil, 'Reload-style activation forced health/power visibility back on')
assert(not health.shown and not power.shown, 'Skin showed native bars hidden in Edit Mode')
assert(health.fill.vertex[1] == 1 and health.fill.vertex[2] == 0.9, 'Health fill is not class-colored')
assert(power.fill.vertex[1] == 0.1 and power.fill.vertex[2] == 0.7, 'Power fill inherited health class color')
assert(health.TextString.alpha == 0 and health.RightText.alpha == 1 and health.LeftText.alpha == 0,
	'Health value-only text mode was not applied')
assert(power.TextString.alpha == 0 and power.RightText.alpha == 1 and power.LeftText.alpha == 0,
	'Resource value-only text mode was not applied')
power.TextString:SetAlpha(1); power.LeftText:SetAlpha(1)
assert(power.TextString.alpha == 0 and power.LeftText.alpha == 0, 'Native party refresh exposed hidden PRD text')
hooks[power.TextString].Show(); hooks[power.LeftText].SetAlphaFromBoolean()
assert(power.TextString.alpha == 0 and power.LeftText.alpha == 0, 'Alternate visibility path bypassed PRD policy')
power.TextString:SetTextColor(1, 1, 1, 1); power.LeftText:SetVertexColor(1, 1, 1, 1)
assert(power.TextString.alpha == 0 and power.LeftText.alpha == 0, 'Font/color refresh exposed fallback/disabled percentage')
combat = true; power.FullPowerFrame:SetAlpha(1)
assert(power.FullPowerFrame.alpha == 0, 'Native full-resource animation reappeared in combat')
combat = false
db.personalResourceHealthFontSize, db.personalResourcePowerFontSize = 9, 18
for _, alignment in ipairs({ 'LEFT', 'CENTER', 'RIGHT' }) do
	db.personalResourceHealthTextAlignment, db.personalResourcePowerTextAlignment = alignment, alignment
	events.settings(); Drain()
	assert(health.RightText.size == 9 and power.RightText.size == 18 and alt.RightText.size == 18,
		'Health and power font sizes are not independent or alternate power was omitted')
	assert(health.RightText.alignment == alignment and power.RightText.alignment == alignment)
	assert(power.RightText.points[1][4] == 4 and power.RightText.points[2][4] == -4)
end
db.personalResourcePowerShowPercent = true
events.settings(); Drain()
assert(power.LeftText.points[2][3] == 'BOTTOM' and power.RightText.points[1][3] == 'TOP',
	'Simultaneous percentage and value share the same text region')
db.personalResourcePowerShowValue, db.personalResourcePowerShowPercent = false, true
events.settings(); Drain()
assert(power.TextString.alpha == 0 and power.RightText.alpha == 0 and power.LeftText.alpha == 1,
	'Resource percentage-only text mode was not applied')
db.personalResourcePowerShowValue, db.personalResourcePowerShowPercent = true, false
-- Native health tint changes are observed, class tint is reasserted, and the
-- latest native tint is restored on disable. No StatusBar color setter is called.
health.fill:SetVertexColor(0.2, 0.4, 0.6, 1)
hooks[health].SetStatusBarColor()
assert(health.fill.vertex[1] == 1 and health.fill.vertex[2] == 0.9)
for _, bar in ipairs({ health, power, alt }) do
	local expected = bar == alt and 'Interface\\Buttons\\WHITE8X8' or 'Interface\\AddOns\\BetterUI\\Smooth.tga'
	assert(bar.fill.asset == expected and bar.background.alpha == 0)
end
-- Deselecting power must restore only that bar.
db.personalResourcePower = false
events.settings(); Drain()
assert(power.fill.atlas == 'UI-HUD-CoolDownManager-Bar' and power.background.alpha == 1)
assert(#power.RightText.points == 1 and power.RightText.points[1][2] == 'native'
	and power.RightText.alignment == 'CENTER' and power.RightText.size == 10,
	'Disabling power styling did not restore native text position/size/alignment')
assert(health.background.alpha == 0)
-- Stagger owns the Monk alternate bar when enabled.
stagger = true
events.settings(); Drain()
assert(alt.fill.atlas == 'UI-HUD-CoolDownManager-Bar' and alt.background.alpha == 1)
-- Native artwork updates must retain a safely restorable current asset.
health.fill:SetAtlas('NewNativeArt')
hooks[health].SetStatusBarTexture()
assert(health.fill.asset == 'Interface\\AddOns\\BetterUI\\Smooth.tga')
combat = true
feature:Disable()
assert(health.background.alpha == 0, 'Native restoration ran in combat')
combat = false
events.callback(events, 'PLAYER_REGEN_ENABLED')
assert(health.fill.atlas == 'NewNativeArt' and health.background.alpha == 1)
assert(health.fill.vertex[1] == 0.2 and health.fill.vertex[2] == 0.4
	and health.fill.vertex[3] == 0.6, 'Disable did not restore the latest native health tint')
-- A secret native asset is never sent back into a texture setter.
feature:Enable()
health.fill.atlas, health.fill.asset = {}, nil
hooks[health].SetStatusBarTexture()
assert(type(health.fill.atlas) == 'table', 'Skin replaced an unrestorable secret asset')
feature:Disable()
assert(type(health.fill.atlas) == 'table', 'Restoration round-tripped a secret asset')
assert(power.TextString.alpha == 1 and power.LeftText.alpha == 1 and power.RightText.alpha == 1,
	'Disable did not restore native text alpha')

-- Only explicit user requests enable required Blizzard components. Routine
-- reapplication after another Edit Mode change must never repeat the request.
feature:Enable()
feature:RequestBlizzardComponents('personalResourceHealth')
assert(requirements.health and not requirements.power and not requirements.altPower,
	'Checking Health requested unrelated components')
requirements = nil
feature:Enable()
events.callback(events, 'EDIT_MODE_LAYOUTS_UPDATED'); Drain()
assert(requirements == nil, 'A later layout update repeated the one-shot visibility request')
combat = true
db.personalResourcePower = true
feature:RequestBlizzardComponents('personalResourcePower')
assert(requirements == nil, 'Explicit visibility request ran during combat')
combat = false
events.callback(events, 'PLAYER_REGEN_ENABLED')
assert(requirements.power and not requirements.health, 'Combat-exit request did not target only Power')
requirements = nil
combat = true
feature:RequestBlizzardComponents('personalResourcePower')
db.personalResourcePower = false -- Deselected before combat ends.
combat = false
events.callback(events, 'PLAYER_REGEN_ENABLED')
assert(requirements == nil, 'Stale pending request revealed a deselected component')
feature:Disable()

-- Druid PRD now follows all current primary resources instead of suppressing
-- Cat/Bear/restoration. Balance's separate Mana source remains suppressed here.
activeClass, activeSpec, stagger = 'DRUID', 102, false
prd.powerType, power.alpha, alt.alpha = 8, 1, 1
db.personalResourcePower, db.personalResourceAltPower = true, true
feature:Enable()
assert(power.alpha == 1 and alt.alpha == 0, 'Balance PRD did not isolate Astral Power from alternate Mana')
prd.powerType = 3
events.callback(events, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Cat Energy is still suppressed by the former Balance-only rule')
prd.powerType = 1
events.callback(events, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Bear Rage remains suppressed')
prd.powerType = 0
events.callback(events, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Current Druid primary resource remains suppressed')
power:SetAlpha(1)
alt:SetAlpha(1)
assert(power.alpha == 1 and alt.alpha == 0, 'Native alpha update changed primary/secondary routing')
prd.powerType = 8
events.callback(events, 'UPDATE_SHAPESHIFT_FORM'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Returning to Balance form did not restore Astral-only PRD')
for _, nonBalance in ipairs({
	{ 103, 3, 'Feral Energy' },
	{ 104, 1, 'Guardian Rage' },
	{ 105, 0, 'Restoration Mana' },
}) do
	activeSpec, prd.powerType = nonBalance[1], nonBalance[2]
	events.callback(events, 'PLAYER_SPECIALIZATION_CHANGED'); Drain()
	assert(power.alpha == 1 and alt.alpha == 0, nonBalance[3] .. ' was suppressed in PRD')
end
activeSpec, prd.powerType = 102, 8
events.callback(events, 'PLAYER_SPECIALIZATION_CHANGED'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Returning to Balance did not restore Astral-only PRD')
combat = true
prd.powerType = 3
events.callback(events, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Combat Cat Form did not retain the current primary resource')
prd.powerType = 8
events.callback(events, 'UPDATE_SHAPESHIFT_FORM'); Drain()
assert(power.alpha == 1 and alt.alpha == 0, 'Combat return to Balance form did not restore Astral-only PRD')
combat = false
events.callback(events, 'PLAYER_REGEN_ENABLED'); Drain()
prd.powerType = 3
events.callback(events, 'UNIT_DISPLAYPOWER', 'player'); Drain()
feature:Disable()
assert(power.alpha == 1 and alt.alpha == 1, 'Disabling in Cat Form did not restore native bar alpha')

-- Different continuous resources all retain their native bar identities,
-- resource data and shown states. A missing secondary bar is never invented.
health.fill:SetAtlas('UI-HUD-CoolDownManager-Bar')
for _, spec in ipairs({
	{ 'SHAMAN', 'MAELSTROM', nil },
	{ 'PRIEST', 'INSANITY', 'MANA' },
	{ 'DRUID', 'LUNAR_POWER', 'MANA' },
	{ 'EVOKER', 'MANA', 'EBON_MIGHT' },
	{ 'DEMONHUNTER', 'FURY', 'SOUL_FRAGMENTS' },
	{ 'MONK', 'ENERGY', 'STAGGER' },
}) do
	activeClass = spec[1]
	stagger = activeClass == 'MONK'
	power.powerName, alt.powerName = spec[2], spec[3]
	alt.shown = spec[3] ~= nil
	local nativePower, nativeAlt = prd.PowerBar, prd.AlternatePowerBar
	db.personalResourcePower = true
	feature:Enable()
	assert(prd.PowerBar == nativePower and prd.AlternatePowerBar == nativeAlt,
		'Continuous styling replaced Blizzard resource frames')
	assert(power.powerName == spec[2] and alt.powerName == spec[3], 'Native resource metadata was changed')
	assert(power.fill.asset == 'Interface\\AddOns\\BetterUI\\Smooth.tga', 'Primary resource was not styled: ' .. spec[2])
	combat = true; power.FullPowerFrame:SetAlpha(1)
	assert(power.FullPowerFrame.alpha == 0, 'Full-resource alert survived styling for ' .. spec[2])
	combat = false
	assert(alt.shown == (spec[3] ~= nil), 'Styling changed native secondary visibility')
	if not stagger then
		assert(alt.fill.asset == 'Interface\\Buttons\\WHITE8X8', 'Secondary resource was not styled')
	else
		assert(alt.fill.atlas == 'UI-HUD-CoolDownManager-Bar', 'Enhanced Stagger ownership was overridden')
	end
	-- Native spec changes queue one cosmetic pass and never read power values.
	events.callback(events, 'PLAYER_SPECIALIZATION_CHANGED')
	events.callback(events, 'PLAYER_SPECIALIZATION_CHANGED')
	assert(#pending == 1, 'Spec-change styling was not coalesced')
	Drain()
	feature:Disable()
	assert(power.FullPowerFrame.alpha == 1, 'Native full-resource presentation did not restore after disable')
	assert(power.fill.atlas == 'UI-HUD-CoolDownManager-Bar')
	assert(alt.shown == (spec[3] ~= nil), 'Disable changed native secondary visibility')
end
print('PASS native PRD styling: no native StatusBar value/color writes, selective restoration, Stagger ownership, combat deferral, secret asset safety')
print('PASS continuous resource matrix: Maelstrom, Insanity/Mana, Astral Power/Mana, Ebon Might, Soul Fragments, Stagger; native identities/visibility and coalesced spec changes')
print('PASS visibility persistence: routine enable/layout changes keep hidden bars hidden; explicit requests are one-shot, combat-deferred, and cancel when deselected')
print('PASS class-colored health: texture-only tint, latest native color restoration, no power/sibling recoloring')
