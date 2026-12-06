local ADDON_NAME, NS = ...

local FEATURE_NAME = "CooldownManager"
local DECIMAL_THRESHOLD = 10
local STEADY_PROC_GLOW_ATLAS = "UI-HUD-RotationHelper-ProcAltGlow"
local STEADY_PROC_GLOW_PADDING = 2
local WINDWALKER_SPEC_ID = 269

-- Heart of the Jade Serpent
local HOTJS_BASE_SPELL_ID = 443294
local HOTJS_REGULAR_AURA_ID = 443421
local HOTJS_UNITY_AURA_ID = 443616
local HOTJS_ZENITH_AURA_ID = 1238904

-- Hit Combo
local HIT_COMBO_TALENT_ID = 196740
local HIT_COMBO_AURA_ID = 196741
local HIT_COMBO_DEFAULT_SIZE = 40
local HIT_COMBO_GAP = 4

-- Power Infusion
local POWER_INFUSION_AURA_ID = 10060
local POWER_INFUSION_DEFAULT_SIZE = 40
local POWER_INFUSION_GAP = 4

-- Bloodlust lockout variants
local BLOODLUST_READY_SPELL_ID = 2825
local BLOODLUST_BUFF_AURA_IDS = {
	[2825] = true, -- Bloodlust
	[32182] = true, -- Heroism
	[80353] = true, -- Time Warp
	[90355] = true, -- Ancient Hysteria
	[160452] = true, -- Netherwinds
	[178207] = true, -- Drums of Fury
	[230935] = true, -- Drums of the Mountain
	[256740] = true, -- Drums of the Maelstrom
	[264667] = true, -- Primal Rage
	[309658] = true, -- Drums of Deathly Ferocity
	[381301] = true, -- Feral Hide Drums
	[390386] = true, -- Fury of the Aspects
	[444257] = true, -- Thunderous Drums
	[466904] = true, -- Harrier's Cry
}
local BLOODLUST_LOCKOUT_AURA_IDS = {
	57723, -- Exhaustion
	57724, -- Sated
	80354, -- Temporal Displacement
	264689, -- Fatigued (Primal Rage)
	390435, -- Exhaustion (Fury of the Aspects)
}
local BLOODLUST_DEFAULT_SIZE = 40
local BLOODLUST_BUFF_DURATION = 40
local TRACKER_COOLDOWN_INSET = 2
local CDM_SWIPE_TEXTURE = "Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"
local FLAT_FILL_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local TRACKED_BAR_DEFAULT_COLOR = { 0.32, 0.32, 0.32, 1 }
local TRACKED_BAR_BACKGROUND_COLOR = { 0.12, 0.12, 0.12, 0.9 }
local TRACKED_BAR_BORDER_SIZE = 2
local TRACKED_BAR_DEFAULT_FONT_SIZE = 10

-- Shared group battle resurrection charges are exposed through Rebirth.
local BATTLE_RES_SPELL_ID = 20484
local BATTLE_RES_DEFAULT_SIZE = 40
local BATTLE_RES_RAID_DIFFICULTIES = {
	[14] = true, -- Normal
	[15] = true, -- Heroic
	[16] = true, -- Mythic
	[17] = true, -- Looking For Raid
	[33] = true, -- Timewalking raid
	[233] = true, -- Flexible Mythic
	[250] = true, -- World lair boss
}

local AURA_CONTAINER_ADDON = "Blizzard_AuraContainer"

local PRIMARY_FONT_NAME = "BetterUIHotJSPrimaryCountdownFont"
local UNITY_FONT_NAME = "BetterUIHotJSUnityCountdownFont"
local SECONDARY_FONT_NAME = "BetterUIHotJSSecondaryCountdownFont"

local PRIMARY_Y_OFFSET = 7
local ZENITH_Y_OFFSET = -7

local EDIT_MODE_REFRESH_INTERVAL = 0.10
local EDIT_MODE_REFRESH_DURATION = 2.0

local SCAN_RETRY_DELAYS = {
	0,
	0.2,
	1.0,
}
local IMMEDIATE_SCAN_DELAYS = { 0 }

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature
local GeneralUtility = NS.Features.GeneralUtility or {}
NS.Features.GeneralUtility = GeneralUtility

local eventFrame = CreateFrame("Frame")
local editModeRefreshDriver = CreateFrame("Frame")
editModeRefreshDriver:Hide()

-- CDM item frames are pooled and may be rebound to another cooldown when
-- the user reorders tracked buffs. Keep a single movable HotJS overlay instead
-- of attaching permanent AuraContainers to pooled item identities.
local hotjsOverlay
local hitComboTracker
local rollTheBonesTracker
local opportunityOverlay
local OPPORTUNITY_AURAS = { [195627] = true, [473192] = true }
local opportunityCooldownIDs = {}
local opportunityHookedItems = setmetatable({}, { __mode = "k" })
local ancientArtsOverlay
local ANCIENT_ARTS_AURAS = { [1269163] = true, [1268939] = true }
local ancientArtsCooldownIDs = {}
local ancientArtsHookedItems = setmetatable({}, { __mode = "k" })
-- Current self-buff IDs, verified against SpellName and SpellEffect (apply
-- aura, self target). These aren't linked auras of the cast entry in every
-- CDM catalogue, so tracker creation must not depend on that relationship.
local ROLL_THE_BONES_AURAS = {
	[1214933] = true, -- One of a Kind
	[1214934] = true, -- Double Trouble
	[1214935] = true, -- Triple Threat
	[1214937] = true, -- Jackpot
}
local powerInfusionTracker
local bloodlustTracker
local battleResTracker
local generalUtilityLayout
local hitComboApplicationFormatter
local originalCountdownThresholds = setmetatable({}, { __mode = "k" })
local originalGlowStates = setmetatable({}, { __mode = "k" })
local steadyProcGlows = setmetatable({}, { __mode = "k" })
local procTextureVisibility = setmetatable({}, { __mode = "k" })
local originalTrackedBarStates = setmetatable({}, { __mode = "k" })
local trackedBarRegions = setmetatable({}, { __mode = "k" })
local trackedBarSpellIDsByCooldownID = {}

local function GetDB()
	return _G.BetterUIDB or NS.DB or {}
end

local function IsSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function DecimalTimersEnabled()
	return GetDB().cooldownManagerShowTenths and true or false
end

local function ReducedGlowEnabled()
	return GetDB().cooldownManagerReduceGlowAnimation == true
		or (NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected()) or false
end

local function TrackedBarStylingEnabled()
	return GetDB().cooldownManagerStyleTrackedBars and true or false
end

local function GetTrackedBarFontSize()
	local size = tonumber(GetDB().cooldownManagerTrackedBarFontSize) or TRACKED_BAR_DEFAULT_FONT_SIZE
	return math.max(8, math.min(18, math.floor(size + 0.5)))
end

local function GetTrackedBarSpellID(item)
	if item and item.GetBaseSpellID then
		local spellID = item:GetBaseSpellID()
		if not IsSecret(spellID) and spellID ~= nil then
			return tonumber(spellID)
		end
	end
	if item and item.GetCooldownInfo then
		local info = item:GetCooldownInfo()
		if IsSecret(info) then
			return nil
		end
		local spellID = info and info.spellID
		if not IsSecret(spellID) then
			return tonumber(spellID)
		end
	end
	return nil
end

local function ResolveTrackedBarSpellID(item)
	local spellID = GetTrackedBarSpellID(item)
	local cooldownID = item and item.cooldownID
	if IsSecret(cooldownID) then
		cooldownID = nil
	end
	if spellID then
		if cooldownID ~= nil then
			trackedBarSpellIDsByCooldownID[cooldownID] = spellID
		end
		return spellID
	end
	if cooldownID ~= nil then
		return trackedBarSpellIDsByCooldownID[cooldownID]
	end
	return nil
end

local function GetClassTrackedBarColor()
	local class = UnitClassBase("player")
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then
		return color.r, color.g, color.b
	end
	return TRACKED_BAR_DEFAULT_COLOR[1], TRACKED_BAR_DEFAULT_COLOR[2], TRACKED_BAR_DEFAULT_COLOR[3]
end

local function GetTrackedBarOverride(spellID)
	local overrides = GetDB().cooldownManagerTrackedBarColorOverrides
	local override = type(overrides) == "table" and overrides[tostring(spellID)]
	if type(override) ~= "table" then
		return nil
	end
	if override.mode == "class" then
		return "class"
	end
	if override.mode ~= "custom" then
		return nil
	end
	local red, green, blue = tonumber(override.r), tonumber(override.g), tonumber(override.b)
	if not red or not green or not blue then
		return nil
	end
	return "custom", math.max(0, math.min(1, red)), math.max(0, math.min(1, green)), math.max(0, math.min(1, blue))
end

local function GetTrackedBarColor(spellID)
	local mode, red, green, blue
	if spellID then
		mode, red, green, blue = GetTrackedBarOverride(spellID)
	end
	if mode == "custom" then
		return red, green, blue, mode
	end
	if mode == "class" then
		red, green, blue = GetClassTrackedBarColor()
		return red, green, blue, mode
	end
	return TRACKED_BAR_DEFAULT_COLOR[1], TRACKED_BAR_DEFAULT_COLOR[2], TRACKED_BAR_DEFAULT_COLOR[3], "default"
end

local function IsWindwalker()
	if not GetSpecialization or not GetSpecializationInfo then
		return false
	end

	local specializationIndex = GetSpecialization()

	if not specializationIndex then
		return false
	end

	local specializationID = GetSpecializationInfo(specializationIndex)

	return specializationID == WINDWALKER_SPEC_ID
end

local function WindwalkerTweaksEnabled()
	return GetDB().cooldownManagerWindwalkerHotJS and IsWindwalker() or false
end

local function IsSpellKnown(spellID)
	if not C_SpellBook or not C_SpellBook.IsSpellKnown then
		return false
	end

	local known = C_SpellBook.IsSpellKnown(spellID)

	if IsSecret(known) then
		return false
	end

	return known == true
end

local function HitComboTrackerEnabled()
	return GetDB().cooldownManagerWindwalkerHitCombo and IsWindwalker() and IsSpellKnown(HIT_COMBO_TALENT_ID) or false
end

local function PowerInfusionTrackerEnabled()
	return GetDB().cooldownManagerPowerInfusion and true or false
end

local function RollTheBonesTrackerEnabled()
	if not GetDB().cooldownManagerOutlawRollTheBones or UnitClassBase("player") ~= "ROGUE" then return false end
	local index = GetSpecialization()
	if IsSecret(index) or not index then return false end
	local id = GetSpecializationInfo(index)
	-- The old cast ID can still supply artwork without being a learned
	-- spellbook entry. It must not gate the current outcome-aura tracker.
	return not IsSecret(id) and id == 260
end

local function OpportunityGlowEnabled()
	if not GetDB().cooldownManagerOpportunityGlow or UnitClassBase("player") ~= "ROGUE" then return false end
	local index = GetSpecialization()
	if IsSecret(index) or not index then return false end
	local spec = GetSpecializationInfo(index)
	return not IsSecret(spec) and spec == 260
end

local function AncientArtsGlowEnabled()
	if not GetDB().cooldownManagerAncientArtsGlow or UnitClassBase("player") ~= "ROGUE" then return false end
	local index = GetSpecialization()
	if IsSecret(index) or not index then return false end
	local spec = GetSpecializationInfo(index)
	return not IsSecret(spec) and spec == 261
end

local function BloodlustTrackerEnabled()
	return GetDB().cooldownManagerBloodlustLockout and true or false
end

local function BattleResTrackerEnabled()
	return GetDB().cooldownManagerBattleRes and true or false
end

local function GetBattleResContext()
	local _, _, difficultyID = GetInstanceInfo()

	if BATTLE_RES_RAID_DIFFICULTIES[difficultyID] then
		return true, IsEncounterInProgress()
	end

	if difficultyID == 8 and C_ChallengeMode and C_ChallengeMode.GetActiveChallengeMapID then
		local challengeMapID = C_ChallengeMode.GetActiveChallengeMapID()

		if not IsSecret(challengeMapID) and challengeMapID ~= nil then
			return true, true
		end
	end

	return false, false
end

local function ArmEditModeRefresh()
	Feature._editModeRefreshUntil = GetTime() + EDIT_MODE_REFRESH_DURATION
	Feature._editModeRefreshElapsed = 0
	editModeRefreshDriver:Show()
end

