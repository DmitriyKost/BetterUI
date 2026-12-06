local root = (arg[1] or '.') .. '/'
local objects, containers, callbacks, active = {}, {}, {}, {}
local combat, kind, talented = false, 'none', true
local secret = {}
local cooldownInfo = { [57934] = { isEnabled = true, isActive = false }, [1224098] = { isEnabled = true, isActive = false } }
local cooldownDurations = {}
local cooldownReads = 0
for _, id in ipairs({ 57934, 1224098 }) do
	local spell = id
	cooldownDurations[id] = { IsActive = function() return cooldownInfo[spell].isActive end }
end
local function Object(parent)
	local o = { parent = parent, level = parent and parent.level + 1 or 1, scripts = {}, events = {}, alpha = 1, shown = true }
	objects[#objects + 1] = o
	local function Check(self) assert(not self.exported, 'Touched an exported aura region') end
	function o:SetScript(event, fn) assert(event ~= 'OnUpdate'); self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:IsForbidden() return self.forbidden end
	function o:IsProtected() return self.protected or false end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(level)
		local delta = level - self.level; self.level = level
		for _, child in ipairs(objects) do if child.parent == self then child:SetFrameLevel(child.level + delta) end end
	end
	function o:SetParent(parent) self.parent = parent end
	function o:SetAllPoints(anchor) Check(self); self.anchor = anchor end
	function o:SetAlpha(alpha) Check(self); self.alpha = alpha end
	function o:Clear() Check(self); self.clears = (self.clears or 0) + 1; self.SetCooldownFromDurationObjectArgs = nil end
	function o:GetAlpha() return self.alpha end
	function o:GetEffectiveAlpha() return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
	function o:SetAlphaFromBoolean(predicate, yes, no) self.alpha = predicate and yes or no end
	function o:SetVertexColor(...) Check(self); self.SetVertexColorArgs = { ... }; local alpha = self.SetVertexColorArgs[4]; if alpha then self.alpha = alpha end end
	function o:CreateTexture() return Object(self) end
	function o:CreateMaskTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:SetIcon(icon) self.icon = icon; icon.exported = true end
	function o:SetDurationCooldown(cooldown) self.cooldown = cooldown; cooldown.exported = true end
	function o:GetCountdownFontString()
		if not self.countdown then self.countdown = Object(self) end
		return self.countdown
	end
	function o:SetDurationText(text, options) self.durationText = text; self.durationOptions = options; text.exported = true end
	function o:SetUnit(unit) assert(unit == 'player'); self.unit = unit end
	function o:SetEnabled(value) assert(not combat); self.enabled = value; self:Render() end
	function o:AddAuraSlot(key, _, options)
		assert(options.candidateFilters.isFromPlayerOrPlayerPet == true)
		self.slots = self.slots or {}; local button = Object(self)
		self.slots[key] = { button = button, filter = options.candidateFilters.includeSpellIDs }
		options.initializeFrame(button)
		-- The secure renderer takes the entire button subtree, including
		-- addon-created wrappers around a registered cooldown.
		for _, region in ipairs(objects) do
			local owner = region
			while owner do
				if owner == button then region.exported = true; break end
				owner = owner.parent
			end
		end
	end
	function o:Render()
		for _, slot in pairs(self.slots or {}) do
			local aura
			for id in pairs(slot.filter) do if active[id] and active[id].mine then aura = active[id] end end
			slot.button.shown = self.enabled and aura ~= nil
			if slot.button.shown then
				if slot.button.icon then slot.button.icon.value = aura.icon end
				slot.button.cooldown.value = aura.duration
				if slot.button.durationText then slot.button.durationText.value = aura.duration end
			end
		end
	end
	return setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key == 'AddMaskTexture' or key == 'EnableMouse' or key == 'ClearAllPoints' then
			return function(self, ...) Check(self); self[key .. 'Args'] = { ... } end
		end
	end })
end
local function Item(spell, id)
	local item = Object(); item.Icon = Object(item); item.Cooldown = Object(item); item.spell, item.id = spell, id
	function item:GetBaseSpellID() return self.spell end
	function item:GetCooldownID() return self.id end
	function item:GetCooldownInfo() return self.info end
	function item:SetCooldownID(value) self.id = value end
	return item
