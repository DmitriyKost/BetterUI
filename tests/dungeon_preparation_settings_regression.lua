-- lua tests/dungeon_preparation_settings_regression.lua .
local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Core/Settings.lua')); local source = file:read('*a'); file:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local objects = {}
local function Object(kind)
	local o = { kind = kind, enabled = true, scripts = {} }; objects[#objects + 1] = o
	setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Enable') or key:match('^Register') then return function() end end
	end })
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:HookScript(event, fn)
		local old = self.scripts[event]
		self.scripts[event] = function(self, ...) if old then old(self, ...) end; fn(self, ...) end
	end
	function o:CreateFontString() return Object('FontString') end
	function o:CreateTexture() return Object('Texture') end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:GetVerticalScroll() return self.scroll or 0 end
	function o:SetVerticalScroll(value) self.scroll = value end
	function o:SetText(text) self.text = text end
	function o:SetSize(width, height) self.width, self.height = width, height end
	function o:GetText() return self.text or '' end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetEnabled(value) self.enabled = value end
	function o:HasFocus() return self.focused == true end
	function o:ClearFocus() self.focused = false end
	function o:SetMinMaxValues(low) self.value = low end
	function o:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:GetValue() return self.value end
	if kind == 'CheckButton' then o.Text = Object('FontString') end
	if kind == 'Slider' then o.Low, o.High, o.Text = Object('FontString'), Object('FontString'), Object('FontString') end
	return o
end
local db = { enableDungeonPreparation = false, dungeonPrepSlots = {}, dungeonPrepLocked = true }
local refreshes, checks = 0, 0
local slots = { { key = 'food', label = 'Food' }, { key = 'flask', label = 'Flask' },
	{ key = 'rune', label = 'Augment Rune' }, { key = 'weapon', label = 'Main-hand coating', targetSlot = 16 },
	{ key = 'weaponOffHand', label = 'Off-hand coating', targetSlot = 17 } }
local feature = {}
function feature:GetSlots() return slots end
function feature:GetConfiguration(key) return db.dungeonPrepSlots[key] or {} end
function feature:SetConfiguration(key, fields)
	db.dungeonPrepSlots[key] = db.dungeonPrepSlots[key] or {}
	for field, value in pairs(fields) do db.dungeonPrepSlots[key][field] = value end
	return true
