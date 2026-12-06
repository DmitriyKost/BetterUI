local root = (arg[1] or '.') .. '/'
local combat, allocations, callbacks, secret, hookCount = false, 0, {}, {}, 0
local function Object(parent)
	local o = { parent = parent, children = {}, masks = {}, points = {}, scale = 1, alpha = .7 }
	allocations = allocations + 1
	if parent then parent.children[#parent.children + 1] = o end
	function o:IsForbidden() return self.forbidden end
	function o:IsShown() return self.shown ~= false end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(value) self.shown = value end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetAlphaFromBoolean(value, yes, no) self.alpha = value and yes or no end
	function o:GetEffectiveScale() assert(not self.forbidden); return self.scale end
	function o:GetChildren() assert(not self.forbidden); return unpack(self.children) end
	function o:GetNumMaskTextures() assert(not self.forbidden); return #self.masks end
	function o:GetMaskTexture(index) return self.masks[index] end
	function o:RemoveMaskTexture(mask)
		assert(not combat and not self.forbidden)
		for i, entry in ipairs(self.masks) do if entry == mask then table.remove(self.masks, i); return end end
	end
	function o:SetTexCoord(...) assert(not combat and not self.forbidden); self.coords = { ... } end
	function o:CreateTexture(_, layer, _, sublevel)
		assert(not combat and not self.forbidden)
		local child = Object(self); child.layer, child.sublevel = layer, sublevel; return child
	end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetTexture(value) self.texture = value end
	function o:SetVertexColor(...) self.vertex = { ... } end
	function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function o:ClearAllPoints() self.points = {} end
	function o:SetAllPoints(target) self.anchor = target end
	function o:SetHeight(value) self.height = value end
	function o:SetWidth(value) self.width = value end
	function o:SetSwipeTexture(value) self.swipe = value end
	function o:SetEdgeTexture(value, r, g, b, a) self.edge, self.edgeAlpha = value, a end
	function o:SetDrawBling(value) self.bling = value end
	function o:RegisterEvent(key) self.events[key] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetScript(_, fn) self.callback = fn end
	return o
end
local function Aura(parent)
	local button = Object(parent)
	button.Icon, button.Cooldown = Object(button), Object(button)
	button.Icon.masks = { Object() }
	button.DispelBorder = { color = 'native poison/curse/bleed tint', alpha = .8, shown = true }
	button.StealableBorder = { color = 'native enrage/stealable glow', alpha = 1, shown = true }
	button.Count = { value = secret }
	button.TempEnchantBorder = Object(button)
	return button
end
local buffs, debuffs, target, driver = Object(), Object(), Object()
local buff, debuff = Aura(buffs), Aura(debuffs)
local function Text()
	local text = { alpha = .75, shown = true }
	function text:SetFont(file, size, flags) self.file, self.size, self.flags = file, size, flags end
	function text:SetFontObject() end
	function text:SetTextHeight(size) self.size = size end
	function text:SetTextColor(...) self.color = { ... } end
	function text:SetVertexColor(...) self.vertex = { ... } end
	function text:SetShadowOffset(...) self.shadow = { ... } end
	return text
end
buff.Duration, buff.Count = Text(), Text()
buff.Count.value = secret
buffs.auraFrames, debuffs.auraFrames = { buff }, { debuff }
local targetAuras = Object()
target.TargetFrameContent = { TargetFrameContentContextual = { Auras = targetAuras } }
local targetBuff = Aura(targetAuras)
local legacyTargetBuff = Aura()
local party, partyMember = Object(), Object()
party.children = { partyMember }
local forbiddenArray = setmetatable({}, { __index = function()
	error('Attempted to index an aura table inaccessible while tainted')
end })
partyMember.buffs, partyMember.debuffs = forbiddenArray, forbiddenArray
partyMember.AuraFrameContainer = Object(partyMember)
local publicPartyAura = Aura(partyMember.AuraFrameContainer)
local forbidden = Object(targetAuras); forbidden.forbidden = true
local forbiddenAura = Aura(forbidden); forbiddenAura.forbidden = true
local ns = { DB = { squareAuraIcons = false }, Features = {} }
local env = setmetatable({
	BuffFrame = buffs, DebuffFrame = debuffs, TargetFrame = target,
	TargetFrameBuff1 = legacyTargetBuff,
	PartyFrame = party,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	PixelUtil = { GetPixelToUIUnitFactor = function() return .5 end },
	SystemFont_NamePlateCastBar = { GetFont = function() return 'usual-font.ttf' end },
	CreateFrame = function() driver = Object(); driver.events = {}; return driver end,
	hooksecurefunc = function(object, method, fn)
		hookCount = hookCount + 1
		local old = object[method]
		object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
	-- Lua 5.1's C ipairs does not honor __index; explicitly model the client's
	-- forbidden table access so the reported party-frame failure is reproduced.
	ipairs = function(value)
		if value == forbiddenArray then error('Attempted to iterate forbidden party aura table') end
		return ipairs(value)
	end,
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end,
		NewTicker = function() error('Aura styling must not poll') end },
	C_UnitAuras = setmetatable({}, { __index = function() error('Aura styling queried restricted aura data') end }),
}, { __index = _G }); env._G = env
local load = assert(loadfile(root .. 'Modules/Auras/SquareAuraIcons.lua')); setfenv(load, env); load('BetterUI', ns)
local feature = ns.Features.SquareAuraIcons
local function Drain()
	for _ = 1, 5 do
		if #callbacks == 0 then return end
		local work = callbacks; callbacks = {}; for _, fn in ipairs(work) do fn() end
	end
	error('Styling loop')
