local ADDON_NAME, NS = ...

local FEATURE_NAME = "BossAbilities"
local FLAT_FILL_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local BACKGROUND_COLOR = { 0.12, 0.12, 0.12, 0.9 }
local BORDER_PIXELS = 2
local DEFAULT_BAR_COLOR = { 0.70, 0.18, 0.16 }

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature

local eventFrame = CreateFrame("Frame")
local savedStates = setmetatable({}, { __mode = "k" })
local customRegions = setmetatable({}, { __mode = "k" })

local function GetTimerView()
	return _G.EncounterTimeline and _G.EncounterTimeline.TimerView
end

local function GetBarColor()
	local db = _G.BetterUIDB or NS.DB or {}
	local color = type(db.bossAbilitiesBarColor) == "table" and db.bossAbilitiesBarColor or {}
	local red = math.max(0, math.min(1, tonumber(color.r) or DEFAULT_BAR_COLOR[1]))
	local green = math.max(0, math.min(1, tonumber(color.g) or DEFAULT_BAR_COLOR[2]))
	local blue = math.max(0, math.min(1, tonumber(color.b) or DEFAULT_BAR_COLOR[3]))
	return red, green, blue
end

local function ApplyBarColor(eventFrame)
	local bar = eventFrame and eventFrame.Bar
	if not bar then
		return
	end

	bar:SetStatusBarColor(GetBarColor())
end

local function GetFontStrings(eventFrame)
	local bar = eventFrame and eventFrame.Bar
	return bar and bar.Name, bar and bar.Duration
end

local function CaptureFontState(fontString)
	if not fontString then
		return nil
	end

	local fontFile, fontSize, fontFlags = fontString:GetFont()
	local shadowX, shadowY = fontString:GetShadowOffset()
	return {
		fontFile = fontFile,
		fontSize = fontSize,
		fontFlags = fontFlags,
		shadowX = shadowX,
		shadowY = shadowY,
	}
end

local function RestoreFontState(fontString, state)
	if not fontString or not state or not state.fontFile or not state.fontSize then
		return
	end

	fontString:SetFont(state.fontFile, state.fontSize, state.fontFlags or "")
	fontString:SetShadowOffset(state.shadowX or 0, state.shadowY or 0)
end

local function GetPixelSize(bar)
	local effectiveScale = bar:GetEffectiveScale()
	if not effectiveScale or effectiveScale <= 0 then
		return 1
	end

	if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
		return PixelUtil.GetPixelToUIUnitFactor() / effectiveScale
	end

	local physicalHeight = select(2, GetPhysicalScreenSize())
	if physicalHeight and physicalHeight > 0 then
		return (768 / physicalHeight) / effectiveScale
	end

	return 1 / effectiveScale
end

local function LayoutBorder(bar, regions)
	local pixel = GetPixelSize(bar)
	local borderSize = BORDER_PIXELS * pixel
	local top, bottom, left, right = unpack(regions.edges)

	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", bar, "TOPLEFT", -pixel, pixel)
	top:SetPoint("TOPRIGHT", bar, "TOPRIGHT", pixel, pixel)
	top:SetHeight(borderSize)

	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -pixel, -pixel)
	bottom:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", pixel, -pixel)
	bottom:SetHeight(borderSize)

	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", bar, "TOPLEFT", -pixel, pixel)
	left:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -pixel, -pixel)
	left:SetWidth(borderSize)

	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", pixel, pixel)
	right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", pixel, -pixel)
	right:SetWidth(borderSize)
end

-- Shared with addon-owned boss rows so native and separate views use the same
-- physical-pixel border geometry at every UI scale.
function Feature:LayoutBarBorder(bar, regions)
	LayoutBorder(bar, regions)
end

