local root = (arg[1] or ".") .. "/"
local function Read(path) local f = assert(io.open(root .. path)); local s = f:read("*a"); f:close(); return s end
local source = Read("Modules/Cooldowns/CooldownManager.lua")
local start = assert(source:find("local function RefreshRollTheBonesFont(", 1, true))
local auraStart = assert(source:find("local ROLL_THE_BONES_AURAS = {", 1, true))
local auraStop = assert(source:find("\n}", auraStart, true)) + 2
local stop = assert(source:find("local function AttachHitComboTracker(viewer)", start, true))
local gateStart = assert(source:find("local function RollTheBonesTrackerEnabled()", 1, true))
local gateStop = assert(source:find("\nend", gateStart, true)) + 4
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
	function o:RegisterUnitEvent(event, unit) self.events = self.events or {}; self.events[event] = unit end
	function o:UnregisterEvent(event) if self.events then self.events[event] = nil end end
	function o:SetText(text) self.text = text end
	function o:SetUnit(unit) self.unit = unit end
	function o:SetIcon(icon) self.icon = icon; icon.forbidden = true end
	function o:SetDurationCooldown(cooldown)
		self.cooldown = cooldown; cooldown.forbidden = true
		if cooldown.countdownText then cooldown.countdownText.forbidden = true end
	end
	function o:SetReverse(value) self.reverse = value end
	function o:SetSwipeColor(...) self.swipeColor = { ... } end
	function o:SetAlpha(value) assert(not self.forbidden); self.alpha = value end
	function o:SetVertexColor(...) assert(not self.forbidden); self.vertexColor = { ... } end
	function o:SetAtlas(atlas) assert(not self.forbidden); self.atlas = atlas end
	function o:CreateAnimationGroup()
		local group = Object(self); group.animations, group.plays, group.stops = {}, 0, 0
		function group:SetLooping(value) self.looping = value end
		function group:Play() assert(not self.forbidden); self.plays = self.plays + 1; self.playing = true end
		function group:Stop() assert(not self.forbidden); self.stops = self.stops + 1; self.playing = false end
		function group:CreateAnimation(kind)
			assert(kind == "Alpha"); local animation = Object(self)
			self.animations[#self.animations + 1] = animation
			for _, field in ipairs({ "FromAlpha", "ToAlpha", "Duration", "Order", "Smoothing" }) do
				animation["Set" .. field] = function(target, value) assert(not target.forbidden); target[field] = value end
			end
			return animation
		end
		return group
	end
	function o:AddAuraAssignedAnimation(group)
		assert(group.parent.parent == self and group.looping == "NONE", "Animation target must belong to its native aura button")
		assert(not group.scripts, "Exported aura animation must not invoke addon callbacks")
		self.pulse = group
		self.pulseTrigger = 'assignment'
		group.forbidden, group.parent.forbidden = true, true
		for _, animation in ipairs(group.animations) do animation.forbidden = true end
	end
	function o:AddAuraShownAnimation(group)
		self:AddAuraAssignedAnimation(group)
		self.pulseTrigger = 'shown'
	end
	function o:ApplyNativeAura(reassignment)
		for _, slot in pairs(self.slots or {}) do
			local assigned = self.enabled and active and slot.ids[active] and active or nil
			local button = slot.button
			local wasShown = button.shown
			button.shown = assigned ~= nil
			if button.shown and button.icon then button.icon.texture, button.cooldown.duration = active, secret end
			-- Assignment can repeat while the same outcome is still visible.
			-- Native shown animations depend only on the aura visibility transition.
			if button.pulse then
				if button.pulseTrigger == 'assignment' then
					if reassignment or slot.assigned ~= assigned then
						button.pulse.stops = button.pulse.stops + 1
						if assigned then button.pulse.plays = button.pulse.plays + 1 end
					end
				elseif button.shown and not wasShown then button.pulse.plays = button.pulse.plays + 1
				elseif not button.shown then button.pulse.stops = button.pulse.stops + 1 end
			end
			slot.assigned = assigned
		end
	end
	function o:AddAuraSlot(key, filter, options)
		assert(filter == "HELPFUL")
		self.slots = self.slots or {}; assert(not self.slots[key])
		local slot = { ids = options.candidateFilters.includeSpellIDs, button = Object(self) }
		slot.button.shown = false
		self.slots[key] = slot
		if key == "betterui-roll-the-bones" then self.ids, self.button = slot.ids, slot.button end
		options.initializeFrame(slot.button)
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
	Feature = { _enabled = true }, eventFrame = Object(), NS = { Print = function(message) logs[#logs + 1] = message end },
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
	C_UnitAuras = { GetPlayerAuraBySpellID = function() error("Pulse must not inspect restricted aura state") end,
		AddAuraSound = function() error("Sound registration needs a user sound choice first") end },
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
local detachStart = assert(source:find("local function DetachAuraTracker(state)", 1, true))
local detachStop = assert(source:find("local function CreateHitComboTracker(viewer)", detachStart, true))
local loader = assert(loadstring("local rollTheBonesTracker\n" .. source:sub(auraStart, auraStop) .. "\n"
	.. source:sub(detachStart, detachStop - 1) .. "\n"
	.. source:sub(gateStart, gateStop) .. "\n" .. source:sub(start, stop - 1)
	.. "\nreturn { window=CreateRollTheBonesPulseWindow, cast=PulseRollTheBones, pulse=InitializeRollTheBonesPulse, attach=AttachRollTheBonesTracker, enabled=RollTheBonesTrackerEnabled, detach=function() DetachAuraTracker(rollTheBonesTracker) end, state=function() return rollTheBonesTracker end }"))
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
local pulseContainer = state.pulseContainer
local triple = pulseContainer.slots['betterui-roll-the-bones-pulse-1214935']
local jackpot = pulseContainer.slots['betterui-roll-the-bones-pulse-1214937']
for _, slot in ipairs({ triple, jackpot }) do
	assert(not slot.button.pulse, 'Native visibility/assignment must not trigger the animation')
	local glow = slot.button.children[1]
	assert(glow.alpha == 1 and glow.atlas == 'UI-HUD-RotationHelper-ProcAltGlow')
	assert(glow.vertexColor[1] == 1 and glow.vertexColor[2] == 1 and glow.vertexColor[3] == 1,
		'RTB adds an orange tint instead of sharing Custom Utility artwork')
	local duration = 0
	for index, animation in ipairs(state.pulse.animations) do
		assert(animation.Order == index and animation.Duration == 0.8)
		assert(animation.FromAlpha == (index % 2 == 1 and 0.45 or 1))
		assert(animation.ToAlpha == (index == 4 and 0 or index % 2 == 1 and 1 or 0.45))
		duration = duration + animation.Duration
	end
	assert(math.abs(duration - 3.2) < 0.00001, 'Pulse must end after two Custom Utility cycles, not loop while buff stays active')
end
assert(env.eventFrame.events.UNIT_SPELLCAST_SUCCEEDED == 'player')
assert(not env.eventFrame.events.UNIT_SPELLCAST_SENT)
assert(state.pulse.looping == 'NONE' and state.pulseGate.alpha == 0 and state.pulse.plays == 0)
for _, id in ipairs(outcomes) do
	active = id; container:ApplyNativeAura(); pulseContainer:ApplyNativeAura()
	assert(container.button.shown and container.button.icon.texture == id and container.button.cooldown.duration == secret)
	assert(triple.button.shown == (id == 1214935) and jackpot.button.shown == (id == 1214937))
end
assert(state.pulse.plays == 0, 'Existing aura started a pulse without a roll')
combat = true
-- Actual user trace: successful Roll the Bones is 1214909, NOT just 315508.
tracker.cast('player', 'roll-live-1', 1214909)
assert(state.pulse.plays == 1, 'Live 12.1.5 Roll the Bones cast identity failed to start the glow')
tracker.cast('player', 'roll-live-1', 1214909)
assert(state.pulse.plays == 1, 'Duplicate success replayed the window')
for _ = 1, 5 do
	for _, slot in pairs(pulseContainer.slots) do slot.button.shown = false end
	pulseContainer:ApplyNativeAura(true)
end
assert(state.pulse.plays == 1, 'Combat-reset full rebuild replayed the old buff glow')
state.pulse.playing = false -- The native animation finishes back at base alpha 0.
combat = false; tracker.attach(viewer)
assert(state.pulse.plays == 1 and not state.pulse.playing and state.pulseGate.alpha == 0)
tracker.cast('player', 'vanish', 1856); tracker.cast('player', 'keep', 381989)
tracker.cast('party1', 'other', 1214909); tracker.cast('player', 'private', secret)
tracker.cast(secret, 'private-unit', 1214909)
assert(state.pulse.plays == 1, 'Vanish/Keep It Rolling/unrelated/private events restarted the glow')
tracker.cast('player', 'roll-live-2', 1214909); assert(state.pulse.plays == 2)
tracker.cast('player', 'roll-legacy', 315508); assert(state.pulse.plays == 3)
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
assert(source:find('DetachAuraTracker(rollTheBonesTracker)', 1, true))
active = 1214937; container:ApplyNativeAura()
local stopped, played = state.pulse.stops, state.pulse.plays
tracker.detach()
assert(not container.enabled and not pulseContainer.enabled and not state.host.shown and state.pulse.stops == stopped + 1)
assert(env.eventFrame.events.UNIT_SPELLCAST_SUCCEEDED == nil)
assert(env.eventFrame.events.UNIT_SPELLCAST_SENT == nil)
tracker.attach(viewer)
assert(#objects == count and state.host.shown and state.pulse.plays == played, 'Re-enable recreated art or replayed old buff')
assert(Read("Core/Settings.lua"):find('"cooldownManagerOutlawRollTheBones", trackerY', 1, true))
env.NS.CooldownIconStyle = {
	IsSelected = function() return true end,
	CreateGlow = function(_, parent) return Object(parent) end,
}
local squareButton = Object(viewer)
tracker.pulse(squareButton)
local squareGate, squarePulse = tracker.window(viewer)
assert(squarePulse.animations[1].FromAlpha == .2 and squarePulse.animations[1].ToAlpha == 1,
	'Square glow does not have the stronger visible pulse contrast')
assert(squarePulse.animations[2].ToAlpha == .2 and squarePulse.animations[4].ToAlpha == 0)
print("PASS RTB glow: verified live cast1214909 and base315508, public GUID dedup, native outcome masks, no Vanish/combat-reset/rebuild replay, rounded/square contrast, fonts and cleanup")
