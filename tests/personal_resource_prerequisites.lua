-- Run from the repository with Lua 5.1: lua tests/personal_resource_prerequisites.lua
local root = (arg[1] or '.') .. '/'
local layouts = {
	activeLayout = 3, -- Two native presets precede the custom layout.
	layouts = {
		{
			systems = {
				{
					system = 7,
					settings = {
						{ setting = 1, value = 1 }, -- Hide health: must remain hidden.
						{ setting = 2, value = 1 }, -- Hide power: must remain hidden.
						{ setting = 3, value = 1 }, -- Hide class info: required.
						{ setting = 4, value = 2 }, -- Visible: hidden, must become always.
						{ setting = 5, value = 1 }, -- Hide alt power: unrelated for this request.
					},
				},
			},
		},
	},
}
local cvarEnabled, cvarWrites, saves = false, 0, 0
local editing, combat = false, false
local pending = {}
local events = {}
function events:RegisterEvent() end
function events:SetScript(_, callback) self.callback = callback end
local runtime = { classHidden = true, healthHidden = true, powerHidden = true, altHidden = true, visible = 2 }
local frame = {
	GetVisibleSetting = function() return runtime.visible end,
	SetVisibleSetting = function(_, value) runtime.visible = value end,
	SetHideHealth = function(_, value) runtime.healthHidden = value end,
	SetHidePower = function(_, value) runtime.powerHidden = value end,
	SetHideAltPower = function(_, value) runtime.altHidden = value end,
	SetHideClassInfo = function(_, value) runtime.classHidden = value end,
}
local env = setmetatable({
	_G = false,
	issecretvalue = function() return false end,
	InCombatLockdown = function() return combat end,
	CreateFrame = function() return events end,
	C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end },
	EventRegistry = { RegisterCallback = function() end },
	EditModeManagerFrame = { IsEditModeActive = function() return editing end },
	Enum = {
		EditModePresetLayoutsMeta = { NumValues = 2 },
		EditModeSystem = { PersonalResourceDisplay = 7 },
		EditModePersonalResourceDisplaySetting = {
			HideHealth = 1, HidePower = 2, HideClassInfo = 3, VisibleSetting = 4, HideAltPower = 5,
		},
		PersonalResourceDisplayVisibleSetting = { Always = 0, InCombat = 1, Hidden = 2 },
	},
	C_CVar = {
		GetCVarBool = function() return cvarEnabled end,
		SetCVar = function(name, value)
			assert(name == 'nameplateShowSelf' and value == '1')
			cvarEnabled, cvarWrites = true, cvarWrites + 1
			return true
		end,
	},
	C_EditMode = {
		GetLayouts = function() return layouts end,
		SaveLayouts = function(value) assert(value == layouts); saves = saves + 1 end,
	},
	PersonalResourceDisplayFrame = frame,
}, { __index = _G })
env._G = env
local namespace = {}
local loader = assert(loadfile(root .. 'Modules/Resources/PersonalResourceDisplay.lua'))
setfenv(loader, env)
loader('BetterUI', namespace)

assert(namespace.EnsurePersonalResourceDisplay({ classInfo = true }))
assert(cvarEnabled and cvarWrites == 1, 'PRD master CVar was not enabled exactly once')
assert(saves == 1, 'Required active Edit Mode layout change was not saved')
local settings = layouts.layouts[1].systems[1].settings
assert(settings[1].value == 1 and settings[2].value == 1 and settings[5].value == 1,
	'Unrelated health, power, or alternate-power settings were changed')
assert(settings[3].value == 0 and settings[4].value == 0,
	'Class resources or overall PRD visibility were not enabled')
assert(runtime.classHidden and runtime.healthHidden and runtime.powerHidden and runtime.altHidden,
	'Helper mutated native frame state rather than using the public layout API')

assert(namespace.EnsurePersonalResourceDisplay({ classInfo = true }))
assert(cvarWrites == 1 and saves == 1, 'Satisfied prerequisites were written repeatedly')

combat = true
assert(namespace.EnsurePersonalResourceDisplay({ altPower = true }) == false,
	'Protected prerequisite changes were attempted during combat')
combat = false
editing = true
assert(namespace.EnsurePersonalResourceDisplay({ altPower = true }) == false)
assert(saves == 1 and settings[5].value == 1, 'Unsaved Edit Mode changes can be overwritten')
editing = false

for _, preset in ipairs({ 1, 2 }) do
	layouts.activeLayout = preset
	assert(namespace.EnsurePersonalResourceDisplay({ altPower = true }))
	assert(saves == 1 and settings[5].value == 1, 'Preset selection changed an inactive custom layout')
end

layouts.activeLayout = 3
settings[4].value = 1 -- Keep In Combat visibility.
assert(namespace.EnsurePersonalResourceDisplay({ altPower = true }))
assert(settings[4].value == 1 and settings[5].value == 0 and saves == 2)

-- A second inactive custom layout must not be mistaken for the active one.
layouts.layouts[2] = { systems = { { system = 7, settings = { { setting = 3, value = 1 } } } } }
assert(namespace.EnsurePersonalResourceDisplay({ classInfo = true }))
assert(layouts.layouts[2].systems[1].settings[1].value == 1)

local reapplies = 0
namespace.Features = {
	ChiBar = {
		IsEnabled = function() return true end,
		Enable = function()
			reapplies = reapplies + 1
			namespace.EnsurePersonalResourceDisplay({ classInfo = true })
		end,
	},
}
env.C_EditMode.SaveLayouts = function()
	saves = saves + 1
	events.callback(events, 'EDIT_MODE_LAYOUTS_UPDATED')
end
settings[3].value = 1
events.callback(events, 'EDIT_MODE_LAYOUTS_UPDATED')
events.callback(events, 'EDIT_MODE_LAYOUTS_UPDATED')
assert(#pending == 1, 'Layout events were not coalesced')
while #pending > 0 do table.remove(pending, 1)() end
assert(settings[3].value == 0 and reapplies == 2 and saves == 3,
	'Synchronous save notification caused repeated writes or lost layout-switch recovery')

print('PASS PRD prerequisites: custom/preset mapping, selective settings, combat/Edit Mode deferral, coalesced synchronous layout recovery')
