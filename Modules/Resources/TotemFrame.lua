local _, NS = ...

local FEATURE_NAME = "TotemFrame"
local PREVIEW_BUTTON_SIZE = 37
local PREVIEW_ICON_SIZE = 22
local PREVIEW_SPACING = -6
local PREVIEW_COUNT = 4
local MOVER_WIDTH = PREVIEW_BUTTON_SIZE + ((PREVIEW_BUTTON_SIZE + PREVIEW_SPACING) * (PREVIEW_COUNT - 1)) + 4
local MOVER_HEIGHT = PREVIEW_BUTTON_SIZE + 8
local PREVIEW_TOTEMS = { 115315, 5394, 192058, 2484, 108280, 98008 }

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature

local eventFrame = CreateFrame("Frame")
local buttonStyles = setmetatable({}, { __mode = "k" })
local tooltipStates = setmetatable({}, { __mode = "k" })
local previewAlphas = setmetatable({}, { __mode = "k" })
local QueueApply
local function Editing() return NS.AddonEditMode and NS.AddonEditMode:IsEditing("totemFrame") end

local function Public(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function StyleDuration(text, size)
	text:SetFontObject(_G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall)
	text:SetTextHeight(size)
	text:SetTextColor(1, 1, 1, 1)
	text:SetShadowOffset(0, 0)
end

local function SetSquareIcon(icon, square)
	-- Use the known TotemButtonTemplate geometry. Native point getters may be
	-- secret even out of combat; do not snapshot or iterate those anchors.
	-- Native buttons advance by 31 units; 30-unit icons leave a clean gap.
	icon:SetSize(square and 30 or PREVIEW_ICON_SIZE, square and 30 or PREVIEW_ICON_SIZE)
	icon.Texture:ClearAllPoints()
	if square then
		-- Keep the actual artwork inside the two-unit border, rather than
		-- relying on backdrop drawing to conceal bright pixels at its edge.
		icon.Texture:SetPoint("TOPLEFT", icon, "TOPLEFT", 2, -2)
		icon.Texture:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -2, 2)
	end
	local crop = square and (NS.BarAppearance and NS.BarAppearance:IconCrop() or .08) or 0
	icon.Texture:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	if square then
		icon.TextureMask:SetTexture("Interface\\Buttons\\WHITE8X8")
		icon.Cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8")
		icon.Cooldown:SetTexCoordRange({ x = 0, y = 0 }, { x = 1, y = 1 })
	else
		icon.TextureMask:SetAtlas("CircleMask")
		local atlas = C_Texture.GetAtlasInfo("CircleMask")
		if atlas then
			icon.Cooldown:SetSwipeTexture(atlas.file or atlas.filename)
			icon.Cooldown:SetTexCoordRange({ x = atlas.leftTexCoord, y = atlas.topTexCoord },
				{ x = atlas.rightTexCoord, y = atlas.bottomTexCoord })
		end
	end
end

local function RestoreButton(button, saved)
	if not saved.active then return end
	saved.active = false
	SetSquareIcon(button.Icon, false)
	button.Border:SetAlpha(saved.borderAlpha)
	saved.chrome:Hide()
	local text = button.Duration
	text:ClearAllPoints()
	text:SetPoint("TOP", button, "BOTTOM", 0, 5)
	text:SetDrawLayer("BACKGROUND")
	if saved.font then text:SetFontObject(saved.font) end
	if saved.fontSize then text:SetTextHeight(saved.fontSize) end
	text:SetTextColor(unpack(saved.color))
	text:SetShadowOffset(saved.shadowX, saved.shadowY)
end

local function ApplyTooltipPolicy(enabled)
	if not enabled then
		for button, original in pairs(tooltipStates) do
			if InCombatLockdown() and button:IsProtected() then Feature._pendingRefresh = true
			else button:SetMouseMotionEnabled(original); tooltipStates[button] = nil end
		end
		return
	end
	local pool = _G.TotemFrame and TotemFrame.totemPool
	if not pool then return end
	for button in pool:EnumerateActive() do
		if not (button.IsForbidden and button:IsForbidden()) then
			if InCombatLockdown() and button:IsProtected() then Feature._pendingRefresh = true
			else
				if tooltipStates[button] == nil then
					local motion = Public(button:IsMouseMotionEnabled())
					tooltipStates[button] = motion ~= false
				end
				-- Disable hover only; mouse clicks still reach native dismissal.
				button:SetMouseMotionEnabled(false)
				if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
			end
		end
	end
end

