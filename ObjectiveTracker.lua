local _, NS = ...

local Feature = {}
NS.Features.MythicPlusTimer = Feature
local TrackerFeature = {}
NS.Features.ObjectiveTracker = TrackerFeature

local FLAT_FILL_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local NATIVE_PROGRESS_TEXTURE = "Interface\\TargetingFrame\\UI-StatusBar"
local TIMER_COLOR = { 0.75, 0.65, 0.12, 1 }
local TIMER_EXPIRED_COLOR = { 0.70, 0.18, 0.16, 1 }
local FORCES_COLOR = { 0.32, 0.32, 0.32, 1 }
local BACKGROUND_COLOR = { 0.12, 0.12, 0.12, 0.9 }
local BORDER_PIXELS = 2
local TEXT_SIZE = 13
local HEADER_TEXT_SIZE = 16
local TIMER_TEXT_SIZE = 18
local HEADER_LEFT_PADDING = 12
local COUNTDOWN_BLOCK_HEIGHT = 87
local COMPLETE_TEXT_COLOR = { 0.55, 0.55, 0.55, 1 }

local statusStates = setmetatable({}, { __mode = "k" })
local fontStates = setmetatable({}, { __mode = "k" })
local hookedFontColors = setmetatable({}, { __mode = "k" })
local progressStates = setmetatable({}, { __mode = "k" })
local hookedProgressBars = setmetatable({}, { __mode = "k" })
local activeProgressBars = setmetatable({}, { __mode = "k" })
local progressCriteriaIndices = setmetatable({}, { __mode = "k" })
local styledLines = setmetatable({}, { __mode = "k" })
local hookedModules = setmetatable({}, { __mode = "k" })
local hookedBlocks = setmetatable({}, { __mode = "k" })
local styledFrames = setmetatable({}, { __mode = "k" })
local headerFonts = setmetatable({}, { __mode = "k" })
local decorStates = setmetatable({}, { __mode = "k" })
local hookedDecorVisibility = setmetatable({}, { __mode = "k" })
local customTextures = setmetatable({}, { __mode = "k" })
local releaseHookInstalled, managerHookInstalled
local hookedWidgets = setmetatable({}, { __mode = "k" })
local hookedContainers = setmetatable({}, { __mode = "k" })
local panelRegions = setmetatable({}, { __mode = "k" })
local sectionRegions = setmetatable({}, { __mode = "k" })
local hookedRewardFrames = setmetatable({}, { __mode = "k" })
local challengeState
local countdownEnd, countdownDuration, countdownFrame, countdownBlock
local countdownObjectives, countdownObjectivesAlpha
local countdownClock, countdownClockAlpha
local nativeTimerGeometry, pendingTimerGeometry
local editModeShownTracker
local RefreshTrackerStyle
local StyleModule, InstallModuleHooks, InstallBlockHooks
local SuppressDecor, RestoreDecor

local function Scrub(value)
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

local function IsChallengeActive()
	local tracker = _G.ScenarioObjectiveTracker
	local block = tracker and tracker.ChallengeModeBlock
	return block and (Scrub(block.timerID) ~= nil or (countdownEnd and GetTime() < countdownEnd))
end

local function ShouldStyleModule(module)
	return TrackerFeature._enabled or (Feature._enabled and module == _G.ScenarioObjectiveTracker and IsChallengeActive())
end

local function IsAccessible(frame)
	frame = Scrub(frame)
	local kind = type(frame)
	return (kind == "table" or kind == "userdata") and (not frame.IsForbidden or not frame:IsForbidden())
end

local function RestoreEditModeTrackerVisibility()
	local tracker = editModeShownTracker
	if not IsAccessible(tracker) then
		editModeShownTracker = nil
		return
	end
	-- Native Edit Mode exit normally updates visibility first. If objectives
	-- appeared while editing, retain their now-populated tracker.
	for _, module in ipairs(tracker.modules or {}) do
		local height = Scrub(module:GetContentsHeight())
		if type(height) ~= "number" or height > 0 then
			editModeShownTracker = nil
			return
		end
	end
	if InCombatLockdown() and tracker.IsProtected and tracker:IsProtected() then return end
	editModeShownTracker = nil
	tracker:Hide()
end

local function RefreshEditModeTrackerVisibility()
	local manager = _G.EditModeManagerFrame
	if not TrackerFeature._enabled or not manager or not manager:IsEditModeActive() then
		RestoreEditModeTrackerVisibility()
		return
	end
	local tracker = _G.ObjectiveTrackerFrame
	if not IsAccessible(tracker) or Scrub(tracker:IsShown()) ~= false or InCombatLockdown() then return end
	if tracker.ShouldShowHeader and Scrub(tracker:ShouldShowHeader()) ~= true then return end
	-- Entering Edit Mode highlights Selection, but does not refresh a hidden
	-- empty container. Show only the existing frame; never run native layout.
	editModeShownTracker = tracker
	tracker:Show()
end

local function GetTrackerFontHeight(requested)
	-- Edit Mode updates these native FontObjects before it measures the rows.
	-- Keep our font family, but use the configured native label/header heights.
	local font
	if requested == HEADER_TEXT_SIZE then
		font = _G.ObjectiveTrackerHeaderFont
	elseif requested ~= TIMER_TEXT_SIZE then
		font = _G.ObjectiveTrackerLineFont
	end
	if font then
		local height = Scrub(select(2, font:GetFont()))
		if type(height) == "number" and height > 0 then return height end
	end
	return requested or TEXT_SIZE
end

local function GetTrackerBackgroundAlpha(owner)
	local manager = _G.ObjectiveTrackerManager
	local current = owner
	for _ = 1, 6 do
		if not IsAccessible(current) then break end
		if current.NineSlice and current.NineSlice.GetAlpha then
			local alpha = Scrub(current.NineSlice:GetAlpha())
			if type(alpha) == "number" then return math.max(0, math.min(1, alpha)) end
		end
		local container = manager and manager.moduleToContainerMap and manager.moduleToContainerMap[current]
		current = container or current.parentContainer or current.parentModule
			or (current.GetParent and current:GetParent())
	end
	local alpha = manager and Scrub(manager.backgroundAlpha)
	return type(alpha) == "number" and math.max(0, math.min(1, alpha)) or 1
end

local function RefreshBackgroundOpacity()
	for owner, regions in pairs(sectionRegions) do
		local alpha = GetTrackerBackgroundAlpha(owner)
		for _, region in ipairs(regions) do region:SetAlpha(alpha) end
	end
	for owner, regions in pairs(panelRegions) do
		regions.background:SetAlpha(GetTrackerBackgroundAlpha(owner))
	end
end

