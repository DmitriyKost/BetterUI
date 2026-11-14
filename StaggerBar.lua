-- Mirrors the player-frame Stagger presentation and BetterUI text onto
-- Personal Resource Display while hiding the duplicate player-frame bar.

local _, NS = ...

NS.Features = NS.Features or {}
NS.Features.StaggerBar = NS.Features.StaggerBar or {}
local Feature = NS.Features.StaggerBar

local PRD_ADDON = "Blizzard_PersonalResourceDisplay"
local BORDER_SIZE = 2
local STAGGER_COLORS = {
	green = { r = 0.22, g = 0.55, b = 0.22 },
	yellow = { r = 0.75, g = 0.65, b = 0.12 },
	red = { r = 0.70, g = 0.18, b = 0.16 },
}
local DEFAULT_WIDTH = 200
local DEFAULT_HEIGHT = 14
local DEFAULT_FONT_SIZE = 12

local state = {
	styled = false,
}

local hookedBars = setmetatable({}, { __mode = "k" })
local retryTicker
local retryTries = 0

local function IsSecret(value)
	return _G.issecretvalue and _G.issecretvalue(value)
end

local function Clamp(value, minimum, maximum, fallback)
	value = tonumber(value) or fallback
	return math.max(minimum, math.min(maximum, value))
end

local function GetDesiredAppearance()
	local db = _G.BetterUIDB or NS.DB or {}
	local width = Clamp(db.staggerBarWidth, 100, 400, DEFAULT_WIDTH)
	local height = Clamp(db.staggerBarHeight, 6, 30, DEFAULT_HEIGHT)
	local fontSize = Clamp(db.staggerBarFontSize, 8, 24, DEFAULT_FONT_SIZE)
	return width, height, fontSize
end

local function IsBrewmaster()
	local _, class = UnitClass("player")

	if class ~= "MONK" then
		return false
	end

	return C_SpecializationInfo and C_SpecializationInfo.GetSpecialization() == 1
end

local function GetPlayerStaggerBar()
	local activeBar = _G.PlayerFrame and _G.PlayerFrame.activeAlternatePowerBar

	if activeBar and activeBar.powerName == "STAGGER" then
		return activeBar
	end

	return _G.MonkStaggerBar
end

local function GetPersonalStaggerBar()
	local frame = _G.PersonalResourceDisplayFrame
	return frame and frame.AlternatePowerBar
end

local function LoadPersonalResourceDisplay()
	if _G.PersonalResourceDisplayFrame then
		return true
	end

	if InCombatLockdown() or not C_AddOns or not C_AddOns.LoadAddOn then
		return false
	end

	local callOK, loaded = pcall(C_AddOns.LoadAddOn, PRD_ADDON)
	return callOK and loaded == true and _G.PersonalResourceDisplayFrame ~= nil
end

local function CancelRetry()
	if retryTicker then
		retryTicker:Cancel()
		retryTicker = nil
	end
end

local function CopyFontAndColor(sourceText, targetText)
	if not sourceText or not targetText then
		return
	end

	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall

	if fontObject then
		targetText:SetFontObject(fontObject)
	end

	local fontFile = targetText:GetFont()
	local _, _, desiredFontSize = GetDesiredAppearance()

	if fontFile and desiredFontSize and not IsSecret(fontFile) then
		targetText:SetFont(fontFile, desiredFontSize, "OUTLINE")
	end

	local r, g, b, a = sourceText:GetTextColor()

	if not IsSecret(r) and not IsSecret(g) and not IsSecret(b) and not IsSecret(a) then
		targetText:SetTextColor(r, g, b, a)
	end
end

local function CapturePoints(region)
	local points = {}

	for i = 1, region:GetNumPoints() do
		points[i] = { region:GetPoint(i) }
	end

	return points
end

local function RestorePoints(region, points)
	if not region or not points then
		return
	end

	region:ClearAllPoints()

	for i = 1, #points do
		region:SetPoint(unpack(points[i]))
	end
end

local function ApplyGeometry(target)
	local parent = target and target:GetParent()

	if not parent then
		return
	end

	local width, height = GetDesiredAppearance()
	local monkLayout = target == state.display and NS.GetMonkResourceLayout and NS.GetMonkResourceLayout()
	if monkLayout then width, height = monkLayout.width, monkLayout.resourceHeight end

	if target:GetWidth() ~= width or target:GetHeight() ~= height then
		target:SetSize(width, height)
	end

	local point, relativeTo, relativePoint, x, y = target:GetPoint(1)
	if monkLayout then
		if point ~= "TOP" or relativeTo ~= monkLayout.host or relativePoint ~= "TOP" or x ~= 0 or y ~= 0 then
			target:ClearAllPoints(); target:SetPoint("TOP", monkLayout.host, "TOP", 0, 0)
		end
		return
	end

	if point == "BOTTOM" and relativeTo == parent and relativePoint == "BOTTOM" and x == 0 and y == 0 then
		return
	end

	target:ClearAllPoints()
	target:SetPoint("BOTTOM", parent, "BOTTOM", 0, 0)