local function ApplyCountdownThreshold(cooldown)
	if not cooldown or not cooldown.SetCountdownMillisecondsThreshold then
		return
	end

	if originalCountdownThresholds[cooldown] == nil and cooldown.GetCountdownMillisecondsThreshold then
		originalCountdownThresholds[cooldown] = cooldown:GetCountdownMillisecondsThreshold()
	end

	cooldown:SetCountdownMillisecondsThreshold(DECIMAL_THRESHOLD)
end

local function RestoreCountdownThresholds()
	for cooldown, threshold in pairs(originalCountdownThresholds) do
		if cooldown.SetCountdownMillisecondsThreshold then
			cooldown:SetCountdownMillisecondsThreshold(threshold)
		end
	end

	wipe(originalCountdownThresholds)
end

local function SuppressProcTexture(texture)
	local state = procTextureVisibility[texture]
	if not state or not state.active then
		local shown = texture:IsShown()
		if IsSecret(shown) then return false end
		if not state then
			state = {}
			procTextureVisibility[texture] = state
			local function Visibility(shown)
				if not state.active or state.setting then return end
				if not IsSecret(shown) then state.shown = shown and true or false end
				state.setting = true
				texture:Hide()
				state.setting = false
			end
			hooksecurefunc(texture, "Show", function() Visibility(true) end)
			hooksecurefunc(texture, "Hide", function() Visibility(false) end)
			hooksecurefunc(texture, "SetShown", function(_, shown) Visibility(shown) end)
		end
		state.shown = shown
	end
	state.active, state.setting = true, true
	texture:Hide()
	state.setting = false
	return true
end

local function RestoreProcTexture(texture)
	local state = texture and procTextureVisibility[texture]
	if not state or not state.active then return end
	state.active = false
	texture:SetShown(state.shown)
end

local function ApplyReducedGlow(item)
	if IsSecret(item) or not item or (item.IsForbidden and item:IsForbidden()) then return end
	local glow = item and item.SpellActivationAlert

	if not glow or not glow.ProcStartFlipbook or not glow.ProcLoopFlipbook then
		return
	end

	local state = originalGlowStates[glow]

	if not state then
		local frameLevel = glow:GetFrameLevel()
		if IsSecret(frameLevel) then return end
		local startShown, loopShown = glow.ProcStartFlipbook:IsShown(), glow.ProcLoopFlipbook:IsShown()
		if IsSecret(startShown) or IsSecret(loopShown) then return end
		state = {
			frameLevel = frameLevel,
			startTexture = glow.ProcStartFlipbook,
			loopTexture = glow.ProcLoopFlipbook,
		}

		originalGlowStates[glow] = state
	end

	-- Proc state should remain visible while the GCD/cooldown swipe is active.
	if item.Cooldown then
		local level = item.Cooldown:GetFrameLevel()
		if not IsSecret(level) then glow:SetFrameLevel(level + 1) end
	end

	-- Tinting animation frames black still draws a black animated silhouette.
	-- Explicitly suppress visibility instead; alpha animation cannot show a
	-- hidden texture, and guarded hooks cover later native Show/SetShown calls.
	SuppressProcTexture(state.startTexture)
	SuppressProcTexture(state.loopTexture)
	local steady = steadyProcGlows[glow]
	local square = NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected()
	if not steady then
		steady = square and NS.CooldownIconStyle:CreateGlow(glow, item)
		if not steady then
			steady = glow:CreateTexture(nil, "OVERLAY")
			steady:SetAtlas(STEADY_PROC_GLOW_ATLAS)
			steady:SetBlendMode("ADD")
			square = false
		end
		steadyProcGlows[glow] = steady
	end
	if not square then
		steady:ClearAllPoints()
		steady:SetPoint("TOPLEFT", item, "TOPLEFT", -STEADY_PROC_GLOW_PADDING, STEADY_PROC_GLOW_PADDING)
		steady:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", STEADY_PROC_GLOW_PADDING, -STEADY_PROC_GLOW_PADDING)
	else
		NS.CooldownIconStyle:LayoutGlow(steady, item)
	end
	-- Inherits native alert visibility, including hide/release and proc loss.
	steady:Show()
end

local function IsProcGlowViewerItem(item)
	if IsSecret(item) or not item or (item.IsForbidden and item:IsForbidden()) then return false end
	local parent = item:GetParent()
	if IsSecret(parent) then return false end
	return (_G.EssentialCooldownViewer and parent == _G.EssentialCooldownViewer)
		or (_G.UtilityCooldownViewer and parent == _G.UtilityCooldownViewer)
end

local function DebugProcGlow()
	local function Value(value)
		if IsSecret(value) then return "secret" end
		if type(value) == "number" or type(value) == "boolean" then return tostring(value) end
		return "unavailable"
	end
	local function Describe(object)
		if IsSecret(object) or not object then return "absent" end
		if object.IsForbidden and object:IsForbidden() then return "forbidden" end
		local function Get(method) if object[method] then return Value(object[method](object)) end; return "n/a" end
		return "level=" .. Get("GetFrameLevel") .. " alpha=" .. Get("GetAlpha")
			.. " effective=" .. Get("GetEffectiveAlpha") .. " shown=" .. Get("IsShown")
	end
	local found = 0
	for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer" }) do
		local viewer = _G[name]
		local pool = viewer and viewer.itemFramePool
		if pool and pool.EnumerateActive then
			for item in pool:EnumerateActive() do
				if not IsSecret(item) and not (item.IsForbidden and item:IsForbidden()) then
					local id = item.GetBaseSpellID and item:GetBaseSpellID()
					local glow = item.SpellActivationAlert
					if IsSecret(glow) then glow = nil end
					local shown
					if glow and not (glow.IsForbidden and glow:IsForbidden()) and glow.IsShown then shown = glow:IsShown() end
					if IsSecret(shown) or shown == true or (not IsSecret(id) and id == 119582) then
						found = found + 1
						NS.Print(name .. " spell=" .. Value(id) .. ": item " .. Describe(item))
						NS.Print("Cooldown " .. Describe(item.Cooldown) .. "; charge flash " .. Describe(item.CooldownFlash))
						NS.Print("Alert " .. Describe(glow) .. "; replacement " .. Describe(glow and steadyProcGlows[glow]))
					end
				end
			end
		end
	end
	if found == 0 then NS.Print("No accessible proc-alert items or public Purifying Brew identity found.") end
end

local function InstallProcGlowHook()
	local manager = _G.ActionButtonSpellAlertManager
	if not manager or type(manager.ShowAlert) ~= "function" then return false end
	if Feature._procGlowHookOwner == manager then return true end
	hooksecurefunc(manager, "ShowAlert", function(_, item)
		if Feature._enabled and ReducedGlowEnabled() and IsProcGlowViewerItem(item) then
			ApplyReducedGlow(item)
		end
	end)
	Feature._procGlowHookOwner = manager
	return true, true
end

local function RestoreReducedGlows()
	for glow, state in pairs(originalGlowStates) do
		glow:SetFrameLevel(state.frameLevel)

		if steadyProcGlows[glow] then
			steadyProcGlows[glow]:Hide()
		end
		RestoreProcTexture(state.startTexture)
		RestoreProcTexture(state.loopTexture)
	end

	wipe(originalGlowStates)
end

local function ScanReducedGlowViewer(viewer)
	local pool = viewer and viewer.itemFramePool

	if not pool or not pool.EnumerateActive then
		return
	end

	for item in pool:EnumerateActive() do
		ApplyReducedGlow(item)
	end
end

local function RefreshReducedGlows()
	if not Feature._enabled or not ReducedGlowEnabled() then
		return
	end

	ScanReducedGlowViewer(_G.EssentialCooldownViewer)
	ScanReducedGlowViewer(_G.UtilityCooldownViewer)
end

local function QueueGlowRefresh()
	if Feature._glowRefreshQueued then
		return
	end

	Feature._glowRefreshQueued = true

	C_Timer.After(0, function()
		Feature._glowRefreshQueued = false
		RefreshReducedGlows()
	end)
end

local function EnsureTrackedBarRegions(item, bar)
	local regions = trackedBarRegions[item]
	if regions then
		return regions
	end

	local background = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
	background:SetAllPoints(bar)
	background:SetColorTexture(unpack(TRACKED_BAR_BACKGROUND_COLOR))

	local edges = {}
	for i = 1, 4 do
		local edge = bar:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(0, 0, 0, 1)
		edges[i] = edge
	end

	local top = edges[1]
	top:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	top:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
	top:SetHeight(TRACKED_BAR_BORDER_SIZE)

	local bottom = edges[2]
	bottom:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
	bottom:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	bottom:SetHeight(TRACKED_BAR_BORDER_SIZE)

	local left = edges[3]
	left:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	left:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
	left:SetWidth(TRACKED_BAR_BORDER_SIZE)

	local right = edges[4]
	right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
	right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	right:SetWidth(TRACKED_BAR_BORDER_SIZE)

	regions = {
		background = background,
		edges = edges,
	}
	trackedBarRegions[item] = regions
	return regions
end

local function GetTrackedBarFonts(item)
	return {
		item.Bar and item.Bar.Name,
		item.Bar and item.Bar.Duration,
		item.Icon and item.Icon.Applications,
	}
end

local function GetCastBarFontFile()
	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	return fontObject and fontObject:GetFont()
end

local function ApplyTrackedBarStyle(item)
	local bar = item and item.Bar
	local fill = bar and bar:GetStatusBarTexture()
	if not bar or not fill then
		return
	end
	local spellID = ResolveTrackedBarSpellID(item)

	local state = originalTrackedBarStates[item]
	if not state then
		state = {
			fillAtlas = fill:GetAtlas(),
			fillTexture = fill:GetTexture(),
			fillTexCoords = { fill:GetTexCoord() },
			fillColor = { bar:GetStatusBarColor() },
			fillTexelSnappingBias = fill.GetTexelSnappingBias and fill:GetTexelSnappingBias(),
			barBGAlpha = bar.BarBG and bar.BarBG:GetAlpha(),
			pipAlpha = bar.Pip and bar.Pip:GetAlpha(),
			pipAtlas = bar.Pip and bar.Pip:GetAtlas(),
			pipTexture = bar.Pip and bar.Pip:GetTexture(),
			pipTexCoords = bar.Pip and { bar.Pip:GetTexCoord() },
			pipColor = bar.Pip and { bar.Pip:GetVertexColor() },
			pipWidth = bar.Pip and bar.Pip:GetWidth(),
			pipHeight = bar.Pip and bar.Pip:GetHeight(),
			pipTexelSnappingBias = bar.Pip and bar.Pip.GetTexelSnappingBias and bar.Pip:GetTexelSnappingBias(),
			fonts = {},
		}
		for _, fontString in ipairs(GetTrackedBarFonts(item)) do
			local fontFile, fontSize, fontFlags = fontString:GetFont()
			local shadowX, shadowY = fontString:GetShadowOffset()
			state.fonts[fontString] = {
				fontFile = fontFile,
				fontSize = fontSize,
				fontFlags = fontFlags,
				shadowX = shadowX,
				shadowY = shadowY,
			}
		end
		originalTrackedBarStates[item] = state
	end

	local regions = EnsureTrackedBarRegions(item, bar)
	fill:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(FLAT_FILL_TEXTURE) or FLAT_FILL_TEXTURE)
	fill:SetTexCoord(0, 1, 0, 1)
	if fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(false)
	end
	if fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(0)
	end
	local red, green, blue = GetTrackedBarColor(spellID)
	fill:SetVertexColor(red, green, blue, 1)
	if bar.BarBG then
		bar.BarBG:SetAlpha(0)
	end
	if bar.Pip then
		bar.Pip:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(FLAT_FILL_TEXTURE) or FLAT_FILL_TEXTURE)
		bar.Pip:SetTexCoord(0, 1, 0, 1)
		bar.Pip:SetSize(4, 19)
		bar.Pip:SetGradient("HORIZONTAL", CreateColor(red, green, blue, 1), CreateColor(red, green, blue, 0))
		bar.Pip:SetAlpha(1)
		if bar.Pip.SetSnapToPixelGrid then
			bar.Pip:SetSnapToPixelGrid(false)
		end
		if bar.Pip.SetTexelSnappingBias then
			bar.Pip:SetTexelSnappingBias(0)
		end
	end
	local configuredFontSize = GetTrackedBarFontSize()
	local castBarFontFile = GetCastBarFontFile()
	for index, fontString in ipairs(GetTrackedBarFonts(item)) do
		if castBarFontFile then
			local configuredSize = index == 3 and math.max(8, configuredFontSize - 2) or configuredFontSize
			fontString:SetFont(castBarFontFile, configuredSize, "THICKOUTLINE")
			fontString:SetShadowOffset(0, 0)
		end
	end
	regions.background:Show()
	for i = 1, #regions.edges do
		regions.edges[i]:Show()
	end
