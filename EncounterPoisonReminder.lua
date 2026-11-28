local _, NS = ...
local Feature = {}
NS.Features.EncounterPoisonReminder = Feature
Feature.Poisons = {
	{ id = 2823, name = "Deadly" }, { id = 381664, name = "Amplifying" }, { id = 8679, name = "Wound" },
	{ id = 315584, name = "Instant" }, { id = 381637, name = "Atrophic" }, { id = 5761, name = "Numbing" }, { id = 3408, name = "Crippling" },
}
local driver = CreateFrame("Frame")
local completed, completedNames, context, encounter, encounterName, catalog = {}, {}, nil, nil, nil, nil
local queued, generation = false, 0
local offered, open = {}, {}
local observed = {}
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function ID(value) value = Public(value); if type(value) == "number" and value >= 1 and value == math.floor(value) then return value end end
local function Name(value)
	value = Public(value)
	if type(value) ~= "string" then return end
	value = value:match("^%s*(.-)%s*$")
	if #value > 0 and #value <= 160 then return value end
end
local function Key(value) local name = Name(value); return name and name:lower() end
function Feature:NamedEncounter(value)
	local name = Name(value)
	if name then return { name = name, instance = "Exact encounter name" } end
end
local function DB() return NS.DB or BetterUIDB or {} end
local function Appearance()
	return math.max(24, math.min(64, tonumber(DB().encounterPoisonIconSize) or 36)),
		math.max(0, math.min(16, tonumber(DB().encounterPoisonSpacing) or 6))
end
function Feature:Spec()
	local index = GetSpecialization and Public(GetSpecialization())
	return index and GetSpecializationInfo and ID(GetSpecializationInfo(index))
end
function Feature:GetRules(create)
	local spec = self:Spec(); if not spec then return {} end
	local data = DB().encounterPoisonRules
	if type(data) ~= "table" then if not create then return {} end; data = {}; DB().encounterPoisonRules = data end
	local key = tostring(spec)
	if not data[key] and create then data[key] = {} end
	return data[key] or {}
end
function Feature:GetEncounters()
	if InCombatLockdown() then return {} end
	if catalog then return catalog end
	catalog = {}
	local talents = NS.Features.TalentReminders
	if not talents then catalog = nil; return {} end
	for _, instance in ipairs(talents:GetInstances()) do for _, boss in ipairs(talents:GetBosses(instance.id)) do
		local name, id, map = Name(boss.name)
		if EJ_GetEncounterInfo then
			local journalName, _, _, _, _, _, encounterID, mapID = EJ_GetEncounterInfo(boss.id)
			name, id, map = Name(journalName) or name, ID(encounterID), ID(mapID)
		end
		if name then
			catalog[#catalog + 1] = { id = id, journalID = boss.id, map = map, name = name,
				instance = instance.name, journalInstance = instance.id, names = boss.names, icon = boss.icon }
		end
	end end
	local result = catalog
	if #catalog == 0 then catalog = nil end -- the journal may not have loaded yet
	return result
end
function Feature:GetInstances()
	if InCombatLockdown() then return {} end
	local talents = NS.Features.TalentReminders
	return talents and talents:GetInstances() or {}
end
function Feature:Add(boss, poison, phase)
	if InCombatLockdown() or not boss then return false end
	local instanceName = Name(boss.instanceName)
	if not instanceName and boss.instance ~= "Exact encounter name" then instanceName = Name(boss.instance) end
	if not Name(boss.name) and not instanceName then return false end
	local valid; for _, entry in ipairs(self.Poisons) do if entry.id == poison then valid = true end end
	if not valid or (phase ~= "before" and phase ~= "after") then return false end
	local rules = self:GetRules(true)
	for _, rule in ipairs(rules) do if Key(rule.name) == Key(boss.name) and Key(rule.instanceName) == Key(instanceName) and rule.map == ID(boss.map) and rule.poison == poison and rule.phase == phase then return false end end
	if #rules >= 32 then return false end
	local names = {}; if Name(boss.name) then names[Name(boss.name)] = true end
	for name in pairs(boss.names or {}) do if Name(name) then names[Name(name)] = true end end
	rules[#rules + 1] = { encounter = ID(boss.id), journalID = ID(boss.journalID), map = ID(boss.map), name = Name(boss.name),
		instanceName = instanceName, instance = instanceName or "Exact encounter name", names = names, poison = poison, phase = phase }
	self:Refresh(); return true
