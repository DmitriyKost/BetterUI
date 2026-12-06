-- lua tests/history_performance_settings_regression.lua .
local root = (arg[1] or '.') .. '/'
local function Read(name)
	local f = assert(io.open(root .. name)); local text = f:read('*a'); f:close(); return text
end
local function Section(source, first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local objects = {}
local function Object(kind, parent)
	local o = { scripts = {}, kind = kind, parent = parent, shown = true }
	setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Enable') or key:match('^Register') then return function() end end
	end })
	objects[#objects + 1] = o
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:HookScript(event, fn)
		local previous = self.scripts[event]
		self.scripts[event] = function(self, ...) if previous then previous(self, ...) end; fn(self, ...) end
	end
	function o:CreateFontString() return Object('FontString', self) end
	function o:CreateTexture() return Object('Texture', self) end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetText(text) self.text = text end
	function o:GetText() return self.text or '' end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetEnabled(value) self.enabled = value end
	function o:SetMinMaxValues(low, high) self.low, self.high, self.value = low, high, low end
	function o:SetValue(value)
		if value == self.value then return end
		self.value = value
		if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
	end
	function o:GetValue() return self.value end
	function o:HasFocus() return self.focus == true end
	function o:ClearFocus() self.focus = false end
	function o:GetFont() return 'test-font', 12, '' end
	function o:GetStringWidth() return 120 end
	function o:GetStringHeight() return 16 end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:ClearAllPoints() end
	if kind == 'Slider' then o.Text, o.Low, o.High = Object('FontString'), Object('FontString'), Object('FontString') end
	if kind == 'CheckButton' then o.Text = Object('FontString') end
	return o
end
local db = { enableSpellHistory = true, spellHistoryIconSize = 42, spellHistoryQueueSize = 9,
	spellHistoryLocked = false, spellHistoryRecordWorld = false, spellHistoryRecordDungeons = true,
	enablePerformanceMonitor = true, perfShowFPS = true, perfShowHomeMS = false, perfShowWorldMS = true,
	perfFontSize = 15, perfUpdateInterval = 0.73, perfLocked = false, perfUseClassColor = true, perfVertical = false }
db.enableUnitFrames, db.unitFramesHidePlayerName, db.unitFramesHidePlayerLevel = false, true, false
db.unitFramesHideHighLevels, db.unitFramesHidePlayerPartyFrame = true, true
local calls = { SpellHistory = 0, Performance = 0, GeneralUtility = 0, PlayerCastBar = 0, EditModeStyle = 0 }
local unitEnables, unitDisables = 0, 0
local meterColorRefreshes = 0
local ns = { DB = db, Features = {},
	ApplySettings = function() error('Settings called addon-wide ApplySettings') end,
	FireSettingChanged = function() error('Settings dispatched unrelated feature listeners') end,
}
ns.EditModeStyle = { RefreshSettings = function() calls.EditModeStyle = calls.EditModeStyle + 1 end }
ns.AddonEditMode = {}
for _, name in ipairs({ 'SpellHistory', 'Performance', 'GeneralUtility', 'PlayerCastBar' }) do
	ns.Features[name] = { RefreshSettings = function() calls[name] = calls[name] + 1 end }
end
ns.Features.UnitFrames = {
	Enable = function() unitEnables = unitEnables + 1 end,
	Disable = function() unitDisables = unitDisables + 1 end,
}
ns.Features.DamageMeter = { RefreshClassColors = function() meterColorRefreshes = meterColorRefreshes + 1 end }
local env = setmetatable({ BetterUIDB = db,
	InCombatLockdown = function() return false end,
	UnitClassBase = function() return 'MONK' end,
	CreateFrame = function(kind, _, parent) return Object(kind, parent) end,
	CreateCollapsibleSection = function() local section = Object('Frame'); section.Content = Object('Frame'); return section end,
}, { __index = _G }); env._G = env
local styleLoader = assert(loadstring(Read('Modules/Reminders/ReminderStyle.lua'))); setfenv(styleLoader, env); styleLoader('BetterUI', ns)
local partyMenu
env.MenuUtil = { CreateContextMenu = function(_, build)
	partyMenu = {}; build(nil, { CreateRadio = function(_, caption, selected, choose)
		partyMenu[#partyMenu + 1] = { caption = caption, choose = choose }
	end })
end }
local settings = Read('Core/Settings.lua')
local helper = Section(settings, 'local ADDON_NAME, NS = ...', 'local function ParseActionBarIDs(')
local body = Section(settings, '\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "unitFrames"',
	'\tif NS.Features.PlayerAuraBlacklist then')
	.. Section(settings, '\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "editMode"',
	'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "playerCastBar"')
	.. Section(settings, '\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "playerCastBar"',
	'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "bossAbilities"')
	.. Section(settings, '\tif UnitClassBase("player") == "MONK" then\n\t\tlocal section = CreateCollapsibleSection(panel, root, "monkCastBar"',
	'\tif UnitClassBase("player") == "ROGUE" then\n\t\tlocal section = CreateCollapsibleSection(panel, root, "bladeFlurry"')
	.. Section(settings, '\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "generalUtility"',
	'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "mythicPlus"')
	.. Section(settings, '\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "performance"',
	'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "objectiveTracker"')
local loader = assert(loadstring(helper .. '\nreturn function(panel, root)\n' .. body .. '\nend'))
setfenv(loader, env)
local panel = { _buiChecks = {} }
loader('BetterUI', ns)(panel, Object('Frame'))
assert(not panel._buiSpellHistoryLocked.shown and not panel._buiPerfLocked.shown and not panel._buiGeneralUtilityLocked.shown,
	'Edit Mode pilots still expose legacy unlock controls')
assert(calls.SpellHistory == 0 and calls.Performance == 0, 'Settings construction refreshed features')
assert(calls.GeneralUtility == 0 and db.generalUtilityIconSize == nil and db.generalUtilitySpacing == nil,
	'Utility initialization saved an override or refreshed trackers')
assert(calls.PlayerCastBar == 0 and db.playerCastBarWidth == nil and db.playerCastBarHeight == nil,
	'Cast bar settings construction wrote fallback dimensions or refreshed styling')
assert(not panel._buiPlayerCastBarWidth.enabled and not panel._buiPlayerCastBarHeight.enabled)
db.enablePlayerCastBar, db.playerCastBarWidth, db.playerCastBarHeight = true, 206, 17
panel._buiRefreshPlayerCastBarEnabledState()
assert(calls.PlayerCastBar == 0 and panel._buiPlayerCastBarWidth.value == 206 and panel._buiPlayerCastBarHeight.value == 17,
	'Read-only cast bar refresh applied styling or changed saved sizes')
panel._buiPlayerCastBarWidth:SetValue(207)
assert(db.playerCastBarWidth == 207 and calls.PlayerCastBar == 1 and calls.Performance == 0,
	'Cast width edit was not exact or refreshed another module')
panel._buiPlayerCastBarHeight:SetValue(21)
assert(db.playerCastBarHeight == 21 and calls.PlayerCastBar == 2)
db.enableGeneralUtility = true
db.generalUtilityPosition = { x = 123, y = -456 }
panel._buiRefreshGeneralUtilityEnabledState()
assert(calls.GeneralUtility == 0, 'Utility read-only refresh triggered tracker updates')
panel._buiGeneralUtilitySliders[1]:SetValue(48)
assert(db.generalUtilityIconSize == 48 and calls.GeneralUtility == 1 and calls.SpellHistory == 0 and calls.Performance == 0)
local checks = {}; for _, check in ipairs(panel._buiChecks) do checks[check._key] = check end
checks.enablePlayerCastBar:SetChecked(false); checks.enablePlayerCastBar.scripts.OnClick(checks.enablePlayerCastBar)
assert(calls.PlayerCastBar == 3 and not panel._buiPlayerCastBarWidth.enabled and not panel._buiPlayerCastBarHeight.enabled)
assert(db.playerCastBarWidth == 207 and db.playerCastBarHeight == 21, 'Disabling cast styling cleared its dimensions')
assert(not settings:find('_buiPlayerCastBarSetWidthLabel', 1, true), 'OnShow still uses an unguarded cast-width callback')
local unitKeys = { 'unitFramesHidePlayerName', 'unitFramesHidePlayerLevel', 'unitFramesHideHighLevels', 'unitFramesHidePlayerPartyFrame' }
assert(unitEnables == 0 and unitDisables == 0, 'Building Unit Frames controls applied styling')
assert(checks.unitFramesDimClassColors.Text:GetText() == 'Dim Native Health Colors',
	'Native health rename did not retain the existing saved toggle key')
assert(checks.unitFramesDimPowerColors and not checks.unitFramesDimPowerColors.checked and not checks.unitFramesDimPowerColors.enabled,
	'Power-color dimming should default off alongside the disabled unit-frame appearance controls')
for _, key in ipairs(unitKeys) do
	assert(checks[key].enabled == false, 'Unit Frames child remains enabled with parent off: ' .. key)
	assert(checks[key].checked == db[key], 'Unit Frames initial preference was lost: ' .. key)
end
checks.enableUnitFrames:SetChecked(true); checks.enableUnitFrames.scripts.OnClick(checks.enableUnitFrames)
assert(unitEnables == 1 and unitDisables == 0 and calls.GeneralUtility == 1, 'Unit Frames toggle refreshed unrelated features')
for _, key in ipairs(unitKeys) do assert(checks[key].enabled) end
panel._buiRefreshUnitFramesEnabledState()
assert(unitEnables == 1, 'Refreshing Unit Frames dependencies reapplied styling')
checks.unitFramesHidePlayerLevel:SetChecked(true)
checks.unitFramesHidePlayerLevel.scripts.OnClick(checks.unitFramesHidePlayerLevel)
assert(db.unitFramesHidePlayerLevel and unitEnables == 2 and calls.Performance == 0)
checks.enableUnitFrames:SetChecked(false); checks.enableUnitFrames.scripts.OnClick(checks.enableUnitFrames)
assert(unitDisables == 1 and unitEnables == 2)
for _, key in ipairs(unitKeys) do
	assert(not checks[key].enabled and db[key] == true, 'Disabling Unit Frames reset a saved child choice')
end
assert(meterColorRefreshes == 0, 'Unrelated unit-frame edits refreshed Damage Meter colors')
db.enableUnitFrames = true; panel._buiRefreshUnitFramesEnabledState()
checks.unitFramesDimClassColors:SetChecked(true); checks.unitFramesDimClassColors.scripts.OnClick(checks.unitFramesDimClassColors)
assert(db.unitFramesDimClassColors and meterColorRefreshes == 1, 'Dim Class Colors did not refresh existing Damage Meter rows')
checks.unitFramesDimClassColors:SetChecked(false); checks.unitFramesDimClassColors.scripts.OnClick(checks.unitFramesDimClassColors)
assert(db.unitFramesDimClassColors == false and meterColorRefreshes == 2)
local beforePower, beforeMeter = unitEnables, meterColorRefreshes
checks.unitFramesDimPowerColors:SetChecked(true); checks.unitFramesDimPowerColors.scripts.OnClick(checks.unitFramesDimPowerColors)
assert(db.unitFramesDimPowerColors and unitEnables == beforePower + 1 and meterColorRefreshes == beforeMeter,
	'Power-color toggle changed an unrelated feature or did not refresh unit frames')
checks.unitFramesDimPowerColors:SetChecked(false); checks.unitFramesDimPowerColors.scripts.OnClick(checks.unitFramesDimPowerColors)
assert(db.unitFramesDimPowerColors == false and meterColorRefreshes == beforeMeter)
db.enableUnitFrames = false; panel._buiRefreshUnitFramesEnabledState()
assert(not checks.unitFramesDimPowerColors.enabled)
checks.cooldownManagerBloodlustLockout:SetChecked(false)
checks.cooldownManagerBloodlustLockout.scripts.OnClick(checks.cooldownManagerBloodlustLockout)
assert(db.cooldownManagerBloodlustLockout == false and calls.GeneralUtility == 2)
assert(db.generalUtilityPosition.x == 123 and db.generalUtilityPosition.y == -456,
	'Utility tracker toggle reset saved placement')
db.enableGeneralUtility = false
panel._buiRefreshGeneralUtilityEnabledState()
assert(not panel._buiGeneralUtilitySliders[1].enabled and not checks.generalUtilityLocked.enabled)
db.perfFontSize, db.spellHistoryIconSize = 18, 44
panel._buiRefreshPerformanceEnabledState(); panel._buiRefreshSpellHistoryEnabledState()
assert(calls.SpellHistory == 0 and calls.Performance == 0, 'Read-only control refresh applied runtime changes')
assert(panel._buiPerfSegmentRows.fps.slider.value == 18 and panel._buiSpellHistoryIconSize.value == 44)
panel._buiPerfIntervalSlider:SetValue(0.83)
assert(math.abs(db.perfUpdateInterval - 0.83) < 0.000001 and calls.Performance == 1 and calls.SpellHistory == 0)
panel._buiSpellHistoryQueueSize:SetValue(7)
assert(db.spellHistoryQueueSize == 7 and calls.SpellHistory == 1 and calls.Performance == 1)
checks.perfShowWorldMS:SetChecked(false); checks.perfShowWorldMS.scripts.OnClick(checks.perfShowWorldMS)
assert(not db.perfShowWorldMS and calls.Performance == 2 and calls.SpellHistory == 1)
checks.enableSpellHistory:SetChecked(false); checks.enableSpellHistory.scripts.OnClick(checks.enableSpellHistory)
assert(not panel._buiSpellHistoryQueueSize.enabled and not checks.spellHistoryRecordDungeons.enabled)
assert(db.spellHistoryQueueSize == 7 and db.spellHistoryRecordDungeons, 'Disabling reset history preferences')
checks.enablePerformanceMonitor:SetChecked(false); checks.enablePerformanceMonitor.scripts.OnClick(checks.enablePerformanceMonitor)
assert(not panel._buiPerfIntervalSlider.enabled and db.perfFontSize == 18)

-- Execute the real Performance module: appearance refreshes reuse the timer;
-- interval changes replace it, and disabling all metrics stops sampling.
local timers, listeners = {}, {}
local runtime = { Features = {}, OnSettingChanged = function(fn) listeners[#listeners + 1] = fn end }
env.UIParent, env.TextStatusBarText = Object('Frame'), Object('FontString')
env.UnitClass = function() return 'Rogue', 'ROGUE' end
env.GetFramerate = function() return 100 end
env.GetNetStats = function() return 0, 0, 22, 33 end
env.wipe = function(t) for key in pairs(t) do t[key] = nil end end
env.C_Timer = { NewTicker = function(interval, callback)
	local timer = { interval = interval, callback = callback }
	function timer:Cancel() self.cancelled = true end
	timers[#timers + 1] = timer; return timer
end }
loader = assert(loadstring(Read('Core/Performance.lua'))); setfenv(loader, env); loader('BetterUI', runtime)
local perf = runtime.Features.Performance
db.enablePerformanceMonitor = true
perf:RefreshSettings()
assert(#timers == 1 and timers[1].interval == db.perfUpdateInterval)
db.perfFontSize = 20; perf:RefreshSettings()
assert(#timers == 1 and not timers[1].cancelled, 'Appearance change restarted sampling timer')
db.perfUpdateInterval = 0.33; perf:RefreshSettings()
assert(#timers == 2 and timers[1].cancelled and timers[2].interval == 0.33)
db.perfShowFPS, db.perfShowHomeMS, db.perfShowWorldMS = false, false, false
perf:RefreshSettings()
assert(timers[2].cancelled and not perf._ticker)
db.enablePerformanceMonitor = false; perf:RefreshSettings()
assert(not perf.frame.shown)
-- Bind the real segment runtime to the actual settings controls: per-row
-- size/order edits must stay targeted and late hidden/combat input must stop.
local originalPerf = ns.Features.Performance
ns.Features.Performance = perf
db.enablePerformanceMonitor, db.perfShowFPS = true, true
panel._buiRefreshPerformanceEnabledState()
local fpsRow = panel._buiPerfSegmentRows.fps
fpsRow.slider:SetValue(24)
assert(db.perfFontSizes.fps == 24 and db.perfFontSize == 20, 'Segment size overwrote legacy/shared font size')
fpsRow.Down.scripts.OnClick()
assert(db.perfSegmentOrder[1] == 'home' and db.perfSegmentOrder[2] == 'fps', 'Builder did not reorder actual monitor segments')
local oldCombat = env.InCombatLockdown
env.InCombatLockdown = function() return true end
fpsRow.slider:SetValue(25); fpsRow.Down.scripts.OnClick()
assert(db.perfFontSizes.fps == 24 and db.perfSegmentOrder[2] == 'fps', 'Late combat editor input changed monitor configuration')
env.InCombatLockdown = oldCombat
fpsRow.frame.parent.shown = false; fpsRow.slider:SetValue(26); fpsRow.Up.scripts.OnClick()
assert(db.perfFontSizes.fps == 24 and db.perfSegmentOrder[2] == 'fps', 'Hidden builder input changed monitor configuration')
fpsRow.frame.parent.shown = true
db.enablePerformanceMonitor = false; perf:Disable(); ns.Features.Performance = originalPerf

-- Execute the targeted Spell History refresh method without replacing cast
-- tracking or expiration code. Content changes clear only ineligible history.
local history = { _enabled = true }
local allowed, layouts, locks, clears = true, 0, 0, 0
function history:Enable() self._enabled = true end
function history:Disable() self._enabled = false end
function history:Clear() clears = clears + 1 end
function history:ApplyLayout() layouts = layouts + 1 end
function history:ApplyLock() locks = locks + 1 end
env.Feature, env.NS = history, runtime
env.CanRecordHere = function() return allowed end
loader = assert(loadstring(Section(Read('Modules/Combat/SpellHistory.lua'), 'function Feature:RefreshSettings()', 'function Feature:Disable()')))
setfenv(loader, env); loader()
db.enableSpellHistory = true; history:RefreshSettings()
assert(layouts == 1 and locks == 1 and clears == 0)
allowed = false; history:RefreshSettings()
assert(clears == 1)
db.enableSpellHistory = false; history:RefreshSettings()
assert(not history._enabled)
-- Exercise the targeted cast-bar entry point with its actual queued apply.
local castSource = Read('Modules/CastBars/PlayerCastBar.lua')
local cast = { _enabled = false }
local castDB = { enablePlayerCastBar = true }
local pending, blocked, applied, enabledCalls, disabledCalls = {}, false, 0, 0, 0
function cast:Enable() enabledCalls = enabledCalls + 1; self._enabled = true; self._pendingDisable = false end
function cast:Disable() disabledCalls = disabledCalls + 1; self._enabled = false end
function cast:ApplyStyle() applied = applied + 1 end
local castEnv = setmetatable({ Feature = cast, BetterUIDB = castDB, NS = {}, PlayerCastingBarFrame = {},
	IsStructuralUpdateBlocked = function() return blocked end,
	C_Timer = { After = function(_, fn) pending[#pending + 1] = fn end },
}, { __index = _G }); castEnv._G = castEnv
local castLoader = assert(loadstring(Section(castSource, 'local function QueueApply()', 'local function ArmRuntimeRefresh(')
	.. Section(castSource, 'function Feature:RefreshSettings()', 'function Feature:Disable()')))
setfenv(castLoader, castEnv); castLoader()
local function DrainCast()
	local callbacks = pending; pending = {}
	for _, callback in ipairs(callbacks) do callback() end
end
cast:RefreshSettings(); assert(enabledCalls == 1)
cast:RefreshSettings(); cast:RefreshSettings()
assert(#pending == 1 and applied == 0, 'Cast size edits were not coalesced')
blocked = true; DrainCast()
assert(applied == 0 and cast._pendingApply, 'Deferred cast size edit mutated the bar while blocked')
blocked = false; cast:RefreshSettings(); DrainCast()
assert(applied == 1, 'Safe cast size edit did not reach native styling path')
cast._pendingDisable = true; cast:RefreshSettings()
assert(enabledCalls == 2 and not cast._pendingDisable, 'Reenable did not cancel pending disable')
cast:RefreshSettings(); castDB.enablePlayerCastBar = false; cast:RefreshSettings(); DrainCast()
assert(disabledCalls == 1 and applied == 1, 'Disabled cast bar was restyled by a pending callback')
-- Native level-up listeners can restore template dimensions after styling.
-- Dispatch the real addon event handler after that reset and verify recovery
-- goes through the existing coalesced/combat-deferred path, not DB writes.
local castEvents, settleCalls = {}, 0
castEnv.eventFrame = {
	RegisterEvent = function(_, event) castEvents[event] = true end,
	RegisterUnitEvent = function() end,
	SetScript = function(_, _, callback) castEvents.dispatch = callback end,
}
castEnv.ArmStructuralSettle = function() settleCalls = settleCalls + 1 end
local handlerStart = assert(castSource:find('eventFrame:SetScript("OnEvent"', 1, true))
local levelLoader = assert(loadstring(Section(castSource, 'eventFrame:RegisterEvent("ADDON_LOADED")', 'eventFrame:SetScript("OnEvent"')
	.. castSource:sub(handlerStart)))
-- QueueApply is local to the tested entry-point chunk; expose its existing
-- public equivalent here so both paths still execute the real queued apply.
castEnv.QueueApply = function() cast:RefreshSettings() end
setfenv(levelLoader, castEnv); levelLoader()
assert(castEvents.PLAYER_LEVEL_UP, 'Player cast bar never observes level-up geometry resets')
castDB.enablePlayerCastBar, castDB.playerCastBarWidth, castDB.playerCastBarHeight = true, 307, 23
cast._enabled = true
castEnv.PlayerCastingBarFrame.width, castEnv.PlayerCastingBarFrame.height = 208, 11
function cast:ApplyStyle()
	applied = applied + 1
	castEnv.PlayerCastingBarFrame.width, castEnv.PlayerCastingBarFrame.height = castDB.playerCastBarWidth, castDB.playerCastBarHeight
end
castEvents.dispatch(nil, 'PLAYER_LEVEL_UP'); castEvents.dispatch(nil, 'PLAYER_LEVEL_UP')
assert(#pending == 1 and castEnv.PlayerCastingBarFrame.width == 208, 'Level recovery applies synchronously or duplicates queued work')
DrainCast(); assert(castEnv.PlayerCastingBarFrame.width == 307 and castEnv.PlayerCastingBarFrame.height == 23)
assert(castDB.playerCastBarWidth == 307 and castDB.playerCastBarHeight == 23 and settleCalls == 2)
blocked = true; local beforeLevel = applied; local beforeSettle = settleCalls
castEvents.dispatch(nil, 'PLAYER_LEVEL_UP'); DrainCast()
assert(applied == beforeLevel and cast._pendingApply and settleCalls == beforeSettle, 'Level-up mutates blocked geometry or starts combat settle polling')
blocked = false; castEvents.dispatch(nil, 'PLAYER_REGEN_ENABLED'); DrainCast(); assert(applied == beforeLevel + 1)
cast._enabled = false; castEvents.dispatch(nil, 'PLAYER_LEVEL_UP'); assert(#pending == 0, 'Disabled cast bar schedules level recovery')
local beforeParty = unitEnables
db.enableUnitFrames = true; panel._buiRefreshUnitFramesEnabledState()
assert(unitEnables == beforeParty and panel._buiPartyTextMode.enabled)
panel._buiPartyTextMode.scripts.OnClick(panel._buiPartyTextMode)
assert(#partyMenu == 4 and partyMenu[4].caption == 'Health value + %')
partyMenu[4].choose(); assert(db.unitFramesPartyTextMode == 'both' and unitEnables == beforeParty + 1)
assert(panel._buiPartyTextMode.text == 'Party label: Health value + %')
local resourceFont
for _, object in ipairs(objects) do if object._key == 'monkResourceCastBarFontSize' then resourceFont = object end end
assert(resourceFont and resourceFont.low == 8 and resourceFont.high == 24)
assert(panel._buiPlayerCastBarFont.low == 8 and panel._buiPlayerCastBarFont.high == 24)
assert(db.playerCastBarFontSize == nil and db.monkResourceCastBarFontSize == nil, 'Font controls wrote defaults on panel construction')
ns.IsMonkResourceCastBarEnabled = function() return db.monkResourceCastBar == true end
db.enablePlayerCastBar, db.playerCastBarFontSize = true, 18
panel._buiRefreshPlayerCastBarEnabledState()
assert(panel._buiPlayerCastBarFont.enabled and panel._buiPlayerCastBarFont.value == 18)
local count = calls.PlayerCastBar
panel._buiPlayerCastBarFont:SetValue(17)
assert(db.playerCastBarFontSize == 17 and calls.PlayerCastBar == count + 1)
db.monkResourceCastBar = true
panel._buiRefreshMonkCastBar(); panel._buiRefreshPlayerCastBarEnabledState()
assert(resourceFont.enabled and not panel._buiPlayerCastBarFont.enabled)
count = calls.PlayerCastBar; resourceFont:SetValue(13)
assert(db.monkResourceCastBarFontSize == 13 and db.playerCastBarFontSize == 17 and calls.PlayerCastBar == count + 1,
	'Resource font edit changed normal settings or dispatched unrelated feature listeners')
db.monkResourceCastBar = false
panel._buiRefreshMonkCastBar(); panel._buiRefreshPlayerCastBarEnabledState()
assert(not resourceFont.enabled and panel._buiPlayerCastBarFont.enabled and panel._buiPlayerCastBarFont.value == 17)
local editOpacity
for _, object in ipairs(objects) do if object._key == 'editModeHighlightOpacity' then editOpacity = object end end
assert(editOpacity and editOpacity.low == 0 and editOpacity.high == 100 and editOpacity.value == 100)
assert(db.editModeHighlightOpacity == nil and calls.EditModeStyle == 0, 'Constructing Edit Mode settings wrote a default or styled native art')
local priorCastCalls = calls.PlayerCastBar
editOpacity:SetValue(35)
assert(db.editModeHighlightOpacity == 35 and calls.EditModeStyle == 1 and calls.PlayerCastBar == priorCastCalls,
	'Edit Mode slider dispatched unrelated features')
db.editModeHighlightOpacity = 0; panel._buiRefreshEditModeStyle()
assert(editOpacity.value == 0 and calls.EditModeStyle == 1, 'Read-only highlight refresh applied style or ignored zero opacity')
print('PASS unit/cast/history/performance settings: read-only controls, independent cast-mode fonts, targeted callbacks, saved dimensions, queued combat/empower/Edit Mode guard, cancellation, sampling lifecycle')