end

local function RestoreTrackedBarStyles()
	for item, state in pairs(originalTrackedBarStates) do
		local bar = item.Bar
		local fill = bar and bar:GetStatusBarTexture()
		if fill then
			if state.fillAtlas then
				fill:SetAtlas(state.fillAtlas)
			elseif state.fillTexture then
				fill:SetTexture(state.fillTexture)
			end
			if state.fillTexCoords then
				fill:SetTexCoord(unpack(state.fillTexCoords))
			end
			if state.fillTexelSnappingBias ~= nil and fill.SetTexelSnappingBias then
				fill:SetTexelSnappingBias(state.fillTexelSnappingBias)
			end
			if state.fillColor then
				fill:SetVertexColor(unpack(state.fillColor))
			end
		end
		if bar and bar.BarBG and state.barBGAlpha ~= nil then
			bar.BarBG:SetAlpha(state.barBGAlpha)
		end
		if bar and bar.Pip then
			if state.pipAtlas then
				bar.Pip:SetAtlas(state.pipAtlas)
			elseif state.pipTexture then
				bar.Pip:SetTexture(state.pipTexture)
			end
			if state.pipTexCoords then
				bar.Pip:SetTexCoord(unpack(state.pipTexCoords))
			end
			if state.pipWidth and state.pipHeight then
				bar.Pip:SetSize(state.pipWidth, state.pipHeight)
			end
			if state.pipColor then
				bar.Pip:SetVertexColor(unpack(state.pipColor))
			end
			if state.pipAlpha ~= nil then
				bar.Pip:SetAlpha(state.pipAlpha)
			end
			if state.pipTexelSnappingBias ~= nil and bar.Pip.SetTexelSnappingBias then
				bar.Pip:SetTexelSnappingBias(state.pipTexelSnappingBias)
			end
		end
		for fontString, fontState in pairs(state.fonts or {}) do
			if fontState.fontFile and fontState.fontSize then
				fontString:SetFont(fontState.fontFile, fontState.fontSize, fontState.fontFlags or "")
				fontString:SetShadowOffset(fontState.shadowX or 0, fontState.shadowY or 0)
			end
		end
		local regions = trackedBarRegions[item]
		if regions then
			regions.background:Hide()
			for i = 1, #regions.edges do
				regions.edges[i]:Hide()
			end
		end
	end
	wipe(originalTrackedBarStates)
end

local function ScanTrackedBarViewer(viewer)
	local pool = viewer and viewer.itemFramePool
	if not pool or not pool.EnumerateActive then
		return
	end
	local trackedBuffs = {}
	for item in pool:EnumerateActive() do
		local spellID = ResolveTrackedBarSpellID(item)
		if spellID then
			local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
			if not IsSecret(name) then
				trackedBuffs[spellID] = name or tostring(spellID)
			end
		end
		ApplyTrackedBarStyle(item)
	end
	Feature._trackedBarBuffs = trackedBuffs
	EventRegistry:TriggerEvent("BetterUI.TrackedBarListChanged")
end

local function IsHeartOfJadeSerpentItem(item)
	if not item then
		return false
	end

	if item.GetBaseSpellID then
		local baseSpellID = item:GetBaseSpellID()

		if IsSecret(baseSpellID) then
			return nil
		end

		if baseSpellID ~= nil then
			return baseSpellID == HOTJS_BASE_SPELL_ID
		end
	end

	if item.GetCooldownInfo then
		local info = item:GetCooldownInfo()

		if IsSecret(info) then
			return nil
		end

		local spellID = info and info.spellID

		if IsSecret(spellID) then
			return nil
		end

		return spellID == HOTJS_BASE_SPELL_ID
	end

	return false
end

local function CopyFontMetrics(targetFont, sourceFontString)
	if not targetFont or not sourceFontString then
		return
	end

	local fontFile, fontHeight, flags = sourceFontString:GetFont()

	if fontFile and fontHeight then
		targetFont:SetFont(fontFile, fontHeight, flags or "")
		return
	end

	local fontObject = sourceFontString:GetFontObject()

	if fontObject then
		targetFont:CopyFontObject(fontObject)
	end
end

local function EnsureCountdownFonts(item)
	local nativeCountdownText = item
		and item.Cooldown
		and item.Cooldown.GetCountdownFontString
		and item.Cooldown:GetCountdownFontString()
	local fontSource = nativeCountdownText or _G.GameFontHighlightOutline or _G.GameFontHighlight

	local primaryFont = _G[PRIMARY_FONT_NAME]

	if not primaryFont then
		primaryFont = CreateFont(PRIMARY_FONT_NAME)
	end

	CopyFontMetrics(primaryFont, fontSource)
	primaryFont:SetTextColor(1, 1, 1, 1)

	local unityFont = _G[UNITY_FONT_NAME]

	if not unityFont then
		unityFont = CreateFont(UNITY_FONT_NAME)
	end

	CopyFontMetrics(unityFont, fontSource)

	local monkColor = RAID_CLASS_COLORS and RAID_CLASS_COLORS.MONK

	if monkColor then
		unityFont:SetTextColor(monkColor.r, monkColor.g, monkColor.b, 1)
	else
		unityFont:SetTextColor(0, 1, 0.596, 1)
	end

	local secondaryFont = _G[SECONDARY_FONT_NAME]

	if not secondaryFont then
		secondaryFont = CreateFont(SECONDARY_FONT_NAME)
	end

	-- Zenith uses exactly the same native CDM font metrics as primary.
	CopyFontMetrics(secondaryFont, fontSource)
	secondaryFont:SetTextColor(1, 1, 1, 1)
end

local function IsAuraContainerLoaded()
	if not C_AddOns or not C_AddOns.IsAddOnLoaded then
		return false
	end

	local _, loaded = C_AddOns.IsAddOnLoaded(AURA_CONTAINER_ADDON)

	return loaded == true
end

local function LoadAuraContainer()
	if IsAuraContainerLoaded() then
		return true
	end

	if not C_AddOns or not C_AddOns.LoadAddOn then
		return false
	end

	local callOK, loaded = pcall(C_AddOns.LoadAddOn, AURA_CONTAINER_ADDON)

	return callOK and loaded == true
end

local function GetSpellTexture(spellID)
	if C_Spell and C_Spell.GetSpellTexture then
		local texture = C_Spell.GetSpellTexture(spellID)

		if not IsSecret(texture) then
			return texture
		end
	end

	return 134400
end

local function AddCooldownManagerIconArt(parent, icon, showOverlay)
	local mask = parent:CreateMaskTexture()
	mask:SetAtlas("UI-HUD-CoolDownManager-Mask")
	mask:SetAllPoints(parent)
	icon:AddMaskTexture(mask)

	local overlay
	if showOverlay then
		overlay = parent:CreateTexture(nil, "OVERLAY")
		overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
		overlay:SetPoint("TOPLEFT", parent, "TOPLEFT", -8, 7)
		overlay:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 8, -7)
	end
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(parent, icon, mask, overlay, 2, true) end
end

local function ConfigureTrackerFont(fontString)
	if not fontString then
		return
	end

	fontString:SetFontObject(_G.NumberFontNormal)

	local fontFile, fontSize = fontString:GetFont()

	if fontFile and fontSize then
		fontString:SetFont(fontFile, math.min(fontSize, 14), "OUTLINE")
	end
end

local function ConfigureTrackerCooldown(cooldown, parent, inset)
	inset = inset == nil and TRACKER_COOLDOWN_INSET or inset
	cooldown:ClearAllPoints()
	cooldown:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
	cooldown:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
	cooldown:SetHideCountdownNumbers(false)

	if DecimalTimersEnabled() and cooldown.SetCountdownMillisecondsThreshold then
		cooldown:SetCountdownMillisecondsThreshold(DECIMAL_THRESHOLD)
	end

	if cooldown.SetDrawEdge then
		cooldown:SetDrawEdge(false)
	end

	if cooldown.SetDrawBling then
		cooldown:SetDrawBling(false)
	end

	ConfigureTrackerFont(cooldown.GetCountdownFontString and cooldown:GetCountdownFontString())
end

-- UtilityCooldownViewer's 30-unit icon template, applied only to our own
-- Bloodlust/battle-res icons and placement previews. Buff trackers keep their
-- separate typography and artwork.
local function AddUtilityIconArt(parent, icon)
	AddCooldownManagerIconArt(parent, icon, false)
	local overlay = parent:CreateTexture(nil, "OVERLAY")
	return overlay
end

local function StyleUtilityIcon(state, size)
	if state.utilityOverlay then
		state.utilityOverlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
		state.utilityOverlay:ClearAllPoints()
		state.utilityOverlay:SetPoint("TOPLEFT", state.host, "TOPLEFT", -size / 5, size / 6)
		state.utilityOverlay:SetPoint("BOTTOMRIGHT", state.host, "BOTTOMRIGHT", size / 5, -size / 6)
		if NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() then state.utilityOverlay:Hide() end
	end
	if state.cooldown then
		state.cooldown:ClearAllPoints()
		state.cooldown:SetAllPoints(state.host)
		state.cooldown:SetSwipeTexture(CDM_SWIPE_TEXTURE)
		if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(state.cooldown, state.host) end
		-- Use the widget's font selector, as UtilityCooldownViewer does. Do
		-- not stretch its internal FontString: cooldown text sizes itself.
		state.cooldown:SetCountdownFont("GameFontHighlightOutline")
	end
	if state.count then
		state.count:SetFontObject(_G.GameFontHighlightOutline)
		state.count:SetTextColor(0, 1, 1, 1)
	end
end

local function GetUtilityIconSize()
	return math.max(24, math.min(64, math.floor((tonumber(GetDB().generalUtilityIconSize) or 40) + 0.5)))
end

local function GetUtilitySpacing()
	return math.max(0, math.min(16, math.floor((tonumber(GetDB().generalUtilitySpacing) or 4) + 0.5)))
end

local function UpdateUtilityPreviews()
	local layout = generalUtilityLayout
	if not layout then return end
	local editing = NS.AddonEditMode and NS.AddonEditMode:IsEditing("generalUtility")
	local unlocked = GeneralUtility._enabled and (editing or not NS.AddonEditMode and not GetDB().generalUtilityLocked)
	layout.handle:SetShown(unlocked and not NS.AddonEditMode)
	for key, slot in pairs(layout.slots) do
		local tracker
		if key == "bloodlust" then tracker = bloodlustTracker else tracker = battleResTracker end
		local active = tracker and tracker.host:IsShown()
		slot.preview:SetShown(unlocked and slot.enabled and not active)
	end
end

local function RestoreUtilityPosition()
	local layout = generalUtilityLayout
	if not layout then return end
	local position = GetDB().generalUtilityPosition
	local x = type(position) == "table" and tonumber(position.x) or 0
	local y = type(position) == "table" and tonumber(position.y) or -180
	layout.frame:ClearAllPoints()
	layout.frame:SetPoint("CENTER", UIParent, "CENTER", x or 0, y or -180)
end

local function CreateGeneralUtilityLayout()
	if generalUtilityLayout then return generalUtilityLayout end
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:Hide()
	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 2)
	handle:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 2)
	handle:SetHeight(18)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	local label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("LEFT", handle, "LEFT", 0, 0)
	label:SetText("GENERAL UTILITY")
	handle:SetScript("OnDragStart", function()
		if GeneralUtility._enabled and not GetDB().generalUtilityLocked then frame:StartMoving() end
	end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		local x, y = frame:GetCenter()
		local parentX, parentY = UIParent:GetCenter()
		if x and y and parentX and parentY then
			local db = GetDB()
			db.generalUtilityPosition = { x = x - parentX, y = y - parentY }
			_G.BetterUIDB, NS.DB = db, db
			RestoreUtilityPosition()
		end
	end)
	local layout = { frame = frame, handle = handle, slots = {} }
	generalUtilityLayout = layout
	for _, definition in ipairs({ { "battleRes", BATTLE_RES_SPELL_ID }, { "bloodlust", BLOODLUST_READY_SPELL_ID } }) do
		local slot = CreateFrame("Frame", nil, frame)
		local preview = CreateFrame("Frame", nil, slot)
		preview:SetAllPoints(slot)
		local icon = preview:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints(preview)
		icon:SetTexture(GetSpellTexture(definition[2]))
		icon:SetDesaturated(true)
		icon:SetAlpha(0.5)
		local overlay = AddUtilityIconArt(preview, icon)
		preview:Hide()
		layout.slots[definition[1]] = { frame = slot, preview = preview,
			appearance = { host = preview, utilityOverlay = overlay } }
	end
	RestoreUtilityPosition()
	return layout
