local root = (arg[1] or ".") .. "/"
local customAppearance = arg[2] == 'appearance'
local envenom = arg[2] == 'envenom' or arg[3] == 'envenom'
local name, prefix = envenom and 'EnvenomBar' or 'BladeFlurryBar', envenom and 'envenomBar' or 'bladeFlurryBar'
local activeSpec, otherSpec, aura = envenom and 259 or 260, envenom and 260 or 259, envenom and 32645 or 13877
local colorKey = envenom and 'ROGUE_ENVENOM' or 'ROGUE_BLADE_FLURRY'
local function Read(path) local f = assert(io.open(root .. path)); local s = f:read("*a"); f:close(); return s end
local objects, callbacks, listeners, registry = {}, {}, {}, {}
local drivers = {}
local class, spec, combat, loaded = "ROGUE", 260, false, false
local secret = {}
local function Object(parent)
	local o = { parent = parent, shown = true, alpha = 1, events = {}, children = {} }
	objects[#objects + 1] = o
	if parent then parent.children[#parent.children + 1] = o end
	function o:SetScript(_, callback) self.event = callback end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:GetFrameLevel() assert(not self.forbidden); return self.level or 3 end
	function o:SetFrameLevel(value) assert(not self.forbidden); self.level = value end
	function o:SetSize(w, h) assert(not combat); self.width, self.height = w, h end
	function o:SetPoint(...) assert(not combat and not self.forbidden); self.point = { ... } end
	function o:Show() assert(not combat); self.shown = true end
	function o:Hide() assert(not combat); self.shown = false end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetUnit(unit) assert(not combat); assert(type(unit) == "string", "Native AuraContainer requires a string unit"); self.unit = unit end
	function o:CreateTexture() assert(not self.forbidden); return Object(self) end
	function o:CreateFontString() assert(not self.forbidden); return Object(self) end
	function o:AddAuraSlot(key, filter, options)
		self.slot = { key = key, filter = filter, options = options }
		self.button = Object(self)
		options.initializeFrame(self.button)
	end
	function o:SetEnabled(value) assert(not combat); self.enabled = value end
	function o:SetDurationBar(bar, options)
		self.durationBar, self.barOptions = bar, options
		bar.forbidden = true
	end
	function o:SetDurationText(text, options) self.durationText, self.durationOptions = text, options; text.forbidden = true end
	function o:SetStatusBarColor(...) self.color = { ... } end
	function o:SetStatusBarTexture(asset) assert(not self.forbidden); self.asset = asset end
	function o:SetMinMaxValues(low, high) assert(not self.forbidden); self.low, self.high = low, high end
	function o:SetValue(value) assert(not self.forbidden); self.value = value end
	function o:SetText(value) assert(not self.forbidden); self.text = value end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then
			return function(self) assert(not self.forbidden, "Touched renderer-owned object: " .. key) end
		end
	end })