end

local function CapturePlayerFrameArt()
	local playerFrame = _G.PlayerFrame
	local container = playerFrame and playerFrame.PlayerFrameContainer
	local manaBar = _G.PlayerFrame_GetManaBar and _G.PlayerFrame_GetManaBar()

	if not container or not manaBar then
		return
	end

	state.playerFrameTexture = container.FrameTexture
	state.playerAlternateTexture = container.AlternatePowerFrameTexture
	state.playerFrameFlash = container.FrameFlash
	state.playerManaMask = manaBar.ManaBarMask
	state.playerFrameTextureShown = state.playerFrameTexture and state.playerFrameTexture:IsShown()
	state.playerAlternateTextureShown = state.playerAlternateTexture and state.playerAlternateTexture:IsShown()
	state.playerManaMaskAtlas = state.playerManaMask and state.playerManaMask:GetAtlas()
	state.playerFrameFlashAtlas = state.playerFrameFlash and state.playerFrameFlash:GetAtlas()
	state.playerFrameFlashPoints = state.playerFrameFlash and CapturePoints(state.playerFrameFlash)
end

local function ApplyNormalPlayerFrameArt()
	if state.playerFrameTexture then
		state.playerFrameTexture:Show()
	end

	if state.playerAlternateTexture then
		state.playerAlternateTexture:Hide()
	end

	if state.playerManaMask then
		state.playerManaMask:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana-Mask", true)
	end

	if state.playerFrameFlash then
		state.playerFrameFlash:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-InCombat", true)
		state.playerFrameFlash:ClearAllPoints()
		state.playerFrameFlash:SetPoint("CENTER", state.playerFrameFlash:GetParent(), "CENTER", -1.5, 1)
	end
end

local function RestorePlayerFrameArt()
	if state.playerFrameTexture and state.playerFrameTextureShown ~= nil then
		state.playerFrameTexture:SetShown(state.playerFrameTextureShown)
	end

	if state.playerAlternateTexture and state.playerAlternateTextureShown ~= nil then
		state.playerAlternateTexture:SetShown(state.playerAlternateTextureShown)
	end

	if state.playerManaMask and state.playerManaMaskAtlas then
		state.playerManaMask:SetAtlas(state.playerManaMaskAtlas, true)
	end

	if state.playerFrameFlash and state.playerFrameFlashAtlas then
		state.playerFrameFlash:SetAtlas(state.playerFrameFlashAtlas, true)
		RestorePoints(state.playerFrameFlash, state.playerFrameFlashPoints)
	end

	state.playerFrameTexture = nil
	state.playerAlternateTexture = nil
	state.playerFrameFlash = nil
	state.playerManaMask = nil
	state.playerFrameTextureShown = nil
	state.playerAlternateTextureShown = nil
	state.playerManaMaskAtlas = nil
	state.playerFrameFlashAtlas = nil
	state.playerFrameFlashPoints = nil
end

local function EnsureDisplay(target)
	if not state.display then
		state.display = CreateFrame("StatusBar", nil, target:GetParent())
	end

	state.display:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")

	if state.fillShade then
		state.fillShade:Hide()
	end

	if not state.displayBackground then
		state.displayBackground = state.display:CreateTexture(nil, "BACKGROUND", nil, -7)
		state.displayBackground:SetAllPoints(state.display)
	end

	state.displayBackground:SetColorTexture(0.12, 0.12, 0.12, 0.9)
	state.displayBackground:Show()

	state.display:SetFrameStrata(target:GetFrameStrata())
	state.display:SetFrameLevel(target:GetFrameLevel() + 5)
	return state.display
end

