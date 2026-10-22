-- lua tests/per_character_settings_regression.lua
local root = (arg[1] or '.') .. '/'
local manifest = assert(io.open(root .. 'BetterUI.toc'))
local toc = manifest:read('*a'); manifest:close()
assert(toc:find('## SavedVariablesPerCharacter: BetterUICharDB', 1, true), 'Character storage is not registered')
assert(toc:find('## X-BetterUI-Character-Settings: 1', 1, true), 'Manifest storage version and migration guard differ')
local function Copy(value)
	if type(value) ~= 'table' then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = Copy(item) end
	return result
end
local function Login(account, character, registered)
	local frame = {}
	function frame:RegisterEvent() end
	function frame:SetScript(_, callback) self.callback = callback end
	local env = setmetatable({
		BetterUIDB = account,
		BetterUICharDB = character,
		UnitClassBase = function() return 'SHAMAN' end,
		CreateFrame = function() return frame end,
		C_Timer = { After = function() end },
		C_AddOns = { GetAddOnMetadata = function(_, field)
			assert(field == 'X-BetterUI-Character-Settings')
			if registered == false then return nil end
			return '1'
		end },
	}, { __index = _G })
	env._G = env
	local ns = { Features = {} }
	local loader = assert(loadfile(root .. 'Core.lua')); setfenv(loader, env)
	loader('BetterUI', ns)
	frame.callback(frame, 'ADDON_LOADED', 'BetterUI')
	assert(ns.DB == account and env.BetterUIDB == account, 'Runtime DB interface changed')
	return env.BetterUIDB, env.BetterUICharDB
end
local legacy = {
	enableUnitFrames = true, unitFramesHidePlayerName = true,
	enablePlayerCastBar = true, playerCastBarWidth = 260,
	enableCooldownManager = true, enableChiBar = false, enableSpellHistory = true,
	enableRoguePoisonReminder = true, enableStatueKill = true,
	enableTotemFrame = true, totemFrameX = 123,
	personalResourceHealth = false, classResourceBarWidth = 240,
	cooldownManagerTrackedBarColorOverrides = { ['123'] = { mode = 'custom', r = 0.2, g = 0.3, b = 0.4 } },
	generalUtilityPosition = { x = 12, y = -34 },
	playerAuraBuffBlacklist = '456',
}
local account, first = Login(legacy)
assert(first.enableCooldownManager and first.enableChiBar == false and first.personalResourceHealth == false,
	'Existing class-dependent choices were not migrated')
assert(account.enableUnitFrames and account.unitFramesHidePlayerName and account.playerAuraBuffBlacklist == '456',
	'General settings were lost')
assert(first.enableTotemFrame and first.totemFrameX == 123 and rawget(account, 'totemFrameX') == nil)
assert(account.enablePlayerCastBar and rawget(account, 'playerCastBarWidth') == 260,
	'General cast-bar sizing was made character-specific')
assert(rawget(account, 'enableCooldownManager') == nil and rawget(account, 'personalResourceHealth') == nil,
	'Active class-dependent settings remain account-wide')
assert(first.classResourceBarWidth == 240 and first.segmentedResourceBarWidth == 240)
assert(account.characterDefaults.generalUtilityPosition ~= first.generalUtilityPosition,
	'Character positions alias the migration seed')
account.enableCooldownManager = false
account.personalResourceHealth = true
account.generalUtilityPosition.x = 88
account.cooldownManagerTrackedBarColorOverrides['123'].r = 0.9
account.unitFramesHidePlayerName = false
assert(first.enableCooldownManager == false and first.personalResourceHealth == true,
	'Runtime writes did not reach the character table')
assert(account.characterDefaults.enableCooldownManager == true
	and account.characterDefaults.generalUtilityPosition.x == 12
	and account.characterDefaults.cooldownManagerTrackedBarColorOverrides['123'].r == 0.2,
	'Runtime writes contaminated the frozen migration seed')
assert(rawget(account, 'unitFramesHidePlayerName') == false, 'General changes were redirected to character storage')

local savedAccount, savedFirst = Copy(account), Copy(first)
local secondAccount, second = Login(Copy(savedAccount))
assert(second.enableCooldownManager and second.personalResourceHealth == false and second.generalUtilityPosition.x == 12,
	'Another character inherited the last character edits instead of the original account configuration')
secondAccount.generalUtilityPosition.y = -99
assert(savedFirst.generalUtilityPosition.y == -34, 'Character positions are shared')
assert(secondAccount.unitFramesHidePlayerName == false, 'General settings stopped being shared')
local reloadedAccount, reloadedFirst = Login(Copy(savedAccount), Copy(savedFirst))
assert(not reloadedFirst.enableCooldownManager and reloadedFirst.generalUtilityPosition.x == 88,
	'Existing character values were overwritten on reload')
assert(reloadedAccount.personalResourceHealth == true)
local partial = { enableCooldownManager = false }
local _, existing = Login(Copy(savedAccount), partial)
assert(existing == partial and existing.enableCooldownManager == false, 'Explicit per-character false was overwritten')

local freshAccount, fresh = Login({})
assert(fresh.enableCooldownManager == false and fresh.enableChiBar == false
	and fresh.enablePersonalResourceBars == false, 'Fresh installs are no longer opt-in')
assert(freshAccount.enableUnitFrames == false)
assert(rawget(freshAccount, 'cooldownManagerTrackedBarColorOverrides') == nil)
local cachedAccount, unsaved = Login({ enableCooldownManager = true }, nil, false)
assert(unsaved == nil and rawget(cachedAccount, 'enableCooldownManager') == true,
	'Cached TOC moved character settings before the client could persist them')
assert(rawget(cachedAccount, 'characterDefaults') == nil)
print('PASS per-character settings: frozen legacy migration, isolated nested tables, routed runtime reads/writes, shared general settings, reload persistence, explicit false, and fresh opt-in defaults')
