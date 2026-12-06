local ADDON_NAME, NS = ...

NS.Features = NS.Features or {}

local Feature = {}
NS.Features.CharacterEquipmentAudit = Feature
Feature._bagButtons = setmetatable({}, { __mode = "k" })

local EQUIPMENT_SLOTS = {
	{ name = "CharacterHeadSlot", id = 1 },
	{ name = "CharacterNeckSlot", id = 2 },
	{ name = "CharacterShoulderSlot", id = 3 },
	{ name = "CharacterChestSlot", id = 5 },
	{ name = "CharacterWaistSlot", id = 6 },
	{ name = "CharacterLegsSlot", id = 7 },
	{ name = "CharacterFeetSlot", id = 8 },
	{ name = "CharacterWristSlot", id = 9 },
	{ name = "CharacterHandsSlot", id = 10 },
	{ name = "CharacterFinger0Slot", id = 11 },
	{ name = "CharacterFinger1Slot", id = 12 },
	{ name = "CharacterTrinket0Slot", id = 13 },
	{ name = "CharacterTrinket1Slot", id = 14 },
	{ name = "CharacterBackSlot", id = 15 },
	{ name = "CharacterMainHandSlot", id = 16 },
	{ name = "CharacterSecondaryHandSlot", id = 17 },
}

local EMPTY_SOCKET_TEXTURES = {
	EMPTY_SOCKET_META = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Meta",
	EMPTY_SOCKET_RED = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Red",
	EMPTY_SOCKET_YELLOW = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Yellow",
	EMPTY_SOCKET_BLUE = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Blue",
	EMPTY_SOCKET_PRISMATIC = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Prismatic",
}

local DEFAULT_EMPTY_SOCKET_TEXTURE = "Interface\\ItemSocketingFrame\\UI-EmptySocket-Prismatic"

local EventFrame = CreateFrame("Frame")
EventFrame:Hide()

local function SafeCall(func, ...)
	if type(func) ~= "function" then
		return nil
	end

	local ok, value = pcall(func, ...)
	if ok then
		return value
	end
	return nil
end

local function GetDetailedItemLevel(itemLink)
	local func = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
	local level = SafeCall(func, itemLink)
	level = tonumber(level)
	if level then
		return math.floor(level + 0.5)
	end
	return nil
end

local function IsEquippable(itemLink)
	local func = C_Item and C_Item.IsEquippableItem or IsEquippableItem
	return SafeCall(func, itemLink) == true
end

local function CreateItemLevelText(button)
	local level = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	level:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
	level:SetTextColor(1, 1, 1)
	local fontPath, fontSize = level:GetFont()
	if fontPath and fontSize then
		level:SetFont(fontPath, fontSize, "OUTLINE")
	end
	level:SetShadowOffset(0, 0)
	return level
end

local function RestoreInspectTitle()
	if not Feature._inspectTitleOverridden then
		return
	end
	Feature._inspectTitleOverridden = false
	local unit = InspectFrame and InspectFrame.unit
	if unit and UnitExists(unit) then
		InspectFrame:SetTitle(GetUnitName(unit, true))
	end
end

local function GetEquippedAverageItemLevel(unit, inspecting)
	local ok, itemLevel = pcall(function()
		if inspecting then
			return C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel(unit)
		end
		local _, equippedItemLevel = GetAverageItemLevel()
		return equippedItemLevel
	end)
	itemLevel = ok and tonumber(itemLevel) or nil
	if itemLevel and itemLevel > 0 then
		return itemLevel
	end
	return nil
end

local function SetBlizzardItemLevelColor(text)
	if GetItemLevelColor then
		text:SetTextColor(GetItemLevelColor())
	end
end