local function CaptureFont(fontString)
	if not IsAccessible(fontString) then
		return nil
	end
	local state = fontStates[fontString]
	if state then
		return state
	end
	local fontFile, fontSize, fontFlags = fontString:GetFont()
	fontFile, fontSize, fontFlags = Scrub(fontFile), Scrub(fontSize), Scrub(fontFlags)
	local fontObject = fontString:GetFontObject()
	if fontObject then
		local file, size, flags = fontObject:GetFont()
		if fontFile ~= Scrub(file) or fontSize ~= Scrub(size) or fontFlags ~= Scrub(flags) then
			fontObject = nil -- Retain any explicit per-string override on restoration.
		end
	end
	local shadowX, shadowY = fontString:GetShadowOffset()
	local shadowR, shadowG, shadowB, shadowA = fontString:GetShadowColor()
	state = {
		fontObject = fontObject,
		fontFile = fontFile,
		fontSize = fontSize,
		fontFlags = fontFlags,
		shadowX = shadowX,
		shadowY = shadowY,
		shadowColor = { shadowR, shadowG, shadowB, shadowA },
		nativeColor = { fontString:GetTextColor() },
	}
	fontStates[fontString] = state
	return state
end

local function SetFontObjectPreservingLayout(fontString, fontObject, size)
	local justifyH, justifyV = fontString:GetJustifyH(), fontString:GetJustifyV()
	local red, green, blue, alpha = fontString:GetTextColor()
	fontString:SetFontObject(fontObject)
	fontString:SetTextHeight(size)
	fontString:SetJustifyH(justifyH)
	fontString:SetJustifyV(justifyV)
	fontString:SetTextColor(red, green, blue, alpha)
end

local function ApplyTextColor(fontString, state)
	if state.colorRole == "native" then
		return
	end
	state.settingColor = true
	if state.colorRole == "complete" then
		fontString:SetTextColor(unpack(COMPLETE_TEXT_COLOR))
	else
		fontString:SetTextColor(1, 1, 1, 1)
	end
	state.settingColor = false
end

local function StyleFont(fontString, size, colorRole)
	local state = CaptureFont(fontString)
	if not state then
		return
	end
	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	local previousRole = state.colorRole
	state.colorRole = colorRole or "white"
	if fontObject then
		-- This family already has an outline and includes all supported alphabets.
		state.settingColor = true
		if state.colorRole == "native" and previousRole and previousRole ~= "native" then
			fontString:SetTextColor(unpack(state.nativeColor))
		end
		SetFontObjectPreservingLayout(fontString, fontObject, GetTrackerFontHeight(size))
		state.settingColor = false
		fontString:SetShadowOffset(0, 0)
		state.styled = true
		ApplyTextColor(fontString, state)
		if state.colorRole ~= "native" and not hookedFontColors[fontString] then
			hookedFontColors[fontString] = true
			hooksecurefunc(fontString, "SetTextColor", function(region, red, green, blue, alpha)
				local current = fontStates[region]
				if not current or not current.styled or current.settingColor then
					return
				end
				local color = current.nativeColor
				color[1], color[2], color[3], color[4] = red, green, blue, alpha
				ApplyTextColor(region, current)
			end)
		end
	end
end

local function RestoreFont(fontString, state)
	if not state or not state.styled then
		return
	end
	state.settingColor = true
	if state.fontObject then
		local size = Scrub(select(2, state.fontObject:GetFont())) or state.fontSize
		SetFontObjectPreservingLayout(fontString, state.fontObject, size)
	elseif state.fontFile and state.fontSize then
		fontString:SetFont(state.fontFile, state.fontSize, state.fontFlags or "")
	end
	fontString:SetShadowOffset(state.shadowX or 0, state.shadowY or 0)
	fontString:SetShadowColor(unpack(state.shadowColor))
	if state.colorRole ~= "native" then
		fontString:SetTextColor(unpack(state.nativeColor))
	end
	fontStates[fontString] = nil
end

local function RestoreAllFonts()
	for fontString, state in pairs(fontStates) do
		RestoreFont(fontString, state)
	end
end

local function GetPixelSize(frame)
	local effectiveScale = Scrub(frame:GetEffectiveScale())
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
	local size = BORDER_PIXELS * pixel
	local top, bottom, left, right = unpack(regions.edges)

	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", bar, "TOPLEFT", -pixel, pixel)
	top:SetPoint("TOPRIGHT", bar, "TOPRIGHT", pixel, pixel)
	top:SetHeight(size)

	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -pixel, -pixel)
	bottom:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", pixel, -pixel)
	bottom:SetHeight(size)

	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", bar, "TOPLEFT", -pixel, pixel)
	left:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -pixel, -pixel)
	left:SetWidth(size)

	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", pixel, pixel)
	right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", pixel, -pixel)
	right:SetWidth(size)
end

local function EnsureCustomRegions(bar, state)
	if state.regions then
		LayoutBorder(bar, state.regions)
		return state.regions
	end
	local background = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
	customTextures[background] = true
	background:SetAllPoints(bar)
	background:SetColorTexture(unpack(BACKGROUND_COLOR))

	local edges = {}
	for index = 1, 4 do
		local edge = bar:CreateTexture(nil, "OVERLAY", nil, 7)
		customTextures[edge] = true
		edge:SetColorTexture(0, 0, 0, 1)
		edges[index] = edge
	end
	state.regions = { background = background, edges = edges }
	LayoutBorder(bar, state.regions)
	return state.regions
end

local function SetCustomRegionsShown(regions, shown)
	if not regions then
		return
	end
	regions.background:SetShown(shown)
	for _, edge in ipairs(regions.edges) do
		edge:SetShown(shown)
	end
end

local function CanPositionTimer(bar)
	return not (InCombatLockdown and InCombatLockdown() and bar.IsProtected and bar:IsProtected())
end

