local ADDON_NAME, NS = ...

local FEATURE_NAME = "UnitFrames"
local BAR_TEXTURE = "Interface\\AddOns\\BetterUI\\Smooth.tga"
local BACKGROUND_COLOR = { 0.12, 0.12, 0.12, 0.9 }
local ABSORB_COLOR = { 0.65, 0.85, 1, 0.65 }
local HEAL_ABSORB_COLOR = { 0.70, 0.18, 0.16, 0.65 }
local BORDER_PIXELS = 4
local CAST_BORDER_PIXELS = 2
local CAST_BAR_SCALE = 1
local TARGET_FOCUS_CAST_HEIGHT = 18
local TARGET_FOCUS_ICON_SIZE = 24
local TARGET_FOCUS_BORDER_PIXELS = 3
local NATIVE_UNIT_CAST_WIDTH = 150
local NATIVE_UNIT_CAST_HEIGHT = 10
local TARGET_FOCUS_CAST_GAP = 8
local CAST_FILL_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local CAST_COLORS = {
	cast = { 0.75, 0.65, 0.12, 1 },
	channel = { 0.12, 0.62, 0.28, 1 },
	interrupted = { 0.70, 0.18, 0.16, 1 },
	nonInterruptible = { 0.32, 0.32, 0.32, 1 },
}
local CAST_COLOR_OBJECTS = {}
for key, color in pairs(CAST_COLORS) do
	CAST_COLOR_OBJECTS[key] = CreateColor(unpack(color))
end

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature

local eventFrame = CreateFrame("Frame")
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
local legacyStates = setmetatable({}, { __mode = "k" })
local hiddenRegions = setmetatable({}, { __mode = "k" })
local reparentedRegions = setmetatable({}, { __mode = "k" })
local compactStates = setmetatable({}, { __mode = "k" })
local castBarStates = setmetatable({}, { __mode = "k" })
local nativeTextStates = setmetatable({}, { __mode = "k" })
local powerMirrors = setmetatable({}, { __mode = "k" })
local powerMirrorUnits = setmetatable({}, { __mode = "k" })
local selectedPowerSources = setmetatable({}, { __mode = "k" })
local hiddenPowerTargets = setmetatable({}, { __mode = "k" })
local UpdateElementalPlayerPower
local QueueElementalPlayerPower
local pendingCompactFrames = setmetatable({}, { __mode = "k" })
local partyPlayerVisibilityStates = setmetatable({}, { __mode = "k" })

local function IsEditModeActive()
	return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
end

local function GetPixelSize(region)
	local scale = region:GetEffectiveScale()
	if not scale or scale <= 0 then
		return 1
	end
	if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
		return PixelUtil.GetPixelToUIUnitFactor() / scale
	end
	local physicalHeight = select(2, GetPhysicalScreenSize())
	return physicalHeight and physicalHeight > 0 and (768 / physicalHeight) / scale or 1 / scale
end

local function HideNativeRegion(region, pauseInEditMode)
	if not region then
		return
	end

	local state = hiddenRegions[region]
	if not state then
		state = { alpha = region:GetAlpha(), active = true, pauseInEditMode = pauseInEditMode }
		hiddenRegions[region] = state
		hooksecurefunc(region, "SetAlpha", function(self, alpha)
			local current = hiddenRegions[self]
			if not Feature._enabled or not current or not current.active or current.settingAlpha
				or (current.pauseInEditMode and IsEditModeActive()) then
				return
			end
			current.alpha = alpha
			current.settingAlpha = true
			self:SetAlpha(0)
			current.settingAlpha = false
		end)
		hooksecurefunc(region, "Show", function(self)
			local current = hiddenRegions[self]
			if Feature._enabled and current and current.active and not current.settingAlpha
				and not (current.pauseInEditMode and IsEditModeActive()) then
				current.settingAlpha = true
				self:SetAlpha(0)
				current.settingAlpha = false
			end
		end)
		hooksecurefunc(region, "SetShown", function(self)
			local current = hiddenRegions[self]
			if Feature._enabled and current and current.active and not current.settingAlpha
				and not (current.pauseInEditMode and IsEditModeActive()) then
				current.settingAlpha = true
				self:SetAlpha(0)
				current.settingAlpha = false
			end
		end)
	else
		if not state.active then state.alpha = region:GetAlpha() end
		state.active = true
	end

	state.settingAlpha = true
	region:SetAlpha(0)
	state.settingAlpha = false
end

local function RestoreNativeRegion(region)
	local state = region and hiddenRegions[region]
	if not state or not state.active then return end
	state.active = false
	state.settingAlpha = true
	region:SetAlpha(state.alpha)
	state.settingAlpha = false
end

local function RestoreNativeRegions()
	for region, state in pairs(hiddenRegions) do
		state.active = false
		state.settingAlpha = true
		region:SetAlpha(state.alpha)
		state.settingAlpha = false
	end
	for region, parent in pairs(reparentedRegions) do
		region:SetParent(parent)
		reparentedRegions[region] = nil
	end
end

local function ReparentNativeRegion(region)
	if not region then
		return
	end
	if not reparentedRegions[region] then
		reparentedRegions[region] = region:GetParent()
	end
	region:SetParent(hiddenParent)
end

local function SetBetterUIFont(fontString, nativeFontString)
	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	local fontFile, fallbackSize
	if fontObject then
		fontFile, fallbackSize = fontObject:GetFont()
	end
	local nativeSize
	if nativeFontString then
		nativeSize = select(2, nativeFontString:GetFont())
	end
	if fontObject then
		-- Keep the alphabet-specific members (not just the current Latin file).
		-- SetFontObject also resets justification, so preserve our bar layout.
		local justifyH, justifyV = fontString:GetJustifyH(), fontString:GetJustifyV()
		fontString:SetFontObject(fontObject)
		fontString:SetTextHeight(nativeSize or fallbackSize or 12)
		fontString:SetJustifyH(justifyH)
		fontString:SetJustifyV(justifyV)
	else
		fontString:SetFont(fontFile or STANDARD_TEXT_FONT, nativeSize or fallbackSize or 12, "OUTLINE")
	end
	fontString:SetShadowOffset(0, 0)
	fontString:SetTextColor(1, 1, 1, 1)
end

local function StyleNativeText(region)
	if not region then
		return
	end
	local state = nativeTextStates[region]
	if not state then
		local file, size, flags = region:GetFont()
		local fontObject = region:GetFontObject()
		if fontObject then
			local objectFile, objectSize, objectFlags = fontObject:GetFont()
			if file ~= objectFile or size ~= objectSize or flags ~= objectFlags then
				fontObject = nil -- Preserve an existing per-string font override.
			end
		end
		state = {
			file = file,
			size = size,
			flags = flags,
			fontObject = fontObject,
			color = { region:GetTextColor() },
			shadowOffset = { region:GetShadowOffset() },
		}
		nativeTextStates[region] = state
		for _, method in ipairs({ "SetTextColor", "SetVertexColor" }) do
			hooksecurefunc(region, method, function(self, ...)
				if not Feature._enabled or not state.active or state.setting then
					return
				end
				state.color = { ... }
				if IsEditModeActive() then
					return
				end
				state.setting = true
				self:SetTextColor(1, 1, 1, 1)
				state.setting = false
			end)
		end
		hooksecurefunc(region, "SetFont", function(self, file, size, flags)
			if not Feature._enabled or not state.active or state.setting then
				return
			end
			state.file, state.size, state.flags = file, size, flags
			state.fontObject = nil
			if IsEditModeActive() then
				return
			end
			state.setting = true
			SetBetterUIFont(self, self)
			state.setting = false
		end)
		hooksecurefunc(region, "SetFontObject", function(self, object)
			if not Feature._enabled or not state.active or state.setting then
				return
			end
			state.fontObject = object
			state.file, state.size, state.flags = self:GetFont()
			if IsEditModeActive() then
				return
			end
			state.setting = true
			SetBetterUIFont(self, self)
			state.setting = false
		end)
		hooksecurefunc(region, "SetFontHeight", function(self)
			if not Feature._enabled or not state.active or state.setting then
				return
			end
			state.size = select(2, self:GetFont()) or state.size
			if IsEditModeActive() then
				return
			end
			state.setting = true
			SetBetterUIFont(self, self)
			state.setting = false
		end)
	end
	state.active = true
	state.setting = true
	SetBetterUIFont(region, region)
	state.setting = false
end

local function GetClassColor(unit)
	if not unit or not UnitIsPlayer(unit) then
		return nil
	end

	local class = UnitClassBase(unit)
	local secret = issecretvalue and issecretvalue(class)
	if not secret and class == nil then
		return nil
	end
	-- Nested unit identities may return secret class tokens. The native lookup
	-- accepts those tokens and returns a renderable color; Lua table indexing
	-- or scrubbing would either error or discard the correct class color.
	if C_ClassColor and C_ClassColor.GetClassColor then
		return C_ClassColor.GetClassColor(class)
	end
	if not secret then
		return RAID_CLASS_COLORS[class]
	end
end

local function Scrub(value)
	if scrubsecretvalues then
		return scrubsecretvalues(value)
	end
	if issecretvalue and issecretvalue(value) then
		return nil
	end
	return value
end

local function GetBetterBlizzBaseColor(unit)
	local db = _G.BetterBlizzPlatesDB
	if not db or not C_AddOns.IsAddOnLoaded("BetterBlizzPlates") or not unit then
		return nil
	end
	local isPlayer = Scrub(UnitIsPlayer(unit))
	local isFriend = Scrub(UnitIsFriend("player", unit))
	local tapDenied = Scrub(UnitIsTapDenied(unit))
	if tapDenied then
		return 0.9, 0.9, 0.9
	end

	local inInstance, instanceType = IsInInstance()
	local inPvE = inInstance and (instanceType == "party" or instanceType == "raid" or instanceType == "scenario")
	if db.colorNPC and isPlayer == false and isFriend == false and (inPvE or db.colorNPCEverywhere) then
		local neutralOutOfCombat = db.colorNPCNeutralHpCombatOnly
			and Scrub(UnitReaction(unit, "player")) == 4
			and Scrub(UnitAffectingCombat(unit)) == false
		if not neutralOutOfCombat then
			local classification = Scrub(UnitClassification(unit))
			local caster = Scrub(UnitHasPowerType(unit, Enum.PowerType.Mana))
			local color
			if classification == "worldboss" then
				color = db.npcColorBoss
			elseif classification == "rare" or classification == "rareelite" then
				color = db.npcColorRareElite
			elseif classification == "trivial" then
				color = caster and db.npcColorCaster or db.npcColorTrivial
			elseif classification == "minus" then
				color = caster and db.npcColorCaster or db.npcColorMinus
			elseif classification == "elite" then
				local level = Scrub(UnitEffectiveLevel(unit))
				local playerLevel = Scrub(UnitEffectiveLevel("player"))
				if Scrub(UnitIsBossMob(unit)) or Scrub(UnitIsQuestBoss(unit)) or level == -1 or (level and playerLevel and level >= playerLevel + 2) then
					color = db.npcColorBoss
				elseif Scrub(UnitIsLieutenant(unit)) or (level and playerLevel and level == playerLevel + 1) then
					color = db.npcColorMiniboss
				else
					color = caster and db.npcColorCaster or db.npcColorMelee
				end
			elseif classification == "normal" then
				color = caster and db.npcColorCaster or db.npcColorMelee
			end
			if color then
				return color[1], color[2], color[3]
			end
		end
	end

	if isFriend == true and db.friendlyHealthBarColor then
		if (isPlayer == true and db.friendlyHealthBarColorPlayer) or (isPlayer == false and db.friendlyHealthBarColorNpc) then
			local color = db.friendlyHealthBarColorRGB
			if color then
				return color[1], color[2], color[3]
			end
		end
	elseif isFriend == false and db.enemyHealthBarColor and (not db.enemyHealthBarColorNpcOnly or isPlayer == false) then
		local reaction = Scrub(UnitReaction(unit, "player"))
		local color = reaction == 4 and db.enemyNeutralHealthBarColorRGB or db.enemyHealthBarColorRGB
		if color then
			return color[1], color[2], color[3]
		end
	end
end

local function ApplyHealthColor(source, target, unitOverride)
	local unit = unitOverride or (source and source.unit)
	-- The player's pet belongs to its owner's class-color presentation, not
	-- the NPC/reaction palette (which can change as native pet state updates).
	local classColor = GetClassColor(source and source == _G.PetFrameHealthBar and "player" or unit)
	if classColor then
		local r, g, b = classColor.r, classColor.g, classColor.b
		if (_G.BetterUIDB or NS.DB or {}).unitFramesDimClassColors == true then
			local token = Scrub(unit)
			local eligible = token == "player" or token == "pet" or token == "target" or token == "focus"
				or token == "targettarget" or token == "focustarget"
				or type(token) == "string" and token:match("^party%d+$")
			local pr, pg, pb = Scrub(r), Scrub(g), Scrub(b)
			if eligible and type(pr) == "number" and type(pg) == "number" and type(pb) == "number" then
				r, g, b = pr * .65, pg * .65, pb * .65
			end
		end
		target:SetStatusBarColor(r, g, b, 1)
		return
	end
	local red, green, blue
	if NS.PlatynatorColors then red, green, blue = NS.PlatynatorColors:GetBaseColor(unit) end
	if red == nil then red, green, blue = GetBetterBlizzBaseColor(unit) end
	if red then
		target:SetStatusBarColor(red, green, blue, 1)
		return
	end
	if unit then
		local r, g, b, a = UnitSelectionColor(unit, true)
		-- Only this native fallback is dimmed. Successful Platynator/BBP
		-- inheritance has already returned above and must never be scaled twice.
		if (_G.BetterUIDB or NS.DB or {}).unitFramesDimClassColors == true and Scrub(UnitIsPlayer(unit)) == false then
			local pr, pg, pb = Scrub(r), Scrub(g), Scrub(b)
			if type(pr) == "number" and type(pg) == "number" and type(pb) == "number" then r, g, b = pr * .65, pg * .65, pb * .65 end
		end
		target:SetStatusBarColor(r, g, b, a)
		return
	end
	target:SetStatusBarColor(source:GetStatusBarColor())
end

local function ApplyTextVisibility(mirror)
	local db = _G.BetterUIDB or NS.DB or {}
	local hide = false
	if mirror.root == _G.PetFrame and mirror.powerTarget then
		hide = Scrub(mirror.powerTarget:IsShown()) == false
	end
	if mirror.root == _G.PlayerFrame then
		hide = (mirror.role == "name" and db.unitFramesHidePlayerName)
			or (mirror.role == "level" and db.unitFramesHidePlayerLevel)
	end
	if not hide and mirror.role == "level" and db.unitFramesHideHighLevels then
		local text = Scrub(mirror.source:GetText())
		local level = tonumber(text)
		hide = level ~= nil and level >= 90
	end
	if mirror.powerSource and selectedPowerSources[mirror.powerTarget]
		and selectedPowerSources[mirror.powerTarget] ~= mirror.powerSource then hide = true end
	if mirror.powerTarget and hiddenPowerTargets[mirror.powerTarget] then hide = true end
	mirror.target:SetShown(not hide)
end

local function SyncText(mirror)
	local source, target = mirror.source, mirror.target
	if not source or not target then
		return
	end
	SetBetterUIFont(target, source)
	target:SetText(source:GetText())
	target:SetTextColor(1, 1, 1, 1)
	ApplyTextVisibility(mirror)
	local alpha = source:GetAlpha()
	local hiddenState = hiddenRegions[source]
	if hiddenState then
		alpha = hiddenState.alpha
	end
	target:SetAlpha(alpha)
	mirror.visibilityFrame:SetAlphaFromBoolean(source:IsShown())
end

local function SyncIndicator(mirror)
	if Feature._enabled then
		local unit = mirror.root == _G.PlayerFrame and "player" or mirror.root.unit
		if mirror.kind == "combat" then
			mirror.target:SetAlphaFromBoolean(UnitAffectingCombat("player"))
		elseif unit then
			mirror.target:SetAlphaFromBoolean(UnitIsGroupLeader(unit))
		else
			mirror.target:SetAlpha(0)
		end
	end
end

local function RefreshIndicators()
	if not Feature._enabled then
		return
	end
	for _, state in pairs(legacyStates) do
		for _, mirror in ipairs(state.indicators) do
			SyncIndicator(mirror)
		end
	end
end

