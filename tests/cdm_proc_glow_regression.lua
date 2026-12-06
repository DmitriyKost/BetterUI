local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/Cooldowns/CooldownManager.lua")); local source = file:read("*a"); file:close()
local first = assert(source:find("local function SuppressProcTexture", 1, true))
local last = assert(source:find("local function EnsureTrackedBarRegions", first, true))
local prefix = source:sub(1, assert(source:find("local WINDWALKER_SPEC_ID", 1, true)) - 1)
local feature, reduced, callbacks, allocations, hookCount = { _enabled = true }, true, {}, 0, 0
local originalStart, originalLoop = { 0.8, 0.7, 0.6, 0.9 }, { 1, 0.9, 0.8, 0.7 }
local function Texture(parent, color)
	local texture = { parent = parent, color = color or { 1, 1, 1, 1 }, alpha = 1, shown = true, points = {} }
	function texture:GetVertexColor() return unpack(self.color) end
	function texture:SetVertexColor(...) self.color = { ... } end
	function texture:SetAtlas(atlas) self.atlas = atlas end
	function texture:SetBlendMode(mode) self.blend = mode end
	function texture:ClearAllPoints() self.points = {} end
	function texture:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function texture:Show() self.shown = true end
	function texture:Hide() self.shown = false end
	function texture:IsShown() return self.shown end
	function texture:SetShown(shown) self.shown = shown end
	function texture:IsVisible() return self.shown and self.parent.shown end
	return texture
end
local function Glow()
	local glow = { level = 4, shown = false }
	glow.ProcStartFlipbook = Texture(glow, originalStart)
	glow.ProcLoopFlipbook = Texture(glow, originalLoop)
	glow.ProcStartAnim = { Play = function() glow.ProcStartFlipbook.alpha = 1; glow.started = true end }
	glow.ProcLoop = { Play = function() glow.ProcLoopFlipbook.alpha = 1; glow.looped = true end }
	function glow:GetFrameLevel() return self.level end
	function glow:SetFrameLevel(level) self.level = level end
	function glow:CreateTexture()
		allocations = allocations + 1; self.steady = Texture(self); return self.steady
	end
	return glow
end
local function Item(parent)
	return { GetParent = function() return parent end, IsForbidden = function() return false end,
		Cooldown = { GetFrameLevel = function() return 10 end } }
end
local function Manager()
	return { ShowAlert = function(_, item)
		if not item.SpellActivationAlert then item.SpellActivationAlert = Glow() end
		local glow = item.SpellActivationAlert
		glow.shown = true
		glow.ProcStartAnim:Play()
		return "native result"
	end }
end
local env = setmetatable({
	Feature = feature,
	GeneralUtility = { _enabled = false },
	ReducedGlowEnabled = function() return reduced end,
	IsSecret = function(value) return type(value) == "table" and value.secret end,
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
	wipe = function(t) for key in pairs(t) do t[key] = nil end end,
	EssentialCooldownViewer = {}, UtilityCooldownViewer = {},
	hooksecurefunc = function(owner, method, callback)
		hookCount = hookCount + 1
		local original = owner[method]
		owner[method] = function(...)
			local result = original(...)
			callback(...)
			return result
		end
	end,
}, { __index = _G }); env._G = env
local eventFrame = { SetScript = function(self, _, callback) self.callback = callback end }
env.eventFrame = eventFrame
local eventStart = assert(source:find('eventFrame:SetScript("OnEvent"', last, true))
local body = prefix .. [[
local Feature = NS.Features.CooldownManager
local originalGlowStates = setmetatable({}, {__mode="k"})
local steadyProcGlows = setmetatable({}, {__mode="k"})
local procTextureVisibility = setmetatable({}, {__mode="k"})
]] .. source:sub(first, last - 1)
	.. source:sub(eventStart)
	.. "\nreturn InstallProcGlowHook, RestoreReducedGlows, RefreshReducedGlows, ApplyReducedGlow, DebugProcGlow"
