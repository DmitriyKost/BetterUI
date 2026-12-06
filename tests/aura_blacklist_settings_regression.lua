-- lua tests/aura_blacklist_settings_regression.lua .
local root = (arg[1] or '.') .. '/'
local function Read(path)
	local file = assert(io.open(root .. path)); local text = file:read('*a'); file:close(); return text
end
local function Section(source, first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local objects = {}
local combat, panelShown, auraContent = false, true, nil
local function Object(kind)
	local o = { kind = kind, scripts = {}, events = {}, enabled = true, shown = true }
	setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Register') or key:match('^Enable') then return function() end end
	end })
	objects[#objects + 1] = o
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:HookScript(event, fn) local old = self.scripts[event]; self.scripts[event] = function(...) if old then old(...) end; fn(...) end end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterEvent(event) self.events[event] = nil end
	function o:CreateFontString() return Object('FontString') end
	function o:CreateTexture() return Object('Texture') end
	function o:SetText(text) self.text = text end
	function o:GetText() return self.text or '' end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetEnabled(value) self.enabled = value end
	function o:SetShown(value) self.shown = value end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:ClearFocus() end
	function o:GetStringHeight() return 44 end
	function o:GetVerticalScroll() return self.scroll or 0 end
	function o:SetVerticalScroll(value) self.scroll = value end
	if kind == 'CheckButton' then o.Text = Object('FontString') end
	return o
end
local db = { enablePlayerAuraBlacklist = false, playerAuraBlacklistBuffs = true,
	playerAuraBlacklistDebuffs = false, playerAuraBuffBlacklist = '100', playerAuraBlacklist = '57723, 57724' }
local saved = {}; for k, v in pairs(db) do saved[k] = v end
local enables, disables, loads, attaches, refreshes = 0, 0, 0, 0, 0
local feature = {}
local tooltipEnables, tooltipDisables = 0, 0
local ns = { DB = db, DefaultPlayerAuraBlacklist = '57723, 57724', Features = { PlayerAuraBlacklist = feature },
	ApplySettings = function() error('Addon-wide settings update') end,
	FireSettingChanged = function() error('Unrelated settings listeners') end }
ns.Features.PlayerAuraTooltip = { Enable = function() tooltipEnables = tooltipEnables + 1 end,
	Disable = function() tooltipDisables = tooltipDisables + 1 end }
local function Parse(text)
	local ids = {}; for id in text:gmatch('%d+') do ids[#ids + 1] = tonumber(id) end; return ids
end
local env = setmetatable({ BetterUIDB = db, Feature = feature, NS = ns,
	listKeys = { buffs = 'playerAuraBuffBlacklist', debuffs = 'playerAuraBlacklist' }, ParseSpellIDs = Parse,
	LoadConfiguration = function() loads = loads + 1 end,
	TryAttach = function() attaches = attaches + 1 end,
	QueueRefresh = function() refreshes = refreshes + 1 end,
	CreateFrame = function(kind) return Object(kind) end,
	CreateCollapsibleSection = function() auraContent = Object('Frame'); return { Content = auraContent, SetContentHeight = function() end } end,
	InCombatLockdown = function() return combat end,
	C_Spell = { GetSpellInfo = function(value)
		local id = tonumber(value) or (value == 'Example' and 200)
		return id and { spellID = id, name = 'Spell ' .. id, iconID = id }
	end },
}, { __index = _G }); env._G = env
local methods = assert(loadstring(Section(Read('Modules/Auras/PlayerAuraBlacklist.lua'),
	'function Feature:GetDefaultBlacklist(', 'function Feature:Enable(')))
setfenv(methods, env); methods()
function feature:Enable() enables = enables + 1; self._enabled = true end
function feature:Disable() disables = disables + 1; self._enabled = false end
function feature:GetSecrecyStatus() return 'never' end
local settings = Read('Core/Settings.lua')
local body = Section(settings, '\tif NS.Features.PlayerAuraBlacklist then',
	'\tif NS.BarAppearance and NS.BarAppearance.BuildSettings then')
local loader = assert(loadstring(Section(settings, 'local ADDON_NAME, NS = ...', 'local function ParseActionBarIDs(')
	.. '\nreturn function(panel, root)\n' .. body .. '\nend'))
setfenv(loader, env)
local panel = { _buiChecks = {}, IsShown = function() return panelShown end }; loader('BetterUI', ns)(panel, Object('Frame'))
local spellLoader
for _, object in ipairs(objects) do if object.scripts.OnEvent then spellLoader = object end end
assert(spellLoader and not next(spellLoader.events), 'Hidden aura settings registered spell-load events')
combat = true; auraContent.scripts.OnShow(auraContent)
assert(not next(spellLoader.events), 'Combat aura settings registered events')
combat = false; auraContent.scripts.OnShow(auraContent)
assert(spellLoader.events.SPELL_DATA_LOAD_RESULT)
auraContent.scripts.OnHide(auraContent)
assert(not next(spellLoader.events), 'Closing aura settings kept metadata listeners')
local checks = {}; for _, check in ipairs(panel._buiChecks) do checks[check._key] = check end
local function Find(kind, text)
	for _, object in ipairs(objects) do if object.kind == kind and object.text == text then return object end end
	error('Missing control: ' .. text)
end
local function Click(object) assert(object.enabled); object.scripts.OnClick(object) end
local function UnchangedRuntime()
	assert(enables == 0 and disables == 0 and loads == 0 and attaches == 0 and refreshes == 0,
		'Browsing/editing while disabled touched runtime filtering')
end
for k, v in pairs(saved) do assert(db[k] == v, 'Construction changed preference: ' .. k) end
assert(not checks.playerAuraBlacklistBuffs.enabled and not checks.playerAuraBlacklistDebuffs.enabled)
assert(checks.playerAuraBlacklistBuffs.checked and not checks.playerAuraBlacklistDebuffs.checked,
	'Disabling filtering lost child choices')
UnchangedRuntime()
assert(checks.enablePlayerAuraTooltip.enabled, 'Tooltip option depends on filtering')
checks.enablePlayerAuraTooltip:SetChecked(true); Click(checks.enablePlayerAuraTooltip)
assert(tooltipEnables == 1 and db.enablePlayerAuraTooltip)
checks.enablePlayerAuraTooltip:SetChecked(false); Click(checks.enablePlayerAuraTooltip)
assert(tooltipDisables == 1 and not db.enablePlayerAuraTooltip)
UnchangedRuntime()
panel._buiRefreshPlayerAuraBlacklist(); UnchangedRuntime()
Click(Find('Button', 'Buff blacklist')); UnchangedRuntime()
Find('FontString', 'Saved Buff list')
local box; for _, o in ipairs(objects) do if o.kind == 'EditBox' then box = o end end
box:SetText('Example'); Click(Find('Button', 'Add'))
assert(db.playerAuraBuffBlacklist == '100, 200' and db.playerAuraBlacklist == saved.playerAuraBlacklist)
assert(not db.enablePlayerAuraBlacklist); UnchangedRuntime()
Click(Find('Button', 'Remove'))
assert(db.playerAuraBuffBlacklist == '200', 'Remove did not edit only the selected list')
Click(Find('Button', 'Clear list')); assert(db.playerAuraBuffBlacklist == '')
Click(Find('Button', 'Restore defaults')); assert(db.playerAuraBuffBlacklist == '')
Click(Find('Button', 'Debuff blacklist'))
Click(Find('Button', 'Clear list')); assert(db.playerAuraBlacklist == '')
Click(Find('Button', 'Restore defaults')); assert(db.playerAuraBlacklist == ns.DefaultPlayerAuraBlacklist)
UnchangedRuntime()
checks.enablePlayerAuraBlacklist:SetChecked(true); Click(checks.enablePlayerAuraBlacklist)
assert(enables == 1 and checks.playerAuraBlacklistBuffs.enabled and checks.playerAuraBlacklistDebuffs.enabled)
Find('FontString', 'This list is not applied. You can edit it now and enable it under Active filtering.')
checks.playerAuraBlacklistDebuffs:SetChecked(true); Click(checks.playerAuraBlacklistDebuffs)
assert(enables == 2 and db.playerAuraBlacklistDebuffs)
box:SetText('Example'); box.scripts.OnEnterPressed(box)
assert(loads == 1 and attaches == 1 and refreshes == 1, 'Enabled list edit did not use native feature save path')
local prior = enables
panel._buiRefreshPlayerAuraBlacklist()
assert(enables == prior and loads == 1 and refreshes == 1, 'Refresh reapplied active filtering')
checks.enablePlayerAuraBlacklist:SetChecked(false); Click(checks.enablePlayerAuraBlacklist)
assert(disables == 1 and not checks.playerAuraBlacklistBuffs.enabled and not checks.playerAuraBlacklistDebuffs.enabled)
assert(db.playerAuraBlacklistBuffs and db.playerAuraBlacklistDebuffs, 'Master disable cleared child choices')
assert(Find('Button', 'Add').enabled and Find('Button', 'Clear list').enabled and box.enabled,
	'List editor became unavailable when filtering was disabled')
print('PASS aura settings: separate filtering/editor, read-only refresh, disabled editing, isolated lists, preserved choices, module-only callbacks')
