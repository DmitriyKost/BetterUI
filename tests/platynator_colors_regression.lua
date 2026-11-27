local root = (arg[1] or '.') .. '/'
local loaded, instance, classification, level, baseline = true, 'party', 'elite', 90, 90
local player, friendly, mana, tapped, controlled, inCombat, selection, attackable = false, false, true, false, false, false, 3, true
local secret = setmetatable({}, {
	__index = function() error('Indexed secret value') end,
	__lt = function() error('Compared secret value') end,
	__le = function() error('Compared secret value') end,
	__add = function() error('Calculated secret value') end,
})
local function Color(r, g, b) return { r = r, g = g, b = b } end
local palette = { boss = Color(.27, .12, .71), miniboss = Color(.47, .18, .9), caster = Color(.66, .2, .9),
	melee = Color(.32, .9, .71), trivial = Color(.18, .41, .32) }
local elite = { kind = 'eliteType', instancesOnly = true, applyCasterAlways = false,
	enabled = { boss = true, miniboss = true, caster = true, melee = true, trivial = true }, colors = palette }
local reactions = { hostile = Color(.9, .12, .12), friendly = Color(.12, .9, .12), neutral = Color(.9, .9, .12), unfriendly = Color(.9, .51, .12) }
local rules = {
	{ kind = 'threat', colors = { warning = Color(1, 0, 0) } }, -- Not a second threat engine.
	{ kind = 'target', colors = { target = Color(1, 1, 1) } }, -- Not target emphasis.
	{ kind = 'tapped', colors = { tapped = Color(.4, .4, .4) } },
	elite,
	{ kind = 'reaction', colors = reactions },
}
local design = { bars = { { kind = 'cast', autoColors = { { kind = 'fixed', colors = { fixed = Color(1, 0, 1) } } } },
	{ kind = 'health', autoColors = rules } } }
local profile = { style = '_custom', designs = { _custom = design } }
local env = setmetatable({ C_AddOns = { IsAddOnLoaded = function(name) assert(name == 'Platynator'); return loaded end },
	PLATYNATOR_CONFIG = { Profiles = { DEFAULT = profile } }, PLATYNATOR_CURRENT_PROFILE = 'DEFAULT',
	PLATYNATOR_LAST_INSTANCE = { inDungeon = true, inRaid = false, level = 90 },
	issecretvalue = function(v) return v == secret end,
	Enum = { PowerType = { Mana = 0 } },
	UnitIsPlayer = function() return player end,
	UnitTreatAsPlayerForDisplay = function() return false end,
	UnitSelectionType = function() return selection end,
	UnitIsFriend = function() return friendly end,
	UnitClassification = function() return classification end,
	UnitEffectiveLevel = function(unit) return unit == 'player' and baseline or level end,
	UnitHasPowerType = function(_, power) assert(power == 0); return mana end,
	UnitIsBossMob = function() return false end,
	UnitCanAttack = function() return attackable end,
	UnitPlayerControlled = function() return controlled end,
	UnitIsTapDenied = function() return tapped end,
	UnitAffectingCombat = function() return inCombat end,
	IsInInstance = function() return instance ~= 'none', instance end,
	CreateFrame = function() error('Color reader allocated a frame') end,
	C_Timer = { After = function() error('Color reader queued work') end, NewTicker = function() error('Color reader polled') end },
	C_NamePlate = { GetNamePlateForUnit = function() error('Inspected nameplate') end, GetNamePlates = function() error('Scanned plates') end },
}, { __index = _G })
env._G = env
local ns = {}; local loader = assert(loadfile(root .. 'PlatynatorColors.lua')); setfenv(loader, env); loader('BetterUI', ns)
local resolver = ns.PlatynatorColors
local function Check(expected, unit)
	local r, g, b = resolver:GetBaseColor(unit or 'target')
	if not expected then assert(r == nil and g == nil and b == nil, 'Unsupported data produced a color'); return end
	assert(r == expected.r and g == expected.g and b == expected.b, 'Wrong base palette color')