local loader = assert(loadstring(body)); setfenv(loader, env)
local diagnostic = {}
local ns = { Features = { CooldownManager = feature }, Print = function(message) diagnostic[#diagnostic + 1] = message end }
local install, restore, refresh, apply, debugGlow = loader("BetterUI", ns)
assert(not install(), "Missing native manager did not fall back")
env.ActionButtonSpellAlertManager = Manager()
local manager = env.ActionButtonSpellAlertManager
local installed, fresh = install()
assert(installed and fresh and hookCount == 1)
assert(install() and hookCount == 1, "Repeated enable duplicated native proc hook")
local item = Item(env.EssentialCooldownViewer)
assert(manager:ShowAlert(item) == "native result")
local glow = item.SpellActivationAlert
local steady = glow.steady
assert(glow.started and steady and steady:IsVisible(), "First proc birth was not replaced synchronously")
assert(not glow.ProcStartFlipbook:IsShown() and not glow.ProcLoopFlipbook:IsShown(),
	"Native animated textures were tinted instead of hidden")
assert(glow.ProcStartFlipbook.color == originalStart and glow.ProcLoopFlipbook.color == originalLoop,
	"Native animation color was modified")
assert(steady.atlas == "UI-HUD-RotationHelper-ProcAltGlow" and steady.blend == "ADD"
	and steady.points[1][2] == item and steady.points[1][4] == -2
	and steady.points[2][4] == 2 and glow.level == 11, "Steady glow is not icon-local/above cooldown")
glow.ProcLoop:Play()
assert(glow.looped and glow.ProcLoopFlipbook.alpha == 1 and not glow.ProcLoopFlipbook:IsShown()
	and steady:IsVisible(), "Native alpha animation exposed flashing pixels")
glow.ProcStartFlipbook:Show(); glow.ProcLoopFlipbook:SetShown(true)
assert(not glow.ProcStartFlipbook:IsShown() and not glow.ProcLoopFlipbook:IsShown(),
	"Late native texture Show/SetShown exposed animation")
glow.shown = false
assert(not steady:IsVisible(), "Proc loss/release left a stale visible glow")
manager:ShowAlert(item)
assert(steady:IsVisible() and allocations == 1, "Reused alert allocated another texture")
eventFrame.callback(eventFrame, "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", { secret = true })
assert(#callbacks == 0, "Hooked proc still queued a broad scan")
local action, buff = Item({}), Item({})
manager:ShowAlert(action); manager:ShowAlert(buff)
assert(not action.SpellActivationAlert.steady and not buff.SpellActivationAlert.steady,
	"Non-CDM action/buff icons were modified")
local utility = Item(env.UtilityCooldownViewer); manager:ShowAlert(utility)
assert(utility.SpellActivationAlert.steady:IsVisible())
local forbidden = Item(env.EssentialCooldownViewer)
forbidden.IsForbidden = function() return true end
forbidden.GetParent = function() error("Forbidden frame queried") end
manager:ShowAlert(forbidden)
assert(not forbidden.SpellActivationAlert.steady)
local secret = { secret = true }
local unknown = Item(env.EssentialCooldownViewer); unknown.SpellActivationAlert = Glow()
unknown.SpellActivationAlert.ProcStartFlipbook.shown = secret
apply(unknown)
assert(not unknown.SpellActivationAlert.steady and unknown.SpellActivationAlert.ProcLoopFlipbook.color == originalLoop,
	"Unknown restoration visibility caused partial styling")
reduced = false
restore()
assert(not steady.shown and glow.level == 4 and glow.ProcStartFlipbook.color[1] == originalStart[1]
	and glow.ProcStartFlipbook.color[4] == originalStart[4]
	and glow.ProcLoopFlipbook.color[4] == originalLoop[4], "Disabling did not restore native proc art")
assert(glow.ProcStartFlipbook:IsShown() and glow.ProcLoopFlipbook:IsShown(), "Native visibility did not restore")
local cachedHooks = hookCount
local count = allocations; manager:ShowAlert(item)
assert(allocations == count and not steady.shown and glow.ProcStartFlipbook.color[4] == originalStart[4])
reduced = true; manager:ShowAlert(item)
assert(allocations == count and steady:IsVisible(), "Re-enable did not reuse static texture")
assert(hookCount == cachedHooks, "Re-enabling leaked native texture hooks")
glow.ProcLoopFlipbook:Hide()
feature._enabled = false; restore()
assert(not glow.ProcLoopFlipbook:IsShown(), "Restoration overwrote latest native visibility")
manager:ShowAlert(item)
assert(not steady.shown and allocations == count, "Disabled hook styled a native proc")
feature._enabled = true
local function Pool(items)
	return { EnumerateActive = function()
		local index = 0
		return function() index = index + 1; return items[index] end
	end }
end
env.EssentialCooldownViewer.itemFramePool = Pool({ item })
env.UtilityCooldownViewer.itemFramePool = Pool({ utility })
refresh()
assert(steady:IsVisible())
env.ActionButtonSpellAlertManager = Manager()
local late = Item(env.EssentialCooldownViewer)
env.ActionButtonSpellAlertManager:ShowAlert(late)
env.EssentialCooldownViewer.itemFramePool = Pool({ late })
eventFrame.callback(eventFrame, "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
assert(#callbacks == 1, "Late manager did not get deferred fallback")
feature._enabled = false; restore(); callbacks[1]()
assert(not late.SpellActivationAlert.steady, "Stale fallback styled while disabled")
feature._enabled = true
eventFrame.callback(eventFrame, "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
assert(#callbacks == 1, "Existing manager added another fallback scan")
env.ActionButtonSpellAlertManager:ShowAlert(late)
assert(late.SpellActivationAlert.steady:IsVisible())
assert(not source:sub(first, last - 1):find("SetScript", 1, true)
	and not source:sub(first, last - 1):find("NewTicker", 1, true), "Proc styling owns animation scripts/polling")
local squareLayouts = 0
ns.CooldownIconStyle = {
	IsSelected = function() return true end,
	GetGlowAnimation = function() return nil end,
	StopGlowAnimation = function() end,
	CreateGlow = function(_, owner)
		local border = Texture(owner); border.squareBorder = true; owner.steady = border; return border
	end,
	LayoutGlow = function(_, border, anchor)
		assert(border.squareBorder); squareLayouts = squareLayouts + 1
		border:ClearAllPoints(); border:SetPoint('TOPLEFT', anchor, 'TOPLEFT', 2, -2)
		border:SetPoint('BOTTOMRIGHT', anchor, 'BOTTOMRIGHT', -2, 2)
	end,
}
local squareItem = Item(env.EssentialCooldownViewer)
env.ActionButtonSpellAlertManager:ShowAlert(squareItem)
local square = squareItem.SpellActivationAlert.steady
assert(square.squareBorder and square:IsVisible() and square.atlas == nil and square.points[1][4] == 2)
squareItem.SpellActivationAlert.shown = false; assert(not square:IsVisible())
env.ActionButtonSpellAlertManager:ShowAlert(squareItem)
assert(squareItem.SpellActivationAlert.steady == square and squareLayouts == 2)
squareItem.GetBaseSpellID = function() return 119582 end
squareItem.GetAlpha = function() return secret end
env.EssentialCooldownViewer.itemFramePool = Pool({ squareItem })
debugGlow()
assert(diagnostic[1]:find('spell=119582', 1, true) and diagnostic[1]:find('alpha=secret', 1, true),
	'Read-only proc report lost the spell identity or tried to format private alpha')
print("PASS CDM steady proc: synchronous birth suppression, native visibility/loop timing, texture reuse, secret guards, restoration, late-manager fallback and action-bar isolation")
