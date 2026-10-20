local ADDON_NAME, NS = ...

local FEATURE_NAME = "DamageMeter"
local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local SMOOTH_TEXTURE = "Interface\\AddOns\\BetterUI\\Smooth.tga"
local BAR_BACKGROUND = { 0.12, 0.12, 0.12, 1 }
local WINDOW_BACKGROUND = { 0.08, 0.08, 0.08, 1 }
local HEADER_BACKGROUND = { 0.10, 0.10, 0.10, 0.65 }
local COMPACT_HEADER_HEIGHT = 28
local BORDER_PIXELS = 2

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature

local eventFrame = CreateFrame("Frame")
local entryStates = setmetatable({}, { __mode = "k" })
local entryRegions = setmetatable({}, { __mode = "k" })
local windowStates = setmetatable({}, { __mode = "k" })
local headerSeparators = setmetatable({}, { __mode = "k" })
local hookedEntries = setmetatable({}, { __mode = "k" })
local hookedWindows = setmetatable({}, { __mode = "k" })
local hookedScrollBoxes = setmetatable({}, { __mode = "k" })
local ownerHooked = false
local syncingWindowSizes = false

local function CaptureFont(fontString)
	if not fontString then
		return nil
	end
	local file, size, flags = fontString:GetFont()
	local shadowX, shadowY = fontString:GetShadowOffset()
	local red, green, blue, alpha = fontString:GetTextColor()
	return {
		fontObject = fontString.GetFontObject and fontString:GetFontObject(),
		file = file,
		size = size,
		flags = flags,
		shadowX = shadowX,
		shadowY = shadowY,
		red = red,
		green = green,
		blue = blue,
		alpha = alpha,
	}
end

local function ApplyFont(fontString, state)
	if not fontString or not state or not state.size then
		return
	end
	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	if fontObject then
		-- Preserve Blizzard's alphabet-specific font family members. Copying only
		-- GetFont()'s current file drops Cyrillic and other language fallbacks.
		local justifyH, justifyV = fontString:GetJustifyH(), fontString:GetJustifyV()
		fontString:SetFontObject(fontObject)
		fontString:SetTextHeight(state.size)
		fontString:SetJustifyH(justifyH)
		fontString:SetJustifyV(justifyV)
		fontString:SetShadowOffset(0, 0)
		fontString:SetTextColor(1, 1, 1, 1)
	end
end

local function RestoreFont(fontString, state)
	if not fontString or not state or not state.file or not state.size then
		return
	end
	if state.fontObject and fontString.SetFontObject then
		fontString:SetFontObject(state.fontObject)
	else
		fontString:SetFont(state.file, state.size, state.flags or "")
	end
	fontString:SetShadowOffset(state.shadowX or 0, state.shadowY or 0)
	fontString:SetTextColor(state.red or 1, state.green or 1, state.blue or 1, state.alpha or 1)
end

local function CaptureTexture(texture)
	if not texture then
		return nil
	end
	local red, green, blue, alpha = texture:GetVertexColor()
	return {
		atlas = texture:GetAtlas(),
		texture = texture:GetTexture(),
		texCoords = { texture:GetTexCoord() },
		red = red,
		green = green,
		blue = blue,
		alpha = alpha,
		regionAlpha = texture:GetAlpha(),
		shown = texture:IsShown(),
	}
end

local function CaptureGeometry(region, captureSize)
	if not region then
		return nil
	end
	local width, height
	if captureSize ~= false then
		width, height = region:GetSize()
	end
	local points = {}
	for index = 1, region:GetNumPoints() do
		points[index] = { region:GetPoint(index) }
	end
	return { width = width, height = height, points = points }
end

local function RestoreGeometry(region, state)
	if not region or not state then
		return
	end
	if state.width and state.height then
		region:SetSize(state.width, state.height)
	end
	region:ClearAllPoints()
	for _, point in ipairs(state.points or {}) do
		region:SetPoint(unpack(point))
	end
end

