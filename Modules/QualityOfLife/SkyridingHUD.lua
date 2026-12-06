local _, NS = ...
local Feature = {}
NS.Features.SkyridingHUD = Feature
local driver = CreateFrame("Frame")
local SURGE, ASCENT, WHIRL, LIGHTNING, SECOND, STATIC = 372608, 372610, 361584, 418592, 425782, 418590
local host, pips, vigor, speed, major, second, header, staticHost, staticContainer
local elapsed, lastMaximum, needsLayout = 0, 6, true
local Update
local function DB() return NS.DB or BetterUIDB or {} end
local function Editing() return NS.AddonEditMode and NS.AddonEditMode:IsEditing("skyriding") end
local function Unlocked() return not NS.AddonEditMode and DB().skyridingHUDLocked == false end
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Number(value) value = Public(value); if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end end
local function Text(parent, point, x, y)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
	text:SetPoint(point, parent, point, x or 0, y or 0); text:SetShadowOffset(0, 0)
	return text
end
local function Icon(parent)
	local frame = CreateFrame("Frame", nil, parent); frame:SetSize(32, 32)
	local icon = frame:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(frame)
	local mask = frame:CreateMaskTexture(); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); mask:SetAllPoints(frame); icon:AddMaskTexture(mask)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(frame, icon, mask, nil, 2) end
	local cooldown = CreateFrame("Cooldown", nil, frame)
	cooldown:SetAllPoints(icon); cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	cooldown:SetDrawSwipe(true); cooldown:SetReverse(false)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe")
	cooldown:SetSwipeColor(0, 0, 0, .7)
	cooldown:SetCountdownFont("GameFontHighlightOutline")
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, icon) end
	local layer = CreateFrame("Frame", nil, frame); layer:SetAllPoints(frame); layer:SetFrameLevel(frame:GetFrameLevel() + 50)
	local count = Text(layer, "BOTTOMRIGHT", -2, 2)
	count:SetTextColor(0, 1, 1, 1)
	return { frame = frame, icon = icon, cooldown = cooldown, count = count }
end
local function StaticCount()
	if not C_AddOns then return end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	loaded = Public(loaded)
	if not loaded then C_AddOns.LoadAddOn("Blizzard_AuraContainer"); _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer"); loaded = Public(loaded) end
	if not loaded then return end
	staticHost = CreateFrame("Frame", nil, major.frame); staticHost:SetAllPoints(major.frame)
	staticHost:SetFrameLevel(major.frame:GetFrameLevel() + 55); staticHost:EnableMouse(false)
	staticContainer = CreateFrame("AuraContainer", nil, staticHost, "CustomAuraContainerTemplate"); staticContainer:SetAllPoints(staticHost)
	staticContainer:AddAuraSlot("static-charge", "HELPFUL", { candidateFilters = { includeSpellIDs = { [STATIC] = true } }, initializeFrame = function(button)
		button:SetAllPoints(); button:EnableMouse(false)
		local count = Text(button, "BOTTOMRIGHT", -2, 2)
		count:SetTextColor(0, 1, 1, 1)
		local formatter = C_StringUtil.CreateNumericRuleFormatter()
		formatter:AddBreakpoint({ threshold = 0, format = "" }); formatter:AddBreakpoint({ threshold = 1, format = "%d" })
		button:SetApplicationCount(count, { formatter = formatter })
	end })
	staticContainer:SetUnit("player"); staticContainer:SetEnabled(false)
end
local function Create()
	if host then return true end
	if InCombatLockdown() then Feature._pending = true; return false end
	host = CreateFrame("Frame", "BetterUISkyridingHUD", UIParent); host:Hide(); host:SetFrameStrata("MEDIUM")
	host:SetMovable(true); host:SetClampedToScreen(true); host:EnableMouse(true); host:RegisterForDrag("LeftButton")
	header = CreateFrame("Frame", nil, host); header:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, 4); header:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 0, 4)
	NS.ReminderStyle.Header(header, "SKYRIDING")
	host:SetScript("OnDragStart", function() if not DB().skyridingHUDLocked and not InCombatLockdown() then host:StartMoving() end end)
	host:SetScript("OnDragStop", function()
		host:StopMovingOrSizing(); if InCombatLockdown() then return end
		local x, y = host:GetCenter(); local px, py = UIParent:GetCenter()
		if Number(x) and Number(y) and Number(px) and Number(py) then DB().skyridingHUDPosition = { x = x - px, y = y - py } end
	end)
	header:EnableMouse(true); header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", host:GetScript("OnDragStart"))
	header:SetScript("OnDragStop", host:GetScript("OnDragStop"))
	pips = {}
	local color = NS.BarAppearance and NS.BarAppearance:Color("SKYRIDING_VIGOR", { .75, .65, .12 }) or { .75, .65, .12 }
	for index = 1, 12 do
		local pip = CreateFrame("StatusBar", nil, host)
		pip:SetMinMaxValues(0, 1); pip:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")
		pip:SetStatusBarColor(unpack(color))
		local background = pip:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(pip); background:SetColorTexture(.13, .13, .13, 1)
		local border = CreateFrame("Frame", nil, pip, "BackdropTemplate"); border:SetPoint("TOPLEFT", -1, 1); border:SetPoint("BOTTOMRIGHT", 1, -1)
		border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 }); border:SetBackdropBorderColor(0, 0, 0, 1)
		pips[index] = pip
	end
	local statusLayer = CreateFrame("Frame", nil, host); statusLayer:SetAllPoints(host); statusLayer:SetFrameLevel(host:GetFrameLevel() + 20)
	vigor, speed = Text(statusLayer, "CENTER"), Text(host, "BOTTOMLEFT")
	major, second = Icon(host), Icon(host)
	StaticCount(); Feature.host = host
	return true
