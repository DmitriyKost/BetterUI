local root = (arg[1] or '.') .. '/'
local secret = {}
local now, target, cp, maximum, razor = 0, 'nameplate1', 7, 7, false
local timers, frames, changes = {}, {}, 0
local ns = {}
local env = setmetatable({
	CreateFrame = function()
		local frame = { events = {} }; frames[#frames + 1] = frame
		function frame:SetScript(_, fn) self.event = fn end
		function frame:RegisterUnitEvent(event, unit) assert(unit == 'player'); self.events[event] = true end
		function frame:RegisterEvent(event) self.events[event] = true end
		function frame:UnregisterAllEvents() self.events = {} end
		return frame
	end,
	GetTime = function() return now end,
	issecretvalue = function(value) return value == secret end,
	Enum = { PowerType = { ComboPoints = 4 } },
	UnitPower = function() return cp end, UnitPowerMax = function() return maximum end,
	UnitIsUnit = function(unit) return target == secret and secret or unit == target end,
	C_SpellBook = { IsSpellKnown = function(id) assert(id == 1249802); return razor end },
	C_UnitAuras = setmetatable({}, { __index = function() error('Prediction read restricted auras') end }),
	C_Timer = { NewTimer = function(delay, fn)
		local timer = { at = now + delay, callback = fn }; timers[#timers + 1] = timer
		function timer:Cancel() self.cancelled = true end
		return timer
	end },
}, { __index = _G })
local loader = assert(loadfile(root .. 'Modules/ClassFeatures/BleedPrediction.lua')); setfenv(loader, env); loader('BetterUI', ns)
local model, driver = ns.BleedPrediction, frames[1]
local guid = 0
local function Cast(spell, beforeSuccess)
	guid = guid + 1; local id = 'cast' .. guid
	driver.event(driver, 'UNIT_SPELLCAST_SENT', 'player', 'localized target', id, spell)
	if beforeSuccess then beforeSuccess(id) end
	driver.event(driver, 'UNIT_SPELLCAST_SUCCEEDED', 'player', id, spell)
	return id
end
local function Advance(time)
	now = time
	local work = timers; timers = {}
	for _, timer in ipairs(work) do
		if not timer.cancelled and timer.at <= now then timer.callback()
		elseif not timer.cancelled then timers[#timers + 1] = timer end
	end
end
local current = {}
for index = 1, 12 do current['nameplate' .. index] = true end
current.nameplate99 = false
local function Count() local n = 0; for unit, engaged in pairs(current) do if engaged and model:HasBoth(unit) then n = n + 1 end end; return n end
local function Reset()
	model:Disable(); model:Enable(function() changes = changes + 1 end); model:SetUnits(current)
	now, target, cp, maximum, razor = 0, 'nameplate1', 7, 7, false
end
Reset()
local changesBefore = changes
for index = 1, 20 do driver.event(driver, 'UNIT_DIED', 'untracked-enemy-' .. index) end
assert(changes == changesBefore, 'Unrelated deaths triggered full coverage refreshes')
Cast(703); assert(Count() == 0, 'One bleed counted as full coverage')
Cast(1943, function() target = 'nameplate2'; cp = 0 end)
assert(model:HasBoth('nameplate1') and not model:HasBoth('nameplate2'), 'Success used post-cast target/CP instead of SENT snapshot')
Cast(1247227); assert(Count() == 3, 'One Tempest should add at most two recipients per bleed')
local duplicate = Cast(1247227); assert(Count() == 5)
driver.event(driver, 'UNIT_SPELLCAST_SUCCEEDED', 'player', duplicate, 1247227)
assert(Count() == 5, 'Duplicate success spread twice')
Cast(1247227); Cast(1247227); Cast(1247227); Cast(1247227)
assert(Count() == 12 and not model:HasBoth('nameplate99'), 'Coverage capped at ten or included unengaged units')
Advance(18); assert(Count() == 0 and changes > 0, 'Expiration did not invalidate paired coverage')
Reset(); now = 10; Cast(1247227); assert(Count() == 0, 'Spread invented source bleeds')
Reset(); Cast(703); now = 17; Cast(703); Cast(1943)
Advance(35); assert(Count() == 1, 'Pandemic remainder was not preserved')
Advance(36); assert(Count() == 0, 'Pandemic refresh exceeded base + actual carryover')
Reset(); Cast(703); Cast(1943); now = 1; Cast(703)
Advance(24.4); assert(Count() == 0, 'Pandemic carryover exceeded 30 percent')
Reset(); razor = true; Cast(703); Cast(1943)
Advance(20); assert(Count() == 1, 'Razor Wire duration extension ignored')
Advance(24); assert(Count() == 0)
Reset(); cp = secret; Cast(703); Cast(1943)
Advance(17); assert(Count() == 1, 'Restricted CP did not use public maximum assumption')
Reset(); cp, maximum = secret, secret; Cast(703); Cast(1943); assert(Count() == 0, 'Unavailable CP invented Rupture duration')
Reset(); target = secret; Cast(703); Cast(1943); assert(Count() == 0, 'Private target identity guessed a recipient')
Reset(); Cast(703)
Cast(1943, function(id) driver.event(driver, 'UNIT_SPELLCAST_FAILED', 'player', id, 1943) end)
assert(Count() == 0, 'Failed cast still applied a bleed')
Reset(); Cast(703); Cast(1943)
model:Observe('nameplate1', 703, false); assert(Count() == 0, 'Readable absence failed to correct an estimate')
model:Observe('nameplate1', 703, true, 40); assert(Count() == 1)
model:Observe('nameplate1', 703, true, secret); assert(Count() == 1, 'Private expiration replaced safe prediction')
Reset(); Cast(703); Cast(1943)
current.nameplate1 = nil; model:SetUnits(current); current.nameplate1 = true; model:SetUnits(current)
assert(Count() == 0, 'Recycled nameplate inherited the old enemy bleeds')
Reset(); Cast(703)
Cast(1943, function() model:Forget('nameplate1'); model:SetUnits(current) end)
assert(Count() == 0, 'Pending cast crossed a nameplate-removal boundary')
Cast(703); Cast(1943); model:Disable(); Advance(100)
assert(not next(driver.events) and Count() == 0, 'Disable left tracking/timer state alive')
local identities = { nameplate1 = 'Creature-A' }
env.UnitGUID = function(unit) return identities[unit] end
Reset(); Cast(703); Cast(1943)
model:Forget('nameplate1'); model:SetUnits({})
identities.nameplate1, identities.nameplate20 = nil, 'Creature-A'
model:SetUnits({ nameplate20 = true })
assert(model:HasBoth('nameplate20'), 'Same enemy returning under a new token lost unexpired bleeds')
identities.nameplate20 = 'Creature-B'
assert(not model:HasAny('nameplate20'), 'Different enemy reused the old coverage')
identities.nameplate20 = 'Creature-A'
assert(model:HasBoth('nameplate20'), 'Returning known GUID was not restored')
model:Forget('nameplate20'); model:SetUnits({})
Advance(19)
model:SetUnits({ nameplate20 = true })
assert(not model:HasBleed('nameplate20', 703) and model:HasBleed('nameplate20', 1943),
	'Hidden time paused bleed expiration instead of preserving remaining durations')
model:Forget('nameplate20'); model:SetUnits({})
driver.event(driver, 'UNIT_DIED', secret) -- opaque identities must not be compared or indexed
driver.event(driver, 'UNIT_DIED', 'Creature-A')
model:SetUnits({ nameplate20 = true })
assert(not model:HasAny('nameplate20'), 'Confirmed offscreen death left retained coverage')
identities.nameplate1, identities.nameplate20 = 'Creature-C', nil
Reset(); Cast(703); Cast(1943); model:Forget('nameplate1'); model:SetUnits({})
identities.nameplate20 = secret; model:SetUnits({ nameplate20 = true })
assert(not model:HasAny('nameplate20'), 'Private returning identity guessed retained coverage')
identities.nameplate20 = 'Creature-C'; assert(model:HasBoth('nameplate20'))
model:Forget('nameplate20', true); assert(not model:HasAny('nameplate20'), 'Known dead token restored its cache')
identities.nameplate1 = 'Creature-D'; Reset(); Cast(703); Cast(1943)
model:Forget('nameplate1'); model:SetUnits({}); Advance(40)
model:SetUnits({ nameplate1 = true }); assert(not model:HasAny('nameplate1'), 'Expired detached cache restored old bleeds')
model:Disable(); model:Enable(function() end); model:SetUnits({ nameplate1 = true })
assert(not model:HasAny('nameplate1'), 'Disable/spec reset retained a previous model')
model:Disable()
print('PASS BleedPrediction: paired coverage, pre-cast CP/target snapshots, two-recipient spreading, pandemic/expiration, Razor Wire, restricted data, failures, pooling and cleanup')
