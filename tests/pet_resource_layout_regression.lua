-- lua tests/pet_resource_layout_regression.lua Modules/UnitFrames/UnitFrames.lua
local f = assert(io.open(arg[1] or 'Modules/UnitFrames/UnitFrames.lua'))
local source = f:read('*a'); f:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function Region()
	local obj = { shown = true }
	function obj:SetShown(shown) self.shown = shown end
	function obj:IsShown() return self.shown end
	function obj:ClearAllPoints() self.points = {} end
	function obj:SetPoint(...) self.points[#self.points + 1] = { ... } end
	return obj
end
local secret, pet, feature = {}, {}, { _enabled = true }
local env = setmetatable({ Feature = feature, PetFrame = pet, BetterUIDB = {},
	Scrub = function(value) if value ~= secret then return value end end,
	selectedPowerSources = {},
	hiddenPowerTargets = {},
}, { __index = _G }); env._G = env
local loader = assert(loadstring(Section('local function ApplyTextVisibility(', 'local function SyncText(')
	.. Section('local function UpdatePetPowerLayout(', 'local function StyleLegacyFrame(')
	.. '\nreturn UpdatePetPowerLayout'))
setfenv(loader, env)
local update = loader()
local state = { root = pet, holder = {}, healthBar = Region(), powerBar = Region(), edges = {}, mirrors = {} }
state.edges[5] = Region()
state.mirrors[1] = { root = pet, powerTarget = state.powerBar, target = Region(), role = 'powerLeft' }
update(state, 0)
assert(not state.powerBar.shown and not state.edges[5].shown and not state.mirrors[1].target.shown,
	'Zero-power pet kept an empty resource strip/divider/text')
assert(state.healthBar.points[2][2] == state.holder, 'Health did not fill unused resource space')
update(state, 100)
assert(state.powerBar.shown and state.edges[5].shown and state.mirrors[1].target.shown,
	'Pet with usable energy/mana lost its resource display')
assert(state.healthBar.points[2][2] == state.powerBar, 'Health overlaps restored resource row')
update(state, secret)
assert(state.powerBar.shown, 'Restricted maximum incorrectly removed a usable resource')
local sibling = { root = {}, powerBar = Region() }
update(sibling, 0)
assert(sibling.powerBar.shown, 'Pet layout changed a sibling frame')
feature._enabled = false
update(state, 0)
assert(state.powerBar.shown, 'Disabled pet hook changed the reskin')
local specText = Section('local function GetSmallSpec(', 'local function GetPartySpec(')
assert(specText:find('_G.PetFrameFlash, _G.PetAttackModeTexture', 1, true),
	'Animated portrait threat/combat art is not reparented away with the portrait')
local petHealth, otherHealth, target = {}, {}, {}
local playerColor = { r = 0, g = 1, b = 0.6 }
local npcColor, npcQueries = { 0.9, 0.2, 0.8 }, 0
env.PetFrameHealthBar = petHealth
env.NS = {}
env.UnitIsPlayer = function(unit) return unit == 'player' end
env.UnitClassBase = function(unit) assert(unit == 'player'); return 'MONK' end
env.C_ClassColor = { GetClassColor = function(class) assert(class == 'MONK'); return playerColor end }
env.GetBetterBlizzBaseColor = function() npcQueries = npcQueries + 1; return unpack(npcColor) end
function target:SetStatusBarColor(...) self.color = { ... } end
local colorLoader = assert(loadstring(Section('local function GetClassColor(', 'local function Scrub(')
	.. Section('local function ApplyHealthColor(', 'local function ApplyTextVisibility(')
	.. '\nreturn ApplyHealthColor'))
setfenv(colorLoader, env); local applyColor = colorLoader()
applyColor(petHealth, target, 'pet')
assert(target.color[1] == playerColor.r and target.color[2] == playerColor.g and npcQueries == 0,
	'Pet health uses NPC/reaction color instead of its player owner class')
npcColor = { 0.2, 0.3, 0.9 }; petHealth.unit = 'vehicle'
applyColor(petHealth, target)
assert(target.color[2] == playerColor.g and target.color[3] == playerColor.b and npcQueries == 0,
	'Native pet refresh or vehicle unit changed the owner class color')
applyColor(otherHealth, target, 'target')
assert(npcQueries == 1 and target.color[1] == npcColor[1], 'Pet-specific color override affected another unit frame')
print('PASS pet resource row: zero maximum collapses, usable power restores, secret preservation, sibling/disable isolation, animated portrait-art suppression')
