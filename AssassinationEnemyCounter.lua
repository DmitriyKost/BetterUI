-- Bleed coverage model over engaged nameplate tokens. No plate-frame access.
local _, NS = ...
local Feature = {}
NS.Features.AssassinationEnemyCounter = Feature
local driver = CreateFrame("Frame")
local units, queued, tracking = {}, false, false
local deadStates = {}
local records, dirty = {}, {}
local fullUpdate = false
local Queue
local auraAccessSignature
local dataEvents = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FLAGS", "UNIT_FACTION", "UNIT_HEALTH",
	"UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "GROUP_ROSTER_UPDATE", "UNIT_AURA",
	"ADDON_RESTRICTION_STATE_CHANGED" }
local BLEEDS = { 703, 1943 } -- Full coverage requires BOTH of our main bleeds.
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Boolean(value) if not Secret(value) and type(value) == "boolean" then return value end end
local function PlateToken(unit)
	return not Secret(unit) and type(unit) == "string" and unit:match("^nameplate%d+$") ~= nil
end
local function GroupActors()
	local actors, unknown = {}, false
	local function Add(unit)
		local exists = Boolean(UnitExists(unit))
		if exists then actors[#actors + 1] = unit elseif exists == nil then unknown = true end
	end
	Add("player"); Add("pet")
	if IsInRaid and Boolean(IsInRaid()) == true then
		for index = 1, 40 do Add("raid" .. index); Add("raidpet" .. index) end
	else
		for index = 1, 4 do Add("party" .. index); Add("partypet" .. index) end
	end
	return actors, unknown
end
local function GroupEngaged(unit, actors, unknown)
	if not UnitThreatSituation then return nil end
	for _, actor in ipairs(actors) do
		local status = UnitThreatSituation(actor, unit)
		if Secret(status) then unknown = true
		elseif type(status) == "number" and status >= 0 and status <= 3 then
			-- Zero is still a real entry on the threat table; don't require
			-- personal aggro or damage when the tank/pet pulled the enemy.
			return true
		elseif status ~= nil then unknown = true end
	end
	if not unknown then return false end
end
local function AuraAccess()
	local allowed = {}
	if not C_Secrets or not C_Secrets.ShouldSpellAuraBeSecret then return allowed end
	for _, spell in ipairs(BLEEDS) do
		allowed[spell] = Boolean(C_Secrets.ShouldSpellAuraBeSecret(spell)) == false
	end
	return allowed
end
local function ReadOwnBleed(unit, spell, allowed)
	if not allowed[spell] then return nil end
	-- RequiresNonSecretAura can silently return nothing. Preflight the spell;
	-- never interpret a blocked lookup as evidence of absence.
	local aura = C_UnitAuras.GetUnitAuraBySpellID(unit, spell)
	if Secret(aura) then return nil end
	if aura == nil then
		if NS.BleedPrediction then NS.BleedPrediction:Observe(unit, spell, false) end
		return false
	end
	if type(aura) ~= "table" then return nil end
	local mine = Boolean(aura.isFromPlayerOrPlayerPet)
	local source = aura.sourceUnit
	if mine == true or not Secret(source) and source == "player" then
		if NS.BleedPrediction then NS.BleedPrediction:Observe(unit, spell, true, aura.expirationTime) end
		return true
	end
	-- Only the FIRST matching instance is returned. Another Rogue's bleed
	-- does not prove ours absent; its presence is inconclusive, not missing.
	return nil
end
local function OwnBleedPair(unit, allowed)
	if not allowed[703] and not allowed[1943] then return nil end
	if not C_UnitAuras or not C_UnitAuras.GetUnitAuraBySpellID
		or not UnitIsVisible or Boolean(UnitIsVisible(unit)) ~= true then return nil end
	-- This exact getter does not have RequiresUnitAuraAccess; indexed and
	-- enumerating getters do. No enumeration or restricted-state arithmetic.
	local garrote = ReadOwnBleed(unit, 703, allowed)
	local rupture = ReadOwnBleed(unit, 1943, allowed)
	local pair
	if garrote == false or rupture == false then pair = false
	elseif garrote == true and rupture == true then pair = true end
	return pair, garrote, rupture
end
local function EligibleScope()
	if UnitClassBase("player") ~= "ROGUE" or not GetSpecialization or not GetSpecializationInfo then return end
	local index = GetSpecialization()
	if Secret(index) or not index then return end
	local spec = GetSpecializationInfo(index)
	if Secret(spec) or spec ~= 259 then return end
	return "BLEED COVERAGE"
end
local function StopTracking()
	for _, event in ipairs(dataEvents) do driver:UnregisterEvent(event) end
	tracking = false; wipe(units); wipe(deadStates)
	wipe(records); wipe(dirty)
	if NS.BleedPrediction then NS.BleedPrediction:Disable() end
	if NS.BleedCoverageIcons then NS.BleedCoverageIcons:Disable() end
	Feature.counts = nil
end
local function Seed()
	-- One-time bootstrap for plates already present when enabling;
	-- subsequent events accept ANY numeric token, not just this seed range.
	for index = 1, 100 do
		local unit = "nameplate" .. index
		if Boolean(UnitExists(unit)) == true then units[unit] = true end
	end
end
local function Sample(unit, actors, rosterUnknown, allowed)
	local record = { visible = 0, combat = 0, engaged = 0, unknown = 0, bleeding = 0, bleedUnknown = 0 }
	local exists = Boolean(UnitExists(unit))
	if exists == false then units[unit] = nil; deadStates[unit] = nil; return record end
	if exists == nil then record.unknown = 1; return record end
	local attackable = Boolean(UnitCanAttack("player", unit))
	local dead = Boolean(UnitIsDeadOrGhost(unit))
	deadStates[unit] = dead
	if dead == true and NS.BleedPrediction then NS.BleedPrediction:Forget(unit, true) end
	if attackable == false or dead == true then return record end
	if attackable == nil or dead == nil then record.unknown = 1; return record end
	record.visible = 1
	local fighting = Boolean(UnitAffectingCombat(unit))
	local engaged = GroupEngaged(unit, actors, rosterUnknown)
	-- Dummies and some enemies do not expose a threat entry. A tracked own
	-- application is independent engagement evidence, until that model expires.
	if NS.BleedPrediction and NS.BleedPrediction:HasAny(unit) then engaged = true end
	if fighting then record.combat = 1 end
	if engaged then
		record.engaged = 1
		local covered, garrote, rupture = OwnBleedPair(unit, allowed)
		record.garrote, record.rupture = garrote, rupture
		if covered == true then record.bleeding = 1
		elseif covered == nil then record.bleedUnknown = 1 end
	end
	if fighting == nil or engaged == nil then record.unknown = 1 end
	return record
end
function Feature:Refresh(incremental)
	if not self._enabled then return end
	local scope = EligibleScope()
	if not scope then if tracking then StopTracking() end; return end
	if not tracking then
		tracking = true
		incremental = false
		for _, event in ipairs(dataEvents) do driver:RegisterEvent(event) end
		Seed()
		if NS.BleedPrediction then NS.BleedPrediction:Enable(function() Queue() end) end
	end
	local visible, combat, engaged, unknown, bleeding, bleedUnknown = 0, 0, 0, 0, 0, 0
	local actors, rosterUnknown = GroupActors()
	local allowed = AuraAccess()
	local signature = (allowed[703] and "g" or "-") .. (allowed[1943] and "r" or "-")
	if signature ~= auraAccessSignature then incremental = false; auraAccessSignature = signature end
	for unit in pairs(units) do
		if not incremental or dirty[unit] or not records[unit] then records[unit] = Sample(unit, actors, rosterUnknown, allowed) end
		local record = records[unit]
		visible, combat = visible + record.visible, combat + record.combat
		engaged, unknown = engaged + record.engaged, unknown + record.unknown
		bleeding, bleedUnknown = bleeding + record.bleeding, bleedUnknown + record.bleedUnknown
	end
	wipe(dirty)
	local predicted = bleeding
	local perBleed = { [703] = { count = 0, estimated = false }, [1943] = { count = 0, estimated = false } }
	if NS.BleedPrediction then
		local current = {}
		for unit, record in pairs(records) do
			if units[unit] and record.visible == 1 then current[unit] = record.engaged == 1 end
		end
		NS.BleedPrediction:SetUnits(current)
		for unit in pairs(current) do
			local record = records[unit]
			if record.engaged == 1 and record.bleedUnknown == 1 and NS.BleedPrediction:HasBoth(unit) then predicted = predicted + 1 end
		end
	end
	for unit, record in pairs(records) do
		if units[unit] and record.engaged == 1 then
			for _, entry in ipairs({ { 703, "garrote" }, { 1943, "rupture" } }) do
				local coverage, present = perBleed[entry[1]], record[entry[2]]
				if present == nil then
					coverage.estimated = true
					present = NS.BleedPrediction and NS.BleedPrediction:HasBleed(unit, entry[1])
				end
				if present then coverage.count = coverage.count + 1 end
			end
		end
	end
	self.counts = { visible = visible, combat = combat, engaged = engaged, unknown = unknown,
		bleeding = bleeding, bleedUnknown = bleedUnknown, predicted = predicted, perBleed = perBleed,
		missing = engaged - bleeding - bleedUnknown, scope = scope }
	if NS.BleedCoverageIcons then NS.BleedCoverageIcons:Update(perBleed, engaged) end
end
Queue = function(incremental)
	fullUpdate = fullUpdate or not incremental
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		local all = fullUpdate; queued, fullUpdate = false, false
		if Feature._enabled then Feature:Refresh(not all) end
	end)
