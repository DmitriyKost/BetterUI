local root = (arg[1] or '.') .. '/'
local function Read(path) local file = assert(io.open(root .. path)); local value = file:read('*a'); file:close(); return value end
local function Section(source, first, last)
	local start = assert(source:find(first, 1, true)); local stop = assert(source:find(last, start + #first, true))
	return source:sub(start, stop - 1)
end
local function Case(normalEnabled)
	local combat, editing, class, spec, timers, secret = false, false, 'MONK', 269, {}, {}
	local ui, prd, chi, stagger, tea = {}, {}, {}, {}, {}
	prd.point = { 'CENTER', ui, 'CENTER', 12, -250 }
	function prd:GetNumPoints() return 1 end
	function prd:GetPoint() return unpack(self.point) end
	function prd:SetPoint(...) self.point = { ... } end
	function prd:GetBarPadding() return 4 end
	function prd:GetEffectiveScale() return 1 end
	prd.AlternatePowerBar = {
		IsShown = function() return spec == 268 end,
		GetHeight = function() return 15 end,
	}
	local hooks, count, casts, loaded = {}, 0, 0, 0
	local frame = { width = 240, height = 18, point = { 'CENTER', ui, 'CENTER', 0, -100 } }
	function frame:GetNumPoints() return 1 end
	function frame:GetPoint() return unpack(self.point) end
	function frame:ClearAllPoints() assert(not combat and not editing); self.point = nil; count = count + 1 end
	function frame:SetPoint(...) assert(not combat and not editing); self.point = { ... }; count = count + 1 end
	function frame:SetSize(w, h) assert(not combat and not editing); self.width, self.height = w, h end
	function frame:GetStatusBarTexture() return nil end
	local db = { monkResourceCastBar = false, monkResourceCastBarHeight = 10,
		segmentedResourceBarWidth = 200, segmentedResourceBarHeight = 14,
		enablePlayerCastBar = normalEnabled, playerCastBarWidth = 240, playerCastBarHeight = 18 }
	local feature = { _enabled = normalEnabled }
	local ns = { DB = db, Features = { PlayerCastBar = feature },
		GetSegmentedResourceDisplay = function() return spec == 269 and chi or nil end,
		GetStaggerResourceDisplay = function() return spec == 268 and stagger or nil end }
	local env = setmetatable({ NS = ns, Feature = feature, BetterUIDB = db, PlayerCastingBarFrame = frame,
		UnitClassBase = function() return class end, issecretvalue = function(value) return value == secret end,
		GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end,
		InCombatLockdown = function() return combat end, PersonalResourceDisplayFrame = prd,
		C_AddOns = {},
		PixelUtil = { GetPixelToUIUnitFactor = function() return .5 end },
		C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end },
		CreateFrame = function(_, _, parent)
			local host = { parent = parent }
			function host:EnableMouse() end
			function host:SetSize(w, h) assert(not combat); self.width, self.height = w, h end
			function host:ClearAllPoints() assert(not combat); self.point = nil end
			function host:SetPoint(...) assert(not combat); self.point = { ... } end
			return host
		end,
		hooksecurefunc = function(object, method, fn)
			local old = object[method]; hooks[#hooks + 1] = { object, method }
			object[method] = function(self, ...) old(self, ...); fn(self, ...) end
		end,
		Clamp = function(value, low, high, fallback) return math.max(low, math.min(high, tonumber(value) or fallback)) end,
		MIN_WIDTH = 150, MAX_WIDTH = 500, DEFAULT_WIDTH = 240, MIN_HEIGHT = 10, MAX_HEIGHT = 40, DEFAULT_HEIGHT = 18,
		IsStructuralUpdateBlocked = function() return combat or editing or frame.reverseChanneling end,
		CaptureState = function()
			feature._savedState = feature._savedState or { width = frame.width, height = frame.height, hiddenRegionShown = {} }
		end,
		EnsureCustomRegions = function() end, SetFadeAnimationDurations = function() end,
		ApplyStructuralLayout = function() end, ApplyRuntimeCosmetics = function() casts = casts + 1 end,
		SetCustomRegionsShown = function() end, RestoreVertexColor = function() end,
		RestorePoints = function() end, WarnCombatSettingsDeferral = function() end,
		runtimeDriver = { Hide = function() end }, structuralDriver = { Hide = function() end },
	}, { __index = _G }); env._G = env
	env.C_AddOns.LoadAddOn = function(name)
		assert(not combat and name == 'Blizzard_PersonalResourceDisplay'); loaded = loaded + 1
		env.PersonalResourceDisplayFrame = prd; return true
	end
	local helper = assert(loadfile(root .. 'Modules/CastBars/MonkResourceCastBar.lua')); setfenv(helper, env); helper('BetterUI', ns)
	local player = Read('Modules/CastBars/PlayerCastBar.lua')
	local source = Section(player, 'local function GetDesiredSize()', 'local function CapturePoints('):gsub('local function GetDesiredSize', 'function GetDesiredSize', 1)
		.. Section(player, 'function Feature:ApplyStyle()', 'local function QueueApply()')
		.. Section(player, 'function Feature:RefreshSettings()', 'local function HandleSpellcastEvent(')
	local functions = assert(loadstring(source)); setfenv(functions, env); functions()
	local queued
	env.QueueApply = function()
		if queued then return end
		queued = true; timers[#timers + 1] = function() queued = nil; if feature._enabled then feature:ApplyStyle() end end
	end
	function feature:Enable() self._enabled = true; self:ApplyStyle() end
	local function Drain()
		for _ = 1, 5 do
			if #timers == 0 then return end
			local work = timers; timers = {}; for _, fn in ipairs(work) do fn() end
		end
		error('Self-queued cast-bar layout')
	end
	assert(not ns.IsMonkResourceCastBarEnabled() and not ns.GetMonkResourceCastBarLayout())
	assert(count == 0 and #hooks == 0)
	db.monkResourceCastBar = true
	env.PersonalResourceDisplayFrame = nil
	combat = true; assert(not ns.PrepareMonkResourceCastBar() and loaded == 0)
	combat = false; assert(ns.PrepareMonkResourceCastBar() and loaded == 1)
	feature:RefreshSettings(); Drain()
	assert(feature._enabled and frame.width == 200 and frame.height == 10)
	local shared = assert(ns.GetMonkResourceLayout())
	assert(shared.host.height == 33 and shared.host.width == 200)
	assert(shared.host.point[1] == 'TOP' and shared.host.point[2] == prd
		and shared.host.point[3] == 'BOTTOM' and shared.host.point[5] == 14,
		'Monk resource row does not share the accepted Rogue PRD-bottom baseline')
	assert(shared.host.point[5] - shared.host.height == -shared.powerHeight - 4,
		'Monk Energy bottom differs from Rogue Energy by unused vertical space')
	assert(frame.point[1] == 'BOTTOM' and frame.point[2] == shared.host and frame.point[3] == 'TOP' and frame.point[5] == 4)
	local nativeHooks = 0
	for _, hook in ipairs(hooks) do
		if hook[1] == frame then nativeHooks = nativeHooks + 1; assert(hook[2] == 'SetPoint') end
	end
	assert(nativeHooks == 1, 'Unexpected native hooks/cast event engine')
	local writes = count
	combat = true; db.monkResourceCastBarHeight = 20; feature:RefreshSettings(); Drain()
	assert(count == writes and feature._pendingApply)
	-- Native casts/channels keep their existing engine and state. Structural
	-- work cannot run during empowered casts, combat or Edit Mode.
	combat = false; frame.reverseChanneling = true
	feature:ApplyStyle(); assert(count == writes)
	frame.reverseChanneling = nil; feature:ApplyStyle(); assert(frame.height == 20)
	for _, id in ipairs({ 268, 270, 269 }) do
		spec = id; prd.height = id == 268 and 65 or id == 270 and 15 or 40; feature:ApplyStyle()
		assert(frame.point[2] == shared.host and shared.host.height == 33 and shared.host.point[2] == prd
			and shared.host.point[3] == 'BOTTOM' and shared.host.point[5] - shared.host.height == (id == 268 and -10.5 or -19),
			'Brewmaster extra native Stagger row was not compensated, or WW was moved')
	end
	-- Mistweaver has no upper class-resource row. Keep Mana exactly where
	-- it was, but close the unused slot between Mana and the cast bar.
	spec = 270
	db.enablePersonalResourceBars, db.personalResourcePower, db.personalResourceEnergyBelowSegments = true, true, true
	feature:ApplyStyle()
	assert(frame.point[2] == shared.host and frame.point[3] == 'BOTTOM' and frame.point[5] == shared.powerHeight + 4,
		'Mistweaver still reserves a Chi/Stagger row between Mana and its cast bar')
	local mwWrites = count
	combat = true; feature:ApplyStyle(); assert(count == mwWrites, 'Mistweaver anchor changed during combat')
	combat = false
	prd.PowerBar = {}
	db.personalResourceEnergyBelowSegments = false; feature:ApplyStyle()
	assert(frame.point[2] == prd.PowerBar and frame.point[3] == 'TOP' and frame.point[5] == 4,
		'Mistweaver without the bottom mirror does not follow native Mana')
	spec = 269; feature:ApplyStyle()
	assert(frame.point[2] == shared.host and frame.point[3] == 'TOP' and frame.point[5] == 4,
		'Mistweaver compact positioning leaked into Windwalker')
	-- The actual native height difference is the extra alternate row + padding.
	-- Check rendered bottoms for each native vertical anchor, not just constant
	-- mock heights/relative points (the earlier fixture missed this distinction).
	for _, anchor in ipairs({ 'TOP', 'CENTER', 'BOTTOM' }) do
		local fraction = anchor == 'TOP' and 1 or anchor == 'BOTTOM' and 0 or .5
		prd.point[1], prd.point[3] = anchor, anchor
		local bottom
		for _, id in ipairs({ 269, 268 }) do
			spec = id; feature:ApplyStyle()
			local nativeHeight = 42 + (id == 268 and 19 or 0)
			local renderedBottom = -fraction * nativeHeight + shared.host.point[5] - shared.host.height
			if bottom then assert(renderedBottom == bottom - 1, 'Brewmaster two-physical-pixel adjustment changed at a different vertical anchor') end
			bottom = renderedBottom
		end
	end
	spec = 269; prd.point[1], prd.point[3] = 'CENTER', 'CENTER'; feature:ApplyStyle()
	ns.GetSegmentedResourceDisplay, ns.GetStaggerResourceDisplay = nil, nil
	feature:ApplyStyle(); assert(frame.point[2] == shared.host, 'Missing resources changed the shared cast slot')
	prd:SetPoint('CENTER', ui, 'CENTER', 40, -300); Drain()
	assert(shared.host.point[2] == prd and shared.host.point[3] == 'BOTTOM' and shared.host.point[5] == 14,
		'Shared resource layout stopped following the actual PRD bottom after Edit Mode movement')
	feature:RestoreStyle(true) -- Existing EditMode.Enter path restores location.
	assert(frame.point[1] == 'CENTER' and frame.point[2] == ui and frame.point[5] == -100)
	editing = true; writes = count; feature:ApplyStyle(); assert(count == writes)
	editing = false
	frame:SetPoint('CENTER', ui, 'CENTER', 15, -150); Drain()
	feature:RestoreStyle(true)
	assert(frame.point[4] == 15 and frame.point[5] == -150, 'Edit Mode location was overwritten by stale snapshot')
	feature:ApplyStyle()
	frame:SetPoint('CENTER', ui, 'CENTER', 30, -175); Drain()
	db.monkResourceCastBar = false; feature:RefreshSettings(); Drain()
	assert(frame.point[4] == 30 and frame.point[5] == -175)
	assert(feature._enabled == normalEnabled, 'Resource toggle changed the saved ordinary cast-bar enable choice')
	assert(db.enablePlayerCastBar == normalEnabled and frame.width == 240 and frame.height == 18)
	class = 'ROGUE'; db.monkResourceCastBar = true
	assert(not ns.IsMonkResourceCastBarEnabled() and not ns.GetMonkResourceCastBarLayout())
	assert(casts > 0)
end
Case(false); Case(true)
local core, toc, settings = Read('Core/Core.lua'), Read('BetterUI.toc'), Read('Core/Settings.lua')
assert(core:find('monkResourceCastBar = false', 1, true) and core:find('"monkResourceCastBar",', 1, true))
assert(toc:find('Modules/CastBars/MonkResourceCastBar.lua\nModules/CastBars/PlayerCastBar.lua', 1, true))
assert(settings:find('"monkCastBar", "Monk: Resource Cast Bar"', 1, true))
print('PASS Monk resource cast bar: all specs, resource/fallback placement, shared width/height, native cast-bar reuse, combat/empower/Edit Mode guards, anchor recovery and independent normal-style restoration')
