-- Replaces Windwalker's circular Personal Resource Display Chi points with an
-- addon-owned segmented bar while leaving Blizzard's resource frame active.

local _, NS = ...

NS.Features = NS.Features or {}
NS.Features.ChiBar = NS.Features.ChiBar or {}
local Feature = NS.Features.ChiBar

local PRD_ADDON = "Blizzard_PersonalResourceDisplay"
local WINDWALKER_SPEC_ID = 269
local MAX_SEGMENTS = 6
local DEFAULT_WIDTH = 200
local DEFAULT_HEIGHT = 14
local DEFAULT_SPACING = 2
local CHI_COLORS = {
	activeFill = { 0.07, 0.58, 0.62, 1 },
	emptyFill = { 0.06, 0.06, 0.06, 0.9 },
}

local state = {
	styled = false,
}

local hookedFrames = setmetatable({}, { __mode = "k" })
local retryTicker
local retryTries = 0

local function Clamp(value, minimum, maximum, fallback)
	value = tonumber(value) or fallback
	return math.max(minimum, math.min(maximum, value))
end

local function GetAppearance()
	local db = _G.BetterUIDB or NS.DB or {}
	local width = Clamp(db.chiBarWidth, 100, 400, DEFAULT_WIDTH)
	local height = Clamp(db.chiBarHeight, 6, 30, DEFAULT_HEIGHT)
	local spacing = Clamp(db.chiBarSpacing, 0, 8, DEFAULT_SPACING)
	return width, height, spacing
end

local function IsWindwalker()
	if UnitClassBase("player") ~= "MONK" then
		return false
	end

	local specialization = GetSpecialization()
	return specialization and GetSpecializationInfo(specialization) == WINDWALKER_SPEC_ID
end

local function LoadPersonalResourceDisplay()
	if _G.PersonalResourceDisplayFrame then
		return true
	end

	if InCombatLockdown() or not C_AddOns or not C_AddOns.LoadAddOn then
		return false
	end

	pcall(C_AddOns.LoadAddOn, PRD_ADDON)
	return _G.PersonalResourceDisplayFrame ~= nil
end

local function GetNativeChiFrame()
	local personalResourceDisplay = _G.PersonalResourceDisplayFrame
	return personalResourceDisplay and personalResourceDisplay.classFrame
end

local function IsAccessible(frame)
	return frame and (not frame.IsForbidden or not frame:IsForbidden())
end

local function CancelRetry()
	if retryTicker then
		retryTicker:Cancel()
		retryTicker = nil
	end

	retryTries = 0
end

local function CreateSegment(display)
	local segment = CreateFrame("Frame", nil, display)

	segment.Background = segment:CreateTexture(nil, "BACKGROUND")
	segment.Background:SetAllPoints(segment)

	segment.Accents = {}
	for i = 1, 4 do
		segment.Accents[i] = segment:CreateTexture(nil, "ARTWORK", nil, 1)
	end

	segment.Accents[1]:SetPoint("TOPLEFT", segment, "TOPLEFT", 0, 0)
	segment.Accents[1]:SetPoint("TOPRIGHT", segment, "TOPRIGHT", 0, 0)
	segment.Accents[1]:SetHeight(2)
	segment.Accents[2]:SetPoint("BOTTOMLEFT", segment, "BOTTOMLEFT", 0, 0)
	segment.Accents[2]:SetPoint("BOTTOMRIGHT", segment, "BOTTOMRIGHT", 0, 0)
	segment.Accents[2]:SetHeight(2)
	segment.Accents[3]:SetPoint("TOPLEFT", segment, "TOPLEFT", 0, 0)
	segment.Accents[3]:SetPoint("BOTTOMLEFT", segment, "BOTTOMLEFT", 0, 0)
	segment.Accents[3]:SetWidth(2)
	segment.Accents[4]:SetPoint("TOPRIGHT", segment, "TOPRIGHT", 0, 0)
	segment.Accents[4]:SetPoint("BOTTOMRIGHT", segment, "BOTTOMRIGHT", 0, 0)
	segment.Accents[4]:SetWidth(2)

	return segment