end
Check(palette.caster); Check(palette.caster, 'focus'); Check(palette.caster, 'targettarget'); Check(palette.caster, 'focustarget')
elite.enabled.caster = false; Check(reactions.hostile); elite.enabled.caster = true
mana = false; Check(palette.melee)
level = 91; Check(palette.miniboss)
level = 92; Check(palette.boss)
level = -1; Check(palette.boss)
classification = 'normal'; level = 90; Check(palette.trivial)
mana = true; elite.applyCasterAlways = true; Check(palette.caster); elite.applyCasterAlways = false
classification = 'elite'; level = 95; baseline = 100
env.PLATYNATOR_LAST_INSTANCE.level = 94; Check(palette.miniboss) -- Dungeon scaling, not the player's level.
env.PLATYNATOR_LAST_INSTANCE.inDungeon = false; env.PLATYNATOR_LAST_INSTANCE.inRaid = true
env.PLATYNATOR_LAST_INSTANCE.level = 90; instance = 'raid'; level = 92; Check(palette.miniboss)
level = -1; Check(palette.boss)
level, baseline, instance = 90, 90, 'none'; Check(reactions.hostile)
elite.instancesOnly = false; Check(palette.caster); elite.instancesOnly = true
instance = 'party'; env.PLATYNATOR_LAST_INSTANCE = { inDungeon = true, level = 90 }
instance = 'scenario'; Check(reactions.hostile); instance = 'party'
selection = 2; Check(reactions.neutral)
selection, friendly = 3, true; Check(reactions.friendly)
friendly, selection = false, 1; Check(palette.caster)
selection = 3; tapped = true; Check(Color(.4, .4, .4))
controlled = true; Check(palette.caster); controlled, tapped = false, false
table.insert(rules, 1, { kind = 'rarity', colors = { rare = Color(.2, .4, .6), rareElite = Color(.4, .6, .8) } })
classification = 'rare'; Check(Color(.2, .4, .6)); classification = 'rareelite'; Check(Color(.4, .6, .8))
table.remove(rules, 1); classification = 'elite'
player = true; Check(nil); player = false
-- Current profile changes and color edits are read live, without native-frame hooks.
local second = { style = 'other', designs = { other = { bars = {
	{ kind = 'health', autoColors = { { kind = 'fixed', colors = { fixed = Color(.2, .3, .4) } } } },
} } } }
env.PLATYNATOR_CONFIG.Profiles.Other = second; env.PLATYNATOR_CURRENT_PROFILE = 'Other'; Check(Color(.2, .3, .4))
second.designs.other.bars[1].autoColors[1].colors.fixed.r = .5; Check(Color(.5, .3, .4))
env.PLATYNATOR_CURRENT_PROFILE = 'missing'; Check(palette.caster)
-- Modern assignments supersede the obsolete style key, using only the base design.
profile.design_assignments = {
	{ style = '_notSavedBuiltin', criteria = { 'cannot-attack' } },
	{ style = 'wrongTransient', criteria = { 'is-target' } },
	{ style = 'base', criteria = { 'can-attack' } },
}
profile.designs.base = second.designs.other; Check(Color(.5, .3, .4))
attackable = false; Check(nil); attackable = true
profile.design_assignments = nil
-- Calling the resolver cannot persist computed colors or annotate third-party data.
local function Snapshot(value)
	if type(value) ~= 'table' then return tostring(value) end
	local keys, parts = {}, {}; for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	for _, key in ipairs(keys) do parts[#parts + 1] = tostring(key) .. '=' .. Snapshot(value[key]) end
	return '{' .. table.concat(parts, ',') .. '}'
end
local configBefore = Snapshot(env.PLATYNATOR_CONFIG)
for _ = 1, 20 do Check(palette.caster) end
assert(Snapshot(env.PLATYNATOR_CONFIG) == configBefore, 'Read-only palette lookup changed saved configuration')
-- Restricted metadata never enters Lua math/indexing, and bad palettes fail closed.
for _, field in ipairs({ 'selection', 'mana', 'classification', 'level' }) do
	local old = ({ selection = selection, mana = mana, classification = classification, level = level })[field]
	if field == 'selection' then selection = secret elseif field == 'mana' then mana = secret elseif field == 'classification' then classification = secret else level = secret end
	resolver:GetBaseColor('target')
	if field == 'selection' then selection = old elseif field == 'mana' then mana = old elseif field == 'classification' then classification = old else level = old end
end
Check(nil, secret)
local previous = palette.caster.r
palette.caster.r = secret; Check(nil)
palette.caster.r = math.huge; Check(nil)
palette.caster.r = previous
profile.style = '_builtin'; Check(nil); profile.style = '_custom'
loaded = false; Check(nil); loaded = true
-- Execute the real UnitFrames color dispatch: Platy wins over BBP, class/pet colors win over both.
local file = assert(io.open(root .. 'UnitFrames.lua')); local source = file:read('*a'); file:close()
local start = assert(source:find('local function ApplyHealthColor(', 1, true))
local finish = assert(source:find('local function ApplyTextVisibility(', start, true))
local bbpCalls, classUnit = 0, nil
env.NS = ns
env.GetClassColor = function(unit) classUnit = unit; if player then return Color(.8, .6, .2) end end
env.GetBetterBlizzBaseColor = function() bbpCalls = bbpCalls + 1; return .3, .3, .3 end
env.UnitSelectionColor = function() return .1, .1, .1 end
env.PetFrameHealthBar = {}
local apply = assert(loadstring(source:sub(start, finish - 1) .. '\nreturn ApplyHealthColor')); setfenv(apply, env); apply = apply()
local output = { SetStatusBarColor = function(self, ...) self.color = { ... } end }
apply({ unit = 'target' }, output); assert(output.color[1] == palette.caster.r and output.color[2] == palette.caster.g and output.color[3] == palette.caster.b and bbpCalls == 0)
player = true; apply(env.PetFrameHealthBar, output); assert(classUnit == 'player' and output.color[1] == .8 and bbpCalls == 0)
player, loaded = false, false; apply({ unit = 'focus' }, output); assert(output.color[1] == .3 and bbpCalls == 1)
print('PASS Platynator colors: read-only profile/base-design palette, categories/reactions/tapping, raid/dungeon scaling, updates/fallback, secret isolation, class/pet priority and no nameplate access/polling')
