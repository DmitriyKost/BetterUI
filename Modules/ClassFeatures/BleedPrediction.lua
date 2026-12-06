-- Cast-based model, not a restricted-aura reader. All times/identities held
-- here are public observations or explicitly estimated spell mechanics.
local _, NS = ...
local Model = {}
NS.BleedPrediction = Model
local driver = CreateFrame("Frame")
local units, records, pending, seen = {}, {}, {}, {}
local identities, retained = {}, {}
local timer, deadline, changed, enabled
local SPREAD = 1247227
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Number(value) return Public(value) and type(value) == "number" and value == value and value > -math.huge and value < math.huge end
local function Record(unit, create)
	local guid = UnitGUID and Public(UnitGUID(unit))
	if type(guid) ~= "string" then guid = nil end
	local previous = identities[unit]
	if guid and previous and guid ~= previous then
		records[unit] = nil
		for key, cast in pairs(pending) do if cast.unit == unit then pending[key] = nil end end
	end
	-- A private GUID cannot establish a returning unit's identity. An already
	-- observed binding stays valid until its token is removed or reassigned.
	identities[unit] = guid or previous
	local record = records[unit] or (guid and retained[guid])
	if not record and create then record = {} end
	if record then
		records[unit] = record
		if identities[unit] then retained[identities[unit]] = record end
	end
	return record
end
local function Known(spell)
	if C_SpellBook and C_SpellBook.IsSpellKnown then return Public(C_SpellBook.IsSpellKnown(spell)) end
end
local function Target()
	for unit in pairs(units) do
		if not C_Secrets or not C_Secrets.CanCompareUnitTokens or Public(C_Secrets.CanCompareUnitTokens(unit, "target")) == true then
			if Public(UnitIsUnit(unit, "target")) == true then return unit end
		end
	end
end
local function Duration(spell)
	if spell == 703 then
		local razor = Known(1249802)
		if razor == true then return 24 elseif razor == false then return 18 end
	else
		local points = UnitPower("player", Enum.PowerType.ComboPoints)
		local maximum = UnitPowerMax("player", Enum.PowerType.ComboPoints)
		-- Perfect-play fallback only: restricted pre-cast CP uses a public max.
		if not Number(points) or points < 1 then points = maximum end
		if Number(points) and points >= 1 and points <= 10 then return 4 + 4 * points end
	end
end
local function ArmTimer()
	if not enabled then return end
	local now, earliest = GetTime()
	for _, record in pairs(records) do
		for _, spell in ipairs({ 703, 1943 }) do
			local expiration = record[spell]
			if expiration and expiration <= now then record[spell] = nil
			elseif expiration and (not earliest or expiration < earliest) then earliest = expiration end
		end
	end
	for guid, record in pairs(retained) do
		local alive
		for _, spell in ipairs({ 703, 1943 }) do
			local expiration = record[spell]
			if expiration and expiration <= now then record[spell] = nil
			elseif expiration then
				alive = true
				if not earliest or expiration < earliest then earliest = expiration end
			end
		end
		if not alive then retained[guid] = nil end
	end
	if timer and deadline == earliest then return end
	if timer then timer:Cancel(); timer = nil end
	deadline = earliest
	if earliest then
		timer = C_Timer.NewTimer(math.max(.01, earliest - now), function()
			timer, deadline = nil, nil
			if not enabled then return end
			ArmTimer(); if changed then changed() end
		end)
	end
end
local function Apply(unit, spell, duration)
	if not unit or units[unit] == nil or not duration then return end
	local now = GetTime()
	local record = Record(unit, true)
	local remaining = math.max(0, (record[spell] or now) - now)
	record[spell] = now + duration + math.min(remaining, duration * .3)
