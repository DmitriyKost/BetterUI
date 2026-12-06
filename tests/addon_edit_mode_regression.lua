local root = (arg[1] or '.') .. '/'
local objects, callbacks, settingsHooks, combat, messages = {}, {}, {}, false, {}
local function Object(parent)
	local o = { parent = parent, scripts = {}, events = {}, shown = true, width = 400, height = 40 }
	objects[#objects + 1] = o
	function o:SetScript(event, fn) assert(event ~= 'OnUpdate', 'Editor introduced polling'); self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:RegisterForDrag(button) self.dragButton = button end
	function o:UnregisterAllEvents() self.events = {} end
	function o:CreateFontString() return Object(self) end
	function o:CreateTexture() return Object(self) end
	function o:GetFrameLevel() return self.level or 1 end
	function o:SetText(text) self.text = text end
	function o:GetText() return self.text end
	function o:SetFormattedText(format, ...) self.text = string.format(format, ...) end
	function o:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:GetHeight() return self.height end
	function o:GetCenter() return self.x or 500, self.y or 500 end
	function o:SetPoint(...) self.point = { ... } end
	function o:GetPoint() return unpack(self.point or { 'CENTER', nil, 'CENTER', 0, 0 }, 1, 5) end
	function o:SetSize(width, height) self.width, self.height = width, height end
	function o:SetEnabled(value) self.enabled = value end
	function o:EnableMouse(value) self.mouse = value end
	function o:IsMouseEnabled() return self.mouse == true end
	function o:GetAlpha() return self.alpha or 1 end
	function o:SetAlpha(value) self.alpha = value end
	function o:SetFrameStrata(value) self.strata = value end
	function o:Raise() self.raised = true end
	function o:SetFrameLevel(value) self.level = value end
	function o:SetSystem(system) self.system = system end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(value) self.shown = value end
	function o:IsShown() return self.shown end
	function o:ShowHighlighted() self:Show(); self.selected = false end
	function o:ShowSelected() self:Show(); self.selected = true end
	function o:StartMoving() assert(not combat); self.moving = true end
	function o:StopMovingOrSizing() self.moving = false end
	return setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key == 'ClearAllPoints' or key == 'ClearFocus' or key == 'EnableMouse' then return function() end end
	end })