end
function Feature:Remove(index)
	if InCombatLockdown() then return end
	table.remove(self:GetRules(true), index); self:Refresh()
end
local function Reset() completed, completedNames, encounter, encounterName, offered, open, observed = {}, {}, nil, nil, {}, {}, {} end
local function CurrentMap()
	local instanceName, kind, difficulty, _, _, _, _, map = GetInstanceInfo()
	map, difficulty = ID(map), ID(difficulty)
	local key = tostring(map) .. ":" .. tostring(difficulty) .. ":" .. (Key(instanceName) or "")
	if context ~= key then Reset(); context = key end
	return map, Public(kind), difficulty, Name(instanceName)
end
local function CaptureEnemy(unit)
	unit = Public(unit)
	if type(unit) ~= "string" or not (unit == "target" or unit == "focus" or unit:match("^nameplate%d+$")) then return end
	local guid = UnitGUID and Public(UnitGUID(unit))
	if type(guid) ~= "string" or not (guid:match("^Creature%-") or guid:match("^Vehicle%-")) then return end
	local name = UnitName and Key(UnitName(unit))
	if not name then return end
	local wanted = false
	for _, rule in ipairs(Feature:GetRules()) do
		if rule.phase == "after" and Key(rule.name) == name then wanted = true; break end
	end
	if not wanted then return end
	local count = 0; for _ in pairs(observed) do count = count + 1 end
	if count >= 256 and not observed[guid] then observed[next(observed)] = nil end
	observed[guid] = name
end
local function Applies(rule, map, kind, difficulty, instanceName)
	if rule.map and rule.map ~= map then return false end
	if not rule.map and rule.instanceName and Key(rule.instanceName) ~= Key(instanceName) then return false end
	if kind ~= "party" and kind ~= "raid" and kind ~= "scenario" then return false end
	if not rule.name then return true end
	if rule.phase == "after" then
		if (rule.encounter and completed[rule.encounter]) or completedNames[Key(rule.name)] then return true end
		local challenge = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and Public(C_ChallengeMode.IsChallengeModeActive())
		if challenge == false and rule.journalID and C_EncounterJournal and C_EncounterJournal.IsEncounterComplete then
			return Public(C_EncounterJournal.IsEncounterComplete(rule.journalID)) == true
		end
		if kind == "raid" and map and rule.encounter and C_RaidLocks and C_RaidLocks.IsEncounterComplete then return Public(C_RaidLocks.IsEncounterComplete(map, rule.encounter, difficulty)) == true end
		return false
	end
	if (encounter and rule.encounter and encounter == rule.encounter) or (encounterName and encounterName == Key(rule.name)) then return true end
	for _, unit in ipairs({ "target", "focus" }) do
		local name = UnitName and Public(UnitName(unit))
		local key = Key(name)
		if key then
			if key == Key(rule.name) then return true end
			for alias in pairs(rule.names or {}) do if Key(alias) == key then return true end end
		end
	end
	return false