local function CaptureTimerGeometry(bar)
	local count = Scrub(bar:GetNumPoints())
	local width = Scrub(bar:GetWidth())
	if type(count) ~= "number" or count < 1 or type(width) ~= "number" or width <= 0 then return nil end
	local points = {}
	for index = 1, count do
		local point, relativeTo, relativePoint, x, y = bar:GetPoint(index)
		if issecretvalue and issecretvalue(relativeTo) then return nil end
		point, relativePoint, x, y = Scrub(point), Scrub(relativePoint), Scrub(x), Scrub(y)
		if type(point) ~= "string" or type(relativePoint) ~= "string"
			or type(x) ~= "number" or type(y) ~= "number" then return nil end
		points[#points + 1] = { point, relativeTo, relativePoint, x, y }
	end
	return { bar = bar, width = width, points = points }
end

local function RestoreTimerGeometry()
	local state = nativeTimerGeometry
	if not state then return end
	if not CanPositionTimer(state.bar) then
		pendingTimerGeometry = true
		return
	end
	state.bar:ClearAllPoints()
	for _, point in ipairs(state.points) do state.bar:SetPoint(unpack(point, 1, 5)) end
	state.bar:SetWidth(state.width)
	nativeTimerGeometry, pendingTimerGeometry = nil, nil
end

local function AlignTimerToForces(bar, block, native)
	if not CanPositionTimer(bar) then pendingTimerGeometry = true; return end
	if native and not nativeTimerGeometry then
		nativeTimerGeometry = CaptureTimerGeometry(bar)
		if not nativeTimerGeometry then return end
	end
	-- Native forces: ObjectivesBlock offset 32 + Bar offset 10. Timer block
	-- offset 20, giving a safe 22-unit inset and 191-unit width before layout.
	local x, width = 22, 191
	local tracker = _G.ScenarioObjectiveTracker
	for _, progress in pairs(tracker and tracker.usedProgressBars or {}) do
		local forces = IsAccessible(progress) and progress.Bar
		if IsAccessible(forces) and Scrub(forces:IsShown()) == true then
			local sourceWidth = Scrub(forces:GetWidth())
			local sourceScale = Scrub(forces:GetEffectiveScale())
			local targetScale = Scrub(bar:GetEffectiveScale())
			if type(sourceWidth) == "number" and sourceWidth > 0 and type(sourceScale) == "number"
				and sourceScale > 0 and type(targetScale) == "number" and targetScale > 0 then
				width = sourceWidth * sourceScale / targetScale
				local sourceLeft, blockLeft = Scrub(forces:GetLeft()), Scrub(block:GetLeft())
				local blockScale = Scrub(block:GetEffectiveScale())
				if type(sourceLeft) == "number" and type(blockLeft) == "number"
					and type(blockScale) == "number" and blockScale > 0 then
					x = (sourceLeft * sourceScale - blockLeft * blockScale) / targetScale
				end
			end
			break
		end
	end
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT", x, 10)
	bar:SetWidth(width)
end

local function HideCountdown()
	if countdownFrame then
		countdownFrame:SetScript("OnUpdate", nil)
		countdownFrame:Hide()
	end
	if countdownBlock then
		countdownBlock:Hide()
	end
	if countdownObjectives then
		countdownObjectives:SetAlpha(countdownObjectivesAlpha)
		countdownObjectives, countdownObjectivesAlpha = nil, nil
	end
	if countdownClock then
		countdownClock:SetAlpha(countdownClockAlpha)
		countdownClock, countdownClockAlpha = nil, nil
	end
end

local function UpdateCountdownValue(frame)
	local remaining = countdownEnd and math.max(0, countdownEnd - GetTime()) or 0
	if not Feature._enabled or remaining <= 0 then
		countdownEnd, countdownDuration = nil, nil
		HideCountdown()
		RefreshTrackerStyle()
		return false
	end
	frame:SetValue(remaining)
	local seconds = math.ceil(remaining)
	if frame.lastSecond ~= seconds then
		frame.Time:SetFormattedText("Starts in %ds", seconds)
		frame.lastSecond = seconds
	end
	return true
end

local function EnsureCountdownFrame()
	local tracker = _G.ScenarioObjectiveTracker
	if not countdownFrame then
		-- A visual preview only: never insert this frame into Blizzard's block
		-- chain or invoke its layout/dirty methods. Those writes taint the native
		-- scenario update and its otherwise trusted ShouldShowMawBuffs aura query.
		countdownBlock = CreateFrame("Frame", nil, tracker.ContentsFrame)
		countdownBlock:Hide()
		countdownBlock:SetSize(251, COUNTDOWN_BLOCK_HEIGHT)
		countdownBlock:SetPoint("TOP", tracker.ContentsFrame, "TOP", 0, 0)
		countdownBlock:SetPoint("LEFT", tracker.ContentsFrame, "LEFT", 20, 0)
		countdownBlock:SetPoint("RIGHT", tracker.ContentsFrame, "RIGHT", 0, 0)
		local frame = CreateFrame("StatusBar", nil, countdownBlock)
		frame:Hide()
		frame:SetPoint("BOTTOM", countdownBlock, "BOTTOM", 0, 10)
		frame:SetSize(207, 13)
		frame:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(FLAT_FILL_TEXTURE) or FLAT_FILL_TEXTURE)
		frame:SetStatusBarColor(unpack(TIMER_COLOR))
		EnsureCustomRegions(frame, {})

		frame.Time = frame:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateCastBar")
		frame.Time:SetTextHeight(TIMER_TEXT_SIZE)
		frame.Time:SetJustifyH("LEFT")
		frame.Time:SetTextColor(1, 1, 1, 1)
		frame.Time:SetShadowOffset(0, 0)
		frame.Title = frame:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlateCastBar")
		frame.Title:SetPoint("TOPLEFT", countdownBlock, "TOPLEFT", 28, -18)
		frame.Title:SetTextHeight(TEXT_SIZE)
		frame.Time:SetPoint("TOPLEFT", frame.Title, "BOTTOMLEFT", 0, -8)
		frame.Title:SetJustifyH("LEFT")
		frame.Title:SetWordWrap(false)
		frame.Title:SetMaxLines(1)
		frame.Title:SetTextColor(1, 1, 1, 1)
		frame.Title:SetShadowOffset(0, 0)
		countdownFrame = frame
	end
	return countdownFrame
end

local function RefreshCountdown()
	local tracker = _G.ScenarioObjectiveTracker
	if not Feature._enabled or not countdownEnd or GetTime() >= countdownEnd
		or not tracker then
		HideCountdown()
		return
	end
	local objectives = tracker.ObjectivesBlock
	local clock = tracker.ChallengeModeBlock
	local clockActive = clock and Scrub(clock.timerID) ~= nil
	local slot = clockActive and clock or objectives
	local height = slot and Scrub(slot:GetHeight())
	-- Use only space the native tracker already allocated. Until criteria are
	-- available, or when collapsed/truncated, leave Blizzard's countdown alone.
	if not objectives or not slot or (not clockActive and Scrub(slot:IsShown()) ~= true)
		or type(height) ~= "number" or height < COUNTDOWN_BLOCK_HEIGHT then
		HideCountdown()
		return
	end
	EnsureCountdownFrame()
	AlignTimerToForces(countdownFrame, countdownBlock)
	if not countdownObjectives then
		countdownObjectives, countdownObjectivesAlpha = objectives, objectives:GetAlpha()
	end
	objectives:SetAlpha(0)
	if clockActive then
		-- The elapsed timer may activate before the preparation deadline. Keep
		-- its allocated row, but reveal its visuals only after our countdown ends.
		if not countdownClock then
			countdownClock, countdownClockAlpha = clock, clock:GetAlpha()
		end
		clock:SetAlpha(0)
	end
	local level = C_ChallengeMode and C_ChallengeMode.GetActiveKeystoneInfo
		and Scrub(C_ChallengeMode.GetActiveKeystoneInfo())
	if type(level) == "number" then
		countdownFrame.Title:SetFormattedText(CHALLENGE_MODE_POWER_LEVEL, level)
	else
		countdownFrame.Title:SetText("")
	end
	countdownFrame:SetMinMaxValues(0, countdownDuration)
	countdownFrame.Title:SetTextHeight(GetTrackerFontHeight(TEXT_SIZE))
	if not UpdateCountdownValue(countdownFrame) then
		return
	end
	countdownFrame:SetScript("OnUpdate", UpdateCountdownValue)
	countdownFrame:Show()
	countdownBlock:Show()
end

