local _, NS = ...
-- Independent spec bars share native rendering, geometry and safe font updates.
local function InitializeRogueBuffBar(name, specID, auraID, prefix, colorKey, fallbackColor)
local Feature = {}
NS.Features[name] = Feature
local AURA_ID = auraID
local host, container, pending, refreshing, queued
local countdownFont, fontMembers, fontSize, fontAlignment, durationFormatter
local preview, editing
local driver = CreateFrame("Frame")
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Eligible()
	if UnitClassBase("player") ~= "ROGUE" then return false end
	local index = GetSpecialization and GetSpecialization()
	if Secret(index) or not index then return false end
	local id = GetSpecializationInfo(index)
	return not Secret(id) and id == specID
end
local function Clamp(key, low, high, fallback)
	local value = tonumber(DB()[key]) or fallback
	return math.max(low, math.min(high, value))
end
local function RendererLoaded()
	if not C_AddOns or not C_AddOns.IsAddOnLoaded then return false end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	return not Secret(loaded) and loaded == true
end
local function RefreshFont()
	local size = Clamp(prefix .. "FontSize", 8, 24, 12)
	local alignment = DB()[prefix .. "TextAlignment"]
	if alignment ~= "LEFT" and alignment ~= "CENTER" then alignment = "RIGHT" end
	if not countdownFont then
		local base = SystemFont_NamePlateCastBar or GameFontHighlight
		local definitions = {}
		for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
			local member = base:GetFontObjectForAlphabet(alphabet)
			if member then
				local file = member:GetFont()
				definitions[#definitions + 1] = { alphabet = alphabet, file = file, height = size, flags = "OUTLINE" }
			end
		end
		countdownFont = CreateFontFamily("BetterUI" .. name:gsub("Bar$", "") .. "CountdownFont", definitions)
		fontMembers = {}
		for _, definition in ipairs(definitions) do
			fontMembers[#fontMembers + 1] = {
				font = countdownFont:GetFontObjectForAlphabet(definition.alphabet), file = definition.file,
			}
		end
		fontSize = size
	elseif fontSize ~= size then
		-- Only our font-family members remain accessible after native aura
		-- ownership transfer. Never revisit the exported countdown FontString.
		for _, member in ipairs(fontMembers) do member.font:SetFont(member.file, size, "OUTLINE") end
		fontSize = size
	end
	if fontAlignment ~= alignment then
		for _, member in ipairs(fontMembers) do member.font:SetJustifyH(alignment) end
		fontAlignment = alignment
	end
end
local function CreateVisuals(button)
	button:SetAllPoints(); button:EnableMouse(false)
	local bar = CreateFrame("StatusBar", nil, button)
	bar:SetAllPoints(button)
	bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")
	local color = NS.BarAppearance and NS.BarAppearance:Color(colorKey) or fallbackColor
	bar:SetStatusBarColor(unpack(color))
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints(bar); background:SetColorTexture(0.12, 0.12, 0.12, 0.9)
	local border = CreateFrame("Frame", nil, button)
	border:SetAllPoints(button); border:SetFrameLevel(bar:GetFrameLevel() + 2)
	for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local line = border:CreateTexture(nil, "OVERLAY"); line:SetColorTexture(0, 0, 0, 1)
		if edge == "TOP" or edge == "BOTTOM" then
			line:SetHeight(2)
			line:SetPoint(edge .. "LEFT", button, edge .. "LEFT", -1, edge == "TOP" and 1 or -1)
			line:SetPoint(edge .. "RIGHT", button, edge .. "RIGHT", 1, edge == "TOP" and 1 or -1)
		else
			line:SetWidth(2)
			line:SetPoint("TOP" .. edge, button, "TOP" .. edge, edge == "LEFT" and -1 or 1, 1)
			line:SetPoint("BOTTOM" .. edge, button, "BOTTOM" .. edge, edge == "LEFT" and -1 or 1, -1)
		end
	end
	local textLayer = CreateFrame("Frame", nil, button)
	textLayer:SetAllPoints(button); textLayer:EnableMouse(false)
	textLayer:SetFrameLevel(border:GetFrameLevel() + 1)
	local text = textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetFontObject(countdownFont); text:SetShadowOffset(0, 0)
	text:SetPoint("LEFT", textLayer, "LEFT", 4, 0)
	text:SetPoint("RIGHT", textLayer, "RIGHT", -4, 0); text:SetTextColor(1, 1, 1)
	return bar, text
end
local function Initialize(button)
	local bar, text = CreateVisuals(button)
	-- The native aura button owns presence, fill and countdown. All art is
	-- beneath it, so absence also hides the background/border. Never touch
	-- renderer-owned bars or text after exporting them, even out of combat.
	button:SetDurationBar(bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
	if not durationFormatter then
		durationFormatter = C_StringUtil.CreateNumericRuleFormatter()
		durationFormatter:AddBreakpoint({ threshold = 0, step = 1,
			rounding = Enum.NumericRuleFormatRounding.Up, format = "%d" })
	end
	button:SetDurationText(text, { textFormatter = durationFormatter })
end
function Feature:Refresh()
	if refreshing then return end
	if InCombatLockdown() then
		pending = true
		if host and (not self._enabled or not Eligible()) then host:SetAlpha(0) end
		return
	end
	refreshing, pending = true, nil
	if not self._enabled or not Eligible() then
		-- SetUnit requires a string even while disabled. SetEnabled(false)
		-- unregisters native aura updates; retain the valid player binding.
		if container then container:SetEnabled(false) end
		if host then host:Hide() end
		refreshing = nil; return
	end
	if self._requestPRD and NS.EnsurePersonalResourceDisplay then
		if NS.EnsurePersonalResourceDisplay({}) then self._requestPRD = nil end
	end
	if C_AddOns and C_AddOns.LoadAddOn then
		if not PersonalResourceDisplayFrame then C_AddOns.LoadAddOn("Blizzard_PersonalResourceDisplay") end
		if not RendererLoaded() then C_AddOns.LoadAddOn("Blizzard_AuraContainer") end
	end
	if not PersonalResourceDisplayFrame or not RendererLoaded() then pending = true; refreshing = nil; return end
	RefreshFont()
	if not host then
		host = CreateFrame("Frame", nil, PersonalResourceDisplayFrame)
		host:EnableMouse(false)
		container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		container:AddAuraSlot("betterui-" .. prefix, "HELPFUL", {
			candidateFilters = { includeSpellIDs = { [AURA_ID] = true } }, initializeFrame = Initialize,
		})
		self.host, self.container = host, container
	end
	-- Same four-unit anchor gap as the old below-combo placement, now above.
	host:SetSize(Clamp("segmentedResourceBarWidth", 100, 400, 200), Clamp(prefix .. "Height", 6, 30, 10))
	local points = NS.GetSegmentedResourceDisplay and NS.GetSegmentedResourceDisplay()
	host:ClearAllPoints()
	if points then host:SetPoint("BOTTOM", points, "TOP", 0, 4)
	else
		host:SetPoint("BOTTOM", PersonalResourceDisplayFrame, "BOTTOM", 0,
			Clamp("segmentedResourceBarHeight", 6, 30, 14) + 4)
	end
	container:SetUnit("player"); container:SetEnabled(not editing); container:Show()
	if editing then
		if not preview then
			preview = CreateFrame("Frame", nil, host)
			local bar, text = CreateVisuals(preview)
			bar:SetMinMaxValues(0, 12); bar:SetValue(8); text:SetText("8")
			self.preview = preview
		end
		preview:SetAlpha(1); preview:Show()
	elseif preview then preview:Hide() end
	host:SetAlpha(1); host:Show()
	refreshing = nil
end
local function QueueRefresh()
	if queued then return end
	queued = true
	C_Timer.After(0, function()
		queued = nil
		if Feature._enabled or pending then Feature:Refresh() end
		if not Feature._enabled and not pending then driver:UnregisterAllEvents() end
	end)
end
function Feature:RequestPrerequisites() self._requestPRD = true end
function Feature:Enable()
	if UnitClassBase("player") ~= "ROGUE" then return end
	self._enabled = true
	if EventRegistry and not self._editCallbacks then
		self._editCallbacks = true
		EventRegistry:RegisterCallback("EditMode.Enter", function() editing = true; QueueRefresh() end, self)
		EventRegistry:RegisterCallback("EditMode.Exit", function()
			editing = false
			if preview then preview:SetAlpha(0) end
			QueueRefresh()
		end, self)
	end
	editing = EditModeManagerFrame and EditModeManagerFrame:IsShown() or false
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do driver:RegisterEvent(event) end
	self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled, self._requestPRD = false, nil
	if self._editCallbacks then
		EventRegistry:UnregisterCallback("EditMode.Enter", self)
		EventRegistry:UnregisterCallback("EditMode.Exit", self)
		self._editCallbacks = nil
	end
	self:Refresh()
	if not pending then driver:UnregisterAllEvents() end
end
driver:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg ~= "Blizzard_AuraContainer" and arg ~= "Blizzard_PersonalResourceDisplay" then return end
	if event == "PLAYER_SPECIALIZATION_CHANGED" and not Secret(arg) and arg ~= "player" then return end
	if event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" then
		-- Spec getters can describe the outgoing spec during dispatch.
		if host then host:SetAlpha(0) end
		if Feature._enabled or pending then QueueRefresh() end
		return
	end
	if Feature._enabled or pending then Feature:Refresh() end
	if not Feature._enabled and not pending then driver:UnregisterAllEvents() end
end)
NS.OnSettingChanged(function()
	if Feature._enabled then Feature:Refresh() end
end)
end

InitializeRogueBuffBar("BladeFlurryBar", 260, 13877, "bladeFlurryBar", "ROGUE_BLADE_FLURRY", { .90, .38, .08 })
InitializeRogueBuffBar("EnvenomBar", 259, 32645, "envenomBar", "ROGUE_ENVENOM", { .22, .65, .12 })
