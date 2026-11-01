local _, NS = ...
local Feature = {}
NS.Features.ManaTeaBar = Feature
local AURA_ID = 115867
local host, container, formatter, pending, refreshing
local bars = {}
local sharedFont, fontSize, fontMembers
local driver = CreateFrame("Frame")
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Mistweaver()
	if UnitClassBase("player") ~= "MONK" then return false end
	local index = GetSpecialization()
	if Secret(index) or not index then return false end
	local id = GetSpecializationInfo(index)
	return not Secret(id) and id == 270
end
local function Clamp(key, minimum, maximum, fallback)
	local value = tonumber(DB()[key]) or fallback
	return math.max(minimum, math.min(maximum, value))
end
local function Load(addon)
	if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn(addon) end
end
local function AuraRendererLoaded()
	if not C_AddOns or not C_AddOns.IsAddOnLoaded then return false end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	return not Secret(loaded) and loaded == true
end
local function RefreshFont()
	local size = Clamp("manaTeaBarFontSize", 8, 24, 12)
	if not sharedFont then
		local base = SystemFont_NamePlateCastBar or GameFontHighlight
		local definitions = {}
		for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
			local member = base:GetFontObjectForAlphabet(alphabet)
			if member then
				local file, _, flags = member:GetFont()
				definitions[#definitions + 1] = { alphabet = alphabet, file = file, height = size, flags = flags or "" }
			end
		end
		sharedFont = CreateFontFamily("BetterUIManaTeaBarFont", definitions)
		fontMembers = {}
		for _, definition in ipairs(definitions) do
			fontMembers[#fontMembers + 1] = { font = sharedFont:GetFontObjectForAlphabet(definition.alphabet),
				file = definition.file, flags = definition.flags }
		end
		fontSize = size
	elseif fontSize ~= size then
		-- Only our shared FontObjects remain addon-owned after the aura
		-- renderer takes ownership of its FontStrings. Never touch those
		-- FontStrings again, even outside combat.
		for _, member in ipairs(fontMembers) do member.font:SetFont(member.file, size, member.flags) end
		fontSize = size
	end
end
local function Initialize(button)
	button:SetAllPoints(); button:EnableMouse(false)
	local bar = CreateFrame("StatusBar", nil, button)
	bar:SetAllPoints(button); bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0.12, 0.60, 0.48)
	local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(bar); bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
	local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER"); text:SetFontObject(sharedFont)
	local duration = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	duration:SetPoint("RIGHT", bar, "RIGHT", -4, 0); duration:SetFontObject(sharedFont)
	-- All styling precedes native ownership. Never inspect applications or
	-- read the bar/count after registering secret aspects with Blizzard.
	bars[#bars + 1] = { button = button, bar = bar }
	button:SetApplicationBar(bar, { minApplications = 0, maxApplications = Feature.maximum })
	button:SetApplicationCount(text, { formatter = formatter })
	button:SetDurationText(duration, {})
end
function Feature:Refresh()
	if refreshing then return end
	if InCombatLockdown() then self.status = "Layout update waits for combat to end."; pending = true; if host and (not self._enabled or not Mistweaver()) then host:SetAlpha(0) end; return end
	refreshing = true; pending = nil
	if not self._enabled or not Mistweaver() then
		self.status = self._enabled and "Only active in Mistweaver specialization." or "Mana Tea bar is disabled."
		if container then container:SetEnabled(false); container:SetUnit(nil) end
		if host then host:Hide() end
		refreshing = nil; return
	end
	if self._requestPRD and NS.EnsurePersonalResourceDisplay then
		if NS.EnsurePersonalResourceDisplay({}) then self._requestPRD = nil end
	end
	if not PersonalResourceDisplayFrame then Load("Blizzard_PersonalResourceDisplay") end
	if not AuraRendererLoaded() then Load("Blizzard_AuraContainer") end
	local reported = C_Spell and C_Spell.GetSpellMaxCumulativeAuraApplications and C_Spell.GetSpellMaxCumulativeAuraApplications(AURA_ID)
	self.reportedMaximum = Secret(reported) and "restricted" or reported
	local maximum = self.maximum
	if not Secret(reported) and type(reported) == "number" and reported > 0 and reported == reported and reported < math.huge then maximum = reported end
	if not maximum
		or not PersonalResourceDisplayFrame or not AuraRendererLoaded() or not C_StringUtil or not C_StringUtil.CreateNumericRuleFormatter then
		if not PersonalResourceDisplayFrame then self.status = "Personal Resource Display has not loaded."
		elseif not AuraRendererLoaded() then self.status = "Blizzard aura renderer has not loaded."
		elseif not C_StringUtil or not C_StringUtil.CreateNumericRuleFormatter then self.status = "Native stack formatter is unavailable."
		else self.status = "Waiting for readable Mana Tea stack-limit data. Run /bui manateadebug." end
		pending = true; if host then host:SetAlpha(0) end; refreshing = nil; return
	end
	local oldMaximum = self.maximum
	self.maximum = maximum
	RefreshFont()
	if not host then
		host = CreateFrame("Frame", nil, PersonalResourceDisplayFrame)
		host:EnableMouse(false)
		local bg = host:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(host); bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
		container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		local border = CreateFrame("Frame", nil, host); border:SetAllPoints(host); border:SetFrameLevel(host:GetFrameLevel() + 20)
		for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			local texture = border:CreateTexture(nil, "OVERLAY"); texture:SetColorTexture(0, 0, 0, 1)
			if edge == "TOP" or edge == "BOTTOM" then
				texture:SetHeight(2); texture:SetPoint(edge .. "LEFT", host, edge .. "LEFT", -1, edge == "TOP" and 1 or -1)
				texture:SetPoint(edge .. "RIGHT", host, edge .. "RIGHT", 1, edge == "TOP" and 1 or -1)
			else
				texture:SetWidth(2); texture:SetPoint("TOP" .. edge, host, "TOP" .. edge, edge == "LEFT" and -1 or 1, 1)
				texture:SetPoint("BOTTOM" .. edge, host, "BOTTOM" .. edge, edge == "LEFT" and -1 or 1, -1)
			end
		end
		formatter = C_StringUtil.CreateNumericRuleFormatter(); formatter:AddBreakpoint({ threshold = 0, format = "%d" })
		container:AddAuraSlot("betterui-mana-tea", "HELPFUL", {
			candidateFilters = { includeSpellIDs = { [AURA_ID] = true } }, initializeFrame = Initialize,
		})
		self.host, self.container = host, container
	end
	host:SetSize(Clamp("manaTeaBarWidth", 100, 400, 200), Clamp("manaTeaBarHeight", 6, 30, 14))
	host:ClearAllPoints(); host:SetPoint("BOTTOM", PersonalResourceDisplayFrame, "BOTTOM", 0, Clamp("manaTeaBarOffsetY", 0, 100, 0))
	if oldMaximum ~= maximum then
		for _, entry in ipairs(bars) do entry.button:SetApplicationBar(entry.bar, { minApplications = 0, maxApplications = maximum }) end
	end
	container:SetUnit("player"); container:SetEnabled(true); container:Show(); host:SetAlpha(1); host:Show()
	self.status = "Bar created. Visibility follows Blizzard's Personal Resource Display."
	refreshing = nil
end
function Feature:RequestPrerequisites() self._requestPRD = true end
function Feature:PrintDiagnostics()
	local function Safe(value)
		if Secret(value) then return "restricted" end
		if value == nil then return "nil" end
		return tostring(value)
	end
	NS.Print("Mana Tea: enabled=" .. Safe(self._enabled) .. ", Mistweaver=" .. Safe(Mistweaver())
		.. ", host=" .. Safe(host ~= nil) .. ", nativeMax=" .. Safe(self.reportedMaximum) .. ", cachedMax=" .. Safe(self.maximum))
	local prd = PersonalResourceDisplayFrame
	NS.Print("PRD: loaded=" .. Safe(prd ~= nil) .. ", shown=" .. (prd and Safe(prd:IsShown()) or "n/a")
		.. ", master=" .. Safe(C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("nameplateShowSelf")))
	if host then NS.Print("Mana Tea host: shown=" .. Safe(host:IsShown()) .. ", visible=" .. Safe(host:IsVisible()) .. ", alpha=" .. Safe(host:GetAlpha())) end
	NS.Print(self.status or "No initialization attempt yet.")
end
function Feature:IsEnabled() return self._enabled == true end
function Feature:Enable()
	self._enabled = true
	if UnitClassBase("player") ~= "MONK" then return end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "ADDON_LOADED" }) do driver:RegisterEvent(event) end
	self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled, self._requestPRD = false, nil
	self:Refresh()
	if not InCombatLockdown() then driver:UnregisterAllEvents() end
end
driver:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg ~= "Blizzard_AuraContainer" and arg ~= "Blizzard_PersonalResourceDisplay" then return end
	if event == "PLAYER_SPECIALIZATION_CHANGED" and (Secret(arg) or arg ~= "player") then return end
	if Feature._enabled or pending then Feature:Refresh() end
	if not Feature._enabled and not pending then driver:UnregisterAllEvents() end
end)