local function CaptureStatusBar(bar)
	local state = statusStates[bar]
	if state and state.styled then
		return state
	end
	state = state or {}
	local fill = bar:GetStatusBarTexture()
	local red, green, blue, alpha = bar:GetStatusBarColor()
	state.atlas = fill and Scrub(fill:GetAtlas())
	state.texture = fill and Scrub(fill:GetTexture())
	state.texCoords = fill and { fill:GetTexCoord() }
	-- Color setters accept secret components; keep them opaque and pass through.
	state.color = { red, green, blue, alpha }
	statusStates[bar] = state
	return state
end

local function StyleStatusBar(bar, color)
	local state = CaptureStatusBar(bar)
	local fill = bar:GetStatusBarTexture()
	if not fill or (not state.atlas and not state.texture) then
		return
	end
	fill:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(FLAT_FILL_TEXTURE) or FLAT_FILL_TEXTURE)
	fill:SetTexCoord(0, 1, 0, 1)
	if color then
		bar:SetStatusBarColor(unpack(color))
		state.colorChanged = true
	end
	SetCustomRegionsShown(EnsureCustomRegions(bar, state), true)
	state.styled = true
	return state
end

local function RestoreStatusBar(bar, fallbackTexture)
	local state = statusStates[bar]
	if not state or not state.styled then
		return
	end
	local fill = bar:GetStatusBarTexture()
	if state.atlas then
		fill:SetAtlas(state.atlas)
	elseif state.texture then
		fill:SetTexture(state.texture)
	elseif fallbackTexture == "ChallengeMode-TimerFill" then
		fill:SetAtlas(fallbackTexture)
	else
		fill:SetTexture(fallbackTexture)
	end
	if state.texCoords then
		local public = true
		for _, value in ipairs(state.texCoords) do
			if Scrub(value) == nil then
				public = false
				break
			end
		end
		if public then
			fill:SetTexCoord(unpack(state.texCoords))
		end
	end
	if state.colorChanged then
		bar:SetStatusBarColor(unpack(state.color))
	end
	SetCustomRegionsShown(state.regions, false)
	state.styled = false
	state.colorChanged = false
end

local function CaptureHiddenRegion(state, region)
	if not region or state.hiddenLookup[region] then
		return
	end
	state.hiddenLookup[region] = true
	state.hiddenRegions[#state.hiddenRegions + 1] = {
		region = region,
		shown = region:IsShown(),
		alpha = region:GetAlpha(),
	}
end

local function HideCapturedRegions(state)
	for _, saved in ipairs(state.hiddenRegions) do
		saved.region:Hide()
	end
end

local function RestoreCapturedRegions(state)
	for _, saved in ipairs(state.hiddenRegions) do
		saved.region:SetAlpha(saved.alpha)
		saved.region:SetShown(saved.shown)
	end
end

local function GetChallengeState(block)
	if challengeState then
		return challengeState
	end
	challengeState = { hiddenRegions = {}, hiddenLookup = {} }
	for _, region in ipairs({ block:GetRegions() }) do
		if region.IsObjectType and region:IsObjectType("Texture") then
			CaptureHiddenRegion(challengeState, region)
		end
	end
	return challengeState
end

local challengeClock = setmetatable({}, { __mode = "k" })

local function UpdateChallengeClock(block, elapsed)
	local text = block and block.TimeLeft
	if not text then return end
	local state = challengeClock[block]
	local hasSample = elapsed ~= nil
	local limit = Scrub(block.timeLimit)
	elapsed = Scrub(elapsed)
	if type(elapsed) == "number" and elapsed >= 0 and elapsed < math.huge
		and type(limit) == "number" and limit > 0 and limit < math.huge then
		local native = Scrub(text:GetText())
		if type(native) == "string" then
			state = state or {}
			state.elapsed, state.limit, state.native = elapsed, limit, native
			challengeClock[block] = state
		else
			challengeClock[block] = nil
			return
		end
	elseif hasSample then
		challengeClock[block] = nil
		return
	end
	if not state then return end
	local db = NS.DB or _G.BetterUIDB or {}
	if block.StatusBar and ShouldStyleModule(_G.ScenarioObjectiveTracker) then
		local color = Feature._enabled and db.mythicPlusElapsedTimer and state.elapsed >= state.limit
			and TIMER_EXPIRED_COLOR or TIMER_COLOR
		block.StatusBar:SetStatusBarColor(unpack(color))
	end
	if Feature._enabled and db.mythicPlusElapsedTimer then
		text:SetText(SecondsToClock(state.elapsed) .. " / " .. SecondsToClock(state.limit))
		if block.StatusBar then block.StatusBar:SetValue(math.min(state.elapsed, state.limit)) end
		state.active = true
	elseif state.active then
		text:SetText(state.native)
		if block.StatusBar then block.StatusBar:SetValue(math.max(0, state.limit - state.elapsed)) end
		state.active = false
	end
end

function Feature:RefreshClockFormat()
	local tracker = _G.ScenarioObjectiveTracker
	UpdateChallengeClock(tracker and tracker.ChallengeModeBlock)
end

local function StyleChallengeBlock()
	local tracker = _G.ScenarioObjectiveTracker
	local block = tracker and tracker.ChallengeModeBlock
	local bar = block and block.StatusBar
	if not bar then
		return
	end
	local state = GetChallengeState(block)
	HideCapturedRegions(state)
	AlignTimerToForces(bar, block, true)
	StyleStatusBar(bar, TIMER_COLOR)
	StyleFont(tracker.Header and tracker.Header.Text, HEADER_TEXT_SIZE)
	StyleFont(block.Level)
	-- Blizzard retains ownership of the white/red time-expired warning color.
	StyleFont(block.TimeLeft, TIMER_TEXT_SIZE, "native")
	StyleFont(block.DeathCount and block.DeathCount.Count)
	UpdateChallengeClock(block)
	state.styled = true
end

local function RestoreChallengeBlock()
	RestoreTimerGeometry()
	local tracker = _G.ScenarioObjectiveTracker
	local block = tracker and tracker.ChallengeModeBlock
	if not challengeState or not challengeState.styled or not block then
		return
	end
	RestoreCapturedRegions(challengeState)
	RestoreStatusBar(block.StatusBar, "ChallengeMode-TimerFill")
	challengeState = nil
end

local PROGRESS_REGION_KEYS = {
	"BarBG", "BarFrame", "BarFrame2", "BarFrame3", "IconBG", "BarGlow", "Sheen", "Starburst",
	"BorderLeft", "BorderMid", "BorderRight",
}
local PROGRESS_FLARE_KEYS = { "Flare1", "Flare2", "SmallFlare1", "SmallFlare2", "FullBarFlare1", "FullBarFlare2" }

