local root = (arg[1] or '.') .. '/'
local secret = {}
local combat, kind, difficulty, spec, challenge = false, 'none', 0, 259, false
local units, objects, jobs = {}, {}, {}
local actors = { player = true }
local queries = 0
local reads = {}
local now, timers = 0, {}
local function Object()
	local object = { shown = true, events = {}, scripts = {} }; objects[#objects + 1] = object
	function object:SetScript(event, callback) assert(event ~= 'OnUpdate', 'Counter polls every frame'); self.scripts[event] = callback end
	function object:RegisterEvent(event) self.events[event] = true end
	function object:UnregisterEvent(event) self.events[event] = nil end
	function object:UnregisterAllEvents() self.events = {} end
	function object:CreateTexture() return Object() end
	function object:SetText(value) self.text = value end
	function object:Show() self.shown = true end
	function object:Hide() self.shown = false end
	function object:SetPoint(...) assert(not combat); self.point = { ... } end
	function object:SetSize() assert(not combat) end
	function object:GetCenter() return 500, 300 end
	return setmetatable(object, { __index = function(_, key)
		if key:match('^Set') or key:match('^Enable') or key:match('^Register') or key == 'ClearAllPoints' or key == 'StopMovingOrSizing' then
			return function() end
		end
	end })
end
local ns = { Features = {}, DB = { assassinationEnemyCounterWorldTest = true }, ReminderStyle = {
	Header = function(parent) parent.Label = Object() end,
	Text = function() return Object() end,
} }
local function Info(unit) queries = queries + 1; reads[unit] = (reads[unit] or 0) + 1; return units[unit] end
local env = setmetatable({ UIParent = Object(),
	UnitClassBase = function() return 'ROGUE' end, GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return spec end,
	GetInstanceInfo = function() return 'Test', kind, difficulty end,
	C_ChallengeMode = { IsChallengeModeActive = function() return challenge end },
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	UnitExists = function(unit)
		if actors[unit] ~= nil then return actors[unit] end
		local info = Info(unit); return info ~= nil
	end,
	UnitCanAttack = function(_, unit) return Info(unit).attackable end,
	UnitIsDeadOrGhost = function(unit) return Info(unit).dead end,
	UnitAffectingCombat = function(unit) return Info(unit).combat end,
	UnitThreatSituation = function(actor, unit)
		local info = Info(unit)
		if info.threat == secret then return secret end
		if info.threat == false then return nil end
		if type(info.threat) == 'table' then return info.threat[actor] end
		if actor == 'player' and info.combat == true then return 0 end
	end,
	C_NamePlate = setmetatable({}, { __index = function() error('Counter accessed a forbidden plate frame') end }),
	C_UnitAuras = setmetatable({}, { __index = function() error('Counter guessed bleed coverage from restricted auras') end }),
	CreateFrame = function() assert(not combat); return Object() end,
	wipe = function(table) for key in pairs(table) do table[key] = nil end end,
	GetTime = function() return now end,
	Enum = { PowerType = { ComboPoints = 4 } },
	UnitPower = function() return 7 end, UnitPowerMax = function() return 7 end,
	UnitIsUnit = function(unit) return unit == 'nameplate2' end,
	C_SpellBook = { IsSpellKnown = function() return false end },
	C_Timer = { After = function(_, callback) jobs[#jobs + 1] = callback end, NewTicker = function() error('Counter polls') end,
		NewTimer = function(delay, callback)
			local timer = { callback = callback, at = now + delay }; timers[#timers + 1] = timer
			function timer:Cancel() self.cancelled = true end
			return timer
		end },
}, { __index = _G })
local predictionLoader = assert(loadfile(root .. 'Modules/ClassFeatures/BleedPrediction.lua')); setfenv(predictionLoader, env); predictionLoader('BetterUI', ns)
local predictionDriver = objects[#objects]
local loader = assert(loadfile(root .. 'Modules/ClassFeatures/AssassinationEnemyCounter.lua')); setfenv(loader, env); loader('BetterUI', ns)
local driver, feature = objects[#objects], ns.Features.AssassinationEnemyCounter
local function Event(event, unit) driver.scripts.OnEvent(driver, event, unit) end
local function Drain() local work = jobs; jobs = {}; for _, callback in ipairs(work) do callback() end; assert(#jobs == 0) end
feature:Disable(); assert(next(driver.events) == nil)
units.nameplate1 = { attackable = true, dead = false, combat = true }
units.nameplate2 = { attackable = true, dead = false, combat = false }
units.nameplate3 = { attackable = false, dead = false, combat = true }
units.nameplate4 = { attackable = true, dead = true, combat = true }
units.nameplate5 = { attackable = true, dead = false, combat = secret }
feature:Enable()
assert(feature.counts.visible == 3 and feature.counts.combat == 1 and feature.counts.unknown == 1)
assert(feature.counts.scope == 'BLEED COVERAGE' and driver.events.NAME_PLATE_UNIT_ADDED)
units.nameplate31 = { attackable = true, dead = false, combat = true, threat = false }
Event('NAME_PLATE_UNIT_ADDED', 'nameplate31'); Drain()
assert(feature.counts.combat == 2 and feature.counts.engaged == 1,
	'Scripted NPC-versus-NPC combat was counted as party engagement')
actors.party1 = true; units.nameplate31.threat = { party1 = 3 }
Event('GROUP_ROSTER_UPDATE'); Drain()
assert(feature.counts.engaged == 2, 'Tank-only pull required personal threat')
actors.partypet1 = true; units.nameplate31.threat = { partypet1 = 0 }
Event('GROUP_ROSTER_UPDATE'); Drain()
assert(feature.counts.engaged == 2, 'Pet pull or zero-status threat was excluded')
units.nameplate31.threat = secret
local unrelatedReads = reads.nameplate1
Event('UNIT_THREAT_LIST_UPDATE', 'nameplate31'); Drain()
assert(feature.counts.engaged == 1 and feature.counts.unknown == 2,
	'Restricted threat was treated as confirmed engagement or scripted-combat exclusion')
assert(reads.nameplate1 == unrelatedReads, 'One threat update re-queried unrelated nameplates')
units.nameplate31.threat = { player = 0 }
Event('UNIT_THREAT_SITUATION_UPDATE', 'player'); Drain()
assert(feature.counts.engaged == 2, 'Player-token threat notification did not refresh membership')
units.nameplate31.threat = false
Event('UNIT_THREAT_LIST_UPDATE', 'nameplate31'); Drain(); assert(feature.counts.engaged == 1)
actors.party1, actors.partypet1 = nil, nil
Event('GROUP_ROSTER_UPDATE'); Drain()
units.nameplate31 = nil; Event('NAME_PLATE_UNIT_REMOVED', 'nameplate31'); Drain()
combat = true
for i = 6, 30 do
	local token = 'nameplate' .. i
	units[token] = { attackable = true, dead = false, combat = true }
	Event('NAME_PLATE_UNIT_ADDED', token)
end
assert(#jobs == 1, 'Nameplate burst did not coalesce')
Drain(); assert(feature.counts.combat == 26 and feature.counts.visible == 28, 'Count capped like Scent of Blood')
local before = queries
for _ = 1, 20 do Event('UNIT_HEALTH', 'nameplate1') end
assert(#jobs == 0 and queries - before == 20, 'Living damage events caused whole-pull recounts')
units.nameplate1.dead = true; Event('UNIT_HEALTH', 'nameplate1'); Drain()
assert(feature.counts.combat == 25)
units.nameplate6 = nil; Event('NAME_PLATE_UNIT_REMOVED', 'nameplate6'); Drain(); assert(feature.counts.combat == 24)
units.nameplate6 = { attackable = false, dead = false, combat = true }; Event('NAME_PLATE_UNIT_ADDED', 'nameplate6'); Drain()
assert(feature.counts.combat == 24, 'Reused friendly plate retained previous enemy state')
units.nameplate200 = { attackable = true, dead = false, combat = true }; Event('NAME_PLATE_UNIT_ADDED', 'nameplate200'); Drain()
assert(feature.counts.combat == 25, 'Token outside bootstrap range was ignored')
Event('UNIT_FLAGS', secret); Event('UNIT_FLAGS', 'party1'); assert(#jobs == 0)
kind, difficulty = 'party', 8; Event('PLAYER_ENTERING_WORLD'); Drain()
assert(feature.counts.scope == 'BLEED COVERAGE')
for _, level in ipairs({ 1, 2, 23 }) do
	kind, difficulty, challenge = 'party', level, false
	Event('ZONE_CHANGED_NEW_AREA'); Drain()
	assert(feature.counts and driver.events.UNIT_FLAGS,
		'Normal/Heroic/Mythic dungeon testing incorrectly requires an active key')
end
kind = 'raid'; Event('PLAYER_ENTERING_WORLD'); Drain(); assert(feature.counts)
kind = 'pvp'; feature:Refresh(); assert(feature.counts)
kind = 'none'; ns.DB.assassinationEnemyCounterWorldTest = false; feature:Refresh(); assert(feature.counts)
ns.DB.assassinationEnemyCounterWorldTest = true; feature:Refresh(); assert(feature.counts)
Event('ACTIVE_PLAYER_SPECIALIZATION_CHANGED')
spec = 260; Drain(); assert(not feature.counts and not driver.events.NAME_PLATE_UNIT_ADDED)
spec = 259; combat = false; feature:Enable(); assert(feature.counts)
-- Full coverage requires both of OUR main bleeds on the same enemy.
for unit in pairs(units) do units[unit] = nil end
for i = 1, 6 do units['nameplate' .. i] = { attackable = true, dead = false, combat = true, auras = {} } end
units.nameplate1.auras[703] = { sourceUnit = 'player', duration = secret }
units.nameplate2.auras[1943] = { isFromPlayerOrPlayerPet = true, applications = secret }
units.nameplate3.auras[703] = { sourceUnit = 'player' }
units.nameplate3.auras[1943] = { sourceUnit = 'player' }
units.nameplate5.auras[703] = { sourceUnit = 'party1', isFromPlayerOrPlayerPet = false }
units.nameplate5.auras[1943] = { sourceUnit = 'player' }
units.nameplate6.auras[703] = secret
units.nameplate6.auras[1943] = { sourceUnit = 'player' }
local restrictions, auraQueries = {}, 0
env.C_Secrets = { ShouldSpellAuraBeSecret = function(spell) return restrictions[spell] or false end }
env.UnitIsVisible = function(unit) return not units[unit].invisible end
env.C_UnitAuras = { GetUnitAuraBySpellID = function(unit, spell)
	assert(not restrictions[spell], 'Queried a restricted spell instead of reporting unknown')
	auraQueries = auraQueries + 1; return units[unit].auras[spell]
end }
Event('PLAYER_ENTERING_WORLD'); Drain()
assert(feature.counts.engaged == 6 and feature.counts.bleeding == 1 and feature.counts.missing == 3
	and feature.counts.bleedUnknown == 2, 'Single bleed, another Rogue, or private data was counted as full coverage')
assert(feature.counts.perBleed[703].count == 2 and feature.counts.perBleed[1943].count == 4,
	'Per-bleed coverage incorrectly reused the paired count')
units.nameplate4.auras[1943] = { sourceUnit = 'player' }
Event('UNIT_AURA', 'nameplate4'); Drain()
assert(feature.counts.bleeding == 1 and feature.counts.missing == 3, 'Rupture alone became full coverage')
units.nameplate4.auras[703] = { sourceUnit = 'player' }
Event('UNIT_AURA', 'nameplate4'); Drain()
assert(feature.counts.bleeding == 2 and feature.counts.missing == 2)
units.nameplate4.auras[1943] = { sourceUnit = 'party1' }
Event('UNIT_AURA', 'nameplate4'); Drain()
assert(feature.counts.bleeding == 1 and feature.counts.bleedUnknown == 3,
	'Own Garrote plus another Rogue\'s Rupture was counted as fully covered')
units.nameplate4.auras = {}; Event('UNIT_AURA', 'nameplate4'); Drain()
assert(feature.counts.bleeding == 1 and feature.counts.missing == 3, 'Expired bleed remained counted')
restrictions[703], restrictions[1943] = true, true
local beforeAuras = auraQueries
Event('ADDON_RESTRICTION_STATE_CHANGED'); Drain()
assert(auraQueries == beforeAuras and feature.counts.bleeding == 0 and feature.counts.bleedUnknown == 6
	and feature.counts.missing == 0, 'Blocked getters were queried or mistaken for six missing bleeds')
restrictions[1943] = false
Event('UNIT_AURA', 'nameplate2'); Drain()
assert(feature.counts.bleeding == 0 and feature.counts.bleedUnknown == 4 and feature.counts.missing == 2,
	'Secrecy transition did not invalidate cached units or a missing required bleed failed to establish incomplete coverage')
restrictions[703] = false; Event('ADDON_RESTRICTION_STATE_CHANGED'); Drain()
units.nameplate1.invisible = true; Event('UNIT_AURA', 'nameplate1'); Drain()
assert(feature.counts.bleeding == 1 and feature.counts.bleedUnknown == 3, 'Invisible unit became a false missing bleed')
env.C_Secrets = nil; Event('ADDON_RESTRICTION_STATE_CHANGED'); Drain()
assert(feature.counts.missing == 0 and feature.counts.bleedUnknown == 6, 'Missing safety predicate enabled unsafe absence claims')
for _, spell in ipairs({ 703, 1943, 1247227 }) do
	predictionDriver.scripts.OnEvent(predictionDriver, 'UNIT_SPELLCAST_SENT', 'player', 'target name', 'cast' .. spell, spell)
	predictionDriver.scripts.OnEvent(predictionDriver, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 'cast' .. spell, spell)
end
Drain()
assert(feature.counts.predicted == 3 and feature.counts.engaged == 6 and feature.counts.bleeding == 0,
	'Cast model did not integrate three predicted pairs without fabricating verified aura coverage')
assert(feature.counts.perBleed[703].count == 3 and feature.counts.perBleed[1943].count == 3
	and feature.counts.perBleed[703].estimated and feature.counts.perBleed[1943].estimated,
	'Per-bleed prediction totals were not exposed independently')
local iconData, iconTotal, iconsDisabled
ns.BleedCoverageIcons = {
	Update = function(_, data, total) iconData, iconTotal = data, total end,
	Disable = function() iconsDisabled = true end,
}
feature:Refresh()
assert(feature.display == nil and iconData[703].count == 3 and iconTotal == 6,
	'Normal CDM presentation still forces the diagnostic panel visible')
Event('UNIT_FLAGS', 'nameplate2'); feature:Disable(); Drain()
assert(not feature.counts and next(driver.events) == nil)
assert(iconsDisabled, 'Counter scope/disable did not restore CDM presentation')
assert(not next(predictionDriver.events), 'Counter left prediction active after disable')
for unit in pairs(units) do units[unit] = nil end
units.nameplate2 = { attackable = true, dead = false, combat = false, threat = false }
feature:Enable(); assert(feature.counts.engaged == 0)
for _, spell in ipairs({ 703, 1943 }) do
	predictionDriver.scripts.OnEvent(predictionDriver, 'UNIT_SPELLCAST_SENT', 'player', 'dummy', 'dummy' .. spell, spell)
	predictionDriver.scripts.OnEvent(predictionDriver, 'UNIT_SPELLCAST_SUCCEEDED', 'player', 'dummy' .. spell, spell)
	Drain()
end
assert(feature.counts.engaged == 1 and feature.counts.perBleed[703].count == 1 and feature.counts.perBleed[1943].count == 1,
	'Own successful bleeds on a threatless/combatless dummy still display 0/0')
now = 40
for _, timer in ipairs(timers) do if not timer.cancelled and timer.at <= now then timer.callback() end end
Drain(); assert(feature.counts.engaged == 0, 'Expired model kept a threatless dummy engaged forever')
feature:Disable()
assert(not feature:IsEnabled() and next(driver.events) == nil and not next(predictionDriver.events),
	'Disabling bleed coverage left runtime listeners active')
print('PASS Assassination coverage: own Garrote AND Rupture, single/missing bleed incomplete, ambiguous/private/invisible/blocked data unknown, expiry, secrecy invalidation, group engagement and incremental lifecycle')
