local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/UnitFrames/UnitFrames.lua")); local source = file:read("*a"); file:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start, true)) - 1)
end
local objects, hooks, combat = {}, {}, false
local hp, absorb, overflowing = 1000, 200, true
local secretNumber = setmetatable({}, { __add = function() error("Secret arithmetic") end,
	__div = function() error("Secret division") end, __lt = function() error("Secret comparison") end })
local secretBool = {}
local function Object(parent)
	local o = { parent = parent, alpha = 1, shown = true, width = 200, level = 3, coords = { 0, 1, 0, 1 } }
	objects[#objects + 1] = o
	function o:GetAlpha() return self.alpha end
	function o:GetValue() return self.value end
	function o:GetMinMaxValues() return self.minimum, self.maximum end
	function o:GetHeight() return self.height or 40 end
	function o:GetEffectiveAlpha() return self.alpha end
	function o:IsVisible() return self.shown end
	function o:SetDrawLayer(layer, sublevel) self.layer, self.sublevel = layer, sublevel end
	function o:GetDrawLayer() return self.layer or "ARTWORK", self.sublevel or 0 end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetAlphaFromBoolean(value, yes, no) self.alpha = value == secretBool and secretBool or (value and (yes or 1) or (no or 0)) end
	function o:IsShown() return self.shown end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:GetWidth() return self.width end
	function o:SetWidth(value) self.width = value end
	function o:GetFrameLevel() return self.level end
	function o:GetParent() return self.parent end
	function o:SetFrameLevel(value) self.level = value end
	function o:GetTexCoord() return unpack(self.coords) end
	function o:GetVertexColor() return 1, 1, 1, 1 end
	function o:GetStatusBarTexture()
		if not self.texture then
			self.texture = Object(self)
			-- Actual client dump: native compact health is BORDER/0, not the
			-- generic Texture default ARTWORK assumed by the earlier fixture.
			self.texture.layer, self.texture.sublevel = "BORDER", 0
		end
		return self.texture
	end
	function o:CreateTexture() return Object(self) end
	function o:SetAllPoints(target) self.target = target end
	function o:SetMinMaxValues(min, max) self.minimum, self.maximum = min, max end
	function o:SetValue(value) self.value = value end
	function o:SetReverseFill(value) self.reverse = value end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^Enable") or key:match("^Clear") then return function() end end
	end })
end
local feature = { _enabled = true }
local env = setmetatable({
	NS = {},
	Feature = feature, BORDER_PIXELS = 4, CAST_FILL_TEXTURE = "flat", ABSORB_COLOR = { 0.65, 0.85, 1, 0.65 }, HEAL_ABSORB_COLOR = { 0.7, 0.18, 0.16, 0.65 },
	Scrub = function(value) if value ~= secretNumber and value ~= secretBool then return value end end,
	UnitHealthMax = function(unit) assert(unit == "player" or unit == "party1"); return hp end,
	UnitGetTotalAbsorbs = function(unit) assert(unit == "player" or unit == "party1"); return absorb end,
	CreateFrame = function(_, _, parent) assert(not combat, "Combat created absorb layout"); return Object(parent) end,
	hooksecurefunc = function(object, method, fn) hooks[object] = hooks[object] or {}; hooks[object][method] = fn end,
	MirrorRegionVisibility = function(source, target) target:SetAlphaFromBoolean(source:IsShown()) end,
	HideNativeRegion = function(region) if region then region:SetAlpha(0) end end,
	GetPixelSize = function() return 1 end,
}, { __index = _G })
local loader = assert(loadstring(Section("local function CreateOverflowAbsorb", "local function LayoutLegacyBorder")
	.. Section("local function StyleCompactAbsorbTexture", "local function EnsureCompactBorder")
	.. "\nreturn CreateAbsorbMirror, SyncOneAbsorbMirror, UpdateOverflowAbsorb, StyleCompactAbsorbs, CreateHealAbsorbMirror"))
setfenv(loader, env); local create, sync, update, styleCompact, createHealAbsorb = loader()
local nativeBar, health = Object(), Object()
env._G = env
env.PlayerFrame = {
	PlayerFrameContainer = {},
	PlayerFrameContent = { PlayerFrameContentMain = {
		HealthBarsContainer = { HealthBar = nativeBar }, ManaBarArea = { ManaBar = Object() },
	} },
}
local specLoader = assert(loadstring(Section("local function GetPlayerSpec()", "local elementalPRDHooks") .. "\nreturn GetPlayerSpec"))
setfenv(specLoader, env)
local spec = specLoader()()
assert(spec and spec.unit == "player", "Actual Player-frame spec omits the unit used by overflow absorbs")
nativeBar.TotalAbsorbBar = Object(); nativeBar.TotalAbsorbBar.FillMask = Object()
nativeBar.TotalAbsorbBar.shown, nativeBar.TotalAbsorbBar.FillMask.width = false, 0
nativeBar.OverAbsorbGlow = Object()
function nativeBar.OverAbsorbGlow:IsShown() return overflowing end
local state = { root = env.PlayerFrame, healthBar = health, sourceHealthBar = nativeBar, unit = spec.unit }
create(state, spec)
local mirror = assert(state.absorbMirror)
assert(mirror.overflowBar.target == health and mirror.overflowBar.reverse)
assert(mirror.overflowBar.maximum == 1000 and mirror.overflowBar.value == 200 and mirror.overflowBar.alpha == 1,
	"Full health lost the actual shield amount when native fill was clamped to zero")