local function GetProgressState(progressBar)
	local state = progressStates[progressBar]
	if state then
		return state
	end
	state = { hiddenRegions = {}, hiddenLookup = {} }
	local bar = progressBar.Bar
	for _, key in ipairs(PROGRESS_REGION_KEYS) do
		CaptureHiddenRegion(state, bar[key])
	end
	local fill = bar:GetStatusBarTexture()
	for _, region in ipairs({ bar:GetRegions() }) do
		if region:IsObjectType("Texture") and region ~= fill and region ~= bar.Icon and not customTextures[region] then
			CaptureHiddenRegion(state, region)
		end
	end
	for _, key in ipairs(PROGRESS_FLARE_KEYS) do
		local flare = progressBar[key]
		if flare then
			for _, region in ipairs({ flare:GetRegions() }) do
				if region:IsObjectType("Texture") then
					CaptureHiddenRegion(state, region)
				end
			end
		end
	end
	progressStates[progressBar] = state
	return state
end

local function StyleProgressBar(progressBar)
	local bar = progressBar and progressBar.Bar
	if not bar then
		return
	end
	local state = GetProgressState(progressBar)
	HideCapturedRegions(state)
	StyleStatusBar(bar, FORCES_COLOR)
	StyleFont(bar.Label)
	StyleFont(progressBar.Label, TEXT_SIZE, "native")
	state.styled = true
end

local function GetExactWeightedProgress(progressBar)
	local criteriaIndex = Scrub(progressCriteriaIndices[progressBar])
	if type(criteriaIndex) ~= "number" or criteriaIndex < 1 or criteriaIndex % 1 ~= 0
		or not C_ScenarioInfo or not C_ScenarioInfo.GetCriteriaInfo then return nil end
	local info = C_ScenarioInfo.GetCriteriaInfo(criteriaIndex)
	if (issecretvalue and issecretvalue(info)) or type(info) ~= "table"
		or Scrub(info.isWeightedProgress) ~= true then return nil end
	local quantityString = Scrub(info.quantityString)
	if type(quantityString) ~= "string" then return nil end
	-- Weighted criteria encode the actual force count here, even with a "%"
	-- suffix. For example, quantity=0, totalQuantity=729, quantityString="5%"
	-- means 5/729 forces (0.69%), not 5%. Do not validate against the rounded
	-- quantity/SetValue field, which can lag behind this server snapshot.
	quantityString = quantityString:gsub("\194\160", " "):gsub("\226\128\175", " ")
	local currentText, totalText = quantityString:match("^%s*(%d+[.,]?%d*)%s*/%s*(%d+[.,]?%d*)%s*$")
	if not currentText then
		currentText = quantityString:match("^%s*(%d+[.,]?%d*)%s*%%%s*$")
			or quantityString:match("^%s*(%d+[.,]?%d*)%s*$")
	end
	local current = currentText and tonumber((currentText:gsub(",", ".")))
	local total = totalText and tonumber((totalText:gsub(",", "."))) or Scrub(info.totalQuantity)
	if not current or type(total) ~= "number" or not (total > 0 and total < math.huge)
		or current < 0 or current > total then return nil end
	return current / total * 100
end

local function FormatProgressLabel(progressBar, percentage)
	local exact = GetExactWeightedProgress(progressBar)
	percentage = exact or percentage
	percentage = Scrub(percentage)
	if type(percentage) ~= "number" then
		return
	end
	local state = GetProgressState(progressBar)
	local label = progressBar.Bar.Label
	if not state.labelStyled then
		state.nativeLabel = label:GetText()
	end
	label:SetFormattedText(exact and "%.2f%%" or "%.0f%%", percentage)
	state.labelStyled = true
end

local function RestoreProgressBar(progressBar)
	activeProgressBars[progressBar] = nil
	local state = progressStates[progressBar]
	if not state or not state.styled then
		return
	end
	local bar = progressBar.Bar
	RestoreCapturedRegions(state)
	RestoreStatusBar(bar, NATIVE_PROGRESS_TEXTURE)
	RestoreFont(bar.Label, fontStates[bar.Label])
	RestoreFont(progressBar.Label, fontStates[progressBar.Label])
	if state.labelStyled then
		bar.Label:SetText(state.nativeLabel)
	end
	progressStates[progressBar] = nil
end

local function RestoreProgressBars()
	for progressBar in pairs(progressStates) do
		RestoreProgressBar(progressBar)
	end
end

local function TrackProgressBar(progressBar, module)
	if not IsAccessible(progressBar) then return end
	module = module or _G.ScenarioObjectiveTracker
	activeProgressBars[progressBar] = module
	if not hookedProgressBars[progressBar] then
		hookedProgressBars[progressBar] = true
		-- Hook the copied method on this actual pool entry, not the mixin table.
		local function OnValueChanged(frame, percentage)
			local state = progressStates[frame]
			if state then
				-- Blizzard has just written its current native label, including secret text.
				state.labelStyled = false
				state.nativeLabel = nil
			end
			local owner = activeProgressBars[frame]
			if owner and ShouldStyleModule(owner) then
				StyleProgressBar(frame)
				if Feature._enabled and owner == _G.ScenarioObjectiveTracker and IsChallengeActive() then
					FormatProgressLabel(frame, percentage)
				end
			else
				RestoreProgressBar(frame)
			end
		end
		for _, method in ipairs({ "SetValue", "SetPercent" }) do
			if type(progressBar[method]) == "function" then
				hooksecurefunc(progressBar, method, OnValueChanged)
			end
		end
	end
	StyleProgressBar(progressBar)
	if Feature._enabled and module == _G.ScenarioObjectiveTracker and IsChallengeActive() then
		FormatProgressLabel(progressBar, progressBar.percentage)
	end
end

local function IsObjectiveComplete(line)
	local colors = _G.OBJECTIVE_TRACKER_COLOR
	local style = line.Text and Scrub(line.Text.colorStyle)
	return colors and colors.Complete and style == colors.Complete
end

local function GetTextRole(fontString)
	local colors = _G.OBJECTIVE_TRACKER_COLOR or {}
	local style = fontString and Scrub(fontString.colorStyle)
	if style and style == colors.Complete then
		return "complete"
	elseif style and (style == colors.Failed or style == colors.FailedHighlight
		or style == colors.TimeLeft or style == colors.TimeLeftHighlight) then
		return "native"
	end
	return "white"
end

local function SyncObjectiveMarker(line)
	local state = styledLines[line]
	if not state or not state.active or not state.marker then
		return
	end
	if IsObjectiveComplete(line) then
		state.marker:SetColorTexture(0.12, 0.62, 0.28, 1)
	else
		state.marker:SetColorTexture(0.55, 0.55, 0.55, 1)
	end
	local anchor = line.Icon or line.Dash
	local decor = decorStates[anchor]
	local shown
	if decor then shown = decor.shown else shown = anchor:IsShown() end
	state.marker:SetShown(shown)
end