end

local function LayoutGeneralUtility()
	local hasBloodlust, hasBattleRes = BloodlustTrackerEnabled(), BattleResTrackerEnabled()
	local editing = NS.AddonEditMode and NS.AddonEditMode:IsEditing("generalUtility")
	if not GeneralUtility._enabled or (not hasBloodlust and not hasBattleRes and not editing) then
		if generalUtilityLayout then generalUtilityLayout.frame:Hide() end
		return nil
	end
	local layout = CreateGeneralUtilityLayout()
	local size, spacing = GetUtilityIconSize(), GetUtilitySpacing()
	local count = 0
	for _, key in ipairs({ "battleRes", "bloodlust" }) do
		local slot = layout.slots[key]
		slot.enabled = key == "battleRes" and hasBattleRes or key == "bloodlust" and hasBloodlust
		slot.frame:SetSize(size, size)
		StyleUtilityIcon(slot.appearance, size)
		slot.frame:ClearAllPoints()
		slot.frame:SetPoint("TOPLEFT", layout.frame, "TOPLEFT", count * (size + spacing), 0)
		slot.frame:SetShown(slot.enabled)
		if slot.enabled then count = count + 1 end
	end
	layout.frame:SetSize(math.max(size, count * size + (count - 1) * spacing), size)
	layout.frame:Show()
	UpdateUtilityPreviews()
	return layout
end

local function GetHitComboApplicationFormatter()
	if hitComboApplicationFormatter then
		return hitComboApplicationFormatter
	end

	if not C_StringUtil or not C_StringUtil.CreateNumericRuleFormatter then
		return nil
	end

	local formatter = C_StringUtil.CreateNumericRuleFormatter()
	formatter:AddBreakpoint({
		threshold = 0,
		format = "%d",
	})
	hitComboApplicationFormatter = formatter

	return formatter
end

local function InitializeHitComboButton(button)
	button:SetAllPoints()
	button:SetFrameLevel(button:GetParent():GetFrameLevel() + 2)
	button:EnableMouse(false)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	AddCooldownManagerIconArt(button, icon, true)
	button:SetIcon(icon)

	local textLayer = CreateFrame("Frame", nil, button)
	textLayer:SetAllPoints(button); textLayer:SetFrameLevel(button:GetFrameLevel() + 12)
	textLayer:EnableMouse(false)
	local count = textLayer:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)

	local formatter = GetHitComboApplicationFormatter()
	button:SetApplicationCount(count, formatter and { formatter = formatter } or nil)
end

local function InitializePowerInfusionButton(button)
	button:SetAllPoints()
	button:SetFrameLevel(button:GetParent():GetFrameLevel() + 2)
	button:EnableMouse(false)

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	AddCooldownManagerIconArt(button, icon, true)

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	ConfigureTrackerCooldown(cooldown, button)
	cooldown:SetFrameLevel(button:GetFrameLevel() + 1)

	local tracker = powerInfusionTracker
	local countdownText = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()

	if tracker and countdownText and tracker.fontFile and tracker.fontSize then
		countdownText:SetFont(tracker.fontFile, tracker.fontSize, tracker.fontFlags or "")
	end

	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, icon, false, true) end
	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
end

local function GetViewerIconSize(viewer, defaultSize)
	local pool = viewer and viewer.itemFramePool

	if pool and pool.EnumerateActive then
		for item in pool:EnumerateActive() do
			local width, height = item:GetSize()
			local scale = item:GetScale()

			if
				not IsSecret(width)
				and not IsSecret(height)
				and not IsSecret(scale)
				and width > 0
				and height > 0
				and scale > 0
			then
				return width, height, scale
			end
		end
	end

	return defaultSize, defaultSize, 1
end

local function GetViewerCountdownFont(viewer, preferVisible)
	local pool = viewer and viewer.itemFramePool
	local hiddenFallback

	if pool and pool.EnumerateActive then
		for item in pool:EnumerateActive() do
			local cooldown = item and item.Cooldown
			local countdownText = cooldown and cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()

			if countdownText then
				local fontFile, fontSize, fontFlags = countdownText:GetFont()
				local textScale = countdownText:GetEffectiveScale()
				local itemScale = item:GetEffectiveScale()

				if
					not IsSecret(fontFile)
					and not IsSecret(fontSize)
					and not IsSecret(fontFlags)
					and not IsSecret(textScale)
					and not IsSecret(itemScale)
					and type(fontFile) == "string"
					and type(fontSize) == "number"
					and type(textScale) == "number"
					and type(itemScale) == "number"
					and itemScale > 0
				then
					local fontObject = countdownText.GetFontObject and countdownText:GetFontObject()
					if IsSecret(fontObject) then fontObject = nil end
					local shown = item.IsShown and item:IsShown()
					local textShown = countdownText.IsShown and countdownText:IsShown()
					if not preferVisible or (not IsSecret(shown) and shown == true and not IsSecret(textShown) and textShown == true) then
						return fontFile, fontSize * (textScale / itemScale), fontFlags, fontObject, textScale / itemScale
					end
					hiddenFallback = hiddenFallback or { fontFile, fontSize * (textScale / itemScale), fontFlags, fontObject, textScale / itemScale }
				end
			end
		end
	end
	if hiddenFallback then return unpack(hiddenFallback, 1, 5) end

	local fallback = _G.GameFontHighlightLargeOutline or _G[PRIMARY_FONT_NAME]

	if fallback then
		local file, size, flags = fallback:GetFont()
		return file, size, flags, fallback, 1
	end

	return nil
end

local function DetachAuraTracker(state)
	if not state then
		return
	end

	if state.container then
		state.container:SetEnabled(false)
	end
	if state == rollTheBonesTracker then
		eventFrame:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
		if state.pulse then
			state.pulse:Stop(); state.pulseGate:SetAlpha(0)
			state.pulseContainer:SetEnabled(false)
		end
	end

	if state.host then
		state.host:Hide()
	end

	state.enabled = false
end

local function CreateHitComboTracker(viewer)
	if not viewer or InCombatLockdown() or not LoadAuraContainer() then
		return nil
	end

	local host = CreateFrame("Frame", nil, viewer)
	host:SetSize(HIT_COMBO_DEFAULT_SIZE, HIT_COMBO_DEFAULT_SIZE)
	host:SetFrameLevel(viewer:GetFrameLevel() + 20)
	host:Hide()

	local placeholder = host:CreateTexture(nil, "ARTWORK")
	placeholder:SetAllPoints(host)
	placeholder:SetTexture(GetSpellTexture(HIT_COMBO_AURA_ID))
	placeholder:SetDesaturated(true)
	placeholder:SetVertexColor(0.65, 0.2, 0.2, 1)
	placeholder:SetAlpha(0.45)
	AddCooldownManagerIconArt(host, placeholder, true)

	local warning = host:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	warning:SetPoint("CENTER", host, "CENTER", 0, 0)
	warning:SetText("!")
	warning:SetTextColor(1, 0.15, 0.15, 1)

	local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
	container:SetAllPoints(host)
	container:SetFrameLevel(host:GetFrameLevel() + 1)
	container:Hide()
	EnsureCountdownFonts(nil)

	local fontFile, fontSize, fontFlags = GetViewerCountdownFont(viewer)

	local state = {
		host = host,
		container = container,
		fontFile = fontFile,
		fontSize = fontSize,
		fontFlags = fontFlags,
		initialized = false,
		enabled = false,
	}
	hitComboTracker = state

	container:AddAuraSlot("betterui-hit-combo", "HELPFUL", {
		candidateFilters = {
			includeSpellIDs = {
				[HIT_COMBO_AURA_ID] = true,
			},
		},
		initializeFrame = InitializeHitComboButton,
	})
	container:SetUnit("player")
	container:SetEnabled(false)

	state.initialized = true
	return state
end

local function RefreshRollTheBonesFont(state, viewer)
	local file, size, flags, source, scale = GetViewerCountdownFont(viewer, true)
	if IsSecret(file) or type(file) ~= "string" or IsSecret(size) or type(size) ~= "number" or size <= 0 then return end
	if IsSecret(scale) or type(scale) ~= "number" or scale <= 0 then scale = 1 end
	state.fontFile, state.fontSize, state.fontFlags, state.fontSource, state.fontScale = file, size / scale,
		not IsSecret(flags) and flags or "", source, scale
end

local function InitializeRollTheBonesButton(button)
	button:SetAllPoints()
	button:SetFrameLevel(button:GetParent():GetFrameLevel() + 2)
	button:EnableMouse(false)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	AddCooldownManagerIconArt(button, icon, true)
	-- Native Buff CDM uses a plain Cooldown, without the template's font
	-- overrides. Preserve point size and local scale separately: baking scale
	-- into a cloned font changes rasterization and outline weight.
	local cooldown = CreateFrame("Cooldown", nil, button)
	cooldown:SetAllPoints(button)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	if DecimalTimersEnabled() and cooldown.SetCountdownMillisecondsThreshold then
		cooldown:SetCountdownMillisecondsThreshold(DECIMAL_THRESHOLD)
	end
	cooldown:SetReverse(true)
	cooldown:SetDrawSwipe(true)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe")
	cooldown:SetSwipeColor(0, 0, 0, 0.7)
	cooldown:SetFrameLevel(button:GetFrameLevel() + 1)
	local state = rollTheBonesTracker
	local text = cooldown:GetCountdownFontString()
	if text and state then
		if state.fontSource then text:SetFontObject(state.fontSource) end
		if state.fontFile then text:SetFont(state.fontFile, state.fontSize, state.fontFlags) end
		text:SetScale(state.fontScale or 1)
		state.boundFont = { file = state.fontFile, size = state.fontSize, flags = state.fontFlags, scale = state.fontScale }
	end
	-- Complete styling before handing display elements to native ownership.
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, icon, false, true) end
	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
end

local function InitializeRollTheBonesPulse(button)
	button:SetAllPoints()
	button:SetFrameLevel(button:GetParent():GetFrameLevel() + 6)
	button:EnableMouse(false)
	local glow = NS.CooldownIconStyle and NS.CooldownIconStyle:CreateGlow(button, button)
	if not glow then
		glow = button:CreateTexture(nil, "OVERLAY")
		glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow")
		glow:SetBlendMode("ADD"); glow:SetVertexColor(1, 1, 1, 1)
		glow:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
		glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
	end
	-- Native aura presence selects the outcome, not the pulse start time.
	glow:SetAlpha(1)
end

local function CreateRollTheBonesPulseWindow(host)
	local gate = CreateFrame("Frame", nil, host)
	gate:SetAllPoints(host); gate:EnableMouse(false)
	gate:SetFrameLevel(host:GetFrameLevel() + 6); gate:SetAlpha(0)
	local pulse = gate:CreateAnimationGroup()
	pulse:SetLooping("NONE")
	local minimum = NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() and 0.2 or 0.45
	for index = 1, 2 do
		local up = pulse:CreateAnimation("Alpha")
		up:SetFromAlpha(minimum); up:SetToAlpha(1); up:SetDuration(0.8); up:SetOrder(index * 2 - 1)
		local down = pulse:CreateAnimation("Alpha")
		down:SetFromAlpha(1); down:SetToAlpha(index == 2 and 0 or minimum); down:SetDuration(0.8); down:SetOrder(index * 2)
	end
	return gate, pulse
end

local function PulseRollTheBones(unit, castGUID, spellID)
	local state = rollTheBonesTracker
	if not Feature._enabled or not state or not state.enabled or not RollTheBonesTrackerEnabled() then return end
	if IsSecret(unit) or unit ~= "player" or IsSecret(spellID) then return end
	-- 1214909 is the live 12.1.5 cast ID, verified from player SENT/SUCCEEDED.
	-- 315508 remains a legacy/base alias, not the only accepted identity.
	if spellID ~= 1214909 and spellID ~= 315508 then return end
	if not IsSecret(castGUID) and type(castGUID) == "string" then
		if state.lastCastGUID == castGUID then return end
		state.lastCastGUID = castGUID
	end
	-- This animation is never exported to aura ownership. Full native frame
	-- rebuilds can re-show an outcome, but cannot restart this finite window.
	state.pulse:Stop(); state.pulseGate:SetAlpha(0); state.pulse:Play()
