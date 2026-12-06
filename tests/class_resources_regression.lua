-- Execute the complete shared engine against class/spec and lifecycle changes.
-- lua tests/class_resources_regression.lua
local root = (arg[1] or '.') .. '/'
local customAppearance = arg[2] == 'appearance'
local function Case(class, spec, powerType, current, maximum, expected, runeAlpha)
	local objects, hooks = {}, {}
	local pending = {}
	local settingsChanged, attachCalls
	attachCalls = 0
	local combat, secret = false, {}
	local now, partial = 100, 500
	local chargedPoints = { 2 }
	local runeReadyCount, queuedRune = current, nil
	local function NewObject(kind)
		local object = { kind = kind, alpha = 1, shown = true, scripts = {}, events = {} }
		setmetatable(object, { __index = function(_, key)
			if key:match('^[A-Z]') then return function() end end
		end })
		function object:SetAlpha(value) self.alpha = value end
		function object:GetAlpha() return self.alpha end
		function object:Show() self.shown = true end
		function object:Hide() self.shown = false end
		function object:SetShown(shown) self.shown = shown end
		function object:IsShown() return self.shown end
		function object:IsVisible() return self.shown end
		function object:IsForbidden() return false end
		function object:GetFrameStrata() return 'MEDIUM' end
		function object:GetFrameLevel() return 1 end
		function object:SetValue(value) self.value = value end
		function object:SetStatusBarColor(...) self.color = { ... } end
		function object:SetSize(width, height) self.width, self.height = width, height end
		function object:SetSnapToPixelGrid(value) self.snap = value end
		function object:SetTexelSnappingBias(value) self.snapBias = value end
		function object:CreateTexture() return NewObject('Texture') end
		function object:SetStatusBarTexture(asset) self.texture = NewObject('Texture'); self.asset = asset end
		function object:GetStatusBarTexture() return self.texture end
		function object:SetScript(script, callback) self.scripts[script] = callback end
		function object:HookScript(script, callback) self.scripts[script] = callback end
		function object:RegisterEvent(event) self.events[event] = true end
		function object:RegisterUnitEvent(event) self.events[event] = true end
		function object:UnregisterAllEvents() self.events = {} end
		objects[#objects + 1] = object
		return object
	end
	local native, container = NewObject('Native'), NewObject('Container')
	local playerRunes = NewObject('PlayerRunes')
	local originalRuneAlpha = runeAlpha or 1
	playerRunes.alpha = originalRuneAlpha
	native.runeIndices = { 1, 2, 3, 4, 5, 6 }
	local enum = { Chi = 1, ComboPoints = 2, HolyPower = 3, ArcaneCharges = 4, SoulShards = 5, Runes = 6, Essence = 7 }
	local env = setmetatable({
		_G = false, Enum = { PowerType = enum },
		PersonalResourceDisplayFrame = { classFrame = native, ClassFrameContainer = container },
		RuneFrame = playerRunes,
		UnitClassBase = function() return class end,
		GetSpecialization = function() return 1 end,
		GetSpecializationInfo = function() return spec end,
		UnitPower = function(_, _, raw)
			assert(class ~= 'DEATHKNIGHT', 'Rune renderer queried aggregate UnitPower')
			return raw and current * 10 or current
		end,
		UnitPowerMax = function()
			assert(class ~= 'DEATHKNIGHT', 'Rune renderer queried aggregate UnitPowerMax')
			return maximum
		end,
		UnitPowerDisplayMod = function() return 10 end,
		UnitPartialPower = function() return partial end,
		GetUnitChargedPowerPoints = function() return chargedPoints end,
		GetRuneCooldown = function(index)
			if index == queuedRune then return nil, nil, false end
			return 90, 20, index <= runeReadyCount
		end,
		GetTime = function() return now end,
		InCombatLockdown = function() return combat end,
		issecretvalue = function(value) return value == secret end,
		CreateFrame = NewObject,
		hooksecurefunc = function(object, method, callback)
			hooks[object] = hooks[object] or {}
			hooks[object][method] = callback
		end,
		C_Timer = { NewTicker = function() error('Unexpected attach retry') end,
			After = function(_, callback) pending[#pending + 1] = callback end },
	}, { __index = _G })
	env._G = env
	local ns = {
		Features = {},
		EnsurePersonalResourceDisplay = function() attachCalls = attachCalls + 1; return true end,
		OnSettingChanged = function(callback) settingsChanged = callback end,
	}
	local appearanceLoader = assert(loadfile(root .. 'Modules/Appearance/BarAppearance.lua'))
	setfenv(appearanceLoader, env); appearanceLoader('BetterUI', ns)
	local loader = assert(loadfile(root .. 'Modules/Resources/ClassResourceBars.lua'))
	setfenv(loader, env); loader('BetterUI', ns)
	local feature = ns.Features[powerType == enum.Chi and 'ChiBar'
		or powerType == enum.ComboPoints and 'ComboPointBar' or 'ClassResourceBar']
	env.BetterUIDB = {
		enableChiBar = powerType == enum.Chi,
		barTextureStyle = customAppearance and 'dim' or 'default',
		barResourceColors = {},
		enableComboPointBar = powerType == enum.ComboPoints,
		enableClassResourceBar = powerType ~= enum.Chi and powerType ~= enum.ComboPoints,
		segmentedResourceBarWidth = 280,
		segmentedResourceBarHeight = 18,
		segmentedResourceBarSpacing = 3,
		chiBarWidth = 110, comboPointBarWidth = 120, classResourceBarWidth = 130,
	}
	if customAppearance then
		for _, definition in ipairs(ns.BarAppearance.Colors) do env.BetterUIDB.barResourceColors[definition.key] = { .3, .4, .5 } end
		env.BetterUIDB.barResourceColors.ROGUE_CHARGED_POINTS = { .6, .7, .8 }
	end
	feature:Enable()
	local segments, driver = {}, nil
	for _, object in ipairs(objects) do
		if object.kind == 'StatusBar' then segments[#segments + 1] = object end
		if object.scripts.OnEvent then driver = object end
	end
	assert(driver, 'Missing driver')
	if not expected then
		assert(#segments == 0 and native.alpha == 1 and container.alpha == 1,
			class .. ': invented a secondary-resource bar for an unsupported spec/class')
		assert(not driver.events.UNIT_POWER_UPDATE and not driver.scripts.OnUpdate)
		feature:Disable()
		assert(not next(driver.events))
		print('PASS ' .. class .. ': no secondary-resource work on inapplicable class/spec')
		return
	end
	assert(native.alpha == 0 and container.alpha == 0, class .. ': native surface not suppressed')
	for _, segment in ipairs(segments) do
		assert(segment.asset == (customAppearance and 'Interface\\AddOns\\BetterUI\\Dim.tga' or 'Interface\\Buttons\\WHITE8X8'),
			class .. ': fill choice did not reach segmented resources')
	end
	if customAppearance then assert(segments[1].color[1] == .3, class .. ': custom resource color was ignored') end
	assert(playerRunes.alpha == (class == 'DEATHKNIGHT' and 0 or 1),
		class .. ': incorrect standalone player Rune visibility')
	if class == 'DEATHKNIGHT' then
		combat = true
		feature:Disable()
		assert(playerRunes.alpha == 0, 'Player Rune restoration bypassed combat deferral')
		combat = false
		driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
		assert(playerRunes.alpha == originalRuneAlpha, 'Disabling an active Rune replacement lost native alpha')
		feature:Enable()
		assert(playerRunes.alpha == 0, 'Re-enabling the Rune replacement left the duplicate visible')
	end
	for i, fraction in ipairs(expected) do
		assert(segments[i] and segments[i].value == fraction, class .. ': incorrect segment ' .. i)
	end
	if class == 'ROGUE' then
		assert(segments[2].color[1] == (customAppearance and .6 or .08) and not segments[2].ChargedHighlight.shown,
			'Occupied supercharged point was not filled blue')
		current = 0
		driver.scripts.OnEvent(driver, 'UNIT_POWER_UPDATE', 'player', 'COMBO_POINTS')
		assert(segments[2].value == 0 and segments[2].color[1] == (customAppearance and .3 or .82)
			and segments[2].ChargedHighlight.shown,
			'Empty supercharged point was filled instead of outlined')
		current = 3
		driver.scripts.OnEvent(driver, 'UNIT_POWER_UPDATE', 'player', 'COMBO_POINTS')
		assert(segments[2].value == 1 and segments[2].color[1] == (customAppearance and .6 or .08)
			and not segments[2].ChargedHighlight.shown,
			'Supercharged point did not switch from outline to blue fill')
		chargedPoints = secret
		hooks[native].UpdateChargedPowerPoints()
		assert(native.alpha == 1 and container.alpha == 1,
			'Secret charged-point data rendered misleading ordinary points')
		chargedPoints = { 2 }
		hooks[native].UpdateChargedPowerPoints()
		assert(native.alpha == 0 and container.alpha == 0,
			'Public charged-point data did not restore the replacement')
		chargedPoints = nil
		hooks[native].UpdateChargedPowerPoints()
		assert(native.alpha == 0 and container.alpha == 0 and segments[2].color[1] == (customAppearance and .3 or .82)
			and not segments[2].ChargedHighlight.shown,
			'Public nil charged-point state disabled ordinary Rogue styling')
		chargedPoints = { 2 }
	end
	local segmentCount = math.min(maximum, #segments)
	local expectedWidth = (282 - 3 * (segmentCount - 1)) / segmentCount
	assert(segments[1].width == expectedWidth and segments[1].height == 20,
		class .. ': shared dimensions were ignored in favor of per-class settings')
	attachCalls = 0
	env.BetterUIDB.segmentedResourceBarWidth = 300
	env.BetterUIDB.segmentedResourceBarSpacing = 0
	settingsChanged()
	assert(attachCalls == 1, 'Shared feature adapters caused repeated attachment passes on one settings event')
	assert(segments[1].width == 302 / segmentCount,
		class .. ': shared width/spacing did not update immediately')
	if class == 'EVOKER' or class == 'DEATHKNIGHT' then
		assert(driver.scripts.OnUpdate, class .. ': recharge updates not armed')
		driver.scripts.OnUpdate(driver, 0.1)
		if class == 'DEATHKNIGHT' then
			-- Aggregate power may report full while individual cooldowns still
			-- run. Rendering must never use that count to stop interpolation.
			local originalCount = current
			current = maximum
			hooks[native].UpdateRunes()
			assert(driver.scripts.OnUpdate, 'Aggregate Rune power stopped unfinished individual cooldowns')
			local previous = segments[4].value
			now = now + 0.02
			driver.scripts.OnUpdate(driver, 1 / 240)
			assert(segments[4].value > previous, 'DK recharge did not advance on a sub-50ms rendered frame')
			current = originalCount
			queuedRune = 6
			hooks[native].UpdateRunes()
			assert(native.alpha == 0 and segments[6].value == 0 and driver.scripts.OnUpdate,
				'Queued Rune without a start time lost the replacement or stopped updates')
			queuedRune = nil
			hooks[native].UpdateRunes()
			assert(segments[6].value > 0, 'Queued Rune failed to resume when its cooldown became available')
			assert(segments[6].texture.snap == false and segments[6].texture.snapBias == 0,
				'Rune fill remains pixel-snapped')
			now = 111 -- Cooldown elapsed, but ready flag has not arrived yet.
			driver.scripts.OnUpdate(driver, 1 / 240)
			assert(segments[6].value == 1 and driver.scripts.OnUpdate,
				'Elapsed cooldown stopped sampling before Blizzard marked the Rune ready')
		else
			partial = 600
			driver.scripts.OnUpdate(driver, 1 / 240)
			assert(segments[3].value == 0.5, 'DK refresh policy changed Essence sampling')
			driver.scripts.OnUpdate(driver, 0.05)
			assert(math.abs(segments[3].value - 0.6) < 0.0001, 'Essence did not update at its own interval')
		end
		native.scripts.OnHide()
		driver.scripts.OnUpdate(driver, 1 / 240)
		assert(not driver.scripts.OnUpdate, 'Hidden recharge display retained frame updates')
		native.scripts.OnShow()
		assert(driver.scripts.OnUpdate, 'Showing a recharging resource did not resume updates')
		local spent = current
		current = maximum
		runeReadyCount = maximum
		if class == 'DEATHKNIGHT' then hooks[native].UpdateRunes() else hooks[native].UpdatePower() end
		assert(not driver.scripts.OnUpdate, 'Fully replenished resource retained frame updates')
		current = spent
		runeReadyCount = spent
		if class == 'DEATHKNIGHT' then hooks[native].UpdateRunes() else hooks[native].UpdatePower() end
	else
		assert(not driver.scripts.OnUpdate, class .. ': non-recharging resource runs OnUpdate')
	end
	if class == 'MONK' then assert(not driver.events.UNIT_POWER_FREQUENT, 'Chi registered frequent power event') end
	local before = segments[1].value
	current = 0
	driver.scripts.OnEvent(driver, 'UNIT_POWER_UPDATE', 'player', 'ENERGY')
	assert(segments[1].value == before, 'Unrelated Energy event triggered redraw')
	local publicPower, publicRunes = env.UnitPower, env.GetRuneCooldown
	if class == 'DEATHKNIGHT' then
		env.GetRuneCooldown = function() return 90, secret, false end
		hooks[native].UpdateRunes()
		assert(native.alpha == 1 and container.alpha == 1, 'Secret Rune duration did not restore native rendering')
	end
	-- Secret resource values must return rendering to Blizzard, not disappear.
	env.UnitPower = function() return secret end
	if hooks[native].UpdatePower then hooks[native].UpdatePower() else hooks[native].UpdateRunes() end
	assert(native.alpha == 1 and container.alpha == 1, 'Secret fallback left native resource hidden')
	assert(playerRunes.alpha == originalRuneAlpha, 'Secret fallback lost original player Rune alpha')
	driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
	driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
	assert(#pending == 1, 'Combat recovery was not coalesced/deferred past restriction dispatch')
	assert(native.alpha == 1, 'Combat recovery ran before the native restriction transition finished')
	env.UnitPower, env.GetRuneCooldown = publicPower, publicRunes
	table.remove(pending, 1)()
	assert(native.alpha == 0 and container.alpha == 0,
		class .. ': public data after combat did not recover styling without another power event')
	combat = true
	feature:Disable()
	assert(driver.events.PLAYER_REGEN_ENABLED, 'Deferred disable lost combat-exit event')
	combat = false
	driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
	assert(native.alpha == 1 and container.alpha == 1, 'Disable did not restore native alpha')
	assert(playerRunes.alpha == originalRuneAlpha, 'Disable did not restore player Runes')
	assert(not driver.scripts.OnUpdate and not next(driver.events), 'Disabled engine retains active work')
	print('PASS ' .. class .. ': fill, event filtering, recharge policy, secret fallback, combat restoration')
end

Case('MONK', 269, 1, 3, 6, { 1, 1, 1, 0, 0, 0 })
Case('ROGUE', 259, 2, 3, 7, { 1, 1, 1, 0, 0, 0, 0 })
Case('DRUID', 103, 2, 3, 5, { 1, 1, 1, 0, 0 })
Case('PALADIN', 70, 3, 3, 5, { 1, 1, 1, 0, 0 })
Case('MAGE', 62, 4, 2, 4, { 1, 1, 0, 0 })
Case('WARLOCK', 267, 5, 2.5, 5, { 1, 1, 0.5, 0, 0 })
Case('WARLOCK', 265, 5, 2, 5, { 1, 1, 0, 0, 0 })
Case('EVOKER', 1467, 7, 2, 5, { 1, 1, 0.5, 0, 0 })
Case('DEATHKNIGHT', 250, 6, 3, 6, { 1, 1, 1, 0.5, 0.5, 0.5 })
Case('DEATHKNIGHT', 251, 6, 3, 6, { 1, 1, 1, 0.5, 0.5, 0.5 }, 0.65)
Case('MAGE', 63, 4, 0, 0, nil)
for _, class in ipairs({ 'WARRIOR', 'HUNTER', 'PRIEST', 'SHAMAN', 'DEMONHUNTER' }) do
	Case(class, 0, 3, 0, 0, nil)
end