end

local function SetSegmentActive(segment, active)
	local fill = active and CHI_COLORS.activeFill or CHI_COLORS.emptyFill
	segment.Background:SetColorTexture(unpack(fill))

	for i = 1, #segment.Accents do
		segment.Accents[i]:SetColorTexture(0, 0, 0, 1)
	end
end

local function EnsureDisplay(nativeFrame)
	local personalResourceDisplay = _G.PersonalResourceDisplayFrame
	if not personalResourceDisplay then
		return nil
	end

	if not state.display then
		state.display = CreateFrame("Frame", nil, personalResourceDisplay)
		state.segments = {}

		for i = 1, MAX_SEGMENTS do
			state.segments[i] = CreateSegment(state.display)
		end
	end

	state.display:SetFrameStrata(nativeFrame:GetFrameStrata())
	state.display:SetFrameLevel(nativeFrame:GetFrameLevel() + 5)
	return state.display
end

local function LayoutSegments(maxChi)
	local display = state.display
	if not display then
		return
	end

	local width, height, spacing = GetAppearance()
	display:SetSize(width, height)
	display:ClearAllPoints()
	display:SetPoint("BOTTOM", _G.PersonalResourceDisplayFrame, "BOTTOM", 0, 0)

	maxChi = math.max(1, math.min(MAX_SEGMENTS, maxChi))
	local visualWidth = width + 2
	local visualHeight = height + 2
	local segmentWidth = (visualWidth - (spacing * (maxChi - 1))) / maxChi

	for i = 1, MAX_SEGMENTS do
		local segment = state.segments[i]

		if i <= maxChi then
			segment:ClearAllPoints()
			segment:SetPoint("TOPLEFT", display, "TOPLEFT", -1 + ((i - 1) * (segmentWidth + spacing)), 1)
			segment:SetSize(segmentWidth, visualHeight)
			segment:Show()
		else
			segment:Hide()
		end
	end
end

local function UpdateDisplay()
	if not Feature._enabled or not state.styled or not IsWindwalker() then
		return
	end

	local nativeFrame = state.nativeFrame
	local display = state.display
	if not IsAccessible(nativeFrame) or not display then
		if display then
			display:Hide()
		end
		return
	end

	if nativeFrame:GetAlpha() ~= 0 then
		nativeFrame:SetAlpha(0)
	end

	if IsAccessible(state.nativeContainer) and state.nativeContainer:GetAlpha() ~= 0 then
		state.nativeContainer:SetAlpha(0)
	end

	local currentChi = UnitPower("player", Enum.PowerType.Chi)
	local maxChi = UnitPowerMax("player", Enum.PowerType.Chi)

	if scrubsecretvalues then
		currentChi, maxChi = scrubsecretvalues(currentChi, maxChi)
	elseif issecretvalue and (issecretvalue(currentChi) or issecretvalue(maxChi)) then
		currentChi, maxChi = nil, nil
	end

	if currentChi == nil or maxChi == nil or maxChi <= 0 then
		display:Hide()
		return
	end

	LayoutSegments(maxChi)
	display:SetShown(nativeFrame:IsShown())

	for i = 1, MAX_SEGMENTS do
		SetSegmentActive(state.segments[i], i <= currentChi)
	end
end

local function InstallHooks(nativeFrame)
	if hookedFrames[nativeFrame] then
		return
	end

	hookedFrames[nativeFrame] = true
	hooksecurefunc(nativeFrame, "UpdatePower", UpdateDisplay)
	hooksecurefunc(nativeFrame, "UpdateMaxPower", UpdateDisplay)
	nativeFrame:HookScript("OnShow", UpdateDisplay)
	nativeFrame:HookScript("OnHide", function()
		if state.display then
			state.display:Hide()
		end
	end)
end

