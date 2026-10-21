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

local defaults = {
	enableStaggerBar = true,
	staggerBarWidth = 200,
	staggerBarHeight = 14,
	staggerBarFontSize = 12,
	enableChiBar = true,
	chiBarWidth = 200,
	chiBarHeight = 14,
	chiBarSpacing = 2,
	enableComboPointBar = true,
	comboPointBarWidth = 200,
	comboPointBarHeight = 14,
	comboPointBarSpacing = 2,
	enableHealthBar = true,
	enableUnitFrames = true,
	enablePlayerAuraBlacklist = true,
	enableSocialFriendClassColors = true,
	playerAuraBlacklistBuffs = true,
	playerAuraBlacklistDebuffs = true,
	playerAuraBlacklist = NS.DefaultPlayerAuraBlacklist,
	playerAuraBuffBlacklist = "",
	unitFramesHidePlayerName = false,
	unitFramesHidePlayerLevel = false,
	unitFramesHideHighLevels = false,
	unitFramesHidePlayerPartyFrame = false,
	hideTalkingHeadInWorld = false,
	hideTalkingHeadInDungeons = false,
	hideTalkingHeadInRaids = false,
	hideTalkingHeadInDelves = false,
	hideTalkingHeadInPvP = false,
	skipDungeonCinematics = false,
	skipRaidCinematics = false,
	enableStatueKill = true,
	enableRoguePoisonReminder = true,
	roguePoisonUsePvPSuggestions = false,
	roguePoisonReminderLocked = false,

	enablePerformanceMonitor = false,
	enablePlayerCastBar = true,
	playerCastBarWidth = 240,
	playerCastBarHeight = 18,
	enableBossAbilities = true,
	bossAbilitiesBarColor = { r = 0.70, g = 0.18, b = 0.16 },
	enableDamageMeter = true,
	enableTotemFrame = true,
	totemFrameUnlocked = false,
	enableCooldownManager = true,
	cooldownManagerShowTenths = true,
	cooldownManagerReduceGlowAnimation = true,
	cooldownManagerStyleTrackedBars = true,
	cooldownManagerTrackedBarFontSize = 10,
	cooldownManagerTrackedBarColorOverrides = {},
	cooldownManagerWindwalkerHotJS = true,
	cooldownManagerWindwalkerHitCombo = true,
	cooldownManagerPowerInfusion = true,
	cooldownManagerBloodlustLockout = true,
	cooldownManagerBattleRes = true,
	enableGeneralUtility = true,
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

	perfLocked = false,
	perfFontSize = 12,
	perfUseClassColor = true,
	perfVertical = false,
	perfUpdateInterval = 0.5,

	enableMerchantAssistant = false,
	merchantSellJunk = false,
	merchantAutoRepair = false,
	merchantUseGuildRepair = true,
	enableMythicPlusTweaks = true,
	enableMythicPlusTimer = true,
	enableObjectiveTracker = true,
	mythicPlusShowRunStats = true,
	mythicPlusHighlightOwnedKeystone = true,

	hideActionBarBorders = "",
	hideActionBarMacroText = "",
	clickThroughActionBars = "",

	enableCharSecondaryStatRatings = true,
	enableCharacterEquipmentAudit = true,
	equipmentAuditShowItemLevels = true,
	equipmentAuditShowAverageItemLevel = true,
	equipmentAuditShowBagItemLevels = true,
	equipmentAuditShowEnchants = true,
	equipmentAuditShowSockets = true,
	equipmentAuditShowCharacterFrame = true,
	equipmentAuditShowInspectFrame = true,
}
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, addon)
	if addon ~= ADDON_NAME then
		return
	end

	_G.BetterUIDB = _G.BetterUIDB or {}
	_G.BetterUIDB.playerCastBarDisableGlowAnimations = nil

	for k, v in pairs(defaults) do
		if _G.BetterUIDB[k] == nil then
			_G.BetterUIDB[k] = v
		end
	end

	NS.DB = _G.BetterUIDB

	C_Timer.After(0, function()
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
	ApplyFeature("ChiBar", db.enableChiBar)
	ApplyFeature("ComboPointBar", db.enableComboPointBar)
	ApplyFeature("HealthBar", db.enableHealthBar)
	ApplyFeature("UnitFrames", db.enableUnitFrames)
	ApplyFeature("PlayerAuraBlacklist", db.enablePlayerAuraBlacklist)
	ApplyFeature("SocialFriends", db.enableSocialFriendClassColors)
	ApplyFeature("StatueKill", db.enableStatueKill)
	ApplyFeature("RoguePoisonReminder", db.enableRoguePoisonReminder)
	ApplyFeature("Performance", db.enablePerformanceMonitor)
	ApplyFeature("SpellHistory", db.enableSpellHistory)
	ApplyFeature("PlayerCastBar", db.enablePlayerCastBar)
	ApplyFeature("BossAbilities", db.enableBossAbilities)
	ApplyFeature("DamageMeter", db.enableDamageMeter)
	ApplyFeature("TotemFrame", db.enableTotemFrame)
	ApplyFeature("CooldownManager", db.enableCooldownManager)
	ApplyFeature("GeneralUtility", db.enableGeneralUtility)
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
