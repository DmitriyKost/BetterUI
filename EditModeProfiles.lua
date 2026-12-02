-- Account-shared appearance keyed by native Edit Mode layout identity. Tracking
-- definitions stay private; selected compatible enables can accompany a layout.
local _, NS = ...
local Profiles = {}
NS.EditModeProfiles = Profiles
local driver = CreateFrame("Frame")
local active, activeSpec, applying, queued, pendingRename
local selectedIndexHint
local layoutCache, hooked = {}, setmetatable({}, { __mode = "k" })
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Text(value) value = Public(value); return type(value) == "string" and #value > 0 and #value <= 256 and value end
local function Number(value) value = Public(value); return type(value) == "number" and value == value and value % 1 == 0 and value >= 0 and value end
local function Store()
	local db = BetterUIDB or NS.DB; if not db then return end
	local value = rawget(db, "editModeAppearanceProfiles")
	if value == nil then value = { version = 1, profiles = {} }; rawset(db, "editModeAppearanceProfiles", value) end
	if type(value) == "table" and value.version == 1 and type(value.profiles) == "table" then return value.profiles end
end
local function Enabled() return NS.DB and NS.DB.editModeAppearanceEnabled ~= false end
local function Spec() return (NS.GetCustomUtilitySpecialization and Number(NS.GetCustomUtilitySpecialization())) or 0 end
local function Class() return UnitClassBase and Text(UnitClassBase("player")) end
local commonFeatures = {
	enablePerformanceMonitor = true, enableSpellHistory = true, enableGeneralUtility = true, enableCustomUtility = true,
	enableSkyridingHUD = true, enablePullCountdown = true, enableDungeonPreparation = true, enableTalentReminders = true,
	enableUnitFrames = true, enablePlayerCastBar = true, enableDamageMeter = true, enableBossAbilities = true,
	enableChatStyle = true, enableWhisperAlerts = true, enablePartyDefensives = true, enablePartyOffensives = true,
	enablePlayerAuraBlacklist = true, enablePlayerAuraTooltip = true, enablePersonalResourceBars = true,
}
local classFeatures = {
	enableRoguePoisonReminder = "ROGUE", enableEncounterPoisonReminder = "ROGUE", enableTricksOfTheTrade = "ROGUE",
	enableBladeFlurryBar = "ROGUE", enableEnvenomBar = "ROGUE", enableAssassinationEnemyCounter = "ROGUE",
	enableChiBar = "MONK", enableStaggerBar = "MONK", monkResourceCastBar = "MONK", enableMaelstromWeaponBar = "SHAMAN",
	enableComboPointBar = true, enableClassResourceBar = true, enableTotemFrame = true,
}
local children = {
	bossAbilitiesSeparateUpcoming = { "enableBossAbilities" },
	whisperAlertVisual = { "enableWhisperAlerts" },
	cooldownManagerPowerInfusion = { "enableCooldownManager" },
	cooldownManagerBloodlustLockout = { "enableGeneralUtility" }, cooldownManagerBattleRes = { "enableGeneralUtility" },
	cooldownManagerOutlawRollTheBones = { "enableCooldownManager", "ROGUE" },
	cooldownManagerOpportunityGlow = { "enableCooldownManager", "ROGUE" }, cooldownManagerAncientArtsGlow = { "enableCooldownManager", "ROGUE" },
	cooldownManagerWindwalkerHitCombo = { "enableCooldownManager", "MONK" }, cooldownManagerWindwalkerHotJS = { "enableCooldownManager", "MONK" },
}
-- The CDM framework itself is class-independent; class-specific additions are not.
commonFeatures.enableCooldownManager = true
local function FeatureSelection(previous)
	local common, classes, class = {}, {}, Class()
	if type(previous) == "table" and type(previous.classes) == "table" then
		for name, flags in pairs(previous.classes) do if type(name) == "string" and type(flags) == "table" then
			local out = {}; for key, value in pairs(flags) do if (classFeatures[key] or children[key]) and value == true then out[key] = true end end
			classes[name] = out
		end end
	end
	for key in pairs(commonFeatures) do if NS.DB[key] == true then common[key] = true end end
	local specific = {}
	for key, owner in pairs(classFeatures) do if (owner == true or owner == class) and NS.DB[key] == true then specific[key] = true end end
	for key, rule in pairs(children) do
		if NS.DB[rule[1]] == true and NS.DB[key] == true then
			if not rule[2] then common[key] = true elseif rule[2] == class then specific[key] = true end
		end
	end
	if class then classes[class] = specific end
	return { common = common, classes = classes }
