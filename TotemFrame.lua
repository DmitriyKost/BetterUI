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

local function SaveMoverPosition()
	local mover = Feature.mover
	if not mover then
		return
	end

	local centerX, centerY = mover:GetCenter()
	local uiCenterX, uiCenterY = UIParent:GetCenter()
	if not centerX or not centerY or not uiCenterX or not uiCenterY then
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

local function EnsureMover()
	if Feature.mover then
		return Feature.mover
	end

	local mover = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	mover:SetSize(MOVER_WIDTH, MOVER_HEIGHT)
	mover:SetFrameStrata("DIALOG")
	mover:SetClampedToScreen(true)
	mover:SetMovable(true)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	mover:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Buttons\\WHITE8X8",
		edgeSize = 1,
	})
	mover:SetBackdropColor(0.12, 0.12, 0.12, 0.7)
	mover:SetBackdropBorderColor(1, 0.82, 0, 1)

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
		CooldownFrame_Set(cooldown, GetTime() - (i * 2), 18 + (i * 5), true)

		local border = slot:CreateTexture(nil, "OVERLAY")
		border:SetAtlas("UI-HUD-UnitFrame-TotemFrame")
		border:SetSize(30, 30)
		border:SetPoint("CENTER", slot, "CENTER", 1, -1.5)

		local duration = slot:CreateFontString(nil, "BACKGROUND", "GameFontNormalSmall")
		duration:SetPoint("TOP", slot, "BOTTOM", 0, 5)
		duration:SetText(tostring(6 + (i * 4)))
	end

	mover:SetScript("OnDragStart", function(self)
		if not InCombatLockdown() then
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
	if not self._enabled or not frame then
		return
	end
	if InCombatLockdown() then
		self._pendingRefresh = true
		return
	end

	if self._originalIgnoreFramePositionManager == nil then
		self._originalIgnoreFramePositionManager = frame.ignoreFramePositionManager and true or false
	end

	local mover = EnsureMover()
	if frame.layoutParent and frame.layoutParent.RemoveManagedFrame then
		frame.layoutParent:RemoveManagedFrame(frame)
	end
	frame.ignoreFramePositionManager = true
	self:ApplyFramePosition()
	mover:SetShown((_G.BetterUIDB or {}).totemFrameUnlocked == true)
	self._pendingRefresh = false
end

function Feature:Restore()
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
end

local function QueueApply()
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
		if Feature._pendingDisable then
			Feature:Disable()
		elseif Feature._enabled and Feature._pendingRefresh then
			Feature:Apply()
		end
	elseif Feature._enabled then
		QueueApply()
	end
end)

if EventRegistry then
	EventRegistry:RegisterCallback("EditMode.Enter", QueueApply, eventFrame)
	EventRegistry:RegisterCallback("EditMode.Exit", QueueApply, eventFrame)
end