local function CreateIndicatorMirror(state, definition)
	local source = definition.source
	if not source or state.indicatorSources[source] then
		return
	end
	local target = state.indicatorFrame:CreateTexture(nil, "OVERLAY", nil, 7)
	target:SetAtlas(definition.atlas, false)
	target:SetSize(definition.size or 16, definition.size or 16)
	target:SetPoint(
		definition.point,
		state.holder,
		definition.relativePoint,
		definition.x or 0,
		definition.y or 0
	)
	local mirror = { source = source, target = target, root = state.root, kind = definition.kind or "leader" }
	state.indicators[#state.indicators + 1] = mirror
	state.indicatorSources[source] = true
	hooksecurefunc(source, "Show", function()
		SyncIndicator(mirror)
	end)
	hooksecurefunc(source, "Hide", function()
		SyncIndicator(mirror)
	end)
	hooksecurefunc(source, "SetShown", function()
		SyncIndicator(mirror)
	end)
	SyncIndicator(mirror)
	HideNativeRegion(source)
end

local function InstallTextHooks(mirror)
	local source, target = mirror.source, mirror.target
	if mirror.hooked then
		return
	end
	mirror.hooked = true

	local function KeepNameSourceHidden()
		local state = hiddenRegions[source]
		if Feature._enabled and mirror.role == "name" and state and state.active then
			-- Font/color setters can update a FontString without calling SetAlpha.
			-- Keep its native label suppressed after those changes as well.
			state.settingAlpha = true
			source:SetAlpha(0)
			state.settingAlpha = false
		end
	end

	hooksecurefunc(source, "SetText", function(_, text)
		if Feature._enabled then
			target:SetText(text)
			ApplyTextVisibility(mirror)
			KeepNameSourceHidden()
		end
	end)
	hooksecurefunc(source, "SetFormattedText", function(_, ...)
		if Feature._enabled then
			target:SetFormattedText(...)
			ApplyTextVisibility(mirror)
			KeepNameSourceHidden()
		end
	end)
	hooksecurefunc(source, "SetAlpha", function(_, alpha)
		local hiddenState = hiddenRegions[source]
		if Feature._enabled and not (hiddenState and hiddenState.settingAlpha) then
			target:SetAlpha(alpha)
		end
	end)
	hooksecurefunc(source, "Show", function()
		if Feature._enabled then
			mirror.visibilityFrame:SetAlpha(1)
		end
	end)
	hooksecurefunc(source, "Hide", function()
		if Feature._enabled then
			mirror.visibilityFrame:SetAlpha(0)
		end
	end)
	hooksecurefunc(source, "SetShown", function(_, shown)
		if Feature._enabled then
			mirror.visibilityFrame:SetAlphaFromBoolean(shown)
		end
	end)
	for _, method in ipairs({ "SetFont", "SetFontObject" }) do
		hooksecurefunc(source, method, function()
			if Feature._enabled then
				SetBetterUIFont(target, source)
				KeepNameSourceHidden()
			end
		end)
	end
	if mirror.role == "name" then
		hooksecurefunc(source, "SetTextColor", KeepNameSourceHidden)
		hooksecurefunc(source, "SetVertexColor", KeepNameSourceHidden)
	end
end

local function AnchorMirror(target, role, healthBar, powerBar, holder)
	target:ClearAllPoints()
	local isPet = holder:GetParent() == _G.PetFrame
	local root = holder:GetParent()
	local isSecondary = (_G.TargetFrame and root == TargetFrame.totFrame) or (_G.FocusFrame and root == FocusFrame.totFrame)
	if isSecondary and role == "name" then
		target:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 4, 0)
		target:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", -4, 0)
		target:SetJustifyH("CENTER")
	elseif isPet and role == "name" then
		target:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 5, -2)
		target:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", -5, -2)
		target:SetJustifyH("LEFT")
	elseif isPet and role == "healthCenter" then
		target:SetPoint("BOTTOM", healthBar, "BOTTOM", 0, 2)
		target:SetJustifyH("CENTER")
	elseif isPet and role == "healthLeft" then
		target:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMLEFT", 5, 2)
		target:SetJustifyH("LEFT")
	elseif isPet and role == "healthRight" then
		target:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", -5, 2)
		target:SetJustifyH("RIGHT")
	elseif role == "name" then
		target:SetPoint("TOPLEFT", healthBar, "TOPLEFT", 5, -4)
		target:SetPoint("RIGHT", healthBar, "CENTER", -2, 0)
		target:SetJustifyH("LEFT")
	elseif role == "level" then
		target:SetPoint("TOPRIGHT", healthBar, "TOPRIGHT", -5, -4)
		target:SetJustifyH("RIGHT")
	elseif role == "healthLeft" then
		target:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMLEFT", 5, 4)
		target:SetJustifyH("LEFT")
	elseif role == "healthRight" then
		target:SetPoint("BOTTOMRIGHT", healthBar, "BOTTOMRIGHT", -5, 4)
		target:SetJustifyH("RIGHT")
	elseif role == "powerLeft" then
		target:SetPoint("LEFT", powerBar, "LEFT", 5, 0)
		target:SetJustifyH("LEFT")
	elseif role == "powerRight" then
		target:SetPoint("RIGHT", powerBar, "RIGHT", -5, 0)
		target:SetJustifyH("RIGHT")
	elseif role == "powerCenter" then
		target:SetPoint("CENTER", powerBar, "CENTER", 0, 0)
		target:SetJustifyH("CENTER")
	else
		target:SetPoint("CENTER", healthBar, "CENTER", 0, 0)
		target:SetJustifyH("CENTER")
	end
	target:SetJustifyV("MIDDLE")
	target:SetWordWrap(false)
	target:SetDrawLayer("OVERLAY", 7)
end

local function LayoutPlayerHealthText(state)
	if state.root ~= _G.PlayerFrame then
		return
	end
	local db = _G.BetterUIDB or NS.DB or {}
	local level = Scrub(UnitLevel("player"))
	local hideLevel = db.unitFramesHidePlayerLevel
		or (db.unitFramesHideHighLevels and type(level) == "number" and level >= 90)
	local centerHealthRow = state.energyRowHidden or (db.unitFramesHidePlayerName and hideLevel)
	for _, mirror in ipairs(state.mirrors) do
		if mirror.role == "healthLeft" or mirror.role == "healthRight" or mirror.role == "healthCenter" then
			AnchorMirror(mirror.target, mirror.role, state.healthBar, state.powerBar, state.holder)
			if centerHealthRow and mirror.role ~= "healthCenter" then
				local left = mirror.role == "healthLeft"
				local point = left and "LEFT" or "RIGHT"
				mirror.target:ClearAllPoints()
				mirror.target:SetPoint(point, state.healthBar, point, left and 5 or -5, 0)
			end
		end
	end
end

local function CreateTextMirror(state, source, role, powerSource)
	if not source or state.mirroredSources[source] then
		return
	end
	state.mirroredSources[source] = true

	local visibilityFrame = CreateFrame("Frame", nil, state.textFrame)
	visibilityFrame:SetAllPoints(state.textFrame)
	visibilityFrame:EnableMouse(false)
	local target = visibilityFrame:CreateFontString(nil, "OVERLAY")
	AnchorMirror(target, role, state.healthBar, state.powerBar, state.holder)
	local mirror = { source = source, target = target, role = role, root = state.root, visibilityFrame = visibilityFrame }
	if role == "powerLeft" or role == "powerRight" or role == "powerCenter" then
		mirror.powerSource = powerSource or state.sourcePowerBar
		mirror.powerTarget = state.powerBar
	end
	state.mirrors[#state.mirrors + 1] = mirror
	InstallTextHooks(mirror)
	SyncText(mirror)
	HideNativeRegion(source)
end

local function SyncStatusBar(source, target)
	if not source or not target then
		return
	end
	if selectedPowerSources[target] and selectedPowerSources[target] ~= source then return end
	target:SetMinMaxValues(source:GetMinMaxValues())
	target:SetValue(source:GetValue())
	target:SetStatusBarColor(source:GetStatusBarColor())
	target:SetAlphaFromBoolean(source:IsShown(), hiddenPowerTargets[target] and 0 or 1, 0)
end

local function ApplyPowerColor(source, target)
	if selectedPowerSources[target] and selectedPowerSources[target] ~= source then return end
	local info = source.overrideInfo
		or (PowerBarColor and source.powerToken and PowerBarColor[source.powerToken])
		or (PowerBarColor and source.powerType and PowerBarColor[source.powerType])
	local r, g, b, a
	if info and info.r and info.g and info.b then r, g, b, a = info.r, info.g, info.b, 1
	else r, g, b, a = source:GetStatusBarColor() end
	if (_G.BetterUIDB or NS.DB or {}).unitFramesDimPowerColors == true then
		local unit = Scrub(powerMirrorUnits[target]) or Scrub(source.unit)
		local eligible = unit == "player" or unit == "pet" or unit == "target" or unit == "focus"
			or type(unit) == "string" and unit:match("^party%d+$")
		local pr, pg, pb = Scrub(r), Scrub(g), Scrub(b)
		if eligible and type(pr) == "number" and type(pg) == "number" and type(pb) == "number" then
			r, g, b = pr * .65, pg * .65, pb * .65
		end
	end
	target:SetStatusBarColor(r, g, b, a)
end

local function InstallStatusBarHooks(source, target, barType, unitOverride, nameOnly)
	local isPowerBar = barType == "power"
	local function IsSelected()
		return not isPowerBar or not selectedPowerSources[target] or selectedPowerSources[target] == source
	end
	if isPowerBar then
		powerMirrors[source] = target
		local unit = Scrub(unitOverride)
		if unit then powerMirrorUnits[target] = unit end
	end
	if not nameOnly then
		hooksecurefunc(source, "SetMinMaxValues", function(_, minimum, maximum)
			if Feature._enabled and (not isPowerBar or IsSelected()) then
				target:SetMinMaxValues(minimum, maximum)
			end
		end)
		hooksecurefunc(source, "SetValue", function(_, value, interpolation)
			if Feature._enabled and (not isPowerBar or IsSelected()) then
				target:SetValue(value, interpolation)
			end
		end)
	end
	hooksecurefunc(source, "SetStatusBarColor", function(_, ...)
		if Feature._enabled and (not isPowerBar or IsSelected()) then
			if isPowerBar then
				ApplyPowerColor(source, target)
			elseif barType == "health" then
				ApplyHealthColor(source, target, unitOverride)
			else
				target:SetStatusBarColor(...)
			end
		end
	end)
	if nameOnly then return end
	hooksecurefunc(source, "Show", function()
		if Feature._enabled and (not isPowerBar or IsSelected()) then
			target:SetAlpha(hiddenPowerTargets[target] and 0 or 1)
		end
	end)
	hooksecurefunc(source, "Hide", function()
		if Feature._enabled and (not isPowerBar or IsSelected()) then
			target:SetAlpha(0)
		end
	end)
	hooksecurefunc(source, "SetShown", function(_, shown)
		if Feature._enabled and (not isPowerBar or IsSelected()) then
			target:SetAlphaFromBoolean(shown, hiddenPowerTargets[target] and 0 or 1, 0)
		end
	end)
	if IsSelected() then target:SetAlphaFromBoolean(source:IsShown(), hiddenPowerTargets[target] and 0 or 1, 0) end
	if isPowerBar then
		ApplyPowerColor(source, target)
	end
end

local function AddFlatBackground(bar)
	local background = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
	background:SetAllPoints(bar)
	background:SetColorTexture(unpack(BACKGROUND_COLOR))
	return background
end

local function MirrorRegionVisibility(source, target)
	hooksecurefunc(source, "Show", function()
		if Feature._enabled then
			target:SetAlpha(1)
		end
	end)
	hooksecurefunc(source, "Hide", function()
		if Feature._enabled then
			target:SetAlpha(0)
		end
	end)
	hooksecurefunc(source, "SetShown", function(_, shown)
		if Feature._enabled then
			target:SetAlphaFromBoolean(shown)
		end
	end)
end

local function CreateOverflowAbsorb(parent, healthBar, level)
	if type(UnitGetTotalAbsorbs) ~= "function" or type(UnitHealthMax) ~= "function" then return nil end
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:EnableMouse(false); bar:SetAllPoints(healthBar); bar:SetFrameLevel(level)
	bar:SetReverseFill(true); bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(CAST_FILL_TEXTURE) or CAST_FILL_TEXTURE)
	bar:GetStatusBarTexture():SetDrawLayer("BORDER", 5)
	bar:SetStatusBarColor(unpack(ABSORB_COLOR)); bar:SetAlpha(0)
	return bar
end
local function UpdateOverflowAbsorb(bar, gate, glowSource, unit, normalAlpha)
	if not bar then return end
	unit = Scrub(unit)
	if type(unit) ~= "string" or unit == "" then
		bar:SetAlpha(0); gate:SetAlpha(normalAlpha or 1); return
	end
	-- Both amounts and the native overflow predicate may be secret. Forward
	-- directly to C widgets; no comparisons, arithmetic, or value snapshots.
	bar:SetMinMaxValues(0, UnitHealthMax(unit))
	bar:SetValue(UnitGetTotalAbsorbs(unit))
	local overflowing = glowSource:IsShown()
	bar:SetAlphaFromBoolean(overflowing)
	gate:SetAlphaFromBoolean(overflowing, 0, normalAlpha or 1)
end
local function SyncOneAbsorbMirror(state, mirror)
	if not mirror then return end
	-- Treat native geometry as opaque status-bar values. In particular, never
	-- divide the mask width or pass it to a tainted geometry setter.
	mirror.bar:SetMinMaxValues(0, state.sourceHealthBar:GetWidth())
	mirror.bar:SetValue(mirror.mask:GetWidth())
	mirror.bar:SetAlphaFromBoolean(mirror.source:IsShown())
	if mirror.glow then mirror.glow:SetAlphaFromBoolean(mirror.glowSource:IsShown()) end
	UpdateOverflowAbsorb(mirror.overflowBar, mirror.normalGate, mirror.glowSource, state.unit)
end

local function SyncAbsorbMirror(state)
	SyncOneAbsorbMirror(state, state.absorbMirror)
	SyncOneAbsorbMirror(state, state.healAbsorbMirror)
end

local function CreateAbsorbMirror(state, spec)
	local source = spec.healthBar.TotalAbsorbBar or state.root.totalAbsorbBar
	if not source or not source.FillMask then
		return
	end

	local normalGate = CreateFrame("Frame", nil, state.healthBar)
	normalGate:SetAllPoints(state.healthBar); normalGate:SetFrameLevel(state.healthBar:GetFrameLevel() + 1); normalGate:EnableMouse(false)
	local bar = CreateFrame("StatusBar", nil, normalGate)
	bar:EnableMouse(false)
	bar:SetFrameLevel(state.healthBar:GetFrameLevel() + 1)
	local healthFill = state.healthBar:GetStatusBarTexture()
	bar:SetPoint("TOPLEFT", healthFill, "TOPRIGHT")
	bar:SetPoint("BOTTOMLEFT", healthFill, "BOTTOMRIGHT")
	bar:SetWidth(spec.width)
	bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(CAST_FILL_TEXTURE) or CAST_FILL_TEXTURE)
	bar:SetStatusBarColor(unpack(ABSORB_COLOR))
	local mirror = { source = source, mask = source.FillMask, bar = bar, normalGate = normalGate }
	state.absorbMirror = mirror
	MirrorRegionVisibility(source, bar)
	hooksecurefunc(source.FillMask, "SetWidth", function(_, width)
		if Feature._enabled then
			bar:SetMinMaxValues(0, state.sourceHealthBar:GetWidth())
			bar:SetValue(width)
		end
	end)

	local glowSource = spec.healthBar.OverAbsorbGlow or state.root.overAbsorbGlow
	if glowSource then
		mirror.overflowBar = CreateOverflowAbsorb(state.healthBar, state.healthBar, bar:GetFrameLevel())
		local glow = state.healthBar:CreateTexture(nil, "OVERLAY", nil, 7)
		glow:SetColorTexture(ABSORB_COLOR[1], ABSORB_COLOR[2], ABSORB_COLOR[3], 0.9)
		mirror.glow, mirror.glowSource = glow, glowSource
		MirrorRegionVisibility(glowSource, glow)
	end
	SyncAbsorbMirror(state)
end

