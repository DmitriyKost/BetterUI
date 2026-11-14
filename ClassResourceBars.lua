-- Shared segmented Personal Resource Display engine. Resource adapters keep
-- class-specific behavior small while Blizzard remains the data owner.

local _, NS = ...

NS.Features = NS.Features or {}

local PRD_ADDON = "Blizzard_PersonalResourceDisplay"
local WINDWALKER_SPEC_ID = 269
local DEFAULT_WIDTH = 200
local DEFAULT_HEIGHT = 14
local DEFAULT_SPACING = 2

local function PublicNumber(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return type(value) == "number" and value or nil
end

local function IsClass(class, specID)
	if UnitClassBase("player") ~= class then return false end
	if not specID then return true end
	local spec = GetSpecialization()
	return spec and GetSpecializationInfo(spec) == specID
end

local resources = {
	{
		featureName = "ChiBar",
		enableKey = "enableChiBar",
		powerType = Enum.PowerType.Chi,
		powerToken = "CHI",
		maxSegments = 6,
		activeColor = { 0.07, 0.58, 0.62, 1 },
		emptyColor = { 0.06, 0.06, 0.06, 0.9 },
		isApplicable = function()
			if UnitClassBase("player") ~= "MONK" then return false end
			local specialization = GetSpecialization()
			return specialization and GetSpecializationInfo(specialization) == WINDWALKER_SPEC_ID
		end,
	},
	{
		featureName = "ComboPointBar",
		enableKey = "enableComboPointBar",
		powerType = Enum.PowerType.ComboPoints,
		powerToken = "COMBO_POINTS",
		maxSegments = 9,
		activeColor = { 0.82, 0.06, 0.08, 1 },
		chargedColor = { 0.08, 0.42, 0.9, 1 },
		emptyColor = { 0.06, 0.06, 0.06, 0.9 },
		usesChargedPoints = true,
		usesFrequentPower = true,
		usesDisplayPower = true,
		isApplicable = function()
			local class = UnitClassBase("player")
			return class == "ROGUE" or class == "DRUID"
		end,
	},
}

for _, adapter in ipairs({
	{ class = "PALADIN", token = "HOLY_POWER", power = Enum.PowerType.HolyPower,
		maximum = 5, color = { 0.85, 0.65, 0.12, 1 } },
	{ class = "MAGE", spec = 62, token = "ARCANE_CHARGES", power = Enum.PowerType.ArcaneCharges,
		maximum = 4, color = { 0.35, 0.55, 0.95, 1 } },
	{ class = "WARLOCK", token = "SOUL_SHARDS", power = Enum.PowerType.SoulShards,
		maximum = 5, color = { 0.55, 0.28, 0.8, 1 }, kind = "shards" },
	{ class = "DEATHKNIGHT", token = "RUNES", power = Enum.PowerType.Runes,
		maximum = 6, color = { 0.25, 0.65, 0.85, 1 }, kind = "runes", recharge = true },
	{ class = "EVOKER", token = "ESSENCE", power = Enum.PowerType.Essence,
		maximum = 6, color = { 0.2, 0.7, 0.55, 1 }, kind = "essence", recharge = true },
}) do
	local config = adapter
	resources[#resources + 1] = {
		featureName = "ClassResourceBar", enableKey = "enableClassResourceBar",
		powerType = config.power,
		powerToken = config.token, maxSegments = config.maximum,
		activeColor = config.color, emptyColor = { 0.06, 0.06, 0.06, 0.9 },
		kind = config.kind, recharge = config.recharge,
		isApplicable = function() return IsClass(config.class, config.spec) end,
	}
end

local hookedFrames = setmetatable({}, { __mode = "k" })
local retryTicker
local retryTries = 0
local fallbackRefreshQueued = false
local driver = CreateFrame("Frame")
local ApplyAllDesiredStates
local SyncDriverEvents
local ArmRecharge

local function Clamp(value, minimum, maximum, fallback)
	value = tonumber(value) or fallback
	return math.max(minimum, math.min(maximum, value))
end

local function IsAccessible(frame)
	return frame and (not frame.IsForbidden or not frame:IsForbidden())
end

local function GetAppearance()
	local db = _G.BetterUIDB or NS.DB or {}
	return Clamp(db.segmentedResourceBarWidth, 100, 400, DEFAULT_WIDTH),
		Clamp(db.segmentedResourceBarHeight, 6, 30, DEFAULT_HEIGHT),
		Clamp(db.segmentedResourceBarSpacing, 0, 8, DEFAULT_SPACING)
end

local function LoadPersonalResourceDisplay()
	if _G.PersonalResourceDisplayFrame then return true end
	if InCombatLockdown() or not C_AddOns or not C_AddOns.LoadAddOn then return false end
	pcall(C_AddOns.LoadAddOn, PRD_ADDON)
	return _G.PersonalResourceDisplayFrame ~= nil
end

local function CreateSegment(display, chargedColor)
	local segment = CreateFrame("StatusBar", nil, display)
	segment:SetMinMaxValues(0, 1)
	segment:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")
	segment:GetStatusBarTexture():SetDrawLayer("ARTWORK", 0)
	segment.Background = segment:CreateTexture(nil, "BACKGROUND")
	segment.Background:SetAllPoints(segment)
	segment.Edges = {}
	for i = 1, 4 do
		local edge = segment:CreateTexture(nil, "OVERLAY", nil, 1)
		edge:SetColorTexture(0, 0, 0, 1)
		segment.Edges[i] = edge
	end
	segment.Edges[1]:SetPoint("TOPLEFT")
	segment.Edges[1]:SetPoint("TOPRIGHT")
	segment.Edges[1]:SetHeight(2)
	segment.Edges[2]:SetPoint("BOTTOMLEFT")
	segment.Edges[2]:SetPoint("BOTTOMRIGHT")
	segment.Edges[2]:SetHeight(2)
	segment.Edges[3]:SetPoint("TOPLEFT")
	segment.Edges[3]:SetPoint("BOTTOMLEFT")
	segment.Edges[3]:SetWidth(2)
	segment.Edges[4]:SetPoint("TOPRIGHT")
	segment.Edges[4]:SetPoint("BOTTOMRIGHT")
	segment.Edges[4]:SetWidth(2)
	if chargedColor then
		local highlight = CreateFrame("Frame", nil, segment)
		highlight:SetAllPoints(segment)
		highlight.Edges = {}
		for i = 1, 4 do
			local edge = highlight:CreateTexture(nil, "OVERLAY", nil, 2)
			edge:SetColorTexture(unpack(chargedColor))
			highlight.Edges[i] = edge
		end
		highlight.Edges[1]:SetPoint("TOPLEFT", 2, -2)
		highlight.Edges[1]:SetPoint("TOPRIGHT", -2, -2)
		highlight.Edges[1]:SetHeight(1)
		highlight.Edges[2]:SetPoint("BOTTOMLEFT", 2, 2)
		highlight.Edges[2]:SetPoint("BOTTOMRIGHT", -2, 2)
		highlight.Edges[2]:SetHeight(1)
		highlight.Edges[3]:SetPoint("TOPLEFT", 2, -2)
		highlight.Edges[3]:SetPoint("BOTTOMLEFT", 2, 2)
		highlight.Edges[3]:SetWidth(1)
		highlight.Edges[4]:SetPoint("TOPRIGHT", -2, -2)
		highlight.Edges[4]:SetPoint("BOTTOMRIGHT", -2, 2)
		highlight.Edges[4]:SetWidth(1)
		highlight:Hide()
		segment.ChargedHighlight = highlight
	end
	return segment
end

local function EnsureDisplay(resource, nativeFrame)
	local personalResourceDisplay = _G.PersonalResourceDisplayFrame
	if not personalResourceDisplay then return nil end
	local state = resource.state
	if not state.display then
		if NS.BarAppearance then
			local class = UnitClassBase("player")
			resource.activeColor = NS.BarAppearance:Color(class .. "_" .. resource.powerToken, resource.activeColor)
			if resource.chargedColor then resource.chargedColor = NS.BarAppearance:Color(class .. "_CHARGED_POINTS", resource.chargedColor) end
		end
		state.display = CreateFrame("Frame", nil, personalResourceDisplay)
		state.segments = {}
		state.fractions, state.colors = {}, {}
		for i = 1, resource.maxSegments do
			state.segments[i] = CreateSegment(state.display, resource.chargedColor)
			state.segments[i].Background:SetColorTexture(unpack(resource.emptyColor))
			if resource.kind == "runes" then
				local texture = state.segments[i]:GetStatusBarTexture()
				texture:SetSnapToPixelGrid(false)
				texture:SetTexelSnappingBias(0)
			end
		end
	end
	state.display:SetFrameStrata(nativeFrame:GetFrameStrata())
	state.display:SetFrameLevel(nativeFrame:GetFrameLevel() + 5)
	return state.display
end

local function LayoutSegments(resource, maxPoints)
	local state = resource.state
	local display = state.display
	if not display then return end
	local width, height, spacing = GetAppearance()
	local monkLayout = NS.GetMonkResourceLayout and NS.GetMonkResourceLayout()
	local layoutAnchor = monkLayout and monkLayout.host or _G.PersonalResourceDisplayFrame
	local aboveEnergy = false -- Energy is a sibling below this stable anchor.
	if state.width == width and state.height == height and state.spacing == spacing
		and state.maxPoints == maxPoints and state.aboveEnergy == aboveEnergy and state.layoutAnchor == layoutAnchor then return end
	if InCombatLockdown() and display.IsProtected and display:IsProtected() then driver._pendingApply = true; return end
	state.width, state.height, state.spacing, state.maxPoints = width, height, spacing, maxPoints
	state.aboveEnergy = aboveEnergy
	state.layoutAnchor = layoutAnchor
	display:SetSize(width, height)
	display:ClearAllPoints()
	if monkLayout then display:SetPoint("TOP", layoutAnchor, "TOP", 0, 0)
	else display:SetPoint("BOTTOM", _G.PersonalResourceDisplayFrame, aboveEnergy and "TOP" or "BOTTOM", 0, aboveEnergy and 4 or 0) end
	if NS.QueuePRDEnergyLayout then NS.QueuePRDEnergyLayout() end
	maxPoints = math.max(1, math.min(resource.maxSegments, maxPoints))
	local visualWidth = width + 2
	local visualHeight = height + 2
	local segmentWidth = (visualWidth - spacing * (maxPoints - 1)) / maxPoints
	for i = 1, resource.maxSegments do
		local segment = state.segments[i]
		if i <= maxPoints then
			segment:ClearAllPoints()
			segment:SetPoint("TOPLEFT", display, "TOPLEFT", -1 + (i - 1) * (segmentWidth + spacing), 1)
			segment:SetSize(segmentWidth, visualHeight)
			segment:Show()
		else
			segment:Hide()
		end
	end
end

local function ReadPower(resource)
	-- Runes are six independent cooldowns, not a conventional power pool.
	-- UnitPower's aggregate count must not gate their recharge animation.
	if resource.kind == "runes" then return 0, resource.maxSegments end
	local maximum = PublicNumber(UnitPowerMax("player", resource.powerType))
	local current = PublicNumber(UnitPower("player", resource.powerType))
	if not maximum or not current then return nil end
	if resource.kind == "shards" and IsClass("WARLOCK", 267) then
		local raw = PublicNumber(UnitPower("player", resource.powerType, true))
		local modifier = PublicNumber(UnitPowerDisplayMod(resource.powerType))
		if not raw or not modifier or modifier <= 0 then return nil end
		current = raw / modifier
	elseif resource.kind == "essence" and current < maximum then
		local partial = PublicNumber(UnitPartialPower("player", resource.powerType))
		if not partial then return nil end
		current = current + math.max(0, math.min(1, partial / 1000))
	end
	return current, maximum
end

local function RestorePlayerRunes(resource)
	local state = resource.state
	if state.playerRunes and state.playerRuneAlpha ~= nil then
		if not IsAccessible(state.playerRunes) then return false end
		state.playerRunes:SetAlpha(state.playerRuneAlpha)
	end
	state.playerRunes, state.playerRuneAlpha = nil, nil
	return true
end

local function SuppressPlayerRunes(resource)
	if resource.kind ~= "runes" then return end
	local state, runes = resource.state, _G.RuneFrame
	if not IsAccessible(runes) or runes == state.nativeFrame then return end
	if state.playerRunes ~= runes then
		if not RestorePlayerRunes(resource) then return end
		local alpha = PublicNumber(runes:GetAlpha())
		if alpha == nil then return end
		state.playerRunes, state.playerRuneAlpha = runes, alpha
	end
	-- Do not touch the player frame's unit bindings, layout, or update scripts.
	if PublicNumber(runes:GetAlpha()) ~= 0 then runes:SetAlpha(0) end
end

local function UseNativeFallback(resource)
	local state = resource.state
	state.nativeFallback = true
	state.recharging = false
	if state.display then state.display:Hide() end
	if IsAccessible(state.nativeFrame) then state.nativeFrame:SetAlpha(state.nativeAlpha or 1) end
	if IsAccessible(state.nativeContainer) then state.nativeContainer:SetAlpha(state.nativeContainerAlpha or 1) end
	RestorePlayerRunes(resource)
end

local function GetChargedPoints(resource)
	if not resource.usesChargedPoints or UnitClassBase("player") ~= "ROGUE"
		or type(GetUnitChargedPowerPoints) ~= "function" then return nil, true end
	local points = GetUnitChargedPowerPoints("player")
	if issecretvalue and issecretvalue(points) then return nil, false end
	-- Public nil means the Rogue currently has no supercharged slots.
	if points == nil then return nil, true end
	if type(points) ~= "table" then return nil, false end
	local charged = {}
	for _, pointIndex in ipairs(points) do
		if scrubsecretvalues then
			pointIndex = scrubsecretvalues(pointIndex)
		elseif issecretvalue and issecretvalue(pointIndex) then
			return nil, false
		end
		pointIndex = tonumber(pointIndex)
		if not pointIndex then return nil, false end
		if pointIndex and pointIndex >= 1 and pointIndex <= resource.maxSegments then
			charged[pointIndex] = true
		end
	end
	return charged, true
end

local function UpdateDisplay(resource)
	local feature = resource.feature
	local state = resource.state
	if not feature._enabled or not state.styled or not resource.isApplicable() then return end
	if not IsAccessible(state.nativeFrame) or not state.display then
		if state.display then state.display:Hide() end
		return
	end
	local current, maximum = ReadPower(resource)
	if current == nil or maximum == nil or maximum <= 0 then
		UseNativeFallback(resource)
		return
	end

	LayoutSegments(resource, maximum)
	state.display:SetShown(state.nativeFrame:IsShown())
	local charged, chargedSafe = GetChargedPoints(resource)
	if resource.usesChargedPoints and not chargedSafe then
		UseNativeFallback(resource)
		return
	end
	state.recharging = resource.recharge and resource.kind ~= "runes" and current < maximum
	for i = 1, resource.maxSegments do
		local fraction = math.max(0, math.min(1, current - i + 1))
		if resource.kind == "runes" then
			local indices = state.nativeFrame.runeIndices
			if issecretvalue and issecretvalue(indices) then UseNativeFallback(resource); return end
			local index = i
			if indices then index = PublicNumber(indices[i]) end
			if not index then UseNativeFallback(resource); return end
			local start, duration, ready = GetRuneCooldown(index)
			if (issecretvalue and issecretvalue(ready)) or type(ready) ~= "boolean" then
				UseNativeFallback(resource); return
			end
			if ready then
				fraction = 1
			else
				if issecretvalue and (issecretvalue(start) or issecretvalue(duration)) then
					UseNativeFallback(resource); return
				end
				start, duration = PublicNumber(start), PublicNumber(duration)
				state.recharging = true
				-- Depleted runes may wait for an active recharge slot. Keep them
				-- empty until a start time exists; keep sampling until ready.
				fraction = start and duration and duration > 0 and start > 0
					and math.max(0, math.min(1, (GetTime() - start) / duration)) or 0
			end
		end
		local color = resource.activeColor
		local chargedSlot = charged and charged[i]
		local chargedFilled = chargedSlot and fraction > 0
		if chargedFilled then color = resource.chargedColor end
		local highlight = state.segments[i].ChargedHighlight
		if highlight and state.segments[i].chargedHighlighted ~= (chargedSlot and not chargedFilled) then
			state.segments[i].chargedHighlighted = chargedSlot and not chargedFilled or false
			highlight:SetShown(state.segments[i].chargedHighlighted)
		end
		if state.colors[i] ~= color then
			state.colors[i] = color
			state.segments[i]:SetStatusBarColor(unpack(color))
		end
		if state.fractions[i] ~= fraction then
			state.fractions[i] = fraction
			state.segments[i]:SetValue(fraction)
		end
	end
	state.nativeFallback = nil
	if state.nativeFrame:GetAlpha() ~= 0 then state.nativeFrame:SetAlpha(0) end
	if IsAccessible(state.nativeContainer) and state.nativeContainer:GetAlpha() ~= 0 then
		state.nativeContainer:SetAlpha(0)
	end
	SuppressPlayerRunes(resource)
	if ArmRecharge then ArmRecharge() end
end

local function InstallHooks(resource, nativeFrame)
	local hooked = hookedFrames[nativeFrame]
	if not hooked then
		hooked = {}
		hookedFrames[nativeFrame] = hooked
	end
	if hooked[resource] then return end
	hooked[resource] = true
	for _, method in ipairs({ "UpdatePower", "UpdateMaxPower", "UpdateRunes" }) do
		if type(nativeFrame[method]) == "function" then
			hooksecurefunc(nativeFrame, method, function() UpdateDisplay(resource) end)
		end
	end
	if resource.usesChargedPoints and nativeFrame.UpdateChargedPowerPoints then
		hooksecurefunc(nativeFrame, "UpdateChargedPowerPoints", function() UpdateDisplay(resource) end)
	end
	nativeFrame:HookScript("OnShow", function() UpdateDisplay(resource) end)
	nativeFrame:HookScript("OnHide", function()
		if resource.state.display then resource.state.display:Hide() end
	end)
end

local function Restore(resource)
	local state = resource.state
	if state.display then state.display:Hide() end
	if (state.nativeFrame and not IsAccessible(state.nativeFrame))
		or (state.nativeContainer and not IsAccessible(state.nativeContainer)) then return false end
	if not RestorePlayerRunes(resource) then return false end
	if state.nativeFrame and state.nativeAlpha ~= nil then state.nativeFrame:SetAlpha(state.nativeAlpha) end
	if state.nativeContainer and state.nativeContainerAlpha ~= nil then
		state.nativeContainer:SetAlpha(state.nativeContainerAlpha)
	end
	state.styled = false
	state.nativeFallback = nil
	state.recharging = false
	state.rechargeElapsed = nil
	state.nativeFrame = nil
	state.nativeAlpha = nil
	state.nativeContainer = nil
	state.nativeContainerAlpha = nil
	return true
end

local function TryAttach(resource)
	if NS.EnsurePersonalResourceDisplay and not NS.EnsurePersonalResourceDisplay({ classInfo = true }) then
		return false
	end
	if not LoadPersonalResourceDisplay() then return false end
	local personalResourceDisplay = _G.PersonalResourceDisplayFrame
	local nativeFrame = personalResourceDisplay and personalResourceDisplay.classFrame
	if not IsAccessible(nativeFrame) then return false end
	local state = resource.state
	if state.styled and state.nativeFrame == nativeFrame and IsAccessible(state.nativeContainer) then
		EnsureDisplay(resource, nativeFrame)
		UpdateDisplay(resource)
		return true
	end
	if not Restore(resource) then return false end
	state.nativeFrame = nativeFrame
	state.nativeAlpha = nativeFrame:GetAlpha()
	state.nativeContainer = personalResourceDisplay.ClassFrameContainer
	if state.nativeContainer and not IsAccessible(state.nativeContainer) then
		state.nativeFrame, state.nativeAlpha, state.nativeContainer = nil, nil, nil
		return false
	end
	state.nativeContainerAlpha = state.nativeContainer and state.nativeContainer:GetAlpha()
	state.styled = true
	EnsureDisplay(resource, nativeFrame)
	nativeFrame:SetAlpha(0)
	if state.nativeContainer then state.nativeContainer:SetAlpha(0) end
	InstallHooks(resource, nativeFrame)
	UpdateDisplay(resource)
	return true
end

local function CancelRetry()
	if retryTicker then retryTicker:Cancel(); retryTicker = nil end
	retryTries = 0
end

local function StartRetry()
	if retryTicker then return end
	retryTries = 0
	retryTicker = C_Timer.NewTicker(0.25, function()
		if InCombatLockdown() then CancelRetry(); driver._pendingApply = true; return end
		retryTries = retryTries + 1
		ApplyAllDesiredStates()
		if retryTries >= 40 then CancelRetry() end
	end)
end

local function AnyFeatureEnabled()
	for _, resource in ipairs(resources) do
		if resource.feature._enabled then return true end
	end
	return false
end

local function AnyApplicableFeatureEnabled()
	for _, resource in ipairs(resources) do
		if resource.feature._enabled and resource.isApplicable() then return true end
	end
	return false
end

local function RechargeUpdate(_, elapsed)
	local active = false
	for _, resource in ipairs(resources) do
		local state = resource.state
		if resource.feature._enabled and state.styled and state.recharging
			and state.display and state.display:IsVisible() then
			-- Runes interpolate every rendered frame; Essence retains its 20 Hz
			-- sampling. Neither runs while hidden or fully replenished.
			local interval = resource.kind == "runes" and 0 or 0.05
			state.rechargeElapsed = (state.rechargeElapsed or 0) + elapsed
			if state.rechargeElapsed >= interval then
				state.rechargeElapsed = 0
				UpdateDisplay(resource)
			end
			active = state.recharging or active
		end
	end
	if not active then driver:SetScript("OnUpdate", nil) end
end

ArmRecharge = function()
	for _, resource in ipairs(resources) do
		if resource.feature._enabled and resource.state.recharging then
			driver:SetScript("OnUpdate", RechargeUpdate)
			return
		end
	end
	driver:SetScript("OnUpdate", nil)
end

SyncDriverEvents = function()
	driver:UnregisterAllEvents()
	if AnyFeatureEnabled() then
		driver:RegisterEvent("PLAYER_ENTERING_WORLD")
		driver:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		driver:RegisterEvent("PLAYER_TALENT_UPDATE")
		driver:RegisterEvent("PLAYER_REGEN_ENABLED")
		driver:RegisterEvent("PLAYER_REGEN_DISABLED")
		if AnyApplicableFeatureEnabled() then
			driver:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
			driver:RegisterUnitEvent("UNIT_MAXPOWER", "player")
			for _, resource in ipairs(resources) do
				if resource.feature._enabled and resource.isApplicable() then
					if resource.usesFrequentPower then driver:RegisterUnitEvent("UNIT_POWER_FREQUENT", "player") end
					if resource.usesDisplayPower then driver:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player") end
					if resource.usesChargedPoints then driver:RegisterUnitEvent("UNIT_POWER_POINT_CHARGE", "player") end
				end
			end
		end
	elseif driver._pendingApply then
		driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
end

ApplyAllDesiredStates = function()
	if InCombatLockdown() then
		CancelRetry()
		driver._pendingApply = true
		SyncDriverEvents()
		return
	end
	driver._pendingApply = false
	local complete = true
	for _, resource in ipairs(resources) do
		if resource.feature._enabled and resource.isApplicable() then
			if not TryAttach(resource) then complete = false end
		elseif not Restore(resource) then
			complete = false
		end
	end
	if complete then CancelRetry() else StartRetry() end
	SyncDriverEvents()
	ArmRecharge()
end

local function ShouldUpdateForPowerEvent(resource, event, powerType)
	if event == "UNIT_POWER_FREQUENT" and not resource.usesFrequentPower then return false end
	if issecretvalue and issecretvalue(powerType) then return true end
	return powerType == nil or powerType == resource.powerToken
end

for _, resourceConfig in ipairs(resources) do
	local resource = resourceConfig
	resource.state = { styled = false }
	local feature = NS.Features[resource.featureName] or {}
	NS.Features[resource.featureName] = feature
	resource.feature = feature
	function feature:IsEnabled()
		return self._enabled == true
	end
	function feature:Enable()
		self._enabled = true
		ApplyAllDesiredStates()
	end
	function feature:Disable()
		if not self._enabled then return end
		self._enabled = false
		ApplyAllDesiredStates()
	end
end

function NS.GetSegmentedResourceDisplay()
	for _, resource in ipairs(resources) do
		if resource.feature and resource.feature._enabled and resource.isApplicable() and resource.state.styled then
			return resource.state.display
		end
	end
end
function NS.RefreshSegmentedResourceLayout()
	for _, resource in ipairs(resources) do
		if resource.feature and resource.feature._enabled and resource.isApplicable()
			and resource.state.styled and resource.state.maxPoints then LayoutSegments(resource, resource.state.maxPoints) end
	end
end

driver:SetScript("OnEvent", function(_, event, _, powerType)
	if event == "PLAYER_REGEN_DISABLED" then
		if retryTicker then CancelRetry(); driver._pendingApply = true end
		return
	end
	if event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" then
		for _, resource in ipairs(resources) do
			if resource.feature._enabled and resource.isApplicable()
				and ShouldUpdateForPowerEvent(resource, event, powerType) then UpdateDisplay(resource) end
		end
		return
	end
	if event == "UNIT_POWER_POINT_CHARGE" then
		for _, resource in ipairs(resources) do
			if resource.usesChargedPoints and resource.feature._enabled and resource.isApplicable() then
				UpdateDisplay(resource)
			end
		end
		return
	end
	if event == "PLAYER_REGEN_ENABLED" and not driver._pendingApply then
		for _, resource in ipairs(resources) do
			if resource.feature._enabled and resource.state.nativeFallback and resource.isApplicable() then
				if fallbackRefreshQueued then return end
				fallbackRefreshQueued = true
				-- Let Blizzard finish its combat/restriction transition first.
				C_Timer.After(0, function()
					fallbackRefreshQueued = false
					if InCombatLockdown() then return end
					for _, candidate in ipairs(resources) do
						if candidate.feature._enabled and candidate.state.nativeFallback and candidate.isApplicable() then
							UpdateDisplay(candidate)
						end
					end
				end)
				return
			end
		end
		return
	end
	ApplyAllDesiredStates()
end)

if NS.OnSettingChanged then
	NS.OnSettingChanged(function()
		local db = _G.BetterUIDB or NS.DB
		if not db then return end
		local seen, active = {}, false
		for _, resource in ipairs(resources) do
			local feature = resource.feature
			if not seen[feature] then
				seen[feature] = true
				active = feature._enabled or db[resource.enableKey] or active
				feature._enabled = db[resource.enableKey] and true or false
			end
		end
		if active or driver._pendingApply then ApplyAllDesiredStates() end
	end)
end
