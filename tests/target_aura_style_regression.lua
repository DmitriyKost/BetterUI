local rootPath = (arg[1] or '.') .. '/'
local combat, secret, timers, hooks, allocations = false, {}, {}, {}, 0
local unitAuras = { target = {}, focus = {} }
local function Object(parent, kind)
	local o = { parent = parent, kind = kind, alpha = 1, shown = true, level = 1, width = 180, children = {}, groups = {}, registrations = {} }
	allocations = allocations + 1
	if parent then parent.children[#parent.children + 1] = o end
	local function Check(self) assert(not self.forbidden, 'Access after secure renderer ownership transfer') end
	function o:IsForbidden() return self.forbidden == true end
	function o:SetSize(w, h) Check(self); self.width, self.height = w, h end
	function o:GetWidth() Check(self); return self.width end
	function o:GetEffectiveScale() Check(self); return 1 end
	function o:ClearAllPoints() Check(self); self.point = nil end
	function o:SetPoint(...) Check(self); self.point = { ... } end
	function o:SetAllPoints(target) Check(self); self.anchor = target end
	function o:SetHeight(value) Check(self); self.height = value end
	function o:SetWidth(value) Check(self); self.width = value end
	function o:Hide() Check(self); self.shown = false end
	function o:Show() Check(self); self.shown = true end
	function o:SetAlpha(value) Check(self); self.alpha = value end
	function o:GetAlpha() Check(self); return self.alpha end
	function o:GetFrameLevel() Check(self); return self.level end
	function o:SetFrameLevel(value) Check(self); self.level = value end
	function o:CreateTexture() Check(self); return Object(self, 'Texture') end
	function o:CreateFontString() Check(self); return Object(self, 'FontString') end
	function o:SetJustifyH(value) Check(self); self.justify = value end
	function o:SetColorTexture(...) Check(self); self.color = { ... } end
	function o:SetVertexColor(...) Check(self); self.vertex = { ... } end
	function o:SetBlendMode(value) Check(self); self.blend = value end
	function o:SetReverse(value) Check(self); self.reverse = value end
	function o:SetDrawEdge(value) Check(self); self.drawEdge = value end
	function o:SetDrawBling(value) Check(self); self.bling = value end
	function o:SetHideCountdownNumbers(value) Check(self); self.hideNumbers = value end
	function o:SetTooltipAnchorPoint(value) Check(self); self.tooltip = value end
	function o:EnableMouse(value) Check(self); self.mouse = value end
	function o:SetMouseMotionEnabled(value) Check(self); self.motion = value end
	function o:SetMouseClickEnabled(value) Check(self); self.clicks = value end
	function o:SetHitRectInsets(...) Check(self); self.hitInsets = { ... } end
	function o:SetIcon(value) Check(self); self.icon = value end
	function o:SetDurationCooldown(value) Check(self); self.cooldown = value end
	function o:SetApplicationCount(value) Check(self); self.count = value end
	function o:SetDurationText() error('Small unit-frame aura icons must not display numeric duration labels') end
	function o:AddDispelTypeTexture(texture, options) Check(self); self.registrations[#self.registrations + 1] = { texture, options } end
	function o:SetEnabled(value) Check(self); self.enabled = value end
	function o:SetUnit(value) Check(self); assert(type(value) == 'string'); self.unit = value end
	function o:UpdateAllAuras()
		self.fullRefreshes = (self.fullRefreshes or 0) + 1
		self.renderedAuras = unitAuras[self.unit]
	end
	function o:SetFlowLayoutAxis(value) Check(self); self.axis = value end
	function o:SetFlowLayoutAnchorPoint(value) Check(self); self.flowAnchor = value end
	function o:SetFlowLayoutGrowthDirection(x, y) Check(self); self.growth = { x, y } end
	function o:SetFlowLayoutMaximumLineSize(value) Check(self); self.lineWidth = value end
	function o:AddAuraGroup(key, filter, options) Check(self); self.groups[key] = { filter = filter, options = options } end
	function o:SetAuraGroupFilterString(key, filter) self.groups[key].filter = filter end
	function o:SetAuraGroupEnabled(key, value) self.groups[key].enabled = value end
	function o:SetAuraGroupMaxFrameCount(key, maximum) self.groups[key].options.maxFrameCount = maximum end
	function o:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetScript(_, fn) self.callback = fn end
	return o
end
local function Unit()
	local frame, native = Object(), Object()
	frame.native, frame.holder = native, Object()
	function frame:GetAuraContainer() return self.native end
	function frame:ConfigureAuraContainer() self.native:SetAlpha(1) end
	function frame:AnchorAuraContainer() end
	function native:GetMaxBuffs() return self.maxBuffs end
	function native:GetBuffFilterString() return self.buffFilter end
	-- Native forbidden aura tables must never be enumerated or queried.
	native.buffs, native.debuffs = secret, secret
	return frame
end
local target, focus = Unit(), Unit()
target.native.level, focus.native.level = 20, 20
local hostile = { target = false, focus = false }
focus.native.alpha = 0 -- Preserve an intentionally invisible native container.
local drivers, containers, loaded = {}, {}, false
local ns = { Features = {}, DB = { squareAuraIcons = true },
	CooldownIconStyle = { CreateGlow = function(_, parent, anchor, inset, forAura)
		assert(parent == anchor and inset == 0 and forAura == true, 'Aura glow depends on the separate CDM square toggle')
		local glow, halo, edges = Object(parent, 'Frame'), {}, {}
		glow.level = parent.level + 6
		for index = 1, 8 do halo[index] = Object(glow, 'Texture') end
		for index = 1, 4 do edges[index] = Object(glow, 'Texture') end
		return glow, halo, edges
	end },
	GetStyledUnitAuraAnchor = function(frame) return frame.holder end,
	AuraIconStyle = { Style = function(_, button, icon, owned, cooldown, count, duration)
		assert(owned and not button.forbidden and count and duration == nil)
		icon.crop, count.font = .08, 'white-outline'
	end },
}
local env = setmetatable({
	TargetFrame = target, FocusFrame = focus,
	UnitCanAttack = function(player, token) assert(player == 'player'); return hostile[token] end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end,
		NewTicker = function() error('Unexpected polling') end },
	C_UnitAuras = setmetatable({}, { __index = function() error('Addon queried aura data') end }),
	C_AddOns = { IsAddOnLoaded = function() return loaded, loaded end,
		LoadAddOn = function() assert(not combat); loaded = true; return true end },
	AnchorUtil = { FlowLayoutAxis = { Horizontal = 1 }, FlowDirection = { Right = 1, Down = 2, Up = 3 } },
	Enum = { CustomAuraButtonDispelTypeTextureStyle = { PreserveAsset = 3, CustomAsset = 4 },
		CustomAuraButtonDispelTypeStealableFilter = { Stealable = 1 } },
	PixelUtil = { GetPixelToUIUnitFactor = function() return .5 end },
	CreateColor = function(r, g, b) return { r = r, g = g, b = b } end,
	CreateFrame = function(kind, _, parent, template)
		local o = Object(parent, kind)
		if not parent then drivers[#drivers + 1] = o end
		if kind == 'AuraContainer' then assert(template == 'CustomAuraContainerTemplate'); containers[#containers + 1] = o end
		return o
	end,
	hooksecurefunc = function(object, method, fn)
		local old = object[method]; hooks[#hooks + 1] = method
		object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local load = assert(loadfile(rootPath .. 'Modules/Auras/TargetAuraStyle.lua')); setfenv(load, env); load('BetterUI', ns)
local feature = ns.TargetAuraStyle
local function Drain()
	for _ = 1, 6 do
		if #timers == 0 then return end
		local work = timers; timers = {}; for _, fn in ipairs(work) do fn() end
	end
	error('Refresh loop')
end
local before = allocations
feature:Disable(); assert(allocations == before and #hooks == 0 and #timers == 0)
combat = true; feature:Enable(); assert(#timers == 0 and #containers == 0)
combat = false; drivers[1].callback(drivers[1], 'PLAYER_REGEN_ENABLED'); Drain()
assert(#containers == 2 and target.native.alpha == 0 and focus.native.alpha == 0)
local blockers = {}
for index, owner in ipairs({ target, focus }) do
	for _, child in ipairs(owner.native.children) do
		if child.motion == true and child.clicks == false then blockers[index] = child end
	end
	assert(blockers[index] and blockers[index].anchor == owner.native
		and blockers[index].level > owner.native.level and containers[index].parent.level > blockers[index].level,
		'Invisible native aura buttons can receive motion/tooltip input above the replacement icons')
end
for index, token in ipairs({ 'target', 'focus' }) do
	local container = containers[index]
	assert(container.enabled and container.unit == token and container.lineWidth == 180)
	assert(container.groups.buffs.filter == 'HELPFUL' and container.groups.buffs.options.maxFrameCount == 32)
	assert(container.groups.debuffs.filter == 'HARMFUL|INCLUDE_NAME_PLATE_ONLY' and container.groups.debuffs.options.maxFrameCount == 16)
	assert(container.parent.point[2] == (index == 1 and target or focus).holder)
	assert(container.parent.point[5] == -32, 'Auras overlap the styled cast-bar row')
	assert(not container.groups.importantBuffs.enabled and not container.groups.dispellableBuffs.enabled,
		'Friendly targets inherited hostile priority groups')
	assert(not container.groups.importantDebuffs.enabled and not container.groups.crowdControlDebuffs.enabled)
	for _, groupKey in ipairs({ 'importantBuffs', 'dispellableBuffs', 'buffs', 'debuffs', 'importantDebuffs', 'crowdControlDebuffs' }) do
		local group = container.groups[groupKey]
		combat = true -- First incoming aura may be created during combat.
		local button = Object(container)
		group.options.initializeFrame(button)
		local expectedSize = (groupKey == 'importantBuffs' or groupKey == 'dispellableBuffs') and 28 or 21
		assert(button.width == expectedSize and button.height == expectedSize
			and group.options.layout.elementWidth == expectedSize and group.options.layout.elementHeight == expectedSize)
		assert(button.hitInsets and button.hitInsets[1] == 0 and button.hitInsets[2] == 0
			and button.hitInsets[3] == 0 and button.hitInsets[4] == 0, 'Aura hitbox does not match displayed size')
		assert(button.icon.crop == .08 and button.count.font == 'white-outline' and button.duration == nil)
		assert(button.cooldown.hideNumbers and button.cooldown.reverse and button.tooltip == 'ANCHOR_BOTTOMLEFT')
		if groupKey == 'importantBuffs' or groupKey == 'dispellableBuffs' then
			assert(#button.registrations == 12, 'Removable enemy buffs do not use the shared eight-piece halo and four gold edges')
			local glow = button.children[#button.children]
			assert(button.count.parent:GetFrameLevel() > glow:GetFrameLevel(), 'Aura glow covers stack text')
			for _, registration in ipairs(button.registrations) do
				local options = registration[2]
				assert(options.style == 3 and options.showWhenHelpful and not options.showWhenHarmful
					and not options.showWithoutDispelType and not options.stealableFilter)
				assert(options.customDispelColorMap.Magic.r == 1 and options.customDispelColorMap.Magic.g == .82
					and options.customDispelColorMap.Enrage.b == .2,
					'Purge/soothe glow lost the common gold styling or requires spellsteal')
			end
		elseif groupKey == 'buffs' then
			assert(#button.registrations == 2)
			assert(button.registrations[1][2].stealableFilter == 1 and button.registrations[1][2].customDispelAssetMap.Magic)
			assert(button.registrations[2][2].customDispelAssetMap.Enrage, 'Missing native enrage indicator')
		else
			assert(#button.registrations == 4)
			for _, entry in ipairs(button.registrations) do
				assert(entry[2].style == 3 and entry[2].showWhenHarmful and not entry[2].showWhenHelpful)
			end
		end
		button.forbidden = true
		button.icon.forbidden, button.count.forbidden, button.cooldown.forbidden = true, true, true
		combat = false
	end
end
-- Reactivity uses native configuration only, including in combat. The addon
-- environment throws on every aura getter, and previously exported regions
-- have already been made forbidden above.
before = allocations
combat = true; hostile.target = true
drivers[1].callback(drivers[1], 'PLAYER_TARGET_CHANGED')
assert(allocations == before and #timers == 0, 'Reaction changes rebuilt frames or queued unsafe geometry in combat')
local groups = containers[1].groups
assert(groups.importantBuffs.enabled and groups.dispellableBuffs.enabled)
assert(groups.importantBuffs.filter == 'HELPFUL|IMPORTANT')
assert(groups.dispellableBuffs.filter == 'HELPFUL|DISPELLABLE|!IMPORTANT')
assert(groups.buffs.filter == 'HELPFUL|!IMPORTANT|!DISPELLABLE')
assert(containers[2].groups.buffs.filter == 'HELPFUL' and not containers[2].groups.importantBuffs.enabled)
-- Model native filter conjunctions over public test data, not an addon-side
-- filter callback. Important+dispellable must never duplicate an aura.
local function Matches(filter, aura)
	for component in filter:gmatch('[^|]+') do
		local negate = component:sub(1, 1) == '!'
		local key = negate and component:sub(2) or component
		local value = key == 'INCLUDE_NAME_PLATE_ONLY' or aura[key] == true
		if value == negate then return false end
	end
	return true
end
for _, aura in ipairs({
	{ HELPFUL = true, IMPORTANT = true, DISPELLABLE = true },
	{ HELPFUL = true, IMPORTANT = true }, { HELPFUL = true, DISPELLABLE = true }, { HELPFUL = true },
}) do
	local accepted, size = 0
	for _, key in ipairs({ 'importantBuffs', 'dispellableBuffs', 'buffs' }) do
		if groups[key].enabled and Matches(groups[key].filter, aura) then
			accepted = accepted + 1; size = groups[key].options.layout.elementWidth
		end
	end
	assert(accepted == 1 and size == ((aura.IMPORTANT or aura.DISPELLABLE) and 28 or 21),
		'Enemy buff priority partitions duplicate/drop auras or select the wrong size')
end
for _, case in ipairs({
	{ aura = { HARMFUL = true, PLAYER = true }, expected = 1 },
	{ aura = { HARMFUL = true, PLAYER = true, IMPORTANT = true, CROWD_CONTROL = true }, expected = 1 },
	{ aura = { HARMFUL = true, IMPORTANT = true }, expected = 1 },
	{ aura = { HARMFUL = true, CROWD_CONTROL = true }, expected = 1 },
	{ aura = { HARMFUL = true, IMPORTANT = true, CROWD_CONTROL = true }, expected = 1 },
	{ aura = { HARMFUL = true }, expected = 0 },
	{ aura = { HELPFUL = true, IMPORTANT = true }, expected = 0 },
}) do
	local accepted = 0
	for _, key in ipairs({ 'debuffs', 'importantDebuffs', 'crowdControlDebuffs' }) do
		local group = groups[key]
		if group.enabled and Matches(group.filter, case.aura) then
			accepted = accepted + 1
			assert(group.options.layout.elementWidth == 21, 'Debuff filtering enlarged player/teammate effects')
		end
	end
	assert(accepted == case.expected, 'Own/important/CC partitions duplicated or hid relevant debuffs, or admitted ordinary effects from others')
end
hostile.target = false
drivers[1].callback(drivers[1], 'UNIT_FACTION', 'target')
assert(not groups.importantBuffs.enabled and not groups.dispellableBuffs.enabled and groups.buffs.filter == 'HELPFUL')
assert(groups.debuffs.filter == 'HARMFUL|INCLUDE_NAME_PLATE_ONLY'
	and not groups.importantDebuffs.enabled and not groups.crowdControlDebuffs.enabled,
	'Friendly target retained hostile debuff filtering')
hostile.focus = true; drivers[1].callback(drivers[1], 'PLAYER_FOCUS_CHANGED')
assert(containers[2].groups.importantBuffs.enabled and containers[1].groups.buffs.filter == 'HELPFUL')
hostile.focus = secret; drivers[1].callback(drivers[1], 'UNIT_FLAGS', 'focus')
assert(not containers[2].groups.importantBuffs.enabled and containers[2].groups.buffs.filter == 'HELPFUL',
	'Unknown reaction was inspected or hid ordinary buffs')
-- The string token stays "target"/"focus" when its GUID changes. No UNIT_AURA
-- or filter mutation is guaranteed for an empty replacement unit. Like the
-- native TargetFrame, our owner must explicitly request a native rebuild.
for index, token in ipairs({ 'target', 'focus' }) do
	hostile[token] = true
	local event = token == 'target' and 'PLAYER_TARGET_CHANGED' or 'PLAYER_FOCUS_CHANGED'
	local container = containers[index]
	local other = containers[index == 1 and 2 or 1]
	local otherRefreshes = other.fullRefreshes or 0
	unitAuras[token] = { 'important-buff-from-previous-unit' }
	drivers[1].callback(drivers[1], event)
	assert(container.renderedAuras and #container.renderedAuras == 1, 'Unit change did not request native aura rendering')
	unitAuras[token] = {}
	drivers[1].callback(drivers[1], event)
	assert(#container.renderedAuras == 0, 'Old aura icon survived an equally hostile replacement unit with no auras')
	drivers[1].callback(drivers[1], event) -- Clearing target/focus is empty too.
	assert(#container.renderedAuras == 0 and (other.fullRefreshes or 0) == otherRefreshes,
		'Empty target retained icons or refreshed an unrelated unit')
	hostile[token] = false
	drivers[1].callback(drivers[1], 'UNIT_FACTION', token)
end
combat = false
before = allocations
target.native.maxBuffs, target.native.buffFilter = 0, 'HELPFUL|PLAYER'
target:ConfigureAuraContainer(); Drain()
assert(containers[1].groups.buffs.filter == 'HELPFUL|PLAYER' and containers[1].groups.buffs.options.maxFrameCount == 0,
	'Ignored native public filter/limit configuration')
assert(containers[1].groups.importantBuffs.filter == 'HELPFUL|PLAYER|IMPORTANT'
	and containers[1].groups.dispellableBuffs.filter == 'HELPFUL|PLAYER|DISPELLABLE|!IMPORTANT'
	and containers[1].groups.importantBuffs.options.maxFrameCount == 0
	and containers[1].groups.dispellableBuffs.options.maxFrameCount == 0,
	'Priority groups ignored the native base filter or continued showing when buffs were disabled')
for _ = 1, 20 do target:ConfigureAuraContainer() end
assert(target.native.alpha == 0 and #timers == 1); Drain(); assert(allocations == before, 'Rebuilt renderer pools on native refresh')
combat = true; target:ConfigureAuraContainer(); assert(target.native.alpha == 0 and #timers == 0)
feature:Disable(); assert(containers[1].enabled)
combat = false; drivers[1].callback(drivers[1], 'PLAYER_REGEN_ENABLED'); Drain()
assert(not containers[1].enabled and not containers[1].parent.shown and target.native.alpha == 1 and focus.native.alpha == 0)
assert(not blockers[1].shown and not blockers[2].shown, 'Disabling left native tooltip input blocked')
before = allocations; target:ConfigureAuraContainer(); assert(#timers == 0)
feature:Enable(); Drain(); assert(allocations == before)
assert(blockers[1].shown and blockers[2].shown, 'Re-enabling did not restore input isolation')
focus.buffsOnTop = true; focus:AnchorAuraContainer(); Drain()
assert(containers[2].flowAnchor == 'BOTTOMLEFT' and containers[2].growth[2] == 3)
print('PASS Target/Focus auras: 28px important/dispellable hostile buffs, 21px ordinary/friendly/debuffs, exclusive native filters, combat reaction updates, secure ownership, indicators and native restoration')