local function CreateHealAbsorbMirror(state, spec)
	local source = spec.healthBar.HealAbsorbBar or state.root.healAbsorbBar
	if not source or not source.FillMask then return end

	local bar = CreateFrame("StatusBar", nil, state.healthBar)
	bar:EnableMouse(false)
	bar:SetFrameLevel(state.healthBar:GetFrameLevel() + 2)
	local healthFill = state.healthBar:GetStatusBarTexture()
	bar:SetPoint("TOPRIGHT", healthFill, "TOPRIGHT")
	bar:SetPoint("BOTTOMRIGHT", healthFill, "BOTTOMRIGHT")
	bar:SetWidth(spec.width)
	bar:SetReverseFill(true)
	bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(CAST_FILL_TEXTURE) or CAST_FILL_TEXTURE)
	bar:SetStatusBarColor(unpack(HEAL_ABSORB_COLOR))
	local mirror = { source = source, mask = source.FillMask, bar = bar }
	state.healAbsorbMirror = mirror
	MirrorRegionVisibility(source, bar)
	hooksecurefunc(source.FillMask, "SetWidth", function(_, width)
		if Feature._enabled then
			bar:SetMinMaxValues(0, state.sourceHealthBar:GetWidth())
			bar:SetValue(width)
		end
	end)

	local glowSource = spec.healthBar.OverHealAbsorbGlow or state.root.overHealAbsorbGlow
	if glowSource then
		local glow = state.healthBar:CreateTexture(nil, "OVERLAY", nil, 7)
		glow:SetColorTexture(HEAL_ABSORB_COLOR[1], HEAL_ABSORB_COLOR[2], HEAL_ABSORB_COLOR[3], 0.9)
		mirror.glow, mirror.glowSource = glow, glowSource
		MirrorRegionVisibility(glowSource, glow)
	end
	SyncAbsorbMirror(state)
end

local function LayoutLegacyBorder(state)
	local pixel = GetPixelSize(state.holder)
	local size = BORDER_PIXELS * pixel
	local top, bottom, left, right, divider = unpack(state.edges)

	top:SetHeight(size)
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", state.holder, "TOPLEFT", -pixel, pixel)
	top:SetPoint("TOPRIGHT", state.holder, "TOPRIGHT", pixel, pixel)

	bottom:SetHeight(size)
	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", state.holder, "BOTTOMLEFT", -pixel, -pixel)
	bottom:SetPoint("BOTTOMRIGHT", state.holder, "BOTTOMRIGHT", pixel, -pixel)

	left:SetWidth(size)
	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", state.holder, "TOPLEFT", -pixel, pixel)
	left:SetPoint("BOTTOMLEFT", state.holder, "BOTTOMLEFT", -pixel, -pixel)

	right:SetWidth(size)
	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", state.holder, "TOPRIGHT", pixel, pixel)
	right:SetPoint("BOTTOMRIGHT", state.holder, "BOTTOMRIGHT", pixel, -pixel)

	divider:SetHeight(size)
	divider:ClearAllPoints()
	divider:SetPoint("BOTTOMLEFT", state.healthBar, "BOTTOMLEFT", 0, -pixel)
	divider:SetPoint("BOTTOMRIGHT", state.healthBar, "BOTTOMRIGHT", 0, -pixel)

	local glow = state.absorbMirror and state.absorbMirror.glow
	if glow then
		glow:ClearAllPoints()
		glow:SetPoint("TOPRIGHT", state.healthBar, "TOPRIGHT", -size, -pixel)
		glow:SetPoint("BOTTOMRIGHT", state.healthBar, "BOTTOMRIGHT", -size, pixel)
		glow:SetWidth(2 * pixel)
	end
	local healAbsorbGlow = state.healAbsorbMirror and state.healAbsorbMirror.glow
	if healAbsorbGlow then
		healAbsorbGlow:ClearAllPoints()
		healAbsorbGlow:SetPoint("TOPLEFT", state.healthBar, "TOPLEFT", size, -pixel)
		healAbsorbGlow:SetPoint("BOTTOMLEFT", state.healthBar, "BOTTOMLEFT", size, pixel)
		healAbsorbGlow:SetWidth(2 * pixel)
	end
end

