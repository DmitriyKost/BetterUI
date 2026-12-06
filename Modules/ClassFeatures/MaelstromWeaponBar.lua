local _, NS = ...
local Feature = {}
NS.Features.MaelstromWeaponBar = Feature
local AURA_ID = 344179
local host, container, pending, refreshing, maximum
local segments = {}
local specRefreshQueued
local driver = CreateFrame("Frame")
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Enhancement()
	if UnitClassBase("player") ~= "SHAMAN" then return false end
	local spec = GetSpecialization()
	if Secret(spec) or not spec then return false end
	local id = GetSpecializationInfo(spec)
	return not Secret(id) and id == 263
end
local function Dimension(key, low, high, default)
	local value = tonumber((NS.DB or BetterUIDB or {})[key]) or default
	return math.max(low, math.min(high, value))
end
local function Initialize(button, segment, index)
	button:SetAllPoints(segment); button:EnableMouse(false)
	local bar = CreateFrame("StatusBar", nil, button)
	bar:SetAllPoints(segment.inner)
	bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")
	local color = NS.BarAppearance and NS.BarAppearance:Color("SHAMAN_MAELSTROM_WEAPON")
	if color then bar:SetStatusBarColor(unpack(color)) else bar:SetStatusBarColor(0.12, 0.60, 0.85) end
	bar:SetMinMaxValues(index - 0.5, index)
	bar:SetValue(index - 0.5, Enum.StatusBarInterpolation.Immediate)
	bar:Hide()
	button:SetApplicationBar(bar, { minApplications = index - 0.5, maxApplications = index,
		interpolation = Enum.StatusBarInterpolation.Immediate })