local function UpdateInspectAverageItemLevel(unit)
	if not InspectFrame then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	if not db.equipmentAuditShowAverageItemLevel then
		RestoreInspectTitle()
		return
	end

	local itemLevel = GetEquippedAverageItemLevel(unit, true)
	if not itemLevel then
		RestoreInspectTitle()
		return
	end

	local itemLevelText = ("%s %.2f"):format(ITEM_LEVEL_ABBR or "iLvl", itemLevel)
	InspectFrame:SetTitle(("%s  %s"):format(GetUnitName(unit, true), itemLevelText))
	local title = InspectFrame.GetTitleText and InspectFrame:GetTitleText()
	if title and title:IsTruncated() then
		InspectFrame:SetTitle(("%s  %s"):format(GetUnitName(unit, false), itemLevelText))
	end
	Feature._inspectTitleOverridden = true
end

local function RestoreCharacterAverageItemLevel()
	if not Feature._characterAverageOverridden then
		return
	end
	Feature._characterAverageOverridden = false
	if CharacterStatsPane and CharacterStatsPane.ItemLevelFrame and PaperDollFrame_SetItemLevel then
		PaperDollFrame_SetItemLevel(CharacterStatsPane.ItemLevelFrame, "player")
	end
end

local function UpdateCharacterAverageItemLevel()
	local db = _G.BetterUIDB or NS.DB or {}
	local frame = CharacterStatsPane and CharacterStatsPane.ItemLevelFrame
	local value = frame and frame.Value
	if
		not Feature._enabled
		or not db.equipmentAuditShowAverageItemLevel
		or not db.equipmentAuditShowCharacterFrame
	then
		RestoreCharacterAverageItemLevel()
		return
	end
	if not value then
		return
	end

	local itemLevel = GetEquippedAverageItemLevel("player", false)
	if not itemLevel then
		return
	end
	value:SetFormattedText("%.2f", itemLevel)
	SetBlizzardItemLevelColor(value)
	Feature._characterAverageOverridden = true
end

local function HasEnchant(itemLink)
	local enchantID = itemLink and itemLink:match("item:%d+:(%-?%d+)")
	enchantID = tonumber(enchantID)
	return enchantID ~= nil and enchantID > 0
end

local function GetGemItemIDs(itemLink)
	local gem1, gem2, gem3, gem4 = itemLink:match("item:[^:]*:[^:]*:([^:]*):([^:]*):([^:]*):([^:]*)")
	return {
		tonumber(gem1) or 0,
		tonumber(gem2) or 0,
		tonumber(gem3) or 0,
		tonumber(gem4) or 0,
	}
end