end
function feature:GetAcceptedBuffs(key)
	local config, ids, seen = self:GetConfiguration(key), {}, {}
	if config.buffSpellID and config.buffSpellID > 0 then ids[1] = config.buffSpellID; seen[config.buffSpellID] = true end
	for _, id in ipairs(config.acceptedBuffSpellIDs or {}) do if not seen[id] then ids[#ids + 1] = id end end
	return ids
end
function feature:SetAcceptedBuffs(key, ids) return self:SetConfiguration(key, { buffSpellID = ids[1] or 0, acceptedBuffSpellIDs = ids }) end
local lastBagKey
function feature:GetBagItems(_, key) lastBagKey = key; return { { id = 4321, name = 'Food Name', count = 5, icon = 4321 }, { id = 1234, name = 'Flask Name', count = 2, icon = 1234 } } end
function feature:RefreshSettings() refreshes = refreshes + 1 end
function feature:CheckNow() checks = checks + 1; return 'All configured checks are satisfied.' end
function feature:GetActiveBuffs() return { { id = 555, name = 'Well Fed' }, { id = 666, name = 'Flask Buff' } } end
local learnedHand
function feature:GetWeaponEnchant(hand) learnedHand = hand; return true, hand == 16 and 77 or 88 end
local choices = {}
local cursorKind, cursorID, cursorCleared
local env = setmetatable({ BetterUIDB = db,
	CreateFrame = function(kind) return Object(kind) end,
	CreateCollapsibleSection = function() return { Content = Object('Frame'), SetContentHeight = function() end } end,
	C_Item = { RequestLoadItemDataByID = function() end, GetItemNameByID = function(id) return 'Item ' .. id end,
		GetItemIconByID = function(id) return id end },
	GetCursorInfo = function() return cursorKind, cursorID end,
	ClearCursor = function() cursorKind, cursorID = nil, nil; cursorCleared = true end,
	C_Spell = { GetSpellName = function(id) return 'Buff ' .. id end },
	MenuUtil = { CreateContextMenu = function(_, build)
		local menu = { CreateTitle = function() end, CreateButton = function() end, SetScrollMode = function() end }
		function menu:CreateRadio(label, selected, callback) choices[#choices + 1] = { label = label, selected = selected, callback = callback } end
		menu.CreateCheckbox = menu.CreateRadio
		build(nil, menu)
	end },
}, { __index = _G }); env._G = env
local ns = { DB = db, Features = { DungeonPreparation = feature },
	FireSettingChanged = function() error('Unrelated settings dispatch') end,
	ApplySettings = function() error('Addon-wide settings refresh') end }
local loader = assert(loadstring(Section('local ADDON_NAME, NS = ...', 'local function ParseActionBarIDs(')
	.. '\nreturn function(panel, root)\n' .. Section('\tif NS.Features.DungeonPreparation then',
	'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "generalUtility"') .. '\nend'))
setfenv(loader, env)
local panel = { _buiChecks = {} }; loader('BetterUI', ns)(panel, Object('Frame'))
local function Find(kind, text)
	for _, o in ipairs(objects) do if o.kind == kind and o.text == text then return o end end
	error('Missing ' .. text)
end
assert(refreshes == 0 and next(db.dungeonPrepSlots) == nil and db.dungeonPrepIconSize == nil
	and db.dungeonPrepMinimumMinutes == nil,
	'Opening preparation settings saved defaults or enabled runtime work')
local input; for _, o in ipairs(objects) do if o.kind == 'EditBox' and o.width == 240 then input = o; break end end
input:SetText('|Hitem:1234:0|h[Food]|h')
Find('Button', 'Save item').scripts.OnClick()
assert(db.dungeonPrepSlots.food.itemID == 1234 and not db.enableDungeonPreparation)
Find('FontString', 'Click reminder to use: Item 1234 — Item ID: 1234')
cursorKind, cursorID, cursorCleared = 'item', 4321, false
input.scripts.OnReceiveDrag()
assert(db.dungeonPrepSlots.food.itemID == 4321 and cursorCleared and not db.enableDungeonPreparation, 'Item drop failed or enabled reminders')
cursorKind, cursorID, cursorCleared = 'spell', 999, false
input.scripts.OnReceiveDrag()
assert(db.dungeonPrepSlots.food.itemID == 4321 and not cursorCleared, 'Non-item drop changed selection or discarded cursor')
choices = {}
Find('Button', 'Choose from bags').scripts.OnClick(Find('Button', 'Choose from bags'))
assert(lastBagKey == 'food', 'Bag picker did not request the slot-specific filter')
assert(choices[1].label:find('Food Name ×5', 1, true) and choices[2].label:find('Flask Name ×2', 1, true)
	and choices[1].label:find('|T4321:', 1, true), 'Bag chooser omitted names, quantities or icons')
choices[1].callback()
assert(db.dungeonPrepSlots.food.itemID == 4321 and not db.enableDungeonPreparation)
choices = {}
Find('Button', 'Add acceptable buffs').scripts.OnClick(Find('Button', 'Add acceptable buffs'))
assert(#choices == 2)
assert(choices[1].label:find('|T', 1, true), 'Buff picker omitted icon markup')
choices[1].callback()
assert(db.dungeonPrepSlots.food.buffSpellID == 555 and choices[1].selected() and not choices[2].selected())
choices[2].callback()
assert(#feature:GetAcceptedBuffs('food') == 2 and db.dungeonPrepSlots.food.itemID == 4321,
	'Adding another acceptable buff changed the chosen clickable item')
Find('Button', 'Remove').scripts.OnClick()
assert(#feature:GetAcceptedBuffs('food') == 1 and feature:GetAcceptedBuffs('food')[1] == 666,
	'Accepted-buff removal failed')
choices[1].callback()
assert(#feature:GetAcceptedBuffs('food') == 2)
choices = {}
Find('Button', 'Select Eating effect').scripts.OnClick(Find('Button', 'Select Eating effect'))
choices[2].callback()
assert(db.dungeonPrepSlots.food.eatingSpellID == 666 and #feature:GetAcceptedBuffs('food') == 2,
	'Eating selection overwrote the final buff check')
Find('Button', 'Learn current coating').scripts.OnClick()
assert(db.dungeonPrepSlots.weapon.enchantID == 77)
assert(learnedHand == 16)
local learners = {}
for _, object in ipairs(objects) do if object.kind == 'Button' and object.text == 'Learn current coating' then learners[#learners + 1] = object end end
assert(#learners == 2)
learners[2].scripts.OnClick()
assert(learnedHand == 17 and db.dungeonPrepSlots.weaponOffHand.enchantID == 88 and db.dungeonPrepSlots.weapon.enchantID == 77)
Find('FontString', 'Target: Main hand'); Find('FontString', 'Target: Off hand')
local enable
for _, check in ipairs(panel._buiChecks) do
	if check._key == 'enableDungeonPreparation' then enable = check
	elseif check._key == 'remindersAllDifficulties' then assert(check.enabled and not check:GetChecked(), 'Shared difficulty opt-in should remain editable and default off')
	else assert(not check.enabled, 'Dependent preparation control is enabled with feature off') end
end
enable:SetChecked(true); enable.scripts.OnClick(enable)
assert(refreshes == 1 and Find('Button', 'Check now').enabled)
local minimum
for _, object in ipairs(objects) do
	if object.kind == 'Slider' and object.Text.text:find('Required buff duration', 1, true) then minimum = object end
end
assert(minimum and minimum.enabled and minimum:GetValue() == 34, 'Duration control did not show the default 34-minute target')
minimum:SetValue(35)
assert(db.dungeonPrepMinimumMinutes == 35 and refreshes == 2, 'Changing duration did not save and refresh only preparation')
minimum:SetValue(0)
assert(db.dungeonPrepMinimumMinutes == 0 and refreshes == 3, 'Presence-only mode cannot be selected')
Find('Button', 'Check now').scripts.OnClick(); assert(checks == 1)
Find('FontString', 'All configured checks are satisfied.')
panel._buiRefreshDungeonPreparation(); assert(refreshes == 3, 'Read-only refresh dispatched runtime work')
enable:SetChecked(false); enable.scripts.OnClick(enable)
assert(refreshes == 4 and db.dungeonPrepSlots.food.itemID == 4321 and #feature:GetAcceptedBuffs('food') == 2
	and db.dungeonPrepMinimumMinutes == 0 and not minimum.enabled, 'Disabling reset the duration target or left it editable')
ns.GetDungeonPreparationSpecialization = function() return 269, 'Windwalker' end
db.enableDungeonPreparation, db.dungeonPrepMinimumMinutes = true, 40
db.dungeonPrepSlots = { food = { itemID = 9001, buffSpellID = 9002 } }
input.focused = true; input:SetText('unsaved item for the previous spec')
ns.RefreshDungeonPreparationSettings(true)
assert(refreshes == 4 and enable.checked and minimum:GetValue() == 40 and input:GetText() == '9001',
	'Open settings did not reflect the active spec without runtime side effects')
assert(not input:HasFocus(), 'Unsaved previous-spec input remained editable over the new profile')
Find('FontString', 'Click reminder to use: Item 9001 — Item ID: 9001')
local scopeFound = false
for _, object in ipairs(objects) do
	if object.kind == 'FontString' and object.text and object.text:find('Saved for Windwalker on this character.', 1, true) then scopeFound = true end
end
assert(scopeFound, 'Preparation settings do not identify the active specialization')
local rolesFound = false
for _, object in ipairs(objects) do
	if object.kind == 'FontString' and object.text and object.text:find('CLICKABLE ITEM:', 1, true)
		and object.text:find('ACCEPTABLE BUFFS:', 1, true) then rolesFound = true end
end
assert(rolesFound, 'Settings do not explain click actions versus visibility rules')
print('PASS preparation settings: no initialization writes, disabled setup, item links, buff picker, hand/coating selection, targeted callbacks and saved choices')