end
function Feature:GetMissing()
	local map, kind, difficulty, instanceName = CurrentMap()
	CaptureEnemy("target"); CaptureEnemy("focus")
	local missing, seen = {}, {}
	for _, rule in ipairs(self:GetRules()) do
		local known = C_SpellBook and C_SpellBook.IsSpellKnown and Public(C_SpellBook.IsSpellKnown(rule.poison))
		if known == true and Applies(rule, map, kind, difficulty, instanceName) then
			local readable = C_Secrets and C_Secrets.ShouldSpellAuraBeSecret and Public(C_Secrets.ShouldSpellAuraBeSecret(rule.poison)) == false
			if readable and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
				local aura = C_UnitAuras.GetPlayerAuraBySpellID(rule.poison)
				if not (issecretvalue and issecretvalue(aura)) then
					if aura ~= nil then offered[rule], open[rule] = true, nil
					elseif not offered[rule] then offered[rule], open[rule] = true, true end
					if open[rule] and not seen[rule.poison] then missing[#missing + 1] = rule.poison; seen[rule.poison] = true end
				end
			end
		else open[rule] = nil end
	end
	return missing
end
function Feature:Dismiss()
	for rule in pairs(open) do open[rule] = nil end
	self:Refresh()
end
function Feature:EnsureFrame()
	if self.frame or InCombatLockdown() then return end
	local gate = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
	self.gate = gate
	local frame = CreateFrame("Frame", nil, gate); frame:Hide(); frame:SetSize(56, 36); frame:SetFrameStrata("HIGH"); frame:SetMovable(true); frame:SetClampedToScreen(true)
	local header = CreateFrame("Button", nil, frame); header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:RegisterForDrag("LeftButton")
	NS.ReminderStyle.Header(header, "ENCOUNTER POISON")
	local close = CreateFrame("Button", nil, frame); close:SetSize(18, 18); close:SetPoint("TOPRIGHT", 0, 0)
	local text = NS.ReminderStyle.Text(close, "GameFontHighlightSmall"); text:SetAllPoints(close); text:SetText("x")
	close:SetScript("OnClick", function() self:Dismiss() end)
	header:SetScript("OnDragStart", function() if not InCombatLockdown() and DB().encounterPoisonLocked == false then frame:StartMoving() end end)
	header:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing(); if InCombatLockdown() then return end
		local point, _, relativePoint, x, y = frame:GetPoint(1)
		DB().encounterPoisonPosition = { point = point, relativePoint = relativePoint, x = x, y = y }
	end)
	self.buttons, self.header, self.frame = {}, header, frame
	for _, poison in ipairs(self.Poisons) do
		local id = poison.id
		local button = CreateFrame("Button", nil, frame, "SecureActionButtonTemplate"); button:Hide(); button:SetSize(36, 36)
		button:RegisterForClicks("AnyUp", "AnyDown"); button:SetAttribute("type1", "spell"); button:SetAttribute("spell1", id)
		local icon = NS.ReminderStyle.Icon(button); icon:SetTexture(C_Spell.GetSpellTexture(id))
		local marker = NS.ReminderStyle.Marker(button); marker:SetText("!")
		button:SetScript("OnEnter", function() GameTooltip:SetOwner(button, "ANCHOR_RIGHT"); GameTooltip:SetSpellByID(id); GameTooltip:Show() end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		self.buttons[id] = button
	end
	-- Combat notices have no secure descendants. The state driver hides the
	-- clickable sibling securely; addon combat code only touches this mirror.
	local visual = CreateFrame("Frame", nil, UIParent); visual:Hide(); visual:SetSize(56, 36); visual:SetFrameStrata("HIGH"); visual:SetClampedToScreen(true)
	self.combatVisual, self.visualIcons = visual, {}
	local dismiss = CreateFrame("Button", nil, visual); dismiss:SetSize(18, 18); dismiss:SetPoint("TOPRIGHT", 0, 0)
	local caption = NS.ReminderStyle.Text(dismiss, "GameFontHighlightSmall"); caption:SetAllPoints(dismiss); caption:SetText("x")
	dismiss:SetScript("OnClick", function() self:Dismiss() end)
	for _, poison in ipairs(self.Poisons) do
		local host = CreateFrame("Frame", nil, visual); host:Hide(); host:SetSize(36, 36)
		local icon = NS.ReminderStyle.Icon(host); icon:SetTexture(C_Spell.GetSpellTexture(poison.id))
		local marker = NS.ReminderStyle.Marker(host); marker:SetText("!")
		self.visualIcons[poison.id] = host
	end
end
local function PositionFrame(frame)
	local position = DB().encounterPoisonPosition
	frame:ClearAllPoints()
	if type(position) == "table" and position.point and position.relativePoint then frame:SetPoint(position.point, UIParent, position.relativePoint, position.x or 0, position.y or 0)
	else frame:SetPoint("TOP", UIParent, "TOP", 0, -260) end
end
function Feature:Refresh()
	if InCombatLockdown() then
		self.pending = true
		if self.combatVisual then
			local missing = self._enabled and self:GetMissing() or {}
			local size, spacing = Appearance()
			PositionFrame(self.combatVisual)
			for _, host in pairs(self.visualIcons) do host:Hide() end
			for index, id in ipairs(missing) do local host = self.visualIcons[id]; host:ClearAllPoints(); host:SetSize(size, size); host:SetPoint("TOPLEFT", (index - 1) * (size + spacing), 0); host:Show() end
			self.combatVisual:SetSize(math.max(56, #missing * (size + spacing) + 18), size); self.combatVisual:SetShown(#missing > 0)
		end
		return
	end
	self.pending = nil
	if NS.AddonEditMode and NS.AddonEditMode:IsEditing("encounterPoisons") then
		if self.frame then self.frame:Hide() end
		if self.combatVisual then self.combatVisual:Hide() end
		NS.AddonEditMode:RefreshPreview("encounterPoisons"); return
	end
	if self.combatVisual then self.combatVisual:Hide() end
	if not self._enabled then
		if self.frame then self.frame:Hide() end
		if self.gateRegistered and UnregisterStateDriver then UnregisterStateDriver(self.gate, "visibility"); self.gateRegistered = nil end
		return
	end
	self:EnsureFrame()
	if self.gate and not self.gateRegistered and RegisterStateDriver then RegisterStateDriver(self.gate, "visibility", "[combat] hide; show"); self.gateRegistered = true end
	local frame = self.frame
	PositionFrame(frame)
	local missing = self:GetMissing()
	for _, button in pairs(self.buttons) do button:Hide() end
	local unlocked = not NS.AddonEditMode and DB().encounterPoisonLocked == false
	local size, spacing = Appearance()
	for index, id in ipairs(missing) do local button = self.buttons[id]; button:ClearAllPoints(); button:SetSize(size, size); button:SetPoint("TOPLEFT", (index - 1) * (size + spacing), unlocked and -26 or 0); button:Show() end
	self.header:EnableMouse(unlocked)
	self.header:SetShown(unlocked)
	local width = math.max(56, #missing * (size + spacing) + 18)
	frame:SetSize(unlocked and math.max(160, width) or width, unlocked and size + 26 or size)
	frame:SetShown(#missing > 0 or unlocked)
end
function Feature:Enable()
	if UnitClassBase("player") ~= "ROGUE" then return end
	self._enabled = true
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CHALLENGE_MODE_START", "CHALLENGE_MODE_RESET", "ENCOUNTER_START", "ENCOUNTER_END", "UNIT_DIED", "NAME_PLATE_UNIT_ADDED",
		"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "SPELLS_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do driver:RegisterEvent(event) end
	driver:RegisterUnitEvent("UNIT_AURA", "player"); CurrentMap(); CaptureEnemy("target"); CaptureEnemy("focus"); self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; generation = generation + 1; queued = false; Reset(); driver:UnregisterAllEvents()
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED") end
	self:Refresh()
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:RefreshForLayout() self:Refresh() end
function Feature:RestorePosition()
	if not InCombatLockdown() and self.frame then PositionFrame(self.frame) end
	if self.combatVisual then PositionFrame(self.combatVisual) end
end
driver:SetScript("OnEvent", function(_, event, ...)
	if not Feature._enabled then if event == "PLAYER_REGEN_ENABLED" then driver:UnregisterAllEvents(); Feature:Refresh() end; return end
	CurrentMap()
	if event == "PLAYER_REGEN_DISABLED" then Feature:Refresh(); return end
	if event == "PLAYER_REGEN_ENABLED" then Feature:Refresh() end
	if event == "CHALLENGE_MODE_START" or event == "CHALLENGE_MODE_RESET" then Reset() end
	if event == "UNIT_DIED" then
		local guid = Public((...))
		if type(guid) ~= "string" or not observed[guid] then return end
		completedNames[observed[guid]] = true; observed[guid] = nil
	elseif event == "NAME_PLATE_UNIT_ADDED" then CaptureEnemy((...)); return
	elseif event == "PLAYER_TARGET_CHANGED" then CaptureEnemy("target")
	elseif event == "PLAYER_FOCUS_CHANGED" then CaptureEnemy("focus")
	elseif event == "PLAYER_ENTERING_WORLD" or event == "CHALLENGE_MODE_START" or event == "CHALLENGE_MODE_RESET" then CaptureEnemy("target"); CaptureEnemy("focus") end
	if event == "ENCOUNTER_START" then local id, name = ...; encounter, encounterName = ID(id), Key(name)
	elseif event == "ENCOUNTER_END" then
		local id, name, _, _, success = ...; id, name = ID(id), Key(name)
		if Public(success) == 1 then if id then completed[id] = true end; if name then completedNames[name] = true end end
		encounter, encounterName = nil, nil
	end
	if queued then return end
	queued = true; local serial = generation
	C_Timer.After(0, function() if not Feature._enabled or serial ~= generation then return end; queued = false; Feature:Refresh() end)
end)