end
local function EnableSelection(selection)
	if type(selection) ~= "table" then return end
	for key, value in pairs(type(selection.common) == "table" and selection.common or {}) do
		if value == true and (commonFeatures[key] or children[key] and not children[key][2]) then NS.DB[key] = true end
	end
	local class = Class()
	local specific = class and type(selection.classes) == "table" and selection.classes[class]
	for key, value in pairs(type(specific) == "table" and specific or {}) do
		local owner = classFeatures[key]
		if value == true and (owner == true or owner == class or children[key] and children[key][2] == class) then NS.DB[key] = true end
	end
end
local function Owner()
	if not UnitFullName then return end
	local name, realm = UnitFullName("player"); name, realm = Text(name), Text(realm)
	realm = realm or (GetNormalizedRealmName and Text(GetNormalizedRealmName()))
	if name and realm then return realm .. ":" .. name end
end
local function Read()
	if not C_EditMode or not C_EditMode.GetLayouts or not Enum or not Enum.EditModePresetLayoutsMeta then return end
	local info = Public(C_EditMode.GetLayouts())
	local presets = Number(Enum.EditModePresetLayoutsMeta.NumValues)
	if type(info) ~= "table" or not presets or type(Public(info.layouts)) ~= "table" then return end
	local reported = Number(info.activeLayout)
	if selectedIndexHint and reported == selectedIndexHint then selectedIndexHint = nil end
	local index = selectedIndexHint or reported; if not index or index < 1 then return end
	local list, types = {}, Enum.EditModeLayoutType or { Account = 1, Character = 2 }
	for offset, layout in ipairs(info.layouts) do
		if type(Public(layout)) == "table" then
			local name, kind = Text(layout.layoutName), Number(layout.layoutType)
			local prefix = kind == types.Account and "account:" or kind == types.Character and Owner()
			if name and prefix then
				if kind == types.Character then prefix = "character:" .. prefix .. ":" end
				list[offset + presets] = { key = prefix .. name, name = name, kind = kind, index = offset + presets }
			end
		end
	end
	if index <= presets then
		local names = Enum.EditModePresetLayouts or {}
		local label = index == names.Modern and (_G.LAYOUT_STYLE_MODERN or "Modern") or index == names.Classic and (_G.LAYOUT_STYLE_CLASSIC or "Classic") or ("Preset " .. index)
		return { key = "preset:" .. index, name = label, kind = 0, index = index }, list
	end
	return list[index], list
end
local function Backup()
	local character = _G.BetterUICharDB
	if type(character) ~= "table" then return end
	character.editModeAppearanceBackup = character.editModeAppearanceBackup or {}
	local key = tostring(Spec())
	if not character.editModeAppearanceBackup[key] then character.editModeAppearanceBackup[key] = NS.ConfigSharing:CaptureLayout() end
end
local function CanSave()
	local editor = NS.AddonEditMode
	return not (editor and editor.active and not editor.advanced and editor.dirty)
end
function Profiles:SaveCurrent(updateFeatures)
	if applying or not Enabled() or not active or not CanSave() then return false end
	local data = NS.ConfigSharing:CaptureLayout(); local store = Store()
	if not data or not store then return false end
	if not store[active.key] then local count = 0; for _ in pairs(store) do count = count + 1 end; if count >= 512 then return false end end
	local previous = type(store[active.key]) == "table" and store[active.key].features
	local features = (updateFeatures or not store[active.key]) and FeatureSelection(previous) or previous
	store[active.key] = { profile = data, name = active.name, features = features }
	return true
end
function Profiles:GetStatus()
	if not Enabled() then return "Appearance follows this character's existing settings (layout sharing off)." end
	return active and ("Shared appearance: " .. active.name .. (active.kind == 2 and " (character-specific layout)" or " (account-wide)"))
		or "Waiting for Blizzard Edit Mode layout data."
end
function Profiles:HasOriginalAppearance()
	local character = _G.BetterUICharDB
	return character and character.editModeAppearanceBackup and character.editModeAppearanceBackup[tostring(Spec())] ~= nil
end
function Profiles:UseOriginalAppearance()
	if InCombatLockdown() then return false end
	local character = _G.BetterUICharDB
	local backup = character and character.editModeAppearanceBackup and character.editModeAppearanceBackup[tostring(Spec())]
	if not backup then return false end
	local ok = NS.ConfigSharing:Apply(backup)
	if ok and NS.ApplySettings then
		applying = true; local success, failure = pcall(NS.ApplySettings); applying = nil
		if not success then error(failure, 0) end
	end
	return ok