local function Restore()
	if state.display then
		state.display:Hide()
	end

	if
		(state.nativeFrame and not IsAccessible(state.nativeFrame))
		or (state.nativeContainer and not IsAccessible(state.nativeContainer))
	then
		return false
	end

	if state.nativeFrame and state.nativeAlpha ~= nil then
		state.nativeFrame:SetAlpha(state.nativeAlpha)
	end

	if state.nativeContainer and state.nativeContainerAlpha ~= nil then
		state.nativeContainer:SetAlpha(state.nativeContainerAlpha)
	end

	state.styled = false
	state.nativeFrame = nil
	state.nativeAlpha = nil
	state.nativeContainer = nil
	state.nativeContainerAlpha = nil
	return true
end

local function TryAttach()
	if not LoadPersonalResourceDisplay() then
		return false
	end

	local nativeFrame = GetNativeChiFrame()
	if not IsAccessible(nativeFrame) then
		return false
	end

	if state.styled and state.nativeFrame == nativeFrame and IsAccessible(state.nativeContainer) then
		EnsureDisplay(nativeFrame)
		UpdateDisplay()
		return true
	end

	if not Restore() then
		return false
	end
	state.nativeFrame = nativeFrame
	state.nativeAlpha = nativeFrame:GetAlpha()
	state.nativeContainer = _G.PersonalResourceDisplayFrame.ClassFrameContainer
	if state.nativeContainer and not IsAccessible(state.nativeContainer) then
		state.nativeFrame = nil
		state.nativeAlpha = nil
		state.nativeContainer = nil
		return false
	end
	state.nativeContainerAlpha = state.nativeContainer and state.nativeContainer:GetAlpha()
	state.styled = true

	EnsureDisplay(nativeFrame)
	nativeFrame:SetAlpha(0)
	if state.nativeContainer then
		state.nativeContainer:SetAlpha(0)
	end
	InstallHooks(nativeFrame)
	UpdateDisplay()
	CancelRetry()
	return true
end

local function StartRetry()
	if retryTicker then
		return
	end

	retryTries = 0
	retryTicker = C_Timer.NewTicker(0.25, function()
		if InCombatLockdown() then
			return
		end

		if not Feature._enabled or not IsWindwalker() then
			retryTries = retryTries + 1
			if Restore() or retryTries >= 40 then
				CancelRetry()
			end
			return
		end

		retryTries = retryTries + 1

		if TryAttach() or retryTries >= 40 then
			CancelRetry()
		end
	end)
end

local function ApplyDesiredState()
	if InCombatLockdown() then
		CancelRetry()
		Feature._pendingApply = true
		return
	end

	Feature._pendingApply = false

	if not Feature._enabled or not IsWindwalker() then
		CancelRetry()
		if not Restore() then
			StartRetry()
		end
		return
	end

	if not TryAttach() then
		StartRetry()
	end
end

function Feature:IsEnabled()
	return self._enabled == true
end

function Feature:Enable()
	if self._enabled then
		ApplyDesiredState()
		return
	end

	self._enabled = true
	ApplyDesiredState()
end

function Feature:Disable()
	if not self._enabled then
		return
	end

	self._enabled = false
	ApplyDesiredState()
end

local driver = CreateFrame("Frame")
driver:RegisterEvent("PLAYER_ENTERING_WORLD")
driver:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
driver:RegisterUnitEvent("UNIT_MAXPOWER", "player")
driver:SetScript("OnEvent", function(_, event, _, powerType)
	if event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" then
		if not (issecretvalue and issecretvalue(powerType)) and powerType ~= nil and powerType ~= "CHI" then return end
		UpdateDisplay()
		return
	end

	if event == "PLAYER_REGEN_ENABLED" and not Feature._pendingApply then
		return
	end

	ApplyDesiredState()
end)

if NS.OnSettingChanged then
	NS.OnSettingChanged(function()
		local db = _G.BetterUIDB or NS.DB
		if not db then
			return
		end

		if db.enableChiBar then
			Feature:Enable()
		else
			Feature:Disable()
		end
	end)
end
