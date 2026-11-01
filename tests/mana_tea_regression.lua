local root = (arg[1] or ".") .. "/"
local function Read(name) local f = assert(io.open(root .. name)); local text = f:read("*a"); f:close(); return text end
local objects, combat, class, spec, maximum = {}, false, "MONK", 270, 20
local rendererLoaded, loads = false, 0
local secret = {}
local function Object(kind, parent)
	local o = { kind = kind, parent = parent, events = {}, shown = true, alpha = 1 }
	objects[#objects + 1] = o
	function o:SetScript(_, fn) self.event = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:GetFrameLevel() return 3 end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetPoint(...) self.point = { ... } end
	function o:SetAlpha(value) self.alpha = value end
	function o:Hide() self.shown = false end
	function o:Show() self.shown = true end
	function o:SetUnit(value) self.unit = value end
	function o:CreateTexture() return Object("Texture", self) end
	function o:CreateFontString() return Object("FontString", self) end
	function o:AddAuraSlot(key, filter, options) self.slot = { key = key, filter = filter, options = options } end
	function o:SetEnabled(value)
		self.enabled = value
		if value and not self.button then
			self.button = Object("AuraButton", self)
			self.slot.options.initializeFrame(self.button)
		end
	end
	function o:SetApplicationBar(bar, options) self.applicationBar, self.applicationOptions = bar, options end
	function o:SetApplicationCount(count, options) self.applicationCount, self.countOptions = count, options end
	function o:SetDurationText(text, options) self.durationText, self.durationOptions = text, options end
	function o:SetFontObject(font) assert(not self.forbidden, "Restyled renderer-owned forbidden text"); self.font = font end
	function o:SetTextHeight() assert(not self.forbidden, "Resized renderer-owned forbidden text") end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then return function() end end
	end })
end
local prerequisites = 0
local baseFonts = {}
local base = { GetFontObjectForAlphabet = function(_, alphabet)
	if alphabet == "roman" or alphabet == "russian" then
		baseFonts[alphabet] = baseFonts[alphabet] or { GetFont = function() return alphabet .. ".ttf", 12, "OUTLINE" end }
		return baseFonts[alphabet]
	end
end }
local createdFonts = 0
local ns = { Features = {}, DB = { enableManaTeaBar = true, manaTeaBarWidth = 220, manaTeaBarHeight = 16, manaTeaBarFontSize = 12 },
	EnsurePersonalResourceDisplay = function(request) assert(next(request) == nil); prerequisites = prerequisites + 1; return true end }
