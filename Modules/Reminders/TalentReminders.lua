local _, NS = ...
local Feature = {}
NS.Features.TalentReminders = Feature
local driver = CreateFrame("Frame")
local root, header, queued, manualBoss, manualInstance
local catalog, bosses, instanceIcons = nil, {}, {}
local talentCache = {}
local keyStarted, keyMap
local cards, dismissed, dismissalContext, previewDismissed = {}, {}, nil, false
local MAP_ICON, BUILD_ICON = "Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Book_09"
-- EncounterSearchResultLGMixin uses this portrait subrectangle of the journal
-- texture. The full texture is not a square icon, even at square dimensions.
local INSTANCE_COORDS = { 0.16796875, 0.51171875, 0.03125, 0.71875 }
local FULL_COORDS = { 0, 1, 0, 1 }
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function ID(value) return not Secret(value) and type(value) == "number" and value > 0 and value < 2147483648 and value == math.floor(value) end
local function PublicTable(value) return not Secret(value) and type(value) == "table" and not (issecrettable and issecrettable(value)) end
local function DB() return NS.DB or BetterUIDB or {} end
local function ActiveKey()
	if keyStarted then return true end
	if C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive then
		local active = C_ChallengeMode.IsChallengeModeActive()
		if Secret(active) then return true end
		if active == true then
			keyStarted = true
			local map = select(8, GetInstanceInfo()); keyMap = ID(map) and map or nil
			return true
		end
	end
	return false
end
local function Asset(value, fallback)
	if Secret(value) then return fallback end
	if type(value) == "number" and value > 0 then return value end
	if type(value) == "string" and value ~= "" then return value end
	return fallback
end
function Feature:GetRuleContext(rule, instanceID)
	for _, target in ipairs(rule.instances or {}) do if target.instanceID == instanceID then return target end end
	if rule.instanceID == instanceID then return rule end
