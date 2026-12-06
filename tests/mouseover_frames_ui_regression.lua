local root = (arg[1] or '.') .. '/'
local objects, combat, settingsOpen = {}, false, true
local function Object(kind, name, parent, template)
	local o = { kind = kind, name = name, parent = parent, template = template, scripts = {}, events = {}, shown = true, enabled = true, text = '', width = 1200, height = 900 }
	objects[#objects + 1] = o
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:IsShown() return self.shown end
	function o:Show() local old = self.shown; self.shown = true; if not old and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function o:Hide() local old = self.shown; self.shown = false; if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(value) if value then self:Show() else self:Hide() end end
	function o:SetEnabled(value) self.enabled = value end
	function o:SetText(value) self.text = value end
	function o:GetText() return self.text end
	function o:GetWidth() return self.width end
	function o:GetHeight() return self.height end
	function o:SetHeight(value) self.height = value end
	function o:SetWidth(value) self.width = value end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:GetFontString() self.font = self.font or Object(); return self.font end
	function o:ClearFocus() self.focused = false end
	function o:Raise() self.raised = true end
	return setmetatable(o, { __index = function(_, method)
		if method:match('^Set') or method:match('^Enable') or method:match('^Register')
			or method == 'ClearAllPoints' or method == 'StopMovingOrSizing' then return function() end end
	end })
end
local function Button(parent, text) local o = Object('Button', nil, parent); o.text = text; o.Background = Object(); return o end
local ns = { DB = { mouseoverFrameRules = {}, mouseoverFrameGroups = {} }, Features = {},
	CloseSettings = function() settingsOpen = false end,
	Print = function() end, ReminderStyle = { Text = Object, Button = Button, Header = function() end,
		CloseButton = function(parent, click) local b = Button(parent, 'Close'); b.scripts.OnClick = click; return b end } }
local env = setmetatable({ UIParent = Object(), UISpecialFrames = {},
	CreateFrame = function(kind, name, parent, template)
		assert(not combat, 'Editor allocated in combat')
		local o = Object(kind, name, parent, template)
		if kind == 'CheckButton' then o.Text = Object() end
		if kind == 'Slider' then o.Text, o.Low, o.High = Object(), Object(), Object() end
		return o
	end,
	InCombatLockdown = function() return combat end,
}, { __index = _G })
local runtime = assert(loadfile(root .. 'Core/MouseoverFrames.lua')); setfenv(runtime, env); runtime('BetterUI', ns)
local feature = ns.Features.MouseoverFrames
local refreshes = 0; feature.Refresh = function() refreshes = refreshes + 1 end
local ui = assert(loadfile(root .. 'Core/MouseoverFramesUI.lua')); setfenv(ui, env); ui('BetterUI', ns)
combat = true; local initial = #objects; feature:OpenEditor(); assert(#objects == initial and not feature.editor)
assert(settingsOpen, 'Combat-rejected open closed another settings window')
combat = false; feature:OpenEditor()
assert(not settingsOpen, 'Main settings remained open behind the editor, retaining the force-reveal override')
assert(feature.editor.shown and feature.editor.events.PLAYER_REGEN_DISABLED and #env.UISpecialFrames == 1)
assert(refreshes == 0, 'Opening editor mutated live settings')
assert(next(ns.DB.mouseoverFrameRules) == nil and next(ns.DB.mouseoverFrameGroups) == nil,
	'Opening editor persisted default/empty frame rules')
local function Find(text)
	for _, o in ipairs(objects) do if o.text == text then return o end end
	error('Missing control ' .. text)
end
local function Check(text, value)
	for _, check in ipairs(objects) do
		if check.Text and check.Text.text == text then assert(check.enabled); check.checked = value; check.scripts.OnClick(check); return check end
	end
	error('Missing checkbox ' .. text)
end
Check('Use hover visibility for this frame / group', true)
Check('Dungeons / M+', true)
Check('Always show in combat (any location)', true)
assert(ns.DB.mouseoverFrameRules.bar1.enabled and ns.DB.mouseoverFrameRules.bar1.always.dungeon,
	'Ungrouped frame has no independent instance rule')
assert(ns.DB.mouseoverFrameRules.bar1.combat == true)
Find('Add group').scripts.OnClick()
assert(#ns.DB.mouseoverFrameGroups == 1)
local group = ns.DB.mouseoverFrameGroups[1]
Check('Action bar 1', true); Check('Action bar 2', true); Check('Raids', true)
assert(group.members.bar1 and group.members.bar2 and group.always.raid and not group.always.dungeon,
	'Group inherited or overwrote an ungrouped instance rule')
assert(not group.combat, 'Group inherited the individual combat choice')
Check('Always show in combat (any location)', true); assert(group.combat)
Find('Individual frames').scripts.OnClick()
local mainCheck
for _, o in ipairs(objects) do if o.Text and o.Text.text == 'Use hover visibility for this frame / group' then mainCheck = o end end
assert(mainCheck and not mainCheck.enabled, 'Grouped frame individual controls are still editable')
Find('Linked groups').scripts.OnClick()
local before = refreshes
combat = true; feature.editor.scripts.OnEvent(feature.editor, 'PLAYER_REGEN_DISABLED')
assert(not feature.editor.shown and next(feature.editor.events) == nil)
mainCheck.checked = false; mainCheck.scripts.OnClick(mainCheck)
assert(group.enabled and refreshes == before, 'Late combat callback edited settings')
local count = #objects; feature:OpenEditor(); assert(#objects == count and not feature.editor.shown)
combat = false; assert(not feature.editor.shown, 'Editor reopened automatically after combat')
feature:OpenEditor(); assert(#objects == count and #env.UISpecialFrames == 1)
feature.editor:Hide()
ns.Features.CustomUtility = { GetGroupKeys = function() return { 'left', 'right', 'group3' } end }
feature:OpenEditor()
Check('Custom Utility: Group 3', true)
assert(group.members['utility:group3'], 'Cached editor did not discover newly added utility groups')
Check('General Utility', true); assert(group.members.generalUtility)
print('PASS hover editor: preallocation combat guard, ungrouped/group instance isolation, exclusive membership, read-only opening, late callback lockout, combat cleanup and cached reopen')
