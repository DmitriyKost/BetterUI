local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local callbacks, reads, class = {}, 0, 'ROGUE'
local known, petKnown, ready = { [1766] = true }, {}, { [1766] = true }
local secretTrue, secretFalse = {}, {}
local function NativeBoolean(value)
	if value == secretTrue then return true elseif value == secretFalse then return false end
	return value
end
local Feature, states = { _enabled = true }, {}
local driver = { events = {}, scripts = {} }
function driver:RegisterEvent(event) self.events[event] = true end
function driver:RegisterUnitEvent(event, unit) assert(unit == 'player'); self.events[event] = true end
function driver:UnregisterAllEvents() self.events = {} end
function driver:SetScript(event, fn) self.scripts[event] = fn end
local env = setmetatable({ Feature = Feature, castBarStates = states, NS = {}, CAST_FILL_TEXTURE = 'flat',
	CreateFrame = function() return driver end,
	CreateColor = function(...) return { ... } end,
	UnitClassBase = function() return class end,
	UnitCanAttack = function(_, unit) return unit ~= 'pet' and unit ~= 'friendly' end,
	IsEditModeActive = function() return false end,
	issecretvalue = function(value) return value == secretTrue or value == secretFalse end,
	Scrub = function(value) if value ~= secretTrue and value ~= secretFalse then return value end end,
	Enum = { SpellBookSpellBank = { Pet = 2 } },
	C_SpellBook = { IsSpellKnown = function(id, bank) return (bank == 2 and petKnown[id] or bank ~= 2 and known[id]) or false end },
	C_Spell = { GetSpellCooldownDuration = function(id, ignoreGCD)
		assert(ignoreGCD == true, 'GCD contaminated interrupt readiness'); reads = reads + 1
		if ready[id] == nil then return nil end
		return { IsZero = function() return ready[id] end }
	end },
	C_CurveUtil = { EvaluateColorFromBoolean = function(predicate, yes, no)
		-- This is the native engine boundary; addon code must never inspect it.
		if NativeBoolean(predicate) then return yes else return no end
	end, CreateCurve = function() error('Numeric curve is not secret-safe') end },
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
}, { __index = _G })
local colorsStart, colorsEnd = assert(source:find('local CAST_COLORS =', 1, true)), assert(source:find('local Feature =', 1, true))
local first, last = assert(source:find('local INTERRUPT_SPELLS =', 1, true)), assert(source:find('local function CastInterruptibilityFlag', 1, true))
local chunk = assert(loadstring(source:sub(colorsStart, colorsEnd - 1) .. source:sub(first, last - 1)
	.. '\nreturn ApplyCastBarFill, StartInterruptTracking, StopInterruptTracking, CAST_COLOR_OBJECTS'))
setfenv(chunk, env)
local apply, start, stop, colors = chunk()
local function Bar(unit, kind, notInterruptible)
	local texture = {}
	function texture:SetVertexColorFromBoolean(flag, yes, no) self.color = NativeBoolean(flag) and yes or no end
	local bar = { unit = unit, texture = texture, writes = 0 }
	function bar:IsShown() return self.shown ~= false end
	function bar:SetStatusBarTexture(value) assert(value == 'flat'); self.writes = self.writes + 1 end
	function bar:SetStatusBarColor() end
	function bar:GetStatusBarTexture() return self.texture end
	states[bar] = { active = true, castKind = kind or 'cast', nonInterruptible = notInterruptible or false }
	return bar
end
local function Drain() local pending = callbacks; callbacks = {}; for _, fn in ipairs(pending) do fn() end end
local function Event(event, unit) driver.scripts.OnEvent(driver, event, unit); Drain() end
start()
assert(driver.events.SPELL_UPDATE_COOLDOWN and driver.events.UNIT_PET)
local target, focus = Bar('target'), Bar('focus', 'channel')
apply(target, states[target]); apply(focus, states[focus])
assert(target.texture.color == colors.cast and focus.texture.color == colors.channel and reads == 1,
	'Ready colors changed or identical interrupt queries were repeated per frame')
ready[1766] = secretFalse
local texturesBefore = target.writes + focus.writes
for _ = 1, 20 do driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN') end
local before = reads; Drain()
assert(reads == before + 1 and target.texture.color == colors.interrupted and focus.texture.color == colors.interrupted)
assert(target.writes + focus.writes == texturesBefore, 'Cooldown-only repaint reinstalls native bar textures')
states[target].nonInterruptible = secretTrue; apply(target, states[target])
assert(target.texture.color == colors.nonInterruptible, 'Cooldown red overrode uninterruptible gray')
states[target].castKind = 'interrupted'; apply(target, states[target])
assert(target.texture.color == colors.interrupted, 'Confirmed interruption lost its red finish')
states[target].castKind, states[target].nonInterruptible = 'cast', secretFalse
ready[1766] = secretTrue; Event('SPELL_UPDATE_COOLDOWN')
assert(target.texture.color == colors.cast and focus.texture.color == colors.channel, 'Readiness recovery did not repaint an active cast/channel')
local pet, friendly = Bar('pet'), Bar('friendly')
ready[1766] = false; Event('SPELL_UPDATE_COOLDOWN')
assert(pet.texture.color == colors.cast and friendly.texture.color == colors.cast, 'Friendly cast inherited player interrupt cooldown')
local unknown = Bar('boss1'); states[unknown].castKind = nil; apply(unknown, states[unknown])
assert(unknown.writes == 0, 'Unknown native fill was replaced')
class, known, ready = 'DRUID', { [106839] = true, [78675] = true }, { [106839] = secretFalse, [78675] = secretTrue }
Event('SPELLS_CHANGED'); assert(target.texture.color == colors.cast, 'Another ready interrupt was ignored')
ready[78675] = secretFalse; Event('SPELL_UPDATE_COOLDOWN'); assert(target.texture.color == colors.interrupted)
ready[78675] = nil; Event('SPELL_UPDATE_COOLDOWN'); assert(target.texture.color == colors.cast, 'Missing cooldown became not-ready')
known = {}; Event('SPELLS_CHANGED'); assert(target.texture.color == colors.cast, 'No learned interrupt became not-ready')
class, petKnown, ready = 'WARLOCK', { [19647] = true }, { [19647] = false }
Event('UNIT_PET', 'player'); assert(target.texture.color == colors.interrupted, 'Pet interrupt was not tracked')
petKnown = {}; Event('UNIT_PET', 'player'); assert(target.texture.color == colors.cast)
Feature._enabled = false; stop(); local oldWrites = target.writes
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
assert(not next(driver.events) and target.writes == oldWrites, 'Disabled tracking still runs')
Feature._enabled = true; start(); driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); stop(); Feature._enabled = false; Drain()
assert(target.writes == oldWrites, 'Stale callback revived disabled styles')
assert(source:find('StartInterruptTracking()', source:find('function Feature:Enable()', 1, true), true))
assert(source:find('StopInterruptTracking()', source:find('function Feature:Disable()', 1, true), true))
print('PASS unit cast interrupt colors: GCD-free shared snapshots, secret Boolean rendering, gray/interruption priority, channel recovery, friendly/unknown isolation, multiple/pet interrupts and disabled cleanup')