end
function Feature:IsEnabled() return self._enabled == true end
local function Start()
	if UnitClassBase("player") ~= "ROGUE" then return end
	Feature._enabled = true
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_SPECIALIZATION_CHANGED",
		"ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do driver:RegisterEvent(event) end
	Feature:Refresh()
end
function Feature:Enable()
	Start()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false
	if NS.BleedCoverageIcons then NS.BleedCoverageIcons:Disable() end
	StopTracking(); driver:UnregisterAllEvents()
end
driver:SetScript("OnEvent", function(_, event, unit)
	if not Feature._enabled then return end
	if event == "PLAYER_ENTERING_WORLD" then
		if tracking then
			if NS.BleedPrediction then NS.BleedPrediction:Disable(); NS.BleedPrediction:Enable(function() Queue() end) end
			wipe(units); wipe(deadStates); wipe(records); wipe(dirty); Seed()
		end
	end
	if event == "UNIT_THREAT_LIST_UPDATE" or event == "UNIT_THREAT_SITUATION_UPDATE" then
		if PlateToken(unit) and units[unit] then dirty[unit] = true; Queue(true) else Queue() end
		return
	end
	if event == "NAME_PLATE_UNIT_REMOVED" then
		if PlateToken(unit) then
			units[unit] = nil; deadStates[unit] = nil; records[unit] = nil
			if NS.BleedPrediction then NS.BleedPrediction:Forget(unit) end
		else return end
		Queue(true); return
	elseif event == "NAME_PLATE_UNIT_ADDED" or event:match("^UNIT_") then
		if not PlateToken(unit) then return end
		if event == "UNIT_HEALTH" and units[unit] and Boolean(UnitIsDeadOrGhost(unit)) == deadStates[unit] then return end
		units[unit] = true
		dirty[unit] = true; Queue(true); return
	elseif event == "PLAYER_SPECIALIZATION_CHANGED" and not Secret(unit) and unit ~= "player" then return end
	Queue()
end)