local function ApplyButtonStyles()
	ApplyTooltipPolicy(Feature._enabled)
	local db = _G.BetterUIDB or NS.DB or {}
	local enabled = Feature._enabled and db.totemFrameStyleIcons ~= false
	if not enabled then
		if InCombatLockdown() then Feature._pendingRefresh = true; return end
		for button, saved in pairs(buttonStyles) do RestoreButton(button, saved) end
		return
	end
	local pool = _G.TotemFrame and TotemFrame.totemPool
	if not pool then return end
	local fontSize = math.max(8, math.min(18, tonumber(db.totemFrameFontSize) or 12))
	for button in pool:EnumerateActive() do
		if not (button.IsForbidden and button:IsForbidden()) and button.Icon and button.Duration then
			local protected = (button.IsProtected and button:IsProtected())
				or (button.Icon.IsProtected and button.Icon:IsProtected())
			if InCombatLockdown() and protected then
				Feature._pendingRefresh = true
			else
			local saved = buttonStyles[button]
			if not saved then
				local chrome = CreateFrame("Frame", nil, button.Icon, "BackdropTemplate")
				chrome:SetAllPoints(button.Icon)
				chrome:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
				chrome:SetBackdropBorderColor(0, 0, 0, 1)
				saved = { chrome = chrome }
				buttonStyles[button] = saved
				hooksecurefunc(button.Duration, "SetVertexColor", function()
					if not Feature._enabled or not saved.active or saved.settingColor then return end
					saved.settingColor = true
					button.Duration:SetVertexColor(1, 1, 1, 1)
					saved.settingColor = false
				end)
			end
			if not saved.active then
				saved.borderAlpha = Public(button.Border:GetAlpha()) or 1
				saved.font = button.Duration:GetFontObject()
				local _, size = button.Duration:GetFont()
				saved.fontSize = Public(size)
				saved.color = { button.Duration:GetTextColor() }
				for index, value in ipairs(saved.color) do saved.color[index] = Public(value) or 1 end
				saved.shadowX, saved.shadowY = button.Duration:GetShadowOffset()
				saved.shadowX, saved.shadowY = Public(saved.shadowX) or 0, Public(saved.shadowY) or 0
			end
			saved.active = true
			SetSquareIcon(button.Icon, true)
			button.Border:SetAlpha(0)
			saved.chrome:Show()
			button.Duration:ClearAllPoints()
			button.Duration:SetPoint("CENTER", button.Icon, "CENTER", 0, 0)
			button.Duration:SetDrawLayer("OVERLAY", 7)
			StyleDuration(button.Duration, fontSize)
			end
		end
	end
end

local function SaveMoverPosition()
	local mover = Feature.mover
	if not mover then
		return
	end

	local centerX, centerY = mover:GetCenter()
	local uiCenterX, uiCenterY = UIParent:GetCenter()
	centerX, centerY, uiCenterX, uiCenterY = Public(centerX), Public(centerY), Public(uiCenterX), Public(uiCenterY)
	if type(centerX) ~= "number" or type(centerY) ~= "number" or type(uiCenterX) ~= "number" or type(uiCenterY) ~= "number" then
		return
	end
	local db = _G.BetterUIDB or NS.DB or {}
	db.totemFramePoint = "CENTER"
	db.totemFrameRelativePoint = "CENTER"
	db.totemFrameX = centerX - uiCenterX
	db.totemFrameY = centerY - uiCenterY
	_G.BetterUIDB = db
	NS.DB = db
end

local function GetSavedPosition()
	local db = _G.BetterUIDB or NS.DB or {}
	if db.totemFramePoint and db.totemFrameRelativePoint and db.totemFrameX and db.totemFrameY then
		return db.totemFramePoint, db.totemFrameRelativePoint, db.totemFrameX, db.totemFrameY
	end
	return "CENTER", "CENTER", -220, -170
end

local function RestoreMoverPosition(mover)
	local point, relativePoint, x, y = GetSavedPosition()
	mover:ClearAllPoints()
	mover:SetPoint(point, UIParent, relativePoint, x, y)
end

function Feature:ResetPosition()
	if InCombatLockdown() then self._pendingReset = true; return end
	local db = _G.BetterUIDB or NS.DB or {}
	for _, key in ipairs({ "totemFramePoint", "totemFrameRelativePoint", "totemFrameX", "totemFrameY" }) do db[key] = nil end
	self._pendingReset = nil
	if self.mover then RestoreMoverPosition(self.mover) end
	if self._enabled then self:ApplyFramePosition() end
end