local function StyleObjectiveLine(line)
	if not IsAccessible(line) then
		return
	end
	local state = styledLines[line]
	if not state then
		state = {}
		styledLines[line] = state
		local anchor = line.Icon or line.Dash
		if anchor then
			state.marker = line:CreateTexture(nil, "OVERLAY", nil, 7)
			state.marker:SetPoint("CENTER", anchor, "CENTER", 0, 0)
			for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
				hooksecurefunc(anchor, method, function()
					SyncObjectiveMarker(line)
				end)
			end
		end
	end
	if not state.active then
		state.visuals = {}
		state.dashAlpha = not line.Icon and line.Dash and line.Dash:GetAlpha()
		for _, key in ipairs({ "Icon", "CheckGlow", "Glow" }) do
			local region = line[key]
			if region then
				state.visuals[#state.visuals + 1] = { region = region }
			end
		end
	end
	state.active = true
	if not line.Icon and line.Dash then
		line.Dash:SetAlpha(0)
	end
	for _, saved in ipairs(state.visuals) do
		SuppressDecor(saved.region)
	end
	if state.marker then
		local size = 4 * GetPixelSize(line) * GetTrackerFontHeight(TEXT_SIZE) / TEXT_SIZE
		state.marker:SetSize(size, size)
		SyncObjectiveMarker(line)
	end
	StyleFont(line.Text, TEXT_SIZE, GetTextRole(line.Text))
	StyleFont(line.Dash)
end

local function RestoreObjectiveLine(line)
	local state = styledLines[line]
	if not state or not state.active then
		return
	end
	state.active = false
	if not line.Icon and line.Dash then
		line.Dash:SetAlpha(state.dashAlpha)
	end
	if state.marker then
		state.marker:Hide()
	end
	for _, saved in ipairs(state.visuals) do
		RestoreDecor(saved.region)
	end
	RestoreFont(line.Text, fontStates[line.Text])
	RestoreFont(line.Dash, fontStates[line.Dash])
end

local MODULE_NAMES = {
	"ScenarioObjectiveTracker", "UIWidgetObjectiveTracker", "CampaignQuestObjectiveTracker",
	"QuestObjectiveTracker", "AdventureObjectiveTracker", "AchievementObjectiveTracker",
	"MonthlyActivitiesObjectiveTracker", "InitiativeTasksObjectiveTracker", "ProfessionsRecipeTracker",
	"BonusObjectiveTracker", "WorldQuestObjectiveTracker",
}
local DECOR_KEYS = {
	"Background", "Shine", "Glow", "HeaderGlow", "CheckGlow", "NormalBG", "FinalBG",
	"ThemeOverlay", "GlowTexture", "GoldCurlies", "BarBG", "BarFrame", "BarFrame2", "BarFrame3",
	"BorderLeft", "BorderMid", "BorderRight", "Sheen", "Starburst",
	"BorderTop", "BorderBottom", "BorderTopLeft", "BorderTopRight", "BorderBotLeft", "BorderBotRight",
	"Bg", "QuestIconBg", "QuestIconBadgeBorder", "IconShine",
	"HeaderTop", "RewardsTop", "RewardsBottom", "RewardsShadow",
}

SuppressDecor = function(region)
	if not IsAccessible(region) or not region.IsObjectType or not region:IsObjectType("Texture") or customTextures[region] then
		return
	end
	if not decorStates[region] then
		decorStates[region] = { shown = region:IsShown() }
	end
	if not hookedDecorVisibility[region] then
		hookedDecorVisibility[region] = true
		for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
			hooksecurefunc(region, method, function(texture)
				local state = decorStates[texture]
				if not state or state.setting then return end
				state.shown = texture:IsShown()
				state.setting = true
				texture:Hide()
				state.setting = false
			end)
		end
	end
	local state = decorStates[region]
	state.setting = true
	-- Alpha animations run after LayoutContents. Tinting their art black can
	-- become visible when they raise alpha; hiding leaves native tint/alpha intact.
	region:Hide()
	state.setting = false
end

RestoreDecor = function(region)
	local state = decorStates[region]
	if state then
		decorStates[region] = nil
		region:SetShown(state.shown)
	end
end

local function SetSectionBackgroundShown(module, shown)
	local regions = sectionRegions[module]
	local header = module.Header or module
	if not regions and shown and IsAccessible(header) then
		local strip = module:CreateTexture(nil, "BACKGROUND", nil, -7)
		strip:SetPoint("LEFT", header, "LEFT", -HEADER_LEFT_PADDING, 0)
		strip:SetPoint("RIGHT", header, "RIGHT", 0, 0)
		strip:SetColorTexture(0.10, 0.10, 0.10, 0.65)

		local separator = module:CreateTexture(nil, "BACKGROUND", nil, -6)
		separator:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, 0)
		separator:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT", 0, 0)
		separator:SetColorTexture(1, 1, 1, 0.08)
		regions = { strip, separator }
		sectionRegions[module] = regions
		for _, region in ipairs(regions) do
			customTextures[region] = true
		end
	end
	if regions then
		regions[1]:SetHeight(GetTrackerFontHeight(HEADER_TEXT_SIZE) + 6)
		regions[2]:SetHeight(GetPixelSize(module))
		local alpha = GetTrackerBackgroundAlpha(module)
		for _, region in ipairs(regions) do
			region:SetAlpha(alpha)
			region:SetShown(shown)
		end
	end
end

local function IsProtectedButton(frame)
	return frame.IsProtected and frame:IsProtected() and frame:IsObjectType("Button")
end

local function RestoreTree(frame, depth)
	if not IsAccessible(frame) or not styledFrames[frame] then
		return
	end
	if IsProtectedButton(frame) then
		return
	end
	depth = depth or 0
	RestoreProgressBar(frame)
	RestoreObjectiveLine(frame)
	SetSectionBackgroundShown(frame, false)
	SetCustomRegionsShown(panelRegions[frame], false)
	if frame:IsObjectType("StatusBar") then
		RestoreStatusBar(frame, NATIVE_PROGRESS_TEXTURE)
	end
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do
			if IsAccessible(region) and region:IsObjectType("FontString") then
				RestoreFont(region, fontStates[region])
			elseif IsAccessible(region) then
				RestoreDecor(region)
			end
		end
	end
	if depth < 8 and frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do
			RestoreTree(child, depth + 1)
		end
	end
	styledFrames[frame] = nil
end

