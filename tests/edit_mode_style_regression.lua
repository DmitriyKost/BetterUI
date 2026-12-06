local root = (arg[1] or '.') .. '/'
local combat, callbacks, getters, hooks = false, {}, 0, 0
local secret = {}
local function Texture(alpha)
	local texture = { alpha = alpha or 1 }
	function texture:GetAlpha() return self.alpha end
	function texture:SetAlpha(value) assert(not combat); self.alpha = value end
	return texture
end
local function Selection()
	local selection = { TopEdge = Texture(), Center = Texture(.8), MouseOverHighlight = { TopEdge = Texture() },
		Label = { SetAlpha = function() error('Edit Mode label was dimmed') end }, alpha = 1 }
	function selection:ShowHighlighted() self.TopEdge:SetAlpha(1) end
	function selection:ShowSelected() self.Center:SetAlpha(.8) end
	function selection:ShowEditInstructions() end
	return selection
end
local first, second = { Selection = Selection() }, { Selection = Selection() }
local frames = { [1] = { [1] = first }, [2] = { [15] = second } }
local manager = {}
function manager:GetRegisteredSystemFrame(system, index)
	getters = getters + 1
	return frames[system] and frames[system][index or -1]
end
function manager:RegisterSystemFrame(frame) self.latest = frame end
setmetatable(manager, { __index = function(_, key)
	if key == 'registeredSystemFrames' then error('Read protected native registry table') end
end })
local db, ns = { editModeHighlightOpacity = 100 }, {}
ns.DB = db
local driver = { RegisterEvent = function(self, event) self.event = event end,
	UnregisterAllEvents = function(self) self.event = nil end,
	SetScript = function(self, _, fn) self.callback = fn end }
local env = setmetatable({ EditModeManagerFrame = manager, NUM_CHAT_WINDOWS = 10,
	Enum = { EditModeSystem = { ActionBar = 1, UnitFrame = 2 }, EditModeUnitFrameSystemIndices = { Boss = 15 } },
	InCombatLockdown = function() return combat end, issecretvalue = function(value) return value == secret end,
	CreateFrame = function() return driver end,
	EventRegistry = { RegisterCallback = function(_, event, fn) callbacks[event] = fn end },
	hooksecurefunc = function(object, key, fn)
		hooks = hooks + 1
		local old = object[key]
		object[key] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local load = assert(loadfile(root .. 'Modules/EditMode/EditModeStyle.lua')); setfenv(load, env); load('BetterUI', ns)
callbacks['EditMode.Enter'](); callbacks['EditMode.Exit']()
assert(getters == 0 and hooks == 0, 'Default 100% touched native selection art')
db.editModeHighlightOpacity = 40; ns.EditModeStyle:RefreshSettings()
assert(getters == 0, 'Closed Edit Mode caused a system scan')
callbacks['EditMode.Enter']()
for _, frame in ipairs({ first, second }) do
	assert(frame.Selection.TopEdge.alpha == .4 and math.abs(frame.Selection.Center.alpha - .32) < 1e-9)
	assert(frame.Selection.MouseOverHighlight.TopEdge.alpha == .4 and frame.Selection.alpha == 1)
end
first.Selection:ShowHighlighted(); first.Selection:ShowSelected(); first.Selection:ShowEditInstructions()
assert(first.Selection.TopEdge.alpha == .4 and math.abs(first.Selection.Center.alpha - .32) < 1e-9)
first.Selection.TopEdge:SetAlpha(.5)
assert(first.Selection.TopEdge.alpha == .2, 'Native alpha refresh bypassed highlight opacity')
db.editModeHighlightOpacity = 20; ns.EditModeStyle:RefreshSettings()
assert(first.Selection.TopEdge.alpha == .1, 'Repeated refresh compounded opacity')
local late = { Selection = Selection() }; manager:RegisterSystemFrame(late)
assert(late.Selection.TopEdge.alpha == .2, 'Late registered system retained opaque art')
db.editModeHighlightOpacity = 0; ns.EditModeStyle:RefreshSettings()
assert(first.Selection.TopEdge.alpha == 0 and first.Selection.alpha == 1 and late.Selection.TopEdge.alpha == 0)
callbacks['EditMode.Exit']()
assert(first.Selection.TopEdge.alpha == .5 and first.Selection.Center.alpha == .8 and late.Selection.TopEdge.alpha == 1,
	'Exit did not restore the latest native alpha')
db.editModeHighlightOpacity = 30; callbacks['EditMode.Enter']()
combat = true; callbacks['EditMode.Exit']()
assert(driver.event == 'PLAYER_REGEN_ENABLED', 'Combat restoration was not deferred')
combat = false; driver.callback()
assert(first.Selection.TopEdge.alpha == .5 and driver.event == nil)
callbacks['EditMode.Enter'](); db.editModeHighlightOpacity = 100; ns.EditModeStyle:RefreshSettings()
assert(first.Selection.TopEdge.alpha == .5 and first.Selection.Center.alpha == .8)
print('PASS Edit Mode art: default/closed no-op, public registry lookups, edge/fill/hover opacity without label changes, live settings, no compounding, late systems and native restoration')