assert(mirror.normalGate.alpha == 0 and mirror.bar.alpha == 0, "Full-health overlay doubles clamped native mirror")
nativeBar.HealAbsorbBar = Object(); nativeBar.HealAbsorbBar.FillMask = Object()
createHealAbsorb(state, spec)
assert(state.healAbsorbMirror.bar:GetFrameLevel() > mirror.bar:GetFrameLevel()
	and state.healAbsorbMirror.bar:GetFrameLevel() > mirror.overflowBar:GetFrameLevel(),
	"Player heal absorb must render above both ordinary and overflowing damage shields")
-- A 20% absorb now fills 20% of the bar; amounts above max health are left
-- to StatusBar's native clamp. Neither computation occurs in addon code.
assert(mirror.overflowBar.value / mirror.overflowBar.maximum == 0.2)
local allocated = #objects
combat, overflowing = true, false
nativeBar.TotalAbsorbBar.shown, nativeBar.TotalAbsorbBar.FillMask.width = true, 40
sync(state, mirror)
assert(mirror.overflowBar.alpha == 0 and mirror.normalGate.alpha == 1 and mirror.bar.alpha == 1 and mirror.bar.value == 40,
	"Non-overflow absorbs lost normal after-health rendering")
absorb = 0; nativeBar.TotalAbsorbBar.shown = false; sync(state, mirror)
assert(mirror.bar.alpha == 0 and mirror.overflowBar.alpha == 0, "Shield removal exposed stale mirror width")
hp, absorb, overflowing = secretNumber, secretNumber, secretBool
update(mirror.overflowBar, mirror.normalGate, nativeBar.OverAbsorbGlow, "player")
assert(mirror.overflowBar.maximum == secretNumber and mirror.overflowBar.value == secretNumber
	and mirror.overflowBar.alpha == secretBool and mirror.normalGate.alpha == secretBool)