local function CollectBarRegions(bar, regions)
	if not bar then
		return
	end
	regions[#regions + 1] = bar:GetStatusBarTexture()
	for _, key in ipairs({
		"Background",
		"Spark",
		"OverAbsorbGlow",
		"OverHealAbsorbGlow",
	}) do
		regions[#regions + 1] = bar[key]
	end
	for _, key in ipairs({ "MyHealPredictionBar", "OtherHealPredictionBar", "HealAbsorbBar", "TotalAbsorbBar" }) do
		local segment = bar[key]
		if segment then
			regions[#regions + 1] = segment.Fill
			regions[#regions + 1] = segment.TiledFillOverlay
			regions[#regions + 1] = segment.LeftShadow
			regions[#regions + 1] = segment.RightShadow
		end
	end
end

local function LayoutLegacyHolder(holder, spec)
	holder:ClearAllPoints()
	holder:SetSize(spec.width, spec.height)
	holder:SetPoint("CENTER", holder:GetParent(), "CENTER", spec.offsetX or 0, spec.offsetY or 0)
end

local function CreateLegacyState(root, spec)
	local holder = CreateFrame("Frame", nil, root)
	LayoutLegacyHolder(holder, spec)
	holder:SetFrameLevel(root:GetFrameLevel() + 1)
	holder:EnableMouse(false)
	local holderBackground = holder:CreateTexture(nil, "BACKGROUND", nil, -8)
	holderBackground:SetAllPoints(holder)
	holderBackground:SetColorTexture(unpack(BACKGROUND_COLOR))

	local powerBar = CreateFrame("StatusBar", nil, holder)
	powerBar:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
	powerBar:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT")
	powerBar:SetHeight(spec.powerHeight or 8)
	powerBar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(BAR_TEXTURE) or BAR_TEXTURE)
	AddFlatBackground(powerBar)

	local healthBar = CreateFrame("StatusBar", nil, holder)
	healthBar:SetPoint("TOPLEFT", holder, "TOPLEFT")
	healthBar:SetPoint("BOTTOMRIGHT", powerBar, "TOPRIGHT", 0, 0)
	healthBar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(BAR_TEXTURE) or BAR_TEXTURE)
	healthBar:SetClipsChildren(true)
	AddFlatBackground(healthBar)

	local borderFrame = CreateFrame("Frame", nil, holder)
	borderFrame:SetAllPoints(holder)
	borderFrame:SetFrameLevel(holder:GetFrameLevel() + 3)
	local edges = {}
	for index = 1, 5 do
		local edge = borderFrame:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(0, 0, 0, 1)
		edges[index] = edge
	end

	local textFrame = CreateFrame("Frame", nil, holder)
	textFrame:SetAllPoints(holder)
	textFrame:SetFrameLevel(holder:GetFrameLevel() + 4)
	textFrame:EnableMouse(false)
	local indicatorFrame = CreateFrame("Frame", nil, holder)
	indicatorFrame:SetAllPoints(holder)
	indicatorFrame:SetFrameLevel(textFrame:GetFrameLevel() + 4)
	indicatorFrame:EnableMouse(false)

	local state = {
		root = root,
		holder = holder,
		width = spec.width,
		nameOnly = spec.nameOnly,
		holderBackground = holderBackground,
		healthBar = healthBar,
		powerBar = powerBar,
		borderFrame = borderFrame,
		textFrame = textFrame,
		indicatorFrame = indicatorFrame,
		edges = edges,
		mirrors = {},
		mirroredSources = setmetatable({}, { __mode = "k" }),
		indicators = {},
		indicatorSources = setmetatable({}, { __mode = "k" }),
		sourceHealthBar = spec.healthBar,
		sourcePowerBar = spec.powerBar,
		unit = spec.unit,
	}
	legacyStates[root] = state

	InstallStatusBarHooks(spec.healthBar, healthBar, "health", spec.unit, spec.nameOnly)
	if not spec.nameOnly then
		InstallStatusBarHooks(spec.powerBar, powerBar, "power", spec.unit)
		SyncStatusBar(spec.healthBar, healthBar)
		SyncStatusBar(spec.powerBar, powerBar)
	end
	ApplyHealthColor(spec.healthBar, healthBar, spec.unit)
	if not spec.nameOnly then
		ApplyPowerColor(spec.powerBar, powerBar)
		CreateAbsorbMirror(state, spec)
		if root == _G.PlayerFrame then CreateHealAbsorbMirror(state, spec) end
	end

	for _, definition in ipairs(spec.texts or {}) do
		CreateTextMirror(state, definition[1], definition[2])
	end
	for _, definition in ipairs(spec.indicators or {}) do
		CreateIndicatorMirror(state, definition)
	end

	LayoutLegacyBorder(state)
	return state
end

function NS.GetStyledUnitAuraAnchor(root)
	local state = Feature._enabled and legacyStates[root]
	return state and state.holder
end

local function LayoutSecondaryNameFrame(root, state, spec)
	local parent = root:GetParent()
	local parentState = legacyStates[parent]
	if not parentState then return end
	if not state.nativeSmallGeometry then
		local count = Scrub(root:GetNumPoints())
		local width, height = Scrub(root:GetWidth()), Scrub(root:GetHeight())
		local scale = Scrub(root:GetScale())
		if type(count) ~= "number" or type(width) ~= "number" or type(height) ~= "number" or type(scale) ~= "number" then return end
		local points = {}
		for i = 1, count do
			local point = { root:GetPoint(i) }
			for n = 1, 5 do if issecretvalue and issecretvalue(point[n]) then return end end
			points[i] = point
		end
		state.nativeSmallGeometry = { width = width, height = height, scale = scale, points = points }
	end
	state.settingSmallGeometry = true
	root:SetScale(1)
	root:SetSize(spec.width, spec.height)
	root:ClearAllPoints()
	root:SetPoint("LEFT", parentState.holder, "RIGHT", 10, 0)
	state.settingSmallGeometry = false
	if not state.smallGeometryHooked then
		state.smallGeometryHooked = true
		local function KeepSidePosition()
			if not Feature._enabled or state.settingSmallGeometry then return end
			if InCombatLockdown() then Feature._pendingApply = true; return end
			LayoutSecondaryNameFrame(root, state, spec)
		end
		hooksecurefunc(root, "SetPoint", KeepSidePosition)
		hooksecurefunc(root, "SetScale", KeepSidePosition)
	end
end

local function UpdatePetPowerLayout(state, maximum)
	if not Feature._enabled or state.root ~= _G.PetFrame then return end
	maximum = Scrub(maximum)
	if type(maximum) ~= "number" then return end
	local empty = maximum == 0
	if state.petPowerEmpty ~= empty then
		state.petPowerEmpty = empty
		state.healthBar:ClearAllPoints()
		state.healthBar:SetPoint("TOPLEFT", state.holder, "TOPLEFT")
		if empty then
			state.healthBar:SetPoint("BOTTOMRIGHT", state.holder, "BOTTOMRIGHT")
		else
			state.healthBar:SetPoint("BOTTOMRIGHT", state.powerBar, "TOPRIGHT", 0, 0)
		end
	end
	state.powerBar:SetShown(not empty)
	state.edges[5]:SetShown(not empty)
	for _, mirror in ipairs(state.mirrors) do
		if mirror.powerTarget then ApplyTextVisibility(mirror) end
	end
end

local readyCheckIconStates = setmetatable({}, { __mode = "k" })
local readyCheckFlatAtlases = {
	["UI-LFG-PendingMark"] = "UI-LFG-PendingMark-Raid",
	["UI-LFG-ReadyMark"] = "UI-LFG-ReadyMark-Raid",
	["UI-LFG-DeclineMark"] = "UI-LFG-DeclineMark-Raid",
}
local function StylePlayerReadyCheckIcon(frame)
	local texture = frame.Texture
	if not texture or (texture.IsForbidden and texture:IsForbidden()) then return end
	local state = readyCheckIconStates[texture]
	if not state then
		state = {}
		readyCheckIconStates[texture] = state
		hooksecurefunc(texture, "SetAtlas", function(_, atlas, useAtlasSize)
			if state.setting or not state.active then return end
			atlas = Scrub(atlas)
			if type(atlas) ~= "string" then return end
			state.nativeAtlas, state.nativeSize = atlas, Scrub(useAtlasSize)
			local flat = readyCheckFlatAtlases[atlas]
			if flat then
				state.setting = true; texture:SetAtlas(flat, state.nativeSize); state.setting = false
			end
		end)
	end
	if not state.active then
		state.nativeAtlas, state.nativeSize = Scrub(texture:GetAtlas()), true
	end
	state.active = true
	local flat = readyCheckFlatAtlases[state.nativeAtlas]
	if flat then
		state.setting = true; texture:SetAtlas(flat, state.nativeSize); state.setting = false
	end
end

local function RestorePlayerReadyCheck(state)
	local saved = state.readyCheckLayout
	if not saved then return end
	local frame = saved.frame
	if frame.IsForbidden and frame:IsForbidden() then return end
	local iconState = frame.Texture and readyCheckIconStates[frame.Texture]
	if iconState then
		iconState.active = false
		if type(iconState.nativeAtlas) == "string" then frame.Texture:SetAtlas(iconState.nativeAtlas, iconState.nativeSize) end
	end
	frame:ClearAllPoints()
	for _, point in ipairs(saved.points) do frame:SetPoint(unpack(point, 1, 5)) end
	frame:SetFrameLevel(saved.level)
	state.readyCheckLayout = nil
end

local function LayoutPlayerReadyCheck(state, frame)
	if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
	if state.readyCheckLayout and state.readyCheckLayout.frame ~= frame then RestorePlayerReadyCheck(state) end
	local level = Scrub(state.textFrame:GetFrameLevel())
	if type(level) ~= "number" then return end
	if not state.readyCheckLayout then
		local count, nativeLevel = Scrub(frame:GetNumPoints()), Scrub(frame:GetFrameLevel())
		if type(count) ~= "number" or count < 1 or type(nativeLevel) ~= "number" then return end
		local points = {}
		for index = 1, count do
			local point = { frame:GetPoint(index) }
			for field = 1, 5 do
				if issecretvalue and issecretvalue(point[field]) then return end
			end
			points[index] = point
		end
		state.readyCheckLayout = { frame = frame, points = points, level = nativeLevel }
	end
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", state.healthBar, "CENTER", 0, 0)
	frame:SetFrameLevel(level + 1)
	StylePlayerReadyCheckIcon(frame)
end

local function HideRaidMarker(region)
	if not region or (issecretvalue and issecretvalue(region)) then return end
	if region.IsForbidden and region:IsForbidden() then return end
	if InCombatLockdown() then Feature._pendingApply = true; return end
	ReparentNativeRegion(region)
end

local function StyleLegacyFrame(root, spec)
	if not root or not spec or not spec.healthBar or not spec.powerBar then
		return
	end
	if InCombatLockdown() then
		Feature._pendingApply = true
		return
	end

	local state = legacyStates[root] or CreateLegacyState(root, spec)
	state.width = spec.width
	state.sourceHealthBar = spec.healthBar
	state.unit = spec.unit
	if spec.nameOnly then LayoutSecondaryNameFrame(root, state, spec) end
	if spec.raidMarker then
		-- Keep native marker state/updates intact, but do not render the icon
		-- on our Target/Focus/Boss skins. Shared cleanup restores its parent.
		HideRaidMarker(spec.raidMarker)
	end
	LayoutLegacyHolder(state.holder, spec)
	if spec.readyCheck then LayoutPlayerReadyCheck(state, spec.readyCheck) end
	if spec.nameOnly then
		state.powerBar:Hide()
		state.healthBar:ClearAllPoints()
		state.healthBar:SetAllPoints(state.holder)
		state.healthBar:SetMinMaxValues(0, 1)
		state.healthBar:SetValue(1)
		state.healthBar:SetAlpha(1)
	end
	if state.absorbMirror then
		state.absorbMirror.bar:SetWidth(spec.width)
	end
	if state.healAbsorbMirror then state.healAbsorbMirror.bar:SetWidth(spec.width) end
	if state.absorbMirror or state.healAbsorbMirror then SyncAbsorbMirror(state) end
	for _, definition in ipairs(spec.texts or {}) do
		CreateTextMirror(state, definition[1], definition[2])
	end
	for _, definition in ipairs(spec.indicators or {}) do
		CreateIndicatorMirror(state, definition)
	end
	state.holder:Show()
	state.borderFrame:Show()
	state.textFrame:Show()
	if not spec.nameOnly then
		SyncStatusBar(spec.healthBar, state.healthBar)
		SyncStatusBar(spec.powerBar, state.powerBar)
	end
	ApplyHealthColor(spec.healthBar, state.healthBar, spec.unit)
	if not spec.nameOnly then ApplyPowerColor(spec.powerBar, state.powerBar) end
	for _, mirror in ipairs(state.mirrors) do
		if root == _G.PetFrame then
			AnchorMirror(mirror.target, mirror.role, state.healthBar, state.powerBar, state.holder)
		end
		SyncText(mirror)
		if not mirror.powerSource or mirror.powerSource == state.sourcePowerBar
			or mirror.powerSource == state.elementalManaSource then
			HideNativeRegion(mirror.source)
		else
			local hidden = hiddenRegions[mirror.source]
			if hidden and hidden.active then
				hidden.active, hidden.settingAlpha = false, true
				mirror.source:SetAlpha(hidden.alpha)
				hidden.settingAlpha = false
			end
		end
	end
	LayoutPlayerHealthText(state)
	for _, mirror in ipairs(state.indicators) do
		SyncIndicator(mirror)
		HideNativeRegion(mirror.source)
	end

	local regions = { spec.healthBar, spec.powerBar }
	for _, region in ipairs(spec.art or {}) do
		regions[#regions + 1] = region
	end
	for _, region in ipairs(spec.extraRegions or {}) do
		regions[#regions + 1] = region
	end
	for _, region in ipairs(spec.reparentRegions or {}) do
		ReparentNativeRegion(region)
	end
	CollectBarRegions(spec.healthBar, regions)
	CollectBarRegions(spec.powerBar, regions)
	for _, region in ipairs(regions) do
		HideNativeRegion(region)
	end
	LayoutLegacyBorder(state)
	if spec.nameOnly then state.edges[5]:Hide() end
	if root == _G.PetFrame then
		if not state.petPowerLayoutHooked then
			state.petPowerLayoutHooked = true
			hooksecurefunc(spec.powerBar, "SetMinMaxValues", function(_, _, maximum)
				UpdatePetPowerLayout(state, maximum)
			end)
		end
		local _, maximum = spec.powerBar:GetMinMaxValues()
		UpdatePetPowerLayout(state, maximum)
	end
	if root == _G.PlayerFrame then UpdateElementalPlayerPower(state) end
end

local function GetTargetSpec(frame)
	local content = frame and frame.TargetFrameContent
	local main = content and content.TargetFrameContentMain
	local contextual = content and content.TargetFrameContentContextual
	local container = frame and frame.TargetFrameContainer
	local healthContainer = main and main.HealthBarsContainer
	local healthBar = healthContainer and healthContainer.HealthBar
	local powerBar = main and main.ManaBar
	if not healthBar or not powerBar then
		return nil
	end
	return {
		healthBar = healthBar,
		powerBar = powerBar,
		unit = frame.unit,
		width = 186,
		height = 44,
		powerHeight = 13,
		raidMarker = contextual and contextual.RaidTargetIcon,
		art = {
			container and container.Portrait,
			container and container.FrameTexture,
			container and container.Flash,
			container and container.BossPortraitFrameTexture,
			main and main.ReputationColor,
			contextual and contextual.HighLevelTexture,
			contextual and contextual.BossIcon,
			contextual and contextual.QuestIcon,
			contextual and contextual.PetBattleIcon,
			contextual and contextual.PvpIcon,
			contextual and contextual.PrestigePortrait,
			contextual and contextual.PrestigeBadge,
		},
		extraRegions = {
			healthContainer.TempMaxHealthLoss,
			healthContainer.TempMaxHealthLoss and healthContainer.TempMaxHealthLoss:GetStatusBarTexture(),
		},
		reparentRegions = {
			main.ReputationColor,
			container.BossPortraitFrameTexture,
			contextual and contextual.NumericalThreat,
		},
		texts = {
			{ main.Name, "name" },
			{ main.LevelText, "level" },
			{ healthContainer.HealthBarText, "healthCenter" },
			{ healthContainer.LeftText, "healthLeft" },
			{ healthContainer.RightText, "healthRight" },
			{ healthContainer.DeadText, "healthCenter" },
			{ healthContainer.UnconsciousText, "healthCenter" },
			{ powerBar.ManaBarText, "powerCenter" },
			{ powerBar.LeftText, "powerLeft" },
			{ powerBar.RightText, "powerRight" },
		},
		indicators = {
			{
				source = contextual and contextual.LeaderIcon,
				atlas = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
				point = "BOTTOMLEFT",
				relativePoint = "TOPLEFT",
				x = 5,
				y = 2,
			},
		},
	}
end

local function GetPlayerSpec()
	local frame = _G.PlayerFrame
	local content = frame and frame.PlayerFrameContent
	local main = content and content.PlayerFrameContentMain
	local contextual = content and content.PlayerFrameContentContextual
	local container = frame and frame.PlayerFrameContainer
	local healthContainer = main and main.HealthBarsContainer
	local healthBar = healthContainer and healthContainer.HealthBar
	local powerBar = main and main.ManaBarArea and main.ManaBarArea.ManaBar
	if not healthBar or not powerBar then
		return nil
	end
	return {
		unit = "player",
		readyCheck = contextual and contextual.ReadyCheck,
		healthBar = healthBar,
		powerBar = powerBar,
		width = 186,
		height = 44,
		powerHeight = 13,
		art = {
			container.PlayerPortrait,
			container.FrameTexture,
			container.VehicleFrameTexture,
			container.AlternatePowerFrameTexture,
			contextual and contextual.PlayerPortraitCornerIcon,
			contextual and contextual.PVPIcon,
			contextual and contextual.PrestigePortrait,
			contextual and contextual.PrestigeBadge,
			contextual and contextual.PlayerRestLoop,
			contextual and contextual.PlayerPlayTime,
			main.HitIndicator,
			main.HitIndicator and main.HitIndicator.HitText,
		},
		reparentRegions = {
			-- Blizzard animates these via SetAlpha every render frame. Keep
			-- that native method untouched instead of hooking its hot path.
			main.StatusTexture,
			container.FrameFlash,
			contextual and contextual.RoleIcon,
			main.HitIndicator,
		},
		extraRegions = {
			healthContainer.PlayerFrameHealthBarAnimatedLoss,
			healthContainer.PlayerFrameHealthBarAnimatedLoss
				and healthContainer.PlayerFrameHealthBarAnimatedLoss:GetStatusBarTexture(),
			healthContainer.PlayerFrameTempMaxHealthLoss,
			healthContainer.PlayerFrameTempMaxHealthLoss
				and healthContainer.PlayerFrameTempMaxHealthLoss:GetStatusBarTexture(),
			healthContainer.TempMaxHealthLossDivider,
			healthContainer.TempMaxHealthLossDivider and healthContainer.TempMaxHealthLossDivider.TempHPLossDivider,
			healthContainer.TempMaxHealthLossDivider
				and healthContainer.TempMaxHealthLossDivider.TempHPLossDividerShadow,
		},
		texts = {
			{ _G.PlayerName, "name" },
			{ _G.PlayerLevelText, "level" },
			{ healthContainer.HealthBarText, "healthCenter" },
			{ healthContainer.LeftText, "healthLeft" },
			{ healthContainer.RightText, "healthRight" },
			{ powerBar.ManaBarText, "powerCenter" },
			{ powerBar.LeftText, "powerLeft" },
			{ powerBar.RightText, "powerRight" },
		},
		indicators = {
			{
				source = contextual and contextual.LeaderIcon,
				atlas = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
				point = "BOTTOMLEFT",
				relativePoint = "TOPLEFT",
				x = 5,
				y = 2,
			},
			{
				source = contextual and contextual.AttackIcon,
				kind = "combat",
				atlas = "UI-HUD-UnitFrame-Player-CombatIcon",
				point = "TOPLEFT",
				relativePoint = "BOTTOMLEFT",
				x = 5,
				y = -2,
			},
		},
	}
end

local elementalPRDHooks = setmetatable({}, { __mode = "k" })

local function RestoreElementalManaRegions(state)
	for _, region in ipairs(state.elementalManaRegions or {}) do
		local saved = hiddenRegions[region]
		if saved then
			saved.active, saved.settingAlpha = false, true
			region:SetAlpha(saved.alpha)
			saved.settingAlpha = false
		end
	end
	state.elementalManaRegions, state.elementalManaSource = nil, nil
end

local function IsElementalPlayer()
	if UnitClassBase("player") ~= "SHAMAN" then return false end
	local spec = GetSpecialization()
	return spec and GetSpecializationInfo(spec) == 262
end

local function IsBalancePlayer()
	if UnitClassBase("player") ~= "DRUID" then return false end
	local spec = GetSpecialization()
	return spec and GetSpecializationInfo(spec) == 102
end

local function InstallElementalPRDHooks()
	local prd = _G.PersonalResourceDisplayFrame
	if not Feature._enabled or not (IsElementalPlayer() or IsBalancePlayer())
		or not prd or elementalPRDHooks[prd] then return end
	elementalPRDHooks[prd] = true
	for _, method in ipairs({ "UpdateShownState", "SetHidePower", "UpdatePowerBar" }) do
		if type(prd[method]) == "function" then hooksecurefunc(prd, method, QueueElementalPlayerPower) end
	end
end

UpdateElementalPlayerPower = function(state)
	if not Feature._enabled or not state or state.root ~= _G.PlayerFrame then return end
	local hideEnergy = NS.IsPRDPrimaryVisible and NS.IsPRDPrimaryVisible()
		or (NS.IsPRDEnergyVisible and NS.IsPRDEnergyVisible()) or false
	-- Keep a genuinely different secondary Mana source in this row. Only
	-- duplicate primary power is suppressed, including Mana on other specs.
	local prd = _G.PersonalResourceDisplayFrame
	local alternate = _G.PlayerFrame.activeAlternatePowerBar
	local routedType = IsElementalPlayer() and Enum.PowerType.Maelstrom or IsBalancePlayer() and Enum.PowerType.LunarPower
	if alternate and not (alternate.IsForbidden and alternate:IsForbidden())
		and Scrub(alternate.powerName) == "MANA" and prd and Scrub(prd.powerType) == routedType then hideEnergy = false end
	if hideEnergy or state.energyRowHidden or state.healthFullHeight then
		state.energyRowHidden = hideEnergy
		hiddenPowerTargets[state.powerBar] = hideEnergy or nil
		state.powerBar:SetAlphaFromBoolean(state.sourcePowerBar:IsShown(), hideEnergy and 0 or 1, 0)
		state.edges[5]:SetAlpha(hideEnergy and 0 or 1)
		for _, mirror in ipairs(state.mirrors) do if mirror.powerTarget then ApplyTextVisibility(mirror) end end
		if state.healthFullHeight ~= hideEnergy then
			if InCombatLockdown() and state.healthBar.IsProtected and state.healthBar:IsProtected() then
				Feature._pendingApply = true
			else
				-- Expand only our health fill; never collapse/reparent the power
				-- bar or mutate native PlayerFrame health/power geometry.
				state.healthBar:ClearAllPoints()
				state.healthBar:SetPoint("TOPLEFT", state.holder, "TOPLEFT", 0, 0)
				if hideEnergy then state.healthBar:SetPoint("BOTTOMRIGHT", state.holder, "BOTTOMRIGHT", 0, 0)
				else state.healthBar:SetPoint("BOTTOMRIGHT", state.powerBar, "TOPRIGHT", 0, 0) end
				state.healthFullHeight = hideEnergy
			end
		end
		LayoutPlayerHealthText(state)
	end
	local primary = state.sourcePowerBar
	local elemental = IsElementalPlayer()
	local balance = IsBalancePlayer()
	local source = (elemental or balance) and _G.PlayerFrame.activeAlternatePowerBar
	if source and ((source.IsForbidden and source:IsForbidden()) or Scrub(source.powerName) ~= "MANA") then source = nil end
	if source then
		state.elementalManaBindings = state.elementalManaBindings or setmetatable({}, { __mode = "k" })
		if not state.elementalManaBindings[source] then
			if InCombatLockdown() then
				RestoreElementalManaRegions(state)
				selectedPowerSources[state.powerBar] = primary
				SyncStatusBar(primary, state.powerBar)
				ApplyPowerColor(primary, state.powerBar)
				for _, mirror in ipairs(state.mirrors) do
					if mirror.powerSource then SyncText(mirror) end
				end
				Feature._pendingApply = true
				return
			end
			selectedPowerSources[state.powerBar] = primary
			InstallStatusBarHooks(source, state.powerBar, "power", state.unit)
			CreateTextMirror(state, source.TextString, "powerCenter", source)
			CreateTextMirror(state, source.LeftText, "powerLeft", source)
			CreateTextMirror(state, source.RightText, "powerRight", source)
			state.elementalManaBindings[source] = true
		end
		if state.elementalManaSource ~= source then
			RestoreElementalManaRegions(state)
			local regions = { source }
			CollectBarRegions(source, regions)
			for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
				if source[key] then regions[#regions + 1] = source[key] end
			end
			state.elementalManaSource, state.elementalManaRegions = source, regions
		end
		for _, region in ipairs(state.elementalManaRegions) do HideNativeRegion(region) end
		InstallElementalPRDHooks()
	else
		RestoreElementalManaRegions(state)
	end
	-- No other class, spec, frame, or PRD preference is modified by this route.
	if not state.elementalManaBindings then return end
	local prd = _G.PersonalResourceDisplayFrame
	local routedPowerType = elemental and Enum.PowerType.Maelstrom
		or (balance and Enum.PowerType.LunarPower)
	local primaryResourceVisible = source and routedPowerType and prd and prd.PowerBar
		and Scrub(prd.powerType) == routedPowerType
		and Scrub(prd:IsVisible()) == true and Scrub(prd.PowerBar:IsShown()) == true
	local selected = primaryResourceVisible and source or primary
	selectedPowerSources[state.powerBar] = selected
	SyncStatusBar(selected, state.powerBar)
	ApplyPowerColor(selected, state.powerBar)
	for _, mirror in ipairs(state.mirrors) do
		if mirror.powerSource then SyncText(mirror) end
	end
end

function NS.RefreshPlayerEnergyLayout()
	if Feature._enabled then UpdateElementalPlayerPower(legacyStates[_G.PlayerFrame]) end
end

QueueElementalPlayerPower = function()
	if not Feature._enabled or not (IsElementalPlayer() or IsBalancePlayer())
		or Feature._elementalPowerQueued then return end
	Feature._elementalPowerQueued = true
	C_Timer.After(0, function()
		Feature._elementalPowerQueued = false
		if Feature._enabled then UpdateElementalPlayerPower(legacyStates[_G.PlayerFrame]) end
	end)
end

local function GetSmallSpec(frame, isPet)
	if not frame then
		return nil
	end
	local healthBar = isPet and _G.PetFrameHealthBar or frame.HealthBar
	local powerBar = isPet and _G.PetFrameManaBar or frame.ManaBar
	if not healthBar or not powerBar then
		return nil
	end
	return {
		healthBar = healthBar,
		powerBar = powerBar,
		unit = frame.unit,
		width = isPet and 106 or 86,
		height = isPet and 42 or 20,
		nameOnly = not isPet,
		powerHeight = isPet and 10 or 8,
		art = isPet and {
			frame.Portrait,
			_G.PetFrameTexture,
			_G.PetFrameFlash,
			_G.PetAttackModeTexture,
			_G.PetHitIndicator,
		} or {
			frame.Portrait,
			frame.FrameTexture,
		},
		texts = isPet and {
			{ _G.PetName, "name" },
			{ _G.PetFrameHealthBarText, "healthCenter" },
			{ _G.PetFrameHealthBarTextLeft, "healthLeft" },
			{ _G.PetFrameHealthBarTextRight, "healthRight" },
			{ _G.PetFrameManaBarText, "powerCenter" },
			{ _G.PetFrameManaBarTextLeft, "powerLeft" },
			{ _G.PetFrameManaBarTextRight, "powerRight" },
		} or {
			{ frame.Name, "name" },
		},
		reparentRegions = isPet and { frame.Portrait, _G.PetHitIndicator, _G.PetFrameFlash, _G.PetAttackModeTexture } or { frame.Portrait },
	}
end

local function GetPartySpec(frame)
	local healthContainer = frame and frame.HealthBarContainer
	local healthBar = healthContainer and healthContainer.HealthBar
	local powerBar = frame and frame.ManaBar
	if not healthBar or not powerBar then
		return nil
	end
	return {
		healthBar = healthBar,
		powerBar = powerBar,
		width = 114,
		height = 42,
		powerHeight = 10,
		art = { frame.Portrait, frame.Texture, frame.VehicleTexture, frame.Flash },
		extraRegions = {
			healthContainer.TempMaxHealthLoss,
			healthContainer.TempMaxHealthLoss and healthContainer.TempMaxHealthLoss:GetStatusBarTexture(),
		},
		texts = {
			{ frame.Name, "name" },
			{ healthContainer.CenterText, "healthCenter" },
			{ healthContainer.LeftText, "healthLeft" },
			{ healthContainer.RightText, "healthRight" },
			{ powerBar.CenterText, "powerCenter" },
			{ powerBar.LeftText, "powerLeft" },
			{ powerBar.RightText, "powerRight" },
		},
		indicators = {
			{
				source = frame.PartyMemberOverlay and frame.PartyMemberOverlay.LeaderIcon,
				atlas = "UI-HUD-UnitFrame-Player-Group-LeaderIcon",
				point = "BOTTOMLEFT",
				relativePoint = "TOPLEFT",
				x = 5,
				y = 2,
			},
		},
	}
end

local function SyncCastBarText(state)
	if not Feature._enabled or not state.active then
		return
	end
	local source = state.sourceText
	local target = state.text
	if not source or not target then
		return
	end
	target:SetText(source:GetText())
	target:SetTextColor(1, 1, 1, 1)
	target:SetAlphaFromBoolean(source:IsShown())
end

local function LayoutCastBarBorder(bar, state)
	local pixel = GetPixelSize(bar)
	local parent = bar:GetParent()
	local isTargetFocus = parent == _G.TargetFrame or parent == _G.FocusFrame
	local size = (isTargetFocus and TARGET_FOCUS_BORDER_PIXELS or CAST_BORDER_PIXELS) * pixel
	local inset = isTargetFocus and 0 or pixel
	local top, bottom, left, right = unpack(state.edges)
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", bar, "TOPLEFT", -inset, inset)
	top:SetPoint("TOPRIGHT", bar, "TOPRIGHT", inset, inset)
	top:SetHeight(size)
	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -inset, -inset)
	bottom:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", inset, -inset)
	bottom:SetHeight(size)
	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", bar, "TOPLEFT", -inset, inset)
	left:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -inset, -inset)
	left:SetWidth(size)
	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", bar, "TOPRIGHT", inset, inset)
	right:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", inset, -inset)
	right:SetWidth(size)
end

-- Class interrupt identities, independent of any nameplate addon. Only learned
-- player/pet spells participate; classes/builds without an interrupt stay native.
local INTERRUPT_SPELLS = {
	ROGUE = { 1766 }, MONK = { 116705 }, WARRIOR = { 6552 }, PALADIN = { 96231 },
	SHAMAN = { 57994 }, MAGE = { 2139 }, PRIEST = { 15487 }, DEATHKNIGHT = { 47528 },
	DEMONHUNTER = { 183752 }, EVOKER = { 351338 }, DRUID = { 106839, 78675 },
	HUNTER = { 147362, 187707 }, WARLOCK = { 19647, 119910, 132409, 89766, 119914 },
}
local interruptDriver = CreateFrame("Frame")
local interruptKnown, interruptFlags, interruptDurations = nil, nil, nil
local interruptQueued, interruptEpoch = false, 0
local UpdateInterruptTick
local function GetInterruptDurations()
	if not C_Spell or not C_Spell.GetSpellCooldownDuration then return end
	if not interruptKnown then
		interruptKnown = {}
		local class = UnitClassBase and Scrub(UnitClassBase("player"))
		for _, spellID in ipairs(INTERRUPT_SPELLS[class] or {}) do
			local known
			if C_SpellBook and C_SpellBook.IsSpellKnown then
				known = Scrub(C_SpellBook.IsSpellKnown(spellID))
				if known ~= true and Enum and Enum.SpellBookSpellBank then
					known = Scrub(C_SpellBook.IsSpellKnown(spellID, Enum.SpellBookSpellBank.Pet))
				end
			elseif IsPlayerSpell then known = Scrub(IsPlayerSpell(spellID)) end
			if known == true then interruptKnown[#interruptKnown + 1] = spellID end
		end
	end
	if #interruptKnown == 0 then return end
	if not interruptDurations then
		interruptDurations = {}
		for _, spellID in ipairs(interruptKnown) do
			local duration = C_Spell.GetSpellCooldownDuration(spellID, true) -- Ignore GCD.
			if not duration then interruptFlags, interruptDurations = nil, nil; return end
			interruptDurations[#interruptDurations + 1] = duration
		end
	end
	return interruptDurations
end
local function RefreshInterruptFlags()
	local durations = GetInterruptDurations(); if not durations then return end
	interruptFlags = interruptFlags or {}
	local previous, count = #interruptFlags, 0
	for _, duration in ipairs(durations) do
		count = count + 1; interruptFlags[count] = duration:IsZero()
		-- A cached nonzero window can expire without becoming a zero window.
		-- Query its live native predicate, never compare its remaining seconds.
		if duration.HasExpired then count = count + 1; interruptFlags[count] = duration:HasExpired() end
	end
	for index = count + 1, previous do interruptFlags[index] = nil end
	return interruptFlags
end
local function InterruptCastColor(base)
	if not C_CurveUtil or not C_CurveUtil.EvaluateColorFromBoolean then return base end
	local flags = RefreshInterruptFlags(); if not flags then return base end
	local color = CAST_COLOR_OBJECTS.interrupted
	for _, ready in ipairs(flags) do
		-- Fold "any interrupt ready" inside the permitted native Boolean
		-- API. Never branch on secret predicates or compare cooldown times.
		color = C_CurveUtil.EvaluateColorFromBoolean(ready, base, color)
	end
	return color
end

local function ApplyCastBarTint(bar, state)
	if state.isCompact and IsEditModeActive() then
		return
	end
	local colorKey = state.castKind
	if not colorKey then
		-- Blizzard has already installed the correct fill. Its asset can be
		-- secret, so an unknown cast must leave it untouched, not round-trip it.
		return
	end
	local color = CAST_COLORS[colorKey] or CAST_COLORS.cast
	bar:SetStatusBarColor(unpack(color))
	local texture = bar:GetStatusBarTexture()
	if texture and texture.SetVertexColorFromBoolean then
		local flag = state.nonInterruptible
		local interruptibleColor = CAST_COLOR_OBJECTS[colorKey] or CAST_COLOR_OBJECTS.cast
		if state.castKind == "interrupted" then
			flag = false
		else
			local unit = Scrub(bar.unit)
			if type(unit) == "string" and UnitCanAttack and Scrub(UnitCanAttack("player", unit)) == true then
				interruptibleColor = InterruptCastColor(interruptibleColor)
			end
		end
		texture:SetVertexColorFromBoolean(
			flag,
			CAST_COLOR_OBJECTS.nonInterruptible,
			interruptibleColor
		)
	end
end

local function ApplyCastBarFill(bar, state)
	if not state.castKind or (state.isCompact and IsEditModeActive()) then return end
	bar:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture(CAST_FILL_TEXTURE) or CAST_FILL_TEXTURE)
	ApplyCastBarTint(bar, state)
end

local function StopInterruptTracking()
	interruptDriver:UnregisterAllEvents()
	interruptEpoch = interruptEpoch + 1; interruptQueued = false
	interruptKnown, interruptFlags, interruptDurations = nil, nil, nil
end
local function QueueInterruptColors(knowledgeChanged)
	interruptFlags, interruptDurations = nil, nil
	if knowledgeChanged then interruptKnown = nil end
	if interruptQueued or not Feature._enabled then return end
	interruptQueued = true
	local epoch = interruptEpoch
	C_Timer.After(0, function()
		if epoch ~= interruptEpoch then return end
		interruptQueued = false
		if not Feature._enabled then return end
		for bar, state in pairs(castBarStates) do
			if state.active and bar:IsShown() then
				ApplyCastBarTint(bar, state)
				if UpdateInterruptTick then UpdateInterruptTick(bar, state) end
			end
		end
	end)
end
local function StartInterruptTracking()
	for _, event in ipairs({ "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_ENTERING_WORLD" }) do
		interruptDriver:RegisterEvent(event)
	end
	interruptDriver:RegisterUnitEvent("UNIT_PET", "player")
end
interruptDriver:SetScript("OnEvent", function(_, event, unit)
	if not Feature._enabled then return end
	if (event == "UNIT_PET" or event == "PLAYER_SPECIALIZATION_CHANGED") and Scrub(unit) ~= "player" then return end
	QueueInterruptColors(event ~= "SPELL_UPDATE_COOLDOWN" and event ~= "SPELL_UPDATE_CHARGES")
end)

local function CastInterruptibilityFlag(value)
	-- Preserve secret booleans for the renderer; normalize only public nils.
	if issecretvalue and issecretvalue(value) then
		return value
	end
	return value == true
end

local function CaptureCastBarFill(bar, state)
	local texture = bar:GetStatusBarTexture()
	state.nativeFillAtlas = texture and Scrub(texture:GetAtlas())
	state.nativeFillTexture = texture and Scrub(texture:GetTexture())
	state.nativeFillColor = { bar:GetStatusBarColor() }
end

local function SyncCastBarIcon(state)
	if not Feature._enabled or not state.active or not state.icon then
		return
	end
	state.icon:SetTexture(state.sourceIcon:GetTexture())
	state.icon:SetAlphaFromBoolean(state.sourceIcon:IsShown())
end

local function PublicAnchor(point, relativeTo, relativePoint, x, y)
	if type(Scrub(point)) == "string" and type(Scrub(relativePoint)) == "string"
		and not (issecretvalue and issecretvalue(relativeTo))
		and type(Scrub(x)) == "number" and type(Scrub(y)) == "number" then
		return { point, relativeTo, relativePoint, x, y }
	end
end

local function AlignTargetCastBar(bar, state, nativeAnchor)
	local parent = bar:GetParent()
	if parent ~= _G.TargetFrame and parent ~= _G.FocusFrame then return end
	local unitState = legacyStates[parent]
	if not unitState or not state.active then return end
	if type(state.nativeWidth) ~= "number" or state.nativeWidth <= 0 then return end
	if InCombatLockdown() and bar.IsProtected and Scrub(bar:IsProtected()) ~= false then
		Feature._pendingApply = true
		return
	end
	if bar.IsAnchoringRestricted and Scrub(bar:IsAnchoringRestricted()) ~= false then return end
	local holder = unitState.holder
	local barScale, holderScale = Scrub(bar:GetEffectiveScale()), Scrub(parent:GetEffectiveScale())
	local holderWidth = unitState.width
	if type(barScale) ~= "number" or type(holderScale) ~= "number" or type(holderWidth) ~= "number"
		or barScale <= 0 or holderScale <= 0 or holderWidth <= 0 then return end
	local iconSpace = state.icon and (TARGET_FOCUS_ICON_SIZE + 4) or 0
	local width = holderWidth * holderScale / barScale - iconSpace
	if width <= 0 then return end
	if type(nativeAnchor) == "table" then
		state.nativeAnchor = nativeAnchor
	elseif not state.nativeAnchor then
		state.nativeAnchor = PublicAnchor(bar:GetPoint(1))
	end
	-- The side nameplates free this row. Anchor directly to our known holder,
	-- independent of private aura-row geometry and native ToT spacing.
	local iconOverhang = state.icon and math.max(0, (TARGET_FOCUS_ICON_SIZE - TARGET_FOCUS_CAST_HEIGHT) / 2) or 0
	state.settingAlignment = true
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", iconSpace, -TARGET_FOCUS_CAST_GAP * holderScale / barScale - iconOverhang)
	state.settingAlignment = false
	bar:SetWidth(width)
	state.alignedToUnitFrame = true
end

-- Absolute timestamps only enter native status bars. The native range maps the
-- interrupt deadline between the cast endpoints without Lua arithmetic or two
-- moving fills whose independent updates can produce visible cancellation jitter.
-- Native cast-frame state stays untouched; only addon-owned tick renderers
-- receive these values.
local function CreateInterruptTick(bar, state)
	if state.interruptLayer then return end
	local layer = CreateFrame("Frame", nil, bar); layer:SetAllPoints(bar); layer:EnableMouse(false); layer:Hide()
	local level = Scrub(bar:GetFrameLevel())
	if type(level) == "number" then layer:SetFrameLevel(level + 2) end
	local function Unsnap(texture)
		texture:SetSnapToPixelGrid(false); texture:SetTexelSnappingBias(0)
	end
	local mask = layer:CreateMaskTexture(); mask:SetAllPoints(layer)
	mask:SetTexture("Interface\\Buttons\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	local ticks = {}
	-- Preallocate for the largest supported class list, including pet variants;
	-- talent/pet changes during combat never allocate new renderer frames.
	for index = 1, 5 do
		local cooldown = CreateFrame("StatusBar", nil, layer)
		cooldown:SetAllPoints(layer)
		cooldown:SetStatusBarTexture(CAST_FILL_TEXTURE); cooldown:SetStatusBarColor(0, 0, 0, 0)
		Unsnap(cooldown:GetStatusBarTexture())
		local tick = cooldown:CreateTexture(nil, "OVERLAY", nil, 7)
		tick:SetColorTexture(1, 1, 1, 1); tick:SetSize(2 * GetPixelSize(bar), TARGET_FOCUS_CAST_HEIGHT)
		Unsnap(tick)
		tick:AddMaskTexture(mask); tick:Hide()
		ticks[index] = { bar = cooldown, tick = tick }
	end
	state.interruptLayer, state.interruptTicks = layer, ticks
end
UpdateInterruptTick = function(bar, state, elapsed)
	if not state.interruptLayer then return end
	local db = NS.DB or _G.BetterUIDB or {}
	local duration = state.duration
	if not Feature._enabled or not state.active or db.unitFramesInterruptTick == false or not duration
		or state.castKind == "interrupted" or not duration.GetStartTime or not duration.GetEndTime
		or not UnitCanAttack or Scrub(UnitCanAttack("player", state.durationUnit)) ~= true then
		state.interruptLayer:Hide(); return
	end
	local cooldowns = GetInterruptDurations()
	if not cooldowns then state.interruptLayer:Hide(); return end
	local channel = state.durationChannel == true
	if state.interruptDuration ~= duration or state.interruptChannel ~= channel then
		local start, ending = duration:GetStartTime(), duration:GetEndTime()
		for _, renderer in ipairs(state.interruptTicks) do
			renderer.bar:SetMinMaxValues(start, ending); renderer.bar:SetReverseFill(channel)
			renderer.tick:ClearAllPoints()
			renderer.tick:SetPoint(channel and "RIGHT" or "LEFT", renderer.bar:GetStatusBarTexture(), channel and "LEFT" or "RIGHT", 0, 0)
		end
		state.interruptDuration, state.interruptChannel = duration, channel
	end
	local immediate = Enum.StatusBarInterpolation.Immediate
	local alpha = C_CurveUtil.EvaluateColorValueFromBoolean(state.nonInterruptible, 0, 1)
	for _, ready in ipairs(RefreshInterruptFlags()) do alpha = C_CurveUtil.EvaluateColorValueFromBoolean(ready, 0, alpha) end
	state.interruptLayer:SetAlpha(alpha); state.interruptLayer:Show()
	state.interruptTintElapsed = (state.interruptTintElapsed or 0) + (elapsed or 0)
	if not elapsed or state.interruptTintElapsed >= .1 then
		state.interruptTintElapsed = 0; ApplyCastBarTint(bar, state)
	end
	for index, renderer in ipairs(state.interruptTicks) do
		local cooldown = cooldowns[index]
		if cooldown and cooldown.GetEndTime then renderer.bar:SetValue(cooldown:GetEndTime(), immediate); renderer.tick:Show()
		else renderer.tick:Hide() end
	end
end
local function ClearAttachedCastDuration(state)
	state.duration = nil
	state.durationChannel, state.interruptDuration = nil, nil
	if state.interruptLayer then state.interruptLayer:Hide() end
	if state.timer then state.timer:SetText("") end
end
local function UpdateAttachedCastDuration(state)
	if not state.active or not Feature._enabled or not state.timer or not state.duration then return end
	-- Both methods are native secret-value sinks. Never format, compare or
	-- subtract the opaque remaining time in addon Lua.
	state.timer:SetFormattedText("%.1f", state.duration:GetRemainingDuration())
end
local function RefreshAttachedCastDuration(state)
	if not state.timer then return end
	ClearAttachedCastDuration(state)
	if not state.active or not Feature._enabled then return end
	local duration
	if state.castEvent == "UNIT_SPELLCAST_EMPOWER_START" and UnitEmpoweredChannelDuration then
		duration = UnitEmpoweredChannelDuration(state.durationUnit)
		if issecretvalue and issecretvalue(duration) then return end
	end
	if not duration then duration = UnitCastingDuration and UnitCastingDuration(state.durationUnit) end
	if issecretvalue and issecretvalue(duration) then return end
	if not duration then
		duration = UnitChannelDuration and UnitChannelDuration(state.durationUnit)
		state.durationChannel = true
	end
	if issecretvalue and issecretvalue(duration) then return end
	if not duration or not duration.GetRemainingDuration then return end
	state.duration = duration; UpdateAttachedCastDuration(state)
end

local function StyleUnitFrameCastBar(bar, isCompact)
	if not bar then
		return
	end
	if InCombatLockdown() then
		Feature._pendingApply = true
		return
	end
	local state = castBarStates[bar]
	if not state then
		local nativeFill = bar:GetStatusBarTexture()
		local background = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
		background:SetAllPoints(bar)
		background:SetColorTexture(unpack(BACKGROUND_COLOR))
		local edges = {}
		for index = 1, 4 do
			local edge = bar:CreateTexture(nil, "OVERLAY", nil, 7)
			edge:SetColorTexture(0, 0, 0, 1)
			edges[index] = edge
		end
		local text = bar:CreateFontString(nil, "OVERLAY")
		text:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, 0)
		text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 0)
		text:SetJustifyH("CENTER")
		text:SetJustifyV("MIDDLE")
		SetBetterUIFont(text, bar.Text)
		state = {
			background = background,
			isCompact = isCompact,
			edges = edges,
			text = text,
			sourceText = bar.Text,
			nativeFillAtlas = nativeFill and Scrub(nativeFill:GetAtlas()),
			nativeFillTexture = nativeFill and Scrub(nativeFill:GetTexture()),
			nativeFillColor = { bar:GetStatusBarColor() },
			castKind = nil,
			nonInterruptible = false,
			nativeHeight = Scrub(bar:GetHeight()),
			nativeWidth = Scrub(bar:GetWidth()),
			nativeScale = Scrub(bar:GetScale()),
		}
		castBarStates[bar] = state
		local castParent = bar:GetParent()
		if castParent == _G.TargetFrame or castParent == _G.FocusFrame then
			state.durationUnit = castParent == _G.TargetFrame and "target" or "focus"
			local layer = CreateFrame("Frame", nil, bar)
			layer:SetAllPoints(bar); layer:EnableMouse(false)
			local level = Scrub(bar:GetFrameLevel())
			if type(level) == "number" then layer:SetFrameLevel(level + 1) end
			local timer = layer:CreateFontString(nil, "OVERLAY")
			timer:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -4, 0)
			timer:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 0)
			timer:SetWidth(44); timer:SetJustifyH("RIGHT"); timer:SetJustifyV("MIDDLE")
			SetBetterUIFont(timer, bar.Text)
			state.timerLayer, state.timer = layer, timer
			if C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean then CreateInterruptTick(bar, state) end
			state.text:ClearAllPoints()
			state.text:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, 0)
			state.text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -52, 0)
			layer:SetScript("OnUpdate", function(_, elapsed)
				UpdateAttachedCastDuration(state)
				if UpdateInterruptTick then UpdateInterruptTick(bar, state, elapsed) end
			end)
			layer:SetScript("OnShow", function() RefreshAttachedCastDuration(state) end)
			layer:SetScript("OnHide", function() ClearAttachedCastDuration(state) end)
			for _, method in ipairs({ "HandleCastStop", "HandleCastDelayed", "HandleChannelUpdateDelayed", "SetUnit" }) do
				if bar[method] then hooksecurefunc(bar, method, function()
					if Feature._enabled and state.active then RefreshAttachedCastDuration(state) end
				end) end
			end
			if bar.FinishSpell then hooksecurefunc(bar, "FinishSpell", function()
				if Feature._enabled and state.active then ClearAttachedCastDuration(state) end
			end) end
			-- UNITFRAME dimensions are explicit in Blizzard's SetLook. Restricted
			-- rectangle reads must not prevent initial styling/restoration.
			state.nativeWidth = state.nativeWidth or NATIVE_UNIT_CAST_WIDTH
			state.nativeHeight = state.nativeHeight or NATIVE_UNIT_CAST_HEIGHT
			hooksecurefunc(bar, "SetPoint", function(self, ...)
				if Feature._enabled and state.active and not state.settingAlignment then
					AlignTargetCastBar(self, state, PublicAnchor(...))
				end
			end)
		end
		hooksecurefunc(bar, "SetHeight", function(_, height)
			if state.active and not state.settingSize then
				state.nativeHeight = Scrub(height) or state.nativeHeight
			end
		end)
		hooksecurefunc(bar, "SetScale", function(_, scale)
			if state.active and not state.settingSize then
				state.nativeScale = Scrub(scale) or state.nativeScale
			end
		end)
		if bar.Icon then
			state.sourceIcon = bar.Icon
			state.icon = bar:CreateTexture(nil, "ARTWORK")
			state.icon:SetPoint("RIGHT", bar, "LEFT", -4, 0)
			hooksecurefunc(bar.Icon, "SetTexture", function()
				SyncCastBarIcon(state)
			end)
			for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
				hooksecurefunc(bar.Icon, method, function()
					SyncCastBarIcon(state)
				end)
			end
		end
		hooksecurefunc(bar, "UpdateBarFillTexture", function(self)
			if Feature._enabled then
				CaptureCastBarFill(self, state)
				if state.active then
					ApplyCastBarFill(self, state)
				end
			end
		end)
		hooksecurefunc(bar, "HandleCastStart", function(self, event)
			if not Feature._enabled or (issecretvalue and issecretvalue(event)) then
				return
			end
			state.castKind = event == "UNIT_SPELLCAST_CHANNEL_START" and "channel" or "cast"
			state.castEvent = event
			local notInterruptible
			if event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_EMPOWER_START" then
				notInterruptible = select(7, UnitChannelInfo(self.unit))
			else
				notInterruptible = select(8, UnitCastingInfo(self.unit))
			end
			state.nonInterruptible = CastInterruptibilityFlag(notInterruptible)
			if Feature._enabled and state.active then
				ApplyCastBarFill(self, state)
				RefreshAttachedCastDuration(state)
			end
		end)
		-- This method only runs after Blizzard accepts the interruption.
		hooksecurefunc(bar, "PlayInterruptAnims", function(self)
			if Feature._enabled and state.active then ClearAttachedCastDuration(state) end
			state.castKind = "interrupted"
			state.nonInterruptible = false
			if Feature._enabled and state.active then
				ApplyCastBarFill(self, state)
			end
		end)
		hooksecurefunc(bar, "UpdateInterruptibleState", function(self, notInterruptible)
			if not Feature._enabled then
				return
			end
			state.nonInterruptible = CastInterruptibilityFlag(notInterruptible)
			if Feature._enabled and state.active then
				ApplyCastBarFill(self, state)
			end
		end)
		if bar.Text then
			hooksecurefunc(bar.Text, "SetText", function()
				if Feature._enabled then
					SyncCastBarText(state)
				end
			end)
			hooksecurefunc(bar.Text, "SetTextColor", function()
				if Feature._enabled then
					SyncCastBarText(state)
				end
			end)
			hooksecurefunc(bar.Text, "Show", function()
				SyncCastBarText(state)
			end)
			hooksecurefunc(bar.Text, "Hide", function()
				SyncCastBarText(state)
			end)
			hooksecurefunc(bar.Text, "SetShown", function()
				SyncCastBarText(state)
			end)
		end
	elseif not state.active then
		CaptureCastBarFill(bar, state)
		state.nativeHeight = Scrub(bar:GetHeight()) or state.nativeHeight
		state.nativeWidth = Scrub(bar:GetWidth()) or state.nativeWidth
		state.nativeAnchor = nil
		state.nativeScale = Scrub(bar:GetScale()) or state.nativeScale
		state.castKind = nil
		state.nonInterruptible = false
	end
	state.settingSize = true
	if state.nativeScale then
		bar:SetScale(state.nativeScale * CAST_BAR_SCALE)
	end
	local pixel = GetPixelSize(bar)
	if state.nativeHeight then
		local parent = bar:GetParent()
		local isTargetFocus = parent == _G.TargetFrame or parent == _G.FocusFrame
		local height = isTargetFocus and TARGET_FOCUS_CAST_HEIGHT or (state.nativeHeight + 2 * pixel)
		bar:SetHeight(height)
		if state.icon then
			local iconSize = isTargetFocus and TARGET_FOCUS_ICON_SIZE or height * 2
			state.icon:SetSize(iconSize, iconSize)
		end
	elseif state.icon then
		state.icon:SetSize(24, 24)
	end
	state.settingSize = false
	state.active = true
	AlignTargetCastBar(bar, state)
	ApplyCastBarFill(bar, state)
	state.background:Show()
	state.text:Show()
	if state.timerLayer then
		SetBetterUIFont(state.timer, bar.Text)
		state.timerLayer:Show(); RefreshAttachedCastDuration(state)
	end
	for _, edge in ipairs(state.edges) do
		edge:Show()
	end
	for _, region in ipairs({
		bar.Background,
		bar.Border,
		bar.BorderShield,
		bar.Flash,
		bar.Icon,
		bar.Spark,
		bar.Text,
		bar.TextBorder,
	}) do
		HideNativeRegion(region, state.isCompact)
	end
	for _, key in ipairs({
		"BaseGlow",
		"ChannelShadow",
		"CraftGlow",
		"EnergyGlow",
		"InterruptGlow",
		"Shine",
		"StandardGlow",
		"WispGlow",
	}) do
		HideNativeRegion(bar[key], state.isCompact)
	end
	HideNativeRegion(bar.CastTimeText, state.isCompact)
	SyncCastBarText(state)
	if state.icon then
		state.icon:Show()
		SyncCastBarIcon(state)
	end
	LayoutCastBarBorder(bar, state)
end

local function StyleLegacyFrames()
	StyleLegacyFrame(_G.PlayerFrame, GetPlayerSpec())
	StyleLegacyFrame(_G.TargetFrame, GetTargetSpec(_G.TargetFrame))
	StyleLegacyFrame(_G.FocusFrame, GetTargetSpec(_G.FocusFrame))
	StyleLegacyFrame(_G.PetFrame, GetSmallSpec(_G.PetFrame, true))
	if _G.TargetFrame and _G.TargetFrame.totFrame then
		StyleLegacyFrame(_G.TargetFrame.totFrame, GetSmallSpec(_G.TargetFrame.totFrame, false))
	end
	if _G.FocusFrame and _G.FocusFrame.totFrame then
		StyleLegacyFrame(_G.FocusFrame.totFrame, GetSmallSpec(_G.FocusFrame.totFrame, false))
	end
	for index = 1, 5 do
		local frame = _G["Boss" .. index .. "TargetFrame"]
		StyleLegacyFrame(frame, GetTargetSpec(frame))
		StyleUnitFrameCastBar(frame and frame.spellbar)
	end
	local pool = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
	if pool and pool.EnumerateActive then
		for frame in pool:EnumerateActive() do
			StyleLegacyFrame(frame, GetPartySpec(frame))
		end
	end
	StyleUnitFrameCastBar(_G.TargetFrame and _G.TargetFrame.spellbar)
	StyleUnitFrameCastBar(_G.FocusFrame and _G.FocusFrame.spellbar)
	StyleUnitFrameCastBar(_G.PetCastingBarFrame)
end

local function CaptureTexture(texture)
	if not texture then
		return nil
	end
	local left, right, top, bottom = texture:GetTexCoord()
	left, right, top, bottom = Scrub(left), Scrub(right), Scrub(top), Scrub(bottom)
	return {
		atlas = Scrub(texture:GetAtlas()),
		texture = Scrub(texture:GetTexture()),
		texCoords = left and right and top and bottom and { left, right, top, bottom } or nil,
	}
end

local function RestoreTexture(texture, state)
	if not texture or not state then
		return
	end
	if state.atlas then
		texture:SetAtlas(state.atlas, false, state.hWrapMode, state.vWrapMode)
	elseif state.texture then
		texture:SetTexture(state.texture)
	end
	if state.texCoords then
		texture:SetTexCoord(unpack(state.texCoords))
	end
end

local function StyleCompactAbsorbTexture(texture, color, state, nativeAtlas)
	if not texture then
		return
	end
	if not state.absorbTextures[texture] then
		local red, green, blue, alpha = texture:GetVertexColor()
		red, green, blue, alpha = Scrub(red), Scrub(green), Scrub(blue), Scrub(alpha)
		local saved = {
			atlas = nativeAtlas,
			hWrapMode = "REPEAT",
			vWrapMode = "REPEAT",
			color = red and green and blue and alpha and { red, green, blue, alpha } or { 1, 1, 1, 1 },
		}
		state.absorbTextures[texture] = saved
	end
	texture:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(CAST_FILL_TEXTURE) or CAST_FILL_TEXTURE)
	texture:SetVertexColor(unpack(color))
