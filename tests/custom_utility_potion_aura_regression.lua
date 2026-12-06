local root = (arg[1] or '.') .. '/'
local objects, containers, active = {}, {}, {}
local combat, loaded = false, false
local square = arg[2] ~= 'rounded'
local secret = {}
local function Object(parent)
	local o = { parent = parent, level = parent and parent.level + 1 or 1, scripts = {}, events = {}, alpha = 1, shown = true }
	objects[#objects + 1] = o
	local function Access(self) assert(not self.forbidden, 'Touched exported aura region') end
	function o:SetScript(event, fn) assert(event ~= 'OnUpdate'); self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetAllPoints(anchor) Access(self); self.allPoints = anchor end
	function o:ClearAllPoints() Access(self); self.allPoints = nil end
	function o:EnableMouse() Access(self) end
	function o:SetPoint(...) Access(self); self.point = { ... } end
	function o:GetFrameLevel() Access(self); return self.level end
	function o:SetFrameLevel(level) Access(self); self.level = level end
	function o:CreateTexture(_, layer)
		Access(self); local texture = Object(self)
		self.textures = self.textures or {}; self.textures[layer] = texture
		return texture
	end
	function o:CreateMaskTexture() Access(self); return Object(self) end
	function o:CreateFontString() Access(self); return Object(self) end
	function o:SetAlpha(value) Access(self); self.alpha = value end
	function o:Show() Access(self); self.shown = true end
	function o:SetIcon(icon) self.icon = icon; icon.forbidden = true end
	function o:SetDurationCooldown(cd) self.cooldown = cd; cd.forbidden = true end
	function o:SetDurationText(text, options) self.durationText = text; self.durationOptions = options; text.forbidden = true end
	function o:SetApplicationCount(text, options) self.count = text; self.countOptions = options; text.forbidden = true end
	function o:Render()
		for _, slot in pairs(self.slots or {}) do
			local aura
			for id in pairs(slot.filter) do if active[id] then aura = active[id]; break end end
			slot.button.shown = self.enabled and aura ~= nil
			if slot.button.shown then
				slot.button.icon.value = aura.icon
				if slot.button.cooldown then slot.button.cooldown.value = aura.duration end
				if slot.button.durationText then slot.button.durationText.value = aura.duration end
				if slot.button.count then slot.button.count.value = aura.stacks end
			end
		end
	end
	function o:SetEnabled(value) assert(not combat); self.enabled = value; self:Render() end
	function o:SetUnit(unit) assert(not combat and unit == 'player'); self.unit = unit end
	function o:SetAuraSlotCandidateFilters(key, options) assert(not combat); self.slots[key].filter = options.includeSpellIDs end
	function o:AddAuraSlot(key, _, options)
		self.slots = self.slots or {}
		local button = Object(self); self.slots[key] = { button = button, filter = options.candidateFilters.includeSpellIDs }
		options.initializeFrame(button)
	end
	return setmetatable(o, { __index = function(_, method)
		if method:match('^Set') or method == 'AddMaskTexture' then
			return function(self, ...) Access(self); self[method .. 'Args'] = { ... } end
		end
	end })
end
local styled = 0
local ns = { CooldownIconStyle = {
	IsSelected = function() return square end,
	StyleOwned = function(_, button, icon, mask, overlay, inset, initializing, borderLevelOffset)
		assert(not icon.forbidden and initializing and inset == 2)
		if square then icon.inset = inset; button.borderLevel = button.level + (borderLevelOffset or 4) end
		styled = styled + 1
	end,
	StyleCooldown = function(_, cd, icon, native, initializing, offset)
		assert(not cd.forbidden and not icon.forbidden and initializing and offset == 8)
		if square then cd:SetAllPoints(icon) end
		cd.textLevel = cd.level + offset
	end,
} }
local env = setmetatable({
	CreateFrame = function(kind, _, parent)
		assert(not combat, 'Aura overlay allocated in combat'); local o = Object(parent)
		if kind == 'AuraContainer' then containers[#containers + 1] = o end
		return o
	end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	C_AddOns = { IsAddOnLoaded = function() return false, loaded end, LoadAddOn = function(name) assert(name == 'Blizzard_AuraContainer'); loaded = true end },
	C_Item = { GetItemSpell = function(id) return 'Potion', id == 1 and 1295132 or id == 2 and 1236998 or (id == 241308 or id == 241309) and 1236616 or secret end },
	C_UnitAuras = setmetatable({}, { __index = function() error('Aura data queried by addon') end }),
	C_StringUtil = { CreateNumericRuleFormatter = function() return { rules = {}, AddBreakpoint = function(self, rule) self.rules[#self.rules + 1] = rule end } end },
	Enum = { NumericRuleFormatRounding = { Up = 1 } },
}, { __index = _G })
local fn = assert(loadfile(root .. 'Modules/Cooldowns/CustomUtilityPotionAura.lua')); setfenv(fn, env); fn('BetterUI', ns)
local driver, api = objects[1], ns.CustomUtilityPotionAura
local slot = { frame = Object(), entry = { kind = 'category', id = 4 } }
api:Apply(slot)
local container = assert(containers[1]); local potion, gleam = container.slots.potion.button, container.slots.gleam.button
assert(container.enabled and container.unit == 'player' and not potion.shown and not gleam.shown)
assert(styled == 2, 'Fresh native potion buttons bypassed shared square-icon styling')
assert(not gleam.cooldown and not gleam.durationText, 'Untimed Lustrous Gleam must not supply countdown or sweep')
assert(gleam.level > potion.level and potion.cooldown.level > gleam.level
	and potion.cooldown.level < gleam.level + 4, 'Parent sweep must be above Gleam artwork, below its border')
assert(container.parent.level > slot.frame.level + 40 and potion.durationText.parent.level > gleam.level
	and gleam.count.parent.level > potion.durationText.parent.level,
	'Parent timer must survive Gleam artwork while stacks remain on the foreground')
if square then
	assert(potion.borderLevel > potion.cooldown.level and potion.borderLevel < potion.durationText.parent.level,
		'Potions without Gleam have their border covered by the raised sweep')
end
for _, button in ipairs({ potion, gleam }) do
	local backing = button.textures.BACKGROUND
	assert(backing.allPoints == button.icon, 'Opaque backing extends outside the inset icon, adding a second black border')
	if square then assert(not backing.AddMaskTextureArgs)
	else assert(backing.AddMaskTextureArgs and backing.AddMaskTextureArgs[1] == button.icon.AddMaskTextureArgs[1],
		'Rounded backing has square black corners outside the native icon mask') end
	if button.cooldown then
	local area = button.cooldown.parent
	assert(area.allPoints == button.icon and area.SetClipsChildrenArgs[1] == true and button.cooldown.allPoints == area,
		'Active sweep is not clipped to the visible icon in both styling modes')
	assert(button.cooldown.SetSwipeColorArgs[1] == 1 and button.cooldown.SetSwipeColorArgs[2] == .82
		and button.cooldown.SetSwipeColorArgs[3] == .15 and button.cooldown.SetSwipeColorArgs[4] == .55,
		'Potion sweep does not match Bloodlust highlight')
	assert(button.cooldown.SetReverseArgs[1] == false and button.cooldown.SetHideCountdownNumbersArgs[1] == true)
	assert(button.durationText.point[1] == 'CENTER' and button.durationText.parent ~= area
		and button.durationText.parent.level > area.level,
		'Countdown moved behind the border or inside the clipped sweep')
	assert(button.durationOptions.textFormatter.rules[1].rounding == 1)
	end
end
assert(gleam.count.point[1] == 'BOTTOMRIGHT' and gleam.count.point[4] == -2)
assert(gleam.countOptions.formatter.rules[2].threshold == 1, 'One Luster stack was hidden')
local allocated = #objects
combat = true
active[1236616] = { icon = 'Light\'s Potential', duration = secret }
container:Render()
assert(potion.shown and potion.icon.value == 'Light\'s Potential' and not gleam.shown,
	'Combat-potion category omitted active Light\'s Potential')
active = {}
active[1295132] = { icon = 'potion', duration = secret }
active[1295147] = { icon = 'stack aura', duration = 0, stacks = secret }
container:Render()
assert(potion.shown and gleam.shown and gleam.icon.value == 'stack aura' and gleam.count.value == secret)
assert(potion.durationText.value == secret and potion.cooldown.value == secret,
	'Liquid Luster duration/sweep must come from the parent, not its untimed stack buff')
for n = 1, 5 do active[1295147].stacks = n; container:Render(); assert(gleam.count.value == n) end
active = {}; container:Render()
assert(not potion.shown and not gleam.shown, 'Potion expiry failed to reveal underlying item cooldown')
api:Stop(slot); assert(container.parent.alpha == 0 and driver.events.PLAYER_REGEN_ENABLED and #objects == allocated)
combat = false; driver.scripts.OnEvent()
assert(not container.enabled and next(driver.events) == nil)
api:Apply(slot); assert(container.enabled and #objects == allocated)
slot.entry = { kind = 'item', id = 1 }; api:Apply(slot)
assert(container.enabled and container.slots.potion.filter[1295132] and not container.slots.potion.filter[1236998])
slot.entry.id = 2; api:Apply(slot)
assert(container.enabled and container.slots.potion.filter[1236998] and next(container.slots.gleam.filter) == nil)
slot.entry.id = 241308; api:Apply(slot)
assert(container.enabled and container.slots.potion.filter[1236616], 'Specific Light\'s Potential item was not supported')
slot.entry.id = 241309; api:Apply(slot)
assert(container.enabled and container.slots.potion.filter[1236616], 'Other Light\'s Potential rank was not supported')
slot.entry = { kind = 'spell', id = 1236998 }; api:Apply(slot); assert(not container.enabled and container.parent.alpha == 0)
slot.entry = { kind = 'item', id = 3 }; api:Apply(slot); assert(not container.enabled, 'Secret item-use identity accepted')
print('PASS Custom Utility potion layer: icon-clipped golden remaining sweep, foreground native duration, Liquid Luster stacks 1–5, opaque timing, cooldown fallback, pooling and combat ownership (' .. (square and 'square' or 'rounded') .. ')')
