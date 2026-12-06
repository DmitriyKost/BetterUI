-- lua tests/personal_resource_dimensions_regression.lua
local root = (arg[1] or '.') .. '/'
local settings = {
	{ setting = 1, value = 1 }, { setting = 2, value = 1 },
	{ setting = 3, value = 0 }, { setting = 4, value = 2 },
	{ setting = 5, value = 1 }, { setting = 6, value = 5 },
	{ setting = 7, value = 5 }, { setting = 8, value = 5 },
	{ setting = 9, value = 70 },
}
local anchor = { point = 'CENTER', relativePoint = 'CENTER', offsetX = 12, offsetY = -45 }
local inactive = { system = 7, settings = { { setting = 6, value = 4 } } }
local layouts = { activeLayout = 3, layouts = {
	{ systems = { { system = 7, settings = settings, anchorInfo = anchor } } },
	{ systems = { inactive } },
} }
local combat, editing, saves = false, false, 0
local callbacks, pending = {}, {}
local live = {}
local driver = {}
function driver:RegisterEvent() end
function driver:SetScript(_, callback) self.callback = callback end
local env = setmetatable({
	_G = false, BetterUIDB = {},
	CreateFrame = function() return driver end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function() return false end,
	EditModeManagerFrame = { IsEditModeActive = function() return editing end },
	Enum = {
		EditModePresetLayoutsMeta = { NumValues = 2 },
		EditModeSystem = { PersonalResourceDisplay = 7 },
		EditModePersonalResourceDisplaySetting = {
			HideHealth = 1, HidePower = 2, HideClassInfo = 3, VisibleSetting = 4, HideAltPower = 5,
			BarWidth = 6, HealthBarHeight = 7, PowerBarHeight = 8,
		},
		PersonalResourceDisplayVisibleSetting = { Always = 0, InCombat = 1, Hidden = 2 },
	},
	C_CVar = { SetCVar = function() error('Sizing changed PRD enable state') end },
	C_EditMode = {
		GetLayouts = function() return layouts end,
		SaveLayouts = function(value)
			assert(value == layouts)
			saves = saves + 1
			driver.callback(driver, 'EDIT_MODE_LAYOUTS_UPDATED')
		end,
	},
	EventRegistry = { RegisterCallback = function(_, event, callback) callbacks[event] = callback end },
	C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end },
	PersonalResourceDisplayFrame = {
		SetBarWidth = function(_, value) live.widthPercent = value end,
		SetHealthBarHeight = function(_, value) live.healthHeight = value end,
		SetPowerBarHeight = function(_, value) live.powerHeight = value end,
	},
}, { __index = _G })
env._G = env
local ns = { Features = {} }
local loader = assert(loadfile(root .. 'Modules/Resources/PersonalResourceDisplay.lua'))
setfenv(loader, env); loader('BetterUI', ns)
local function Drain()
	local count = 0
	while #pending > 0 do
		count = count + 1; assert(count < 20, 'Size saves caused a refresh loop')
		table.remove(pending, 1)()
	end
end
local function AssertUntouched()
	assert(settings[1].value == 1 and settings[2].value == 1 and settings[4].value == 2
		and settings[5].value == 1, 'Sizing revealed hidden PRD bars')
	assert(settings[9].value == 70 and inactive.settings[1].value == 4, 'Sizing changed opacity or an inactive layout')
	assert(layouts.layouts[1].systems[1].anchorInfo == anchor and anchor.offsetX == 12, 'Sizing moved the PRD')
end
local dimensions = ns.GetPersonalResourceDimensions()
assert(dimensions.width == 200 and dimensions.healthHeight == 15 and dimensions.powerHeight == 15 and dimensions.customLayout)
assert(ns.ApplyPersonalResourceDimensions() and saves == 0, 'Untouched sizing controls changed the native layout')
env.BetterUIDB.personalResourceWidth = 260
env.BetterUIDB.personalResourceHealthHeight = 18
env.BetterUIDB.personalResourcePowerHeight = 12
ns.Features.PersonalResourceBars = {
	IsEnabled = function() return true end,
	Enable = function() assert(ns.ApplyPersonalResourceDimensions()) end,
}
assert(ns.ApplyPersonalResourceDimensions())
assert(saves == 1 and settings[6].value == 8 and settings[7].value == 8 and settings[8].value == 2,
	'Width/height display-to-raw conversion is incorrect')
assert(live.widthPercent == 130 and live.healthHeight == 18 and live.powerHeight == 12,
	'Persisted dimensions were not applied to the live PRD')
AssertUntouched(); Drain()
assert(saves == 1, 'Satisfied size overrides were saved repeatedly')
env.BetterUIDB.personalResourceWidth = 280
combat = true
assert(ns.ApplyPersonalResourceDimensions() == false and saves == 1)
combat, editing = false, true
assert(ns.ApplyPersonalResourceDimensions() == false and saves == 1, 'Sizing overwrote unsaved Edit Mode changes')
editing = false
assert(ns.ApplyPersonalResourceDimensions() and saves == 2); Drain()

-- Native Edit Mode changes update opted-in character overrides. Concurrent
-- BetterUI edits are retained when the native dimension itself did not change.
editing = true; callbacks['EditMode.Enter']()
settings[6].value = 7 -- User chooses 240 width in native Edit Mode.
env.BetterUIDB.personalResourceHealthHeight = 20 -- A BetterUI change is pending.
callbacks['EditMode.SavedLayouts']()
assert(env.BetterUIDB.personalResourceWidth == 240 and env.BetterUIDB.personalResourceHealthHeight == 20,
	'Native sizing changes were lost, or unchanged native values overwrote pending BetterUI choices')
editing = false; callbacks['EditMode.Exit'](); Drain()
assert(settings[6].value == 7 and settings[7].value == 10)
AssertUntouched()

local beforePreset = saves
layouts.activeLayout = 1
env.BetterUIDB.personalResourceWidth = 180
assert(ns.ApplyPersonalResourceDimensions() and saves == beforePreset, 'Immutable preset modified a custom layout')
assert(ns.GetPersonalResourceDimensions().customLayout == false)
layouts.activeLayout = 3
assert(ns.ApplyPersonalResourceDimensions()); Drain()
assert(settings[6].value == 4)
env.BetterUIDB.personalResourceWidth = 206
assert(ns.ApplyPersonalResourceDimensions()); Drain()
assert(settings[6].value == 5.3 and live.widthPercent == 103,
	'Exact PRD widths were rounded to Blizzard slider steps')
env.BetterUIDB.personalResourceWidth = 999
env.BetterUIDB.personalResourceHealthHeight = 0
env.BetterUIDB.personalResourcePowerHeight = 99
assert(ns.ApplyPersonalResourceDimensions()); Drain()
assert(settings[6].value == 10 and settings[7].value == 0 and settings[8].value == 20, 'Native size ranges were not enforced')
AssertUntouched()
-- Older custom layouts may omit a newly exposed size field. Append only
-- that explicitly requested native setting without disturbing other entries.
table.remove(settings, 8)
env.BetterUIDB.personalResourcePowerHeight = 20
assert(ns.ApplyPersonalResourceDimensions()); Drain()
assert(settings[8].setting == 9 and settings[8].value == 70)
assert(settings[9].setting == 8 and settings[9].value == 10, 'Missing native size setting was not added')
print('PASS PRD dimensions: native raw conversions, independent heights, no visibility/position/opacity changes, idempotence, combat/Edit Mode deferral, native edit synchronization, and immutable presets')
