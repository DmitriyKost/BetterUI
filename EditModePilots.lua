local _, NS = ...
local editor = NS.AddonEditMode
local function DB() return NS.DB or BetterUIDB or {} end
local function Control(kind, label, key, minimum, maximum, fallback, step)
	return { kind = kind, label = label, min = minimum, max = maximum, step = step,
		get = function() local value = DB()[key]; if value == nil then return fallback end; return value end,
		set = function(value) DB()[key] = value end }
end
local function Register(id, label, feature, enable, keys, controls, point, relative, x, y)
	local entry = { id = id, label = label, keys = keys, controls = controls,
		openAdvanced = function() if NS.OpenSettingsSection then NS.OpenSettingsSection(id) end end,
		enabled = function() return DB()[enable] == true end,
		refresh = function() feature:RefreshSettings() end,
		getFrame = function() return feature.GetHoverFrame and feature:GetHoverFrame() or feature.frame end,
		savePosition = function() feature:SavePosition() end,
		restorePosition = function() feature:RestorePosition() end,
		resetPosition = function() feature:ResetPosition() end,
		setPosition = function(a, b) DB()[point], DB()[relative], DB()[x], DB()[y] = "CENTER", "CENTER", a, b end }
	editor:Register(entry); return entry
end
local performance = NS.Features.Performance
local controls = {
	Control("check", "Class color", "perfUseClassColor", nil, nil, true),
	Control("check", "Vertical layout", "perfVertical", nil, nil, false),
	Control("slider", "Segment spacing", "perfSegmentSpacing", 0, 40, 8),
	Control("slider", "Outer padding", "perfPadding", 0, 24, 2),
	Control("slider", "Refresh interval (seconds)", "perfUpdateInterval", .25, 2, .5),
}
controls[#controls].step = .01
local segments, selectedSegment = performance:GetSegments(), 1
local function Segment() return segments[selectedSegment] end
controls[#controls + 1] = { kind = "order", label = "Segment (next)", get = function() return Segment().name end,
	set = function() selectedSegment = selectedSegment % #segments + 1 end,
	move = function(delta) performance:MoveSegment(Segment().id, delta) end }
controls[#controls + 1] = { kind = "check", label = "Show selected segment", get = function() return DB()[Segment().key] end,
	set = function(value) DB()[Segment().key] = value end }
controls[#controls + 1] = { kind = "slider", label = "Selected segment text size", min = 8, max = 32,
	get = function() return performance:GetFontSize(Segment().id) end,
	set = function(value) performance:SetFontSize(Segment().id, value) end }
local perfKeys = { "perfPoint", "perfRelPoint", "perfX", "perfY", "perfUseClassColor", "perfVertical", "perfSegmentSpacing", "perfPadding", "perfUpdateInterval", "perfFontSizes", "perfSegmentOrder", "perfShowFPS", "perfShowHomeMS", "perfShowWorldMS", "perfShowTime" }
Register("performance", "BetterUI Performance Monitor", performance, "enablePerformanceMonitor", perfKeys, controls, "perfPoint", "perfRelPoint", "perfX", "perfY")
local historyEntry = Register("spellHistory", "BetterUI Spell History", NS.Features.SpellHistory, "enableSpellHistory",
	{ "spellHistoryPoint", "spellHistoryRelativePoint", "spellHistoryX", "spellHistoryY", "spellHistoryIconSize", "spellHistoryQueueSize",
		"spellHistoryRecordWorld", "spellHistoryRecordDungeons", "spellHistoryRecordRaids", "spellHistoryRecordArenas", "spellHistoryRecordBattlegrounds" },
	{ Control("slider", "Icon size", "spellHistoryIconSize", 24, 64, 38), Control("slider", "History length", "spellHistoryQueueSize", 3, 12, 6),
		Control("check", "Record in the open world", "spellHistoryRecordWorld", nil, nil, true),
		Control("check", "Record in dungeons", "spellHistoryRecordDungeons", nil, nil, true),
		Control("check", "Record in raids", "spellHistoryRecordRaids", nil, nil, true),
		Control("check", "Record in arenas", "spellHistoryRecordArenas", nil, nil, true),
		Control("check", "Record in battlegrounds", "spellHistoryRecordBattlegrounds", nil, nil, true) },
	"spellHistoryPoint", "spellHistoryRelativePoint", "spellHistoryX", "spellHistoryY")
historyEntry.clearPreview = function() NS.Features.SpellHistory:Refresh() end
local utility = NS.Features.GeneralUtility
local entry = Register("generalUtility", "BetterUI General Utility", utility, "enableGeneralUtility",
	{ "generalUtilityPosition", "generalUtilityIconSize", "generalUtilitySpacing", "cooldownManagerBloodlustLockout", "cooldownManagerBattleRes" },
	{ Control("slider", "Icon size", "generalUtilityIconSize", 24, 64, 40), Control("slider", "Icon spacing", "generalUtilitySpacing", 0, 16, 4),
		Control("check", "Track Bloodlust", "cooldownManagerBloodlustLockout", nil, nil, true),
		Control("check", "Track combat resurrection", "cooldownManagerBattleRes", nil, nil, true) })
entry.setPosition = function(x, y) DB().generalUtilityPosition = { x = x, y = y } end
entry.clearPreview = function() utility:ClearEditModePreview() end

local sky = Register("skyriding", "BetterUI Skyriding HUD", NS.Features.SkyridingHUD, "enableSkyridingHUD",
	{ "skyridingHUDPosition", "skyridingHUDWidth", "skyridingHUDHeight", "skyridingHUDSecondWind" },
	{ Control("slider", "Vigor width", "skyridingHUDWidth", 120, 400, 200), Control("slider", "Vigor height", "skyridingHUDHeight", 8, 24, 12),
		Control("check", "Show Second Wind", "skyridingHUDSecondWind", nil, nil, true) })
sky.setPosition = function(x, y) DB().skyridingHUDPosition = { x = x, y = y } end
sky.clearPreview = function() NS.Features.SkyridingHUD:ClearEditModePreview() end
local pull = Register("pullCountdown", "BetterUI Pull Countdown", NS.Features.PullCountdown, "enablePullCountdown",
	{ "pullCountdownPosition", "pullCountdownFontSize", "pullCountdownTimeline", "pullCountdownMythicPlus" },
	{ Control("slider", "Countdown text size", "pullCountdownFontSize", 16, 64, 32),
		Control("check", "Show pull in Boss Timeline", "pullCountdownTimeline", nil, nil, true),
		Control("check", "Style Mythic+ preparation (10 to 1)", "pullCountdownMythicPlus", nil, nil, true) })
pull.setPosition = function(x, y) DB().pullCountdownPosition = { point = "CENTER", relativePoint = "CENTER", x = x, y = y } end
pull.clearPreview = function() NS.Features.PullCountdown:ClearEditModePreview() end

local totemFeature = NS.Features.TotemFrame
local upcoming = NS.Features.BossUpcoming
if upcoming then
	local entry = Register("bossUpcoming", "BetterUI Upcoming Boss Abilities", upcoming, "bossAbilitiesSeparateUpcoming",
		{ "bossUpcomingPosition", "bossUpcomingCount", "bossUpcomingWidth", "bossUpcomingHeight", "bossUpcomingFontSize" },
		{ Control("slider", "Upcoming abilities", "bossUpcomingCount", 1, 6, 3),
			Control("slider", "Bar width", "bossUpcomingWidth", 160, 500, 260),
			Control("slider", "Bar height", "bossUpcomingHeight", 14, 36, 20),
			Control("slider", "Text size", "bossUpcomingFontSize", 8, 24, 12) })
	entry.enabled = function() return DB().enableBossAbilities == true and DB().bossAbilitiesSeparateUpcoming == true end
	entry.setPosition = function(x, y) DB().bossUpcomingPosition = { x = x, y = y } end
	entry.openAdvanced = function() if NS.OpenSettingsSection then NS.OpenSettingsSection("bossAbilities") end end
	entry.clearPreview = function() upcoming:ClearEditModePreview() end
end
if totemFeature then
	local totem = Register("totemFrame", "BetterUI Totem Frame", totemFeature, "enableTotemFrame",
		{ "totemFramePoint", "totemFrameRelativePoint", "totemFrameX", "totemFrameY", "totemFrameStyleIcons", "totemFrameFontSize" },
		{ Control("check", "Square icons", "totemFrameStyleIcons", nil, nil, true), Control("slider", "Duration font size", "totemFrameFontSize", 8, 18, 12) },
		"totemFramePoint", "totemFrameRelativePoint", "totemFrameX", "totemFrameY")
	totem.getFrame = function() return totemFeature:GetEditModeFrame() end
	totem.clearPreview = function() totemFeature:ClearEditModePreview() end
end
local whisperFeature = NS.Features.WhisperAlerts
if whisperFeature then
	local whisper = Register("whisperAlerts", "BetterUI Whisper Badge", whisperFeature, "enableWhisperAlerts", { "whisperAlertPosition" }, {})
	whisper.enabled = function() return DB().enableWhisperAlerts == true and DB().whisperAlertVisual == true end
	whisper.setPosition = function(x, y) DB().whisperAlertPosition = { point = "CENTER", relativePoint = "CENTER", x = x, y = y } end
	whisper.clearPreview = function() whisperFeature:ClearEditModePreview() end
end

-- Stable IDs, not display numbers: rearranging/spec-switching groups does not
-- move settings or snapshots to a different group. Registration is UI/event driven.
local custom = NS.Features.CustomUtility
NS.SyncCustomUtilityEditMode = function()
	if not NS.DB or not custom then return end
	for _, key in ipairs(custom:GetGroupKeys()) do
		local key = key
		local id = "customUtility:" .. key
		local groupEntry = editor.entries[id]
		if not groupEntry then
			local controls = {}
			for _, spec in ipairs({ { "size", "Icon size", 24, 64 }, { "spacing", "Icon spacing", 0, 16 }, { "columns", "Columns", 1, 16 } }) do
				local field = spec[1]
				controls[#controls + 1] = { kind = "slider", label = spec[2], min = spec[3], max = spec[4],
					get = function() return custom:GetGroupLayout(key)[field] end,
					set = function(value) custom:SetGroupLayout(key, { [field] = value }, true) end }
			end
			groupEntry = { id = id, keys = {}, controls = controls, specScoped = true,
				openAdvanced = function() if NS.OpenSettingsSection then NS.OpenSettingsSection("customUtility") end end,
				enabled = function() return DB().enableCustomUtility == true and custom._enabled and custom:HasGroup(key) and custom:GetGroupLayout(key).enabled end,
				getFrame = function() return custom:GetEditModeFrame(key) end,
				refresh = function() custom:Apply() end,
				savePosition = function() custom:SaveGroupPosition(key) end,
				setPosition = function(x, y) custom:SetGroupPosition(key, x, y) end,
				restorePosition = function() custom:Apply() end,
				resetPosition = function() custom:ResetPosition(key) end,
				capture = function() return custom:CaptureGroupAppearance(key) end,
				restore = function(values) custom:RestoreGroupAppearance(key, values) end,
				clearPreview = function() custom:ClearEditModePreview() end }
			editor:Register(groupEntry)
		end
		groupEntry.label = "BetterUI Custom Utility - " .. custom:GetGroupName(key)
	end
	editor:RefreshEntries()
end
NS.SyncCustomUtilityEditMode()
