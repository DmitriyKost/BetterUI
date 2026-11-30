local _, NS = ...

local Feature = {}
NS.Features.ChatStyle = Feature

-- Keep Blizzard's frame tables, routing and input machinery untouched. Only
-- windows get addon-owned presentation regions. Temporary whispers never
-- expose targets or anchor values to Lua; native font restoration needs reload.
local frames = setmetatable({}, { __mode = "k" })
local art = setmetatable({}, { __mode = "k" })
local fonts = setmetatable({}, { __mode = "k" })
local tabs = setmetatable({}, { __mode = "k" })
local headerLayers = setmetatable({}, { __mode = "k" })
local securityBefore = setmetatable({}, { __mode = "k" })
local securityFields = { "OnEvent", "MessageEventHandler", "SystemEventHandler", "RemoveMessagesByPredicate",
	"historyBuffer", "PackageEntry", "UnpackageEntry", "fontObject", "hasOwnFontObject" }
local hoverOpacity = 1

-- Only fade our existing mirror layers: never rebuild tabs or restore fonts.
function Feature:SetHoverOpacity(value)
	if hoverOpacity == value then return end
	hoverOpacity = value
	for _, layer in pairs(headerLayers) do layer:SetAlpha(value) end
	-- These regions intentionally ignore ancestor alpha to avoid native chat
	-- dimming. Fade them directly; changing just their clip layer cannot work.
	for _, state in pairs(tabs) do
		state.view:SetAlpha(value); state.label:SetAlpha(value); state.underline:SetAlpha(value)
	end
end
function Feature:ForEachHoverFrame(callback)
	for frame in pairs(frames) do callback(frame) end
end
local families, familyCount = {}, 0
local presentationLevel = 0
local presentationStrata = "MEDIUM"
local strataOrder = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5,
	FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local queued
local Queue
local events = CreateFrame("Frame")
local borderSuffixes = { "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
	"LeftTexture", "RightTexture", "TopTexture", "BottomTexture" }
local tabArt = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
	"HighlightLeft", "HighlightMiddle", "HighlightRight" }