end
local requests, fontMembers = 0, {}
local ns = { Features = {}, DB = { segmentedResourceBarWidth = 206, [prefix .. 'Height'] = 10 },
	OnSettingChanged = function(callback) listeners[#listeners + 1] = callback end,
	EnsurePersonalResourceDisplay = function(components) assert(next(components) == nil); requests = requests + 1; return true end }
local env = setmetatable({
	CreateFrame = function(_, _, parent)
		assert(not combat); local object = Object(parent)
		if not parent then drivers[#drivers + 1] = object end
		return object
	end,
	UnitClassBase = function() return class end,
	GetSpecialization = function() return 2 end,
	GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	PersonalResourceDisplayFrame = Object(),
	Enum = { StatusBarTimerDirection = { RemainingTime = 1 }, NumericRuleFormatRounding = { Up = 1 } },
	C_StringUtil = { CreateNumericRuleFormatter = function()
		return { AddBreakpoint = function(self, options) self.rule = options end }
	end },
	SystemFont_NamePlateCastBar = { GetFontObjectForAlphabet = function(_, alphabet)
		return { GetFont = function() return alphabet .. ".ttf", 12, "" end }
	end },
	CreateFontFamily = function(name, definitions)
		assert((name == 'BetterUIEnvenomCountdownFont' or name == 'BetterUIBladeFlurryCountdownFont') and #definitions == 5)
		for _, definition in ipairs(definitions) do assert(definition.height == 12 and definition.flags == "OUTLINE") end
		return { GetFontObjectForAlphabet = function(_, alphabet)
			local member = { size = 12 }
			function member:SetFont(file, size, flags)
				assert(file == alphabet .. '.ttf' and flags == 'OUTLINE'); self.size = size
			end
			function member:SetJustifyH(value) self.alignment = value end
			fontMembers[#fontMembers + 1] = member; return member
		end }
	end,
	C_AddOns = {
		IsAddOnLoaded = function() return loaded, loaded end,
		LoadAddOn = function(name) assert(not combat and name == "Blizzard_AuraContainer"); loaded = true end,
	},
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
	EventRegistry = {
		RegisterCallback = function(_, event, callback) registry[event] = callback end,
		UnregisterCallback = function(_, event) registry[event] = nil end,
	},
	C_UnitAuras = { GetPlayerAuraBySpellID = function() error("Read restricted aura data") end },
}, { __index = _G })
local appearanceLoader = assert(loadfile(root .. 'Modules/Appearance/BarAppearance.lua')); setfenv(appearanceLoader, env); appearanceLoader('BetterUI', ns)
if customAppearance then
	ns.DB.barTextureStyle = 'dim'
	ns.DB.barResourceColors = { [colorKey] = { .25, .5, .75 } }
end
local fn = assert(loadstring(Read("Modules/ClassFeatures/BladeFlurryBar.lua"))); setfenv(fn, env); fn("BetterUI", ns)
local feature, driver = ns.Features[name], drivers[envenom and 2 or 1]
local function Changed() for _, listener in ipairs(listeners) do listener() end end
local function Drain() local work = callbacks; callbacks = {}; for _, callback in ipairs(work) do callback() end end
feature:Disable(); assert(not feature.host and not next(driver.events))
class = "MAGE"; feature:Enable(); assert(not feature.host and not next(driver.events))
class = "ROGUE"; spec = otherSpec; feature:Enable(); assert(not feature.host)
spec = activeSpec; feature:RequestPrerequisites(); feature:Enable()
local host, container = feature.host, feature.container
assert(host.parent == env.PersonalResourceDisplayFrame and host.width == 206 and host.height == 10)
assert(host.point[1] == "BOTTOM" and host.point[3] == "BOTTOM" and host.point[5] == 18,
	'Blade Flurry fallback is not above the combo-point row')
assert(container.enabled and container.unit == "player" and requests == 1)
assert(container.slot.filter == "HELPFUL" and container.slot.options.candidateFilters.includeSpellIDs[aura])
assert(container.button.barOptions.direction == 1)
local format = container.button.durationOptions.textFormatter.rule
assert(format.format == '%d' and format.step == 1 and format.rounding == 1, 'Countdown includes a seconds suffix or inspects duration in Lua')
assert(container.button.durationText.point[1] == "RIGHT" and container.button.durationText.point[3] == "RIGHT"
	and container.button.durationText.point[4] == -4, "Countdown is not inset inside the right edge")
assert(container.button.durationBar.color[1] == (customAppearance and .25 or envenom and .22 or .90)
	and container.button.durationBar.color[2] == (customAppearance and .5 or envenom and .65 or .38))
assert(container.button.durationBar.asset == (customAppearance and 'Interface\\AddOns\\BetterUI\\Dim.tga' or 'Interface\\Buttons\\WHITE8X8'),
	'Fill choice was not applied before aura-renderer ownership transfer')
local textLayer = container.button.durationText.parent
local border = container.button.children[2]
assert(textLayer:GetFrameLevel() > border:GetFrameLevel(), 'Blade Flurry countdown is behind its border')
-- Native aura visibility owns every visual, including the background/borders.
container.button.shown = false
for _, child in ipairs(container.button.children) do assert(not child:IsVisible()) end
container.button.shown = true
container.button.durationBar.value, container.button.durationText.text = secret, secret
local allocated = #objects
ns.DB.segmentedResourceBarWidth, ns.DB[prefix .. 'Height'] = 240, 14
Changed(); assert(host.width == 240 and host.height == 14 and #objects == allocated)
ns.DB[prefix .. 'FontSize'], ns.DB[prefix .. 'Height'] = 8, 6
Changed(); assert(host.height == 6 and #objects == allocated)
for _, member in ipairs(fontMembers) do assert(member.size == 8, 'Live font update missed an alphabet') end
for _, alignment in ipairs({ 'LEFT', 'CENTER', 'RIGHT' }) do
	ns.DB[prefix .. 'TextAlignment'] = alignment; Changed()
	for _, member in ipairs(fontMembers) do assert(member.alignment == alignment, 'Live alignment did not update the addon-owned font') end
end
local points = Object()
ns.GetSegmentedResourceDisplay = function() return points end
Changed()
assert(host.point[1] == 'BOTTOM' and host.point[2] == points and host.point[3] == 'TOP' and host.point[5] == 4)
-- The next size/layout refresh must still reuse existing native renderer art.
allocated = #objects
assert(container.button.durationText.point[4] == -4, 'Font sizing moved the right-aligned countdown')
assert(container.button.durationText.text == secret and requests == 1)
env.PersonalResourceDisplayFrame.shown = false; assert(not host:IsVisible())
env.PersonalResourceDisplayFrame.shown = true
combat = true; ns.DB.segmentedResourceBarWidth, ns.DB[prefix .. 'FontSize'] = 260, 18
Changed(); assert(host.width == 240)
for _, member in ipairs(fontMembers) do assert(member.size == 8) end
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED"); assert(host.width == 260)
for _, member in ipairs(fontMembers) do assert(member.size == 18) end
-- Immediate hiding plus coalesced final-spec resolution, including secret payloads.
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player")
driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
assert(host.alpha == 0 and #callbacks == 1)
spec = 261; Drain(); assert(not host.shown and not container.enabled and container.unit == "player")
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", secret); spec = activeSpec; Drain()
assert(host.shown and host.alpha == 1 and container.enabled and #objects == allocated)
container.button.shown = false -- No Blade Flurry buff is present.
registry['EditMode.Enter'](); Drain()
local preview = assert(feature.preview)
assert(preview:IsVisible() and not container.enabled and preview.children[1].value == 8,
	'Edit Mode did not display a static preview independent of native aura presence')
assert(preview.children[1].low == 0 and preview.children[1].high == 12)
local previewAllocations = #objects
registry['EditMode.Exit'](); Drain()
assert(not preview.shown and container.enabled, 'Leaving Edit Mode did not restore live aura rendering')
registry['EditMode.Enter'](); Drain(); assert(#objects == previewAllocations and preview.alpha == 1)
combat = true; registry['EditMode.Exit'](); Drain()
assert(preview.alpha == 0, 'Combat Edit Mode exit left static Blade Flurry art visible')
combat = false; driver.event(driver, 'PLAYER_REGEN_ENABLED')
assert(not preview.shown and container.enabled and #objects == previewAllocations)
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "party1"); assert(#callbacks == 0)
combat = true; feature:Disable(); assert(host.alpha == 0)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED")
assert(not container.enabled and not host.shown and not next(driver.events))
assert(registry['EditMode.Enter'] == nil and registry['EditMode.Exit'] == nil)
feature:Enable(); driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"); feature:Disable(); Drain()
assert(not host.shown and not next(driver.events), "Queued callback revived disabled display")
-- Enable both saved options and switch specs: only the matching row survives.
feature:Enable()
local other = ns.Features[envenom and 'BladeFlurryBar' or 'EnvenomBar']
other:Enable(); assert(not other.host, 'Inactive spec allocated its buff display')
driver.event(driver, 'ACTIVE_PLAYER_SPECIALIZATION_CHANGED')
local otherDriver = drivers[envenom and 1 or 2]
otherDriver.event(otherDriver, 'ACTIVE_PLAYER_SPECIALIZATION_CHANGED')
spec = otherSpec; Drain()
assert(not host.shown and not container.enabled and other.host.shown and other.container.enabled,
	'Both Rogue buff bars remained visible after changing specialization')
assert(other.host.height == 10, 'One spec overwrote the other spec bar appearance')
feature:Disable(); other:Disable()
assert(Read("Core/Core.lua"):find('ApplyFeature("' .. name .. '", db.enable' .. name .. ')', 1, true))
assert(Read("Core/Settings.lua"):find('"bladeFlurry", "Outlaw: Blade Flurry"', 1, true))
assert(Read("Core/Settings.lua"):find('"brewmaster", "bladeFlurry", "envenom", "assassinationCounter", "rogue"', 1, true), "Rogue bars are absent from the category section order")
local toc = Read('BetterUI.toc')
assert(toc:find('Modules/Resources/ClassResourceBars.lua', 1, true) < toc:find('Modules/Resources/EnergyResourceLayout.lua', 1, true)
	and toc:find('Modules/Resources/EnergyResourceLayout.lua', 1, true) < toc:find('Modules/ClassFeatures/BladeFlurryBar.lua', 1, true))
print("PASS " .. name .. ": native duration/presence, independent color/font/height, combo width/position, forbidden renderer ownership, PRD visibility, spec isolation, Edit Mode and combat cancellation")
