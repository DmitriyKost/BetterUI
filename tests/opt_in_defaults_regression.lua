-- Run from the repository with Lua 5.1: lua tests/opt_in_defaults_regression.lua
local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Core/Core.lua'))
local source = file:read('*a')
file:close()

local featureDefaults = {
	'enableDungeonPreparation', 'enableStaggerBar', 'enableChiBar', 'enableComboPointBar',
	'enableUnitFrames', 'enablePlayerAuraBlacklist', 'enableSocialFriendClassColors',
	'enableStatueKill', 'enableRoguePoisonReminder', 'enablePerformanceMonitor',
	'enablePlayerCastBar', 'enableBossAbilities', 'enableDamageMeter', 'enableTotemFrame',
	'enableCooldownManager', 'enableGeneralUtility', 'enableSpellHistory',
	'enableMerchantAssistant', 'enableMythicPlusTweaks', 'enableMythicPlusTimer',
	'enableObjectiveTracker', 'enableCharSecondaryStatRatings', 'enableCharacterEquipmentAudit',
	'enableClassResourceBar', 'enablePersonalResourceBars',
	'unitFramesDimClassColors',
	'unitFramesDimPowerColors',
}

for _, key in ipairs(featureDefaults) do
	assert(source:find(key .. ' = false,', 1, true), key .. ' is not opt-in by default')
end
assert(source:find('if _G.BetterUIDB[k] == nil then', 1, true),
	'Default initialization no longer preserves existing true/false values')
assert(not source:find('BetterUIDB = defaults', 1, true), 'Defaults overwrite the existing configuration table')

local frame = {}
function frame:RegisterEvent() end
function frame:SetScript(_, callback) self.callback = callback end
local existingDB = { enableUnitFrames = true, enableDamageMeter = false }
local env = setmetatable({
	_G = false,
	BetterUIDB = existingDB,
	CreateFrame = function() return frame end,
	C_Timer = { After = function(_, callback) callback() end },
	print = function() end,
}, { __index = _G })
env._G = env
local namespace = { Features = {} }
local loader = assert(loadfile(root .. 'Core/Core.lua'))
setfenv(loader, env)
loader('BetterUI', namespace)
frame.callback(frame, 'ADDON_LOADED', 'BetterUI')
assert(env.BetterUIDB == existingDB, 'Initialization replaced the existing SavedVariables table')
assert(existingDB.enableUnitFrames == true, 'Existing enabled feature was overwritten')
assert(existingDB.enableDamageMeter == false, 'Existing disabled feature was overwritten')
assert(existingDB.enableChiBar == false, 'Missing feature did not receive the opt-in default')

local function Initialize(db, class)
	local driver = {}
	function driver:RegisterEvent() end
	function driver:SetScript(_, callback) self.callback = callback end
	local sandbox = setmetatable({
		BetterUIDB = {},
		BetterUICharDB = db,
		UnitClassBase = function() return class end,
		CreateFrame = function() return driver end,
		C_Timer = { After = function() end },
	}, { __index = _G })
	sandbox._G = sandbox
	local loadCore = assert(loadfile(root .. 'Core/Core.lua'))
	setfenv(loadCore, sandbox)
	loadCore('BetterUI', { Features = {} })
	driver.callback(driver, 'ADDON_LOADED', 'BetterUI')
	return db
end

for _, spec in ipairs({
	{ 'MONK', 'chiBar' }, { 'ROGUE', 'comboPointBar' },
	{ 'DRUID', 'comboPointBar' }, { 'PALADIN', 'classResourceBar' },
}) do
	local class, prefix = unpack(spec)
	local db = { enableChiBar = true, enableComboPointBar = false, enableClassResourceBar = true }
	db[prefix .. 'Width'], db[prefix .. 'Height'], db[prefix .. 'Spacing'] = 260, 18, 0
	Initialize(db, class)
	assert(db.segmentedResourceBarWidth == 260 and db.segmentedResourceBarHeight == 18
		and db.segmentedResourceBarSpacing == 0, class .. ': current-class appearance was not preserved')
	assert(db.enableChiBar and db.enableComboPointBar == false and db.enableClassResourceBar,
		'Migration changed independent enable choices')
	assert(db[prefix .. 'Width'] == 260, 'Migration overwrote the original configuration')
	db.segmentedResourceBarWidth = 310
	Initialize(db, class == 'MONK' and 'PALADIN' or 'MONK')
	assert(db.segmentedResourceBarWidth == 310 and db.segmentedResourceBarSpacing == 0,
		'An alt login overwrote existing shared dimensions')
end
local fresh = Initialize({}, 'MAGE')
assert(fresh.segmentedResourceBarWidth == 200 and fresh.segmentedResourceBarHeight == 14
	and fresh.segmentedResourceBarSpacing == 2, 'Fresh shared defaults are incorrect')
local fallback = Initialize({ comboPointBarWidth = 240 }, 'MONK')
assert(fallback.segmentedResourceBarWidth == 240 and fallback.segmentedResourceBarHeight == 14)

print('PASS opt-in defaults, saved enable states, current-class dimension migration, zero spacing, alt-login persistence, and fresh/fallback layouts')