end
local first = Item(57934, 1)
local essential, utilityItems = { first }, {}
local function Viewer(items)
	local viewer = Object(); function viewer:OnAcquireItemFrame() end
	viewer.itemFramePool = { EnumerateActive = function()
		local index = 0; return function() index = index + 1; return items[index] end
	end }; return viewer
end
local ns = { Features = {}, DB = { enableTricksOfTheTrade = false, tricksWarningDungeons = true, tricksWarningRaids = true },
	CooldownIconStyle = { StyleOwned = function(_, _, _, _, _, inset, initializing) assert(inset == 0 and initializing) end,
		StyleCooldown = function(_, cd, icon, _, initializing) assert(not cd.exported and not icon.exported and initializing) end,
		IsSelected = function() return true end } }
local env = setmetatable({
	CreateFrame = function(kind, _, parent)
		assert(not combat, 'Allocated Tricks overlay in combat')
		local frame = Object(parent); if kind == 'AuraContainer' then containers[#containers + 1] = frame end; return frame
	end,
	UIParent = Object(), UnitClassBase = function() return 'ROGUE' end,
	GetInstanceInfo = function() return 'zone', kind end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	C_AddOns = { IsAddOnLoaded = function() return true, true end },
	C_SpellBook = { IsSpellKnown = function(id) assert(id == 441403); return talented end },
	C_Spell = { GetSpellTexture = function(id) assert(id == 57934); return 'tricks icon' end,
		GetSpellCooldown = function(id) cooldownReads = cooldownReads + 1; return cooldownInfo[id] end,
		GetSpellCooldownDuration = function(id, ignore) assert(ignore); return cooldownDurations[id] end },
	C_StringUtil = { CreateNumericRuleFormatter = function() return { AddBreakpoint = function() end } end },
	Enum = { NumericRuleFormatRounding = { Up = 1 } },
	C_UnitAuras = setmetatable({}, { __index = function() error('Tricks aura queried by addon') end }),
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
	hooksecurefunc = function(object, key, callback)
		local original = object[key]; object[key] = function(self, ...) original(self, ...); callback(self, ...) end
	end,
	EssentialCooldownViewer = Viewer(essential), UtilityCooldownViewer = Viewer(utilityItems),
}, { __index = _G }); env._G = env
local function Drain() while #callbacks > 0 do local fn = table.remove(callbacks, 1); fn() end end
local loader = assert(loadfile(root .. 'Modules/ClassFeatures/TricksOfTheTrade.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature, driver = ns.Features.TricksOfTheTrade, objects[#objects]
feature:Disable(); assert(#containers == 0)
ns.DB.enableTricksOfTheTrade = true; feature:RefreshSettings(); Drain()
assert(#containers == 4 and containers[1].parent.parent == first and containers[1].parent.anchor == first.Icon)
local main = containers[1]
local gold = containers[2]
assert(not gold.parent.exported and gold.slots.gold.button.exported,
	'Sweep switch must remain outside the renderer-owned subtree')
local function Warning(container)
	for _, object in ipairs(objects) do
		if type(object.SetTextArgs) == 'table' and object.SetTextArgs[1] == '!'
			and object.parent.parent == container.parent and object.parent.alpha == 1 then return object.parent end
	end
end
assert(not Warning(main), 'World warning enabled')
kind = 'party'; driver.scripts.OnEvent(driver, 'PLAYER_ENTERING_WORLD'); Drain(); assert(Warning(main))
assert(first.Icon.alpha == 0 and first.Cooldown.alpha == 0,
	'Missing translucent icon still has opaque native artwork/cooldown behind it')
first.Icon:SetVertexColor(1, 1, 1, 1); assert(first.Icon.alpha == 0, 'Native icon color refresh revealed the suppressed backing')
first.Cooldown:SetAlpha(.7); assert(first.Cooldown.alpha == 0)
local warning = Warning(main)
local placeholder, missingMarker
for _, object in ipairs(objects) do
	if object.parent == warning then
		if type(object.SetTextureArgs) == 'table' and object.SetTextureArgs[1] == 'tricks icon' then placeholder = object end
		if type(object.SetTextArgs) == 'table' and object.SetTextArgs[1] == '!' then missingMarker = object end
	end
end
assert(placeholder and placeholder.alpha == .45 and placeholder.SetDesaturatedArgs[1]
	and placeholder.SetVertexColorArgs[1] == .65 and placeholder.SetVertexColorArgs[2] == .2,
	'Missing state no longer matches the dim red RTB/Hit Combo placeholder')
assert(missingMarker and missingMarker.SetTextColorArgs[2] == .15)
for _, object in ipairs(objects) do
	assert(not (object.parent == warning and type(object.SetColorTextureArgs) == 'table'
		and object.SetColorTextureArgs[4] == 1), 'Missing warning retains an opaque background')
end
talented = false; driver.scripts.OnEvent(driver, 'TRAIT_CONFIG_UPDATED'); Drain(); assert(not Warning(main), 'Warning shown without So Tricky')
assert(first.Icon.alpha == 0 and first.Cooldown.alpha == 0, 'Talent gate disabled overlay ownership and let native visuals leak')
talented = secret; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED'); Drain(); assert(not Warning(main), 'Unknown talent treated as selected')
talented = true; kind = 'arena'; driver.scripts.OnEvent(driver, 'PLAYER_ENTERING_WORLD'); Drain(); assert(not Warning(main))
ns.DB.tricksWarningArenas = true; feature:RefreshSettings(); Drain(); assert(Warning(main))
kind = 'raid'; driver.scripts.OnEvent(driver, 'PLAYER_ENTERING_WORLD'); Drain(); assert(Warning(main))
talented = false; kind = 'none'
cooldownInfo[57934] = { isEnabled = false, isActive = false, duration = .001 }
local previousActive = cooldownDurations[57934].IsActive
cooldownDurations[57934].IsActive = function() return true end -- Misleading held-duration placeholder.
active[57934] = { mine = true, icon = 'normal armed', duration = 30 }
driver.scripts.OnEvent(driver, 'SPELLS_CHANGED'); Drain(); main:Render()
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
assert(main.slots.armed.button.shown and main.slots.armed.button.cooldown.value == 30,
	'Live non-So-Tricky aura57934 still fails to render the blue armed state')
local fallbackIcon
for _, object in ipairs(objects) do
	if object.parent == main.parent and type(object.SetTextureArgs) == 'table' then fallbackIcon = object end
end
assert(fallbackIcon and fallbackIcon.alpha == 1 and fallbackIcon.SetDesaturatedArgs[1] == false,
	'Held 0.001-second placeholder incorrectly grays the fallback')
cooldownDurations[57934].IsActive = previousActive
cooldownInfo[57934] = { isEnabled = true, isActive = false }
active = {}; talented = true; kind = 'raid'; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED'); Drain()
combat = true; active[1224098] = { mine = false, icon = 'other', duration = secret }; main:Render()
assert(not main.slots.armed.button.shown, 'Another Rogue tricks masked our missing warning')
active[1224098].mine = true; main:Render(); assert(main.slots.armed.button.shown and main.slots.armed.button.cooldown.value == secret)
assert(main.slots.armed.filter[1224098] and main.slots.armed.filter[57934], 'Armed filter does not cover both live-confirmed variants')
local armed = main.slots.armed.button
assert(armed.icon.SetVertexColorArgs[3] == 1 and armed.icon.SetDesaturatedArgs[1]
	and armed.cooldown.SetDrawSwipeArgs[1] == true and armed.cooldown.SetHideCountdownNumbersArgs[1] == false,
	'Armed state looks like active golden redirection')
assert(armed.cooldown.SetSwipeColorArgs[1] == .35 and armed.cooldown.SetSwipeColorArgs[2] == .65
	and armed.cooldown.SetSwipeColorArgs[3] == 1 and armed.cooldown.SetSwipeColorArgs[4] == .55,
	'Armed duration is missing its distinct blue sweep')
assert(not armed.durationText and armed.cooldown.value == secret,
	'Armed timer still occupies a charge-count corner instead of the native centered countdown')
first:SetCooldownID(1)
assert(main.parent.alpha == 1 and first.Icon.alpha == 0 and first.Cooldown.alpha == 0,
	'Same Tricks identity briefly exposes regular artwork before deferred reattachment')
Drain()
active[59628] = { mine = true, icon = 'redirect', duration = secret }; main:Render()
assert(main.slots.active.button.shown and main.slots.active.button.level > main.slots.armed.button.cooldown.level + 40)
local color = gold.slots.gold.button.cooldown.SetSwipeColorArgs
assert(color[1] == 1 and color[2] == .82 and color[3] == .15 and color[4] == .55)
cooldownInfo[1224098] = { isEnabled = false, isActive = false }
assert(feature:ResolveCooldownSpellID(57934) == 1224098, 'Held override selected inactive base')
cooldownInfo[1224098] = { isEnabled = true, isActive = true }
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
local baseCooldown
for _, object in ipairs(objects) do
	if object.parent == main.parent and type(object.SetCooldownFromDurationObjectArgs) == 'table' then baseCooldown = object end
end
assert(baseCooldown and baseCooldown.SetCooldownFromDurationObjectArgs[1] == cooldownDurations[1224098],
	'CDM fallback did not display the live override cooldown')
talented = false
cooldownInfo[57934] = { isEnabled = true, isActive = true, duration = 30 }
cooldownInfo[1224098] = { isEnabled = true, isActive = true, duration = 6 }
driver.scripts.OnEvent(driver, 'TRAIT_CONFIG_UPDATED'); Drain()
assert(baseCooldown.SetCooldownFromDurationObjectArgs[1] == cooldownDurations[57934],
	'Inactive talent variant short timer masks the regular Tricks ability cooldown')
local fallback = baseCooldown.anchor
assert(fallback.alpha == 1 and fallback.SetDesaturatedArgs[1] == true,
	'Cooldown opacity no longer inherits the parent, or cooldown desaturation was removed')
local activeCooldown = main.slots.active.button.cooldown
assert(gold.parent.alpha == 1 and activeCooldown.countdown.parent ~= activeCooldown.parent,
	'Regular Tricks lost its gold sweep or countdown is inside the swipe opacity gate')
first:SetAlpha(.3)
assert(math.abs(fallback:GetEffectiveAlpha() - .3) < .0001
	and math.abs(main.slots.armed.button:GetEffectiveAlpha() - .3) < .0001,
	'Normal/cooldown and armed presentation do not inherit the containing frame opacity')
first:SetAlpha(1)
cooldownInfo[57934].isActive = false; driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
assert(fallback.alpha == 1 and fallback.SetDesaturatedArgs[1] == false, 'Ready fallback did not recover normal brightness')
talented = true
cooldownInfo[57934] = { isEnabled = true, isActive = true, duration = 6 }
cooldownInfo[1224098] = { isEnabled = true, isActive = true, duration = 30 }
driver.scripts.OnEvent(driver, 'TRAIT_CONFIG_UPDATED'); Drain()
assert(baseCooldown.SetCooldownFromDurationObjectArgs[1] == cooldownDurations[1224098],
	'So Tricky did not switch back to its own live cooldown source')
assert(gold.parent.alpha == 1 and activeCooldown.countdown.parent.alpha == 1,
	'So Tricky lost its restored gold sweep or centered timer')
assert(baseCooldown.level + 40 < main.slots.armed.button.level, 'Fallback countdown can leak through active aura artwork')
first.spell, first.info = secret, { spellID = secret }; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED'); Drain()
assert(main.parent.alpha == 1, 'Public cooldown identity did not survive private spell data')
local second = Item(1224098, 2); utilityItems[1] = second
env.UtilityCooldownViewer:OnAcquireItemFrame(); local allocated = #objects; Drain()
assert(#objects == allocated and containers[3].parent.parent == second, 'First combat acquisition failed to use prepared overlay')
second.spell, second.info = 12345, nil; second:SetCooldownID(3); Drain(); assert(containers[3].parent.alpha == 0)
combat = false
local slot = { frame = Object(), icon = Object(), entry = { kind = 'spell', id = 1224098 } }
feature:ApplySlot(slot); local custom = containers[5]; assert(custom and custom.parent.parent == slot.frame)
allocated = #objects; feature:ApplySlot(slot); assert(#objects == allocated, 'Repeated apply recreated Custom Utility renderer')
slot.entry.id = 12345; feature:ApplySlot(slot); assert(custom.parent.alpha == 0 and not custom.enabled)
slot.entry.id = 57934; feature:ApplySlot(slot); assert(custom.parent.alpha == 1 and custom.enabled)
local previousReads = cooldownReads
for _ = 1, 20 do driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN') end
Drain()
assert(cooldownReads - previousReads == 1, 'Cooldown burst queries Tricks separately for each event/display')
combat = true; feature:Disable(); assert(main.parent.alpha == 0 and custom.parent.alpha == 0 and driver.events.PLAYER_REGEN_ENABLED)
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED'); assert(not main.enabled and not custom.enabled and next(driver.events) == nil)
assert(not gold.enabled and not containers[6].enabled, 'Deferred disable left separate gold renderers active')
assert(first.Icon.alpha == 1 and first.Cooldown.alpha == .7, 'Disable failed to restore latest native alpha')
local file = assert(io.open(root .. 'Core/Settings.lua')); local source = file:read('*a'); file:close()
local start = assert(source:find('\tif NS.Features.TricksOfTheTrade and UnitClassBase("player") == "ROGUE" then', 1, true))
local personal = assert(source:match('title = "Personal Resources & Class Tools",%s*sections = ([^\n]+)'))
assert(personal:find('"tricksOfTheTrade"', 1, true), 'Rogue-specific tracker remains under general Combat & Tracking')
local finish = assert(source:find('\n\tif NS.Features.SkyridingHUD then', start, true))
local content = Object(); function content:IsVisible() return true end
env.NS = ns
env.CreateCollapsibleSection = function() return { Content = content, SetContentHeight = function() end } end
env.CreateCheckbox = function(_, _, _, key, _, _, callback) return { key = key, callback = callback } end
env.SetCheckboxEnabled = function(check, value) check.enabled = value end
env.ResourceNote = function() end
local build = assert(loadstring('return function(panel, root)\n' .. source:sub(start, finish - 1) .. '\nend')); setfenv(build, env)
ns.DB.enableTricksOfTheTrade = false; local panel = { _buiChecks = {} }; build()(panel, Object())
assert(#panel._buiChecks == 5 and not panel._buiChecks[2].enabled and not feature._enabled,
	'Settings construction enabled the feature or omitted independent warning scopes')
ns.DB.enableTricksOfTheTrade = true; panel._buiChecks[1].callback(); Drain()
assert(feature._enabled and panel._buiChecks[2].enabled)
feature:Disable()
local messages, snapshots = {}, 0
ns.Print = function(text) messages[#messages + 1] = text end
env.C_Spell.GetSpellName = function() return 'Tricks of the Trade' end
env.C_Secrets = { ShouldAurasBeSecret = function() return true end }
env.C_UnitAuras.GetUnitAuras = function(unit, filter)
	assert(not combat and unit == 'player' and filter == 'HELPFUL')
	snapshots = snapshots + 1
	return { { name = 'Tricks of the Trade', spellId = 987654, duration = 30, isFromPlayerOrPlayerPet = true },
		{ name = secret, spellId = secret, duration = secret } }
end
feature:PrintDiagnostics(); assert(snapshots == 0, 'Diagnostic queried restricted auras')
env.C_Secrets.ShouldAurasBeSecret = function() return false end
combat = true; feature:PrintDiagnostics(); assert(snapshots == 0, 'Diagnostic enumerated auras in combat')
combat = false; feature:PrintDiagnostics(); assert(snapshots == 1)
local found
for _, message in ipairs(messages) do if message:find('id=987654', 1, true) then found = true end end
assert(found, 'Diagnostic cannot discover a different live armed spell ID by localized name')
print('PASS Tricks overlays: Essential/Utility/CU, own armed/active native durations, golden sweep, So Tricky-only scoped warnings, PvP opt-in, private identity caching, first-combat acquisition, pooling and deferred cleanup')