local function EnsureMover()
	if Feature.mover then
		return Feature.mover
	end

	local mover = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	mover:SetSize(MOVER_WIDTH, MOVER_HEIGHT)
	mover:SetFrameStrata(NS.AddonEditMode and "MEDIUM" or "DIALOG")
	mover:SetClampedToScreen(true)
	mover:SetMovable(true)
	mover:EnableMouse(not NS.AddonEditMode)
	mover:RegisterForDrag("LeftButton")
	mover:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	mover:SetBackdropColor(0.12, 0.12, 0.12, NS.AddonEditMode and 0 or 0.7)
	mover:SetBackdropBorderColor(1, 0.82, 0, NS.AddonEditMode and 0 or 1)

	local previewIndexes = {}
	for i = 1, #PREVIEW_TOTEMS do
		previewIndexes[i] = i
	end
	for i = #previewIndexes, 2, -1 do
		local swapIndex = math.random(i)
		previewIndexes[i], previewIndexes[swapIndex] = previewIndexes[swapIndex], previewIndexes[i]
	end

	for i = 1, PREVIEW_COUNT do
		local slot = CreateFrame("Frame", nil, mover)
		slot:SetSize(PREVIEW_BUTTON_SIZE, PREVIEW_BUTTON_SIZE)
		slot:SetPoint(
			"LEFT",
			mover,
			"LEFT",
			2 + ((i - 1) * (PREVIEW_BUTTON_SIZE + PREVIEW_SPACING)),
			0
		)

		local iconFrame = CreateFrame("Frame", nil, slot)
		iconFrame:SetSize(PREVIEW_ICON_SIZE, PREVIEW_ICON_SIZE)
		iconFrame:SetPoint("CENTER")

		local icon = iconFrame:CreateTexture(nil, "BACKGROUND", nil, 2)
		icon:SetAllPoints()
		local spellTexture = C_Spell and C_Spell.GetSpellTexture
			and C_Spell.GetSpellTexture(PREVIEW_TOTEMS[previewIndexes[i]])
		icon:SetTexture(spellTexture or 134400)

		local mask = iconFrame:CreateMaskTexture()
		mask:SetAllPoints()
		mask:SetAtlas("CircleMask")
		icon:AddMaskTexture(mask)

		local cooldown = CreateFrame("Cooldown", nil, iconFrame, "CooldownFrameTemplate")
		cooldown:SetAllPoints()
		cooldown:SetDrawEdge(false)
		cooldown:SetHideCountdownNumbers(true)
		cooldown:SetReverse(true)
		if not NS.AddonEditMode then CooldownFrame_Set(cooldown, GetTime() - (i * 2), 18 + (i * 5), true) end

		local border = slot:CreateTexture(nil, "OVERLAY")
		border:SetAtlas("UI-HUD-UnitFrame-TotemFrame")
		border:SetSize(30, 30)
		border:SetPoint("CENTER", slot, "CENTER", 1, -1.5)

		local duration = slot:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
		duration:SetPoint("TOP", slot, "BOTTOM", 0, 5)
		duration:SetText(tostring(6 + (i * 4)))
		iconFrame.Texture, iconFrame.TextureMask, iconFrame.Cooldown = icon, mask, cooldown
		local chrome = CreateFrame("Frame", nil, iconFrame, "BackdropTemplate")
		chrome:SetAllPoints(iconFrame)
		chrome:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
		chrome:SetBackdropBorderColor(0, 0, 0, 1)
		slot.Icon, slot.Border, slot.Duration, slot.Chrome = iconFrame, border, duration, chrome
		mover.Previews = mover.Previews or {}
		mover.Previews[i] = slot
	end

	mover:SetScript("OnDragStart", function(self)
		if not NS.AddonEditMode and not InCombatLockdown() then
			self:StartMoving()
		end
	end)
	mover:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SaveMoverPosition()
		Feature:ApplyFramePosition()
	end)

	Feature.mover = mover
	RestoreMoverPosition(mover)
	return mover
end

function Feature:ApplyFramePosition()
	local frame = TotemFrame
	if not self._enabled or not frame then
		return
	end
	if InCombatLockdown() then
		self._pendingRefresh = true
		return
	end

	local point, relativePoint, x, y = GetSavedPosition()
	local suppressBetterBlizzFramesOffset = frame.bbfTotemHooked and true or false
	if suppressBetterBlizzFramesOffset then
		frame.bbfShifting = true
	end
	frame:ClearAllPoints()
	frame:SetPoint(point, UIParent, relativePoint, x, y)
	if suppressBetterBlizzFramesOffset then
		frame.bbfBasePoint = nil
		frame.bbfShifting = nil
	end
end