end

local function StyleCompactAbsorbs(frame, state)
	state.absorbTextures = state.absorbTextures or {}
	StyleCompactAbsorbTexture(frame.totalAbsorb, ABSORB_COLOR, state, "raidframe-shield-fill")
	StyleCompactAbsorbTexture(frame.myHealAbsorb, HEAL_ABSORB_COLOR, state, "raidframe-absorb-fill")
	if not state.overflowAbsorb and frame.totalAbsorb and frame.overAbsorbGlow then
		-- This is only restoration metadata, not an input to shield sizing.
		-- Native region alpha may be secret even out of combat in an instance;
		-- never let an unreadable snapshot veto creating the independent bar.
		-- CompactUnitFrame.xml gives totalAbsorb the native default alpha of 1.
		local alpha = frame.totalAbsorb.GetAlpha and Scrub(frame.totalAbsorb:GetAlpha())
		if type(alpha) ~= "number" then alpha = 1 end
		local level = Scrub(frame.healthBar:GetFrameLevel())
		if type(level) == "number" then
			local bar = CreateOverflowAbsorb(frame, frame.healthBar, level)
			if bar then state.overflowAbsorb = { bar = bar, normalAlpha = alpha } end
		end
	end
	if state.overflowAbsorb then
		local overflow = state.overflowAbsorb
		local level = Scrub(frame.healthBar:GetFrameLevel())
		if type(level) == "number" then overflow.bar:SetFrameLevel(level) end
		overflow.bar:Show()
		UpdateOverflowAbsorb(overflow.bar, frame.totalAbsorb, frame.overAbsorbGlow,
			Scrub(frame.displayedUnit) or Scrub(frame.unit), overflow.normalAlpha)
	end
	for _, key in ipairs({
		"totalAbsorbOverlay", "TotalAbsorbLeftShadow",
		"myHealAbsorbOverlay", "myHealAbsorbLeftShadow", "myHealAbsorbRightShadow",
	}) do
		HideNativeRegion(frame[key], true)
	end

	state.absorbIndicators = state.absorbIndicators or {}
	local pixel = GetPixelSize(frame)
	local inset = BORDER_PIXELS * pixel
	for _, definition in ipairs({
		{ frame.overAbsorbGlow, "RIGHT", ABSORB_COLOR },
		{ frame.overHealAbsorbGlow, "LEFT", HEAL_ABSORB_COLOR },
	}) do
		local source, side, color = unpack(definition)
		if source then
			local indicator = state.absorbIndicators[source]
			if not indicator then
				indicator = frame:CreateTexture(nil, "ARTWORK", nil, -7)
				indicator:SetColorTexture(color[1], color[2], color[3], 0.9)
				state.absorbIndicators[source] = indicator
				MirrorRegionVisibility(source, indicator)
			end
			local offset = side == "RIGHT" and -inset or inset
			indicator:ClearAllPoints()
			indicator:SetPoint("TOP" .. side, frame.healthBar, "TOP" .. side, offset, -pixel)
			indicator:SetPoint("BOTTOM" .. side, frame.healthBar, "BOTTOM" .. side, offset, pixel)
			indicator:SetWidth(2 * pixel)
			indicator:Show()
			indicator:SetAlphaFromBoolean(source:IsShown())
			HideNativeRegion(source, true)
		end
	end
