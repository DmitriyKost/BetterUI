local _, NS = ...
local Feature = {}
NS.Features.BladeFlurryBar = Feature
local AURA_ID = 13877
local host, container, pending, refreshing, queued
local countdownFont
local driver = CreateFrame("Frame")
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Outlaw()
	if UnitClassBase("player") ~= "ROGUE" then return false end
	local index = GetSpecialization and GetSpecialization()
	if Secret(index) or not index then return false end
	local id = GetSpecializationInfo(index)
	return not Secret(id) and id == 260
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
local function Initialize(button)
	if not countdownFont then
		local base = SystemFont_NamePlateCastBar or GameFontHighlight
		local definitions = {}
		for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
			local member = base:GetFontObjectForAlphabet(alphabet)
			if member then
				local file = member:GetFont()
				definitions[#definitions + 1] = { alphabet = alphabet, file = file, height = 12, flags = "OUTLINE" }
			end
		end
		countdownFont = CreateFontFamily("BetterUIBladeFlurryCountdownFont", definitions)
	end
	button:SetAllPoints(); button:EnableMouse(false)
	local bar = CreateFrame("StatusBar", nil, button)
	bar:SetAllPoints(button); bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.90, 0.38, 0.08)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints(bar); background:SetColorTexture(0.12, 0.12, 0.12, 0.9)
	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetFontObject(countdownFont); text:SetShadowOffset(0, 0)
	text:SetPoint("RIGHT", bar, "RIGHT", -4, 0); text:SetJustifyH("RIGHT"); text:SetTextColor(1, 1, 1)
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
	-- The native aura button owns presence, fill and countdown. All art is
	-- beneath it, so absence also hides the background/border. Never touch
	-- renderer-owned bars or text after exporting them, even out of combat.
	button:SetDurationBar(bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
	button:SetDurationText(text, {})
end
function Feature:Refresh()
	if refreshing then return end
	if InCombatLockdown() then
		pending = true
		if host and (not self._enabled or not Outlaw()) then host:SetAlpha(0) end
		return
	end
	refreshing, pending = true, nil
	if not self._enabled or not Outlaw() then
		if container then container:SetEnabled(false); container:SetUnit(nil) end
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
	if not host then
		host = CreateFrame("Frame", nil, PersonalResourceDisplayFrame)
		host:EnableMouse(false)
		container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		container:AddAuraSlot("betterui-blade-flurry", "HELPFUL", {
			candidateFilters = { includeSpellIDs = { [AURA_ID] = true } }, initializeFrame = Initialize,
		})
		self.host, self.container = host, container
	end
	-- Segmented combo points end one unit below the PRD bottom. Matching
	-- their configured width plus identical outward borders preserves bounds.
	host:SetSize(Clamp("segmentedResourceBarWidth", 100, 400, 200), Clamp("bladeFlurryBarHeight", 6, 30, 10))
	host:ClearAllPoints(); host:SetPoint("TOP", PersonalResourceDisplayFrame, "BOTTOM", 0, -4)
	container:SetUnit("player"); container:SetEnabled(true); container:Show()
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
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do driver:RegisterEvent(event) end
	self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled, self._requestPRD = false, nil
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