end
function Profiles:Refresh(force)
	if applying or not NS.DB or NS.CharacterSettingsPendingRestart then return end
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	if not Enabled() then active, activeSpec = nil, nil; return end
	local selected, list = Read(); if not selected then return end
	local store = Store(); if not store then return end
	if pendingRename then
		local renamed = list[pendingRename.index]
		if renamed and renamed.name == pendingRename.name and renamed.kind == pendingRename.old.kind then
			local store = Store()
			if store and store[pendingRename.old.key] and not store[renamed.key] then store[renamed.key], store[pendingRename.old.key] = store[pendingRename.old.key], nil end
			if active and active.key == pendingRename.old.key then active = renamed end
			pendingRename = nil
		end
	end
	layoutCache = list
	local spec = Spec()
	if not force and active and active.key == selected.key and activeSpec == spec then return end
	local editor = NS.AddonEditMode
	local editing = editor and editor.active
	local advanced = editing and editor.advanced
	local advancedEntry = advanced and editor.advancedEntry
	if editing then editor:Leave() end
	if active and active.key ~= selected.key and activeSpec == spec then self:SaveCurrent() end
	active, activeSpec = selected, spec
	local saved = store[selected.key]
	if not saved then self:SaveCurrent()
	elseif type(saved) == "table" then
		local plan = NS.ConfigSharing:Plan(saved.profile)
		if plan then
			Backup(); applying = true
			local ok, failure = pcall(function()
				for _, change in ipairs(plan) do NS.DB[change.key] = change.value end
				EnableSelection(saved.features)
				if NS.ApplySettings then NS.ApplySettings() end
				if NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
			end)
			applying = nil
			if not ok then active, activeSpec = nil, nil; error(failure, 0) end
		end
	end
	if editing then
		editor:Enter()
		if advanced and editor.PauseForAdvanced then editor:PauseForAdvanced(advancedEntry) end
	end
end
local function Queue()
	if queued then return end
	queued = true; C_Timer.After(0, function() queued = nil; Profiles:Refresh() end)
end
local function ObserveManager()
	local manager = _G.EditModeManagerFrame
	if manager and manager.RenameLayout and not hooked[manager] then
		hooked[manager] = true
		hooksecurefunc(manager, "RenameLayout", function(_, index, name)
			index, name = Number(index), Text(name)
			if index and name and layoutCache[index] then pendingRename = { index = index, name = name, old = layoutCache[index] }; Queue() end
		end)
		if manager.SelectLayout then hooksecurefunc(manager, "SelectLayout", function(_, index)
			index = Number(index); if index and index > 0 then selectedIndexHint = index; Queue() end
		end) end
		if manager.UpdateLayoutInfo then hooksecurefunc(manager, "UpdateLayoutInfo", function(_, info)
			if type(Public(info)) == "table" then
				local index = Number(info.activeLayout); if index and index > 0 then selectedIndexHint = index; Queue() end
			end
		end) end
	end
end
driver:RegisterEvent("PLAYER_LOGIN"); driver:RegisterEvent("PLAYER_ENTERING_WORLD"); driver:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED"); driver:RegisterEvent("PLAYER_LOGOUT")
driver:SetScript("OnEvent", function(_, event, info)
	if event == "PLAYER_LOGOUT" then Profiles:SaveCurrent(); return end
	if event == "EDIT_MODE_LAYOUTS_UPDATED" and type(Public(info)) == "table" then
		local index = Number(info.activeLayout); if index and index > 0 then selectedIndexHint = index end
	end
	if event == "PLAYER_REGEN_ENABLED" then driver:UnregisterEvent(event) end
	Queue()
end)
EventRegistry:RegisterCallback("EditMode.Enter", function() ObserveManager(); Queue() end, Profiles)
EventRegistry:RegisterCallback("EditMode.SavedLayouts", Queue, Profiles)
EventRegistry:RegisterCallback("BetterUI.BeforeSpecProfileChange", function() Profiles:SaveCurrent() end, Profiles)
EventRegistry:RegisterCallback("BetterUI.SpecProfilesChanged", Queue, Profiles)
EventRegistry:RegisterCallback("BetterUI.SettingsClosed", function() Profiles:SaveCurrent(true) end, Profiles)
NS.OnSettingChanged(function()
	if applying then return end
	if not Enabled() then active, activeSpec = nil, nil; return end
	if not (NS.AddonEditMode and NS.AddonEditMode.active) then Profiles:SaveCurrent(true) end
end)