end
function Feature:Refresh()
	if refreshing then return end
	if InCombatLockdown() then
		pending = true
		if host and (not self._enabled or not Enhancement()) then host:SetAlpha(0) end
		return
	end
	refreshing = true; pending = nil
	if not self._enabled or not Enhancement() then
		-- Native SetUnit requires a string even while disabled. Retain player.
		if container then container:SetEnabled(false) end
		if host then host:Hide() end
		refreshing = nil; return
	end
	if self._requestPRD and NS.EnsurePersonalResourceDisplay then
		if NS.EnsurePersonalResourceDisplay({}) then self._requestPRD = nil end
	end
	if not C_AddOns or not C_AddOns.LoadAddOn or not C_AddOns.IsAddOnLoaded
		or not C_Spell or not C_Spell.GetSpellMaxCumulativeAuraApplications then
		pending = true; if host then host:SetAlpha(0) end; refreshing = nil; return
	end
	if not PersonalResourceDisplayFrame then C_AddOns.LoadAddOn("Blizzard_PersonalResourceDisplay") end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	if not loaded then C_AddOns.LoadAddOn("Blizzard_AuraContainer"); _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") end
	local reported = C_Spell.GetSpellMaxCumulativeAuraApplications(AURA_ID)
	if Secret(reported) or type(reported) ~= "number" or reported < 1 or reported > 20
		or reported ~= math.floor(reported) or not loaded or not PersonalResourceDisplayFrame then
		pending = true; if host then host:SetAlpha(0) end; refreshing = nil; return
	end
	maximum = reported
	if not host then
		host = CreateFrame("Frame", nil, PersonalResourceDisplayFrame)
		host:EnableMouse(false)
		container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
		container:SetAllPoints(host)
		self.host, self.container = host, container
	end
	local width = Dimension("segmentedResourceBarWidth", 100, 400, 200)
	local height = Dimension("segmentedResourceBarHeight", 6, 30, 14)
	local gap = Dimension("segmentedResourceBarSpacing", 0, 8, 2)
	gap = math.min(gap, math.max(0, (width - maximum * 5) / math.max(1, maximum - 1)))
	host:SetSize(width, height); host:ClearAllPoints()
	host:SetPoint("BOTTOM", PersonalResourceDisplayFrame, "BOTTOM", 0, 0)
	local scale = host.GetEffectiveScale and host:GetEffectiveScale() or 1
	if Secret(scale) or type(scale) ~= "number" or scale <= 0 then scale = 1 end
	local function Snap(value) return math.floor(value * scale + 0.5) / scale end
	-- Match the shared Chi/Combo Point style in UI units. Converting this
	-- to a minimum physical-pixel width made low-scale borders too heavy.
	local border = 2
	for index = 1, math.max(maximum, #segments) do
		if index <= maximum then
			if not segments[index] then
				local frame = CreateFrame("Frame", nil, host)
				frame:EnableMouse(false)
				local bg = frame:CreateTexture(nil, "BACKGROUND")
				bg:SetAllPoints(frame); bg:SetColorTexture(0, 0, 0, 1)
				frame.inner = CreateFrame("Frame", nil, frame); frame.inner:EnableMouse(false)
				local innerBG = frame.inner:CreateTexture(nil, "BACKGROUND")
				innerBG:SetAllPoints(frame.inner); innerBG:SetColorTexture(0.12, 0.12, 0.12, 1)
				-- The black outer rectangle and inset inner rectangle form four
				-- solid edges, without backdrop UVs or independently rounded sides.
				segments[index] = frame
				local pointIndex = index
				container:AddAuraSlot("maelstrom-point-" .. index, "HELPFUL", {
					candidateFilters = { includeSpellIDs = { [AURA_ID] = true } },
					initializeFrame = function(button) Initialize(button, frame, pointIndex) end,
				})
			end
			-- Match ClassResourceBars' outer visual bounds: one unit beyond
			-- each side of the configured box, including its border perimeter.
			local segmentWidth = (width + 2 - (maximum - 1) * gap) / maximum
			local left = -1 + (index - 1) * (segmentWidth + gap)
			local frame = segments[index]
			-- Do not expand the total outer width when rounding inner dividers.
			local outerLeft = index == 1 and -1 or Snap(left)
			local outerRight = index == maximum and width + 1 or Snap(left + segmentWidth)
			frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", host, "TOPLEFT", outerLeft, 1)
			frame:SetSize(outerRight - outerLeft, height + 2); frame:Show()
			frame.inner:ClearAllPoints()
			frame.inner:SetPoint("TOPLEFT", frame, "TOPLEFT", border, -border)
			frame.inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -border, border)
			container:SetAuraSlotEnabled("maelstrom-point-" .. index, true)
		elseif segments[index] then
			segments[index]:Hide(); container:SetAuraSlotEnabled("maelstrom-point-" .. index, false)
		end
	end
	container:SetUnit("player"); container:SetEnabled(true); container:Show(); host:SetAlpha(1); host:Show()
	refreshing = nil
end
function Feature:RequestPrerequisites() self._requestPRD = true end
function Feature:IsEnabled() return self._enabled == true end
function Feature:Enable()
	self._enabled = true
	if UnitClassBase("player") ~= "SHAMAN" then return end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do driver:RegisterEvent(event) end
	self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled, self._requestPRD = false, nil; self:Refresh()
	if not pending then driver:UnregisterAllEvents() end
end
driver:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg ~= "Blizzard_AuraContainer" and arg ~= "Blizzard_PersonalResourceDisplay" then return end
	if event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" then
		if event == "PLAYER_SPECIALIZATION_CHANGED" and not Secret(arg) and arg ~= "player" then return end
		-- The active-player event has no unit argument. During synchronous
		-- spec notifications the getter can still describe the outgoing spec.
		-- Hide now and resolve the player's final specialization next frame.
		if host then host:SetAlpha(0) end
		if not Feature._enabled and not pending then return end
		if InCombatLockdown() then pending = true; return end
		if specRefreshQueued then return end
		specRefreshQueued = true
		C_Timer.After(0, function()
			specRefreshQueued = nil
			if Feature._enabled or pending then Feature:Refresh() end
		end)
		return
	end
	if Feature._enabled or pending then Feature:Refresh() end
	if not Feature._enabled and not pending then driver:UnregisterAllEvents() end
end)