end

local function EnsureCompactBorder(frame, state)
	local name = Scrub(frame:GetName())
	if type(name) == "string" and name:find("^CompactPartyFrameMember") then
		if not state.borderLayer then
			state.borderLayer = CreateFrame("Frame", nil, frame)
			state.borderLayer:SetAllPoints(frame)
		end
		-- Draw layers cannot put root textures above a higher-level child.
		-- Keep the border above native power without touching its geometry.
		local rootLevel = Scrub(frame:GetFrameLevel())
		local powerLevel = frame.powerBar and Scrub(frame.powerBar:GetFrameLevel())
		state.borderLayer:SetFrameLevel(math.max(rootLevel or 0, powerLevel or 0) + 1)
	end
	if state.edges then
		return
	end
	state.edges = {}
	for index = 1, 4 do
		local edge = (state.borderLayer or frame):CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(0, 0, 0, 1)
		state.edges[index] = edge
	end
end

local function IsSupportedCompactFrame(frame)
	if not frame or frame.namePlateFrame then
		return false
	end
	local name = frame.GetName and frame:GetName()
	if not name then
		return false
	end
	return name:find("^CompactPartyFrame")
		or name:find("^CompactRaidFrame")
		or name:find("^CompactRaidGroup")
		or name:find("^CompactArenaFrame")