update(mirror.overflowBar, mirror.normalGate, nativeBar.OverAbsorbGlow, secretNumber)
assert(mirror.overflowBar.alpha == 0 and mirror.normalGate.alpha == 1 and #objects == allocated)
-- Compact path reuses the native texture/visibility for non-overflow shields;
-- only its independent alpha is gated while the complete shield is overlaid.
combat, hp, absorb, overflowing = false, 1000, 250, true
local frame = Object(); frame.unit = "party1"; frame.healthBar = Object(frame)
frame.totalAbsorb, frame.myHealAbsorb, frame.overAbsorbGlow = Object(frame), Object(frame), Object(frame)
frame.totalAbsorb.alpha = 0.8
function frame.overAbsorbGlow:IsShown() return overflowing end
local compact = {}; styleCompact(frame, compact)
assert(compact.overflowAbsorb.bar.value == 250 and compact.overflowAbsorb.bar.alpha == 1 and frame.totalAbsorb.alpha == 0)
assert(compact.overflowAbsorb.normalAlpha == 0.8)
-- Value/alpha correctness alone cannot show whether a shield is painted
-- underneath the native health fill. Model the actual draw layer hierarchy.
local layers = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local function PaintOrder(region, font)
	local layer, sublevel = region:GetDrawLayer()
	return region:GetParent():GetFrameLevel() * 10000 + layers[layer] * 100 + (font and 90 or sublevel + 8)
end
local healthFill = frame.healthBar:GetStatusBarTexture()
local shieldFill = compact.overflowAbsorb.bar:GetStatusBarTexture()
local name, debuff = Object(frame), Object(frame)
name:SetDrawLayer("BORDER", 7); debuff:SetDrawLayer("ARTWORK", 1)
assert(PaintOrder(shieldFill) > PaintOrder(healthFill), "Compact absorb overlay is painted UNDER the native health fill")
assert(PaintOrder(name, true) > PaintOrder(shieldFill), "Compact shield hides the unit name")
assert(PaintOrder(debuff) > PaintOrder(name, true), "Dispel overlay no longer covers the name")
assert(PaintOrder(frame.myHealAbsorb) > PaintOrder(shieldFill), "Compact heal absorb must render above damage shields")
-- Native region alpha is presentation state and may itself be restricted.
-- It must not prevent the independent shield renderer from being created.
local restrictedFrame = Object(); restrictedFrame.unit = "party1"; restrictedFrame.healthBar = Object(restrictedFrame)
restrictedFrame.totalAbsorb, restrictedFrame.overAbsorbGlow = Object(restrictedFrame), Object(restrictedFrame)
restrictedFrame.totalAbsorb.alpha = secretNumber
function restrictedFrame.overAbsorbGlow:IsShown() return overflowing end
local restrictedState = {}; styleCompact(restrictedFrame, restrictedState)
assert(restrictedState.overflowAbsorb, "Restricted native alpha prevented compact overlay creation (styled=true, overlay=false)")
assert(restrictedState.overflowAbsorb.normalAlpha == 1 and restrictedState.overflowAbsorb.bar.value == 250,
	"Restricted-alpha creation did not use public native default alpha and actual shield amount")
allocated = #objects; combat, overflowing = true, false
update(compact.overflowAbsorb.bar, frame.totalAbsorb, frame.overAbsorbGlow, "party1", compact.overflowAbsorb.normalAlpha)
assert(frame.totalAbsorb.alpha == 0.8 and compact.overflowAbsorb.bar.alpha == 0 and #objects == allocated)
hp, absorb, overflowing = secretNumber, secretNumber, secretBool
update(compact.overflowAbsorb.bar, frame.totalAbsorb, frame.overAbsorbGlow, "party1", compact.overflowAbsorb.normalAlpha)
assert(frame.totalAbsorb.alpha == secretBool and compact.overflowAbsorb.bar.value == secretNumber)
combat = false
compact.background, compact.powerBackground = Object(), Object()
restrictedState.background, restrictedState.powerBackground = Object(), Object()
env.compactStates, env.nativeTextStates = { [frame] = compact, [restrictedFrame] = restrictedState }, {}
env.RestorePartyPlayerFrameVisibility = function() end
env.RestoreTexture = function() end -- Asset restoration is separately tested with secret native textures.
env.RestoreCompactPartyText = function(_, state) assert(not state.partyHealthText, "Absorb fixture unexpectedly owns party text") end
local restore = assert(loadstring(Section("local function RestoreCompactFrames()", "local function RestoreCastBars()") .. "\nreturn RestoreCompactFrames"))
setfenv(restore, env); restore()()
assert(not compact.overflowAbsorb.bar.shown and frame.totalAbsorb.alpha == 0.8,
	"Disable path did not hide overlay and restore native texture alpha")
assert(healthFill:GetDrawLayer() == "BORDER", "Native health layer was altered")
assert(restrictedFrame.totalAbsorb.alpha == 1 and not restrictedState.overflowAbsorb.bar.shown,
	"Restricted-alpha frame failed to restore native default and hide addon overlay")
hp, absorb, overflowing = 1000, 300, true; styleCompact(frame, compact)
assert(compact.overflowAbsorb.bar.shown and compact.overflowAbsorb.bar.value == 300,
	"Re-enabling failed to reuse and show overflow overlay")
frame.level, frame.healthBar.level = 9, 9
styleCompact(frame, compact)
assert(compact.overflowAbsorb.bar:GetFrameLevel() == frame.healthBar:GetFrameLevel(), "Reused overlay retained an obsolete frame level")
assert(PaintOrder(shieldFill) > PaintOrder(healthFill) and PaintOrder(name, true) > PaintOrder(shieldFill),
	"Frame-level changes break health/shield/name ordering")
assert(PaintOrder(frame.myHealAbsorb) > PaintOrder(shieldFill), "Frame-level changes put damage shields above compact heal absorbs")
local messages = {}
env.NS = { Print = function(text) messages[#messages + 1] = text end }
env._G, env.CompactPartyFrameMember1 = env, frame
env.issecretvalue = function(value) return value == secretNumber or value == secretBool end
compact.overflowAbsorb.bar.value, compact.overflowAbsorb.bar.alpha = secretNumber, secretBool
local diagnostic = assert(loadstring(Section("function Feature:PrintAbsorbDiagnostics()", "function Feature:Enable()")))
setfenv(diagnostic, env); diagnostic(); feature:PrintAbsorbDiagnostics()
assert(#messages == 4 and messages[2]:find("fillLayer=BORDER/0", 1, true)
	and messages[3]:find("fillLayer=BORDER/5", 1, true) and messages[3]:find("value=secret", 1, true),
	"Read-only diagnostic cannot distinguish native/overlay layers or scrubs restricted data incorrectly")
assert(messages[3]:find("range=0..1000", 1, true) and messages[4]:find("absorb=300", 1, true),
	"Diagnostic omits actual native amount versus overlay range")
messages = {}; hp, absorb, overflowing = secretNumber, secretNumber, secretBool
feature:PrintAbsorbDiagnostics()
assert(messages[4]:find("absorb=secret", 1, true) and messages[4]:find("overflowShown=secret", 1, true),
	"Native diagnostic values/predicates were not redacted")
print("PASS absorbs: proportional full-health shield, non-overflow/native visibility, removal, opaque secret values/predicates, combat reuse, compact alpha preservation")