local function RestoreTexture(texture, state)
	if not texture or not state then
		return
	end
	if state.atlas then
		texture:SetAtlas(state.atlas)
	elseif state.texture then
		texture:SetTexture(state.texture)
	else
		texture:SetTexture(nil)
	end
	if state.texCoords then
		texture:SetTexCoord(unpack(state.texCoords))
	end
	texture:SetVertexColor(state.red or 1, state.green or 1, state.blue or 1, state.alpha or 1)
	texture:SetAlpha(state.regionAlpha or 1)
	texture:SetShown(state.shown ~= false)
end

local function RestoreTextureAsset(texture, state)
	if not texture or not state then
		return
	end
	if state.atlas then
		texture:SetAtlas(state.atlas)
	elseif state.texture then
		texture:SetTexture(state.texture)
	else
		texture:SetTexture(nil)
	end
	if state.texCoords then
		texture:SetTexCoord(unpack(state.texCoords))
	end
end

local function SetFlatTexture(texture, color)
	if not texture then
		return
	end
	texture:SetTexture(FLAT_TEXTURE)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
end

local function SetSmoothAsset(texture)
	if not texture then
		return
	end
	texture:SetTexture(SMOOTH_TEXTURE)
	texture:SetTexCoord(0, 1, 0, 1)
end

local function GetPixel(frame)
	local effectiveScale = frame:GetEffectiveScale()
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

local function CreateEdges(owner, layer, sublevel)
	local edges = {}
	for index = 1, 4 do
		local edge = owner:CreateTexture(nil, layer or "OVERLAY", nil, sublevel or 7)
		edge:SetColorTexture(0, 0, 0, 1)
		edges[index] = edge
	end
	return edges
end

local function LayoutEdges(target, edges, outside)
	local pixel = GetPixel(target)
	local size = BORDER_PIXELS * pixel
	local inset = outside and pixel or 0
	local top, bottom, left, right = unpack(edges)

	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", target, "TOPLEFT", -inset, inset)
	top:SetPoint("TOPRIGHT", target, "TOPRIGHT", inset, inset)
	top:SetHeight(size)

	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -inset, -inset)
	bottom:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", inset, -inset)
	bottom:SetHeight(size)

	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", target, "TOPLEFT", -inset, inset)
	left:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -inset, -inset)
	left:SetWidth(size)

	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", target, "TOPRIGHT", inset, inset)
	right:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", inset, -inset)
	right:SetWidth(size)
end

local function SetEdgesShown(edges, shown)
	if not edges then
		return
	end
	for index = 1, #edges do
		edges[index]:SetShown(shown)
	end
end

local function CaptureEntry(entry)
	local state = entryStates[entry]
	if state then
		return state
	end
	local bar = entry.StatusBar
	local fill = bar and bar:GetStatusBarTexture()
	if not bar or not fill then
		return nil
	end
	state = {
		fill = CaptureTexture(fill),
		fillSnapToPixelGrid = fill.GetSnapToPixelGrid and fill:GetSnapToPixelGrid(),
		fillTexelSnappingBias = fill.GetTexelSnappingBias and fill:GetTexelSnappingBias(),
		background = CaptureTexture(bar.Background),
		backgroundEdge = CaptureTexture(bar.BackgroundEdge),
		nameFont = CaptureFont(bar.Name),
		valueFont = CaptureFont(bar.Value),
	}
	entryStates[entry] = state
	return state
end

local function RefreshEntryNativeStyle(entry, state)
	local bar = entry.StatusBar
	if not bar then
		return
	end
	local background = CaptureTexture(bar.Background)
	local backgroundEdge = CaptureTexture(bar.BackgroundEdge)
	if background and state.background then
		state.background.atlas = background.atlas
		state.background.texture = background.texture
		state.background.texCoords = background.texCoords
		state.background.shown = background.shown
	end
	if backgroundEdge and state.backgroundEdge then
		state.backgroundEdge.atlas = backgroundEdge.atlas
		state.backgroundEdge.texture = backgroundEdge.texture
		state.backgroundEdge.texCoords = backgroundEdge.texCoords
		state.backgroundEdge.shown = backgroundEdge.shown
	end
end

