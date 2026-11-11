local root = (arg[1] or ".") .. "/"
local function Read(path) local f = assert(io.open(root .. path)); local s = f:read("*a"); f:close(); return s end
local objects, callbacks, listeners = {}, {}, {}
local class, spec, combat, loaded = "ROGUE", 260, false, false
local secret = {}
local function Object(parent)
	local o = { parent = parent, shown = true, alpha = 1, events = {}, children = {} }
	objects[#objects + 1] = o
	if parent then parent.children[#parent.children + 1] = o end
	function o:SetScript(_, callback) self.event = callback end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:GetFrameLevel() assert(not self.forbidden); return 3 end
	function o:SetSize(w, h) assert(not combat); self.width, self.height = w, h end
	function o:SetPoint(...) assert(not combat and not self.forbidden); self.point = { ... } end
	function o:Show() assert(not combat); self.shown = true end
	function o:Hide() assert(not combat); self.shown = false end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetUnit(unit) assert(not combat); self.unit = unit end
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
	function o:SetDurationText(text) self.durationText = text; text.forbidden = true end
	function o:SetStatusBarColor(...) self.color = { ... } end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then
			return function(self) assert(not self.forbidden, "Touched renderer-owned object: " .. key) end
		end
	end })
end
local requests = 0
local ns = { Features = {}, DB = { segmentedResourceBarWidth = 206, bladeFlurryBarHeight = 10 },
	OnSettingChanged = function(callback) listeners[#listeners + 1] = callback end,
	EnsurePersonalResourceDisplay = function(components) assert(next(components) == nil); requests = requests + 1; return true end }
local env = setmetatable({
	CreateFrame = function(_, _, parent) assert(not combat); return Object(parent) end,
	UnitClassBase = function() return class end,
	GetSpecialization = function() return 2 end,
	GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	PersonalResourceDisplayFrame = Object(),
	Enum = { StatusBarTimerDirection = { RemainingTime = 1 } },
	SystemFont_NamePlateCastBar = { GetFontObjectForAlphabet = function(_, alphabet)
		return { GetFont = function() return alphabet .. ".ttf", 12, "" end }
	end },
	CreateFontFamily = function(name, definitions)
		assert(name == "BetterUIBladeFlurryCountdownFont" and #definitions == 5)
		for _, definition in ipairs(definitions) do assert(definition.height == 12 and definition.flags == "OUTLINE") end
		return {}
	end,
	C_AddOns = {
		IsAddOnLoaded = function() return loaded, loaded end,
		LoadAddOn = function(name) assert(not combat and name == "Blizzard_AuraContainer"); loaded = true end,
	},
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
	C_UnitAuras = { GetPlayerAuraBySpellID = function() error("Read restricted aura data") end },
}, { __index = _G })
local fn = assert(loadstring(Read("BladeFlurryBar.lua"))); setfenv(fn, env); fn("BetterUI", ns)
local feature, driver = ns.Features.BladeFlurryBar, objects[#objects]
local function Drain() local work = callbacks; callbacks = {}; for _, callback in ipairs(work) do callback() end end
feature:Disable(); assert(not feature.host and not next(driver.events))
class = "MAGE"; feature:Enable(); assert(not feature.host and not next(driver.events))
class = "ROGUE"; spec = 259; feature:Enable(); assert(not feature.host)
spec = 260; feature:RequestPrerequisites(); feature:Enable()
local host, container = feature.host, feature.container
assert(host.parent == env.PersonalResourceDisplayFrame and host.width == 206 and host.height == 10)
assert(host.point[1] == "TOP" and host.point[3] == "BOTTOM" and host.point[5] == -4)
assert(container.enabled and container.unit == "player" and requests == 1)
assert(container.slot.filter == "HELPFUL" and container.slot.options.candidateFilters.includeSpellIDs[13877])
assert(container.button.barOptions.direction == 1)
assert(container.button.durationText.point[1] == "RIGHT" and container.button.durationText.point[3] == "RIGHT"
	and container.button.durationText.point[4] == -4, "Countdown is not inset inside the right edge")
assert(container.button.durationBar.color[1] == 0.90 and container.button.durationBar.color[2] == 0.38)
-- Native aura visibility owns every visual, including the background/borders.
container.button.shown = false
for _, child in ipairs(container.button.children) do assert(not child:IsVisible()) end
container.button.shown = true
container.button.durationBar.value, container.button.durationText.text = secret, secret
local allocated = #objects
ns.DB.segmentedResourceBarWidth, ns.DB.bladeFlurryBarHeight = 240, 14
listeners[1](); assert(host.width == 240 and host.height == 14 and #objects == allocated)
assert(container.button.durationText.text == secret and requests == 1)
env.PersonalResourceDisplayFrame.shown = false; assert(not host:IsVisible())
env.PersonalResourceDisplayFrame.shown = true
combat = true; ns.DB.segmentedResourceBarWidth = 260; listeners[1](); assert(host.width == 240)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED"); assert(host.width == 260)
-- Immediate hiding plus coalesced final-spec resolution, including secret payloads.
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player")
driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
assert(host.alpha == 0 and #callbacks == 1)
spec = 261; Drain(); assert(not host.shown and not container.enabled and container.unit == nil)
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", secret); spec = 260; Drain()
assert(host.shown and host.alpha == 1 and container.enabled and #objects == allocated)
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "party1"); assert(#callbacks == 0)
combat = true; feature:Disable(); assert(host.alpha == 0)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED")
assert(not container.enabled and not host.shown and not next(driver.events))
feature:Enable(); driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"); feature:Disable(); Drain()
assert(not host.shown and not next(driver.events), "Queued callback revived disabled display")
assert(Read("Core.lua"):find('ApplyFeature("BladeFlurryBar", db.enableBladeFlurryBar)', 1, true))
assert(Read("Settings.lua"):find('"bladeFlurry", "Outlaw: Blade Flurry"', 1, true))
assert(Read("Settings.lua"):find('"manaTea", "bladeFlurry", "rogue"', 1, true), "Blade Flurry is absent from the category section order")
assert(Read("BetterUI.toc"):find("ClassResourceBars.lua\nBladeFlurryBar.lua", 1, true))
print("PASS Blade Flurry: native duration/presence, orange fill, combo width/position, forbidden renderer ownership, PRD visibility, spec isolation, combat deferral and cancellation")
