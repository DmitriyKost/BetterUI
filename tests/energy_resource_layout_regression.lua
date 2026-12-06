local root = (arg[1] or '.') .. '/'
local function Read(name) local f = assert(io.open(root .. name)); local s = f:read('*a'); f:close(); return s end
local function Section(source, first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local class, power, combat, secret = 'ROGUE', 3, false, {}
local callbacks, objects, events = {}, {}, {}
local function Frame(parent)
	local o = { parent = parent, shown = true, alpha = 1, points = {}, level = 1, protected = false }
	objects[#objects + 1] = o
	function o:GetParent() return self.parent end
	function o:IsForbidden() return false end
	function o:IsProtected() return self.protected end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:IsShown() return self.shown end
	function o:GetEffectiveAlpha() return self.alpha end
	function o:GetAlpha() return self.alpha end
	function o:GetHeight() return self.height or 15 end
	function o:GetWidth() return self.width or 200 end
	function o:GetPoint(index) return unpack(self.points[index] or {}) end
	function o:SetMinMaxValues(a, b) self.minimum, self.maximum = a, b end
	function o:GetMinMaxValues() return self.minimum or 0, self.maximum or 200 end
	function o:SetValue(value) self.value = value end
	function o:GetValue() return self.value or 100 end
	function o:SetStatusBarColor(...) self.color = { ... } end
	function o:GetStatusBarColor() return 1, .8, 0 end
	function o:SetStatusBarTexture(asset) self.asset = asset end
	function o:EnableMouse() end
	function o:CreateTexture() return Frame(self) end
	function o:CreateFontString() return Frame(self) end
	function o:SetText(value) self.text = value end
	function o:GetText() return self.text end
	function o:SetFormattedText() end
	function o:SetTextHeight(value) self.textHeight = value end
	function o:SetFontObject() end
	function o:SetIgnoreParentAlpha(value) self.ignoreParentAlpha = value end
	function o:SetShadowOffset() end
	function o:SetTextColor() end
	function o:SetJustifyH(value) self.alignment = value end
	function o:SetJustifyV() end
	function o:SetAllPoints(target) self.anchor = target end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetHeight(value) self.height = value end
	function o:SetWidth(value) self.width = value end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(value) self.shown = value end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetAlphaFromBoolean(value, yes, no) self.alpha = value and (yes or 1) or (no or 0) end
	function o:SetSize(w, h) assert(not (combat and self.protected)); self.width, self.height = w, h end
	function o:ClearAllPoints() assert(not (combat and self.protected)); self.points = {} end
	function o:SetPoint(...) assert(not (combat and self.protected)); self.points[#self.points + 1] = { ... } end
	function o:RegisterEvent(key) events[key] = true end
	function o:RegisterUnitEvent(key, unit) assert(unit == 'player'); events[key] = true end
	function o:UnregisterAllEvents() events = {} end
	function o:SetScript(_, fn) self.callback = fn end
	return o
end
local prd = Frame(); prd.powerType = 3; prd.PowerBar = Frame(prd)
local ns = { Features = {}, DB = { enablePersonalResourceBars = true, personalResourcePower = true, personalResourceEnergyBelowSegments = true } }
prd.PowerBar.TextString, prd.PowerBar.LeftText, prd.PowerBar.RightText = Frame(prd.PowerBar), Frame(prd.PowerBar), Frame(prd.PowerBar)
prd.PowerBar.TextString:SetText('100%') -- Full-power login can leave this fallback shown.
prd.PowerBar.LeftText:SetText('100%'); prd.PowerBar.RightText:SetText('200')
ns.DB.personalResourcePowerShowPercent = false
local env = setmetatable({
	PersonalResourceDisplayFrame = prd,
	UnitClassBase = function() return class end, UnitPowerType = function() return power end,
	InCombatLockdown = function() return combat end, issecretvalue = function(v) return v == secret end,
	CreateFrame = function(_, _, parent) return Frame(parent) end,
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end, NewTicker = function() error('Energy layout must not poll') end },
	hooksecurefunc = function(object, method, fn)
		local old = object[method]; object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
env.NS = ns
local labels = assert(loadstring(Section(Read('Modules/Resources/PersonalResourceBars.lua'), 'local labelFonts = {}', 'local function SnapshotTexture')))
setfenv(labels, env); labels()
local load = assert(loadfile(root .. 'Modules/Resources/EnergyResourceLayout.lua')); setfenv(load, env); load('BetterUI', ns)
local energy, driver = ns.Features.EnergyResourceLayout, objects[#objects]
local refreshes = 0
ns.RefreshPlayerEnergyLayout = function() refreshes = refreshes + 1 end
local function Drain()
	for _ = 1, 8 do
		if #callbacks == 0 then return end
		local jobs = callbacks; callbacks = {}; for _, fn in ipairs(jobs) do fn() end
	end
	error('Energy presentation queued itself indefinitely')
end
energy:Disable(); assert(not next(events) and not ns.IsPRDEnergyVisible())
prd.shown = false
energy:Enable(); Drain()
assert(energy.energyBar and energy.energyBar.alpha == 0 and not ns.IsPRDPrimaryVisible(),
	'Cold startup with a combat-only PRD failed to prepare the owned primary row')
local coldObjects = #objects
combat = true; prd:Show(); Drain()
assert(ns.IsPRDEnergyVisible() and energy.energyBar.alpha == 1 and #objects == coldObjects,
	'First combat could not reveal the prebuilt row without allocation')
combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain()
local energyBar = energy.energyBar
assert(energyBar.TextString.parent.alpha == 0 and energyBar.LeftText.parent.alpha == 0 and energyBar.RightText.parent.alpha == 1,
	'Energy mirror exposed the natively hidden percentage or ignored settings')
for _, alignment in ipairs({ 'LEFT', 'CENTER', 'RIGHT' }) do
	ns.DB.personalResourcePowerTextAlignment = alignment
	energy:RefreshText()
	assert(energyBar.RightText.alignment == alignment, 'Energy alignment requires a reload')
end
prd.PowerBar.TextString:Show(); assert(energyBar.TextString.parent.alpha == 0, 'Fallback percentage was mistaken for numeric output')
prd.PowerBar.TextString:Hide(); assert(energyBar.TextString.parent.alpha == 0, 'Native text Hide did not reach the Energy mirror')
prd.PowerBar.LeftText:SetAlpha(1); assert(energyBar.LeftText.parent.alpha == 0, 'Alpha refresh exposed disabled percentage')
for _, text in ipairs({ prd.PowerBar.TextString, prd.PowerBar.LeftText }) do
	text:SetShown(true); text:SetAlphaFromBoolean(true); text:SetText('100%')
end
assert(energyBar.TextString.parent.alpha == 0 and energyBar.LeftText.parent.alpha == 0,
	'Party/native refresh exposed disabled text through alternate visibility setters')
for _, value in ipairs({ 'ROGUE', 'MONK', 'DRUID' }) do class = value; assert(ns.IsPRDEnergyVisible()) end
class = 'PALADIN'; assert(ns.IsPRDEnergyVisible()); class = 'ROGUE'
for _, value in ipairs({ 0, 1, 8, secret }) do power = value; assert(not ns.IsPRDEnergyVisible()) end
power = 3; prd.powerType = 0; assert(not ns.IsPRDEnergyVisible()); prd.powerType = 3
prd.PowerBar:SetAlpha(0); Drain(); assert(not ns.IsPRDEnergyVisible())
prd.PowerBar:SetAlpha(1); Drain(); assert(ns.IsPRDEnergyVisible())
prd:SetAlpha(0); Drain(); assert(not ns.IsPRDPrimaryVisible() and energyBar.alpha == 0)
prd:SetAlpha(1); Drain(); assert(ns.IsPRDPrimaryVisible() and energyBar.alpha == 1)
prd.PowerBar:SetAlphaFromBoolean(false, 1, 0); Drain(); assert(not ns.IsPRDPrimaryVisible())
prd.PowerBar:SetAlphaFromBoolean(true, 1, 0); Drain(); assert(ns.IsPRDPrimaryVisible())
assert(prd.PowerBar.alpha == 0 and energy.energyBar.alpha == 1, 'Native capped-power artwork is still visible')
assert(#prd.points == 0 and #prd.PowerBar.points == 0, 'Energy mirror changed native PRD anchors')
local before = refreshes
for _ = 1, 20 do prd.PowerBar:SetShown(false) end
assert(#callbacks == 1); Drain(); assert(refreshes == before + 1 and not ns.IsPRDEnergyVisible())
prd.PowerBar:SetShown(true); Drain(); assert(ns.IsPRDEnergyVisible())

-- Execute the actual segmented layout: geometry changes only on our display,
-- never on native PRD Energy/Health frames.
local resources = Read('Modules/Resources/ClassResourceBars.lua')
local ownDriver = {}
env.NS, env.driver = ns, ownDriver
env.GetAppearance = function() return 206, 14, 2 end
local chunk = assert(loadstring(Section(resources, 'local function LayoutSegments(resource, maxPoints)', 'local function ReadPower(resource)') .. '\nreturn LayoutSegments'))
setfenv(chunk, env); local layout = chunk()
local resource = { featureName = 'ComboPointBar', maxSegments = 7, state = { display = Frame(prd), segments = {} } }
for i = 1, 7 do resource.state.segments[i] = Frame(resource.state.display) end
ns.RefreshSegmentedResourceLayout = function() layout(resource, 7) end
ns.GetSegmentedResourceDisplay = function() return resource.state.display end
layout(resource, 7); Drain()
local display = resource.state.display
assert(display.points[1][3] == 'BOTTOM' and display.points[1][5] == 0 and display.width == 206,
	'Enabling Energy displaced combo points upward')
assert(energy.energyBar.points[1][2] == display and energy.energyBar.points[1][1] == 'TOP'
	and energy.energyBar.points[1][5] == -4, 'Energy is not directly beneath the stable point row')
combat = true; prd:Hide(); Drain(); assert(display.points[1][3] == 'BOTTOM' and not ns.IsPRDEnergyVisible())
display.protected = true; prd:Show(); Drain(); assert(display.points[1][3] == 'BOTTOM')
combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain(); assert(display.points[1][3] == 'BOTTOM')
resource.featureName = 'ChiBar'; class = 'MONK'; prd:Hide(); Drain(); prd:Show(); Drain(); assert(display.points[1][3] == 'BOTTOM')
class = 'DRUID'; power = 1; driver.callback(driver, 'UPDATE_SHAPESHIFT_FORM'); Drain(); assert(display.points[1][3] == 'BOTTOM')
power = 3; driver.callback(driver, 'UNIT_DISPLAYPOWER', 'player'); Drain(); assert(display.points[1][3] == 'BOTTOM')
prd.PowerBar:SetValue(secret)
assert(energy.energyBar.value == secret, 'Mirror did not forward restricted native Energy')
local continuous = Read('Modules/Resources/PersonalResourceBars.lua')
env.Public = function(value) if value ~= secret then return value end end
env.GetSpecialization, env.GetSpecializationInfo = function() return 1 end, function() return 103 end
env.Enum = { PowerType = { LunarPower = 8 } }
prd.AlternatePowerBar = Frame(prd)
local suppression = assert(loadstring(Section(continuous, 'local function GetDruidResourceState(prd)', 'UpdateBalanceFormSuppression = function()') .. '\nreturn ShouldSuppressDruidPower'))
setfenv(suppression, env); suppression = suppression()
assert(not suppression(prd), 'Opted-in Cat Energy remains alpha-suppressed by the old Balance-only policy')
ns.DB.personalResourceEnergyBelowSegments = false; assert(not suppression(prd), 'Druid primary styling is still forcibly hidden')
ns.DB.personalResourceEnergyBelowSegments = true; power, prd.powerType = 1, 1
assert(not suppression(prd), 'Bear Rage remains suppressed')
power, prd.powerType = 3, 3
energy:Disable(); Drain(); assert(not ns.IsPRDEnergyVisible() and display.points[1][3] == 'BOTTOM' and not next(events))

-- Real player routing branch: the owned health fill expands; the power bar
-- stays a sibling with unchanged height and the mirror visibility hooks use
-- the same suppression state during native updates.
local unit = Read('Modules/UnitFrames/UnitFrames.lua')
local player, holder, health, sourcePower, targetPower = Frame(), Frame(), Frame(), Frame(), Frame()
local holderParent = holder.parent
env.PlayerFrame = player
env.Feature = { _enabled = true }
env.hiddenPowerTargets, env.selectedPowerSources = {}, {}
env.Scrub = function(v) if v ~= secret then return v end end
env.IsElementalPlayer, env.IsBalancePlayer = function() return false end, function() return false end
env.RestoreElementalManaRegions = function() end
env.ApplyPowerColor, env.SyncStatusBar = function() end, function() end
env.LayoutPlayerHealthText = function(state) state.centered = state.energyRowHidden end
env.ApplyTextVisibility = function(mirror) mirror.hidden = env.hiddenPowerTargets[mirror.powerTarget] == true end
local playerState = { root = player, holder = holder, healthBar = health, powerBar = targetPower,
	sourcePowerBar = sourcePower, edges = { Frame(), Frame(), Frame(), Frame(), Frame() }, mirrors = {} }
playerState.mirrors[1] = { powerTarget = targetPower }
targetPower.height = 13
local route = assert(loadstring(Section(unit, 'UpdateElementalPlayerPower = function(state)', 'function NS.RefreshPlayerEnergyLayout()') .. '\nreturn UpdateElementalPlayerPower'))
setfenv(route, env); route = route()
class, power, prd.powerType = 'ROGUE', 3, 3; energy:Enable(); Drain()
route(playerState)
assert(targetPower.alpha == 0 and playerState.edges[5].alpha == 0 and playerState.mirrors[1].hidden and playerState.centered)
assert(health.points[2][2] == holder and targetPower.height == 13 and holder.parent == holderParent, 'Energy suppression damaged health/power geometry')
env.powerMirrors = {}
function sourcePower:SetMinMaxValues() end
function sourcePower:SetValue(value) self.value = value end
function sourcePower:SetStatusBarColor() end
function sourcePower:GetStatusBarColor() return 1, .8, 0 end
function targetPower:SetStatusBarColor() end
function targetPower:SetValue(value) self.value = value end
function targetPower:SetMinMaxValues() end
local hooks = assert(loadstring(Section(unit, 'local function SyncStatusBar(source, target)', 'local function AddFlatBackground(bar)') .. '\nreturn InstallStatusBarHooks'))
setfenv(hooks, env); hooks()(sourcePower, targetPower, 'power')
sourcePower:Show(); assert(targetPower.alpha == 0, 'Native Show exposed the hidden player Energy row')
sourcePower:SetShown(true); assert(targetPower.alpha == 0, 'Native SetShown exposed the hidden player Energy row')
sourcePower:SetValue(secret); assert(targetPower.value == secret, 'Power mirror inspected rather than forwarded restricted native values')
prd:Hide(); Drain(); route(playerState)
assert(targetPower.alpha == 1 and playerState.edges[5].alpha == 1 and not playerState.mirrors[1].hidden and not playerState.centered)
assert(health.points[2][2] == targetPower and health.points[2][3] == 'TOPRIGHT')
-- All Monk specs share bounded slots: no primary power row below the PRD
-- bottom into CDM, and Stagger/Chi must occupy identical upper geometry.
local sharedHost = Frame(prd); sharedHost:SetSize(206, 33)
local shared = { host = sharedHost, width = 206, resourceHeight = 14, powerHeight = 15 }
ns.GetMonkResourceLayout = function() return class == 'MONK' and shared end
class, resource.featureName, power, prd.powerType = 'MONK', 'ChiBar', 3, 3
prd:Show(); Drain()
assert(display.points[1][1] == 'TOP' and display.points[1][2] == sharedHost)
assert(energy.energyBar.points[1][1] == 'BOTTOM' and energy.energyBar.points[1][2] == sharedHost
	and energy.energyBar.points[1][5] == 0, 'Monk power still extends beneath the shared resource layout')
local staggerDisplay = Frame(prd)
env.state = { display = staggerDisplay }
env.GetDesiredAppearance = function() return 280, 30 end
local staggerLayout = assert(loadstring(Section(Read('Modules/ClassFeatures/StaggerBar.lua'), 'local function ApplyGeometry(target)', 'local function CapturePlayerFrameArt()') .. '\nreturn ApplyGeometry'))
setfenv(staggerLayout, env); staggerLayout()(staggerDisplay)
assert(staggerDisplay.width == 206 and staggerDisplay.height == 14 and staggerDisplay.points[1][2] == sharedHost,
	'Brewmaster width/height or anchor differs from the Chi row')
power, prd.powerType = 0, 0; driver.callback(driver, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(not ns.IsPRDEnergyVisible() and energy.energyBar.alpha == 1 and prd.PowerBar.alpha == 0,
	'Mistweaver Mana did not use the shared primary-power slot or was mistaken for Energy')
prd.PowerBar:SetValue(secret); assert(energy.energyBar.value == secret)
assert(#prd.points == 0 and #prd.PowerBar.points == 0, 'Monk layout mutated native PRD geometry')
-- The same owned row follows all primary resource types, not an Energy-only
-- allowlist. Exercise mismatched event ordering then recovery during combat.
combat = true
for _, test in ipairs({ { 'DEMONHUNTER', 17 }, { 'WARRIOR', 1 }, { 'HUNTER', 2 },
	{ 'DRUID', 3 }, { 'DRUID', 1 }, { 'DRUID', 8 }, { 'DRUID', 0 },
	{ 'DEATHKNIGHT', 6 }, { 'SHAMAN', 11 }, { 'PRIEST', 13 } }) do
	class, power = test[1], test[2]
	prd.powerType = -1
	driver.callback(driver, 'UNIT_DISPLAYPOWER', 'player'); Drain()
	assert(energyBar.alpha == 0 and prd.PowerBar.alpha == 1)
	prd.powerType = power
	prd.PowerBar.RightText:SetText('new-primary-value')
	driver.callback(driver, 'UNIT_DISPLAYPOWER', 'player'); Drain()
	assert(ns.IsPRDPrimaryVisible() and energyBar.alpha == 1 and prd.PowerBar.alpha == 0,
		class .. ': existing bottom row did not resume for the current primary resource in combat')
	assert(energyBar.RightText.text == 'new-primary-value', 'Form/type recovery kept the previous resource text')
	route(playerState)
	assert(targetPower.alpha == 0 and targetPower.height == 13, class .. ': duplicate player power remained visible')
end
combat = false
-- Combat-only PRDs need their owned row prepared while the native root is
-- still hidden. Otherwise the very first combat would require allocation.
energy:Disable(); Drain(); prd:Hide(); energy:Enable(); Drain()
local count = #objects
combat = true; prd:Show(); Drain()
assert(energyBar.alpha == 1 and #objects == count, 'Combat-only PRD did not reveal its prebuilt primary row')
combat = false
ns.GetSegmentedResourceDisplay = nil; prd.PowerBar.width = 237
driver.callback(driver, 'UNIT_DISPLAYPOWER', 'player'); Drain()
assert(energyBar.width == 237, 'Classes without segments cannot use the continuous-resource width control')
print('PASS shared primary row: all-class resource matrix, Cat/Bear/Balance transitions, first-combat preallocation, private value forwarding, native geometry, hidden percentage and duplicate player-row suppression')
