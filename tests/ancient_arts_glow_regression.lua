local root = (arg[1] or '.') .. '/'
local function Read(path) local f = assert(io.open(root .. path)); local s = f:read('*a'); f:close(); return s end
local source = Read('Modules/Cooldowns/CooldownManager.lua')
local function Section(first, last)
	local begin = assert(source:find(first, 1, true)); return source:sub(begin, assert(source:find(last, begin + #first, true)) - 1)
end
local combat, present, spec, secret, square = false, false, 261, {}, true
local objects, callbacks = {}, {}
local function Object(parent)
	local o = { parent = parent, level = parent and parent.level + 1 or 1, shown = true, alpha = 1, points = {} }; objects[#objects + 1] = o
	function o:IsForbidden() return self.forbidden == true end
	function o:IsProtected() return self.protected == true end
	function o:GetFrameLevel() assert(not self.forbidden); return self.level end
	function o:EnableMouse() end
	function o:SetSize() assert(not combat) end
	function o:SetAlpha(value) assert(not self.forbidden); self.alpha = value end
	function o:SetAllPoints() assert(not self.forbidden) end
	function o:CreateTexture() assert(not self.forbidden); return Object(self) end
	function o:SetAtlas(value) self.atlas = value end
	function o:SetBlendMode() end
	function o:SetParent(value) assert(not self.protected or not combat); self.parent = value end
	function o:ClearAllPoints() assert(not self.protected or not combat); self.points = {} end
	function o:SetPoint(...) assert(not self.protected or not combat); self.points[#self.points + 1] = { ... } end
	function o:SetFrameLevel(value) assert(not self.protected or not combat); self.level = value end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetEnabled(value) assert(not combat); self.enabled = value end
	function o:SetUnit(value) assert(not combat and value == 'player') end
	function o:AddAuraSlot(_, filter, options)
		assert(not combat and filter == 'HELPFUL' and options.candidateFilters.includeSpellIDs[1269163])
		assert(not options.candidateFilters.includeSpellIDs[1268939], 'Talent selection was mistaken for the proc aura')
		self.options = options
	end
	function o:GetBaseSpellID() return self.spell end
	function o:GetCooldownID() return self.id end
	function o:GetCooldownInfo() return self.info end
	function o:SetCooldownID(value) self.id = value end
	function o:ClearCooldownID() self.id = nil end
	function o:CreateAnimationGroup() error('Persistent Apex glow must not pulse') end
	return o
end
local db = { cooldownManagerAncientArtsGlow = true }
local ns = { CooldownIconStyle = {
	IsSelected = function() return square end,
	CreateGlow = function(_, button, host, inset)
		assert(inset == 0 and host); if not square then return nil end
		button.glow = true; return Object(button)
	end,
} }
local env = setmetatable({ NS = ns, Feature = { _enabled = true },
	ANCIENT_ARTS_AURAS = { [1269163] = true, [1268939] = true }, ancientArtsCooldownIDs = {},
	ancientArtsHookedItems = setmetatable({}, { __mode = 'k' }), OPPORTUNITY_AURAS = {}, opportunityCooldownIDs = {},
	IsSecret = function(value) return value == secret end,
	GetDB = function() return db end, UnitClassBase = function() return 'ROGUE' end,
	GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end, LoadAuraContainer = function() assert(not combat); return true end,
	UIParent = Object(), CreateFrame = function(_, _, parent) assert(not combat); return Object(parent) end,
	hooksecurefunc = function(owner, method, fn)
		local old = owner[method]; owner[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(Section('local function IsOpportunityItem(', 'local function DetachOpportunityGlow()')
	.. Section('local function IsAncientArtsItem(', 'local function ScanCooldownManager()')
	.. Section('local function AncientArtsGlowEnabled()', 'local function BloodlustTrackerEnabled()')
	.. '\nreturn { match=IsAncientArtsItem, attach=AttachAncientArtsGlow, detach=DetachAncientArtsGlow, prepare=EnsureAncientArtsGlow, enabled=AncientArtsGlowEnabled }'))
setfenv(loader, env); local glow = loader()
assert(glow.enabled())
glow.prepare(); local state = env.ancientArtsOverlay
assert(state and state.host.alpha == 0 and state.container.enabled, 'Precombat preparation exposed an untracked glow')
local icon = Object(); icon.spell, icon.id = 1269163, 100
assert(glow.match(icon)); glow.attach(icon)
assert(state.host.parent == icon and state.host.points[1][4] == 2 and state.host.alpha == 1)
local function NativeAura(active)
	present = active
	if active and not state.container.button then
		local button = Object(state.container); state.container.options.initializeFrame(button)
		button.forbidden = true; state.container.button = button
	end
	if state.container.button then state.container.button.shown = present and state.container.enabled end
end
combat = true; NativeAura(true)
assert(state.container.button.shown and state.container.button.glow)
icon.spell, icon.info = secret, secret
assert(glow.match(icon), 'Private proc identity discarded its verified CDM cooldownID')
local count = #objects; glow.attach(icon); assert(#objects == count)
icon:ClearCooldownID(); assert(state.host.alpha == 0, 'Cleared pool identity retained the glow')
icon.spell, icon.info, icon.id = 999, nil, 100
icon:SetCooldownID(100); assert(not glow.match(icon))
local second = Object(); second.spell, second.id = 1268939, 200
glow.attach(second); assert(state.host.parent == second and state.host.alpha == 1,
	'First combat acquisition could not bind the prebuilt unprotected host')
NativeAura(false); assert(not state.container.button.shown, 'Consumed Apex retained its halo')
NativeAura(true)
local bar = Object(); bar.Bar, bar.Icon = {}, Object(bar); bar.spell, bar.id = 1269163, 300
bar.Icon.protected = true; glow.attach(bar); assert(state.host.alpha == 0, 'Combat moved a protected anchor')
bar.Icon.protected = false; glow.attach(bar)
assert(state.host.parent == bar.Icon and state.host.points[1][4] == 1.5)
glow.detach(); assert(state.host.alpha == 0 and state.container.enabled)
combat = false; glow.detach(); assert(not state.container.enabled and not state.host.shown)
spec = 260; assert(not glow.enabled()); spec = 261
db.cooldownManagerAncientArtsGlow = false; assert(not glow.enabled())
-- A fresh rounded-mode lifetime uses the ordinary native gold artwork.
square = false; env.ancientArtsOverlay = nil; glow.prepare(); state = env.ancientArtsOverlay
local rounded = Object(); rounded.spell, rounded.id = 1269163, 400
glow.attach(rounded); NativeAura(true)
assert(state.host.points[1][4] == -2 and state.container.button.shown)
glow.detach()
assert(source:find('if ancientArtsGlowEnabled then AttachAncientArtsGlow(ancientArtsItem) end', 1, true))
assert(Read('Core/Settings.lua'):find('cooldownManagerAncientArtsGlow', 1, true))
print('PASS Ancient Arts: actual proc filter, native presence/consumption, steady shared glow, precombat preparation/first-combat binding, private identity cache, pool cleanup, icon/bar geometry and protected deferral')