end
local function ContextSignature(rule)
	local ids = {}
	for _, target in ipairs(rule.instances or { rule }) do ids[#ids + 1] = target.instanceID end
	table.sort(ids); return table.concat(ids, ",")
end
function Feature:GetRuleIcons(rule, instanceID)
	local target = instanceID and self:GetRuleContext(rule, instanceID) or rule
	local contextIcon = Asset(target and target.contextIcon, nil)
	local coords = FULL_COORDS
	if rule.scope == "boss" then
		if not contextIcon and EJ_GetCreatureInfo and ID(rule.bossID) then contextIcon = select(5, EJ_GetCreatureInfo(1, rule.bossID)) end
	else
		local id = instanceID or rule.instanceID
		if ID(id) then
			if not instanceIcons[id] and EJ_GetInstanceInfo then instanceIcons[id] = Asset(select(4, EJ_GetInstanceInfo(id)), nil) end
			contextIcon = instanceIcons[id] or contextIcon
			if instanceIcons[id] then coords = INSTANCE_COORDS end
		end
	end
	local talentIcon
	if ID(rule.spellID) and C_Spell.GetSpellTexture then talentIcon = C_Spell.GetSpellTexture(rule.spellID) end
	return Asset(contextIcon, MAP_ICON), Asset(talentIcon, Asset(rule.icon, BUILD_ICON)), coords
end
function Feature:ResetDismissals() dismissed, dismissalContext, previewDismissed = {}, nil, false end
function Feature:DismissAll()
	if InCombatLockdown() then return end
	for _, rule in ipairs(self:GetRules()) do dismissed[rule] = true end
	previewDismissed = true; self:Check()
end
local function Spec()
	local index = GetSpecialization(); if not ID(index) then return nil end
	local id = GetSpecializationInfo(index); return ID(id) and id or nil
end
function Feature:GetScopeText()
	return "Saved per specialization on this character. " .. ((NS.DB or BetterUIDB or {}).remindersAllDifficulties == true
		and "Other difficulties are allowed by the shared reminder setting." or "Reminders appear only in Mythic dungeons by default.")
end
function Feature:GetRules() return DB().talentReminderRules or {} end
function Feature:ShowTalentShortcut()
	if InCombatLockdown() then return end
	-- Opening PlayerSpells from this addon callback contaminates native
	-- action-bar updates on this client. Keep native UI activation entirely
	-- with the player; securecallfunction did not prevent the observed taint.
	local key = GetBindingKey and GetBindingKey("TOGGLETALENTS")
	local label = not Secret(key) and type(key) == "string" and key ~= "" and key or nil
	if label and GetBindingText then label = GetBindingText(label, "KEY_") end
	if Secret(label) or type(label) ~= "string" or label == "" then label = nil end
	NS.Print(label and ("Open Talents with " .. label .. " to change your build.")
		or "Open Talents using Blizzard's Talents button or your keybind to change your build.")
end
function Feature:GetInstances()
	if InCombatLockdown() then return {} end
	if catalog then return catalog end
	if not EJ_GetInstanceByIndex or not EJ_GetCurrentTier or not EJ_GetNumTiers then return {} end
	local original = EJ_GetCurrentTier()
	if not ID(original) and C_EncounterJournal and C_EncounterJournal.InitalizeSelectedTier then
		C_EncounterJournal.InitalizeSelectedTier(); original = EJ_GetCurrentTier()
	end
	if not ID(original) then return {} end
	local list, seen = {}, {}
	for tier = EJ_GetNumTiers(), 1, -1 do
		EJ_SelectTier(tier)
		for _, raid in ipairs({ false, true }) do for index = 1, 200 do
			local id, name, _, _, icon = EJ_GetInstanceByIndex(index, raid)
			if not ID(id) then break end
			if not seen[id] and not Secret(name) and type(name) == "string" then
				if EJ_GetInstanceInfo then instanceIcons[id] = Asset(select(4, EJ_GetInstanceInfo(id)), nil) end
				list[#list + 1] = { id = id, name = name, kind = raid and "raid" or "dungeon", icon = instanceIcons[id] or Asset(icon, MAP_ICON) }; seen[id] = true
				list[#list].texCoords = instanceIcons[id] and INSTANCE_COORDS or FULL_COORDS
			end
		end end
	end
	EJ_SelectTier(original)
	catalog = list; return list
end
function Feature:GetBosses(instanceID)
	if InCombatLockdown() or not ID(instanceID) or not EJ_GetEncounterInfoByIndex then return {} end
	if bosses[instanceID] then return bosses[instanceID] end
	local out = {}
	for index = 1, 100 do
		local name, _, id = EJ_GetEncounterInfoByIndex(index, instanceID)
		if not ID(id) then break end
		if not Secret(name) and type(name) == "string" then
			local names = { [name] = true }
			if EJ_GetCreatureInfo then for creature = 1, 30 do
				local creatureID, creatureName = EJ_GetCreatureInfo(creature, id)
				if not ID(creatureID) then break end
				if not Secret(creatureName) and type(creatureName) == "string" then names[creatureName] = true end
			end end
			local icon = EJ_GetCreatureInfo and select(5, EJ_GetCreatureInfo(1, id))
			out[#out + 1] = { id = id, name = name, names = names, icon = Asset(icon, MAP_ICON) }
		end
	end
	bosses[instanceID] = out; return out
end
local function ReadTalentData(configID, includeChoices)
	if not ID(configID) or not C_Traits then return nil end
	local config = C_Traits.GetConfigInfo(configID)
	if not PublicTable(config) or not PublicTable(config.treeIDs) or #config.treeIDs == 0 then return nil end
	if C_Traits.ConfigHasStagedChanges then
		local staged = C_Traits.ConfigHasStagedChanges(configID)
		if Secret(staged) or staged ~= false then return nil end
	end
	local selected, choices, seen, entries = {}, {}, {}, {}
	for _, tree in ipairs(config.treeIDs) do
		if not ID(tree) then return nil end
		local nodes = C_Traits.GetTreeNodes(tree); if not PublicTable(nodes) then return nil end
		for _, nodeID in ipairs(nodes) do
			if not ID(nodeID) then return nil end
			if not seen[nodeID] then
				seen[nodeID] = true
				local node = C_Traits.GetNodeInfo(configID, nodeID)
				if not PublicTable(node) or Secret(node.subTreeActive) or Secret(node.activeRank) then return nil end
				local active = node.activeEntry
				if Secret(active) then return nil end
				if not PublicTable(node.entryIDs) then return nil end
				for _, entryID in ipairs(node.entryIDs) do if not ID(entryID) then return nil end; entries[entryID] = true end
				if node.subTreeActive ~= false and node.isVisible ~= false and active then
					if not PublicTable(active) or not ID(active.entryID) or Secret(active.rank) or type(active.rank) ~= "number" then return nil end
					if active.rank > 0 then selected[active.entryID] = active.rank end
				end
				if includeChoices and node.isVisible ~= false and PublicTable(node.entryIDs) then for _, entryID in ipairs(node.entryIDs) do
					if not ID(entryID) then return nil end
					local entry = C_Traits.GetEntryInfo(configID, entryID)
					if PublicTable(entry) and ID(entry.definitionID) then
						local definition = C_Traits.GetDefinitionInfo(entry.definitionID)
						if PublicTable(definition) and ID(definition.spellID) then
							local name = C_Spell.GetSpellName(definition.spellID)
							if not Secret(name) and type(name) == "string" then choices[#choices + 1] = { entryID = entryID, spellID = definition.spellID, name = name, icon = Asset(C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(definition.spellID), BUILD_ICON) } end
						end
					end
				end end
			end
		end
	end
	table.sort(choices, function(a, b) return a.name < b.name end)
	return { selected = selected, choices = choices, entries = entries }
end
local function SelectedBuildName()
	local specID = Spec()
	if not specID or not C_ClassTalents.GetLastSelectedSavedConfigID then return nil, "unknown" end
	local id = C_ClassTalents.GetLastSelectedSavedConfigID(specID)
	if Secret(id) then return nil, "unknown" end
	if id == nil then return nil, "missing" end
	if not ID(id) then return nil, "unknown" end
	local info = C_Traits.GetConfigInfo(id)
	if not PublicTable(info) or Secret(info.name) or type(info.name) ~= "string" or info.name == "" then return nil, "unknown" end
	return info.name, "known"
end
local function TalentData(configID, includeChoices)
	if not ID(configID) then return nil end
	if not includeChoices and Feature._enabled and talentCache[configID] then
		local staged = C_Traits.ConfigHasStagedChanges and C_Traits.ConfigHasStagedChanges(configID)
		if not Secret(staged) and staged == false then return talentCache[configID] end
		return nil
	end
	local data = ReadTalentData(configID, includeChoices)
	if data and not includeChoices and Feature._enabled then talentCache[configID] = data end
	return data
end
function Feature:GetTalents()
	if InCombatLockdown() then return {} end
	local data = TalentData(C_ClassTalents.GetActiveConfigID(), true)
	return data and data.choices or {}
end
function Feature:GetBuilds()
	if InCombatLockdown() or not Spec() then return {} end
	local out, ids = {}, C_ClassTalents.GetConfigIDsBySpecID(Spec())
	if not PublicTable(ids) then return out end
	for _, id in ipairs(ids) do if ID(id) then
		local info = C_Traits.GetConfigInfo(id)
		if PublicTable(info) and not Secret(info.name) and type(info.name) == "string" then out[#out + 1] = { id = id, name = info.name, icon = BUILD_ICON } end
	end end
	return out
end
function Feature:AddRule(rule)
	if InCombatLockdown() or not PublicTable(rule) or not ID(rule.instanceID) or Secret(rule.scope) or Secret(rule.requirement)
		or not ({ dungeon = true, raid = true, boss = true, instances = true })[rule.scope]
		or Secret(rule.name) or type(rule.name) ~= "string" or #rule.name == 0 or #rule.name > 256
		or Secret(rule.expectedName) or type(rule.expectedName) ~= "string" or #rule.expectedName == 0 or #rule.expectedName > 256 then return false end
	if Secret(rule.policy) or (rule.policy ~= nil and rule.policy ~= "require" and rule.policy ~= "avoid") then return false end
	if rule.scope == "boss" and not ID(rule.bossID) then return false end
	if rule.scope == "instances" and rule.instances == nil then return false end
	if rule.requirement == "talent" then if not ID(rule.entryID) or not ID(rule.spellID) then return false end
	elseif rule.requirement == "build" then if not ID(rule.configID) then return false end
	else return false end
	local available = false
	for _, entry in ipairs(rule.requirement == "talent" and self:GetTalents() or self:GetBuilds()) do
		if (rule.requirement == "talent" and entry.entryID == rule.entryID and entry.spellID == rule.spellID)
			or (rule.requirement == "build" and entry.id == rule.configID) then available = true; break end
	end
	if not available then return false end
	local saved = {}
	saved.policy = rule.policy or "require"
	for _, key in ipairs({ "scope", "instanceID", "bossID", "name", "requirement", "entryID", "spellID", "configID", "expectedName" }) do saved[key] = rule[key] end
	saved.contextIcon, saved.icon = Asset(rule.contextIcon, nil), Asset(rule.icon, nil)
	if rule.instances ~= nil then
		if rule.scope == "boss" or not PublicTable(rule.instances) or #rule.instances < 1 or #rule.instances > 200 then return false end
		local targets, seen = {}, {}
		for _, target in ipairs(rule.instances) do
			if not PublicTable(target) or not ID(target.instanceID) or Secret(target.name) or type(target.name) ~= "string" or #target.name == 0 or #target.name > 256 or seen[target.instanceID] then return false end
			seen[target.instanceID] = true
			local kind = target.kind or rule.scope
			if kind ~= "dungeon" and kind ~= "raid" then return false end
			if rule.scope ~= "instances" and kind ~= rule.scope then return false end
			targets[#targets + 1] = { instanceID = target.instanceID, name = target.name, contextIcon = Asset(target.contextIcon, nil), kind = kind }
		end
		table.sort(targets, function(a, b) return a.instanceID < b.instanceID end)
		if not seen[rule.instanceID] then return false end
		saved.instances = targets
	end
	local rules = self:GetRules()
	for index, old in ipairs(rules) do
		if old.scope == saved.scope and ContextSignature(old) == ContextSignature(saved) and old.bossID == saved.bossID
			and old.requirement == saved.requirement and (old.policy or "require") == saved.policy
			and ((saved.requirement == "build" and (saved.policy ~= "avoid" or old.expectedName == saved.expectedName))
				or (saved.requirement == "talent" and old.entryID == saved.entryID)) then
			dismissed[old] = nil
			saved.enabled = old.enabled; rules[index] = saved; DB().talentReminderRules = rules; self:Check(); return true
		end
	end
	if #rules >= 64 then return false end
	rules[#rules + 1] = saved; DB().talentReminderRules = rules
	self:Check(); return true
end
function Feature:RemoveRule(index)
	if InCombatLockdown() then return end
	local rules = self:GetRules(); if rules[index] then dismissed[rules[index]] = nil end
	table.remove(rules, index); DB().talentReminderRules = rules; self:Check()
end
function Feature:SetRuleEnabled(index, enabled)
	if InCombatLockdown() then return end
	local rule = self:GetRules()[index]; if rule then rule.enabled = enabled == true; dismissed[rule] = nil; self:Check() end
end
function Feature:Context()
	local _, kind, _, _, _, _, _, map = GetInstanceInfo()
	if Secret(kind) or (kind ~= "party" and kind ~= "raid") or not ID(map) then return nil end
	local instance = C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap(map)
	if not ID(instance) then return nil end
	if manualInstance ~= instance then manualBoss, manualInstance = nil, instance end
	local boss = manualBoss
	if not boss then
		local names = {}
		for _, unit in ipairs({ "target", "focus", "boss1" }) do
			local player = UnitIsPlayer(unit)
			local name = UnitName(unit); if not Secret(player) and player == false and not Secret(name) and type(name) == "string" then names[name] = true end
		end
		for _, candidate in ipairs(self:GetBosses(instance)) do for name in pairs(names) do if candidate.names[name] then boss = candidate.id; break end end; if boss then break end end
	end
	return { instanceID = instance, kind = kind == "raid" and "raid" or "dungeon", bossID = boss }
end
function Feature:SetUpcomingBoss(id)
	if InCombatLockdown() then return end
	local context = self:Context(); if not context then return end
	manualBoss, manualInstance = ID(id) and id or nil, context.instanceID; self:Check()
end
function Feature:GetUpcomingBossName()
	for _, boss in ipairs(bosses[manualInstance] or {}) do if boss.id == manualBoss then return boss.name end end
end
local function CreateReminder()
	root = CreateFrame("Frame", nil, UIParent); root:SetFrameStrata("MEDIUM"); root:SetClampedToScreen(true); root:SetMovable(true)
	header = CreateFrame("Button", nil, root); header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); NS.ReminderStyle.Header(header, "TALENTS")
	header:RegisterForDrag("LeftButton")
	header:EnableMouse(not NS.AddonEditMode)
	header:SetScript("OnDragStart", function() if not NS.AddonEditMode and not InCombatLockdown() and not DB().talentReminderLocked then root:StartMoving() end end)
	header:SetScript("OnDragStop", function()
		root:StopMovingOrSizing(); if InCombatLockdown() then return end
		local x, y = root:GetCenter(); local px, py = UIParent:GetCenter()
		if not Secret(x) and not Secret(y) and not Secret(px) and not Secret(py) and x and y and px and py then DB().talentReminderPosition = { x = x - px, y = y - py } end
	end)
	local dismiss = NS.ReminderStyle.CloseButton(header, function() Feature:DismissAll() end); dismiss:SetPoint("RIGHT", 0, 0)
	if header.Label then header.Label:ClearAllPoints(); header.Label:SetPoint("LEFT", 8, 0); header.Label:SetPoint("RIGHT", dismiss, "LEFT", -4, 0); header.Label:SetJustifyH("LEFT") end
	Feature.dismissButton = dismiss
	Feature.header = header
	root:Hide(); Feature.frame = root
end
local function ShowCards(warnings, preview)
	header:Show(); header:SetHeight(NS.ReminderStyle.HEADER_HEIGHT)
	local height = NS.ReminderStyle.HEADER_HEIGHT + NS.ReminderStyle.HEADER_GAP
	for index, warning in ipairs(warnings) do
		local card = cards[index]
		if not card then
			card = CreateFrame("Button", nil, root); cards[index] = card
			card:SetHeight(42)
			card.context = card:CreateTexture(nil, "ARTWORK"); card.context:SetSize(36, 36); card.context:SetPoint("LEFT", card, "LEFT", 0, 0)
			card.talent = card:CreateTexture(nil, "ARTWORK"); card.talent:SetSize(28, 28); card.talent:SetPoint("LEFT", card.context, "RIGHT", 6, 0)
			card.title = NS.ReminderStyle.Text(card); card.title:SetPoint("TOPLEFT", 78, -3); card.title:SetPoint("TOPRIGHT", -6, -3); card.title:SetJustifyH("LEFT"); card.title:SetShadowOffset(1, -1)
			card.detail = NS.ReminderStyle.Text(card); card.detail:SetPoint("TOPLEFT", 78, -23); card.detail:SetPoint("TOPRIGHT", -6, -23); card.detail:SetJustifyH("LEFT"); card.detail:SetTextColor(0.78, 0.78, 0.78, 1); card.detail:SetShadowOffset(1, -1)
			card:SetScript("OnClick", function() Feature:ShowTalentShortcut() end)
		end
		card.warning = warning
		card:ClearAllPoints(); card:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -height); card:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, -height)
		local contextIcon, talentIcon, coords = MAP_ICON, BUILD_ICON, FULL_COORDS
		if warning.rule then contextIcon, talentIcon, coords = Feature:GetRuleIcons(warning.rule, warning.instanceID) end
		card.context:SetTexture(contextIcon); card.context:SetTexCoord(unpack(coords)); card.talent:SetTexture(talentIcon)
		card.title:SetText(warning.message)
		local titleHeight = math.ceil(card.title:GetStringHeight())
		card.detail:ClearAllPoints(); card.detail:SetPoint("TOPLEFT", 78, -titleHeight - 6); card.detail:SetPoint("TOPRIGHT", -6, -titleHeight - 6)
		card.detail:SetText(warning.contextName or "Talent reminder preview")
		local rowHeight = math.max(42, titleHeight + math.ceil(card.detail:GetStringHeight()) + 10)
		card:SetHeight(rowHeight)
		height = height + rowHeight + 4
		card:Show()
	end
	for index = #warnings + 1, #cards do cards[index]:Hide() end
	root:SetHeight(height - 4)
	root:SetAlpha(preview and NS.ReminderStyle.PREVIEW_ALPHA or 1)
	Feature.cards = cards
end
function Feature:Check(force)
	if InCombatLockdown() then if root then root:Hide() end; return nil, "Talent checks resume after combat." end
	if NS.AddonEditMode and NS.AddonEditMode:IsEditing("talentReminders") then
		if root then root:Hide() end
		NS.AddonEditMode:RefreshPreview("talentReminders")
		return {}, "Edit Mode preview active; gameplay talent checks resume after editing."
	end
	if ActiveKey() then
		if root then root:Hide(); root:StopMovingOrSizing() end
		return nil, "Talent reminders stay hidden after the Mythic+ key starts. Reset or leave the instance to check again."
	end
	if not NS.ReminderStyle.AllowsDifficulty() then
		if root then root:Hide(); root:StopMovingOrSizing() end
		self.lastMessages, self.lastWarnings = {}, {}
		return {}, "Reminders are limited to Mythic dungeons. Enable other difficulties in Dungeon Preparation settings."
	end
	if force then self:ResetDismissals(); talentCache = {} end
	local context = self:Context(); local messages, warnings, unmet = {}, {}, 0
	local contextKey = context and (context.instanceID .. ":" .. (context.bossID or 0)) or "none"
	if dismissalContext ~= contextKey then dismissed, previewDismissed, dismissalContext = {}, false, contextKey end
	if (self._enabled or force) and context then
		local bossBuild
		for _, rule in ipairs(self:GetRules()) do if rule.enabled ~= false and rule.scope == "boss" and self:GetRuleContext(rule, context.instanceID)
			and rule.bossID == context.bossID and rule.requirement == "build" and rule.policy ~= "avoid" then bossBuild = true; break end end
		local applicable = {}
		for _, rule in ipairs(self:GetRules()) do if rule.enabled ~= false and self:GetRuleContext(rule, context.instanceID)
			and (rule.scope == context.kind or rule.scope == "instances" or (rule.scope == "boss" and rule.bossID == context.bossID))
			and not (bossBuild and rule.scope ~= "boss" and rule.requirement == "build" and rule.policy ~= "avoid") then applicable[#applicable + 1] = rule end end
		local active, buildName, buildState
		for _, rule in ipairs(applicable) do
			if rule.enabled ~= false and (rule.scope == context.kind or rule.scope == "instances" or (rule.scope == "boss" and rule.bossID == context.bossID)) then
				local message
				if rule.requirement == "talent" then
					if active == nil then active = TalentData(C_ClassTalents.GetActiveConfigID()) or false end
					if not active then message = "Talent data unavailable or changes pending; apply/cancel changes and check again."
					elseif not active.entries[rule.entryID] then message = "Talent is no longer in this tree; edit rule: " .. (rule.expectedName or "unknown talent")
					elseif rule.policy == "avoid" then
						if active.selected[rule.entryID] then message = "Remove talent: " .. (rule.expectedName or "unwanted talent") end
					elseif not active.selected[rule.entryID] then message = "Take " .. (rule.expectedName or "required talent") end
				else
					if not buildState then buildName, buildState = SelectedBuildName() end
					if buildState == "unknown" then message = "Selected build name unavailable; open Talents and check again."
					elseif rule.policy == "avoid" then
						if buildName == rule.expectedName then message = "Avoid build: " .. (rule.expectedName or "unwanted build") end
					elseif buildName ~= rule.expectedName then message = "Use build: " .. (rule.expectedName or "required build") end
				end
				if message then
					unmet = unmet + 1
					if not dismissed[rule] and #messages < 6 then
						local target = self:GetRuleContext(rule, context.instanceID)
						local name = rule.scope == "boss" and rule.name or target.name
						messages[#messages + 1] = name .. ": " .. message
						warnings[#warnings + 1] = { rule = rule, message = message, contextName = name, instanceID = context.instanceID }
					end
				end
			end
		end
	end
	self.lastMessages, self.lastWarnings = messages, warnings
	if not self._enabled then return messages, context and (#messages .. " unmet rule(s). Enable Talent Reminders to show the reminder.") or "Not inside a supported dungeon/raid." end
	local preview = not NS.AddonEditMode and #messages == 0 and unmet == 0 and DB().talentReminderLocked == false and not previewDismissed
	if #messages == 0 and not preview then if root then root:Hide() end; return messages, context and "Talents match applicable rules (or none configured for this context)." or "Not inside a supported dungeon/raid." end
	if not root then CreateReminder() end
	root:SetWidth(math.max(220, math.min(600, tonumber(DB().talentReminderWidth) or 340)))
	root:ClearAllPoints(); local position = DB().talentReminderPosition
	root:SetPoint("CENTER", UIParent, "CENTER", position and position.x or 0, position and position.y or 180)
	ShowCards(preview and { { message = "Talent reminder preview", contextName = "Drag TALENTS to move" } } or warnings, preview); root:Show()
	return messages, preview and "Unlocked preview visible; drag the header to reposition." or (#messages .. " talent reminder(s). Click for your Talents shortcut; open Talents with Blizzard's button/keybind.")
end
local function Queue()
	if not Feature._enabled or queued then return end
	if InCombatLockdown() then if root then root:Hide() end; return end
	-- A start event is latched immediately; API state is read in Check on the
	-- next frame so a synchronous reset event cannot relatch its old API flag.
	if keyStarted then if root then root:Hide() end; return end
	queued = true; C_Timer.After(0, function() queued = nil; if Feature._enabled then Feature:Check() end end)
end
function Feature:Enable()
	if not self._enabled then keyStarted, keyMap = nil, nil end
	self._enabled = true
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "READY_CHECK", "CHALLENGE_MODE_START", "CHALLENGE_MODE_RESET", "ENCOUNTER_END", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_NODE_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "SELECTED_LOADOUT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do driver:RegisterEvent(event) end
	Queue()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; driver:UnregisterAllEvents(); if root then root:Hide(); root:StopMovingOrSizing() end
	talentCache = {}
	keyStarted, keyMap = nil, nil
	self:ResetDismissals()
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:RefreshSpecialization()
	manualBoss, manualInstance = nil, nil
	talentCache = {}
	self:ResetDismissals()
	if root then root:Hide() end
	if DB().enableTalentReminders then self:Enable() else self:Disable() end
	if NS.RefreshTalentReminderSettings then NS.RefreshTalentReminderSettings() end
end
function Feature:RefreshForLayout() if self._enabled then self:Check() elseif root then root:Hide() end end
function Feature:RestorePosition()
	if not root or InCombatLockdown() then return end
	local p = DB().talentReminderPosition
	root:ClearAllPoints(); root:SetPoint("CENTER", UIParent, "CENTER", p and p.x or 0, p and p.y or 180)
end
driver:SetScript("OnEvent", function(_, event)
	if event == "CHALLENGE_MODE_START" then
		keyStarted = true
		local map = select(8, GetInstanceInfo()); keyMap = ID(map) and map or nil
		if root then root:Hide(); root:StopMovingOrSizing() end
		return
	end
	if event == "CHALLENGE_MODE_RESET" then keyStarted, keyMap = nil, nil; Feature:ResetDismissals() end
	if keyStarted and (event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA") then
		local _, kind, _, _, _, _, _, map = GetInstanceInfo()
		if not Secret(kind) and (kind ~= "party" or (keyMap and ID(map) and map ~= keyMap)) then keyStarted, keyMap = nil, nil end
	end
	local loadout = event == "ACTIVE_COMBAT_CONFIG_CHANGED" or event == "SELECTED_LOADOUT_CHANGED"
	if event == "TRAIT_CONFIG_UPDATED" or event == "TRAIT_CONFIG_LIST_UPDATED" or event == "TRAIT_NODE_CHANGED" or loadout then talentCache = {} end
	if event == "TRAIT_CONFIG_UPDATED" or event == "TRAIT_CONFIG_LIST_UPDATED" or loadout then Feature:ResetDismissals() end
	if event == "PLAYER_REGEN_DISABLED" then if root then root:Hide(); root:StopMovingOrSizing() end; return end
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" or event == "ENCOUNTER_END" then manualBoss, manualInstance = nil, nil; Feature:ResetDismissals() end
	Queue()
end)