local function EnsureOverlays(target, source)
	if not state.leftText then
		state.leftText = target:CreateFontString(nil, "OVERLAY")
		state.leftText:SetPoint("LEFT", target, "LEFT", 4, 0)
		state.leftText:SetJustifyH("LEFT")
		state.leftText:SetJustifyV("MIDDLE")

		state.rightText = target:CreateFontString(nil, "OVERLAY")
		state.rightText:SetPoint("RIGHT", target, "RIGHT", -4, 0)
		state.rightText:SetJustifyH("RIGHT")
		state.rightText:SetJustifyV("MIDDLE")
	end

	local sourceText = source.TextString or source.LeftText or source.RightText
	CopyFontAndColor(sourceText, state.leftText)
	CopyFontAndColor(sourceText, state.rightText)
	state.leftText:Show()
	state.rightText:Show()
end

local function EnsureCastBarSkin(target)
	if not state.edges then
		state.edges = {}

		for i = 1, 4 do
			local edge = target:CreateTexture(nil, "OVERLAY", nil, 7)
			edge:SetColorTexture(0, 0, 0, 1)
			state.edges[i] = edge
		end

		state.edges[1]:SetPoint("TOPLEFT", target, "TOPLEFT", -1, 1)
		state.edges[1]:SetPoint("TOPRIGHT", target, "TOPRIGHT", 1, 1)
		state.edges[1]:SetHeight(BORDER_SIZE)

		state.edges[2]:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -1, -1)
		state.edges[2]:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 1, -1)
		state.edges[2]:SetHeight(BORDER_SIZE)

		state.edges[3]:SetPoint("TOPLEFT", target, "TOPLEFT", -1, 1)
		state.edges[3]:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -1, -1)
		state.edges[3]:SetWidth(BORDER_SIZE)

		state.edges[4]:SetPoint("TOPRIGHT", target, "TOPRIGHT", 1, 1)
		state.edges[4]:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 1, -1)
		state.edges[4]:SetWidth(BORDER_SIZE)
	end

	for i = 1, #state.edges do
		state.edges[i]:Show()
	end
end

local function ApplyStaggerColor(display, ratio)
	local yellowTransition = tonumber(_G.STAGGER_YELLOW_TRANSITION) or 0.3
	local redTransition = tonumber(_G.STAGGER_RED_TRANSITION) or 0.6
	local color

	if ratio >= redTransition then
		color = STAGGER_COLORS.red
	elseif ratio >= yellowTransition then
		color = STAGGER_COLORS.yellow
	else
		color = STAGGER_COLORS.green
	end

	if color then
		local key = color == STAGGER_COLORS.red and "MONK_STAGGER_RED"
			or color == STAGGER_COLORS.yellow and "MONK_STAGGER_YELLOW" or "MONK_STAGGER_GREEN"
		local custom = NS.BarAppearance and NS.BarAppearance:Color(key)
		if custom then display:SetStatusBarColor(unpack(custom)) else display:SetStatusBarColor(color.r, color.g, color.b, 1) end
	end
end

local function FormatStagger(stagger)
	if stagger == nil then
		return ""
	end

	if AbbreviateNumbers then
		return AbbreviateNumbers(stagger)
	end

	return tostring(stagger)
end

local function RefreshSourceBar()
	local source = GetPlayerStaggerBar()

	if not source then
		return nil
	end

	if source ~= state.source then
		if InCombatLockdown() then
			return state.source
		end

		if state.source and state.sourceAlpha ~= nil then
			state.source:SetAlpha(state.sourceAlpha)
		end

		state.source = source
		state.sourceAlpha = source:GetAlpha()
		EnsureOverlays(state.display, source)
	end

	if not InCombatLockdown() then
		if source:GetAlpha() ~= 0 then
			source:SetAlpha(0)
		end

		if state.sourceArea and state.sourceArea:GetAlpha() ~= 0 then
			state.sourceArea:SetAlpha(0)
		end

		ApplyNormalPlayerFrameArt()
	end

	return source
end

