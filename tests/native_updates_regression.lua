-- Run from the repository with Lua 5.1: lua tests/native_updates_regression.lua
-- Counts production callback/setter work against the preserved review baseline.
-- Mocks do not validate WoW rendering, protected execution, or actual CPU time.
local root = (arg[1] or '.') .. '/'
local baseline = 'ae1019b3506d7278673c0f1e95d231b0cb14c8a3'
local function read(path)
	local file = assert(io.open(path)); local text = file:read('*a'); file:close(); return text
end
local function old(file)
	local pipe = assert(io.popen('git show ' .. baseline .. ':' .. file))
	local text = pipe:read('*a'); pipe:close(); return text
end
local function section(source, first, following)
	local start = assert(source:find(first, 1, true), first)
	local finish = assert(source:find(following, start + #first, true), following)
	return source:sub(start, finish - 1)
end

local function countLegacyPower(source, powerToken)
	local env = setmetatable({ Feature = {} }, { __index = _G })
	local calls = 0
	env.UpdateDisplay = function() calls = calls + 1 end
	env.ApplyDesiredState = function() end
	env.issecretvalue = function(value) return type(value) == 'table' end
	local driver = { RegisterEvent = function() end, RegisterUnitEvent = function() end, SetScript = function(self, _, callback) self.callback = callback end }
	env.CreateFrame = function() return driver end
	local text = section(source, 'local driver = CreateFrame(', 'if NS.OnSettingChanged then')
	local loader = assert(loadstring(text)); setfenv(loader, env); loader()
	for _ = 1, 20 do driver.callback(driver, 'UNIT_POWER_UPDATE', 'player', 'ENERGY') end
	local unrelated = calls
	driver.callback(driver, 'UNIT_POWER_UPDATE', 'player', powerToken)
	driver.callback(driver, 'UNIT_MAXPOWER', 'player', powerToken)
	driver.callback(driver, 'UNIT_POWER_UPDATE', 'player', {})
	assert(calls == unrelated + 3, 'Relevant/unknown power events were lost')
	return unrelated
end

local sharedResourceSource = read(root .. 'ClassResourceBars.lua')
local sharedResourceSection = section(sharedResourceSource,
	'local function ShouldUpdateForPowerEvent(', 'for _, resourceConfig in ipairs(resources) do')
local sharedEnv = setmetatable({ issecretvalue = function(value) return type(value) == 'table' end }, { __index = _G })
local sharedLoader = assert(loadstring(sharedResourceSection .. '\nreturn ShouldUpdateForPowerEvent'))
setfenv(sharedLoader, sharedEnv)
local shouldUpdate = sharedLoader()
for _, spec in ipairs({ { 'ChiBar.lua', 'CHI' }, { 'ComboPointBar.lua', 'COMBO_POINTS' } }) do
	local before = countLegacyPower(old(spec[1]), spec[2])
	local resource = { powerToken = spec[2], usesFrequentPower = spec[2] == 'COMBO_POINTS' }
	local after = 0
	for _ = 1, 20 do if shouldUpdate(resource, 'UNIT_POWER_UPDATE', 'ENERGY') then after = after + 1 end end
	assert(shouldUpdate(resource, 'UNIT_POWER_UPDATE', spec[2]), 'Relevant power event was lost')
	assert(shouldUpdate(resource, 'UNIT_POWER_UPDATE', nil), 'Unknown power event was lost')
	assert(shouldUpdate(resource, 'UNIT_POWER_UPDATE', {}), 'Secret power event was lost')
	assert(shouldUpdate(resource, 'UNIT_POWER_FREQUENT', spec[2]) == resource.usesFrequentPower,
		'Frequent-power event policy does not match the resource adapter')
	assert(before == 20 and after == 0, 'Unrelated power triggers still redraw resource bars')
	print(('PASS %s -> ClassResourceBars.lua: unrelated energy-event redraws %d -> %d; own-resource and secret/unknown payloads preserved'):format(spec[1], before, after))
end

local function countSourceRows(source)
	local env = setmetatable({ Feature = { _enabled = true }, WINDOW_BACKGROUND = {} }, { __index = _G })
	local rows = 0
	local window = { Background = { SetAlpha = function() end } }
	window.ScrollBox = { ForEachFrame = function(_, callback) callback({}) end }
	function env.TrackEntry() rows = rows + 1 end
	function env.HookScrollBox(box) box:ForEachFrame(env.TrackEntry) end
	env.CaptureWindow, env.SetFlatTexture = function() end, function() end
	env.HideWindowScrollBar = function() end
	local text = section(source, 'local function StyleSourceWindow(', 'local function StyleSessionWindow(') .. '\nreturn StyleSourceWindow'
	local loader = assert(loadstring(text)); setfenv(loader, env); loader()(window)
	return rows
end
assert(countSourceRows(old('DamageMeter.lua')) == 2 and countSourceRows(read(root .. 'DamageMeter.lua')) == 1, 'Detail window enumerates its rows twice')
print('PASS damage detail window: existing row traversals 2 -> 1')

local function portalRefresh(source)
	local env = setmetatable({ Portals = {} }, { __index = _G })
	local stats, cooldowns = 0, 0
	env.ChallengesFrame = { DungeonIcons = { {}, {}, {}, {} } }
	env.InCombatLockdown, env.IsEnabled, env.IsPlayerSpell = function() return false end, function() return true end, function() return true end
	function env.Portals:GetPortalSpell() return 123 end
	function env.Portals:UpdatePortalCooldown() cooldowns = cooldowns + 1 end
	function env.Portals:UpdateIcon() stats = stats + 1 end
	local text = section(source, 'function Portals:UpdateVisibleIcons()', 'function Portals:InstallHook()')
		.. section(source, 'function Portals:OnEvent(', 'function Portals:Enable()')
	local loader = assert(loadstring(text)); setfenv(loader, env); loader()
	env.Portals:OnEvent('SPELL_UPDATE_COOLDOWN')
	return stats, cooldowns
end
local oldPortal = portalRefresh(old('MythicPlusTweaks.lua'))
local newPortal, cools = portalRefresh(read(root .. 'MythicPlusTweaks.lua'))
assert(oldPortal == 4 and newPortal == 0 and cools == 4, 'Portal cooldown change still performs full stats/security styling')
print('PASS portal cooldown event: full icon refreshes 4 -> 0; four cooldown updates retained')
local function staggerFrames(source, verifyFallback)
	local updates, current, maximum = 0, 100, 1000
	local native = { alpha = 0 }
	local state = { styled = true, source = native, sourceAlpha = 1, targetAlpha = 1,
		target = { alpha = 0 }, display = { shown = true }, leftText = {}, rightText = {} }
	function native:GetAlpha() return self.alpha end
	function native:SetAlpha(alpha) self.alpha = alpha end
	function state.target:GetAlpha() return self.alpha end
	function state.target:SetAlpha(alpha) self.alpha = alpha end
	function state.target:IsShown() return true end
	function state.display:SetShown(shown) self.shown = shown end
	function state.display:Hide() self.shown = false end
	function state.display:SetValue() updates = updates + 1 end
	function state.display:SetMinMaxValues() end
	function state.leftText:SetText() end
	function state.rightText:SetText() end
	local env = setmetatable({ state = state, Feature = { _enabled = true } }, { __index = _G })
	env.IsBrewmaster = function() return true end
	env.RefreshSourceBar = function() native.alpha = 0; return native end
	env.ApplyGeometry, env.ApplyStaggerColor = function() end, function() end
	env.UnitStagger, env.UnitHealthMax = function() return current end, function() return maximum end
	env.FormatStagger = tostring
	env.issecretvalue = function(value) return type(value) == 'table' end
	local text = section(source, 'local function UpdateDisplay()', 'local function InstallUpdateHook(') .. '\nreturn UpdateDisplay'
	local loader = assert(loadstring(text)); setfenv(loader, env); local update = loader()
	for _ = 1, 20 do update() end
	local initial = updates
	current = 200; update(); assert(updates == initial + 1, 'Changed Stagger did not redraw')
	current = {}; update(); local cleared = updates
	if verifyFallback then
		assert(state.target.alpha == 1 and native.alpha == 1 and not state.display.shown,
			'Restricted Stagger left native and replacement displays hidden')
	end
	current = 200; update(); assert(updates == cleared + 1, 'Same value after restriction did not redraw')
	maximum = 2000; local before = updates; update(); assert(updates == before + 1, 'Max-health changes were lost')
	return initial
end
assert(staggerFrames(old('StaggerBar.lua')) == 20 and staggerFrames(read(root .. 'StaggerBar.lua'), true) == 1, 'Unchanged public Stagger values still reformat/redraw')
print('PASS Stagger stable samples: data redraws 20 -> 1; changed pool, maximum health and secrecy transitions retained')

local function containerStyles(source)
	local container = { Header = { Text = {} } }
	local count = 0
	local env = setmetatable({ TrackerFeature = { _enabled = true }, headerFonts = {}, hookedContainers = { [container] = true } }, { __index = _G })
	env._G = env
	env.ObjectiveTrackerFrame = container
	env.ObjectiveTrackerManager = { containers = { [container] = true } }
	env.IsAccessible = function(value) return value ~= nil end
	env.StyleTree = function() count = count + 1 end
	env.SetSectionBackgroundShown, env.RefreshEditModeTrackerVisibility = function() end, function() end
	local text = section(source, 'local function StyleContainers()', 'RefreshTrackerStyle = function()') .. '\nreturn StyleContainers'
	local loader = assert(loadstring(text)); setfenv(loader, env); loader()()
	return count
end
assert(containerStyles(old('ObjectiveTracker.lua')) == 2 and containerStyles(read(root .. 'ObjectiveTracker.lua')) == 1, 'Main objective container styled twice via alias')
print('PASS objective root also in manager registry: header styling 2 -> 1')

local function runUnitQueues(source, fullFirst)
	local env = setmetatable({}, { __index = _G })
	env._G = env
	local timers, styled, full = {}, {}, 0
	env.Feature = { _enabled = true }
	env.pendingCompactFrames = {}
	env.InCombatLockdown = function() return false end
	env.IsEditModeActive = function() return false end
	env.IsSupportedCompactFrame = function(frame) return frame and frame.supported end
	env.StyleCompactFrame = function(frame)
		if frame then styled[frame] = (styled[frame] or 0) + 1 end
	end
	env.StyleLegacyFrames = function() full = full + 1 end
	env.C_Timer = { After = function(_, callback) timers[#timers + 1] = callback end }
	local first, second, dynamic = { supported = true }, { supported = true }, { supported = true }
	env.CompactPartyFrameMember1, env.CompactRaidGroup1Member1 = first, second
	env.CompactRaidFrameContainer = { ApplyToFrames = function(_, kind, callback)
		callback(second); callback(dynamic)
	end }
	env.CompactUnitFrame_UpdateAll = function() end
	env.CompactUnitFrame_SetUpFrame = function(frame, setup)
		setup(frame); env.CompactUnitFrame_UpdateAll(frame)
	end
	env.hooksecurefunc = function(object, method, callback)
		if type(object) == 'string' then callback, method, object = method, object, env end
		local original = assert(object[method])
		object[method] = function(...) original(...); callback(...) end
	end
	local chunk = section(source, 'local function StyleCompactFrames()', 'local function RestoreCompactFrames()')
		.. section(source, 'local function QueueApply()', 'function Feature:Refresh()')
		.. '\nreturn InstallHooks, QueueApply, QueueCompactFrame'
	local loader = assert(loadstring(chunk)); setfenv(loader, env)
	local install, queueAll, queueFrame = loader()
	install()
	if fullFirst then queueAll() end
	for _ = 1, 20 do env.CompactUnitFrame_SetUpFrame(first, function() end) end
	assert(not next(styled), 'Styling ran inside Blizzard setup')
	for _, callback in ipairs(timers) do callback() end
	return full, styled[first] or 0, styled[second] or 0, styled[dynamic] or 0, queueFrame, env
end
local oldFull, oldFirst = runUnitQueues(old('UnitFrames.lua'))
local full, first, second = runUnitQueues(read(root .. 'UnitFrames.lua'))
assert(oldFull == 1 and full == 0 and first == 1 and second == 0, 'Setup does not stay targeted/coalesced')
local mergedFull, mergedFirst, mergedSecond, dynamic = runUnitQueues(read(root .. 'UnitFrames.lua'), true)
assert(mergedFull == 1 and mergedFirst == 1 and mergedSecond == 1 and dynamic == 1, 'Global pass duplicates or loses pending frames')
print(('PASS compact setup burst: legacy passes %d -> %d; affected-frame styling %d -> %d; global traversal deduplicated'):format(oldFull, full, oldFirst, first))

local function runScans(source, startup, cancel, upgrade)
	local callbacks, count = {}, 0
	local env = setmetatable({ Feature = { _enabled = true }, SCAN_RETRY_DELAYS = { 0, 0.2, 1 }, IMMEDIATE_SCAN_DELAYS = { 0 } }, { __index = _G })
	env.ScanCooldownManager = function() count = count + 1 end
	env.C_Timer = { After = function(delay, callback) callbacks[#callbacks + 1] = { delay, callback } end }
	local text = section(source, 'local function QueueScan(', 'function Feature:GetTrackedBarBuffs()') .. '\nreturn QueueScan'
	local loader = assert(loadstring(text)); setfenv(loader, env)
	local queue = loader()
	for _ = 1, 20 do queue(startup) end
	if upgrade then queue(true) end
	if cancel then env.Feature._enabled = false; env.Feature._scanGeneration = env.Feature._scanGeneration + 1 end
	for _, entry in ipairs(callbacks) do entry[2]() end
	return count, #callbacks
end
local oldScans = runScans(old('CooldownManager.lua'), false)
local newScans = runScans(read(root .. 'CooldownManager.lua'), false)
assert(oldScans == 3 and newScans == 1, 'Stable layout still repeats delayed scans')
assert(runScans(read(root .. 'CooldownManager.lua'), true) == 3, 'Initialization retries were lost')
assert(runScans(read(root .. 'CooldownManager.lua'), true, true) == 0, 'Cancelled scan generation still executes')
assert(runScans(read(root .. 'CooldownManager.lua'), false, false, true) == 4, 'Structural request during a queued live scan lost its loading retries')
print(('PASS stable CDM scan burst: scans %d -> %d; three loading retries and cancellation retained'):format(oldScans, newScans))

local function healthFixture(source, missing, checkDisabled)
	local env = setmetatable({}, { __index = _G }); env._G = env
	local callbacks, timers, reads = {}, {}, 0
	local methods = {}
	function methods:RegisterEvent() end
	function methods:RegisterUnitEvent(event, unit)
		self.unitEvents = self.unitEvents or {}; self.unitEvents[event] = unit
	end
	function methods:SetScript(name, callback) self[name] = callback end
	function methods:SetPoint() end
	function methods:SetJustifyH() end
	function methods:SetJustifyV() end
	function methods:SetFont() end
	function methods:GetFont() return 'native', 12 end
	function methods:GetTextColor() return 1, 1, 1, 1 end
	function methods:SetTextColor() end
	function methods:SetAlpha(alpha) self.alpha = alpha end
	function methods:SetShown(shown) self.shown = shown end
	function methods:SetText(text) self.text = text end
	function methods:GetText() return '75%' end
	function methods:GetParent() return self.parent end
	function methods:SetValue() end
	function methods:SetMinMaxValues() end
	local function object() return setmetatable({}, { __index = methods }) end
	function methods:CreateFontString() local child = object(); child.parent = self; return child end
	local hb = object(); hb.TextString, hb.LeftText, hb.RightText = object(), object(), object()
	hb.TextString.parent = hb
	env.PlayerFrame = { healthbar = not missing and hb or nil }
	env.UnitHealth = function() reads = reads + 1; return 123 end
	env.UnitGetTotalAbsorbs = function() return 42 end
	env.AbbreviateNumbers = tostring
	env.C_Timer = {
		After = function(_, callback) callbacks[#callbacks + 1] = callback end,
		NewTicker = function(_, callback)
			local timer = { callback = callback, Cancel = function(self) self.cancelled = true end }
			timers[#timers + 1] = timer; return timer
		end,
	}
	env.hooksecurefunc = function(obj, key, callback)
		local original = assert(obj[key]); obj[key] = function(...) original(...); callback(...) end
	end
	local driver
	env.CreateFrame = function() driver = object(); return driver end
	local loader = assert(loadstring(source)); setfenv(loader, env)
	local ns = { Features = {} }; loader('BetterUI', ns)
	local feature = ns.Features.HealthBar
	if checkDisabled then
		for _, event in ipairs({ 'UNIT_HEALTH', 'UNIT_MAXHEALTH', 'UNIT_AURA', 'UNIT_ABSORB_AMOUNT_CHANGED' }) do
			assert(driver.unitEvents[event] == 'player', 'Native player-event filtering was lost')
		end
	end
	feature:Enable()
	reads = 0
	if missing then
		for _ = 1, 8 do driver.OnEvent(driver, 'PLAYER_ENTERING_WORLD') end
		feature:Disable()
		return #timers, timers
	end
	for _ = 1, 20 do
		hb:SetValue(100); hb:SetMinMaxValues(0, 100)
		driver.OnEvent(driver, 'UNIT_HEALTH', 'player')
		driver.OnEvent(driver, 'UNIT_ABSORB_AMOUNT_CHANGED', 'player')
	end
	for _, callback in ipairs(callbacks) do callback() end
	local refreshed = reads
	feature:Disable()
	local alpha = hb.TextString.alpha
	if checkDisabled then hb.TextString.SetAlpha = function() error('Disabled health event mutated native text') end end
	driver.OnEvent(driver, 'UNIT_HEALTH', 'player')
	return refreshed, hb.__BUI_HPCenter.text, alpha
end
local oldHealth = healthFixture(old('HealthBar.lua'), false)
local newHealth, healthText, restoredAlpha = healthFixture(read(root .. 'HealthBar.lua'), false, true)
assert(oldHealth == 80 and newHealth == 1 and healthText == '123' and restoredAlpha == 1, 'Health updates were not coalesced or changed displayed state')
local oldRetries = healthFixture(old('HealthBar.lua'), true)
local newRetries, newTimers = healthFixture(read(root .. 'HealthBar.lua'), true)
assert(oldRetries == 8 and newRetries == 1 and newTimers[1].cancelled, 'Attachment retries overlap or survive disable')
print(('PASS health burst: updates %d -> %d; attach tickers %d -> %d; disabled native-text writes removed'):format(oldHealth, newHealth, oldRetries, newRetries))

local function actionFixture(file, source, updated)
	local env = setmetatable({}, { __index = _G }); env._G = env
	local callbacks, writes, combat = {}, 0, false
	local region = { alpha = 0.8, shown = true }
	function region:GetAlpha() return self.alpha end
	function region:IsShown() return self.shown end
	function region:SetAlpha(value) self.alpha = value; writes = writes + 1 end
	function region:SetShown(value) self.shown = value; writes = writes + 1 end
	env.ActionButton1 = { Name = region, GetNormalTexture = function() return region end }
	env.BetterUIDB = { hideActionBarBorders = '1', hideActionBarMacroText = '1' }
	env.InCombatLockdown = function() return combat end
	env.C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end }
	local frame = { RegisterEvent = function() end, SetScript = function(self, name, callback) self[name] = callback end }
	env.CreateFrame = function() return frame end
	local ns = { Features = {} }
	local loader = assert(loadstring(source)); setfenv(loader, env); loader('BetterUI', ns)
	local feature = ns.Features.ActionBarBorders or ns.Features.ActionBarMacroText
	feature:Enable(); writes = 0
	for _ = 1, 20 do frame.OnEvent(frame, 'ACTIONBAR_SLOT_CHANGED', 1) end
	local count = #callbacks
	for _, callback in ipairs(callbacks) do callback() end
	local calls = writes
	if updated then
		assert(region.alpha == 0 or region.shown == false, 'Selected action region was not hidden')
		env.BetterUIDB.hideActionBarBorders, env.BetterUIDB.hideActionBarMacroText = '', ''
		feature:Apply()
		assert(region.alpha == 0.8 and region.shown == true, 'Deselected action region did not restore')
		env.BetterUIDB.hideActionBarBorders, env.BetterUIDB.hideActionBarMacroText = '1', '1'
		combat = true; callbacks = {}; frame.OnEvent(frame, 'ACTIONBAR_SLOT_CHANGED', 1)
		for _, callback in ipairs(callbacks) do callback() end
		assert(region.alpha == 0 or region.shown == false, 'Existing combat cosmetic behavior was lost')
		combat = false
		feature:Disable(); writes = 0; callbacks = {}; frame.OnEvent(frame, 'ACTIONBAR_SLOT_CHANGED', 1)
		for _, callback in ipairs(callbacks) do callback() end
		assert(writes == 0, 'Disabled action modifier reactivated')
	end
	return count, calls
end
for _, file in ipairs({ 'ActionBarBorderHider.lua', 'ActionBarMacroTextHider.lua' }) do
	local oldTimers, oldWrites = actionFixture(file, old(file), false)
	local newTimers, newWrites = actionFixture(file, read(root .. file), true)
	assert(oldTimers == 20 and newTimers == 1 and oldWrites == 40 and newWrites == 1, 'Action event fan-out or restore/reapply still redundant')
	print(('PASS %s slot burst: delayed callbacks %d -> %d; writes per region %d -> %d; deselection/combat/disable verified'):format(file, oldTimers, newTimers, oldWrites, newWrites))
end