end
local function Layout(maximum)
	local width = math.max(120, math.min(400, Number(DB().skyridingHUDWidth) or 200))
	local height = math.max(8, math.min(24, Number(DB().skyridingHUDHeight) or 12))
	local showSecond = DB().skyridingHUDSecondWind ~= false
	host:SetSize(width, height + 6 + 32)
	local gap, pipWidth = 4, (width - 4 * (maximum - 1)) / maximum
	for index, pip in ipairs(pips) do
		pip:SetShown(index <= maximum)
		if index <= maximum then pip:ClearAllPoints(); pip:SetPoint("TOPLEFT", host, "TOPLEFT", (index - 1) * (pipWidth + gap), 0); pip:SetSize(pipWidth, height) end
	end
	vigor:ClearAllPoints(); vigor:SetPoint("CENTER", host, "TOPLEFT", width / 2, -height / 2)
	major.frame:ClearAllPoints(); major.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -height - 6)
	second.frame:ClearAllPoints(); second.frame:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -height - 6); second.frame:SetShown(showSecond)
	speed:ClearAllPoints(); speed:SetPoint("CENTER", host, "TOP", 0, -height - 6 - 16)
	host:ClearAllPoints()
	local position = DB().skyridingHUDPosition
	if type(position) == "table" and Number(position.x) and Number(position.y) then host:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
	else host:SetPoint("CENTER", UIParent, "CENTER", 0, -190) end
	header:SetShown(Unlocked())
	host:EnableMouse(Unlocked())
	lastMaximum, needsLayout = maximum, false
end
local function MajorSpell()
	local override = C_Spell.GetOverrideSpell and Public(C_Spell.GetOverrideSpell(WHIRL))
	if override == LIGHTNING then return LIGHTNING end
	if override == WHIRL then return WHIRL end
	if C_SpellBook and C_SpellBook.IsSpellKnown and Public(C_SpellBook.IsSpellKnown(LIGHTNING)) == true then return LIGHTNING end
	return WHIRL
end
local function Charges(id)
	local info = C_Spell.GetSpellCharges(id)
	if not Public(info) then return end
	local current, maximum = Number(info.currentCharges), Number(info.maxCharges)
	if not current or not maximum or maximum < 1 or maximum > 12 or maximum % 1 ~= 0 or current % 1 ~= 0 or current < 0 or current > maximum then return end
	return current, maximum, Number(info.cooldownStartTime), Number(info.cooldownDuration)
end
local function RefreshIcon(slot, id, charge)
	local texture = Public(C_Spell.GetSpellTexture(id))
	slot.icon:SetTexture(texture or 134400)
	local duration
	if charge then duration = C_Spell.GetSpellChargeDuration(id) else duration = C_Spell.GetSpellCooldownDuration(id, true) end
	if Public(duration) then slot.cooldown:SetCooldownFromDurationObject(duration) else slot.cooldown:Clear() end
	local usable = Public(C_Spell.IsSpellUsable(id))
	if type(usable) == "boolean" then slot.icon:SetDesaturated(not usable) end
	if charge then local count = Charges(id); slot.count:SetText(count and tostring(count) or "?") else slot.count:SetText("") end