local function GetSocketTypes(itemLink)
	local func = C_Item and C_Item.GetItemStats or GetItemStats
	local stats = SafeCall(func, itemLink)
	if type(stats) ~= "table" then
		stats = {}
	end

	local sockets = {}
	for stat, value in pairs(stats) do
		if type(stat) == "string" and stat:find("^EMPTY_SOCKET_") then
			for _ = 1, tonumber(value) or 0 do
				sockets[#sockets + 1] = stat
			end
		end
	end

	local gemItemIDs = GetGemItemIDs(itemLink)
	for index = 1, #gemItemIDs do
		if gemItemIDs[index] > 0 then
			while #sockets < index do
				sockets[#sockets + 1] = "EMPTY_SOCKET_PRISMATIC"
			end
		end
	end
	return sockets
end

local function GetGemInfo(itemLink, index)
	local func = C_Item and C_Item.GetItemGem or GetItemGem
	if type(func) == "function" then
		local ok, _, gemLink = pcall(func, itemLink, index)
		if ok and gemLink then
			local iconFunc = C_Item and C_Item.GetItemIconByID or GetItemIcon
			return gemLink, SafeCall(iconFunc, gemLink)
		end
	end

	local gemItemID = GetGemItemIDs(itemLink)[index]
	if not gemItemID or gemItemID == 0 then
		return nil, nil
	end

	local iconFunc = C_Item and C_Item.GetItemIconByID or GetItemIcon
	return gemItemID, SafeCall(iconFunc, gemItemID)
end

local function EnsureOverlay(buttonName)
	local button = _G[buttonName]
	if not button then
		return nil
	end
	if button._buiAuditLevel then
		return button
	end

	local level = CreateItemLevelText(button)

	local enchantBorder = button:CreateTexture(nil, "OVERLAY", nil, 6)
	enchantBorder:SetSize(10, 10)
	enchantBorder:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
	enchantBorder:SetColorTexture(0, 0, 0, 1)
	enchantBorder:Hide()

	local enchantBackground = button:CreateTexture(nil, "OVERLAY", nil, 7)
	enchantBackground:SetSize(8, 8)
	enchantBackground:SetPoint("CENTER", enchantBorder)
	enchantBackground:SetColorTexture(0.05, 0.55, 0.65, 1)
	enchantBackground:Hide()

	local enchant = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	enchant:SetDrawLayer("OVERLAY", 8)
	enchant:SetPoint("CENTER", enchantBackground, "CENTER", 0, 1)
	enchant:SetText("+")
	enchant:SetTextColor(1, 1, 1)
	local enchantFontPath = enchant:GetFont()
	if enchantFontPath then
		enchant:SetFont(enchantFontPath, 8)
	end
	enchant:Hide()

	button._buiAuditLevel = level
	button._buiAuditEnchant = enchant
	button._buiAuditEnchantBorder = enchantBorder
	button._buiAuditEnchantBackground = enchantBackground
	button._buiAuditSockets = {}

	return button
end

local function HideEquipment(inspecting)
	for i = 1, #EQUIPMENT_SLOTS do
		local slot = EQUIPMENT_SLOTS[i]
		local buttonName = inspecting and slot.name:gsub("^Character", "Inspect") or slot.name
		local button = _G[buttonName]
		if button and button._buiAuditLevel then
			button._buiAuditLevel:Hide()
			button._buiAuditEnchant:Hide()
			button._buiAuditEnchantBorder:Hide()
			button._buiAuditEnchantBackground:Hide()
			for socket = 1, #button._buiAuditSockets do
				button._buiAuditSockets[socket].border:Hide()
				button._buiAuditSockets[socket].icon:Hide()
			end
		end
	end
end

local function HideOverlays()
	HideEquipment(false)
	HideEquipment(true)
	RestoreCharacterAverageItemLevel()
	RestoreInspectTitle()
end

local function UpdateBagButton(button, showItemLevel)
	if not showItemLevel and not button._buiBagItemLevel then
		return
	end

	if not button._buiBagItemLevel then
		button._buiBagItemLevel = CreateItemLevelText(button)
		button._buiBagItemLevel:SetDrawLayer("OVERLAY", 8)
		Feature._bagButtons[button] = true
	end

	if not showItemLevel then
		button._buiBagItemLevel:Hide()
		return
	end

	local itemLink = C_Container.GetContainerItemLink(button:GetBagID(), button:GetID())
	if not itemLink or not IsEquippable(itemLink) then
		button._buiBagItemLevel:Hide()
		return
	end

	local itemLevel = GetDetailedItemLevel(itemLink)
	button._buiBagItemLevel:SetText(itemLevel or "")
	button._buiBagItemLevel:SetShown(itemLevel ~= nil)
end

local function UpdateBagFrame(frame)
	if not frame or not frame.EnumerateValidItems then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	local showItemLevel = Feature._enabled and db.equipmentAuditShowBagItemLevels
	for _, button in frame:EnumerateValidItems() do
		UpdateBagButton(button, showItemLevel)
	end
end

local function UpdateVisibleBags()
	if ContainerFrameUtil_EnumerateContainerFrames then
		for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
			if frame:IsShown() then
				UpdateBagFrame(frame)
			end
		end
	end
	if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
		UpdateBagFrame(ContainerFrameCombinedBags)
	end
end

local function HideBagOverlays()
	for button in pairs(Feature._bagButtons) do
		button._buiBagItemLevel:Hide()
	end
end

local function DidVisibleBagsChange()
	local visible = Feature._visibleBagFrames or {}
	local changed = false
	for frame in pairs(visible) do
		visible[frame] = false
	end

	if ContainerFrameUtil_EnumerateContainerFrames then
		for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
			if frame:IsShown() then
				if visible[frame] == nil then
					changed = true
				end
				visible[frame] = true
			end
		end
	end
	if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
		if visible[ContainerFrameCombinedBags] == nil then
			changed = true
		end
		visible[ContainerFrameCombinedBags] = true
	end

	Feature._visibleBagFrames = visible
	for frame, shown in pairs(visible) do
		if not shown then
			visible[frame] = nil
			changed = true
		end
	end
	return changed
end

local function UpdateSlot(slot, buttonName, unit)
	local button = EnsureOverlay(buttonName)
	if not button then
		return
	end

	local itemLink = GetInventoryItemLink(unit, slot.id)
	if not itemLink then
		button._buiAuditLevel:Hide()
		button._buiAuditEnchant:Hide()
		button._buiAuditEnchantBorder:Hide()
		button._buiAuditEnchantBackground:Hide()
		for socket = 1, #button._buiAuditSockets do
			button._buiAuditSockets[socket].border:Hide()
			button._buiAuditSockets[socket].icon:Hide()
		end
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	if db.equipmentAuditShowItemLevels then
		local itemLevel = GetDetailedItemLevel(itemLink)
		button._buiAuditLevel:SetText(itemLevel or "")
		button._buiAuditLevel:SetShown(itemLevel ~= nil)
	else
		button._buiAuditLevel:Hide()
	end

	if db.equipmentAuditShowEnchants then
		local hasEnchant = HasEnchant(itemLink)
		button._buiAuditEnchant:SetShown(hasEnchant)
		button._buiAuditEnchantBorder:SetShown(hasEnchant)
		button._buiAuditEnchantBackground:SetShown(hasEnchant)
	else
		button._buiAuditEnchant:Hide()
		button._buiAuditEnchantBorder:Hide()
		button._buiAuditEnchantBackground:Hide()
	end

	local socketTypes = db.equipmentAuditShowSockets and GetSocketTypes(itemLink) or {}
	for index = 1, #socketTypes do
		local socket = button._buiAuditSockets[index]
		if not socket then
			local border = button:CreateTexture(nil, "OVERLAY", nil, 6)
			border:SetSize(9, 9)
			border:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -((index - 1) * 9), 0)
			border:SetColorTexture(0, 0, 0, 1)

			local icon = button:CreateTexture(nil, "OVERLAY", nil, 7)
			icon:SetSize(8, 8)
			icon:SetPoint("CENTER", border)
			local crop = NS.BarAppearance and NS.BarAppearance:IconCrop() or .08
			icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)

			socket = { border = border, icon = icon }
			button._buiAuditSockets[index] = socket
		end

		local gemLink, gemIcon = GetGemInfo(itemLink, index)
		if gemLink then
			socket.icon:SetTexture(gemIcon or DEFAULT_EMPTY_SOCKET_TEXTURE)
		else
			socket.icon:SetTexture(EMPTY_SOCKET_TEXTURES[socketTypes[index]] or DEFAULT_EMPTY_SOCKET_TEXTURE)
		end
		socket.border:Show()
		socket.icon:Show()
	end
	for index = #socketTypes + 1, #button._buiAuditSockets do
		button._buiAuditSockets[index].border:Hide()
		button._buiAuditSockets[index].icon:Hide()
	end