local setupEvents = { "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }
local BOTTOM_ALLOWANCE = 2
local MESSAGE_LINE_GAP = 2
local fontChoices = {
	{ key = "default", name = "BetterUI default (Friz Quadrata)", object = "SystemFont_NamePlateCastBar" },
	{ key = "arial", name = "Arial Narrow", object = "Number12Font" },
	{ key = "morpheus", name = "Morpheus", object = "QuestFont_Large" },
	{ key = "skurri", name = "Skurri", object = "NumberFont_Outline_Huge" },
}

local function SelectedFont()
	local key = (NS.DB or _G.BetterUIDB or {}).chatFont
	for _, choice in ipairs(fontChoices) do if key == choice.key then return choice end end
	return fontChoices[1]
end

function Feature:GetFontChoices() return fontChoices end
function Feature:GetFontKey() return SelectedFont().key end
function Feature:GetFontLabel() return SelectedFont().name end

local function Secret(value) return issecretvalue and issecretvalue(value) end
local function PublicNumber(value) return not Secret(value) and type(value) == "number" end

local function Family(height, input)
	local choice = SelectedFont()
	local cacheKey = choice.key .. ":" .. height .. (input and ":input" or "")
	if families[cacheKey] then return families[cacheKey] end
	local base = _G[choice.object] or _G.SystemFont_NamePlateCastBar
	if not base or not base.GetFontObjectForAlphabet or not CreateFontFamily then return nil end
	local members = {}
	for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
		local member = base:GetFontObjectForAlphabet(alphabet)
		-- Editable text can use the Roman member for Cyrillic keystrokes on a
		-- Roman input locale. Its Cyrillic counterpart also contains Latin:
		-- use it for the input's Roman slot, retaining all Asian family members.
		if input and alphabet == "roman" then member = base:GetFontObjectForAlphabet("russian") or member end
		if member then
			local file, _, flags = member:GetFont()
			if not Secret(file) and not Secret(flags) and type(file) == "string" then
				-- Keep the native renderer flags (including SLUG on current
				-- clients). Replacing the whole set with OUTLINE changes glyph
				-- rasterization, most noticeably on small header labels.
				flags = type(flags) == "string" and flags or ""
				if not flags:find("OUTLINE", 1, true) then flags = flags == "" and "OUTLINE" or (flags .. ", OUTLINE") end
				members[#members + 1] = { alphabet = alphabet, file = file, height = height, flags = flags }
			end
		end
	end
	if #members == 0 then return nil end
	familyCount = familyCount + 1
	families[cacheKey] = CreateFontFamily("BetterUIChatFont" .. familyCount, members)
	return families[cacheKey]
end

local function CaptureFont(object)
	if not object then return nil end
	if object.IsForbidden and object:IsForbidden() then return nil end
	local file, height, flags = object:GetFont()
	local font = object:GetFontObject()
	local horizontal, vertical = object:GetJustifyH(), object:GetJustifyV()
	if Secret(file) or Secret(height) or Secret(flags) or Secret(font)
		or Secret(horizontal) or Secret(vertical)
		or type(file) ~= "string" or type(height) ~= "number" or height <= 0 then return nil end
	return { file = file, height = height, flags = flags or "", font = font, horizontal = horizontal, vertical = vertical }
end

local function ApplyFont(object, height, input)
	if not object then return end
	local state = fonts[object]
	if not state then
		state = { saved = CaptureFont(object) }
		if not state.saved then return end
		fonts[object] = state
	elseif not state.active then
		state.saved = CaptureFont(object)
		if not state.saved then return end
	end
	local family = Family(height or state.saved.height, input)
	if not family then return end
	state.active = true
	object:SetFontObject(family)
	object:SetJustifyH(state.saved.horizontal)
	object:SetJustifyV(state.saved.vertical)
	return object
end

local function RestoreFont(object)
	local state = fonts[object]
	if not state or not state.active then return end
	state.active = false
	if state.saved.font then object:SetFontObject(state.saved.font) end
	object:SetFont(state.saved.file, state.saved.height, state.saved.flags)
	object:SetJustifyH(state.saved.horizontal)
	object:SetJustifyV(state.saved.vertical)
end

local function CapturePoints(region)
	local count = region:GetNumPoints()
	if not PublicNumber(count) or count < 1 then return nil end
	local points = {}
	for index = 1, count do
		local point, relative, relativePoint, x, y = region:GetPoint(index)
		if Secret(point) or Secret(relative) or Secret(relativePoint) or not PublicNumber(x) or not PublicNumber(y)
			or type(point) ~= "string" or type(relativePoint) ~= "string" then return nil end
		points[#points + 1] = { point, relative, relativePoint, x, y }
	end
	return points
end

local function RestoreClip(state)
	local clip = state.clip
	if not clip or not clip.active or clip.container:IsForbidden() then return end
	clip.container:ClearAllPoints()
	for _, point in ipairs(clip.points) do clip.container:SetPoint(unpack(point, 1, 5)) end
	clip.active = false
end

local function StyleClip(frame, state)
	local container = frame.FontStringContainer
	if Secret(container) or not container or container:IsForbidden() then return end
	if state.clip and state.clip.container ~= container then RestoreClip(state); state.clip = nil end
	if not state.clip or not state.clip.active then
		local points = CapturePoints(container)
		if not points then return end
		state.clip = { container = container, points = points }
	end
	-- Blizzard positions messages against the original chat frame, not this
	-- clipping child. Extend only its lower clip edge for outlines/descenders;
	-- never change row baselines, scroll offsets or clipping at the header.
	container:ClearAllPoints()
	container:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	container:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, -BOTTOM_ALLOWANCE)
	state.clip.active = true
end

local function TabColor(tab, selected)
	local state = tabs[tab]
	if not state or not state.active or Secret(selected) then return end
	state.selected = selected and true or false
	if selected then state.label:SetTextColor(1, 0.82, 0.20, 1)
	else state.label:SetTextColor(0.85, 0.85, 0.85, 1) end
	-- Text color's alpha can restore opacity during late startup/selection
	-- updates, after the hover fade already settled at zero.
	state.label:SetAlpha(hoverOpacity)
	state.underline:SetShown(state.selected)
end

local function HideTabText(state)
	if InCombatLockdown() then Feature._pending = true; return end
	if state.text.IsForbidden and state.text:IsForbidden() then return end
	state.settingVisibility = true
	state.text:Hide()
	state.settingVisibility = false
end

local function RestoreTabText(state)
	if state.text.IsForbidden and state.text:IsForbidden() then return end
	state.settingVisibility = true
	state.text:SetShown(state.nativeShown)
	state.settingVisibility = false
end

local function SetHiddenAlpha(region, state)
	if region.IsForbidden and region:IsForbidden() then return end
	state.setting = true
	region:SetAlpha(0)
	state.setting = false
end

local function MaskArt(region, replacement, cosmeticDuringCombat)
	if not region or (region.IsForbidden and region:IsForbidden()) then return end
	local state = art[region]
	if not state then
		local alpha = region:GetAlpha()
		if not PublicNumber(alpha) then
			if not cosmeticDuringCombat then return end
			alpha = 0 -- Native chat scrollbars initialize at zero alpha.
		end
		state = { alpha = alpha }
		art[region] = state
		hooksecurefunc(region, "SetAlpha", function(_, value)
			if state.setting or not state.active then return end
			if PublicNumber(value) then state.alpha = value
			elseif not state.cosmeticDuringCombat then return end
			if not Feature._enabled then return end
			if state.replacement then state.replacement:SetAlpha(value) end
			if InCombatLockdown() and not state.cosmeticDuringCombat then Feature._pending = true; return end
			SetHiddenAlpha(region, state)
		end)
	elseif not state.active then
		local alpha = region:GetAlpha()
		if not PublicNumber(alpha) then
			if not cosmeticDuringCombat then return end
			alpha = 0
		end
		state.alpha = alpha
	end
	state.active, state.replacement = true, replacement
	state.cosmeticDuringCombat = cosmeticDuringCombat == true
	if replacement then replacement:SetAlpha(state.alpha) end
	SetHiddenAlpha(region, state)
	return region
end

local function StyleScrollBar(frame, state)
	local bar = frame.ScrollBar
	if Secret(bar) or not bar or (bar.IsForbidden and bar:IsForbidden()) then return end
	if (NS.DB or _G.BetterUIDB or {}).chatHideScrollBar then
		-- Keep IsShown/native scroll logic intact: it also gates the sibling
		-- jump-to-bottom button. Hide visuals only, with no geometry/font work.
		local masked = MaskArt(bar, nil, true)
		if masked then
			for _, region in ipairs(state.regions) do if region == masked then return end end
			state.regions[#state.regions + 1] = masked
		end
	else
		local saved = art[bar]
		if saved and saved.active then
			saved.active, saved.replacement = false, nil
			bar:SetAlpha(saved.alpha)
		end
	end
end

local function Restore(state)
	-- Deactivate the tab hooks before any native geometry/font/alpha setters.
	-- Those setters can synchronously refresh its visibility and label even
	-- when another window is being restored or reused as a temporary frame.
	local savedTab = state.tab and tabs[state.tab]
	if savedTab then savedTab.active = false end
	if state.messageFrame.IsForbidden and state.messageFrame:IsForbidden() then
		state.body:Hide(); state.header:Hide()
		if state.inputBackground then state.inputBackground:Hide() end
		if savedTab then savedTab.view:Hide() end
		return
	end
	RestoreClip(state)
	for _, region in ipairs(state.regions) do
		local saved = art[region]
		if saved and saved.active then
			saved.active, saved.replacement = false, nil
			region:SetAlpha(saved.alpha)
		end
	end
	state.body:Hide(); state.header:Hide()
	if state.inputBackground then state.inputBackground:Hide() end
	for _, object in ipairs(state.fonts or {}) do
		if state.temporary then
			-- A released pop-out is reused via Blizzard's CopyChatSettings.
			-- Do not restore inherited native fonts live: that path froze the
			-- client. Re-capture the copied settings on the next attachment.
			if fonts[object] then fonts[object].active = false end
		else RestoreFont(object) end
	end
	if state.spacingActive then
		state.messageFrame:SetSpacing(state.nativeSpacing)
		state.spacingActive = false
	end
	if savedTab then
		RestoreTabText(savedTab)
		savedTab.label:Hide()
		savedTab.underline:Hide()
		savedTab.view:Hide()
	end
end

local function UpdateTabLabel(tab, state)
	if not Feature._enabled or not state.active then return end
	if InCombatLockdown() then Feature._pending = true; return end
	if state.text.IsForbidden and state.text:IsForbidden() then state.label:Hide(); return end
	local text = state.text:GetText()
	if Secret(text) or (text ~= nil and type(text) ~= "string") then
		state.label:Hide()
		state.fallback = true
		RestoreTabText(state)
		return
	end
	state.fallback = false
	HideTabText(state)
	state.label:SetText(text or "")
	state.label:SetShown(state.nativeShown)
end

local function SyncTabVisibility(tab, state)
	if not Feature._enabled or not state.active then state.view:Hide(); return end
	if tab.IsForbidden and tab:IsForbidden() then state.view:Hide(); return end
	local shown = tab:IsShown()
	state.view:SetShown(not Secret(shown) and shown and true or false)
end

local function HeaderLayer(parent)
	local source = parent
	local dock = _G.GENERAL_CHAT_DOCK
	local scroll = dock and dock.scrollFrame
	if scroll and parent == scroll:GetScrollChild() then source = scroll end
	local layer = headerLayers[source]
	if not layer then
		-- No native tab/dock ancestors: the live color comparison showed that
		-- context attenuates even solid-color textures despite alpha=1.
		layer = CreateFrame("Frame", nil, UIParent)
		layer:SetAllPoints(source)
		layer:SetClipsChildren(true)
		layer:SetIgnoreParentAlpha(true)
		layer:SetAlpha(hoverOpacity)
		layer:EnableMouse(false)
		headerLayers[source] = layer
		local function Visibility()
			if source.IsForbidden and source:IsForbidden() then layer:Hide(); return end
			local visible = source:IsVisible()
			layer:SetShown(Feature._enabled and not Secret(visible) and visible and true or false)
		end
		if source ~= UIParent then
			hooksecurefunc(source, "Show", Visibility)
			hooksecurefunc(source, "Hide", Visibility)
			hooksecurefunc(source, "SetShown", Visibility)
		end
	end
	layer:SetFrameStrata(presentationStrata)
	layer:SetFrameLevel(presentationLevel)
	local visible = source:IsVisible()
	layer:SetShown(Feature._enabled and not Secret(visible) and visible and true or false)
	return layer
end

local function StyleTab(tab, text, frame)
	if (tab.IsForbidden and tab:IsForbidden()) or (text.IsForbidden and text:IsForbidden()) then return end
	-- Copy geometry, not native container parenting/rendering state.
	local parent = tab:GetParent()
	if Secret(parent) or not parent or (parent.IsForbidden and parent:IsForbidden()) then return end
	local layer = HeaderLayer(parent)
	local family = Family(12)
	if not family then return end
	local state = tabs[tab]
	if not state then
		local nativeShown = text:IsShown()
		if Secret(nativeShown) then return end
		local view = CreateFrame("Frame", nil, layer)
		view:SetAllPoints(tab)
		local level = tab:GetFrameLevel()
		if PublicNumber(level) then view:SetFrameLevel(level + 1) end
		view:SetIgnoreParentAlpha(true)
		view:SetAlpha(hoverOpacity)
		view:EnableMouse(false)
		local label = view:CreateFontString(nil, "OVERLAY")
		label:SetFontObject(family)
		label:SetAllPoints(text)
		label:SetJustifyH("CENTER"); label:SetJustifyV("MIDDLE")
		label:SetWordWrap(false)
		label:SetIgnoreParentAlpha(true)
		label:SetAlpha(hoverOpacity)
		local underline = view:CreateTexture(nil, "OVERLAY")
		underline:SetPoint("BOTTOMLEFT", tab, "BOTTOMLEFT", 6, 1)
		underline:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -6, 1)
		underline:SetHeight(2)
		underline:SetColorTexture(1, 0.82, 0.20, 1)
		underline:SetIgnoreParentAlpha(true)
		underline:SetAlpha(hoverOpacity)
		state = { text = text, label = label, underline = underline, view = view, nativeShown = nativeShown }
		tabs[tab] = state
		local function NativeVisibility(shown)
			if not Feature._enabled or state.settingVisibility or not state.active or Secret(shown) then return end
			if text.IsForbidden and text:IsForbidden() then return end
			state.nativeShown = shown and true or false
			if state.fallback then return end
			state.label:SetShown(state.nativeShown)
			HideTabText(state)
		end
		hooksecurefunc(text, "Show", function() NativeVisibility(true) end)
		hooksecurefunc(text, "Hide", function() NativeVisibility(false) end)
		hooksecurefunc(text, "SetShown", function(_, shown) NativeVisibility(shown) end)
		-- Button:SetText updates its FontString internally, so observe both
		-- setters. Read only public labels; never store whisper identities.
		hooksecurefunc(tab, "SetText", function() UpdateTabLabel(tab, state) end)
		hooksecurefunc(text, "SetText", function() UpdateTabLabel(tab, state) end)
		hooksecurefunc(tab, "Show", function() SyncTabVisibility(tab, state) end)
		hooksecurefunc(tab, "Hide", function() SyncTabVisibility(tab, state) end)
		hooksecurefunc(tab, "SetShown", function() SyncTabVisibility(tab, state) end)
		hooksecurefunc(tab, "SetParent", function()
			if not state.active then return end
			state.view:Hide()
			Queue()
		end)
	end
	state.label:SetFontObject(family)
	state.label:SetAlpha(hoverOpacity)
	state.label:SetJustifyH("CENTER"); state.label:SetJustifyV("MIDDLE")
	if state.view:GetParent() ~= layer then state.view:SetParent(layer) end
	-- Chat windows are top-level frames: selection can raise them above the
	-- tab dock. Keep our labels above the highest styled window's header,
	-- not merely above the tab's frame level at initial creation.
	local tabLevel = tab:GetFrameLevel()
	state.view:SetFrameStrata(presentationStrata)
	state.view:SetFrameLevel(PublicNumber(tabLevel) and math.max(presentationLevel + 1, tabLevel + 1) or (presentationLevel + 1))
	if not state.active then
		local nativeShown = text:IsShown()
		if Secret(nativeShown) then return end
		state.nativeShown = nativeShown
	end
	state.active = true
	SyncTabVisibility(tab, state)
	UpdateTabLabel(tab, state)
	local docked = frame.isDocked
	if not Secret(docked) then
		local selected = not docked
		if docked then
			local current = FCFDock_GetSelectedWindow and _G.GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
			if Secret(current) then return end
			selected = current == frame
		end
		TabColor(tab, selected)
	end
	return state
end

local function IsPermanent(frame)
	if not frame or (frame.IsForbidden and frame:IsForbidden()) then return false end
	local temporary = frame.isTemporary
	return not Secret(temporary) and not temporary
end

local function CanStyle(frame)
	if IsPermanent(frame) then return true end
	if not frame or (frame.IsForbidden and frame:IsForbidden()) then return false end
	local temporary, chatType, inUse = frame.isTemporary, frame.chatType, frame.inUse
	return not Secret(temporary) and temporary == true and not Secret(chatType)
		and (chatType == "WHISPER" or chatType == "BN_WHISPER")
		and not Secret(inUse) and inUse == true
end

local function EachChatFrame(callback)
	local seen = {}
	local function Visit(name)
		if Secret(name) or type(name) ~= "string" or not name:match("^ChatFrame%d+$") then return end
		local frame = _G[name]
		if not Secret(frame) and frame and not seen[frame] then
			seen[frame] = true; callback(frame, name)
		end
	end
	for index = 1, NUM_CHAT_WINDOWS or 10 do Visit("ChatFrame" .. index) end
	-- Pop-outs start beyond MaxChatWindows and are recycled by Blizzard.
	for _, name in ipairs(_G.CHAT_FRAMES or {}) do Visit(name) end
end

local function Style(frame, name)
	if frame.IsForbidden and frame:IsForbidden() then
		local state = frames[frame]
		if state then
			state.body:Hide(); state.header:Hide()
			if state.inputBackground then state.inputBackground:Hide() end
			local tab = state.tab and tabs[state.tab]
			if tab then tab.active = false; tab.view:Hide() end
		end
		return
	end
	if not CanStyle(frame) then
		if frames[frame] then Restore(frames[frame]) end
		return
	end
	local temporary = not IsPermanent(frame)
	if issecurevariable and not securityBefore[frame] then
		local snapshot = {}
		for _, key in ipairs(securityFields) do
			local secure, owner = issecurevariable(frame, key)
			snapshot[key] = { secure = secure, owner = owner }
		end
		securityBefore[frame] = snapshot
	end
	local background = _G[name .. "Background"]
	if not background then return end
	local state = frames[frame]
	if not state then
		state = { regions = {}, fonts = {}, inputLabels = {}, messageFrame = frame }
		state.body = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
		-- Meet the actual message viewport, not native art's 3-unit overscan.
		state.body:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 0)
		state.body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 15, -BOTTOM_ALLOWANCE)
		state.body:SetColorTexture(0.12, 0.12, 0.12, 0.90)
		state.header = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
		state.header:SetPoint("BOTTOMLEFT", state.body, "TOPLEFT", 0, 0)
		state.header:SetPoint("BOTTOMRIGHT", state.body, "TOPRIGHT", 0, 0)
		state.header:SetHeight(28)
		state.header:SetColorTexture(0.10, 0.10, 0.10, 0.65)
		frames[frame] = state
	end
	if state.temporary ~= nil and state.temporary ~= temporary then Restore(state) end
	state.temporary = temporary
	-- Rebuild references, not regions/hooks, after a frame has been reused.
	state.regions = {}
	local function Add(region, replacement)
		local masked = MaskArt(region, replacement)
		if masked then state.regions[#state.regions + 1] = masked end
	end
	Add(background, state.body)
	StyleScrollBar(frame, state)
	for _, suffix in ipairs(borderSuffixes) do Add(_G[name .. suffix]) end
	local tab = _G[name .. "Tab"]
	if tab then
		for _, key in ipairs(tabArt) do Add(tab[key]) end
		local text = tab.Text
		if text then
			if StyleTab(tab, text, frame) then
				state.tab = tab
			end
		end
	end
	if not state.spacingActive then
		local spacing = frame:GetSpacing()
		state.nativeSpacing = PublicNumber(spacing) and spacing or nil
	end
	local currentFont = temporary and CaptureFont(frame)
	local object = state.nativeSpacing ~= nil and (not temporary or currentFont)
		and ApplyFont(frame, currentFont and currentFont.height)
	if object and not state.messageFont then state.fonts[#state.fonts + 1] = object; state.messageFont = true end
	if object then
		frame:SetSpacing(state.nativeSpacing + MESSAGE_LINE_GAP)
		state.spacingActive = true
	end
	if not temporary then StyleClip(frame, state) end
	-- Only the window's named input: no focus, text, anchor getters,
	-- secure mixin calls, or script hooks on potentially restricted edit boxes.
	local editBox = _G[name .. "EditBox"]
	if editBox and not (editBox.IsForbidden and editBox:IsForbidden()) then
		if not state.inputBackground then
			state.inputBackground = editBox:CreateTexture(nil, "BACKGROUND", nil, -8)
			-- Decorative surfaces share exact edges; the native edit box keeps
			-- its own geometry, focus handling and click bounds.
			state.inputBackground:SetPoint("TOPLEFT", state.body, "BOTTOMLEFT", 0, 0)
			state.inputBackground:SetPoint("TOPRIGHT", state.body, "BOTTOMRIGHT", 0, 0)
			state.inputBackground:SetColorTexture(0.10, 0.10, 0.10, 0.85)
		end
		for _, suffix in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
			Add(_G[name .. "EditBox" .. suffix])
		end
		local currentInputFont = temporary and CaptureFont(editBox)
		local messageFont = fonts[frame]
		local inputHeight = currentFont and currentFont.height or messageFont and messageFont.saved and messageFont.saved.height
		local inputFont = (not temporary or currentInputFont) and ApplyFont(editBox, inputHeight or (currentInputFont and currentInputFont.height), true)
		local inputState = fonts[editBox]
		-- The native baseline stays fixed below the chat frame. Allow space
		-- below it for descenders and outline, not just nominal font height.
		local panelHeight = math.max(26, math.min(40, (inputHeight or currentInputFont and currentInputFont.height
			or inputState and inputState.saved and inputState.saved.height or 14) + 12))
		state.inputBackground:SetHeight(panelHeight)
		state.header:SetHeight(panelHeight)
		state.inputBackground:Show()
		if inputFont and not state.inputFont then state.fonts[#state.fonts + 1] = inputFont; state.inputFont = true end
		for _, key in ipairs({ "header", "headerSuffix", "languageHeader", "prompt", "NewcomerHint" }) do
			local label = editBox[key]
			local labelFont = (not temporary or CaptureFont(label)) and ApplyFont(label)
			if labelFont and not state.inputLabels[labelFont] then
				state.fonts[#state.fonts + 1] = labelFont
				state.inputLabels[labelFont] = true
			end
		end
	end
	state.body:Show(); state.header:Show()
end

function Feature:PrintTaintDiagnostics()
	if not NS.Print then return end
	if not issecurevariable then NS.Print("Chat security checks are unavailable on this client."); return end
	local checked, insecure = 0, 0
	local messages = { "Chat security flags only; no message/sender/history contents are inspected." }
	local function Check(label, object, key, before)
		local secure, owner = issecurevariable(object, key)
		checked = checked + 1
		if secure == false then
			insecure = insecure + 1
			local source = not Secret(owner) and type(owner) == "string" and owner or "unknown"
			local initial = before and before[key]
			local baseline = initial and (initial.secure and "; secure before styling" or "; already insecure before styling") or ""
			messages[#messages + 1] = label .. "." .. key .. ": " .. source .. baseline
		end
	end
	for _, key in ipairs({ "FCF_RemoveAllMessagesFromChanSender", "ChatHistory_GetAllAccessIDsByChanSender", "SELECTED_CHAT_FRAME", "ReportFrame" }) do Check("global", _G, key) end
	local seen = {}
	local function Chat(frame, label)
		if not frame or Secret(frame) or seen[frame] or frame.IsForbidden and frame:IsForbidden() then return end
		seen[frame] = true
		for _, key in ipairs(securityFields) do Check(label, frame, key, securityBefore[frame]) end
	end
	for index = 1, NUM_CHAT_WINDOWS or 10 do Chat(_G["ChatFrame" .. index], "ChatFrame" .. index) end
	local temporary = 0
	for frame in pairs(frames) do
		if not seen[frame] then temporary = temporary + 1; Chat(frame, "ExtraChat" .. temporary) end
	end
	local report = _G.ReportFrame
	if report and not Secret(report) and not (report.IsForbidden and report:IsForbidden()) then
		for _, key in ipairs({ "SendReport", "reportInfo" }) do Check("ReportFrame", report, key) end
	end
	messages[#messages + 1] = "Chat security: " .. checked .. " fields checked, " .. insecure .. " insecure. These flags are leads, not proof of the first taint source."
	-- Emit only after collection so printing our own public diagnostic lines
	-- cannot change the chat state being measured partway through the snapshot.
	for _, message in ipairs(messages) do NS.Print(message) end
end

function Feature:RefreshSettings()
	local db = NS.DB or _G.BetterUIDB or {}
	if db.enableChatStyle then self:Enable() else self:Disable() end
end
function Feature:RefreshScrollbarSettings()
	if not self._enabled then return end
	if InCombatLockdown() then self._pending = true; return end
	EachChatFrame(function(frame)
		if frames[frame] and CanStyle(frame) then StyleScrollBar(frame, frames[frame]) end
	end)
end

-- Explicit, temporary visual comparison; never runs during normal styling.
local fontProbe
function Feature:ToggleFontProbe()
	if fontProbe and fontProbe:IsShown() then
		fontProbe:Hide()
		for _, state in pairs(tabs) do if state.probe then state.probe:Hide() end end
		return
	end
	if InCombatLockdown() then NS.Print("Leave combat before opening the chat font comparison."); return end
	if not fontProbe then
		fontProbe = CreateFrame("Frame", nil, UIParent)
		fontProbe:SetFrameStrata("TOOLTIP")
		fontProbe:SetSize(360, 150)
		fontProbe:SetPoint("CENTER", UIParent, "CENTER")
		fontProbe:EnableMouse(false)
		local background = fontProbe:CreateTexture(nil, "BACKGROUND")
		background:SetAllPoints(fontProbe); background:SetColorTexture(0.08, 0.08, 0.08, 1)
		local function Label(font, text, y)
			local label = fontProbe:CreateFontString(nil, "OVERLAY")
			label:SetFontObject(font); label:SetPoint("TOPLEFT", 16, y)
			label:SetTextColor(1, 0.82, 0.20, 1); label:SetText(text)
			return label
		end
		Label(GameFontHighlight, "Gold rendering comparison", -12)
		fontProbe.sample = Label(Family(12) or GameFontHighlight, "Chat family: General — party/raid", -45)
		Label(GameFontHighlight, "Native font: General — party/raid", -75)
		Label(GameFontHighlightSmall, "Toggle with /bui chattest", -120)
		local square = fontProbe:CreateTexture(nil, "OVERLAY")
		square:SetSize(16, 16); square:SetPoint("TOPRIGHT", -16, -12)
		square:SetColorTexture(1, 0.82, 0.20, 1)
	end
	fontProbe.sample:SetFontObject(Family(12) or GameFontHighlight)
	fontProbe.sample:SetTextColor(1, 0.82, 0.20, 1)
	fontProbe:Show()
	for _, state in pairs(tabs) do
		if state.active and state.view:IsVisible() then
			if not state.probe then
				state.probe = state.view:CreateTexture(nil, "OVERLAY")
				state.probe:SetSize(8, 8)
				state.probe:SetPoint("RIGHT", state.view, "RIGHT", -2, 0)
				state.probe:SetColorTexture(1, 0.82, 0.20, 1)
			end
			state.probe:Show()
		end
	end
	NS.Print("Compare the gold squares beside the tabs with the floating square and both font samples. /bui chattest hides the comparison.")
end

-- Read-only diagnostics for live rendering problems that mocks cannot expose.
-- No message contents, input text or whisper identities are inspected.
function Feature:PrintDiagnostics()
	local function Value(value)
		if Secret(value) then return "restricted" end
		if type(value) == "number" then return ("%.3f"):format(value) end
		if type(value) == "string" or type(value) == "boolean" or value == nil then return tostring(value) end
		return "object"
	end
	local function Values(...)
		local parts = {}
		for index = 1, select("#", ...) do parts[index] = Value(select(index, ...)) end
		return table.concat(parts, ",")
	end
	local current = FCFDock_GetSelectedWindow and _G.GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
	NS.Print("Chat debug: enabled=" .. Value(self._enabled) .. ", selected window restricted=" .. Value(Secret(current) and true or false))
	for index = 1, NUM_CHAT_WINDOWS or 10 do
		local tab = _G["ChatFrame" .. index .. "Tab"]
		local state = tab and tabs[tab]
		if state and state.active and state.view:IsVisible() then
			local selected = not Secret(current) and current == _G["ChatFrame" .. index]
			NS.Print("Tab " .. index .. ": nativeSelected=" .. Value(selected) .. ", cachedSelected=" .. Value(state.selected)
				.. ", tabAlpha=" .. Value(tab:GetAlpha()) .. ", viewAlpha=" .. Value(state.view:GetAlpha())
				.. ", viewEffectiveAlpha=" .. Value(state.view:GetEffectiveAlpha())
				.. ", tabLevel=" .. Value(tab:GetFrameLevel())
				.. ", windowLevel=" .. Value(_G["ChatFrame" .. index]:GetFrameLevel())
				.. ", strata tab/view/window=" .. Values(tab:GetFrameStrata(), state.view:GetFrameStrata(), _G["ChatFrame" .. index]:GetFrameStrata()))
			NS.Print("  label shown/visible/alpha=" .. Values(state.label:IsShown(), state.label:IsVisible(), state.label:GetAlpha())
				.. ", RGBA=" .. Values(state.label:GetTextColor()))
			NS.Print("  font=" .. Values(state.label:GetFont()) .. ", level=" .. Value(state.view:GetFrameLevel())
				.. ", ignoreParentAlpha=" .. Value(state.view:IsIgnoringParentAlpha())
				.. ", underlineShown=" .. Value(state.underline:IsShown()))
			local labelText = state.label:GetText()
			if not Secret(labelText) and type(labelText) == "string" then
				NS.Print("  public tab text=" .. labelText:gsub("|", "||"))
			end
		end
	end
end

function Feature:Apply()
	if InCombatLockdown() then self._pending = true; return end
	self._pending = nil
	if not self._enabled then
		for _, state in pairs(frames) do Restore(state) end
		for _, layer in pairs(headerLayers) do layer:Hide() end
		return
	end
	presentationLevel = 0
	-- The visual comparison is bright at TOOLTIP but attenuated at LOW.
	-- Use the lowest normal UI stratum above LOW, not a permanent tooltip.
	presentationStrata = "MEDIUM"
	EachChatFrame(function(frame)
		if CanStyle(frame) then
			local level = frame:GetFrameLevel()
			if PublicNumber(level) then presentationLevel = math.max(presentationLevel, level + 1) end
			local strata = frame:GetFrameStrata()
			if not Secret(strata) and type(strata) == "string" and strataOrder[strata]
				and strataOrder[strata] > strataOrder[presentationStrata] then presentationStrata = strata end
		end
	end)
	EachChatFrame(Style)
end

Queue = function()
	if not Feature._enabled then return end
	if InCombatLockdown() then Feature._pending = true; return end
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = nil; Feature:Apply() end)
end

function Feature:Enable()
	self._enabled = true
	if not self._hooks then
		self._hooks = true
		-- Native lifecycle observations only: no message/input scripts or global fade-function hooks.
		for _, name in ipairs({ "FCF_OpenNewWindow", "FCF_OpenTemporaryWindow", "FCF_SetTemporaryWindowType", "FCF_Close", "FCF_DockUpdate", "FCFDock_SelectWindow" }) do
			if type(_G[name]) == "function" then hooksecurefunc(name, Queue) end
		end
		if type(FCFTab_UpdateColors) == "function" then hooksecurefunc("FCFTab_UpdateColors", TabColor) end
		if type(FCF_SetChatWindowFontSize) == "function" then
			hooksecurefunc("FCF_SetChatWindowFontSize", function(_, frame)
				if not Feature._enabled or Secret(frame) then return end
				frame = frame or (FCF_GetCurrentChatFrame and FCF_GetCurrentChatFrame()) or _G.SELECTED_CHAT_FRAME
				local state = frame and frames[frame]
				local fontState = frame and fonts[frame]
				if state and fontState and CanStyle(frame) then
					local current = CaptureFont(frame)
					if current then
						-- A size selection must not save our styled file/flags as
						-- the native font to restore when disabling later.
						fontState.saved.height = current.height
					end
					Queue()
				end
			end)
		end
	end
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	for _, event in ipairs(setupEvents) do events:RegisterEvent(event) end
	self:Apply()
	-- Let startup finish before settling every tab, including unselected ones.
	Queue()
end

function Feature:Disable()
	if not self._enabled and not self._pending then return end
	self._enabled = false
	if fontProbe then fontProbe:Hide() end
	for _, state in pairs(tabs) do if state.probe then state.probe:Hide() end end
	for _, event in ipairs(setupEvents) do events:UnregisterEvent(event) end
	self:Apply()
	if not self._pending then events:UnregisterEvent("PLAYER_REGEN_ENABLED") end
end

events:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		if Feature._pending then Feature:Apply() end
		if not Feature._enabled and not Feature._pending then events:UnregisterEvent("PLAYER_REGEN_ENABLED") end
	else
		Queue()
	end
end)