local function UpdateDisplay()
	if not Feature._enabled or not state.styled or not IsBrewmaster() then
		return
	end
	local target = state.target
	local display = state.display
	local source = state.source

	if not source or not target or not display then
		return
	end

	local stagger = UnitStagger and UnitStagger("player")
	local maxHealth = UnitHealthMax and UnitHealthMax("player")
	local safeStagger, safeMaxHealth

	if scrubsecretvalues then
		safeStagger, safeMaxHealth = scrubsecretvalues(stagger, maxHealth)
	elseif
		not (issecretvalue and (issecretvalue(stagger) or issecretvalue(maxHealth)))
	then
		safeStagger, safeMaxHealth = stagger, maxHealth
	end

	if safeStagger == nil or safeMaxHealth == nil or safeMaxHealth <= 0 then
		state.lastStagger, state.lastMaxHealth = nil, nil
		display:Hide()
		if not state.nativeFallback then
			state.nativeFallback = true
			target:SetAlpha(state.targetAlpha or 1)
			source:SetAlpha(state.sourceAlpha or 1)
			if state.sourceArea then state.sourceArea:SetAlpha(state.sourceAreaAlpha or 1) end
		end
		return
	end

	state.nativeFallback = false
	source = RefreshSourceBar()
	if not source then return end
	if target:GetAlpha() ~= 0 then target:SetAlpha(0) end
	ApplyGeometry(display)
	display:SetShown(target:IsShown())
	-- PRD calls SetValue every rendered frame, while UnitStagger is server-
	-- confirmed data. Only compare values after the existing secrecy gate.
	if state.lastStagger == safeStagger and state.lastMaxHealth == safeMaxHealth then return end
	state.lastStagger, state.lastMaxHealth = safeStagger, safeMaxHealth

	state.rightText:SetText(FormatStagger(safeStagger))

	local ratio = safeStagger / safeMaxHealth
	display:SetMinMaxValues(0, safeMaxHealth)
	display:SetValue(math.min(safeStagger, safeMaxHealth))
	ApplyStaggerColor(display, ratio)

	local percent = ratio * 100
	state.leftText:SetText(string.format("%d%%", math.floor(percent + 0.5)))
end

local function InstallUpdateHook(target)
	if hookedBars[target] then
		return
	end

	hookedBars[target] = true
	hooksecurefunc(target, "SetValue", function()
		UpdateDisplay()
	end)
end

local function RestoreFrames()
	state.lastStagger, state.lastMaxHealth = nil, nil
	state.nativeFallback = nil
	if state.leftText then
		state.leftText:Hide()
		state.leftText:SetText("")
	end

	if state.rightText then
		state.rightText:Hide()
		state.rightText:SetText("")
	end

	for i = 1, #(state.edges or {}) do
		state.edges[i]:Hide()
	end

	if state.display then
		state.display:Hide()
	end

	if state.target and state.targetAlpha ~= nil then
		state.target:SetAlpha(state.targetAlpha)
	end

	if state.source and state.sourceAlpha ~= nil then
		state.source:SetAlpha(state.sourceAlpha)
	end

	if state.sourceArea and state.sourceAreaAlpha ~= nil then
		state.sourceArea:SetAlpha(state.sourceAreaAlpha)
	end

	RestorePlayerFrameArt()

	state.styled = false
	state.source = nil
	state.target = nil
	state.sourceAlpha = nil
	state.sourceArea = nil
	state.sourceAreaAlpha = nil
	state.targetAlpha = nil
end

local function TryAttach()
	if NS.EnsurePersonalResourceDisplay and not NS.EnsurePersonalResourceDisplay({ altPower = true }) then
		return false
	end
	if not LoadPersonalResourceDisplay() then
		return false
	end

	local source = GetPlayerStaggerBar()
	local target = GetPersonalStaggerBar()

	if not source or not target then
		return false
	end

	if state.styled and state.source == source and state.target == target then
		local display = EnsureDisplay(target)
		EnsureOverlays(display, source)
		EnsureCastBarSkin(display)
		ApplyGeometry(display)
		ApplyNormalPlayerFrameArt()
		UpdateDisplay()
		return true
	end

	RestoreFrames()

	state.source = source
	state.target = target
	state.sourceAlpha = source:GetAlpha()
	state.sourceArea = _G.PlayerFrameAlternatePowerBarArea
	state.sourceAreaAlpha = state.sourceArea and state.sourceArea:GetAlpha()
	state.targetAlpha = target:GetAlpha()
	state.styled = true

	local display = EnsureDisplay(target)
	EnsureOverlays(display, source)
	EnsureCastBarSkin(display)

	ApplyGeometry(display)
	target:SetAlpha(0)
	source:SetAlpha(0)

	if state.sourceArea then
		state.sourceArea:SetAlpha(0)
	end

	CapturePlayerFrameArt()
	ApplyNormalPlayerFrameArt()
	InstallUpdateHook(target)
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
			CancelRetry()
			Feature._pendingApply = true
			return
		end

		if not Feature._enabled or not IsBrewmaster() then
			CancelRetry()
			RestoreFrames()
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

	if not Feature._enabled or not IsBrewmaster() then
		CancelRetry()
		RestoreFrames()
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
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("ADDON_LOADED")
driver:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
driver:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if retryTicker then CancelRetry(); Feature._pendingApply = true end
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

		if db.enableStaggerBar then
			Feature:Enable()
		else
			Feature:Disable()
		end
	end)
end