local function EnsureEntryRegions(entry)
	local regions = entryRegions[entry]
	if regions then
		return regions
	end
	local background = entry.StatusBar:CreateTexture(nil, "BACKGROUND", nil, -7)
	background:SetAllPoints(entry.StatusBar)
	background:SetColorTexture(unpack(BAR_BACKGROUND))
	regions = {
		background = background,
		edges = CreateEdges(entry.StatusBar, "OVERLAY", 7),
	}
	entryRegions[entry] = regions
	return regions
end

local function StyleEntry(entry, refreshNativeStyle)
	if not Feature._enabled or not entry or not entry.StatusBar then
		return
	end
	local state = CaptureEntry(entry)
	if not state then
		return
	end
	if refreshNativeStyle then
		RefreshEntryNativeStyle(entry, state)
	end
	local bar = entry.StatusBar
	local fill = bar:GetStatusBarTexture()
	SetSmoothAsset(fill)
	if fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(false)
	end
	if fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(0)
	end
	if bar.Background then
		bar.Background:SetAlpha(0)
	end
	if bar.BackgroundEdge then
		bar.BackgroundEdge:SetAlpha(0)
	end
	ApplyFont(bar.Name, state.nameFont)
	ApplyFont(bar.Value, state.valueFont)
	local regions = EnsureEntryRegions(entry)
	regions.background:Show()
	-- Match Objective Tracker bars: a two-pixel edge overlaps the bar by one
	-- physical pixel and extends one pixel outward to preserve the fill area.
	LayoutEdges(bar, regions.edges, true)
	SetEdgesShown(regions.edges, true)
end

local function RestoreEntry(entry, state)
	if not entry or not state or not entry.StatusBar then
		return
	end
	local bar = entry.StatusBar
	local fill = bar:GetStatusBarTexture()
	-- BetterUI never changes the native tint; pooled rows may have a different
	-- class/source color now than when this visual snapshot was first captured.
	RestoreTextureAsset(fill, state.fill)
	if state.fillSnapToPixelGrid ~= nil and fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(state.fillSnapToPixelGrid)
	end
	if state.fillTexelSnappingBias ~= nil and fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(state.fillTexelSnappingBias)
	end
	RestoreTexture(bar.Background, state.background)
	RestoreTexture(bar.BackgroundEdge, state.backgroundEdge)
	RestoreFont(bar.Name, state.nameFont)
	RestoreFont(bar.Value, state.valueFont)
	local regions = entryRegions[entry]
	if regions then
		regions.background:Hide()
		SetEdgesShown(regions.edges, false)
	end
end

local function HookEntry(entry)
	if not entry or hookedEntries[entry] then
		return
	end
	hookedEntries[entry] = true
	if type(entry.UpdateStyle) == "function" then
		hooksecurefunc(entry, "UpdateStyle", function(frame)
			StyleEntry(frame, true)
		end)
	end
	if type(entry.SetTextScale) == "function" then
		hooksecurefunc(entry, "SetTextScale", function(frame)
			StyleEntry(frame, false)
		end)
	end
	if type(entry.UpdateBackground) == "function" then
		hooksecurefunc(entry, "UpdateBackground", function(frame)
			local state = entryStates[frame]
			local edge = frame.StatusBar and frame.StatusBar.BackgroundEdge
			if state and state.backgroundEdge and edge and Feature._enabled then
				if state.background and frame.StatusBar.Background then
					state.background.regionAlpha = frame.StatusBar.Background:GetAlpha()
				end
				state.backgroundEdge.regionAlpha = edge:GetAlpha()
			end
			StyleEntry(frame, false)
		end)
	end
end

local function TrackEntry(entry)
	if not entry then
		return
	end
	HookEntry(entry)
	StyleEntry(entry, false)
end

local function HookScrollBox(scrollBox)
	if not scrollBox or not ScrollUtil or not ScrollUtil.AddAcquiredFrameCallback then
		return
	end
	if not hookedScrollBoxes[scrollBox] then
		hookedScrollBoxes[scrollBox] = true
		ScrollUtil.AddAcquiredFrameCallback(scrollBox, function(_, frame)
			if Feature._enabled then
				TrackEntry(frame)
			end
		end)
	end
	if scrollBox.ForEachFrame then
		scrollBox:ForEachFrame(TrackEntry)
	end
