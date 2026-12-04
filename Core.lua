local ADDON_NAME, NS = ...

NS.Features = NS.Features or {}
NS.ADDON_NAME = ADDON_NAME
NS.ADDON_PREFIX = "BUI_Utils"
NS.BUTTON_PREFIX = NS.ADDON_PREFIX .. "_TotemButton"
-- Bloodlust lockouts, including pet/drum variants, plus queue Deserter penalties.
NS.DefaultPlayerAuraBlacklist = "57723, 57724, 80354, 95809, 160455, 264689, 390435, 26013, 71041"

NS._listeners = NS._listeners or {}
function NS.OnSettingChanged(fn)
	NS._listeners[#NS._listeners + 1] = fn
end
function NS.FireSettingChanged()
	for i = 1, #NS._listeners do
		pcall(NS._listeners[i])
	end
end

-- Temporary, opt-in diagnostics: registration alone never wraps live callbacks.
NS.PerformanceProbes = {}
NS.PerformanceProbeProviders = {}
function NS.RegisterPerformanceProbe(name, get, set)
	NS.PerformanceProbes[#NS.PerformanceProbes + 1] = { name = name, get = get, set = set }
end
function NS.RegisterPerformanceProbeProvider(provider)
	NS.PerformanceProbeProviders[#NS.PerformanceProbeProviders + 1] = provider
end

local defaults = {
	editModeAppearanceEnabled = true,
	enableTricksOfTheTrade = false,
	tricksWarningDungeons = true,
	tricksWarningRaids = true,
	tricksWarningArenas = false,
	tricksWarningBattlegrounds = false,
	enableMouseoverFrames = false,
	mouseoverFrameRules = {},
	mouseoverFrameGroups = {},
	enableWhisperAlerts = false,
	whisperAlertPlaySound = true,
	whisperAlertVisual = true,
	whisperAlertSoundChoice = 1,
	enableSkyridingHUD = false,
	skyridingHUDLocked = true,
	skyridingHUDSecondWind = true,
	skyridingHUDWidth = 200,
	skyridingHUDHeight = 12,
	enablePartyDefensives = false,
	partyDefensiveDisabledSpells = {},
	partyDefensiveExtraSpells = {},
	partyDefensiveIconSize = 20,
	partyDefensiveMaxIcons = 8,
	partyDefensiveColumns = 12,
	partyDefensiveFillOrder = "row",
	partyDefensivePlacement = "inside",
	partyDefensiveReplaceNative = true,
	partyDefensiveOffsetX = 0,
	partyDefensiveOffsetY = 0,
	enablePartyOffensives = false,
	partyOffensiveDisabledSpells = {},
	partyOffensiveExtraSpells = {},
	partyOffensiveIconSize = 20,
	partyOffensiveMaxIcons = 4,
	partyOffensiveColumns = 1,
	partyOffensiveFillOrder = "column",
	partyOffensivePlacement = "left",
	partyOffensiveAlignment = "right",
	partyOffensiveOffsetX = 0,
	partyOffensiveOffsetY = 0,
	enableStaggerBar = false,
	enableBladeFlurryBar = false,
	enableEnvenomBar = false,
	enableAssassinationEnemyCounter = false,
	envenomBarHeight = 10,
	envenomBarFontSize = 12,
	envenomBarTextAlignment = "RIGHT",
	monkResourceCastBar = false,
	monkResourceCastBarHeight = 10,
	monkResourceCastBarFontSize = 12,
	bladeFlurryBarHeight = 10,
	bladeFlurryBarFontSize = 12,
	bladeFlurryBarTextAlignment = "RIGHT",
	personalResourceEnergyBelowSegments = false,
	personalResourceEnergyGradient = false,
	personalResourceHealthFontSize = 12,
	personalResourcePowerFontSize = 12,
	personalResourceHealthTextAlignment = "RIGHT",
	personalResourcePowerTextAlignment = "RIGHT",
	enableMaelstromWeaponBar = false,
	staggerBarWidth = 200,
	staggerBarHeight = 14,
	staggerBarFontSize = 12,
	enableChiBar = false,
	enableComboPointBar = false,
	enableClassResourceBar = false,
	segmentedResourceBarWidth = 200,
	segmentedResourceBarHeight = 14,
	segmentedResourceBarSpacing = 2,
	enablePersonalResourceBars = false,
	personalResourceHealth = true,
	personalResourcePower = true,
	personalResourceAltPower = true,
	personalResourceHealthShowValue = true,
	personalResourceHealthShowPercent = false,
	personalResourcePowerShowValue = true,
	personalResourcePowerShowPercent = false,
	enableUnitFrames = false,
	barTextureStyle = "default",
	iconArtworkCrop = 8,
	barResourceColors = {},
	hideStanceBar = false,
	unitFramesPartyTextMode = "name",
	enablePlayerAuraBlacklist = false,
	enableChatStyle = false,
	chatFont = "default",
	chatHideScrollBar = false,
	enablePlayerAuraTooltip = false,
	enableSocialFriendClassColors = false,
	socialFriendClassIcons = false,
	playerAuraBlacklistBuffs = true,
	playerAuraBlacklistDebuffs = true,
	playerAuraBlacklist = NS.DefaultPlayerAuraBlacklist,
	playerAuraBuffBlacklist = "",
	unitFramesHidePlayerName = false,
	unitFramesHidePlayerLevel = false,
	unitFramesHideHighLevels = false,
	unitFramesHidePlayerPartyFrame = false,
	unitFramesDimClassColors = false,
	unitFramesDimPowerColors = false,
	unitFramesInterruptTick = true,
	hideTalkingHeadInWorld = false,
	hideTalkingHeadInDungeons = false,
	hideTalkingHeadInRaids = false,
	hideTalkingHeadInDelves = false,
	hideTalkingHeadInPvP = false,
	skipDungeonCinematics = false,
	skipRaidCinematics = false,
	enableStatueKill = false,
	enableRoguePoisonReminder = false,
	roguePoisonUsePvPSuggestions = false,
	roguePoisonReminderLocked = false,
	roguePoisonIconSize = 36,
	roguePoisonSpacing = 6,
	enableDungeonPreparation = false,
	enableTalentReminders = false,
	talentReminderRules = {},
	talentReminderLocked = true,
	talentReminderWidth = 340,
	dungeonPrepOnEntry = true,
	dungeonPrepOnReadyCheck = true,
	dungeonPrepLocked = true,
	dungeonPrepIconSize = 36,
	dungeonPrepSpacing = 6,
	dungeonPrepMinimumMinutes = 34,
	dungeonPrepSlots = {},

	enablePerformanceMonitor = false,
	enableCenterCross = false,
	enablePullCountdown = false,
	pullCountdownTimeline = true,
	pullCountdownMythicPlus = true,
	pullCountdownFontSize = 32,
	pullCountdownLocked = true,
	enablePlayerCastBar = false,
	editModeHighlightOpacity = 100,
	playerCastBarWidth = 240,
	playerCastBarHeight = 18,
	playerCastBarFontSize = 12,
	enableBossAbilities = false,
	bossAbilitiesBarColor = { r = 0.70, g = 0.18, b = 0.16 },
	bossAbilitiesSeparateUpcoming = false,
	bossUpcomingCount = 3,
	bossUpcomingWidth = 260,
	bossUpcomingHeight = 20,
	bossUpcomingFontSize = 12,
	enableDamageMeter = false,
	enableTotemFrame = false,
	totemFrameUnlocked = false,
	totemFrameStyleIcons = true,
	totemFrameFontSize = 12,
	enableCooldownManager = false,
	cooldownManagerShowTenths = true,
	cooldownManagerReduceGlowAnimation = true,
	cooldownManagerStyleTrackedBars = true,
	cooldownManagerTrackedBarFontSize = 10,
	cooldownManagerTrackedBarColorOverrides = {},
	cooldownManagerWindwalkerHotJS = true,
	cooldownManagerWindwalkerHitCombo = true,
	cooldownManagerOutlawRollTheBones = false,
	squareCooldownIcons = false,
	squareCooldownIconBorders = false,
	squareAuraIcons = false,
	cooldownManagerCenterEssentialRows = false,
	cooldownManagerCenterUtilityRows = false,
	cooldownManagerCenterBuffRows = false,
	cooldownManagerOpportunityGlow = false,
	cooldownManagerAncientArtsGlow = false,
	cooldownManagerRTBTripleSound = false,
	cooldownManagerRTBJackpotSound = false,
	cooldownManagerRTBSoundVolume = 100,
	cooldownManagerPowerInfusion = true,
	cooldownManagerBloodlustLockout = true,
	cooldownManagerBattleRes = true,
	enableGeneralUtility = false,
	enableCustomUtility = false,
	enableTrackedBuffs = false,
	remindersAllDifficulties = false,
	customUtilityLocked = false,
	customUtilityShowTooltips = false,
	customUtilityModernPotionIcons = true,
	customUtilityReadyGlowSeconds = 3,
	customUtilityLeftEnabled = true,
	customUtilityRightEnabled = true,
	customUtilityLeftSize = 40,
	customUtilityRightSize = 40,
	customUtilityLeftSpacing = 4,
	customUtilityRightSpacing = 4,
	customUtilityLeftColumns = 2,
	customUtilityRightColumns = 2,
	customUtilityGroups = { left = { entries = {} }, right = { entries = {} } },
	customUtilityGroupOrder = { "left", "right" },
	generalUtilityLocked = true,
	generalUtilityIconSize = 40,
	generalUtilitySpacing = 4,
	enableSpellHistory = false,
	spellHistoryLocked = false,
	spellHistoryIconSize = 38,
	spellHistoryQueueSize = 6,
	spellHistoryRecordWorld = false,
	spellHistoryRecordDungeons = true,
	spellHistoryRecordRaids = true,
	spellHistoryRecordArenas = true,
	spellHistoryRecordBattlegrounds = true,

	perfShowFPS = true,
	perfShowHomeMS = true,
	perfShowWorldMS = false,
	perfShowTime = false,
	perfSegmentOrder = { "fps", "home", "world", "time" },
	perfFontSizes = {},
	perfSegmentSpacing = 8,
	perfPadding = 2,

	perfLocked = false,
	perfFontSize = 12,
	perfUseClassColor = true,
	perfVertical = false,
	perfUpdateInterval = 0.5,

	enableMerchantAssistant = false,
	merchantSellJunk = false,
	merchantAutoRepair = false,
	merchantUseGuildRepair = true,
	enableMythicPlusTweaks = false,
	enableMythicPlusTimer = false,
	mythicPlusElapsedTimer = false,
	enableObjectiveTracker = false,
	mythicPlusShowRunStats = true,
	mythicPlusHighlightOwnedKeystone = true,

	hideActionBarBorders = "",
	hideActionBarMacroText = "",
	clickThroughActionBars = "",

	enableCharSecondaryStatRatings = false,
	enableCharacterEquipmentAudit = false,
	equipmentAuditShowItemLevels = true,
	equipmentAuditShowAverageItemLevel = true,
	equipmentAuditShowBagItemLevels = true,
	equipmentAuditShowEnchants = true,
	equipmentAuditShowSockets = true,
	equipmentAuditShowCharacterFrame = true,
	equipmentAuditShowInspectFrame = true,
}
local function InitializeSegmentedResourceAppearance(db)
	-- Unify appearance once, using the current class's saved layout first.
	-- Explicit shared settings and every existing feature toggle stay intact.
	local class = UnitClassBase and UnitClassBase("player")
	local preferred = class == "MONK" and "chiBar"
		or ((class == "ROGUE" or class == "DRUID") and "comboPointBar" or "classResourceBar")
	for _, suffix in ipairs({ "Width", "Height", "Spacing" }) do
		local key = "segmentedResourceBar" .. suffix
		if db[key] == nil then
			for _, prefix in ipairs({ preferred, "classResourceBar", "chiBar", "comboPointBar" }) do
				local value = db[prefix .. suffix]
				if type(value) == "number" then db[key] = value; break end
			end
		end
	end
end

local CHARACTER_ENABLE_KEYS = {
	enableTricksOfTheTrade = true,
	enableStaggerBar = true, enableChiBar = true, enableComboPointBar = true,
	enableBladeFlurryBar = true,
	enableEnvenomBar = true,
	enableAssassinationEnemyCounter = true,
	monkResourceCastBar = true,
	enableMaelstromWeaponBar = true,
	enableClassResourceBar = true, enablePersonalResourceBars = true,
	enableCooldownManager = true, enableGeneralUtility = true, enableSpellHistory = true,
	enableRoguePoisonReminder = true, enableStatueKill = true,
	enableTotemFrame = true,
	enableCustomUtility = true,
	enableTrackedBuffs = true,
	enableDungeonPreparation = true,
	enableTalentReminders = true,
}
local CHARACTER_PREFIXES = {
	"tricksWarning",
	"staggerBar", "chiBar", "comboPointBar", "classResourceBar", "segmentedResourceBar",
	"personalResource", "cooldownManager", "generalUtility", "spellHistory", "roguePoison", "totemFrame",
	"dungeonPrep",
	"bladeFlurryBar",
	"envenomBar",
	"assassinationEnemyCounter",
	"monkResourceCastBar",
	"customUtility",
	"trackedBuffs",
	"talentReminder",
}
local characterKeyCache = {}

local function IsCharacterSetting(key)
	if type(key) ~= "string" then return false end
	if CHARACTER_ENABLE_KEYS[key] then return true end
	local cached = characterKeyCache[key]
	if cached ~= nil then return cached end
	for _, prefix in ipairs(CHARACTER_PREFIXES) do
		if key:sub(1, #prefix) == prefix then characterKeyCache[key] = true; return true end
	end
	characterKeyCache[key] = false
	return false
end

local function CopySetting(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, item in pairs(value) do copy[key] = CopySetting(item) end
	return copy
end

-- These feature families use independent spec profiles; other class tools
-- remain character-wide.
local preparationKeys = { dungeonPrepPosition = true }
local utilityKeys = {}
local talentKeys = { talentReminderPosition = true }
for key in pairs(defaults) do
	if key == "enableDungeonPreparation" or key:sub(1, 11) == "dungeonPrep" then preparationKeys[key] = true end
	if key == "enableCustomUtility" or key:sub(1, 13) == "customUtility" then utilityKeys[key] = true end
	if key == "enableTalentReminders" or key:sub(1, 14) == "talentReminder" then talentKeys[key] = true end
end

local function CurrentSpecialization()
	if not GetSpecialization or not GetSpecializationInfo then return nil end
	local index = GetSpecialization()
	if (issecretvalue and issecretvalue(index)) or type(index) ~= "number" then return nil end
	local id, name = GetSpecializationInfo(index)
	if (issecretvalue and issecretvalue(id)) or type(id) ~= "number" or id <= 0 then return nil end
	if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" then name = nil end
	return id, name
end

local function InitializeCharacterSettings(account)
	-- A running client can cache its old TOC across reloads. Do not move
	-- settings until the manifest registering the character variable is active.
	if C_AddOns and C_AddOns.GetAddOnMetadata
		and C_AddOns.GetAddOnMetadata(ADDON_NAME, "X-BetterUI-Character-Settings") ~= "1" then
		NS.CharacterSettingsPendingRestart = true
		return
	end
	-- Move only class-dependent keys out of the raw account table. The frozen
	-- seed preserves pre-migration choices for each character's first login.
	local seed = rawget(account, "characterDefaults")
	if type(seed) ~= "table" then
		seed = {}
		for key, value in pairs(account) do
			if IsCharacterSetting(key) then seed[key] = CopySetting(value) end
		end
		rawset(account, "characterDefaults", seed)
	end
	if type(_G.BetterUICharDB) ~= "table" then _G.BetterUICharDB = CopySetting(seed) end
	for key in pairs(account) do
		if IsCharacterSetting(key) then rawset(account, key, nil) end
	end
	local character = _G.BetterUICharDB
	local function SpecProfiles(storageKey, keys)
		local profile, specID, specName
		local prepared = {}
		local function Activate()
			local id, name = CurrentSpecialization()
			local storage = character[storageKey]
			-- Keep the last saved profile during transient login/spec API gaps.
			if not id and type(storage) == "table" then id = storage.lastSpecID end
			local selected = character
			if type(id) == "number" and id > 0 then
				if type(storage) ~= "table" then
					local legacy = {}
					for key in pairs(keys) do
						local value = character[key]
						if value == nil then value = defaults[key] end
						legacy[key] = CopySetting(value)
					end
					storage = { defaults = legacy, profiles = {} }
					character[storageKey] = storage
					for key in pairs(keys) do character[key] = nil end
				end
				storage.profiles = storage.profiles or {}
				selected = storage.profiles[id]
				if not selected then selected = CopySetting(storage.defaults or {}); storage.profiles[id] = selected end
				storage.lastSpecID = id
			end
			if not prepared[selected] then
				for key in pairs(keys) do
					if selected[key] == nil then selected[key] = CopySetting(defaults[key]) end
				end
				prepared[selected] = true
			end
			local changed = profile ~= selected
			profile, specID, specName = selected, id, name
			return changed
		end
		Activate()
		return Activate, function() return profile end, function() return specID, specName end
	end
	local preparation, utility, talents
	NS.RefreshDungeonPreparationProfile, preparation, NS.GetDungeonPreparationSpecialization = SpecProfiles("preparationSpecializations", preparationKeys)
	NS.RefreshCustomUtilityProfile, utility, NS.GetCustomUtilitySpecialization = SpecProfiles("utilitySpecializations", utilityKeys)
	NS.RefreshTalentReminderProfile, talents = SpecProfiles("talentReminderSpecializations", talentKeys)
	-- Existing modules keep one DB interface; saved account data contains only
	-- raw account keys, and WoW persists the character table separately.
	setmetatable(account, {
		__index = function(_, key)
			if talentKeys[key] then return talents()[key] end
			if preparationKeys[key] then return preparation()[key] end
			if utilityKeys[key] then return utility()[key] end
			if IsCharacterSetting(key) then return character[key] end
		end,
		__newindex = function(self, key, value)
			if talentKeys[key] then talents()[key] = value
			elseif preparationKeys[key] then preparation()[key] = value
			elseif utilityKeys[key] then utility()[key] = value
			elseif IsCharacterSetting(key) then character[key] = value
			else rawset(self, key, value) end
		end,
	})
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
local preparationRefreshQueued
f:SetScript("OnEvent", function(_, event, addon)
	if event ~= "ADDON_LOADED" then
		if not NS.DB or not NS.RefreshDungeonPreparationProfile then return end
		if event == "PLAYER_SPECIALIZATION_CHANGED" and not (issecretvalue and issecretvalue(addon)) and addon ~= "player" then return end
		if preparationRefreshQueued then return end
		preparationRefreshQueued = true
		C_Timer.After(0, function()
			preparationRefreshQueued = false
			local current = CurrentSpecialization()
			local previous = NS.GetCustomUtilitySpecialization and NS.GetCustomUtilitySpecialization()
			if current and current ~= previous and EventRegistry and EventRegistry.TriggerEvent then
				EventRegistry:TriggerEvent("BetterUI.BeforeSpecProfileChange")
			end
			if NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
			local preparationChanged = NS.RefreshDungeonPreparationProfile()
			local utilityChanged = NS.RefreshCustomUtilityProfile and NS.RefreshCustomUtilityProfile()
			local talentsChanged = NS.RefreshTalentReminderProfile and NS.RefreshTalentReminderProfile()
			if talentsChanged then
				local feature = NS.Features.TalentReminders
				if feature and feature.RefreshSpecialization then feature:RefreshSpecialization() end
			end
			if preparationChanged then
				local feature = NS.Features.DungeonPreparation
				if feature and feature.RefreshSpecialization then feature:RefreshSpecialization() end
				if NS.RefreshDungeonPreparationSettings then NS.RefreshDungeonPreparationSettings(true) end
			end
			if utilityChanged then
				local feature = NS.Features.CustomUtility
				if feature and feature.RefreshSpecialization then feature:RefreshSpecialization() end
			end
			if (utilityChanged or preparationChanged or talentsChanged) and EventRegistry and EventRegistry.TriggerEvent then
				EventRegistry:TriggerEvent("BetterUI.SpecProfilesChanged")
			end
			if (preparationChanged or utilityChanged) and NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
			if (preparationChanged or utilityChanged) and NS.RefreshConfigSharingWindow then NS.RefreshConfigSharingWindow() end
		end)
		return
	end
	if addon ~= ADDON_NAME then
		return
	end

	_G.BetterUIDB = _G.BetterUIDB or {}
	-- Removed Mana Tea presentation: clear legacy account, character and
	-- migration seeds before routing/default initialization can revive it.
	local function RemoveRetiredTea(settings)
		if type(settings) ~= "table" then return end
		for _, key in ipairs({ "enableManaTeaBar", "manaTeaBarWidth", "manaTeaBarHeight", "manaTeaBarFontSize", "manaTeaBarOffsetY" }) do
			rawset(settings, key, nil)
		end
	end
	RemoveRetiredTea(_G.BetterUIDB)
	RemoveRetiredTea(_G.BetterUIDB.characterDefaults)
	RemoveRetiredTea(_G.BetterUICharDB)
	for _, settings in ipairs({ _G.BetterUIDB, _G.BetterUIDB.characterDefaults or {}, _G.BetterUICharDB or {} }) do
		for _, key in ipairs({ "pullCountdownStartSound", "roguePoisonProfiles", "enableAceProcSound", "aceProcSoundVolume", "assassinationEnemyCounterDetails", "assassinationEnemyCounterLocked",
			"enableHealthBar", "assassinationEnemyCounterPosition", "assassinationEnemyCounterWorldTest",
			"enableAssassinationWeaponReminder", "assassinationWeaponReminderLocked", "assassinationWeaponReminderPosition" }) do rawset(settings, key, nil) end
	end
	-- Discard settings from the retired local Shadow Techniques bar trial.
	for _, settings in ipairs({ _G.BetterUIDB, _G.BetterUIDB.characterDefaults or {}, _G.BetterUICharDB or {} }) do
		if type(settings) == "table" then
			rawset(settings, "enableShadowTechniquesBar", nil)
			rawset(settings, "shadowTechniquesBarFontSize", nil)
			local colors = rawget(settings, "barResourceColors")
			if type(colors) == "table" then
				colors.ROGUE_SHADOW_TECHNIQUES, colors.ROGUE_SHADOW_TECHNIQUES_OVERFLOW = nil, nil
			end
		end
	end
	InitializeCharacterSettings(_G.BetterUIDB)
	_G.BetterUIDB.playerCastBarDisableGlowAnimations = nil
	-- Retired standalone CDM tracker; leave native aura tracking untouched.
	_G.BetterUIDB.cooldownManagerShamanEarthShield = nil
	if _G.BetterUICharDB then _G.BetterUICharDB.cooldownManagerShamanEarthShield = nil end
	InitializeSegmentedResourceAppearance(_G.BetterUIDB)

	for k, v in pairs(defaults) do
		if _G.BetterUIDB[k] == nil then
			_G.BetterUIDB[k] = CopySetting(v)
		end
	end

	NS.DB = _G.BetterUIDB

	C_Timer.After(0, function()
		if NS.CharacterSettingsPendingRestart then
			NS.Print("Restart WoW to enable per-character settings. Settings remain account-wide until then.")
		end
		if NS.ApplySettings then
			NS.ApplySettings()
		end
	end)
end)

local function Prefix()
	return "|cffffaa00" .. (ADDON_NAME or "BetterUI") .. ":|r "
end

function NS.Print(msg)
	if msg == nil then
		return
	end
	print(Prefix() .. tostring(msg))
end

function NS.ApplySettings()
	local db = _G.BetterUIDB or NS.DB or {}

	local function ApplyFeature(name, enabled)
		local feat = NS.Features[name]
		if not feat then
			return
		end
		if enabled then
			pcall(function()
				feat:Enable()
			end)
		else
			pcall(function()
				feat:Disable()
			end)
		end
	end

	ApplyFeature("StaggerBar", db.enableStaggerBar)
	ApplyFeature("CenterCross", db.enableCenterCross)
	ApplyFeature("BladeFlurryBar", db.enableBladeFlurryBar)
	ApplyFeature("EnvenomBar", db.enableEnvenomBar)
	ApplyFeature("AssassinationEnemyCounter", db.enableAssassinationEnemyCounter)
	ApplyFeature("EncounterPoisonReminder", db.enableEncounterPoisonReminder)
	ApplyFeature("TricksOfTheTrade", db.enableTricksOfTheTrade)
	ApplyFeature("MaelstromWeaponBar", db.enableMaelstromWeaponBar)
	ApplyFeature("ChiBar", db.enableChiBar)
	ApplyFeature("ComboPointBar", db.enableComboPointBar)
	ApplyFeature("ClassResourceBar", db.enableClassResourceBar)
	ApplyFeature("PersonalResourceBars", db.enablePersonalResourceBars)
	ApplyFeature("EnergyResourceLayout", db.enablePersonalResourceBars and db.personalResourceEnergyBelowSegments)
	ApplyFeature("StanceBarHider", db.hideStanceBar)
	ApplyFeature("UnitFrames", db.enableUnitFrames)
	ApplyFeature("PartyDefensives", db.enablePartyDefensives)
	ApplyFeature("PartyOffensives", db.enablePartyOffensives)
	ApplyFeature("PlayerAuraBlacklist", db.enablePlayerAuraBlacklist)
	ApplyFeature("ChatStyle", db.enableChatStyle)
	ApplyFeature("ChargeCountText", db.enableCooldownManager or db.squareCooldownIcons)
	ApplyFeature("WhisperAlerts", db.enableWhisperAlerts)
	ApplyFeature("SkyridingHUD", db.enableSkyridingHUD)
	ApplyFeature("MouseoverFrames", db.enableMouseoverFrames)
	ApplyFeature("PlayerAuraTooltip", db.enablePlayerAuraTooltip)
	ApplyFeature("DungeonPreparation", db.enableDungeonPreparation)
	ApplyFeature("TalentReminders", db.enableTalentReminders)
	ApplyFeature("SocialFriends", db.enableSocialFriendClassColors or db.socialFriendClassIcons)
	ApplyFeature("StatueKill", db.enableStatueKill)
	ApplyFeature("RoguePoisonReminder", db.enableRoguePoisonReminder)
	ApplyFeature("Performance", db.enablePerformanceMonitor)
	ApplyFeature("PullCountdown", db.enablePullCountdown)
	ApplyFeature("SpellHistory", db.enableSpellHistory)
	ApplyFeature("PlayerCastBar", db.enablePlayerCastBar or (NS.IsMonkResourceCastBarEnabled and NS.IsMonkResourceCastBarEnabled()))
	ApplyFeature("BossAbilities", db.enableBossAbilities)
	ApplyFeature("BossUpcoming", db.enableBossAbilities and db.bossAbilitiesSeparateUpcoming)
	ApplyFeature("DamageMeter", db.enableDamageMeter)
	ApplyFeature("TotemFrame", db.enableTotemFrame)
	ApplyFeature("SquareCooldownIcons", db.squareCooldownIcons)
	ApplyFeature("SquareAuraIcons", db.squareAuraIcons)
	ApplyFeature("CooldownRowAlignment", db.enableCooldownManager and
		(db.cooldownManagerCenterEssentialRows or db.cooldownManagerCenterUtilityRows or db.cooldownManagerCenterBuffRows))
	ApplyFeature("CooldownManager", db.enableCooldownManager)
	ApplyFeature("GeneralUtility", db.enableGeneralUtility)
	ApplyFeature("CustomUtility", db.enableCustomUtility)
	ApplyFeature("TrackedBuffs", db.enableTrackedBuffs)
	ApplyFeature("ActionBarBorders", true)
	ApplyFeature("ActionBarMacroText", true)
	ApplyFeature("ActionBarClickThrough", true)
	ApplyFeature("CharSecondaryStatRatings", db.enableCharSecondaryStatRatings)
	ApplyFeature("CharacterEquipmentAudit", db.enableCharacterEquipmentAudit)
	ApplyFeature("MerchantAssistant", true)
	ApplyFeature("MythicPlusTweaks", db.enableMythicPlusTweaks)
	ApplyFeature("MythicPlusTimer", db.enableMythicPlusTimer)
	ApplyFeature("ObjectiveTracker", db.enableObjectiveTracker)
	ApplyFeature("TalkingHead", db.hideTalkingHeadInWorld or db.hideTalkingHeadInDungeons
		or db.hideTalkingHeadInRaids or db.hideTalkingHeadInDelves or db.hideTalkingHeadInPvP)
	ApplyFeature("Cinematics", db.skipDungeonCinematics or db.skipRaidCinematics)
end