end

local function AttachRollTheBonesTracker(viewer)
	if not viewer or InCombatLockdown() then return end
	local state = rollTheBonesTracker
	if not state then
		if not LoadAuraContainer() then return end
		local host = CreateFrame("Frame", nil, viewer)
		host:SetFrameLevel(viewer:GetFrameLevel() + 20); host:Hide()
		local placeholder = host:CreateTexture(nil, "ARTWORK")
		placeholder:SetAllPoints(host); placeholder:SetTexture(GetSpellTexture(315508))
		placeholder:SetDesaturated(true); placeholder:SetVertexColor(0.65, 0.2, 0.2, 1); placeholder:SetAlpha(0.45)
		AddCooldownManagerIconArt(host, placeholder, true)
		local warning = host:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		warning:SetPoint("CENTER", host, "CENTER", 0, 0); warning:SetText("!"); warning:SetTextColor(1, 0.15, 0.15, 1)
		local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host); container:SetFrameLevel(host:GetFrameLevel() + 1)
		state = { host = host, container = container, enabled = false }
		rollTheBonesTracker = state
		RefreshRollTheBonesFont(state, viewer)
		container:AddAuraSlot("betterui-roll-the-bones", "HELPFUL", {
			candidateFilters = { includeSpellIDs = ROLL_THE_BONES_AURAS }, initializeFrame = InitializeRollTheBonesButton,
		})
		state.pulseGate, state.pulse = CreateRollTheBonesPulseWindow(host)
		local pulseContainer = CreateFrame("AuraContainer", nil, state.pulseGate, "CustomAuraContainerTemplate")
		pulseContainer:SetAllPoints(state.pulseGate)
		state.pulseContainer = pulseContainer
		for _, id in ipairs({ 1214935, 1214937 }) do
			pulseContainer:AddAuraSlot("betterui-roll-the-bones-pulse-" .. id, "HELPFUL", {
				candidateFilters = { includeSpellIDs = { [id] = true } }, initializeFrame = InitializeRollTheBonesPulse,
			})
		end
		container:SetUnit("player"); container:SetEnabled(false)
		pulseContainer:SetUnit("player"); pulseContainer:SetEnabled(false)
	end
	local width, height, scale = GetViewerIconSize(viewer, HIT_COMBO_DEFAULT_SIZE)
	state.host:SetSize(width, height); state.host:SetScale(scale)
	state.host:ClearAllPoints(); state.host:SetPoint("LEFT", viewer, "RIGHT", HIT_COMBO_GAP / scale, 0)
	if not state.enabled then
		state.container:SetEnabled(true); state.container:Show(); state.host:Show(); state.enabled = true
		state.pulseContainer:SetEnabled(true); state.pulseContainer:Show()
	end
	eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
end

local function AttachHitComboTracker(viewer)
	local state = hitComboTracker

	if not state then
		state = CreateHitComboTracker(viewer)

		if not state then
			return
		end
	elseif not state.initialized then
		return
	end

	local width, height, scale = GetViewerIconSize(viewer, HIT_COMBO_DEFAULT_SIZE)
	state.host:SetSize(width, height)
	state.host:SetScale(scale)
	state.host:ClearAllPoints()
	state.host:SetPoint("LEFT", viewer, "RIGHT", HIT_COMBO_GAP / scale, 0)

	if not state.enabled then
		state.container:SetEnabled(true)
		state.container:Show()
		state.host:Show()
		state.enabled = true
	end
end

local function CreatePowerInfusionTracker(viewer)
	if not viewer or InCombatLockdown() or not LoadAuraContainer() then
		return nil
	end

	local host = CreateFrame("Frame", nil, viewer)
	host:SetSize(POWER_INFUSION_DEFAULT_SIZE, POWER_INFUSION_DEFAULT_SIZE)
	host:SetFrameLevel(viewer:GetFrameLevel() + 20)
	host:Hide()

	local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
	container:SetAllPoints(host)
	container:SetFrameLevel(host:GetFrameLevel() + 1)
	container:Hide()
	local fontFile, fontSize, fontFlags = GetViewerCountdownFont(viewer)

	local state = {
		host = host,
		container = container,
		fontFile = fontFile,
		fontSize = fontSize,
		fontFlags = fontFlags,
		initialized = false,
		enabled = false,
	}
	powerInfusionTracker = state

	container:AddAuraSlot("betterui-power-infusion", "HELPFUL", {
		candidateFilters = {
			includeSpellIDs = {
				[POWER_INFUSION_AURA_ID] = true,
			},
		},
		initializeFrame = InitializePowerInfusionButton,
	})
	container:SetUnit("player")
	container:SetEnabled(false)

	state.initialized = true
	return state
end

local function AttachPowerInfusionTracker(viewer)
	local state = powerInfusionTracker

	if not state then
		state = CreatePowerInfusionTracker(viewer)

		if not state then
			return
		end
	elseif not state.initialized then
		return
	end

	local width, height, scale = GetViewerIconSize(viewer, POWER_INFUSION_DEFAULT_SIZE)
	state.host:SetSize(width, height)
	state.host:SetScale(scale)
	state.host:ClearAllPoints()
	state.host:SetPoint("RIGHT", viewer, "LEFT", -POWER_INFUSION_GAP / scale, 0)

	if not state.enabled then
		state.container:SetEnabled(true)
		state.container:Show()
		state.host:Show()
		state.enabled = true
	end
end

local function CreateBloodlustTracker(parent)
	if not parent then
		return nil
	end

	local host = CreateFrame("Frame", nil, parent)
	host:SetSize(BLOODLUST_DEFAULT_SIZE, BLOODLUST_DEFAULT_SIZE)
	host:SetFrameLevel(parent:GetFrameLevel() + 20)
	host:Hide()

	local icon = host:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(host)
	local utilityOverlay = AddUtilityIconArt(host, icon)

	local cooldown = CreateFrame("Cooldown", nil, host, "CooldownFrameTemplate")
	ConfigureTrackerCooldown(cooldown, host, 0)
	cooldown:SetSwipeTexture(CDM_SWIPE_TEXTURE)
	cooldown:SetFrameLevel(host:GetFrameLevel() + 1)

	local state = {
		host = host,
		icon = icon,
		cooldown = cooldown,
		utilityOverlay = utilityOverlay,
		initialized = true,
	}
	bloodlustTracker = state
	host:HookScript("OnShow", UpdateUtilityPreviews)
	host:HookScript("OnHide", UpdateUtilityPreviews)
	return state
end

local function GetBloodlustLockoutAura()
	if not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then
		return nil
	end

	for i = 1, #BLOODLUST_LOCKOUT_AURA_IDS do
		local spellID = BLOODLUST_LOCKOUT_AURA_IDS[i]
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)

		if aura and not IsSecret(aura) then
			return aura, spellID
		end
	end

	return nil
end

local function GetBloodlustBuffAura()
	if not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then
		return nil
	end

	for spellID in pairs(BLOODLUST_BUFF_AURA_IDS) do
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)

		if aura and not IsSecret(aura) then
			return aura, spellID
		end
	end

	return nil
end

local function ApplyBloodlustAura(state, aura, spellID, desaturated)
	local icon = aura.icon
	local duration = aura.duration
	local expirationTime = aura.expirationTime
	local timeMod = aura.timeMod

	if IsSecret(icon) or IsSecret(duration) or IsSecret(expirationTime) or IsSecret(timeMod) then
		state.host:Hide()
		return false
	end

	state.icon:SetTexture(icon or GetSpellTexture(spellID))
	state.icon:SetDesaturated(desaturated)

	if state.cooldown.SetDrawEdge then
		state.cooldown:SetDrawEdge(false)
	end

	if desaturated then
		state.cooldown:SetSwipeColor(0, 0, 0, 0.8)
	else
		state.cooldown:SetSwipeColor(1, 0.82, 0.15, 0.55)
	end

	if duration and expirationTime and duration > 0 then
		state.cooldown:SetCooldown(expirationTime - duration, duration, timeMod or 1)
	else
		state.cooldown:SetCooldown(0, 0)
	end

	state.host:Show()
	return true
end

local RefreshBloodlustTracker

local function CancelBloodlustWindowRefresh(state)
	state.windowRefreshGeneration = (state.windowRefreshGeneration or 0) + 1
	state.windowRefreshAt = nil
end

local function ScheduleBloodlustWindowRefresh(state, refreshAt)
	if state.windowRefreshAt and math.abs(state.windowRefreshAt - refreshAt) < 0.1 then
		return
	end

	CancelBloodlustWindowRefresh(state)
	state.windowRefreshAt = refreshAt

	local generation = state.windowRefreshGeneration
	local delay = math.max(0.05, refreshAt - GetTime() + 0.05)

	C_Timer.After(delay, function()
		if state.windowRefreshGeneration ~= generation then
			return
		end

		state.windowRefreshAt = nil
		RefreshBloodlustTracker()
	end)
end

RefreshBloodlustTracker = function()
	local state = bloodlustTracker

	if not GeneralUtility._enabled or not state or not BloodlustTrackerEnabled() then
		return
	end

	local lockoutAura, lockoutSpellID = GetBloodlustLockoutAura()
	local buffAura, buffSpellID = GetBloodlustBuffAura()

	if buffAura then
		CancelBloodlustWindowRefresh(state)
		ApplyBloodlustAura(state, buffAura, buffSpellID, false)
		return
	end

	if lockoutAura then
		local lockoutDuration = lockoutAura.duration
		local lockoutExpirationTime = lockoutAura.expirationTime

		if
			not IsSecret(lockoutDuration)
			and not IsSecret(lockoutExpirationTime)
			and lockoutDuration
			and lockoutExpirationTime
		then
			local buffStartTime = lockoutExpirationTime - lockoutDuration
			local buffExpirationTime = buffStartTime + BLOODLUST_BUFF_DURATION

			if buffExpirationTime > GetTime() then
				ScheduleBloodlustWindowRefresh(state, buffExpirationTime)
				ApplyBloodlustAura(state, {
					icon = GetSpellTexture(BLOODLUST_READY_SPELL_ID),
					duration = BLOODLUST_BUFF_DURATION,
					expirationTime = buffExpirationTime,
					timeMod = 1,
				}, BLOODLUST_READY_SPELL_ID, false)
				return
			end
		end
	end

	CancelBloodlustWindowRefresh(state)

	if not lockoutAura then
		state.icon:SetTexture(GetSpellTexture(BLOODLUST_READY_SPELL_ID))
		state.icon:SetDesaturated(false)

		if state.cooldown.SetDrawEdge then
			state.cooldown:SetDrawEdge(false)
		end

		state.cooldown:SetSwipeColor(0, 0, 0, 0.8)

		state.cooldown:SetCooldown(0, 0)
		state.host:Show()
		return
	end

	ApplyBloodlustAura(state, lockoutAura, lockoutSpellID, true)
end

local function AttachBloodlustTracker(anchor)
	local state = bloodlustTracker

	if not state then
		state = CreateBloodlustTracker(anchor)

		if not state then
			return
		end
	elseif not state.initialized then
		return
	end

	local size = GetUtilityIconSize()
	state.host:SetSize(size, size)
	state.host:ClearAllPoints()
	state.host:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
	StyleUtilityIcon(state, size)

	RefreshBloodlustTracker()
end

local function CreateBattleResTracker(parent)
	if not parent then
		return nil
	end

	local host = CreateFrame("Frame", nil, parent)
	host:SetSize(BATTLE_RES_DEFAULT_SIZE, BATTLE_RES_DEFAULT_SIZE)
	host:SetFrameLevel(parent:GetFrameLevel() + 20)
	host:Hide()

	local icon = host:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(host)
	icon:SetTexture(GetSpellTexture(BATTLE_RES_SPELL_ID))
	local utilityOverlay = AddUtilityIconArt(host, icon)

	local cooldown = CreateFrame("Cooldown", nil, host, "CooldownFrameTemplate")
	ConfigureTrackerCooldown(cooldown, host)
	cooldown:SetFrameLevel(host:GetFrameLevel() + 1)

	local countFrame = CreateFrame("Frame", nil, host)
	countFrame:SetAllPoints(host)
	countFrame:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local count = countFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
	count:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -2, 2)
	count:SetDrawLayer("OVERLAY", 7)
	ConfigureTrackerFont(count)

	local state = {
		host = host,
		icon = icon,
		cooldown = cooldown,
		count = count,
		utilityOverlay = utilityOverlay,
		initialized = true,
	}
	battleResTracker = state
	host:HookScript("OnShow", UpdateUtilityPreviews)
	host:HookScript("OnHide", UpdateUtilityPreviews)

	return state
