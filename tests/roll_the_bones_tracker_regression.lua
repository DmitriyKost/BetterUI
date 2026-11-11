local root = (arg[1] or ".") .. "/"
local function Read(path) local f = assert(io.open(root .. path)); local s = f:read("*a"); f:close(); return s end
local source = Read("CooldownManager.lua")
local start = assert(source:find("local function RefreshRollTheBonesFont(", 1, true))
local auraStart = assert(source:find("local ROLL_THE_BONES_AURAS = {", 1, true))
local auraStop = assert(source:find("\n}", auraStart, true)) + 2
local stop = assert(source:find("local function AttachHitComboTracker(viewer)", start, true))
local gateStart = assert(source:find("local function RollTheBonesTrackerEnabled()", 1, true))
local gateStop = assert(source:find("\nend", gateStart, true)) + 4
local debugStart = assert(source:find("function Feature:PrintRollTheBonesDiagnostics()", 1, true))
local debugStop = assert(source:find("function Feature:Enable()", debugStart, true))
local objects, combat, filterWrites = {}, false, 0
local class, spec, known = "ROGUE", 260, true
local active, secret = nil, {}
local fontSize, fontFile, fontFlags, fontScale = 21, "cdm-roman.ttf", "THICKOUTLINE", 1.5
local sourceFont = { GetFontObjectForAlphabet = function(_, alphabet)
	return { GetFont = function() return "cdm-" .. alphabet .. ".ttf", 14, "THICKOUTLINE" end }
end }
-- Verified SpellName + self-targeting apply-aura SpellEffect records.
local outcomes = { 1214933, 1214934, 1214935, 1214937 }
local function Object(parent)
	local o = { parent = parent, level = parent and parent.level + 1 or 1, shown = true, children = {} }
	objects[#objects + 1] = o; if parent then parent.children[#parent.children + 1] = o end
	function o:GetParent() return self.parent end
	function o:GetSize() return self.width, self.height end
	function o:IsShown() return self.shown end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:GetAlpha() return self.alpha or 1 end
	function o:GetEffectiveAlpha() return self.effectiveAlpha or 1 end
	function o:IsForbidden() return self.forbidden or false end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(level) self.level = level end
	function o:CreateTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:SetSize(w, h) assert(not combat); self.width, self.height = w, h end
	function o:SetScale(value) assert(not self.forbidden); self.scale = value end
	function o:SetFontObject(value) assert(not self.forbidden); self.fontObject = value end
	function o:SetFont(file, size, flags) assert(not self.forbidden); self.font = { file, size, flags } end
	function o:GetCountdownFontString()
		assert(not self.forbidden)
		if not self.countdownText then self.countdownText = Object(self) end
		return self.countdownText
	end
	function o:SetPoint(...) self.point = { ... } end
	function o:Hide() self.shown = false end
	function o:Show() self.shown = true end
	function o:SetText(text) self.text = text end
	function o:SetUnit(unit) self.unit = unit end
	function o:SetIcon(icon) self.icon = icon; icon.forbidden = true end
	function o:SetDurationCooldown(cooldown)
		self.cooldown = cooldown; cooldown.forbidden = true
		if cooldown.countdownText then cooldown.countdownText.forbidden = true end
	end
	function o:SetReverse(value) self.reverse = value end
	function o:SetSwipeColor(...) self.swipeColor = { ... } end
	function o:ApplyNativeAura()
		self.button.shown = self.enabled and active and self.ids[active] or false
		if self.button.shown then self.button.icon.texture, self.button.cooldown.duration = active, secret end
	end
	function o:AddAuraSlot(key, filter, options)
		assert(key == "betterui-roll-the-bones" and filter == "HELPFUL")
		self.ids, self.button = options.candidateFilters.includeSpellIDs, Object(self)
		options.initializeFrame(self.button)
	end
	function o:SetEnabled(value) self.enabled = value; self:ApplyNativeAura() end
	function o:SetAuraSlotCandidateFilters(_, filters) assert(not combat); filterWrites = filterWrites + 1; self.ids = filters.includeSpellIDs; self:ApplyNativeAura() end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then
			return function(self) assert(not self.forbidden, "Touched renderer-owned region: " .. key) end
		end
	end })
