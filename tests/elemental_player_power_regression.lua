-- lua tests/elemental_player_power_regression.lua
local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua'))
local source = file:read('*a'); file:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	local finish = assert(source:find(last, start + #first, true))
	return source:sub(start, finish - 1)
end
local hooks, pending = {}, {}
local function Fire(object, method, ...)
	for _, callback in ipairs(hooks[object] and hooks[object][method] or {}) do callback(object, ...) end
end
local function Object(value, powerType)
	local object = { value = value, powerType = powerType, alpha = 1, shown = true, color = { 1, 1, 1, 1 } }
	function object:GetValue() return self.value end
	function object:GetMinMaxValues() return 0, 100000 end
	function object:GetStatusBarColor() return unpack(self.color) end
	function object:GetAlpha() return self.alpha end
	function object:IsShown() return self.shown end
	function object:IsVisible() return self.shown end
	function object:IsForbidden() return false end
	function object:GetText() return self.text or 'native' end
	function object:SetValue(new, interpolation) self.value = new; Fire(self, 'SetValue', new, interpolation) end
	function object:SetMinMaxValues(low, high) self.minimum, self.maximum = low, high; Fire(self, 'SetMinMaxValues', low, high) end
	function object:SetStatusBarColor(...) self.color = { ... }; Fire(self, 'SetStatusBarColor', ...) end
	function object:SetAlpha(alpha) self.alpha = alpha; Fire(self, 'SetAlpha', alpha) end
	function object:SetAlphaFromBoolean(shown) self.alpha = shown and 1 or 0 end
	function object:Show() self.shown = true; Fire(self, 'Show') end
	function object:Hide() self.shown = false; Fire(self, 'Hide') end
	function object:SetShown(shown) self.shown = shown; Fire(self, 'SetShown', shown) end
	function object:SetText(text) self.text = text; Fire(self, 'SetText', text) end
	function object:SetTextColor() end
	return object
end
local primary, mana, target = Object(2, 11), Object(68985, 0), Object()
mana.powerName, mana.fill = 'MANA', Object()
function mana:GetStatusBarTexture() return self.fill end
primary.TextString, mana.TextString, mana.LeftText, mana.RightText = Object(), Object(), Object(), Object()
local player, prdPower = { activeAlternatePowerBar = mana }, Object()
local prd = { powerType = 11, visible = false, PowerBar = prdPower }
function prd:IsVisible() return self.visible end
function prd:UpdateShownState() Fire(self, 'UpdateShownState') end
function prd:SetHidePower(hide) self.PowerBar.shown = not hide; Fire(self, 'SetHidePower', hide) end
function prd:UpdatePowerBar() Fire(self, 'UpdatePowerBar') end
local class, spec, combat, bindings = 'SHAMAN', 262, false, 0
local state = { root = player, sourcePowerBar = primary, powerBar = target, mirrors = {}, mirroredSources = {} }
local env = setmetatable({
	_G = false, PlayerFrame = player, PersonalResourceDisplayFrame = prd,
	NS = {}, Feature = { _enabled = true },
	selectedPowerSources = {}, hiddenPowerTargets = {}, powerMirrors = {}, hiddenRegions = {}, reparentedRegions = {},
	legacyStates = { [player] = state },
	Enum = { PowerType = { Maelstrom = 11, LunarPower = 8 } },
	PowerBarColor = { [0] = { r = 0.1, g = 0.25, b = 1 }, [11] = { r = 0, g = 0.5, b = 1 } },
	Scrub = function(value) return value end,
	UnitClassBase = function() return class end,
	GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end,
	UnitPower = function() error('Routing must use native processed values, not resource queries') end,
	SetBetterUIFont = function() end,
	IsEditModeActive = function() return false end,
	hooksecurefunc = function(object, method, callback)
		hooks[object] = hooks[object] or {}; hooks[object][method] = hooks[object][method] or {}
		table.insert(hooks[object][method], callback)
	end,
	C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end },
}, { __index = _G })
env._G = env
local function Load(text)
	local chunk = assert(loadstring(text)); setfenv(chunk, env); return chunk()
end
env.ApplyTextVisibility = Load(Section('local function ApplyTextVisibility(', 'local function SyncText(') .. '\nreturn ApplyTextVisibility')
env.SyncText = Load(Section('local function SyncText(', 'local function SyncIndicator(') .. '\nreturn SyncText')
env.InstallTextHooks = Load(Section('local function InstallTextHooks(', 'local function AnchorMirror(') .. '\nreturn InstallTextHooks')
env.SyncStatusBar, env.ApplyPowerColor, env.InstallStatusBarHooks = Load(
	Section('local function SyncStatusBar(', 'local function AddFlatBackground(')
	.. '\nreturn SyncStatusBar, ApplyPowerColor, InstallStatusBarHooks')
env.CollectBarRegions = Load(Section('local function CollectBarRegions(', 'local function LayoutLegacyHolder(') .. '\nreturn CollectBarRegions')
env.HideNativeRegion = function(region)
	local saved = env.hiddenRegions[region]
	if not saved then saved = { alpha = region:GetAlpha() }; env.hiddenRegions[region] = saved end
	saved.active, saved.settingAlpha = true, true
	region:SetAlpha(0)
	saved.settingAlpha = false
end
env.CreateTextMirror = function(owner, native, role, powerSource)
	if not native or owner.mirroredSources[native] then return end
	bindings = bindings + 1
	local mirror = { root = owner.root, source = native, target = Object(), visibilityFrame = Object(),
		role = role, powerSource = powerSource or owner.sourcePowerBar, powerTarget = owner.powerBar }
	owner.mirroredSources[native] = true
	owner.mirrors[#owner.mirrors + 1] = mirror
	env.InstallTextHooks(mirror); env.SyncText(mirror); env.HideNativeRegion(native)
end
env.InstallStatusBarHooks(primary, target, 'power')
env.CreateTextMirror(state, primary.TextString, 'powerCenter')
Load(Section('local elementalPRDHooks =', 'local function GetSmallSpec('))
local function Drain()
	while #pending > 0 do table.remove(pending, 1)() end
end
local function SelectedText(native)
	for _, mirror in ipairs(state.mirrors) do if mirror.source == native then return mirror.target end end
end

env.UpdateElementalPlayerPower(state)
assert(target.value == 2 and mana.alpha == 0 and mana.fill.alpha == 0, 'Without PRD, use Maelstrom and suppress native Mana strip')
assert(SelectedText(primary.TextString).shown and not SelectedText(mana.TextString).shown)
prd.visible = true
prd:UpdateShownState(); prd:UpdateShownState()
assert(#pending == 1, 'PRD visibility updates were not coalesced')
Drain()
assert(target.value == 68985 and target.color[1] == 0.1, 'Visible PRD Maelstrom did not route Mana and its color to the player row')
assert(not SelectedText(primary.TextString).shown and SelectedText(mana.TextString).shown)
primary:SetValue(99); primary:SetStatusBarColor(1, 0, 0); primary:Hide()
env.SyncStatusBar(primary, target); env.ApplyPowerColor(primary, target)
assert(target.value == 68985 and target.color[1] == 0.1 and target.alpha == 1, 'Inactive Maelstrom callbacks overwrote Mana')
primary.TextString:SetText('old-resource')
assert(not SelectedText(primary.TextString).shown, 'Inactive primary text reappeared')
mana:SetValue(68000); mana.TextString:SetText('new-mana')
assert(target.value == 68000 and SelectedText(mana.TextString).text == 'new-mana')
primary:Show()
prd:SetHidePower(true); Drain()
assert(target.value == 99 and target.color[1] == 0, 'Hiding PRD Power did not restore Maelstrom')
mana:SetValue(67000); mana:Hide()
assert(target.value == 99 and target.alpha == 1, 'Inactive Mana callbacks overwrote Maelstrom')
mana:Show()
local existingBindings = bindings
combat = true
prd:SetHidePower(false); Drain()
assert(target.value == 67000 and bindings == existingBindings, 'Combat visibility change created frames/hooks or failed to switch')
prd.visible = false; prd:UpdateShownState(); Drain()
assert(target.value == 99, 'Combat-only PRD disappearance did not restore Maelstrom')
combat = false

-- A new alternate-Mana object cannot be bound in combat. Fall back to primary
-- immediately and restore the old source until combat ends.
local replacementMana = Object(62000, 0)
replacementMana.powerName, replacementMana.fill = 'MANA', Object()
replacementMana.TextString, replacementMana.LeftText, replacementMana.RightText = Object(), Object(), Object()
function replacementMana:GetStatusBarTexture() return self.fill end
local oldBindings = bindings
prd.visible = true
env.UpdateElementalPlayerPower(state)
assert(SelectedText(mana.TextString).shown and not SelectedText(primary.TextString).shown,
	'Replacement fixture must begin with Mana text selected')
combat, player.activeAlternatePowerBar, prd.visible = true, replacementMana, true
env.UpdateElementalPlayerPower(state)
assert(target.value == 99 and mana.alpha == 1 and replacementMana.alpha == 1 and bindings == oldBindings,
	'Combat-time Mana replacement left stale routing or mutated the new source')
assert(SelectedText(primary.TextString).shown and not SelectedText(mana.TextString).shown,
	'Combat-time fallback kept stale Mana text over the primary resource')
combat = false
env.UpdateElementalPlayerPower(state)
assert(target.value == 62000 and replacementMana.alpha == 0 and bindings == oldBindings + 3,
	'Combat-exit did not bind and route the replacement Mana source')
player.activeAlternatePowerBar = mana
env.UpdateElementalPlayerPower(state)

spec = 264 -- Restoration is outside the requested routing scope.
env.UpdateElementalPlayerPower(state)
assert(mana.alpha == 1 and mana.fill.alpha == 1 and env.selectedPowerSources[target] == primary,
	'Leaving Elemental failed to restore native Mana visuals and primary ownership')
-- A fresh non-Elemental state must not be bound, hidden, or redirected.
local untouched = { root = player, sourcePowerBar = primary, powerBar = Object(), mirrors = {} }
env.UpdateElementalPlayerPower(untouched)
assert(not untouched.elementalManaBindings and not env.selectedPowerSources[untouched.powerBar])
spec = 262
local otherFrame = { root = {}, sourcePowerBar = primary, powerBar = Object(), mirrors = {} }
env.UpdateElementalPlayerPower(otherFrame)
assert(not otherFrame.elementalManaBindings and mana.alpha == 1,
	'Elemental routing touched a sibling unit frame')
env.UpdateElementalPlayerPower(state)
assert(mana.alpha == 0)

-- Balance mirrors Elemental routing: PRD keeps Astral Power while the player
-- row uses Mana. Cat Form and a hidden PRD return the row to primary power.
class, spec = 'DRUID', 102
primary.value, primary.powerType = 65, 8
prd.powerType, prd.visible, prd.PowerBar.shown = 8, true, true
env.UpdateElementalPlayerPower(state)
assert(target.value == 67000 and mana.alpha == 0 and env.selectedPowerSources[target] == mana,
	'Visible PRD Astral Power did not route Mana to the player row')
mana:SetValue(64000)
assert(target.value == 64000, 'Selected Balance Mana did not update the player row')
prd.visible = false
env.UpdateElementalPlayerPower(state)
assert(target.value == 65 and env.selectedPowerSources[target] == primary,
	'Hiding PRD did not restore Astral Power to the player row')
prd.visible = true
env.UpdateElementalPlayerPower(state)
assert(target.value == 64000 and env.selectedPowerSources[target] == mana,
	'Reshowing PRD did not restore Mana to the player row')
primary.value, primary.powerType = 70, 3 -- Cat Form Energy on the same native source.
prd.powerType = 3
primary:SetValue(70)
env.UpdateElementalPlayerPower(state)
assert(target.value == 70 and mana.alpha == 0, 'Cat Form did not keep form power or revived alternate Mana')
spec = 103
env.UpdateElementalPlayerPower(state)
assert(mana.alpha == 1 and env.selectedPowerSources[target] == primary,
	'Leaving Balance did not restore Blizzard alternate Mana')

class, spec = 'SHAMAN', 262
env.UpdateElementalPlayerPower(state)
assert(mana.alpha == 0)
state.holder = Object()
env.RestoreNativeRegions = Load(Section('local function RestoreNativeRegions(', 'local function ReparentNativeRegion(') .. '\nreturn RestoreNativeRegions')
env.RestoreCompactFrames, env.RestoreCastBars = function() end, function() end
env.StopInterruptTracking = function() end -- The separate interrupt-color fixture owns this lifecycle.
Load(Section('function Feature:Disable()', 'EventRegistry:RegisterCallback("EditMode.Exit"'))
env.Feature:Disable()
assert(mana.alpha == 1 and mana.fill.alpha == 1 and mana.TextString.alpha == 1,
	'Disabling the feature did not restore the original Mana strip and text')
local oldValue = target.value
primary:SetValue(12); mana:SetValue(34)
assert(target.value == oldValue, 'Disabled hooks kept updating the player row')
print('PASS Elemental/Balance player row: PRD primary resource / player Mana routing, form fallback, alternate Mana suppression, spec restoration, and coalesced callbacks')