end


local RefreshBattleResTracker

local function StopBattleResTicker(state)
	if state.ticker then
		state.ticker:Cancel()
		state.ticker = nil
	end
end

local function EnsureBattleResTicker(state)
	if state.ticker then
		return
	end

	state.ticker = C_Timer.NewTicker(1, function()
		RefreshBattleResTracker()
	end)
end

local function ShowUnavailableBattleRes(state)
	state.count:SetText(0)
	state.icon:SetDesaturated(true)
	state.cooldown:SetCooldown(0, 0)
	state.host:Show()
end

RefreshBattleResTracker = function()
	local state = battleResTracker

	if not state or not GeneralUtility._enabled or not BattleResTrackerEnabled() then
		return
	end

	local visible, active = GetBattleResContext()

	if not visible then
		StopBattleResTicker(state)
		state.host:Hide()
		return
	end

	if not active then
		StopBattleResTicker(state)
		ShowUnavailableBattleRes(state)
		return
	end

	EnsureBattleResTicker(state)

	if not C_Spell or not C_Spell.GetSpellCharges then
		ShowUnavailableBattleRes(state)
		return
	end

	local chargeInfo = C_Spell.GetSpellCharges(BATTLE_RES_SPELL_ID)

	if not chargeInfo then
		ShowUnavailableBattleRes(state)
		return
	elseif IsSecret(chargeInfo) then
		state.host:Hide()
		return
	end

	local currentCharges = chargeInfo.currentCharges
	local maxCharges = chargeInfo.maxCharges
	local startTime = chargeInfo.cooldownStartTime
	local duration = chargeInfo.cooldownDuration
	local modRate = chargeInfo.chargeModRate

	if
		IsSecret(currentCharges)
		or IsSecret(maxCharges)
		or IsSecret(startTime)
		or IsSecret(duration)
		or IsSecret(modRate)
		or not currentCharges
		or not maxCharges
		or maxCharges <= 0
	then
		state.host:Hide()
		return
	end

	state.count:SetText(currentCharges)
	state.icon:SetDesaturated(currentCharges == 0)

	if currentCharges < maxCharges and startTime and duration and startTime > 0 and duration > 0 then
		modRate = modRate and modRate > 0 and modRate or 1
		state.cooldown:SetCooldown(startTime, duration, modRate)
	else
		state.cooldown:SetCooldown(0, 0)
	end

	state.host:Show()
end

local function DetachBattleResTracker(state)
	if not state then
		return
	end

	StopBattleResTicker(state)
	state.host:Hide()
end

local function AttachBattleResTracker(anchor)
	local state = battleResTracker

	if not state then
		state = CreateBattleResTracker(anchor)

		if not state then
			return
		end
	elseif not state.initialized then
		return
	end

	local size = GetUtilityIconSize()
	state.host:SetSize(size, size)
	state.host:ClearAllPoints()
	state.host:SetPoint("TOPLEFT", anchor, "TOPLEFT", 0, 0)
	StyleUtilityIcon(state, size)
	RefreshBattleResTracker()
end

local function RefreshGeneralUtility()
	if not BloodlustTrackerEnabled() then
		if bloodlustTracker then CancelBloodlustWindowRefresh(bloodlustTracker) end
		DetachAuraTracker(bloodlustTracker)
	end
	if not BattleResTrackerEnabled() then DetachBattleResTracker(battleResTracker) end
	local layout = LayoutGeneralUtility()
	if not layout then return end
	if BloodlustTrackerEnabled() then AttachBloodlustTracker(layout.slots.bloodlust.frame) end
	if BattleResTrackerEnabled() then AttachBattleResTracker(layout.slots.battleRes.frame) end
	UpdateUtilityPreviews()
end

if NS.OnSettingChanged then
	NS.OnSettingChanged(function()
		if GeneralUtility._enabled then RefreshGeneralUtility() end
	end)
end

function GeneralUtility:Enable()
	self._enabled = true
	RefreshGeneralUtility()
end

function GeneralUtility:Disable()
	self._enabled = false
	if bloodlustTracker then CancelBloodlustWindowRefresh(bloodlustTracker) end
	DetachAuraTracker(bloodlustTracker)
	DetachBattleResTracker(battleResTracker)
	if generalUtilityLayout then
		generalUtilityLayout.frame:StopMovingOrSizing()
		generalUtilityLayout.frame:Hide()
	end
end

function GeneralUtility:RefreshSettings()
	if GetDB().enableGeneralUtility then self:Enable() else self:Disable() end
end

function GeneralUtility:ResetPosition()
	local db = GetDB()
	db.generalUtilityPosition = nil
	_G.BetterUIDB, NS.DB = db, db
	RestoreUtilityPosition()
end

function GeneralUtility:GetHoverFrame()
	return generalUtilityLayout and generalUtilityLayout.frame
end
function GeneralUtility:RestorePosition() RestoreUtilityPosition() end
function GeneralUtility:ClearEditModePreview()
	if not generalUtilityLayout then return end
	generalUtilityLayout.handle:Hide()
	for _, slot in pairs(generalUtilityLayout.slots) do slot.preview:Hide() end
end
function GeneralUtility:SavePosition()
	if InCombatLockdown() or not generalUtilityLayout then return end
	local x, y = generalUtilityLayout.frame:GetCenter(); local px, py = UIParent:GetCenter()
	if not IsSecret(x) and not IsSecret(y) and not IsSecret(px) and not IsSecret(py)
		and type(x) == "number" and type(y) == "number" and type(px) == "number" and type(py) == "number" then
		GetDB().generalUtilityPosition = { x = x - px, y = y - py }
	end
end

local function PositionCountdownText(cooldown, yOffset)
	if not cooldown.GetCountdownFontString then
		return
	end

	local text = cooldown:GetCountdownFontString()

	if not text then
		return
	end

	text:ClearAllPoints()
	text:SetPoint("CENTER", cooldown, "CENTER", 0, yOffset)
end

local function InitializeAuraTimerButton(button, fontName, yOffset, showManagedIcon, frameLevelOffset)
	button:SetAllPoints()

	-- AuraContainer owns this texture and updates it from the assigned aura.
	-- Regular/Zenith keep it transparent because the CDM item already supplies
	-- the icon. Unity keeps it visible: since it is the same HotJS icon and
	-- sits above regular HotJS, it cleanly covers the lower WDP countdown.
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	icon:SetAlpha(showManagedIcon and 1 or 0)

	if showManagedIcon then
		-- Match CooldownViewerBuffIconItemTemplate exactly: Blizzard's tracked
		-- buff icons are masked and have the CDM icon overlay. A raw spell icon
		-- exposes its own square edge and looks like it has a foreign border.
		local mask = button:CreateMaskTexture()
		mask:SetAtlas("UI-HUD-CoolDownManager-Mask")
		mask:SetAllPoints(button)
		icon:AddMaskTexture(mask)

		local overlay = button:CreateTexture(nil, "OVERLAY")
		overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
		overlay:SetPoint("TOPLEFT", button, "TOPLEFT", -8, 7)
		overlay:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 8, -7)
		if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(button, icon, mask, overlay, 2, true) end
	end
	button:SetIcon(icon)

	local parentLevel = button:GetParent():GetFrameLevel()
	button:SetFrameLevel(parentLevel + frameLevelOffset)

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")

	cooldown:SetAllPoints(button)
	cooldown:SetFrameLevel(button:GetFrameLevel() + 1)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetReverse(true)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe")
	cooldown:SetSwipeColor(0, 0, 0, 0.7)

	if cooldown.SetDrawSwipe then
		cooldown:SetDrawSwipe(false)
	end

	if cooldown.SetDrawEdge then
		cooldown:SetDrawEdge(false)
	end

	if cooldown.SetDrawBling then
		cooldown:SetDrawBling(false)
	end

	if cooldown.SetCountdownMillisecondsThreshold then
		cooldown:SetCountdownMillisecondsThreshold(DECIMAL_THRESHOLD)
	end

	if cooldown.SetCountdownFont then
		cooldown:SetCountdownFont(fontName)
	end

	PositionCountdownText(cooldown, yOffset)
	if NS.CooldownIconStyle then
		-- Unity must still cover the regular primary timer. Raising every lane
		-- by the generic +40 puts that hidden timer above Unity's opaque icon.
		NS.CooldownIconStyle:StyleCooldown(cooldown, icon, false, true, frameLevelOffset == 1 and 0 or 10)
	end
	-- Regular/Zenith are timer-only layers over the native buff. Only Unity's
	-- opaque replacement icon needs its own swipe. The square helper normally
	-- enables swipes for charge recharges; do not stack that darkness here.
	if cooldown.SetDrawSwipe then cooldown:SetDrawSwipe(showManagedIcon == true) end
	button:SetDurationCooldown(cooldown)
end

local function AddAuraSlot(container, slotKey, spellID, fontName, yOffset, showManagedIcon, frameLevelOffset)
	container:AddAuraSlot(slotKey, "HELPFUL", {
		candidateFilters = {
			includeSpellIDs = {
				[spellID] = true,
			},
		},
		initializeFrame = function(auraButton)
			InitializeAuraTimerButton(auraButton, fontName, yOffset, showManagedIcon, frameLevelOffset)
		end,
	})
end

local function HideNativeHotJSTimer(item, state)
	if not item or not item.Cooldown then
		return
	end

	item.Cooldown:SetHideCountdownNumbers(true)

	if item.Cooldown.GetCountdownFontString then
		local text = item.Cooldown:GetCountdownFontString()

		if text then
			state.nativeCountdownAlphas = state.nativeCountdownAlphas or setmetatable({}, { __mode = "k" })

			if state.nativeCountdownAlphas[text] == nil then
				state.nativeCountdownAlphas[text] = text:GetAlpha()
			end

			-- Edit Mode can re-apply timer visibility after our first pass.
			-- Keep the native FontString hidden as a second line of defense.
			text:SetAlpha(0)
		end
	end
end

local function RestoreNativeHotJSTimer(item, state)
	if not item or not state then
		return
	end

	if item.Cooldown then
		local viewer = item.GetViewerFrame and item:GetViewerFrame()
		local timerShown = viewer and viewer.timerShown

		if timerShown ~= nil then
			item.Cooldown:SetHideCountdownNumbers(not timerShown)
		end
	end

	if state.nativeCountdownAlphas then
		for text, alpha in pairs(state.nativeCountdownAlphas) do
			text:SetAlpha(alpha)
		end

		wipe(state.nativeCountdownAlphas)
	end
end

local function DetachHotJSOverlay(state)
	if not state then
		return
	end

	if state.item then
		RestoreNativeHotJSTimer(state.item, state)
		state.item = nil
	end

	if state.container then
		state.container:SetEnabled(false)
	end

	if state.host then
		state.host:Hide()
	end
end

local function CreateHotJSOverlay(parent)
	if not parent or InCombatLockdown() then
		return nil
	end

	if not LoadAuraContainer() then
		return nil
	end

	EnsureCountdownFonts(nil)

	local host = CreateFrame("Frame", nil, parent)
	host:SetSize(1, 1)
	host:SetFrameLevel(parent:GetFrameLevel() + 20)
	host:Hide()

	local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")

	container:SetAllPoints(host)
	container:SetFrameLevel(host:GetFrameLevel())
	container:Hide()

	local state = {
		host = host,
		container = container,
		item = nil,
		initialized = false,
	}

	-- Store the partial state before constructing slots. If an API/programming
	-- error occurs, later bounded scan retries will not allocate more frames.
	hotjsOverlay = state

	-- Regular WDP/SotWL HotJS: white primary timer.
	AddAuraSlot(
		container,
		"betterui-hotjs-regular",
		HOTJS_REGULAR_AURA_ID,
		PRIMARY_FONT_NAME,
		PRIMARY_Y_OFFSET,
		false,
		1
	)

	-- Unity Within: monk-green primary timer in the same position.
	-- Its managed icon is visible and layered above regular HotJS, so when
	-- both auras exist Unity naturally covers the lower WDP timer.
	AddAuraSlot(container, "betterui-hotjs-unity", HOTJS_UNITY_AURA_ID, UNITY_FONT_NAME, PRIMARY_Y_OFFSET, true, 3)

	-- Zenith: independent stack, white secondary timer.
	AddAuraSlot(
		container,
		"betterui-hotjs-zenith",
		HOTJS_ZENITH_AURA_ID,
		SECONDARY_FONT_NAME,
		ZENITH_Y_OFFSET,
		false,
		5
	)

	-- Slots must exist before assigning the unit.
	container:SetUnit("player")
	container:SetEnabled(false)

	state.initialized = true
	return state