end
local db = { cooldownManagerOutlawRollTheBones = true }
local logs = {}
local env = setmetatable({
	Feature = {}, NS = { Print = function(message) logs[#logs + 1] = message end },
	GetDB = function() return db end,
	UnitClassBase = function() return class end,
	GetSpecialization = function() return 2 end,
	GetSpecializationInfo = function() return spec end,
	IsSpellKnown = function(id) assert(id == 315508); return known end,
	IsSecret = function(value) return value == secret end,
	InCombatLockdown = function() return combat end,
	CreateFrame = function(kind, _, parent, template)
		assert(not combat)
		if kind == "Cooldown" then assert(template == nil, "Native Buff CDM uses a plain cooldown, not a styled template") end
		return Object(parent)
	end,
	C_CooldownViewer = {
		GetCooldownViewerCategorySet = function() error("Tracker must work without linked CDM metadata") end,
		GetCooldownViewerCooldownInfo = function() error("Tracker must work without linked CDM metadata") end,
	},
	LoadAuraContainer = function() return true end,
	GetSpellTexture = function(id) assert(id == 315508); return 123 end,
	AddCooldownManagerIconArt = function(_, icon) assert(not icon.forbidden) end,
	ConfigureTrackerCooldown = function(cooldown, _, inset) assert(not cooldown.forbidden and inset == 0) end,
	GetViewerIconSize = function() return 36, 36, 1.2 end,
	GetViewerCountdownFont = function() return fontFile, fontSize, fontFlags, sourceFont, fontScale end,
	DecimalTimersEnabled = function() return true end, DECIMAL_THRESHOLD = 10,
	GameFontHighlightOutline = { GetFontObjectForAlphabet = function(_, alphabet)
		return { GetFont = function() return alphabet .. ".ttf", 14, "OUTLINE" end }
	end },
	CreateFontFamily = function() error("RTB must use the actual native font object instead of cloning it") end,
	HIT_COMBO_DEFAULT_SIZE = 40, HIT_COMBO_GAP = 4,
}, { __index = _G })
env._G = env
-- Exercise the real source selector: an inactive first pool entry must not
-- override a visible buff's font. No rendered message/aura text is read.
local fontStart = assert(source:find("local function GetViewerCountdownFont(viewer, preferVisible)", 1, true))
local fontStop = assert(source:find("local function DetachAuraTracker(state)", fontStart, true))
local fontLoader = assert(loadstring(source:sub(fontStart, fontStop - 1) .. "\nreturn GetViewerCountdownFont"))
setfenv(fontLoader, env)
local nativeItems = {}
for index = 1, 2 do
	local visible = index == 2
	local nativeText = {
		GetFont = function() return visible and "visible.ttf" or "hidden.ttf", 14, "THICKOUTLINE" end,
		GetEffectiveScale = function() return 0.6 end,
		GetFontObject = function() return sourceFont end,
		IsShown = function() return visible end,
	}
	nativeItems[index] = { Cooldown = { GetCountdownFontString = function() return nativeText end },
		GetEffectiveScale = function() return 0.4 end, IsShown = function() return visible end }
end
local nativeViewer = { itemFramePool = { EnumerateActive = function()
	local index = 0; return function() index = index + 1; return nativeItems[index] end
end } }
local selectedFile, selectedSize, _, selectedObject, selectedScale = fontLoader()(nativeViewer, true)
assert(selectedFile == "visible.ttf" and math.abs(selectedSize - 21) < 0.00001 and selectedObject == sourceFont
	and math.abs(selectedScale - 1.5) < 0.00001, "Font source selection used an inactive item or lost local scale")
local loader = assert(loadstring("local rollTheBonesTracker\n" .. source:sub(auraStart, auraStop) .. "\n"
	.. source:sub(gateStart, gateStop) .. "\n" .. source:sub(start, stop - 1)
	.. source:sub(debugStart, debugStop - 1)
	.. "\nreturn { attach=AttachRollTheBonesTracker, enabled=RollTheBonesTrackerEnabled, state=function() return rollTheBonesTracker end }"))
setfenv(loader, env); local tracker = loader()
assert(tracker.enabled()); spec = 259; assert(not tracker.enabled()); spec = 261; assert(not tracker.enabled())
spec = secret; assert(not tracker.enabled()); spec = 260
class = "MONK"; assert(not tracker.enabled()); class = "ROGUE"
known = false
assert(tracker.enabled(), "An unlearned legacy cast ID blocked the Outlaw aura tracker")
local viewer = Object()
tracker.attach(viewer)
local state = tracker.state(); local container = state.container
assert(state.enabled and state.host.width == 36 and state.host.scale == 1.2)
assert(state.host.point[1] == "LEFT" and state.host.point[3] == "RIGHT" and state.host.point[4] == 4 / 1.2)
assert(container.unit == "player" and not container.button.shown and container.button.level > state.host.level)
assert(container.button.cooldown.reverse and container.button.cooldown.swipeColor[4] == 0.7,
	"Roll the Bones swipe differs from native Buff CDM")
local text = container.button.cooldown.countdownText
assert(text.fontObject == sourceFont and text.font[1] == "cdm-roman.ttf" and text.font[2] == 14 and text.font[3] == "THICKOUTLINE",
	"Tracker did not preserve the native FontObject and raw font metrics")
assert(text.scale == 1.5, "Text scale was baked into font height, changing native glyph/outline rasterization")
local count = #objects
for _, id in ipairs(outcomes) do
	active = id; container:ApplyNativeAura()
	assert(container.button.shown and container.button.icon.texture == id and container.button.cooldown.duration == secret)
end
tracker.attach(viewer); assert(#objects == count and filterWrites == 0)
tracker.attach(viewer)
assert(text.fontObject == sourceFont and text.scale == 1.5 and text.forbidden,
	"Reattachment replaced or touched the renderer-owned countdown")
combat = true; tracker.attach(viewer)
assert(#objects == count, "Combat layout allocated frames")
for _, id in ipairs(outcomes) do
	active = id; container:ApplyNativeAura()
	assert(container.button.shown and container.button.icon.texture == id)
end
combat = false
tracker.attach(viewer); assert(state.host.shown and filterWrites == 0)
active = nil; container:ApplyNativeAura(); assert(not container.button.shown and state.host.shown)
env.BuffIconCooldownViewer = viewer
state.host.effectiveAlpha = secret
count = #objects
env.Feature:PrintRollTheBonesDiagnostics()
assert(#objects == count and #logs == 5 and logs[4]:find("effectiveAlpha=restricted", 1, true))
assert(logs[5]:find("stage=Tracker attached", 1, true), "Diagnostic did not report the initialization stage")
assert(source:find('DetachAuraTracker(rollTheBonesTracker)', 1, true))
assert(Read("Settings.lua"):find('"cooldownManagerOutlawRollTheBones", trackerY', 1, true))
print("PASS Roll the Bones: unlearned legacy cast ID does not block creation, four outcome auras, active/absent/combat rendering, Outlaw gates, forbidden ownership and multilingual fonts")