local env = setmetatable({
	CreateFrame = function(kind, _, parent) return Object(kind, parent) end,
	SystemFont_NamePlateCastBar = base,
	CreateFontFamily = function(_, definitions)
		createdFonts = createdFonts + 1
		local members = {}
		for _, definition in ipairs(definitions) do
			local member = { height = definition.height, file = definition.file, flags = definition.flags }
			function member:SetFont(file, height, flags) self.file, self.height, self.flags = file, height, flags end
			members[definition.alphabet] = member
		end
		return { GetFontObjectForAlphabet = function(_, alphabet) return members[alphabet] end }
	end,
	InCombatLockdown = function() return combat end,
	UnitClassBase = function() return class end,
	GetSpecialization = function() return 2 end,
	GetSpecializationInfo = function() return spec end,
	issecretvalue = function(value) return value == secret end,
	PersonalResourceDisplayFrame = Object("Frame"),
	-- AuraContainerUtil is private to Blizzard's secure Lua environment.
	-- Only global XML templates and the addon-loaded API are available here.
	C_AddOns = {
		IsAddOnLoaded = function(addon) assert(addon == "Blizzard_AuraContainer"); return rendererLoaded, rendererLoaded end,
		LoadAddOn = function(addon) assert(not combat and addon == "Blizzard_AuraContainer"); rendererLoaded = true; loads = loads + 1; return true end,
	},
	C_Spell = { GetSpellMaxCumulativeAuraApplications = function(id) assert(not combat and id == 115867); return maximum end },
	C_StringUtil = { CreateNumericRuleFormatter = function() return { AddBreakpoint = function(_, value) assert(value.threshold == 0 and value.format == "%d") end } end },
}, { __index = _G })
local fn = assert(loadstring(Read("ManaTeaBar.lua"))); setfenv(fn, env); fn("BetterUI", ns)
local feature, driver = ns.Features.ManaTeaBar, objects[#objects]
feature:Disable(); assert(not feature.host and not next(driver.events), "Disabled startup has work")
feature:RequestPrerequisites(); feature:Enable()
local host, container = feature.host, feature.container
container.button.applicationCount.forbidden, container.button.durationText.forbidden = true, true
local shared = container.button.applicationCount.font
assert(shared == container.button.durationText.font and createdFonts == 1)
assert(host and host.parent == env.PersonalResourceDisplayFrame and host.width == 220 and host.height == 16)
assert(host.point[1] == "BOTTOM" and host.point[2] == env.PersonalResourceDisplayFrame and host.point[3] == "BOTTOM" and host.point[5] == 0,
	"Mana Tea occupies the cast bar's space below PRD rather than inside it")
ns.DB.manaTeaBarOffsetY = -4; feature:Enable()
assert(host.point[5] == 0, "Previous negative offset places the new bar outside PRD")
ns.DB.manaTeaBarOffsetY = 8; feature:Enable(); assert(host.point[5] == 8)
ns.DB.manaTeaBarOffsetY = 0
assert(loads == 1 and env.AuraContainerUtil == nil, "Initialization relies on Blizzard's private Lua globals")
assert(container.unit == "player" and container.enabled and container.slot.filter == "HELPFUL")
assert(container.slot.options.candidateFilters.includeSpellIDs[115867] and container.button.applicationOptions.maxApplications == 20)
assert(container.button.countOptions.formatter and prerequisites == 1)
assert(container.button.durationText and container.button.durationText.point[1] == "RIGHT"
	and container.button.durationText.point[4] == -4, "Native Mana Tea duration is not attached to the right edge")
-- Pretend Blizzard has rendered opaque restricted values. BetterUI must not
-- read/reformat/recalculate them even when changing public appearance.
container.button.applicationBar.value, container.button.applicationCount.text = secret, secret
container.button.durationText.text = secret
local allocated = #objects
combat = true; feature:Enable(); assert(#objects == allocated and container.button.applicationBar.value == secret)
combat = false; ns.DB.manaTeaBarWidth, ns.DB.manaTeaBarFontSize = 240, 18; driver.event(driver, "PLAYER_REGEN_ENABLED")
assert(host.width == 240 and #objects == allocated and prerequisites == 1)
assert(container.button.durationText.text == secret, "Layout update reads or overwrites native restricted duration text")
assert(shared:GetFontObjectForAlphabet("roman").height == 18 and shared:GetFontObjectForAlphabet("russian").height == 18
	and createdFonts == 1, "Font-size setting failed to resize the reusable addon-owned multilingual family")
maximum = 30; driver.event(driver, "SPELLS_CHANGED")
assert(container.button.applicationOptions.maxApplications == 30, "Native max stack changes left stale scaling")
spec = 268; driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player")
assert(not container.enabled and container.unit == nil and not host.shown)
spec = 270; driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player")
assert(container.enabled and host.shown and #objects == allocated)
combat = true; feature:Disable(); assert(host.alpha == 0 and driver.events.PLAYER_REGEN_ENABLED)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED")
assert(not container.enabled and not host.shown and not next(driver.events))
class = "ROGUE"; feature:Enable(); assert(not next(driver.events), "Other classes register Mana Tea events")
feature:Disable(); class = "MONK"; maximum = secret; feature.maximum = nil; feature:Enable()
assert(host.alpha == 0 and not host.shown, "Restricted stack limit leaves stale bar visible")
maximum = 20; driver.event(driver, "PLAYER_REGEN_ENABLED"); assert(host.shown and host.alpha == 1)
maximum = secret; driver.event(driver, "PLAYER_REGEN_ENABLED")
assert(host.shown and host.alpha == 1 and container.button.applicationOptions.maxApplications == 20,
	"Post-combat metadata restrictions discarded a known native stack cap")
local source = Read("ManaTeaBar.lua")
assert(not source:find("GetPlayerAuraBySpellID", 1, true) and not source:find("GetAuraDataBy", 1, true)
	and not source:find("OnUpdate", 1, true) and not source:find("NewTicker", 1, true), "Mana Tea polls or reads restricted aura data")
assert(Read("Core.lua"):find('ApplyFeature("ManaTeaBar", db.enableManaTeaBar)', 1, true))
assert(Read("Settings.lua"):find('"manaTea", "Mistweaver: Mana Tea"', 1, true))
assert(Read("BetterUI.toc"):find("StaggerBar.lua\nManaTeaBar.lua", 1, true))
print("PASS Mana Tea: native application bar/count, client stack cap, Mistweaver gate, reuse, combat deferral, prerequisites and no aura queries/polling")