end

local function UpdateEquipment(unit, inspecting)
	for i = 1, #EQUIPMENT_SLOTS do
		local slot = EQUIPMENT_SLOTS[i]
		local buttonName = inspecting and slot.name:gsub("^Character", "Inspect") or slot.name
		UpdateSlot(slot, buttonName, unit)
	end
end

function Feature:Refresh()
	if not self._enabled then
		HideOverlays()
		HideBagOverlays()
		return
	end
	if InCombatLockdown() then
		self._pendingRefresh = true
		return
	end
	self._pendingRefresh = false
	local db = _G.BetterUIDB or NS.DB or {}
	if db.equipmentAuditShowCharacterFrame and CharacterFrame and CharacterFrame:IsShown() then
		UpdateEquipment("player", false)
		UpdateCharacterAverageItemLevel()
	else
		HideEquipment(false)
		if not db.equipmentAuditShowCharacterFrame or not db.equipmentAuditShowAverageItemLevel then
			RestoreCharacterAverageItemLevel()
		end
	end
	if db.equipmentAuditShowInspectFrame and InspectFrame and InspectFrame:IsShown() then
		local unit = InspectFrame.unit or "target"
		if UnitExists(unit) then
			UpdateEquipment(unit, true)
			UpdateInspectAverageItemLevel(unit)
		else
			HideEquipment(true)
			RestoreInspectTitle()
		end
	else
		HideEquipment(true)
		if not db.equipmentAuditShowInspectFrame or not db.equipmentAuditShowAverageItemLevel then
			RestoreInspectTitle()
		end
	end
	UpdateVisibleBags()