local function StyleTree(frame, module, depth, widgetContext, visited)
	if not IsAccessible(frame) or frame == countdownBlock or frame == countdownFrame then
		return
	end
	visited = visited or {}
	if visited[frame] then return end
	visited[frame] = true
	if IsProtectedButton(frame) then
		return
	end
	depth = depth or 0
	styledFrames[frame] = true
	if Scrub(frame.template) == "AutoQuestPopUpBlockTemplate" and IsAccessible(frame.Contents) then
		local contents = frame.Contents
		panelRegions[contents] = EnsureCustomRegions(contents, { regions = panelRegions[contents] })
		panelRegions[contents].background:SetAlpha(GetTrackerBackgroundAlpha(module))
		SetCustomRegionsShown(panelRegions[contents], true)
	end
	for _, key in ipairs({ "HeaderText", "Header", "Title", "Stage", "CompleteLabel" }) do
		local font = Scrub(frame[key])
		if IsAccessible(font) and font.IsObjectType and font:IsObjectType("FontString") then
			headerFonts[font] = true
		end
	end
	if frame.usedLines and frame.GetLine then
		InstallBlockHooks(frame, module)
		for _, line in pairs(frame.usedLines) do
			StyleObjectiveLine(line)
		end
	end
	if frame:IsObjectType("StatusBar") then
		-- Widget colors can encode team ownership, danger, and other semantics.
		-- Flatten their art without reading or replacing those color values.
		StyleStatusBar(frame)
	end
	for _, key in ipairs(DECOR_KEYS) do
		local lineState = styledLines[frame]
		if not (lineState and lineState.active and (key == "Glow" or key == "CheckGlow")) then
			SuppressDecor(frame[key])
		end
	end
	if frame.GetRegions then
		for _, region in ipairs({ frame:GetRegions() }) do
			if IsAccessible(region) and region:IsObjectType("FontString") then
				local role = (widgetContext or region == frame.TimeLeft or (frame.Bar and region == frame.Label))
					and "native" or GetTextRole(region)
				StyleFont(region, headerFonts[region] and HEADER_TEXT_SIZE or TEXT_SIZE, role)
			end
		end
	end
	if frame.WidgetContainer then
		local container = frame.WidgetContainer
		if IsAccessible(container) and not hookedWidgets[container] and type(container.UpdateWidgetLayout) == "function" then
			hookedWidgets[container] = true
			hooksecurefunc(container, "UpdateWidgetLayout", function(widgetFrame)
				if ShouldStyleModule(module) then
					StyleTree(widgetFrame, module, 0, true)
				end
			end)
		end
	end
	if depth < 8 and frame.GetChildren then
		for _, child in ipairs({ frame:GetChildren() }) do
			StyleTree(child, module, depth + 1, widgetContext or child == frame.WidgetContainer, visited)
		end
	end
end

InstallBlockHooks = function(block, module)
	if not IsAccessible(block) or hookedBlocks[block] then
		return
	end
	hookedBlocks[block] = true
	if block.HeaderText then
		headerFonts[block.HeaderText] = true
		StyleFont(block.HeaderText, HEADER_TEXT_SIZE)
	end
	-- Observe real pool entries before native text measurement; no layout calls.
	hooksecurefunc(block, "GetLine", function(objectives, key)
		key = Scrub(key)
		if ShouldStyleModule(module) and key ~= nil then
			local line = objectives:GetExistingLine(key)
			StyleObjectiveLine(line)
			if line then
				styledFrames[line] = true
			end
		end
	end)
end

StyleModule = function(module)
	if not IsAccessible(module) then
		return
	end
	if not ShouldStyleModule(module) then
		RestoreTree(module)
		return
	end
	if module.Header and module.Header.Text then
		headerFonts[module.Header.Text] = true
	end
	local visited = {}
	StyleTree(module, module, 0, false, visited)
	SetSectionBackgroundShown(module, true)
	-- Fixed blocks may not yet have been parented to ContentsFrame at startup.
	for _, block in ipairs(module.FixedBlocks or {}) do
		StyleTree(block, module, 0, false, visited)
	end
	if module.ObjectivesBlock then
		StyleTree(module.ObjectivesBlock, module, 0, false, visited)
	end
	for _, blocks in pairs(module.usedBlocks or {}) do
		for _, block in pairs(blocks) do
			StyleTree(block, module, 0, false, visited)
		end
	end
	for _, bars in ipairs({ module.usedProgressBars or {}, module.usedTimerBars or {} }) do
		for _, bar in pairs(bars) do
			TrackProgressBar(bar, module)
			StyleTree(bar, module, 0, false, visited)
		end
	end
	if module == _G.ScenarioObjectiveTracker then
		if IsChallengeActive() then
			StyleChallengeBlock()
		end
		RefreshCountdown()
	end
end

InstallModuleHooks = function(module)
	if not IsAccessible(module) or hookedModules[module] then
		return
	end
	local method = type(module.LayoutContents) == "function" and "LayoutContents"
		or (type(module.Update) == "function" and "Update")
	if not method then return end
	hookedModules[module] = true
	hooksecurefunc(module, method, function(self)
		StyleModule(self)
	end)
	if type(module.GetBlock) == "function" then
		hooksecurefunc(module, "GetBlock", function(self, id, template)
			id, template = Scrub(id), Scrub(template)
			if ShouldStyleModule(self) and id ~= nil then
				local block = self:GetExistingBlock(id, template)
				if block then
					InstallBlockHooks(block, self)
					StyleTree(block, self)
				end
			end
		end)
	end
	for _, definition in ipairs({ { "GetProgressBar", "usedProgressBars" }, { "GetTimerBar", "usedTimerBars" } }) do
		local method, field = unpack(definition)
		if type(module[method]) == "function" then
			hooksecurefunc(module, method, function(self, key, ...)
				key = Scrub(key)
				if ShouldStyleModule(self) and key ~= nil then
					local bar = self[field] and self[field][key]
					if bar then
						if method == "GetProgressBar" and self == _G.ScenarioObjectiveTracker then
							local criteriaIndex = Scrub((...))
							if type(criteriaIndex) == "number" then progressCriteriaIndices[bar] = criteriaIndex end
						end
						TrackProgressBar(bar, self)
					end
				end
			end)
		end
	end
	for _, block in ipairs(module.FixedBlocks or {}) do
		if type(block.GetLine) == "function" then
			InstallBlockHooks(block, module)
		end
	end
	if module.ObjectivesBlock and type(module.ObjectivesBlock.GetLine) == "function" then
		InstallBlockHooks(module.ObjectivesBlock, module)
	end
end

local function StyleContainers()
	local manager = _G.ObjectiveTrackerManager
	local styled = {}
	local function StyleContainer(container)
		if not IsAccessible(container) or styled[container] then return end
		styled[container] = true
		if not hookedContainers[container] and type(container.Update) == "function" then
			hookedContainers[container] = true
			hooksecurefunc(container, "Update", function()
				if TrackerFeature._enabled then StyleContainers() end
			end)
			if type(container.SetBackgroundAlpha) == "function" then
				hooksecurefunc(container, "SetBackgroundAlpha", function()
					RefreshBackgroundOpacity()
				end)
			end
		end
		if container.Header and container.Header.Text then
			headerFonts[container.Header.Text] = true
			StyleTree(container.Header, container)
			SetSectionBackgroundShown(container.Header, true)
		end
		if container.NineSlice then
			StyleTree(container.NineSlice, container)
			for _, region in ipairs({ container.NineSlice:GetRegions() }) do
				SuppressDecor(region)
			end
		end
	end
	StyleContainer(_G.ObjectiveTrackerFrame)
	for container in pairs(manager and manager.containers or {}) do
		StyleContainer(container)
	end
	RefreshEditModeTrackerVisibility()
end

RefreshTrackerStyle = function()
	for module in pairs(hookedModules) do
		StyleModule(module)
	end
	if TrackerFeature._enabled then
		StyleContainers()
	end
	if not Feature._enabled then
		HideCountdown()
	end
	if not TrackerFeature._enabled and not (Feature._enabled and IsChallengeActive()) then
		HideCountdown()
		RestoreChallengeBlock()
		RestoreProgressBars()
		for line in pairs(styledLines) do
			RestoreObjectiveLine(line)
		end
		RestoreAllFonts()
	end