end

local function CaptureWindow(window, header, background, fonts)
	local state = windowStates[window]
	if state then
		return state
	end
	state = {
		header = CaptureTexture(header),
		headerGeometry = CaptureGeometry(header),
		background = CaptureTexture(background),
		fonts = {},
		controls = {},
	}
	for key, fontString in pairs(fonts) do
		state.fonts[key] = CaptureFont(fontString)
	end
	if header then
		state.controls.timer = CaptureGeometry(window.SessionTimer, false)
		state.controls.minimize = CaptureGeometry(window.MinimizeButton, false)
		state.controls.settings = CaptureGeometry(window.SettingsDropdown, false)
		state.controls.session = CaptureGeometry(window.SessionDropdown, false)
		state.controls.type = CaptureGeometry(window.DamageMeterTypeDropdown, false)
	end
	windowStates[window] = state
	return state
end

local function ApplyCompactHeaderLayout(window)
	window.Header:SetHeight(COMPACT_HEADER_HEIGHT)

	window.SessionTimer:ClearAllPoints()
	window.SessionTimer:SetPoint("LEFT", window.Header, "LEFT", 1, 0)

	window.MinimizeButton:ClearAllPoints()
	window.MinimizeButton:SetPoint("RIGHT", window.Header, "RIGHT", -3, 0)

	window.SettingsDropdown:ClearAllPoints()
	window.SettingsDropdown:SetPoint("RIGHT", window.MinimizeButton, "LEFT", -2, 0)

	window.SessionDropdown:ClearAllPoints()
	window.SessionDropdown:SetPoint("RIGHT", window.SettingsDropdown, "LEFT", -2, 0)

	window.DamageMeterTypeDropdown:ClearAllPoints()
	window.DamageMeterTypeDropdown:SetPoint("LEFT", window.SessionTimer, "RIGHT", 0, 0)
end

local function EnsureHeaderSeparator(window)
	local separator = headerSeparators[window]
	if separator then
		return separator
	end
	separator = window:CreateTexture(nil, "BACKGROUND", nil, 7)
	separator:SetPoint("BOTTOMLEFT", window.Header, "BOTTOMLEFT", 0, 0)
	separator:SetPoint("BOTTOMRIGHT", window.Header, "BOTTOMRIGHT", 0, 0)
	separator:SetColorTexture(1, 1, 1, 0.08)
	headerSeparators[window] = separator
	return separator
end

local function GetSessionFonts(window)
	return {
		timer = window.SessionTimer,
		typeName = window.DamageMeterTypeDropdown and window.DamageMeterTypeDropdown.TypeName,
		sessionName = window.SessionDropdown and window.SessionDropdown.SessionName,
		notActive = window.MinimizeContainer and window.MinimizeContainer.NotActive,
	}
end

local function StyleSourceWindow(sourceWindow)
	if not Feature._enabled or not sourceWindow then
		return
	end
	local background = sourceWindow.Background
	CaptureWindow(sourceWindow, nil, background, {})
	SetFlatTexture(background, WINDOW_BACKGROUND)
	background:SetAlpha(sourceWindow.GetBackgroundAlpha and sourceWindow:GetBackgroundAlpha() or 1)
	HookScrollBox(sourceWindow.ScrollBox)
	if sourceWindow.ScrollBox and sourceWindow.ScrollBox.ForEachFrame then
		sourceWindow.ScrollBox:ForEachFrame(TrackEntry)
	end
end

local function StyleSessionWindow(window)
	if not Feature._enabled or not window then
		return
	end
	local container = window.MinimizeContainer
	local background = container and container.Background
	local fonts = GetSessionFonts(window)
	local state = CaptureWindow(window, window.Header, background, fonts)
	if state.background and background then
		state.background.regionAlpha = window.GetBackgroundAlpha and window:GetBackgroundAlpha() or background:GetAlpha()
	end
	SetFlatTexture(window.Header, HEADER_BACKGROUND)
	ApplyCompactHeaderLayout(window)
	SetFlatTexture(background, WINDOW_BACKGROUND)
	background:SetAlpha(window.GetBackgroundAlpha and window:GetBackgroundAlpha() or 1)
	for key, fontString in pairs(fonts) do
		ApplyFont(fontString, state.fonts[key])
	end
	local separator = EnsureHeaderSeparator(window)
	separator:SetHeight(GetPixel(window))
	separator:Show()
	HookScrollBox(window.GetScrollBox and window:GetScrollBox())
	TrackEntry(window.GetLocalPlayerEntry and window:GetLocalPlayerEntry())
	StyleSourceWindow(window.GetSourceWindow and window:GetSourceWindow())