end

local function AttachHotJSOverlay(item)
	local state = hotjsOverlay

	if not state then
		local viewer = item.GetViewerFrame and item:GetViewerFrame()

		state = CreateHotJSOverlay(viewer or item)

		if not state then
			return
		end
	elseif not state.initialized then
		-- A previous construction failed. Keep the partial overlay hidden
		-- instead of leaking another AuraContainer on every retry.
		return
	end

	if state.item ~= item then
		if state.item then
			RestoreNativeHotJSTimer(state.item, state)
		end

		-- Move only our unrestricted host. Managed AuraButtons remain untouched
		-- after initialization and inherit position/scale through the host.
		state.host:SetParent(item)
		state.host:ClearAllPoints()
		state.host:SetAllPoints(item)
		state.host:SetFrameLevel(item:GetFrameLevel() + 20)

		state.item = item

		state.container:SetEnabled(true)
		state.container:UpdateAllAuras()
		state.container:Show()
		state.host:Show()
	end

	EnsureCountdownFonts(item)
	HideNativeHotJSTimer(item, state)
end

local function IsOpportunityItem(item, auraIDs, cooldownIDs)
	auraIDs, cooldownIDs = auraIDs or OPPORTUNITY_AURAS, cooldownIDs or opportunityCooldownIDs
	if not item or (item.IsForbidden and item:IsForbidden()) then return false end
	local id = item.GetCooldownID and item:GetCooldownID()
	if IsSecret(id) then id = nil end
	local spell = item.GetBaseSpellID and item:GetBaseSpellID()
	local restricted = IsSecret(spell)
	local matched = not restricted and auraIDs[spell] == true
	local info = item.GetCooldownInfo and item:GetCooldownInfo()
	if IsSecret(info) then restricted = true
	elseif type(info) == "table" then
		for _, field in ipairs({ "spellID", "overrideSpellID", "overrideTooltipSpellID", "linkedSpellID" }) do
			local value = info[field]
			if IsSecret(value) then restricted = true
			elseif auraIDs[value] then matched = true end
		end
		local linked = info.linkedSpellIDs
		if IsSecret(linked) then restricted = true
		elseif type(linked) == "table" then
			for _, value in ipairs(linked) do
				if IsSecret(value) then restricted = true
				elseif auraIDs[value] then matched = true end
			end
		end
	end
	if matched then
		if type(id) == "number" then cooldownIDs[id] = true end
		return true
	end
	if restricted then return id ~= nil and cooldownIDs[id] == true end
	if type(id) == "number" then cooldownIDs[id] = nil end
	return false
end

local function DetachOpportunityGlow()
	local state = opportunityOverlay
	if not state then return end
	state.host:SetAlpha(0)
	if InCombatLockdown() then return end
	state.container:SetEnabled(false); state.host:Hide()
	state.enabled, state.item = false, nil
end

local function InitializeOpportunityGlow(button)
	button:SetAllPoints(); button:EnableMouse(false)
	local gate = CreateFrame("StatusBar", nil, button)
	gate:SetAllPoints(button)
	gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	gate:GetStatusBarTexture():SetAlpha(0)
	local glow = NS.CooldownIconStyle and NS.CooldownIconStyle:CreateGlow(gate, gate, opportunityOverlay.glowInset)
	if not glow then
		glow = gate:CreateTexture(nil, "OVERLAY")
		glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow")
		glow:SetBlendMode("ADD"); glow:SetAllPoints(gate)
	end
	-- Native SetApplicationBar hides the whole gate below minApplications.
	-- Opportunity's current stack cap is six. No addon stack queries, value
	-- hooks, animation, or updates to exported regions are necessary.
	button:SetApplicationBar(gate, { minApplications = 6, maxApplications = 7 })
end

local function AttachOpportunityGlow(item)
	local state = opportunityOverlay
	if InCombatLockdown() then
		if state then state.host:SetAlpha(state.item == item and state.enabled and 1 or 0) end
		return
	end
	if not state then
		if not LoadAuraContainer() then return end
		local host = CreateFrame("Frame", nil, item)
		host:EnableMouse(false); host:Hide()
		local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		state = { host = host, container = container, glowInset = item.Bar and 1.5 or 2 }
		opportunityOverlay = state
		for _, id in ipairs({ 195627, 473192 }) do
			container:AddAuraSlot("betterui-opportunity-six-" .. id, "HELPFUL", {
				candidateFilters = { includeSpellIDs = { [id] = true } }, initializeFrame = InitializeOpportunityGlow,
			})
		end
		container:SetUnit("player"); container:SetEnabled(false)
	end
	-- One reusable host follows the pooled icon; it doesn't accumulate native
	-- containers on every frame that happens to display Opportunity.
	local anchor = item
	-- Tracked bars expose a real Icon frame; icon-viewer items expose a
	-- Texture here. Keep the glow square, around the buff art in either view.
	if item.Bar and item.Icon and item.Icon.GetFrameLevel then anchor = item.Icon end
	if state.item ~= item or state.anchor ~= anchor then
		state.host:SetParent(anchor); state.host:ClearAllPoints()
		if NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() then
			state.host:SetAllPoints(anchor)
		else
			state.host:SetPoint("TOPLEFT", anchor, "TOPLEFT", -2, 2)
			state.host:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 2, -2)
		end
		state.host:SetFrameLevel(anchor:GetFrameLevel() + 10)
		state.anchor = anchor
		state.item = item
	end
	if not opportunityHookedItems[item] then
		opportunityHookedItems[item] = true
		local function Rebound(frame)
			if Feature._enabled and opportunityOverlay and opportunityOverlay.item == frame and not IsOpportunityItem(frame) then
				opportunityOverlay.host:SetAlpha(0)
			end
		end
		if item.SetCooldownID then hooksecurefunc(item, "SetCooldownID", Rebound) end
		if item.ClearCooldownID then
			hooksecurefunc(item, "ClearCooldownID", function(frame)
				if opportunityOverlay and opportunityOverlay.item == frame then opportunityOverlay.host:SetAlpha(0) end
			end)
		end
	end
	if not state.enabled then
		state.container:SetEnabled(true); state.container:Show()
		state.host:Show(); state.enabled = true
	end
	state.host:SetAlpha(1)
end

local function FindOpportunityBarItem()
	local viewer = _G.BuffBarCooldownViewer
	local pool = viewer and viewer.itemFramePool
	if pool and pool.EnumerateActive then
		for item in pool:EnumerateActive() do if IsOpportunityItem(item) then return item end end
	end
end

local function IsAncientArtsItem(item)
	return IsOpportunityItem(item, ANCIENT_ARTS_AURAS, ancientArtsCooldownIDs)
end
local function DetachAncientArtsGlow()
	local state = ancientArtsOverlay
	if not state then return end
	state.host:SetAlpha(0)
	if not InCombatLockdown() then
		if state.enabled then state.container:SetEnabled(false); state.enabled = false end
		state.host:Hide(); state.item = nil
	end
end
local function InitializeAncientArtsGlow(button)
	button:SetAllPoints(); button:EnableMouse(false)
	local glow = NS.CooldownIconStyle and NS.CooldownIconStyle:CreateGlow(button, ancientArtsOverlay.host, 0)
	if not glow then
		glow = button:CreateTexture(nil, "OVERLAY")
		glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow"); glow:SetBlendMode("ADD"); glow:SetAllPoints(button)
	end
	-- Native aura-slot visibility follows the actual proc (1269163), not
	-- talent selection or banked Shadow Techniques. No exported-region updates.
end
local function EnsureAncientArtsGlow()
	if InCombatLockdown() then return ancientArtsOverlay end
	local state = ancientArtsOverlay
	if not state then
		if not LoadAuraContainer() then return end
		local host = CreateFrame("Frame", nil, _G.BuffIconCooldownViewer or UIParent)
		host:EnableMouse(false); host:SetSize(1, 1); host:SetAlpha(0)
		local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		state = { host = host, container = container, enabled = false }; ancientArtsOverlay = state
		container:AddAuraSlot("betterui-ancient-arts", "HELPFUL", {
			candidateFilters = { includeSpellIDs = { [1269163] = true } }, initializeFrame = InitializeAncientArtsGlow,
		})
		container:SetUnit("player")
	end
	-- Prepare before the first combat proc creates/acquires its CDM icon.
	if not state.enabled then state.container:SetEnabled(true); state.host:Show(); state.enabled = true end
	return state
end
local function AttachAncientArtsGlow(item)
	local state = EnsureAncientArtsGlow()
	if not state then return end
	if not item then state.host:SetAlpha(0); return end
	local anchor = item.Bar and item.Icon and item.Icon.GetFrameLevel and item.Icon or item
	if not anchor or (anchor.IsForbidden and anchor:IsForbidden()) then state.host:SetAlpha(0); return end
	local level = anchor:GetFrameLevel()
	if IsSecret(level) or type(level) ~= "number" then state.host:SetAlpha(0); return end
	if InCombatLockdown() then
		for _, frame in ipairs({ state.host, anchor }) do
			if not frame.IsProtected then state.host:SetAlpha(0); return end
			local protected = frame:IsProtected()
			if IsSecret(protected) or protected then state.host:SetAlpha(0); return end
		end
	end
	if state.item ~= item or state.anchor ~= anchor then
		local square = NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected()
		local inset = square and (item.Bar and 1.5 or 2) or -2
		state.host:SetParent(anchor); state.host:ClearAllPoints()
		state.host:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
		state.host:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
		state.host:SetFrameLevel(level + 10)
		state.item, state.anchor = item, anchor
	end
	if not ancientArtsHookedItems[item] then
		ancientArtsHookedItems[item] = true
		if item.SetCooldownID then hooksecurefunc(item, "SetCooldownID", function(frame)
			if Feature._enabled and ancientArtsOverlay.item == frame and not IsAncientArtsItem(frame) then ancientArtsOverlay.host:SetAlpha(0) end
		end) end
		if item.ClearCooldownID then hooksecurefunc(item, "ClearCooldownID", function(frame)
			if Feature._enabled and ancientArtsOverlay.item == frame then ancientArtsOverlay.host:SetAlpha(0) end
		end) end
	end
	state.host:SetAlpha(1)
end

local function FindAncientArtsBarItem()
	local viewer = _G.BuffBarCooldownViewer
	local pool = viewer and viewer.itemFramePool
	if pool and pool.EnumerateActive then
		for item in pool:EnumerateActive() do if IsAncientArtsItem(item) then return item end end
	end
end