end

local function ResetPresentation()
	HideCountdown()
	RestoreChallengeBlock()
	RestoreProgressBars()
	for frame in pairs(styledFrames) do
		RestoreTree(frame)
	end
	for line in pairs(styledLines) do
		RestoreObjectiveLine(line)
	end
	for region in pairs(decorStates) do
		RestoreDecor(region)
	end
	RestoreAllFonts()
end

local function InstallHooks()
	if not TrackerFeature._enabled and not Feature._enabled then return end
	for _, name in ipairs(MODULE_NAMES) do
		local module = _G[name]
		if module then InstallModuleHooks(module) end
	end
	local manager = _G.ObjectiveTrackerManager
	for module in pairs(manager and manager.moduleToContainerMap or {}) do
		InstallModuleHooks(module)
	end
	if manager and not managerHookInstalled and type(manager.SetModuleContainer) == "function" then
		managerHookInstalled = true
		if type(manager.SetOpacity) == "function" then
			hooksecurefunc(manager, "SetOpacity", function()
				RefreshBackgroundOpacity()
			end)
		end
		if type(manager.SetTextSize) == "function" then
			hooksecurefunc(manager, "SetTextSize", function()
				if TrackerFeature._enabled or Feature._enabled then RefreshTrackerStyle() end
			end)
		end
		if type(manager.AddContainer) == "function" then
			hooksecurefunc(manager, "AddContainer", function()
				if TrackerFeature._enabled then StyleContainers() end
			end)
		end
		hooksecurefunc(manager, "SetModuleContainer", function(_, module)
			if TrackerFeature._enabled or Feature._enabled then
				InstallModuleHooks(module)
				StyleModule(module)
			end
		end)
		if type(manager.ShowRewardsToast) == "function" then
			hooksecurefunc(manager, "ShowRewardsToast", function(self, _, module)
				if ShouldStyleModule(module) and self.rewardsToastPool then
					for frame in self.rewardsToastPool:EnumerateActive() do
						StyleTree(frame, module)
					end
				end
			end)
		end
		if type(manager.HideRewardsToast) == "function" then
			hooksecurefunc(manager, "HideRewardsToast", function(_, frame)
				RestoreTree(frame)
			end)
		end
	end
	if manager and not releaseHookInstalled then
		releaseHookInstalled = true
		hooksecurefunc(manager, "ReleaseFrame", function(_, frame)
			RestoreTree(frame)
			RestoreProgressBar(frame)
			RestoreObjectiveLine(frame)
		end)
	end
	local tracker = _G.ScenarioObjectiveTracker
	local rewards = _G.ScenarioRewardsFrame
	if IsAccessible(rewards) and not hookedRewardFrames[rewards] and type(rewards.DisplayRewards) == "function" then
		hookedRewardFrames[rewards] = true
		hooksecurefunc(rewards, "DisplayRewards", function(frame)
			if ShouldStyleModule(tracker) then StyleTree(frame, tracker) end
		end)
	end
	local block = tracker and tracker.ChallengeModeBlock
	if not block or Feature._hooksInstalled then return end
	Feature._hooksInstalled = true
	if type(block.UpdateTime) == "function" then
		hooksecurefunc(block, "UpdateTime", UpdateChallengeClock)
	end
	hooksecurefunc(block, "Activate", function()
		if not countdownEnd or GetTime() >= countdownEnd then
			countdownEnd, countdownDuration = nil, nil
			HideCountdown()
		end
		if ShouldStyleModule(tracker) then StyleChallengeBlock() end
		if Feature._enabled then RefreshCountdown() end
	end)
	if _G.ScenarioTimerFrame then
		hooksecurefunc(ScenarioTimerFrame, "StopTimer", function()
			if TrackerFeature._enabled or Feature._enabled then RefreshTrackerStyle() end
		end)
	end
end

function Feature:Enable()
	if self._enabled then
		return
	end
	self._enabled = true
	InstallHooks()
	ResetPresentation()
	RefreshTrackerStyle()
end

function Feature:Disable()
	if not self._enabled then
		return
	end
	self._enabled = false
	self:RefreshClockFormat()
	ResetPresentation()
	RefreshTrackerStyle()
end

function TrackerFeature:Enable()
	if self._enabled then return end
	self._enabled = true
	InstallHooks()
	ResetPresentation()
	RefreshTrackerStyle()
end

function TrackerFeature:Disable()
	if not self._enabled then return end
	self._enabled = false
	RestoreEditModeTrackerVisibility()
	ResetPresentation()
	RefreshTrackerStyle()
end

local eventFrame = CreateFrame("Frame")
EventRegistry:RegisterCallback("EditMode.Enter", RefreshEditModeTrackerVisibility, eventFrame)
EventRegistry:RegisterCallback("EditMode.Exit", RestoreEditModeTrackerVisibility, eventFrame)
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("START_TIMER")
eventFrame:RegisterEvent("STOP_TIMER_OF_TYPE")
eventFrame:RegisterEvent("CHALLENGE_MODE_RESET")
eventFrame:RegisterEvent("PLAYER_LEAVING_WORLD")
eventFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		local addonName = ...
		if addonName == "Blizzard_ObjectiveTracker" and (Feature._enabled or TrackerFeature._enabled) then
			InstallHooks()
			C_Timer.After(0, function()
				if Feature._enabled or TrackerFeature._enabled then
					RefreshTrackerStyle()
				end
			end)
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingTimerGeometry then
			pendingTimerGeometry = nil
			RestoreTimerGeometry()
			if Feature._enabled or TrackerFeature._enabled then RefreshTrackerStyle() end
		end
		RefreshEditModeTrackerVisibility()
	elseif event == "PLAYER_ENTERING_WORLD" then
		if Feature._enabled or TrackerFeature._enabled then
			InstallHooks()
			RefreshTrackerStyle()
		end
	elseif event == "START_TIMER" then
		local timerType, remaining, total = ...
		timerType, remaining, total = Scrub(timerType), Scrub(remaining), Scrub(total)
		if timerType ~= Enum.StartTimerType.ChallengeModeCountdown or type(remaining) ~= "number" or remaining <= 0 then
			return
		end
		countdownEnd = GetTime() + remaining
		countdownDuration = type(total) == "number" and total > 0 and total or remaining
		if Feature._enabled then
			InstallHooks()
			RefreshTrackerStyle()
		end
	elseif event == "STOP_TIMER_OF_TYPE" or event == "CHALLENGE_MODE_RESET" or event == "PLAYER_LEAVING_WORLD" then
		if event == "STOP_TIMER_OF_TYPE" and Scrub(...) ~= Enum.StartTimerType.ChallengeModeCountdown then
			return
		end
		countdownEnd, countdownDuration = nil, nil
		HideCountdown()
		if Feature._enabled then
			RefreshTrackerStyle()
		end
	end
end)