end

local function RestoreWindow(window, state)
	if not window or not state then
		return
	end
	local isSession = window.MinimizeContainer ~= nil
	local background = isSession and window.MinimizeContainer.Background or window.Background
	RestoreTexture(isSession and window.Header or nil, state.header)
	RestoreTexture(background, state.background)
	if isSession then
		RestoreGeometry(window.Header, state.headerGeometry)
		RestoreGeometry(window.SessionTimer, state.controls.timer)
		RestoreGeometry(window.MinimizeButton, state.controls.minimize)
		RestoreGeometry(window.SettingsDropdown, state.controls.settings)
		RestoreGeometry(window.SessionDropdown, state.controls.session)
		RestoreGeometry(window.DamageMeterTypeDropdown, state.controls.type)
		local fonts = GetSessionFonts(window)
		for key, fontString in pairs(fonts) do
			RestoreFont(fontString, state.fonts[key])
		end
	end
	local separator = headerSeparators[window]
	if separator then
		separator:Hide()
	end
end

local function HookWindow(window)
	if not window or hookedWindows[window] then
		return
	end
	hookedWindows[window] = true
	local function Restyle(frame)
		if Feature._enabled then
			StyleSessionWindow(frame)
		end
	end
	for _, method in ipairs({ "SetStyle", "SetTextScale", "SetBackgroundAlpha", "SetMinimized" }) do
		if type(window[method]) == "function" then
			hooksecurefunc(window, method, Restyle)
		end
	end
	local sourceWindow = window.GetSourceWindow and window:GetSourceWindow()
	if sourceWindow and not hookedWindows[sourceWindow] then
		hookedWindows[sourceWindow] = true
		sourceWindow:HookScript("OnShow", function(frame)
			if Feature._enabled then
				StyleSourceWindow(frame)
			end
		end)
	end
end

local function ForEachSessionWindow(callback)
	local owner = _G.DamageMeter
	if not owner or not owner.ForEachSessionWindow then
		return
	end
	owner:ForEachSessionWindow(callback)
end

local function GetCharacterSizeStore(create)
	local db = _G.BetterUIDB or NS.DB
	if not db then
		return nil, nil, nil
	end
	-- This key existed only in the local, unshipped prototype.
	db.damageMeterNativeWindowSizes = nil
	local name, realm = UnitFullName("player")
	local characterKey = name and (name .. "-" .. (realm or GetRealmName() or "")) or nil
	if not characterKey then
		return nil, nil, nil
	end
	if create then
		db.damageMeterNativeWindowSizesByCharacter = db.damageMeterNativeWindowSizesByCharacter or {}
		db.damageMeterNativeWindowSizesByCharacter[characterKey] = db.damageMeterNativeWindowSizesByCharacter[characterKey] or {}
	end
	local allSizes = db.damageMeterNativeWindowSizesByCharacter
	return allSizes and allSizes[characterKey], allSizes, characterKey
end

local function CleanupCharacterSizeStore(sizes, allSizes, characterKey)
	if sizes and not next(sizes) and allSizes and characterKey then
		allSizes[characterKey] = nil
		local db = _G.BetterUIDB or NS.DB
		if db and not next(allSizes) then
			db.damageMeterNativeWindowSizesByCharacter = nil
		end
	end
end