end
local function Spread()
	local now = GetTime()
	for _, spell in ipairs({ 703, 1943 }) do
		local longest, candidates = now, {}
		for unit, engaged in pairs(units) do
			if engaged then
				local record = Record(unit)
				local expiration = record and record[spell] or now
				longest = math.max(longest, expiration)
				candidates[#candidates + 1] = { unit = unit, expiration = expiration }
			end
		end
		-- Independent choices for each bleed; prefer missing, then shortest.
		-- Actual recipients are not reported, so this is a model assumption.
		table.sort(candidates, function(a, b)
			if a.expiration == b.expiration then return a.unit < b.unit end
			return a.expiration < b.expiration
		end)
		local copied = 0
		for _, candidate in ipairs(candidates) do
			if copied == 2 or longest <= now then break end
			if candidate.expiration < longest then
				local record = Record(candidate.unit, true)
				record[spell] = longest; copied = copied + 1
			end
		end
	end
end
function Model:Forget(unit, died)
	local guid = identities[unit]
	if died and guid then retained[guid] = nil end
	records[unit], units[unit] = nil, nil
	identities[unit] = nil
	for key, cast in pairs(pending) do if cast.unit == unit then pending[key] = nil end end
end
function Model:SetUnits(current)
	for unit in pairs(units) do if current[unit] == nil then self:Forget(unit) end end
	units = {}; for unit, engaged in pairs(current) do units[unit] = engaged; Record(unit) end
	ArmTimer()
end
function Model:HasBoth(unit)
	local record, now = Record(unit), GetTime()
	return record ~= nil and (record[703] or 0) > now and (record[1943] or 0) > now
end
function Model:HasBleed(unit, spell)
	local record = Record(unit)
	return record ~= nil and (record[spell] or 0) > GetTime()
end
function Model:HasAny(unit)
	return self:HasBleed(unit, 703) or self:HasBleed(unit, 1943)
end
function Model:Observe(unit, spell, present, expiration)
	if not enabled or units[unit] == nil then return end
	local record = Record(unit, present == true)
	if present == false then
		if record then record[spell] = nil end
	elseif present == true and Number(expiration) and expiration > GetTime() then
		record[spell] = expiration
	end
end
function Model:Enable(callback)
	changed, enabled = callback, true
	driver:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	driver:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	driver:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
	driver:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
	driver:RegisterEvent("UNIT_DIED")
end
function Model:Disable()
	enabled, changed = false, nil
	driver:UnregisterAllEvents()
	if timer then timer:Cancel(); timer = nil end
	deadline = nil
	units, records, pending, seen = {}, {}, {}, {}
	identities, retained = {}, {}
end
driver:SetScript("OnEvent", function(_, event, unit, ...)
	if enabled and event == "UNIT_DIED" then
		local guid = Public(unit)
		if type(guid) ~= "string" then return end
		local affected = retained[guid] ~= nil
		retained[guid] = nil
		for token, identity in pairs(identities) do
			if identity == guid then Model:Forget(token, true); affected = true end
		end
		if not affected then return end
		ArmTimer(); if changed then changed() end
		return
	end
	if not enabled or Public(unit) ~= "player" then return end
	local target, guid, spell
	if event == "UNIT_SPELLCAST_SENT" then target, guid, spell = ... else guid, spell = ... end
	spell, guid = Public(spell), Public(guid)
	if spell ~= 703 and spell ~= 1943 and spell ~= SPREAD then return end
	local now = GetTime()
	for key, cast in pairs(pending) do if now - cast.time > 10 then pending[key] = nil end end
	for key, time in pairs(seen) do if now - time > 10 then seen[key] = nil end end
	local key = type(guid) == "string" and guid or spell
	if event == "UNIT_SPELLCAST_SENT" then
		pending[key] = { spell = spell, unit = Target(), duration = spell ~= SPREAD and Duration(spell) or nil, time = now }
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if type(guid) == "string" and seen[guid] then return end
		if type(guid) == "string" then seen[guid] = now end
		local cast = pending[key]; pending[key] = nil
		if spell == SPREAD then Spread()
		elseif cast and cast.spell == spell then Apply(cast.unit, spell, cast.duration) end
		ArmTimer(); if changed then changed() end
	else pending[key] = nil end
end)