end

function Feature:ScheduleRefresh(delay)
	if self._refreshScheduled then
		return
	end

	self._refreshScheduled = true
	C_Timer.After(delay or 0, function()
		self._refreshScheduled = false
		self:Refresh()
	end)
end

function Feature:TryAttach()
	local attached = false
	if CharacterFrame then
		attached = true
	end
	if PaperDollFrame_SetItemLevel and not self._itemLevelHooked then
		self._itemLevelHooked = true
		hooksecurefunc("PaperDollFrame_SetItemLevel", function(statFrame, unit)
			if unit == "player" and CharacterStatsPane and statFrame == CharacterStatsPane.ItemLevelFrame then
				UpdateCharacterAverageItemLevel()
			end
		end)
	end

	if InspectFrame then
		attached = true
	end

	if ContainerFrameUtil_EnumerateContainerFrames then
		attached = true
	end

	return attached
end

function Feature:Enable()
	self._enabled = true
	EventFrame:Show()
	self._pendingDisable = false
	self._characterFrameShown = CharacterFrame and CharacterFrame:IsShown() or false
	self._inspectFrameShown = InspectFrame and InspectFrame:IsShown() or false
	self._visibleBagFrames = {}
	self:TryAttach()
	self:ScheduleRefresh()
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
	EventFrame:Hide()
	self._pendingDisable = false
	self._pendingRefresh = false
	self._characterFrameShown = false
	self._inspectFrameShown = false
	self._visibleBagFrames = nil
	HideOverlays()
	HideBagOverlays()
end

EventFrame:RegisterEvent("ADDON_LOADED")
EventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
EventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
EventFrame:RegisterEvent("PLAYER_AVG_ITEM_LEVEL_UPDATE")
EventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
EventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
EventFrame:RegisterEvent("INSPECT_READY")
EventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
EventFrame:RegisterEvent("UNIT_NAME_UPDATE")
EventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
EventFrame:RegisterEvent("ITEM_DATA_LOAD_RESULT")

EventFrame:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON_NAME
			and arg1 ~= "Blizzard_CharacterUI"
			and arg1 ~= "Blizzard_InspectUI"
			and arg1 ~= "Blizzard_UIPanels_Game"
		then
			return
		end
		if Feature._enabled then
			Feature:TryAttach()
		end
	elseif (event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player") or event == "UNIT_NAME_UPDATE" then
		local inspectUnit = InspectFrame and InspectFrame.unit
		if not inspectUnit or arg1 ~= inspectUnit then
			return
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if Feature._pendingDisable then
			Feature:Disable()
			return
		end
		if not Feature._pendingRefresh then
			return
		end
	end

	if Feature._enabled then
		Feature:ScheduleRefresh(0.1)
	end
end)

local visibilityElapsed = 0
EventFrame:SetScript("OnUpdate", function(_, elapsed)
	if not Feature._enabled then
		return
	end

	visibilityElapsed = visibilityElapsed + elapsed
	if visibilityElapsed < 0.2 then
		return
	end
	visibilityElapsed = 0

	local characterShown = CharacterFrame and CharacterFrame:IsShown() or false
	local inspectShown = InspectFrame and InspectFrame:IsShown() or false
	local bagsChanged = DidVisibleBagsChange()
	if
		characterShown == Feature._characterFrameShown
		and inspectShown == Feature._inspectFrameShown
		and not bagsChanged
	then
		return
	end

	Feature._characterFrameShown = characterShown
	Feature._inspectFrameShown = inspectShown
	Feature:ScheduleRefresh(0.1)
end)