end

local function ShouldHidePartyPlayerFrame(frame)
	if not (_G.BetterUIDB and BetterUIDB.unitFramesHidePlayerPartyFrame)
		or IsInRaid() or not IsInGroup() then
		return false
	end
	local name = frame and frame.GetName and frame:GetName()
	local unit = frame and Scrub(frame.unit)
	return type(name) == "string" and name:find("^CompactPartyFrameMember") ~= nil and unit == "player"
end

local function UpdatePartyPlayerFrameVisibility(frame)
	local name = frame and frame.GetName and frame:GetName()
	if type(name) ~= "string" or not name:find("^CompactPartyFrameMember") then return end
	local state = partyPlayerVisibilityStates[frame]
	if not state and not (_G.BetterUIDB and BetterUIDB.unitFramesHidePlayerPartyFrame) then return end
	if not state then
		local mouseEnabled = Scrub(frame:IsMouseEnabled())
		state = { mouseEnabled = type(mouseEnabled) == "boolean" and mouseEnabled or true }
		partyPlayerVisibilityStates[frame] = state
		hooksecurefunc(frame, "SetAlpha", function(self, alpha)
			local current = partyPlayerVisibilityStates[self]
			if not Feature._enabled or not current or not current.hidden or current.settingAlpha then return end
			local publicAlpha = Scrub(alpha)
			if type(publicAlpha) == "number" then current.nativeAlpha = publicAlpha end
			current.settingAlpha = true
			self:SetAlpha(0)
			current.settingAlpha = false
		end)
	end

	local hide = ShouldHidePartyPlayerFrame(frame)
	if hide then
		if not state.hidden then
			local alpha = Scrub(frame:GetAlpha())
			state.nativeAlpha = type(alpha) == "number" and alpha or 1
			local mouseEnabled = Scrub(frame:IsMouseEnabled())
			state.mouseEnabled = type(mouseEnabled) == "boolean" and mouseEnabled or true
			state.hidden = true
			frame:EnableMouse(false)
		end
		state.settingAlpha = true
		frame:SetAlpha(0)
		state.settingAlpha = false
		HideNativeRegion(frame.readyCheckIcon, true)
		-- The texture itself also ignores parent alpha in Blizzard's XML.
		HideNativeRegion(frame.readyCheckIcon and frame.readyCheckIcon.Icon, true)
		-- Native selection art ignores parent alpha as well.
		HideNativeRegion(frame.selectionHighlight, true)
	elseif state.hidden then
		state.hidden = false
		state.settingAlpha = true
		frame:SetAlpha(state.nativeAlpha or 1)
		state.settingAlpha = false
		frame:EnableMouse(state.mouseEnabled ~= false)
		RestoreNativeRegion(frame.readyCheckIcon)
		RestoreNativeRegion(frame.readyCheckIcon and frame.readyCheckIcon.Icon)
		RestoreNativeRegion(frame.selectionHighlight)
	end
end

local function RestorePartyPlayerFrameVisibility(frame)
	local state = partyPlayerVisibilityStates[frame]
	if not state or not state.hidden then return end
	state.hidden = false
	state.settingAlpha = true
	frame:SetAlpha(state.nativeAlpha or 1)
	state.settingAlpha = false
	frame:EnableMouse(state.mouseEnabled ~= false)
	RestoreNativeRegion(frame.readyCheckIcon)
	RestoreNativeRegion(frame.readyCheckIcon and frame.readyCheckIcon.Icon)
	RestoreNativeRegion(frame.selectionHighlight)
end

local function EnsureCompactPartyText(frame, state)
	local mode = (_G.BetterUIDB or NS.DB or {}).unitFramesPartyTextMode
	if state.partyHealthText or not frame.name or IsInRaid()
		or (mode ~= "percent" and mode ~= "value" and mode ~= "both") then return end
	local name = frame:GetName()
	if type(name) ~= "string" or not name:find("^CompactPartyFrameMember") then return end
	local text = frame:CreateFontString(nil, "BORDER", nil, 7)
	text:SetAllPoints(frame.name)
	SetBetterUIFont(text, frame.name)
	text:SetJustifyH(frame.name:GetJustifyH())
	text:SetTextColor(1, 1, 1, 1)
	text:Hide(); state.partyHealthText = text
end

local function RestoreCompactPartyText(frame, state)
	if state.partyHealthText then state.partyHealthText:Hide() end
	if state.partyHealthActive then
		state.partyHealthActive = false
		RestoreNativeRegion(frame.name)
	end
end

local function UpdateCompactPartyText(frame, refreshName)
	local state = frame and compactStates[frame]
	if not state then return end
	local mode = (_G.BetterUIDB or NS.DB or {}).unitFramesPartyTextMode
	if not Feature._enabled or IsInRaid() or IsEditModeActive()
		or (mode ~= "percent" and mode ~= "value" and mode ~= "both") then
		RestoreCompactPartyText(frame, state); return
	end
	local name = frame.GetName and frame:GetName()
	local unit = Scrub(frame.displayedUnit) or Scrub(frame.unit)
	if type(name) ~= "string" or not name:find("^CompactPartyFrameMember")
		or type(unit) ~= "string" or unit == "" or not state.partyHealthText
		or not UnitHealth or not AbbreviateNumbers
		or (mode ~= "value" and (not UnitHealthPercent or not CurveConstants or not CurveConstants.ScaleTo100)) then
		RestoreCompactPartyText(frame, state); return
	end
	-- Native name/font/color refreshes can expose the FontString without
	-- invoking SetAlpha. Reassert after name/layout updates, not every HP tick.
	if not state.partyHealthActive or refreshName then
		HideNativeRegion(frame.name, true)
		state.partyHealthActive = true
	end
	local text = state.partyHealthText
	-- Opaque values go straight into secret-capable native formatters/setters.
	-- Never divide health, inspect the formatted string, or cache private data.
	if mode == "percent" then
		text:SetFormattedText("%.0f%%", UnitHealthPercent(unit, false, CurveConstants.ScaleTo100))
	elseif mode == "value" then
		text:SetText(AbbreviateNumbers(UnitHealth(unit, false)))
	else
		text:SetFormattedText("%s | %.0f%%", AbbreviateNumbers(UnitHealth(unit, false)), UnitHealthPercent(unit, false, CurveConstants.ScaleTo100))
	end
	text:Show()
end

local function LayoutCompactBorder(frame, state)
	EnsureCompactBorder(frame, state)
	local pixel = GetPixelSize(frame)
	local size = BORDER_PIXELS * pixel
	local top, bottom, left, right = unpack(state.edges)
	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", frame, "TOPLEFT", -pixel, pixel)
	top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", pixel, pixel)
	top:SetHeight(size)
	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -pixel, -pixel)
	bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pixel, -pixel)
	bottom:SetHeight(size)
	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", frame, "TOPLEFT", -pixel, pixel)
	left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -pixel, -pixel)
	left:SetWidth(size)
	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", pixel, pixel)
	right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", pixel, -pixel)
	right:SetWidth(size)
end

local function RestoreCompactClassDim(state, nativeUpdated)
	if not state.dimApplied then return end
	if not nativeUpdated then state.dimTexture:SetVertexColor(state.dimR, state.dimG, state.dimB, state.dimA) end
	state.dimApplied = false
end
local function ApplyCompactClassDim(frame, state, nativeUpdated)
	local bar = frame.healthBar
	local texture = bar and bar:GetStatusBarTexture()
	if state.dimApplied and texture ~= state.dimTexture then RestoreCompactClassDim(state) end
	local enabled = Feature._enabled and (_G.BetterUIDB or NS.DB or {}).unitFramesDimClassColors == true
	local name = frame.GetName and Scrub(frame:GetName())
	if not enabled or IsEditModeActive() or type(name) ~= "string" or not name:match("^CompactPartyFrameMember%d+$") then
		RestoreCompactClassDim(state, nativeUpdated); return
	end
	local unit = Scrub(frame.unit)
	local options = Scrub(frame.optionTable)
	local color = type(unit) == "string" and GetClassColor(unit) or nil
	local npc = not color and type(unit) == "string" and Scrub(UnitIsPlayer(unit)) == false
	-- Native selection retains priority. Player fills still require a confirmed
	-- class-color result; NPC fills use their native fallback hue. Inherited
	-- palettes are only resolved on legacy mirrors, never by this native path.
	if not texture or type(unit) ~= "string" then RestoreCompactClassDim(state, nativeUpdated); return end
	if not npc and (type(options) ~= "table"
		or isforbiddentable and isforbiddentable(options)
		or issecretvalue and issecretvalue(options.healthBarColorOverride) or options.healthBarColorOverride ~= nil
		or not CompactUnitFrame_GetOptionUseClassColors or Scrub(CompactUnitFrame_GetOptionUseClassColors(frame)) ~= true) then
		RestoreCompactClassDim(state, nativeUpdated); return
	end
	if not color and not npc then RestoreCompactClassDim(state, nativeUpdated); return end
	local r, g, b, a
	if state.dimApplied and not nativeUpdated then r, g, b, a = state.dimR, state.dimG, state.dimB, state.dimA
	else r, g, b, a = texture:GetVertexColor() end
	local pr, pg, pb = Scrub(r), Scrub(g), Scrub(b)
	if type(pr) ~= "number" or type(pg) ~= "number" or type(pb) ~= "number" then RestoreCompactClassDim(state, nativeUpdated); return end
	if color then
		local cr, cg, cb = Scrub(color.r), Scrub(color.g), Scrub(color.b)
		if type(cr) ~= "number" or type(cg) ~= "number" or type(cb) ~= "number"
			-- Native texture getters can round public class RGB to float precision.
			or math.abs(pr - cr) > .00001 or math.abs(pg - cg) > .00001 or math.abs(pb - cb) > .00001 then
			RestoreCompactClassDim(state, nativeUpdated); return
		end
	end
	if state.dimApplied and not nativeUpdated then return end
	state.dimTexture, state.dimR, state.dimG, state.dimB, state.dimA = texture, r, g, b, a
	state.dimApplied = true; texture:SetVertexColor(pr * .65, pg * .65, pb * .65, a)
end
local function RestoreCompactPowerDim(state, nativeUpdated)
	if not state.powerDimApplied then return end
	if not nativeUpdated then state.powerDimTexture:SetVertexColor(state.powerDimR, state.powerDimG, state.powerDimB, state.powerDimA) end
	state.powerDimApplied = false
end
local function ApplyCompactPowerDim(frame, state, nativeUpdated)
	local bar = frame.powerBar
	local texture = bar and bar:GetStatusBarTexture()
	if state.powerDimApplied and texture ~= state.powerDimTexture then RestoreCompactPowerDim(state) end
	local name = frame.GetName and Scrub(frame:GetName())
	if not Feature._enabled or (_G.BetterUIDB or NS.DB or {}).unitFramesDimPowerColors ~= true
		or IsEditModeActive() or type(name) ~= "string" or not name:match("^CompactPartyFrameMember%d+$") or not texture then
		RestoreCompactPowerDim(state, nativeUpdated); return
	end
	if state.powerDimApplied and not nativeUpdated then return end
	-- Native power-color selection is complete. Tint only readable RGB; alpha
	-- and restricted values remain opaque native-renderer inputs.
	local r, g, b, a = texture:GetVertexColor()
	local pr, pg, pb = Scrub(r), Scrub(g), Scrub(b)
	if type(pr) ~= "number" or type(pg) ~= "number" or type(pb) ~= "number" then RestoreCompactPowerDim(state, nativeUpdated); return end
	state.powerDimTexture, state.powerDimR, state.powerDimG, state.powerDimB, state.powerDimA = texture, r, g, b, a
	state.powerDimApplied = true; texture:SetVertexColor(pr * .65, pg * .65, pb * .65, a)
end
local function StyleCompactFrame(frame)
	if not IsSupportedCompactFrame(frame) or not frame.healthBar or not frame.powerBar then
		return
	end
	-- Edit Mode rebuilds these protected frames as player-backed preview units.
	-- Leave native setup, colors, range, and prediction execution untouched.
	if IsEditModeActive() then
		return
	end
	if InCombatLockdown() then
		Feature._pendingApply = true
		return
	end
	StyleUnitFrameCastBar(frame.CastingBarFrame, true)

	local healthTexture = frame.healthBar:GetStatusBarTexture()
	local powerTexture = frame.powerBar:GetStatusBarTexture()
	local state = compactStates[frame]
	if not state then
		state = {
			healthTexture = CaptureTexture(healthTexture),
			powerTexture = CaptureTexture(powerTexture),
		}
		state.background = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
		state.background:SetAllPoints(frame)
		state.background:SetColorTexture(unpack(BACKGROUND_COLOR))
		state.powerBackground = frame.powerBar:CreateTexture(nil, "BACKGROUND", nil, -7)
		state.powerBackground:SetAllPoints(frame.powerBar)
		state.powerBackground:SetColorTexture(unpack(BACKGROUND_COLOR))
		compactStates[frame] = state
	end
	if (_G.BetterUIDB or NS.DB or {}).unitFramesDimClassColors == true or state.dimApplied then ApplyCompactClassDim(frame, state) end
	if (_G.BetterUIDB or NS.DB or {}).unitFramesDimPowerColors == true or state.powerDimApplied then ApplyCompactPowerDim(frame, state) end
	UpdatePartyPlayerFrameVisibility(frame)

	healthTexture:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(BAR_TEXTURE) or BAR_TEXTURE)
	healthTexture:SetTexCoord(0, 1, 0, 1)
	powerTexture:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(BAR_TEXTURE) or BAR_TEXTURE)
	powerTexture:SetTexCoord(0, 1, 0, 1)
	HideNativeRegion(frame.background, true)
	HideNativeRegion(frame.powerBar.background, true)
	state.background:Show()
	state.powerBackground:Show()
	StyleCompactAbsorbs(frame, state)
	if frame.name then
		StyleNativeText(frame.name)
		if not state.nameLayer then
			state.nameLayer = { frame.name:GetDrawLayer() }
			state.nameRegion = frame.name
		end
		-- FontStrings render above textures in the same layer regardless of
		-- sublevel. BORDER keeps names above health/shield fills but beneath
		-- the native dispel overlays in ARTWORK.
		frame.name:SetDrawLayer("BORDER", 7)
		EnsureCompactPartyText(frame, state)
	end
	UpdateCompactPartyText(frame, true)
	if frame.statusText then
		StyleNativeText(frame.statusText)
	end
	LayoutCompactBorder(frame, state)
	for _, edge in ipairs(state.edges) do
		edge:Show()
	end
end

local function StyleCompactFrames()
	local party = _G.CompactPartyFrame
	if party and party.title then HideNativeRegion(party.title) end
	local styled = {}
	local function StyleOnce(frame)
		if frame and not styled[frame] then
			styled[frame] = true
			StyleCompactFrame(frame)
		end
	end
	for frame in pairs(pendingCompactFrames) do
		pendingCompactFrames[frame] = nil
		StyleOnce(frame)
	end
	for index = 1, 5 do
		StyleOnce(_G["CompactPartyFrameMember" .. index])
		StyleOnce(_G["CompactPartyFramePet" .. index])
		StyleOnce(_G["CompactArenaFrameMember" .. index])
		StyleOnce(_G["CompactArenaFramePet" .. index])
	end
	for group = 1, 8 do
		for member = 1, 5 do
			StyleOnce(_G[("CompactRaidGroup%dMember%d"):format(group, member)])
		end
	end
	local container = _G.CompactRaidFrameContainer
	if container and container.ApplyToFrames then
		container:ApplyToFrames("normal", StyleOnce)
		container:ApplyToFrames("mini", StyleOnce)
	end
end