end
local before = allocations
feature:Disable(); feature:Style(buff, buff.Icon)
assert(allocations == before and #buff.Icon.masks == 1 and not next(driver.events))
ns.DB.squareAuraIcons = true; feature:Enable(); Drain()
for _, button in ipairs({ buff, debuff, targetBuff, legacyTargetBuff, publicPartyAura }) do
	assert(#button.Icon.masks == 0 and button.Icon.coords[1] == .08 and button.Icon.coords[2] == .92)
	assert(button.Cooldown.anchor == button.Icon and button.Cooldown.edgeAlpha == 0)
	assert(button.DispelBorder.shown and button.DispelBorder.alpha == .8 and button.DispelBorder.color == 'native poison/curse/bleed tint')
	assert(button.StealableBorder.shown and button.StealableBorder.alpha == 1 and button.Count.value == secret)
	local count = 0
	for _, child in ipairs(button.children) do
		if child.color and child.color[1] == 0 then
			assert(child.layer == 'ARTWORK' and child.sublevel == 7 and child.color[4] == 1)
			assert(child.height == 2 or child.width == 2)
			assert(child.points[1][2] == button.Icon, 'Border was anchored to 40px aura frame instead of 30px icon')
			count = count + 1
		end
	end
	assert(count == 4)
end
assert(buff.TempEnchantBorder.alpha == 0, 'Weapon coating retained its rounded bitmap')
local purple = {}
for _, child in ipairs(buff.children) do
	if child.color and child.color[1] == .7 then purple[#purple + 1] = child end
end
assert(#purple == 4, 'Weapon coating does not use four straight purple edges')
buff.TempEnchantBorder:Hide()
for _, edge in ipairs(purple) do assert(edge.alpha == 0) end
buff.TempEnchantBorder:Show(); buff.TempEnchantBorder:SetAlpha(1)
assert(buff.TempEnchantBorder.alpha == 0, 'Native refresh restored the rounded coating bitmap')
for _, edge in ipairs(purple) do assert(edge.alpha == 1 and edge.layer == 'OVERLAY') end
for _, text in ipairs({ buff.Duration, buff.Count }) do
	assert(text.file == 'usual-font.ttf' and text.flags == 'OUTLINE' and text.size == 12)
	assert(text.color[1] == 1 and text.color[2] == 1 and text.color[3] == 1 and text.alpha == .75)
	text:SetVertexColor(1, .5, 0, 1); text:SetTextColor(1, 1, 0, 1)
	assert(text.vertex[2] == 1 and text.vertex[3] == 1 and text.color[3] == 1,
		'Native duration refresh restored yellow font colors')
end
assert(#forbiddenAura.Icon.masks == 1, 'Touched private/forbidden aura descendants')
before = allocations
buff.Icon:SetTexCoord(0, 1, 0, 1); Drain()
assert(buff.Icon.coords[1] == .08 and allocations == before, 'Native pooled reuse leaked borders or undid crop')
combat = true
driver.callback(driver, 'UNIT_AURA'); assert(#callbacks == 0 and allocations == before)
combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain(); assert(allocations == before)
local owned = Aura(); local hooks = hookCount
feature:Style(owned, owned.Icon, true, owned.Cooldown)
assert(hookCount == hooks, 'Added permanent hooks to aura art about to become forbidden')
owned.forbidden, owned.Icon.forbidden, owned.Cooldown.forbidden = true, true, true
feature:Style(owned, owned.Icon, true, owned.Cooldown)
feature:Disable(); assert(not next(driver.events))
print('PASS square auras: crop/black icon-bounds borders, native dispel and stealable layers unchanged, pooled reuse, forbidden isolation, pre-export ownership, combat deferral and disabled startup')