local function SyncSecondaryWindowSize(window)
	local owner = _G.DamageMeter
	local primary = owner and owner.GetPrimarySessionWindow and owner:GetPrimarySessionWindow()
	if not Feature._enabled or not window or not primary or window == primary then
		return
	end
	local width, height = owner:GetWidth(), owner:GetHeight()
	if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0 then
		return
	end
	local windowName = window.GetName and window:GetName()
	local sizes = GetCharacterSizeStore(true)
	if not windowName or not sizes then
		return
	end
	if not sizes[windowName] then
		sizes[windowName] = {
			width = window:GetWidth(),
			height = window:GetHeight(),
		}
	end
	if window:GetWidth() == width and window:GetHeight() == height then
		return
	end
	syncingWindowSizes = true
	window:SetSize(width, height)
	syncingWindowSizes = false
end

local function RestoreSecondaryWindowSize(window)
	local owner = _G.DamageMeter
	local primary = owner and owner.GetPrimarySessionWindow and owner:GetPrimarySessionWindow()
	if not window then
		return
	end
	local windowName = window and window.GetName and window:GetName()
	local sizes, allSizes, characterKey = GetCharacterSizeStore(false)
	if window == primary then
		if windowName and sizes then
			sizes[windowName] = nil
			CleanupCharacterSizeStore(sizes, allSizes, characterKey)
		end
		return
	end
	local size = windowName and sizes and sizes[windowName]
	if not size or type(size.width) ~= "number" or type(size.height) ~= "number"
		or size.width ~= size.width or size.height ~= size.height
		or size.width < 200 or size.width > 600 or size.height < 120 or size.height > 400 then
		if size and sizes then
			sizes[windowName] = nil
			CleanupCharacterSizeStore(sizes, allSizes, characterKey)
		end
		return
	end
	window:SetSize(size.width, size.height)
	sizes[windowName] = nil
	CleanupCharacterSizeStore(sizes, allSizes, characterKey)
end

local function SyncAllSecondaryWindowSizes()
	if syncingWindowSizes or not Feature._enabled then
		return
	end
	ForEachSessionWindow(SyncSecondaryWindowSize)
end

local function InstallOwnerHook()
	local owner = _G.DamageMeter
	if not owner or ownerHooked then
		return
	end
	ownerHooked = true
	if type(owner.SetupSessionWindow) == "function" then
		hooksecurefunc(owner, "SetupSessionWindow", function(_, _, windowData)
			local window = windowData and windowData.sessionWindow
			if window then
				HookWindow(window)
				if Feature._enabled then
					StyleSessionWindow(window)
					C_Timer.After(0, function()
						if Feature._enabled then
							SyncSecondaryWindowSize(window)
						end
					end)
				else
					RestoreSecondaryWindowSize(window)
				end
			end
		end)
	end
	owner:HookScript("OnSizeChanged", function()
		if Feature._enabled then
			SyncAllSecondaryWindowSizes()
		end
	end)
end

local function StyleAll()
	InstallOwnerHook()
	ForEachSessionWindow(function(window)
		HookWindow(window)
		StyleSessionWindow(window)
	end)
	SyncAllSecondaryWindowSizes()
end

function Feature:Enable()
	if self._enabled then
		StyleAll()
		return
	end
	self._enabled = true
	if _G.DamageMeter then
		StyleAll()
	elseif C_AddOns and C_AddOns.LoadAddOn then
		pcall(C_AddOns.LoadAddOn, "Blizzard_DamageMeter")
		if _G.DamageMeter then
			StyleAll()
		end
	end
end

function Feature:Disable()
	InstallOwnerHook()
	if not self._enabled then
		ForEachSessionWindow(RestoreSecondaryWindowSize)
		return
	end
	self._enabled = false
	for entry, state in pairs(entryStates) do
		RestoreEntry(entry, state)
	end
	for window, state in pairs(windowStates) do
		RestoreWindow(window, state)
	end
	ForEachSessionWindow(RestoreSecondaryWindowSize)
	-- Capture the current native presentation again after any settings changes
	-- made while the feature was disabled.
	entryStates = setmetatable({}, { __mode = "k" })
	windowStates = setmetatable({}, { __mode = "k" })
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, _, addonName)
	if addonName == "Blizzard_DamageMeter" then
		C_Timer.After(0, function()
			if Feature._enabled then
				StyleAll()
			else
				InstallOwnerHook()
				ForEachSessionWindow(RestoreSecondaryWindowSize)
			end
		end)
	end
end)