local function EnsureCustomRegions(eventFrame)
	local regions = customRegions[eventFrame]
	if regions then
		return regions
	end

	local bar = eventFrame.Bar
	local background = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
	background:SetAllPoints(bar)
	background:SetColorTexture(unpack(BACKGROUND_COLOR))

	local edges = {}
	for index = 1, 4 do
		local edge = bar:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(0, 0, 0, 1)
		edges[index] = edge
	end

	regions = {
		background = background,
		edges = edges,
	}
	customRegions[eventFrame] = regions
	LayoutBorder(bar, regions)
	return regions
end

local function SetCustomRegionsShown(regions, shown)
	if not regions then
		return
	end

	regions.background:SetShown(shown)
	for index = 1, #regions.edges do
		regions.edges[index]:SetShown(shown)
	end
end

local function ApplyFont(fontString, nativeState)
	if not fontString or not nativeState then
		return
	end

	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	local fontFile = fontObject and fontObject:GetFont()
	if fontFile and nativeState.fontSize then
		fontString:SetFont(fontFile, nativeState.fontSize, "OUTLINE")
		fontString:SetShadowOffset(0, 0)
	end
end

local function CaptureState(eventFrame, bar, fill)
	local state = savedStates[eventFrame]
	if state then
		return state
	end

	local name, duration = GetFontStrings(eventFrame)
	state = {
		fillAtlas = fill:GetAtlas(),
		fillTexture = fill:GetTexture(),
		fillTexCoords = { fill:GetTexCoord() },
		fillSnapToPixelGrid = fill.GetSnapToPixelGrid and fill:GetSnapToPixelGrid(),
		fillTexelSnappingBias = fill.GetTexelSnappingBias and fill:GetTexelSnappingBias(),
		barBackgroundAlpha = bar.BarBG and bar.BarBG:GetAlpha(),
		sparkAlpha = bar.Spark and bar.Spark:GetAlpha(),
		nameFont = CaptureFontState(name),
		durationFont = CaptureFontState(duration),
	}
	savedStates[eventFrame] = state
	return state
end

local function StyleEventFrame(eventFrame)
	local bar = eventFrame and eventFrame.Bar
	local fill = bar and bar:GetStatusBarTexture()
	if not bar or not fill then
		return
	end

	local state = CaptureState(eventFrame, bar, fill)
	local regions = EnsureCustomRegions(eventFrame)

	fill:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(FLAT_FILL_TEXTURE) or FLAT_FILL_TEXTURE)
	fill:SetTexCoord(0, 1, 0, 1)
	if fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(false)
	end
	if fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(0)
	end

	if bar.BarBG then
		bar.BarBG:SetAlpha(0)
	end
	if bar.Spark then
		bar.Spark:SetAlpha(0)
	end

	local name, duration = GetFontStrings(eventFrame)
	ApplyFont(name, state.nameFont)
	ApplyFont(duration, state.durationFont)
	ApplyBarColor(eventFrame)
	LayoutBorder(bar, regions)
	SetCustomRegionsShown(regions, true)
end

local function RestoreEventFrame(eventFrame, state)
	local bar = eventFrame and eventFrame.Bar
	local fill = bar and bar:GetStatusBarTexture()
	if not bar or not fill then
		return
	end

	if state.fillAtlas then
		fill:SetAtlas(state.fillAtlas)
	elseif state.fillTexture then
		fill:SetTexture(state.fillTexture)
	end
	if state.fillTexCoords then
		fill:SetTexCoord(unpack(state.fillTexCoords))
	end
	if state.fillSnapToPixelGrid ~= nil and fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(state.fillSnapToPixelGrid)
	end
	if state.fillTexelSnappingBias ~= nil and fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(state.fillTexelSnappingBias)
	end

	if bar.BarBG and state.barBackgroundAlpha ~= nil then
		bar.BarBG:SetAlpha(state.barBackgroundAlpha)
	end
	if bar.Spark and state.sparkAlpha ~= nil then
		bar.Spark:SetAlpha(state.sparkAlpha)
	end

	local name, duration = GetFontStrings(eventFrame)
	RestoreFontState(name, state.nameFont)
	RestoreFontState(duration, state.durationFont)
	SetCustomRegionsShown(customRegions[eventFrame], false)