function Feature:Apply()
	local frame = TotemFrame
	if not self._enabled then
		return
	end
	if InCombatLockdown() then
		self._pendingRefresh = true
		return
	end

	if frame and self._originalIgnoreFramePositionManager == nil then
		self._originalIgnoreFramePositionManager = frame.ignoreFramePositionManager and true or false
	end

	local mover = (Editing() or not NS.AddonEditMode) and EnsureMover() or self.mover
	if frame and not self._buttonStyleHooked and type(frame.Update) == "function" then
		self._buttonStyleHooked = true
		hooksecurefunc(frame, "Update", function()
			if not Feature._enabled then return end
			-- Native buttons are acquired during combat too. Style only their
			-- unprotected icon children; moving the managed root still waits.
			if InCombatLockdown() then ApplyButtonStyles()
			elseif QueueApply then QueueApply() end
		end)
	end
	ApplyButtonStyles()
	local db = _G.BetterUIDB or NS.DB or {}
	local square = db.totemFrameStyleIcons ~= false
	for _, preview in ipairs(mover and mover.Previews or {}) do
		SetSquareIcon(preview.Icon, square)
		preview.Border:SetShown(not square)
		preview.Chrome:SetShown(square)
		preview.Duration:ClearAllPoints()
		if square then
			preview.Duration:SetPoint("CENTER", preview.Icon, "CENTER", 0, 0)
			preview.Duration:SetDrawLayer("OVERLAY", 7)
			StyleDuration(preview.Duration, tonumber(db.totemFrameFontSize) or 12)
		else
			preview.Duration:SetPoint("TOP", preview, "BOTTOM", 0, 5)
			preview.Duration:SetFontObject(GameFontNormalSmall)
			preview.Duration:SetTextColor(1, 0.82, 0, 1)
		end
	end
	if mover then mover:SetShown(Editing() or (not NS.AddonEditMode and db.totemFrameUnlocked == true)) end
	if frame then
		if Editing() then
			if previewAlphas[frame] == nil then previewAlphas[frame] = Public(frame:GetAlpha()) or 1 end
			frame:SetAlpha(0)
		else
			for original, alpha in pairs(previewAlphas) do original:SetAlpha(alpha); previewAlphas[original] = nil end
		end
		if frame.layoutParent and frame.layoutParent.RemoveManagedFrame then
			frame.layoutParent:RemoveManagedFrame(frame)
		end
		frame.ignoreFramePositionManager = true
		self:ApplyFramePosition()
	end
	self._pendingRefresh = false
end

function Feature:Restore()
	self:ClearEditModePreview()
	local frame = TotemFrame
	if not frame then
		if self.mover then
			self.mover:Hide()
		end
		return
	end
	if InCombatLockdown() then
		self._pendingDisable = true
		return
	end

	frame.ignoreFramePositionManager = self._originalIgnoreFramePositionManager or nil
	ApplyTooltipPolicy(false)
	for button, saved in pairs(buttonStyles) do RestoreButton(button, saved) end
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", PlayerFrame, "BOTTOMRIGHT", 0, 20)
	if frame:IsShown() and frame.layoutParent and frame.layoutParent.AddManagedFrame then
		frame.layoutParent:AddManagedFrame(frame)
	end
	if self.mover then
		self.mover:Hide()
	end

	self._originalIgnoreFramePositionManager = nil
	self._pendingDisable = false
	self._pendingRefresh = false
end

function Feature:Enable()
	self._enabled = true
	self._pendingDisable = false
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
	self:Apply()
end

function Feature:Disable()
	if not self._enabled and not self._pendingDisable then
		return
	end
	if InCombatLockdown() then
		self._pendingDisable = true
		return
	end
	self._enabled = false
	self:Restore()
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:GetEditModeFrame() return self.mover end
function Feature:SavePosition() if not InCombatLockdown() then SaveMoverPosition(); self:ApplyFramePosition() end end
function Feature:RestorePosition()
	if InCombatLockdown() then self._pendingRefresh = true; return end
	if self.mover then RestoreMoverPosition(self.mover) end
	self:ApplyFramePosition()
end
function Feature:RefreshSettings()
	if (NS.DB or BetterUIDB or {}).enableTotemFrame then self:Enable() else self:Disable() end
end
function Feature:ClearEditModePreview()
	if self.mover then self.mover:Hide() end
	for frame, alpha in pairs(previewAlphas) do frame:SetAlpha(alpha); previewAlphas[frame] = nil end
end

QueueApply = function()
	if not Feature._enabled or Feature._applyQueued then
		return
	end

	Feature._applyQueued = true
	C_Timer.After(0, function()
		Feature._applyQueued = false
		if Feature._enabled then
			Feature:Apply()
		end
	end)
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 ~= "Blizzard_UnitFrame" then
		return
	end

	if event == "PLAYER_REGEN_ENABLED" then
		if Feature._pendingReset then Feature:ResetPosition() end
		if Feature._pendingDisable then
			Feature:Disable()
		elseif Feature._enabled and Feature._pendingRefresh then
			Feature:Apply()
		end
	elseif Feature._enabled then
		QueueApply()
	end
end)

if NS.OnSettingChanged then NS.OnSettingChanged(QueueApply) end

if EventRegistry then
	EventRegistry:RegisterCallback("EditMode.Enter", QueueApply, eventFrame)
	EventRegistry:RegisterCallback("EditMode.Exit", QueueApply, eventFrame)
end