end
local ui = Object(); ui.height = 1080
local env = setmetatable({ UIParent = ui, InCombatLockdown = function() return combat end,
	CreateFrame = function(_, _, parent, template)
		local o = Object(parent)
		if template == 'EditModeSystemSelectionTemplate' then
			assert(parent ~= ui, 'Template parentKey tainted UIParent'); parent.Selection = o
		elseif template == 'UICheckButtonTemplate' then o.Text = Object(o)
		elseif template == 'OptionsSliderTemplate' then o.Text, o.Low, o.High = Object(o), Object(o), Object(o) end
		return o
	end,
	EventRegistry = { RegisterCallback = function(_, event, fn, owner)
		callbacks[event] = callbacks[event] or {}; callbacks[event][#callbacks[event] + 1] = { fn, owner }
	end },
	hooksecurefunc = function(object, method, fn)
		local old = object[method]; object[method] = function(...) old(...); fn(...) end
	end,
}, { __index = _G }); env._G = env
env.EditModeManagerFrame = {
	SelectSystem = function() end,
	HideSystemSelections = function(self) self.nativeHidden = true end,
	ShowSystemSelections = function(self) self.nativeHidden = false end,
	CheckHideAndLockEditMode = function() error('Addon entered native Edit Mode lock/preview lifecycle') end,
	ShowIfActive = function() error('Addon entered native Edit Mode show/preview lifecycle') end,
}
local nativeSelection = Object(ui)
nativeSelection:SetAlpha(.7); nativeSelection:EnableMouse(true)
local passiveSelection = Object(ui)
passiveSelection:SetAlpha(.4); passiveSelection:EnableMouse(false)
local nativeGrid = Object(ui)
nativeGrid:SetAlpha(.6); nativeGrid:EnableMouse(false)
nativeGrid:SetScript('OnHide', function() error('Addon invoked native grid teardown') end)
nativeGrid:SetScript('OnShow', function() error('Addon invoked native grid setup') end)
env.EditModeManagerFrame.Grid = nativeGrid
env.Enum = { EditModeSystem = { Party = 1, Chat = 2 }, EditModeChatFrameSystemIndices = { ChatFrame1 = 1 } }
local nativeSystems = { { Selection = nativeSelection }, { Selection = passiveSelection } }
env.EditModeManagerFrame.GetRegisteredSystemFrame = function(_, system, index)
	if system == 1 and index == nil then return nativeSystems[1] end
	if system == 2 and index == 1 then return nativeSystems[2] end
end
setmetatable(env.EditModeManagerFrame, { __index = function(_, key)
	if key == 'registeredSystemFrames' then error('Read protected native registry table') end
end })
env.UIErrorsFrame = { AddMessage = function(self, message) self.last = message end }
local ns = { DB = { enablePerformanceMonitor = true, enableSpellHistory = true, enableGeneralUtility = false,
	perfShowFPS = true, perfFontSizes = { fps = 12 }, perfSegmentOrder = { 'fps', 'home', 'world', 'time' } }, Features = {},
	OnSettingChanged = function(fn) settingsHooks[#settingsHooks + 1] = fn end,
	Print = function(message) messages[#messages + 1] = message end,
	FireSettingChanged = function() for _, fn in ipairs(settingsHooks) do fn() end end }
local function Load(name) local f = assert(loadfile(root .. name)); setfenv(f, env); f('BetterUI', ns) end
Load('Modules/EditMode/AddonEditMode.lua')
local editor, driver = ns.AddonEditMode, objects[#objects]
local function Feature(id, enable)
	local f = {}
	function f:RefreshSettings()
		assert(not combat, 'Combat entry reconfigured a pilot module')
		if ns.DB[enable] then self.frame = self.frame or Object(ui) end
		if self.frame then self.frame.shown = ns.DB[enable]; self.frame.preview = editor:IsEditing(id) end
	end
	function f:Refresh() if self.frame then self.frame.preview = editor:IsEditing(id) end end
	function f:SavePosition() self.savedPosition = true end
	function f:RestorePosition() self.restored = (self.restored or 0) + 1 end
	function f:ResetPosition() self.reset = true end
	function f:GetHoverFrame() return self.frame end
	function f:ClearEditModePreview() if self.frame then self.frame.preview = false end end
	return f
end
ns.Features.Performance = Feature('performance', 'enablePerformanceMonitor')
ns.Features.SpellHistory = Feature('spellHistory', 'enableSpellHistory')
ns.Features.GeneralUtility = Feature('generalUtility', 'enableGeneralUtility')
ns.Features.TotemFrame = Feature('totemFrame', 'enableTotemFrame')
ns.Features.TotemFrame.GetEditModeFrame = ns.Features.TotemFrame.GetHoverFrame
ns.Features.WhisperAlerts = Feature('whisperAlerts', 'enableWhisperAlerts')
local perf = ns.Features.Performance
function perf:GetSegments() return { { id = 'fps', key = 'perfShowFPS', name = 'FPS' }, { id = 'home', key = 'perfShowHomeMS', name = 'Home' },
	{ id = 'world', key = 'perfShowWorldMS', name = 'World' }, { id = 'time', key = 'perfShowTime', name = 'Time' } } end
function perf:GetFontSize(id) return ns.DB.perfFontSizes[id] or 12 end
function perf:SetFontSize(id, value) ns.DB.perfFontSizes[id] = value end
function perf:MoveSegment(id, delta) self.moved = { id, delta } end
Load('Modules/EditMode/EditModePilots.lua')
local initial = #objects
combat = true; editor:Enter(); assert(not editor.active and #objects == initial, 'Combat enter allocated UI')
editor:Enter(); assert(#messages == 1, 'Repeated blocked entry spammed combat warnings')
combat = false
-- Native callback registries are keyed by owner, not registration order.
for index = #callbacks['EditMode.Enter'], 1, -1 do
	local callback = callbacks['EditMode.Enter'][index]; callback[1](callback[2])
end
assert(editor:IsEditing('performance') and editor:IsEditing('spellHistory') and not editor:IsEditing('generalUtility'))
assert(not ns.Features.GeneralUtility.frame, 'Disabled pilot was allocated for the editor')
ns.DB.enableGeneralUtility = true; ns.FireSettingChanged(); assert(editor:IsEditing('generalUtility'))
assert(not ui.Selection, 'Editor wrote a selection onto native UIParent')
local entry = editor.entries.performance
editor:Select(entry); assert(entry.panel.shown and entry.selection.selected)
assert(entry.panel.strata == 'FULLSCREEN_DIALOG' and entry.panel.raised, 'Feature popup can be covered by HUD Edit Mode')
assert(entry.selection.strata == 'MEDIUM' and entry.selection.level == 1000,
	'Addon selection differs from native Edit Mode selection layering')
assert(not entry.panel.Apply.enabled and not entry.panel.Discard.enabled, 'Clean popup enables draft actions')
entry.panel.Header.scripts.OnDragStart(); assert(entry.panel.moving, 'Popup header cannot start dragging')
entry.panel:SetPoint('TOPLEFT', ui, 'TOPLEFT', 31, -72)
entry.panel.Header.scripts.OnDragStop(); assert(not entry.panel.moving and entry.panel.userPlaced)
editor:Select(entry)
assert(entry.panel.point[1] == 'TOPLEFT' and entry.panel.point[4] == 31, 'Reselecting a frame recenters the moved popup')
assert(not entry.panel.Apply.enabled, 'Popup placement counts as a layout edit')
local font = entry.controls[#entry.controls]
editor:Change(entry, font, 18); assert(ns.DB.perfFontSizes.fps == 18)
assert(entry.panel.Apply.enabled and entry.panel.Discard.enabled)
entry.panel.Close.scripts.OnClick()
assert(not entry.panel.shown and not entry.selection.selected and editor.selected == nil and editor.dirty
	and ns.DB.perfFontSizes.fps == 18, 'Closing popup retained targeting or discarded its draft')
editor:Select(entry)
assert(entry.selection.selected and entry.panel.shown and entry.panel.Apply.enabled, 'Closed frame cannot be reselected with pending changes')
editor:Change(entry, font, 12)
assert(not entry.panel.Apply.enabled and not entry.panel.Discard.enabled, 'Returning to the saved value leaves actions enabled')
for _, option in ipairs(entry.controls) do if option.kind == 'order' then
	for _ = 1, 4 do editor:Change(entry, option, option.get()) end
end end
assert(not editor.dirty and not entry.panel.Apply.enabled, 'Selecting a segment dirties saved settings')
editor:Change(entry, font, 18)
env.EditModeManagerFrame:HideSystemSelections()
assert(editor.active and entry.frame.preview and not editor.selectionRoot.shown and not entry.panel.shown
	and ns.DB.perfFontSizes.fps == 18 and editor.dirty, 'Native settings suppression discarded draft or left addon outlines active')
editor:Select(entry); assert(not entry.panel.shown, 'Hidden native selections can still open addon popups')
entry.selection.scripts.OnDragStart(); assert(not entry.frame.moving)
env.EditModeManagerFrame:ShowSystemSelections()
assert(editor.selectionRoot.shown and not entry.panel.shown and editor.dirty, 'Native return did not restore outlines without reopening popup')
editor:Select(entry)
editor:Cancel(); assert(ns.DB.perfFontSizes.fps == 12, 'Cancel did not deeply restore font settings')
assert(not entry.panel.Apply.enabled and not entry.panel.Discard.enabled)
entry.setPosition(25, -30); assert(ns.DB.perfX == 25); editor:Cancel(); assert(ns.DB.perfX == nil)
editor:Change(entry, font, 18)
for _, callback in ipairs(callbacks['EditMode.SavedLayouts']) do callback[1](callback[2]) end
editor:Leave(); assert(ns.DB.perfFontSizes.fps == 18 and not entry.selection.shown)
editor:Enter(); editor:Select(entry); editor:Change(entry, font, 22)
entry.selection.scripts.OnDragStart(); assert(entry.frame.moving)
entry.panel.Header.scripts.OnDragStart(); assert(entry.panel.moving)
combat = true; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED')
assert(not editor.active and not entry.frame.moving and not entry.panel.moving and not entry.selection.shown and not entry.panel.shown)
entry.panel.Header.scripts.OnDragStart(); assert(not entry.panel.moving, 'Popup drag starts during combat after editor closure')
assert(ns.DB.perfFontSizes.fps == 18 and driver.events.PLAYER_REGEN_ENABLED, 'Combat did not rollback data/defer module reconfiguration')
assert(#messages == 2 and messages[2]:find('Unapplied edits were discarded', 1, true), 'Combat interruption did not explain discarded edits')
editor:Leave(); assert(#messages == 2, 'Duplicate combat/exit notifications repeated warning')
assert(not ns.Features.SpellHistory.frame.preview and not ns.Features.GeneralUtility.frame.preview)
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(editor.active and entry.selection.shown and not entry.panel.shown and not entry.frame.moving,
	'Combat ended with native Edit Mode still active but addon handles did not resume')
assert(env.UIErrorsFrame.last and env.UIErrorsFrame.last:find('combat', 1, true), 'Combat warning is invisible when chat is faded')
editor:Enter()
local history = editor.entries.spellHistory
local worldOption = history.controls[3]
assert(worldOption.label == 'Record in the open world')
editor:Change(history, worldOption, true); assert(ns.DB.spellHistoryRecordWorld == true)
editor:Cancel(); assert(ns.DB.spellHistoryRecordWorld == nil, 'Recording filter escaped discard transaction')
editor:Change(history, worldOption, true); editor:Save(); editor:Leave(); assert(ns.DB.spellHistoryRecordWorld == true)
editor:Enter(); ns.DB.enableGeneralUtility = false; ns.FireSettingChanged()
assert(not editor:IsEditing('generalUtility') and not editor.entries.generalUtility.selection.shown)
ns.DB.enableGeneralUtility = true; ns.FireSettingChanged(); assert(editor:IsEditing('generalUtility'))
editor:Select(entry); env.EditModeManagerFrame:SelectSystem({}); assert(not entry.panel.shown)
editor:Change(entry, font, 24); driver.scripts.OnEvent(driver, 'PLAYER_LOGOUT')
assert(ns.DB.perfFontSizes.fps == 18 and not editor.active, 'Logout persisted unapplied edits')
editor:Enter(); for _, e in pairs(editor.entries) do editor:Select(e) end; editor:Leave()
local warmed = #objects
for _ = 1, 10 do editor:Enter(); for _, e in pairs(editor.entries) do editor:Select(e) end; editor:Leave() end
assert(#objects == warmed, 'Editor windows/selections grow on reopen')
assert(ns.DB.enablePerformanceMonitor and ns.DB.enableGeneralUtility and ns.DB.enableSpellHistory, 'Editing altered enable choices')
-- Exercise the real General Utility preview policy, not just the adapter stubs.
local file = assert(io.open(root .. 'Modules/Cooldowns/CooldownManager.lua')); local source = file:read('*a'); file:close()
local first = assert(source:find('local function UpdateUtilityPreviews()', 1, true))
local last = assert(source:find('local function RestoreUtilityPosition()', first, true))
local layout = { handle = Object(), slots = {
	bloodlust = { enabled = true, preview = Object() }, battleRes = { enabled = true, preview = Object() },
} }
local activeHost, hiddenHost = Object(), Object(); hiddenHost:Hide()
local code = 'local NS, generalUtilityLayout, GeneralUtility, bloodlustTracker, battleResTracker, GetDB = ...\n'
	.. source:sub(first, last - 1) .. '\nreturn UpdateUtilityPreviews'
local factory = assert(loadstring(code)); setfenv(factory, env)
local preview = factory(ns, layout, { _enabled = true }, { host = activeHost }, { host = hiddenHost }, function() return { generalUtilityLocked = false } end)
editor:Enter(); preview()
assert(not layout.handle.shown and not layout.slots.bloodlust.preview.shown and layout.slots.battleRes.preview.shown)
editor:Leave(); preview()
assert(not layout.handle.shown and not layout.slots.battleRes.preview.shown, 'General Utility retained legacy drag/preview outside Edit Mode')
local start = assert(source:find('local function LayoutGeneralUtility()', 1, true))
local stop = assert(source:find('local function GetHitComboApplicationFormatter()', start, true))
layout.frame = Object(ui)
for _, slot in pairs(layout.slots) do slot.frame, slot.appearance = Object(layout.frame), {} end
code = 'local NS, GeneralUtility, generalUtilityLayout, CreateGeneralUtilityLayout, BloodlustTrackerEnabled, BattleResTrackerEnabled, GetUtilityIconSize, GetUtilitySpacing, StyleUtilityIcon, UpdateUtilityPreviews = ...\n'
	.. source:sub(start, stop - 1) .. '\nreturn LayoutGeneralUtility'
factory = assert(loadstring(code)); setfenv(factory, env)
local layoutUtility = factory(ns, { _enabled = true }, layout, function() return layout end, function() return false end,
	function() return false end, function() return 40 end, function() return 4 end, function() end, preview)
editor:Enter(); assert(layoutUtility() == layout and layout.frame.width == 40 and layout.frame.shown,
	'Disabling both trackers destroyed the selection target or produced negative dimensions')
editor:Leave(); assert(layoutUtility() == nil and not layout.frame.shown)
local advanced
ns.OpenSettingsSection = function(key)
	assert(editor.active and editor.advanced and entry.frame.preview and not entry.panel.shown,
		'Advanced settings ended previews or retained an active popup')
	advanced = key
end
editor:Enter(); editor:Select(entry); editor:Change(entry, font, 25)
assert(entry.panel.Advanced, 'Popup has no advanced-options route')
entry.panel.Advanced.scripts.OnClick()
assert(advanced == 'performance' and ns.DB.perfFontSizes.fps == 25, 'Advanced handoff lost edits or opened the wrong section')
assert(not editor.selectionRoot.shown and not env.EditModeManagerFrame.nativeHidden and entry.selection.shown and not entry.selection.mouse and entry.selection.strata == 'MEDIUM'
	and editor:IsEditing('spellHistory'), 'Advanced handoff left addon outlines interactive or entered native lifecycle')
assert(nativeSelection.alpha == 0 and not nativeSelection.mouse and nativeSelection.shown
	and passiveSelection.alpha == 0 and not passiveSelection.mouse,
	'Advanced did not cosmetically suppress native outlines without hiding their frames')
assert(env.EditModeManagerFrame.editModeLockState == nil, 'Advanced tainted native lock state')
assert(nativeGrid.shown and nativeGrid.alpha == 0, 'Advanced left the grid visible or invoked native grid lifecycle')
ns.DB.perfFontSizes.fps = 27 -- normal advanced edits persist immediately
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
assert(editor.active and not editor.advanced and editor.selectionRoot.shown and entry.panel.shown and not editor.dirty,
	'Closing advanced options did not resume the current editor session cleanly')
assert(not entry.panel.Apply.enabled and not entry.panel.Discard.enabled)
assert(entry.selection.mouse and entry.selection.strata == 'MEDIUM' and entry.selection.level == 1000,
	'Advanced close raised the outline above native Edit Mode windows')
assert(nativeSelection.alpha == .7 and nativeSelection.mouse and passiveSelection.alpha == .4 and not passiveSelection.mouse,
	'Advanced close lost native outline alpha/mouse snapshots')
assert(nativeGrid.shown and nativeGrid.alpha == .6, 'Advanced close lost grid presentation')
editor:OpenAdvanced(entry)
env.CooldownViewerSettings = { IsShown = function() return true end }
env.EditModeManagerFrame:HideSystemSelections() -- native CDM owns its lifecycle
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
assert(not editor.selectionRoot.shown and not entry.panel.shown and env.EditModeManagerFrame.nativeHidden,
	'Closing BetterUI settings restored outlines over a nested native CDM editor')
env.CooldownViewerSettings = nil
env.EditModeManagerFrame:ShowSystemSelections()
assert(editor.selectionRoot.shown and not entry.panel.shown,
	'Native nested-editor return did not release temporary suppression')
editor:OpenAdvanced(entry)
env.EditModeManagerFrame:ShowSystemSelections()
assert(nativeSelection.alpha == 0 and not nativeSelection.mouse and not editor.selectionRoot.shown,
	'Native selection refresh exposed outlines over Advanced settings')
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
editor:Leave(); assert(ns.DB.perfFontSizes.fps == 27, 'Native Edit Mode exit reverted advanced settings')
editor:Enter(); editor:Select(entry); editor:OpenAdvanced(entry); ns.DB.perfFontSizes.fps = 29
local exitedWindow = Object(ui); editor:AdvancedWindowShown(exitedWindow)
editor:Leave(); assert(ns.DB.perfFontSizes.fps == 29)
assert(nativeSelection.alpha == .7 and nativeSelection.mouse, 'Editor exit left native outline presentation suppressed')
assert(nativeGrid.alpha == .6, 'Editor exit retained Advanced grid suppression')
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
editor:AdvancedWindowHidden(exitedWindow)
assert(not editor.active and not editor.selectionRoot.shown, 'Advanced close reopened an already-exited editor')
editor:Enter(); editor:Select(entry); editor:OpenAdvanced(entry); ns.DB.perfFontSizes.fps = 30
local combatWindow = Object(ui); editor:AdvancedWindowShown(combatWindow)
combat = true; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED')
assert(not editor.active and not editor.advanced and ns.DB.perfFontSizes.fps == 30,
	'Combat during advanced settings discarded normal settings changes')
editor:AdvancedWindowHidden(combatWindow)
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(nativeSelection.alpha == .7 and nativeSelection.mouse, 'Combat recovery retained Advanced native outline suppression')
assert(nativeGrid.alpha == .6, 'Combat recovery retained Advanced grid suppression')
nativeGrid.shown = false
editor:Enter(); editor:OpenAdvanced(entry)
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
assert(not nativeGrid.shown and nativeGrid.alpha == .6, 'Advanced enabled a previously disabled grid')
-- Nested addon windows share one handoff; closing either first must not resume
-- selections over the remaining window. Opening directly also commits the draft.
editor:Select(entry); editor:Change(entry, font, 31)
local settingsWindow, managerWindow = Object(ui), Object(ui)
editor:AdvancedWindowShown(settingsWindow); editor:AdvancedWindowShown(managerWindow)
assert(editor.advanced and not editor.selectionRoot.shown and nativeGrid.alpha == 0)
editor:AdvancedWindowHidden(settingsWindow)
for _, callback in ipairs(callbacks['BetterUI.SettingsClosed']) do callback[1](callback[2]) end
assert(editor.advanced and not editor.selectionRoot.shown, 'Closing settings exposed selections over the manager')
editor:AdvancedWindowHidden(managerWindow)
assert(not editor.advanced and entry.panel.shown and editor.selectionRoot.shown)
editor:Cancel(); assert(ns.DB.perfFontSizes.fps == 31, 'Direct advanced-window open lost committed draft')
editor:AdvancedWindowShown(settingsWindow); editor:AdvancedWindowShown(managerWindow)
editor:AdvancedWindowHidden(managerWindow)
assert(editor.advanced and not editor.selectionRoot.shown, 'Manager close exposed selections over settings')
editor:AdvancedWindowHidden(settingsWindow)
assert(not editor.advanced and entry.panel.shown)
ns.DB.enableTotemFrame, ns.DB.enableWhisperAlerts, ns.DB.whisperAlertVisual = true, true, false
ns.FireSettingChanged()
editor:Enter()
assert(editor:IsEditing('totemFrame') and not editor:IsEditing('whisperAlerts') and not ns.Features.WhisperAlerts.frame,
	'Sound-only whisper alerts created an Edit Mode badge')
ns.DB.whisperAlertVisual = true; editor:RefreshEntries()
assert(editor:IsEditing('whisperAlerts') and ns.Features.WhisperAlerts.frame.preview)
local badge, totems = editor.entries.whisperAlerts, editor.entries.totemFrame
editor:Change(totems, totems.controls[2], 16); assert(ns.DB.totemFrameFontSize == 16)
badge.setPosition(120, -50); editor:Select(badge)
assert(editor.dirty and ns.DB.whisperAlertPosition.relativePoint == 'CENTER')
editor:Cancel(); assert(ns.DB.totemFrameFontSize == nil and ns.DB.whisperAlertPosition == nil)
ns.DB.whisperAlertVisual = false; editor:RefreshEntries()
assert(not editor:IsEditing('whisperAlerts') and not badge.selection.shown)
editor:Leave()
local nativeOpen = true
env.EditModeManagerFrame.IsEditModeActive = function() return nativeOpen end
editor:Enter()
-- The event itself signals combat even if the API flag has not caught up.
driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED')
assert(not editor.active and driver.events.PLAYER_REGEN_ENABLED)
driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED'); assert(editor.active)
combat = true; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED')
nativeOpen = false
for _, callback in ipairs(callbacks['EditMode.Exit']) do callback[1](callback[2]) end
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(not editor.active and not next(driver.events), 'Combat exit reopened an explicitly closed native editing session')
nativeOpen = true; editor:Enter()
combat = true; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED')
nativeOpen, combat = false, false
driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(not editor.active, 'Resume ignored the native manager current state when no Exit callback arrived')
print('PASS addon Edit Mode pilots: native selections on own hosts, lazy UI, live controls, deep save/discard, native save, combat deferral, membership changes, logout and cached reopen')