end

local function StyleActiveFrames()
	local timerView = GetTimerView()
	if not timerView or not timerView.EnumerateEventFrames then
		return
	end

	for eventFrame in timerView:EnumerateEventFrames() do
		StyleEventFrame(eventFrame)
	end
end

local function RestoreActiveFrameColors()
	local timerView = GetTimerView()
	if not timerView or not timerView.EnumerateEventFrames then
		return
	end

	for eventFrame in timerView:EnumerateEventFrames() do
		if eventFrame.UpdateTimerColor then
			eventFrame:UpdateTimerColor()
		end
	end
end

function Feature:GetBarColor()
	return GetBarColor()
end

function Feature:SetBarColor(red, green, blue)
	red, green, blue = tonumber(red), tonumber(green), tonumber(blue)
	if not red or not green or not blue then
		return
	end

	_G.BetterUIDB = _G.BetterUIDB or {}
	_G.BetterUIDB.bossAbilitiesBarColor = {
		r = math.max(0, math.min(1, red)),
		g = math.max(0, math.min(1, green)),
		b = math.max(0, math.min(1, blue)),
	}
	NS.DB = _G.BetterUIDB

	if self._enabled then
		for eventFrame in pairs(savedStates) do
			ApplyBarColor(eventFrame)
		end
	end
	local upcoming = NS.Features.BossUpcoming
	if upcoming and upcoming._enabled then upcoming:Refresh() end
end

function Feature:ResetBarColor()
	self:SetBarColor(unpack(DEFAULT_BAR_COLOR))
end

function Feature:RefreshBorders()
	if not self._enabled then
		return
	end

	for eventFrame, regions in pairs(customRegions) do
		local bar = eventFrame and eventFrame.Bar
		if bar then
			LayoutBorder(bar, regions)
		end
	end
end

function Feature:OnEventFrameAcquired(viewFrame, eventFrame)
	if not self._enabled or viewFrame ~= GetTimerView() then
		return
	end

	StyleEventFrame(eventFrame)
end

function Feature:TryInitialize()
	if not self._enabled or self._callbackRegistered or not GetTimerView() then
		return
	end

	EventRegistry:RegisterCallback("EncounterTimeline.OnEventFrameAcquired", self.OnEventFrameAcquired, self)
	self._callbackRegistered = true

	if not self._scaleHookInstalled and EncounterTimelineMixin then
		self._scaleHookInstalled = true
		hooksecurefunc(EncounterTimelineMixin, "UpdateSystemSettingOverallSize", function()
			Feature:RefreshBorders()
		end)
	end
	if not self._colorHookInstalled and EncounterTimelineTimerEventMixin then
		self._colorHookInstalled = true
		hooksecurefunc(EncounterTimelineTimerEventMixin, "UpdateTimerColor", function(eventFrame)
			if Feature._enabled then
				ApplyBarColor(eventFrame)
			end
		end)
	end

	StyleActiveFrames()
end

function Feature:Enable()
	if self._enabled then
		return
	end

	self._enabled = true
	self:TryInitialize()
end

function Feature:Disable()
	if not self._enabled then
		return
	end

	self._enabled = false
	if self._callbackRegistered then
		EventRegistry:UnregisterCallback("EncounterTimeline.OnEventFrameAcquired", self)
		self._callbackRegistered = false
	end

	for eventFrame, state in pairs(savedStates) do
		RestoreEventFrame(eventFrame, state)
	end
	wipe(savedStates)
	RestoreActiveFrameColors()
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
eventFrame:RegisterEvent("UI_SCALE_CHANGED")
eventFrame:SetScript("OnEvent", function(_, event, addonName)
	if event == "ADDON_LOADED" then
		if addonName == ADDON_NAME or addonName == "Blizzard_EncounterTimeline" then
			Feature:TryInitialize()
		end
		return
	end

	Feature:RefreshBorders()
end)