local function QueueCompactFrame(frame)
	if not Feature._enabled or not IsSupportedCompactFrame(frame) then
		return
	end
	-- Blizzard's continuously-updated raid target helpers call UpdateAll every
	-- frame. They are not player/party/raid member frames and must not create a
	-- matching addon refresh loop.
	if frame.onUpdateFrame then
		return
	end
	if InCombatLockdown() then
		Feature._pendingApply = true
		return
	end
	pendingCompactFrames[frame] = true
	if Feature._compactApplyQueued or Feature._applyQueued then
		return
	end
	Feature._compactApplyQueued = true
	C_Timer.After(0, function()
		Feature._compactApplyQueued = false
		-- The pending full pass consumes this set and deduplicates its frames.
		if Feature._applyQueued then return end
		if not Feature._enabled or InCombatLockdown() or IsEditModeActive() then
			Feature._pendingApply = Feature._enabled and InCombatLockdown() or Feature._pendingApply
			return
		end
		for pending in pairs(pendingCompactFrames) do
			pendingCompactFrames[pending] = nil
			StyleCompactFrame(pending)
		end
	end)
end

local function RestoreCompactFrames()
	for region, state in pairs(nativeTextStates) do
		state.active = false
		if state.fontObject then
			region:SetFontObject(state.fontObject)
			if state.size then
				region:SetFontHeight(state.size)
			end
		elseif state.file and state.size then
			region:SetFont(state.file, state.size, state.flags or "")
		end
		region:SetTextColor(unpack(state.color))
		region:SetShadowOffset(unpack(state.shadowOffset))
	end
	for frame, state in pairs(compactStates) do
		if state.dimApplied then RestoreCompactClassDim(state) end
		if state.powerDimApplied then RestoreCompactPowerDim(state) end
		RestoreCompactPartyText(frame, state)
		if state.overflowAbsorb then
			state.overflowAbsorb.bar:Hide()
			frame.totalAbsorb:SetAlpha(state.overflowAbsorb.normalAlpha)
		end
		RestorePartyPlayerFrameVisibility(frame)
		RestoreTexture(frame.healthBar and frame.healthBar:GetStatusBarTexture(), state.healthTexture)
		RestoreTexture(frame.powerBar and frame.powerBar:GetStatusBarTexture(), state.powerTexture)
		for texture, saved in pairs(state.absorbTextures or {}) do
			RestoreTexture(texture, saved)
			texture:SetVertexColor(unpack(saved.color))
		end
		for _, indicator in pairs(state.absorbIndicators or {}) do
			indicator:Hide()
		end
		if state.nameRegion then
			state.nameRegion:SetDrawLayer(unpack(state.nameLayer))
		end
		state.background:Hide()
		state.powerBackground:Hide()
		for _, edge in ipairs(state.edges or {}) do
			edge:Hide()
		end
	end
end

local function RestoreCastBars()
	for bar, state in pairs(castBarStates) do
		state.active = false
		ClearAttachedCastDuration(state)
		if state.timerLayer then state.timerLayer:Hide() end
		state.settingSize = true
		if state.nativeScale then
			bar:SetScale(state.nativeScale)
		end
		if state.nativeHeight then
			bar:SetHeight(state.nativeHeight)
		end
		if state.alignedToUnitFrame then
			if state.nativeWidth then bar:SetWidth(state.nativeWidth) end
			local relativeTo = state.nativeAnchor and state.nativeAnchor[2]
			if state.nativeAnchor and not (relativeTo and relativeTo.IsForbidden and relativeTo:IsForbidden())
				and (not bar.IsAnchoringRestricted or Scrub(bar:IsAnchoringRestricted()) == false) then
				bar:ClearAllPoints()
				bar:SetPoint(unpack(state.nativeAnchor))
			end
			state.alignedToUnitFrame = false
		end
		state.settingSize = false
		if state.icon then
			state.icon:Hide()
		end
		local atlas, texture = Scrub(state.nativeFillAtlas), Scrub(state.nativeFillTexture)
		if atlas or texture then
			bar:SetStatusBarTexture(atlas or texture)
			if state.nativeFillColor then
				bar:SetStatusBarColor(unpack(state.nativeFillColor))
			end
		end
		-- Restricted assets cannot be restored by addon code. Blizzard's next
		-- native fill update restores its artwork once the feature is disabled.
		state.background:Hide()
		state.text:Hide()
		for _, edge in ipairs(state.edges) do
			edge:Hide()
		end
	end
end

local function RefreshLegacyHealthColor(frame, unit)
	if not Feature._enabled then
		return
	end
	local state = frame and legacyStates[frame]
	if state and state.sourceHealthBar then
		ApplyHealthColor(state.sourceHealthBar, state.healthBar, unit)
		for _, mirror in ipairs(state.indicators) do
			SyncIndicator(mirror)
		end
	end
end

local function QueueSecondaryHealthColors()
	if not Feature._enabled or Feature._secondaryColorsQueued then
		return
	end
	Feature._secondaryColorsQueued = true
	C_Timer.After(0, function()
		Feature._secondaryColorsQueued = false
		if not Feature._enabled then
			return
		end
		RefreshLegacyHealthColor(_G.TargetFrame and TargetFrame.totFrame, "targettarget")
		RefreshLegacyHealthColor(_G.FocusFrame and FocusFrame.totFrame, "focustarget")
	end)
end

local function QueueApply()
	if not Feature._enabled or Feature._applyQueued then
		return
	end
	Feature._applyQueued = true
	C_Timer.After(0, function()
		Feature._applyQueued = false
		if not Feature._enabled then
			return
		end
		if InCombatLockdown() then
			Feature._pendingApply = true
			return
		end
		Feature._pendingApply = false
		StyleLegacyFrames()
		StyleCompactFrames()
	end)
end

local function InstallHooks()
	if not Feature._partyPowerDimHooked and type(_G.CompactUnitFrame_UpdatePowerColor) == "function"
		and (_G.BetterUIDB or NS.DB or {}).unitFramesDimPowerColors == true then
		Feature._partyPowerDimHooked = true
		hooksecurefunc("CompactUnitFrame_UpdatePowerColor", function(frame)
			local state = frame and compactStates[frame]
			if state then ApplyCompactPowerDim(frame, state, true) end
		end)
	end
	if not Feature._partyClassDimHooked and type(_G.CompactUnitFrame_UpdateHealthColor) == "function"
		and (_G.BetterUIDB or NS.DB or {}).unitFramesDimClassColors == true then
		Feature._partyClassDimHooked = true
		-- Observe the complete native color decision, including no-setter exits
		-- (e.g. dimmed Priest white already equals a native gray override).
		hooksecurefunc("CompactUnitFrame_UpdateHealthColor", function(frame)
			local state = frame and compactStates[frame]
			if state then ApplyCompactClassDim(frame, state, true) end
		end)
	end
	if not Feature._absorbPredictionHooked and type(_G.UnitFrameHealPredictionBars_Update) == "function" then
		Feature._absorbPredictionHooked = true
		hooksecurefunc("UnitFrameHealPredictionBars_Update", function(frame)
			if not Feature._enabled then return end
			local state = legacyStates[frame]
			local mirror = state and state.absorbMirror
			if mirror then UpdateOverflowAbsorb(mirror.overflowBar, mirror.normalGate, mirror.glowSource, state.unit) end
		end)
	end
	if not Feature._compactAbsorbPredictionHooked and type(_G.CompactUnitFrame_UpdateHealPrediction) == "function" then
		Feature._compactAbsorbPredictionHooked = true
		hooksecurefunc("CompactUnitFrame_UpdateHealPrediction", function(frame)
			if not Feature._enabled then return end
			local state = compactStates[frame]
			local overflow = state and state.overflowAbsorb
			if overflow and not (frame.IsForbidden and frame:IsForbidden()) then
				UpdateOverflowAbsorb(overflow.bar, frame.totalAbsorb, frame.overAbsorbGlow,
					Scrub(frame.displayedUnit) or Scrub(frame.unit), overflow.normalAlpha)
			end
		end)
	end
	if not Feature._spellbarCreationHooked and TargetFrameMixin and TargetFrameMixin.CreateSpellbar then
		Feature._spellbarCreationHooked = true
		hooksecurefunc(TargetFrameMixin, "CreateSpellbar", function(frame)
			if Feature._enabled then
				StyleUnitFrameCastBar(frame.spellbar)
			end
		end)
	end
	if not Feature._playerArtHooked and _G.PlayerFrame_UpdateArt then
		Feature._playerArtHooked = true
		hooksecurefunc("PlayerFrame_UpdateArt", QueueApply)
	end
	if not Feature._powerTypeHooked and _G.UnitFrameManaBar_UpdateType then
		Feature._powerTypeHooked = true
		hooksecurefunc("UnitFrameManaBar_UpdateType", function(source)
			local target = powerMirrors[source]
			if Feature._enabled and target then
				ApplyPowerColor(source, target)
			end
		end)
	end
	if not Feature._focusSizeHooked and FocusFrameMixin and FocusFrameMixin.SetSmallSize then
		Feature._focusSizeHooked = true
		hooksecurefunc(FocusFrameMixin, "SetSmallSize", QueueApply)
	end
	if not Feature._partyArtHooked and PartyMemberFrameMixin then
		Feature._partyArtHooked = true
		if PartyMemberFrameMixin.ToPlayerArt then
			hooksecurefunc(PartyMemberFrameMixin, "ToPlayerArt", QueueApply)
		end
		if PartyMemberFrameMixin.ToVehicleArt then
			hooksecurefunc(PartyMemberFrameMixin, "ToVehicleArt", QueueApply)
		end
	end
	if not Feature._partyHealthTextHooked and _G.CompactUnitFrame_UpdateHealth and _G.CompactUnitFrame_UpdateName then
		Feature._partyHealthTextHooked = true
		local function Update(frame) if Feature._enabled then UpdateCompactPartyText(frame) end end
		hooksecurefunc("CompactUnitFrame_UpdateHealth", Update)
		hooksecurefunc("CompactUnitFrame_UpdateName", function(frame)
			if Feature._enabled then UpdateCompactPartyText(frame, true) end
		end)
	end
	if not Feature._compactUpdateHooked and _G.CompactUnitFrame_UpdateAll then
		Feature._compactUpdateHooked = true
		-- SetUpFrame already calls UpdateAll. Observe that one exit point so a
		-- local setup refresh never schedules a full legacy/compact traversal.
		hooksecurefunc("CompactUnitFrame_UpdateAll", function(frame)
			QueueCompactFrame(frame)
		end)
	end
end

function Feature:Refresh()
	InstallHooks()
	QueueApply()
end
function Feature:PrintAbsorbDiagnostics()
	local function Value(value)
		if issecretvalue and issecretvalue(value) then return "secret" end
		if value == nil then return "nil" end
		return tostring(value)
	end
	for index = 1, 5 do
		local frame = _G["CompactPartyFrameMember" .. index]
		if frame and not (frame.IsForbidden and frame:IsForbidden()) then
			local state = compactStates[frame]
			local overflow = state and state.overflowAbsorb
			local nativeAlpha = frame.totalAbsorb and frame.totalAbsorb.GetAlpha and frame.totalAbsorb:GetAlpha()
			NS.Print("Absorb party slot " .. index .. ": unit=" .. Value(frame.unit) .. ", styled=" .. Value(state ~= nil)
				.. ", displayedUnit=" .. Value(frame.displayedUnit) .. ", overlay=" .. Value(overflow ~= nil)
				.. ", predictionHook=" .. Value(self._compactAbsorbPredictionHooked)
				.. ", nativeFill=" .. Value(frame.totalAbsorb ~= nil) .. ", overflowSource=" .. Value(frame.overAbsorbGlow ~= nil)
				.. ", nativeAlpha=" .. Value(nativeAlpha))
			if frame.healthBar then
				local texture = frame.healthBar:GetStatusBarTexture()
				local layer, sublevel = texture:GetDrawLayer()
				NS.Print("Health: frameLevel=" .. Value(frame.healthBar:GetFrameLevel()) .. ", fillLayer=" .. Value(layer) .. "/" .. Value(sublevel))
			end
			if overflow then
				local bar = overflow.bar
				local layer, sublevel = bar:GetStatusBarTexture():GetDrawLayer()
				local minimum, maximum = bar:GetMinMaxValues()
				NS.Print("Shield: shown=" .. Value(bar:IsShown()) .. ", visible=" .. Value(bar:IsVisible()) .. ", alpha=" .. Value(bar:GetAlpha())
					.. ", frameLevel=" .. Value(bar:GetFrameLevel()) .. ", fillLayer=" .. Value(layer) .. "/" .. Value(sublevel)
					.. ", value=" .. Value(bar:GetValue()) .. ", range=" .. Value(minimum) .. ".." .. Value(maximum)
					.. ", width=" .. Value(bar:GetWidth()) .. ", height=" .. Value(bar:GetHeight())
					.. ", effectiveAlpha=" .. Value(bar:GetEffectiveAlpha()))
				local unit = Scrub(frame.displayedUnit) or Scrub(frame.unit)
				if type(unit) == "string" and unit ~= "" then
					NS.Print("Native: absorb=" .. Value(UnitGetTotalAbsorbs(unit)) .. ", maxHP=" .. Value(UnitHealthMax(unit))
						.. ", overflowShown=" .. Value(frame.overAbsorbGlow:IsShown())
						.. ", normalAlpha=" .. Value(frame.totalAbsorb:GetAlpha()))
				end
			end
		end
	end
end

function Feature:Enable()
	self._pendingDisable = false
	if self._enabled then
		InstallHooks()
		QueueApply()
		return
	end
	self._enabled = true
	StartInterruptTracking()
	InstallHooks()
	QueueApply()
end

function Feature:Disable()
	if not self._enabled then
		return
	end
	if InCombatLockdown() then
		self._pendingDisable = true
		return
	end

	self._enabled = false
	StopInterruptTracking()
	self._pendingDisable = false
	self._pendingApply = false
	for _, state in pairs(legacyStates) do
		state.holder:Hide()
		if state.readyCheckLayout then RestorePlayerReadyCheck(state) end
		if state.nativeSmallGeometry then
			local saved = state.nativeSmallGeometry
			state.root:SetScale(saved.scale)
			state.root:SetSize(saved.width, saved.height)
			state.root:ClearAllPoints()
			for _, point in ipairs(saved.points) do state.root:SetPoint(unpack(point)) end
			state.nativeSmallGeometry = nil
		end
	end
	RestoreNativeRegions()
	RestoreCompactFrames()
	RestoreCastBars()
end

EventRegistry:RegisterCallback("EditMode.Exit", QueueApply, eventFrame)
EventRegistry:RegisterCallback("EditMode.Enter", function()
	for frame, state in pairs(compactStates) do RestoreCompactPartyText(frame, state) end
end, eventFrame)
EventRegistry:RegisterCallback("EditMode.SavedLayouts", QueueApply, eventFrame)

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterUnitEvent("UNIT_FLAGS", "player")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
eventFrame:RegisterUnitEvent("UNIT_TARGET", "target", "focus")
eventFrame:RegisterUnitEvent("UNIT_FACTION", "targettarget", "focustarget")
eventFrame:RegisterEvent("UI_SCALE_CHANGED")
eventFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
eventFrame:SetScript("OnEvent", function(_, event, addonName)
	if event == "ADDON_LOADED" then
		if addonName == "Blizzard_PersonalResourceDisplay" then
			InstallElementalPRDHooks()
			QueueElementalPlayerPower()
			return
		end
		if addonName == "Platynator" then
			RefreshLegacyHealthColor(_G.TargetFrame, "target")
			RefreshLegacyHealthColor(_G.FocusFrame, "focus")
			QueueSecondaryHealthColors()
			return
		end
		if addonName == ADDON_NAME or addonName == "Blizzard_UnitFrame" or addonName == "Blizzard_CompactRaidFrames" then
			InstallHooks()
			QueueApply()
		end
		return
	end
	if event == "PLAYER_REGEN_ENABLED" and Feature._pendingDisable then
		Feature:Disable()
		return
	end
	if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_REGEN_DISABLED" or event == "UNIT_FLAGS" then
		RefreshIndicators()
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		RefreshIndicators()
	end
	if event == "PLAYER_TARGET_CHANGED" then
		RefreshLegacyHealthColor(_G.TargetFrame, "target")
		QueueSecondaryHealthColors()
		return
	elseif event == "PLAYER_FOCUS_CHANGED" then
		RefreshLegacyHealthColor(_G.FocusFrame, "focus")
		QueueSecondaryHealthColors()
		return
	elseif event == "UNIT_TARGET" or event == "UNIT_FACTION" then
		QueueSecondaryHealthColors()
		return
	end
	QueueApply()
end)