local function ScanCooldownManager()
	if not Feature._enabled then
		return
	end

	local decimalTimersEnabled = DecimalTimersEnabled()
	local reducedGlowEnabled = ReducedGlowEnabled()
	local trackedBarStylingEnabled = TrackedBarStylingEnabled()
	local windwalkerTweaksEnabled = WindwalkerTweaksEnabled()
	local hitComboTrackerEnabled = HitComboTrackerEnabled()
	local rollTheBonesTrackerEnabled = RollTheBonesTrackerEnabled()
	local opportunityGlowEnabled = OpportunityGlowEnabled()
	local ancientArtsGlowEnabled = AncientArtsGlowEnabled()
	local ancientArtsItem = ancientArtsGlowEnabled and FindAncientArtsBarItem()
	if ancientArtsGlowEnabled then EnsureAncientArtsGlow() else DetachAncientArtsGlow() end
	local opportunityBarItem = opportunityGlowEnabled and FindOpportunityBarItem()
	if not opportunityGlowEnabled then DetachOpportunityGlow() end
	if NS.RollTheBonesSound then NS.RollTheBonesSound:Refresh(rollTheBonesTrackerEnabled) end
	local powerInfusionTrackerEnabled = PowerInfusionTrackerEnabled()

	if not decimalTimersEnabled then
		RestoreCountdownThresholds()
	end

	if not reducedGlowEnabled then
		RestoreReducedGlows()
	end

	if trackedBarStylingEnabled then
		ScanTrackedBarViewer(_G.BuffBarCooldownViewer)
	else
		RestoreTrackedBarStyles()
	end

	if not windwalkerTweaksEnabled then
		DetachHotJSOverlay(hotjsOverlay)
	end

	if not hitComboTrackerEnabled then
		DetachAuraTracker(hitComboTracker)
	end
	if not rollTheBonesTrackerEnabled then DetachAuraTracker(rollTheBonesTracker) end

	if not powerInfusionTrackerEnabled then
		DetachAuraTracker(powerInfusionTracker)
	end

	if reducedGlowEnabled then
		InstallProcGlowHook()
		RefreshReducedGlows()
	end

	local viewer = _G.BuffIconCooldownViewer

	if hitComboTrackerEnabled then
		AttachHitComboTracker(viewer)
	end
	if rollTheBonesTrackerEnabled then AttachRollTheBonesTracker(viewer) end

	if powerInfusionTrackerEnabled then
		AttachPowerInfusionTracker(viewer)
	end

	local pool = viewer and viewer.itemFramePool

	if not pool or not pool.EnumerateActive then
		if opportunityBarItem then AttachOpportunityGlow(opportunityBarItem) else DetachOpportunityGlow() end
		if ancientArtsGlowEnabled then AttachAncientArtsGlow(ancientArtsItem) end
		return
	end

	-- Blizzard_AuraContainer is loaded lazily only for active Windwalker tweaks.
	if windwalkerTweaksEnabled and not hotjsOverlay and not InCombatLockdown() then
		CreateHotJSOverlay(viewer)
	end

	local activeHotJSItem
	local opportunityItem = opportunityBarItem
	local hotJSIdentityRestricted = false

	for item in pool:EnumerateActive() do
		if ancientArtsGlowEnabled and IsAncientArtsItem(item) then ancientArtsItem = item end
		if opportunityGlowEnabled and IsOpportunityItem(item) then opportunityItem = item end
		if item.Cooldown and decimalTimersEnabled then
			ApplyCountdownThreshold(item.Cooldown)
		end

		if windwalkerTweaksEnabled then
			local isHotJS = IsHeartOfJadeSerpentItem(item)

			if isHotJS == true then
				activeHotJSItem = item
			elseif isHotJS == nil then
				hotJSIdentityRestricted = true
			end
		end
	end
	if opportunityGlowEnabled then
		if opportunityItem then AttachOpportunityGlow(opportunityItem) else DetachOpportunityGlow() end
	end
	if ancientArtsGlowEnabled then AttachAncientArtsGlow(ancientArtsItem) end

	if windwalkerTweaksEnabled then
		if activeHotJSItem then
			AttachHotJSOverlay(activeHotJSItem)
		elseif not hotJSIdentityRestricted then
			DetachHotJSOverlay(hotjsOverlay)
		end
	end
end

local function QueueScan(retryInitialization)
	if not Feature._enabled then return end
	if Feature._scanQueued then
		if retryInitialization then Feature._scanRetryRequested = true end
		return
	end

	Feature._scanQueued = true
	Feature._scanRetryRequested = nil
	Feature._scanGeneration = (Feature._scanGeneration or 0) + 1

	local generation = Feature._scanGeneration
	-- Data-change callbacks and color edits already have live pooled frames.
	-- Keep delayed recovery for loading, specialization, and world transitions.
	local delays = retryInitialization and SCAN_RETRY_DELAYS or IMMEDIATE_SCAN_DELAYS
	local lastIndex = #delays

	for i = 1, lastIndex do
		local delay = delays[i]
		local isLast = i == lastIndex

		C_Timer.After(delay, function()
			if Feature._enabled and Feature._scanGeneration == generation then
				ScanCooldownManager()
			end

			if isLast and Feature._scanGeneration == generation then
				Feature._scanQueued = false
				if not retryInitialization and Feature._scanRetryRequested then
					QueueScan(true)
				else
					Feature._scanRetryRequested = nil
				end
			end
		end)
	end
end

function Feature:GetTrackedBarBuffs()
	local buffs = {}
	for spellID, name in pairs(self._trackedBarBuffs or {}) do
		local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spellID)
		if IsSecret(icon) then
			icon = nil
		end
		buffs[#buffs + 1] = {
			spellID = spellID,
			name = name,
			icon = icon,
		}
	end
	table.sort(buffs, function(left, right)
		return left.name < right.name
	end)
	return buffs
end

function Feature:GetTrackedBarColor(spellID)
	return GetTrackedBarColor(spellID)
end

function Feature:SetTrackedBarColor(spellID, red, green, blue)
	spellID = tonumber(spellID)
	red, green, blue = tonumber(red), tonumber(green), tonumber(blue)
	if not spellID or not red or not green or not blue then
		return
	end
	_G.BetterUIDB = _G.BetterUIDB or {}
	_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides =
		type(_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides) == "table"
		and _G.BetterUIDB.cooldownManagerTrackedBarColorOverrides
		or {}
	_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides[tostring(spellID)] = {
		mode = "custom",
		r = math.max(0, math.min(1, red)),
		g = math.max(0, math.min(1, green)),
		b = math.max(0, math.min(1, blue)),
	}
	NS.DB = _G.BetterUIDB
	QueueScan()
end

function Feature:UseTrackedBarClassColor(spellID)
	spellID = tonumber(spellID)
	if not spellID then
		return
	end
	_G.BetterUIDB = _G.BetterUIDB or {}
	_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides =
		type(_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides) == "table"
		and _G.BetterUIDB.cooldownManagerTrackedBarColorOverrides
		or {}
	_G.BetterUIDB.cooldownManagerTrackedBarColorOverrides[tostring(spellID)] = { mode = "class" }
	NS.DB = _G.BetterUIDB
	QueueScan()
end

function Feature:ClearTrackedBarColor(spellID)
	local overrides = GetDB().cooldownManagerTrackedBarColorOverrides
	if type(overrides) == "table" then
		overrides[tostring(spellID)] = nil
	end
	QueueScan()
end

local function OnCooldownViewerDataChanged()
	if Feature._enabled then
		-- Blizzard uses this exact callback to rebind pooled item frames after
		-- a tracked-buff reorder. Scan on the next tick, after its synchronous
		-- RefreshData/RefreshLayout work has completed.
		QueueScan()
	end
end

if NS.RegisterPerformanceProbe then
	NS.RegisterPerformanceProbe("CDM scan", function() return ScanCooldownManager end, function(fn) ScanCooldownManager = fn end)
	NS.RegisterPerformanceProbe("RTB attachment", function() return AttachRollTheBonesTracker end, function(fn) AttachRollTheBonesTracker = fn end)
	NS.RegisterPerformanceProbe("Opportunity attachment", function() return AttachOpportunityGlow end, function(fn) AttachOpportunityGlow = fn end)
	NS.RegisterPerformanceProbe("CDM proc styling", function() return RefreshReducedGlows end, function(fn) RefreshReducedGlows = fn end)
	NS.RegisterPerformanceProbe("Bloodlust refresh", function() return RefreshBloodlustTracker end, function(fn) RefreshBloodlustTracker = fn end)
	NS.RegisterPerformanceProbe("Battle res refresh", function() return RefreshBattleResTracker end, function(fn) RefreshBattleResTracker = fn end)
end

EventRegistry:RegisterCallback("CooldownViewerSettings.OnDataChanged", OnCooldownViewerDataChanged, eventFrame)

editModeRefreshDriver:SetScript("OnUpdate", function(self, elapsed)
	if not Feature._enabled then
		self:Hide()
		return
	end

	if
		not DecimalTimersEnabled()
		and not ReducedGlowEnabled()
		and not TrackedBarStylingEnabled()
		and not WindwalkerTweaksEnabled()
		and not HitComboTrackerEnabled()
		and not RollTheBonesTrackerEnabled()
		and not OpportunityGlowEnabled()
		and not AncientArtsGlowEnabled()
		and not PowerInfusionTrackerEnabled()
	then
		self:Hide()
		return
	end

	local refreshUntil = Feature._editModeRefreshUntil

	if not refreshUntil or GetTime() >= refreshUntil then
		Feature._editModeRefreshUntil = nil
		Feature._editModeRefreshElapsed = 0
		self:Hide()
		return
	end

	Feature._editModeRefreshElapsed = (Feature._editModeRefreshElapsed or 0) + elapsed

	if Feature._editModeRefreshElapsed < EDIT_MODE_REFRESH_INTERVAL then
		return
	end

	Feature._editModeRefreshElapsed = 0

	-- Blizzard may reconfigure pooled Cooldown items for several frames after
	-- an Edit Mode resize. Re-run the canonical scan so frame rebinding,
	-- decimal thresholds and native-timer suppression stay in sync.
	ScanCooldownManager()
end)

function Feature:Enable()
	if ReducedGlowEnabled() then InstallProcGlowHook() end
	if self._enabled then
		QueueScan(true)
		return
	end

	self._enabled = true
	QueueScan(true)
end

function Feature:Disable()
	DetachAncientArtsGlow()
	DetachOpportunityGlow()
	if NS.RollTheBonesSound then NS.RollTheBonesSound:Refresh(false); NS.RollTheBonesSound:StopPreview() end
	if not self._enabled then
		return
	end

	self._enabled = false
	self._scanQueued = false
	self._scanRetryRequested = nil
	self._glowRefreshQueued = false
	self._scanGeneration = (self._scanGeneration or 0) + 1
	self._editModeRefreshUntil = nil
	self._editModeRefreshElapsed = 0
	editModeRefreshDriver:Hide()

	RestoreCountdownThresholds()
	RestoreReducedGlows()
	RestoreTrackedBarStyles()
	DetachHotJSOverlay(hotjsOverlay)
	DetachAuraTracker(hitComboTracker)
	DetachAuraTracker(rollTheBonesTracker)
	DetachAuraTracker(powerInfusionTracker)
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("COOLDOWN_VIEWER_DATA_LOADED")
eventFrame:RegisterEvent("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED")
eventFrame:RegisterEvent("COOLDOWN_VIEWER_TABLE_HOTFIXED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("TRAIT_CONFIG_UPDATED")
eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
eventFrame:RegisterUnitEvent("UNIT_AURA", "player")
eventFrame:RegisterEvent("SPELL_UPDATE_CHARGES")
eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
eventFrame:RegisterEvent("ENCOUNTER_START")
eventFrame:RegisterEvent("ENCOUNTER_END")
eventFrame:RegisterEvent("CHALLENGE_MODE_START")
eventFrame:RegisterEvent("CHALLENGE_MODE_COMPLETED")

function Feature:DebugProcGlow() DebugProcGlow() end

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		PulseRollTheBones(arg1, arg2, arg3)
		return
	end
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON_NAME and arg1 ~= "Blizzard_CooldownViewer" and arg1 ~= AURA_CONTAINER_ADDON then
			return
		end
	end

	if event == "UNIT_AURA" then
		if GeneralUtility._enabled then RefreshBloodlustTracker() end
		return
	end

	if event == "SPELL_UPDATE_CHARGES" or event == "SPELL_UPDATE_COOLDOWN" then
		if GeneralUtility._enabled then RefreshBattleResTracker() end
		return
	end
	if GeneralUtility._enabled then
		if event == "ENCOUNTER_START" or event == "ENCOUNTER_END"
			or event == "CHALLENGE_MODE_START" or event == "CHALLENGE_MODE_COMPLETED" then
			RefreshBattleResTracker()
		elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" or event == "ADDON_LOADED" then
			RefreshGeneralUtility()
		end
	end

	if not Feature._enabled then
		if event == "PLAYER_REGEN_ENABLED" then DetachAncientArtsGlow() end
		return
	end

	if event == "PLAYER_SPECIALIZATION_CHANGED" and not IsSecret(arg1) and arg1 and arg1 ~= "player" then
		return
	end

	if event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
		if ReducedGlowEnabled() then
			local hooked, newlyInstalled = InstallProcGlowHook()
			-- Normally the exact alert is styled synchronously by ShowAlert.
			-- Keep one deferred fallback for late manager loading or older UI.
			if not hooked or newlyInstalled then QueueGlowRefresh() end
		end

		return
	end

	if event == "EDIT_MODE_LAYOUTS_UPDATED" then
		QueueScan()
		ArmEditModeRefresh()
		return
	end

	QueueScan(true)
end)