end
local function Tick()
	if not host then return end
	local _, canGlide, forward = C_PlayerInfo.GetGlidingInfo()
	local riding = Public(canGlide) == true
	if not riding and not Unlocked() then Update(); return end
	local chargeSpell = SURGE
	local current, maximum, start, duration = Charges(chargeSpell)
	if not maximum then chargeSpell = ASCENT; current, maximum, start, duration = Charges(chargeSpell) end
	if not maximum and riding and Enum.PowerType.AlternateMount then
		local amount, cap = Number(UnitPower("player", Enum.PowerType.AlternateMount)), Number(UnitPowerMax("player", Enum.PowerType.AlternateMount))
		if amount and cap and cap >= 1 and cap <= 12 and cap % 1 == 0 and amount >= 0 and amount <= cap then current, maximum = amount, cap end
	end
	maximum = maximum or lastMaximum
	if needsLayout or maximum ~= lastMaximum then Layout(maximum) end
	local fraction = start and duration and duration > 0 and math.max(0, math.min(1, (GetTime() - start) / duration)) or 0
	if current and current < maximum then
		local progress = C_Spell.GetSpellChargeDuration(chargeSpell)
		if Public(progress) and progress.GetElapsedPercent then fraction = progress:GetElapsedPercent() end
	end
	for index, pip in ipairs(pips) do
		if index <= maximum then
			if current and index <= current then pip:SetValue(1)
			elseif current and index == current + 1 then pip:SetValue(fraction) -- Opaque native percent, including mod-rate changes.
			else pip:SetValue(0) end
		end
	end
	vigor:SetText(current and "" or "?") -- Segments are the readout; retain only an unavailable-data marker.
	forward = Number(forward)
	speed:SetText(forward and string.format("%.0f%%", math.max(0, forward) / 7 * 100) or "Speed ?")
	host:Show()
end
Update = function()
	if not Feature._enabled or not Create() then return end
	if Editing() and not InCombatLockdown() then
		Layout(6); driver:SetScript("OnUpdate", nil); Feature._visible = false
		for index, pip in ipairs(pips) do if index <= 6 then pip:SetValue(index <= 4 and 1 or 0) end end
		vigor:SetText(""); speed:SetText("830%")
		major.icon:SetTexture(Public(C_Spell.GetSpellTexture(MajorSpell())) or 134400)
		second.icon:SetTexture(Public(C_Spell.GetSpellTexture(SECOND)) or 134400)
		major.cooldown:Clear(); second.cooldown:Clear(); major.count:SetText(""); second.count:SetText("3")
		if staticContainer then staticContainer:SetEnabled(false) end
		if staticHost then staticHost:SetAlpha(0) end
		host:Show(); return
	end
	local _, canGlide = C_PlayerInfo.GetGlidingInfo()
	local visible = Public(canGlide) == true or Unlocked()
	Feature._visible = visible
	local spell = MajorSpell()
	if staticHost then staticHost:SetAlpha(visible and spell == LIGHTNING and 1 or 0) end
	if staticContainer then
		if not InCombatLockdown() then staticContainer:SetEnabled(visible and spell == LIGHTNING)
		else Feature._pending = true end
	end
	if not visible then host:Hide(); driver:SetScript("OnUpdate", nil); return end
	RefreshIcon(major, spell, false)
	if DB().skyridingHUDSecondWind ~= false then RefreshIcon(second, SECOND, true) end
	Tick()
	driver:SetScript("OnUpdate", function(_, dt) elapsed = elapsed + dt; if elapsed >= .1 then elapsed = 0; Tick() end end)
end
function Feature:RefreshSettings()
	if DB().enableSkyridingHUD then self:Enable() else self:Disable() end
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:Enable()
	self._enabled = true; needsLayout = true
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CAN_GLIDE_CHANGED", "PLAYER_IS_GLIDING_CHANGED",
		"SPELL_UPDATE_CHARGES", "SPELL_UPDATE_COOLDOWN", "SPELLS_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do driver:RegisterEvent(event) end
	Update()
end
function Feature:Disable()
	if not self._enabled and not self._pending then return end
	self._enabled = false; driver:UnregisterAllEvents(); driver:SetScript("OnUpdate", nil)
	self._visible = false
	if host then host:StopMovingOrSizing(); host:Hide() end
	if staticContainer then
		if InCombatLockdown() then self._pending = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED")
		else staticContainer:SetEnabled(false); self._pending = nil end
	end
end
function Feature:ResetPosition() DB().skyridingHUDPosition = nil; needsLayout = true; Update() end
function Feature:GetHoverFrame() return host end
function Feature:RestorePosition()
	if not host then return end
	local p = DB().skyridingHUDPosition
	host:ClearAllPoints(); host:SetPoint("CENTER", UIParent, "CENTER", type(p) == "table" and Number(p.x) or 0, type(p) == "table" and Number(p.y) or -190)
end
function Feature:SavePosition()
	if not host or InCombatLockdown() then return end
	local x, y = host:GetCenter(); local px, py = UIParent:GetCenter()
	if Number(x) and Number(y) and Number(px) and Number(py) then DB().skyridingHUDPosition = { x = x - px, y = y - py } end
end
function Feature:ClearEditModePreview() if host then host:Hide() end end
driver:SetScript("OnEvent", function(_, event)
	if (event == "SPELL_UPDATE_CHARGES" or event == "SPELL_UPDATE_COOLDOWN") and not Feature._visible then return end
	if host and event == "PLAYER_REGEN_DISABLED" then host:StopMovingOrSizing() end
	if event == "PLAYER_REGEN_ENABLED" then
		Feature._pending = nil
		if not Feature._enabled then if staticContainer then staticContainer:SetEnabled(false) end; driver:UnregisterAllEvents(); return end
	end
	Update()
end)
