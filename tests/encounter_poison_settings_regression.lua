local root = (arg[1] or '.') .. '/'
local combat, spec, catalogs = false, 259, 0
local objects = {}
local function Object(parent)
	local o = { parent = parent, text = '', shown = true, scripts = {} }; objects[#objects + 1] = o
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:HookScript(event, fn) self.scripts[event] = fn end
	function o:SetText(text) self.text = text; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
	function o:GetText() return self.text end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetShown(value) self.shown = value end
	function o:SetEnabled(value) self.enabled = value end
	function o:ClearFocus() self.focused = false end
	function o:CreateTexture() return Object(self) end
	for _, method in ipairs({ 'SetPoint', 'SetWidth', 'SetHeight', 'SetSize', 'SetJustifyH', 'SetAutoFocus', 'SetMaxLetters', 'SetFontObject',
		'SetTexture', 'SetTexCoord', 'SetDesaturated', 'SetAlpha', 'SetTextColor', 'RegisterEvent', 'RegisterUnitEvent', 'UnregisterAllEvents', 'EnableMouse' }) do o[method] = function() end end
	return o
end
local ns = { DB = {}, Features = {}, ReminderStyle = { Text = function(parent) return Object(parent) end,
	Button = function(parent, text) local o = Object(parent); o.text = text; return o end } }
local env = setmetatable({ CreateFrame = function(_, _, parent) return Object(parent) end,
	GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end,
	C_Spell = { GetSpellTexture = function(id) return id end }, C_SpellBook = { IsSpellKnown = function() return true end },
}, { __index = _G })
for _, file in ipairs({ 'Modules/Reminders/EncounterPoisonReminder.lua', 'Modules/Reminders/EncounterPoisonSettings.lua' }) do
	local loader = assert(loadfile(root .. file)); setfenv(loader, env); loader('BetterUI', ns)
end
local feature = ns.Features.EncounterPoisonReminder
feature.GetInstances = function() return { { id = 1, name = "King's Rest" }, { id = 2, name = 'Other dungeon' } } end
feature.GetEncounters = function()
	catalogs = catalogs + 1
	return { { id = 1234, map = 1762, name = 'Second boss', instance = "King's Rest" },
		{ id = 5678, map = 33, name = 'Other boss', instance = 'Other dungeon' } }
end
local content = Object(); content.shown = false
assert(feature:BuildSettings(content) == 746 and catalogs == 0 and next(ns.DB) == nil,
	'Hidden editor scanned catalog or wrote settings')
content.shown = true; content.scripts.OnShow()
local search
for _, object in ipairs(objects) do if object.scripts.OnTextChanged then search = object end end
assert(search)
search:SetText('nothing matches')
local function Button(prefix)
	for _, object in ipairs(objects) do
		local text = object.text:gsub('|c%x%x%x%x%x%x%x%x', ''):gsub('|r', '')
		if object.scripts.OnClick and object:IsVisible() and text:find(prefix, 1, true) == 1 then return object end
	end
end
assert(not Button("King's Rest") and not Button('Other dungeon'), 'Typed search did not hide nonmatching encounter rows')
search:SetText('king'); assert(Button("King's Rest") and not Button('Other dungeon') and catalogs == 1,
	'Search did not filter the cached encounter list')
Button("King's Rest").scripts.OnClick()
Button('Second boss').scripts.OnClick()
local tile
for _, object in ipairs(objects) do if object.text == 'Wound' then tile = object.parent end end
assert(tile); tile.scripts.OnClick()
Button('After its defeat').scripts.OnClick(); local add = Button('Add reminder'); assert(add.enabled)
add.scripts.OnClick()
local rules = feature:GetRules()
assert(#rules == 1 and rules[1].encounter == 1234 and rules[1].poison == 8679 and rules[1].phase == 'after')
search:SetText('Mchimba the Embalmer'); search.scripts.OnEnterPressed(search)
add.scripts.OnClick()
assert(#rules == 2 and rules[2].name == 'Mchimba the Embalmer' and rules[2].encounter == nil and rules[2].map == nil,
	'Exact typed English name could not be saved without a catalog/ID match')
combat = true; add.scripts.OnClick(); assert(#rules == 2)
combat = false; content.shown = false; search.focused = true; content.scripts.OnHide()
search:SetText('other'); assert(not search.focused and catalogs == 1 and #rules == 2)
content.shown = true; spec = 260; content.scripts.OnShow(); assert(#feature:GetRules() == 0 and not add.enabled,
	'Changing spec retained an old selection or its saved reminders')
feature.GetEncounters = function() catalogs = catalogs + 1; return {} end
content.scripts.OnShow(); local reads = catalogs
search:SetText('king'); Button("King's Rest").scripts.OnClick()
search:SetText('Dazar, The First King'); search.scripts.OnEnterPressed(search)
tile.scripts.OnClick(); add.scripts.OnClick()
assert(#feature:GetRules() == 1 and feature:GetRules()[1].name == 'Dazar, The First King' and catalogs == reads,
	'Empty catalog blocks exact English names or rescans the journal while typing')
Button('Back to instances').scripts.OnClick(); search:SetText('other'); Button('Other dungeon').scripts.OnClick()
assert(add.enabled, 'Instance-only selection could not be added without a boss')
add.scripts.OnClick()
assert(#feature:GetRules() == 2 and not feature:GetRules()[2].name and feature:GetRules()[2].instanceName == 'Other dungeon',
	'Optional encounter was saved as a required boss')
print('PASS simple encounter poison settings: no named setups/rules, live cached search, boss+poison+phase add, per-spec isolation, hidden/combat guards and focus cleanup')
