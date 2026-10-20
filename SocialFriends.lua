local _, NS = ...

local Feature = {}
NS.Features.SocialFriends = Feature

local legacyStates = setmetatable({}, { __mode = "k" })
local socialStates = setmetatable({}, { __mode = "k" })

local function IsSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function GetClassColor(classFile)
	if not classFile or IsSecret(classFile) then
		return nil
	end
	if C_ClassColor and C_ClassColor.GetClassColor then
		return C_ClassColor.GetClassColor(classFile)
	end
	return RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
end

local function GetClassFileFromName(className)
	if not className or IsSecret(className) then
		return nil
	end
	for classFile, localizedName in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do
		if localizedName == className then
			return classFile
		end
	end
	for classFile, localizedName in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do
		if localizedName == className then
			return classFile
		end
	end
end

local function GetLegacyClassFile(info)
	local guid = info and info.guid
	if guid and not IsSecret(guid) then
		local _, classFile = GetPlayerInfoByGUID(guid)
		if classFile and not IsSecret(classFile) then
			return classFile
		end
	end
	return GetClassFileFromName(info and info.className)
end

local function GetGameAccountClassFile(gameAccountInfo)
	if not gameAccountInfo or IsSecret(gameAccountInfo.isOnline) or not gameAccountInfo.isOnline
		or IsSecret(gameAccountInfo.characterName) or not gameAccountInfo.characterName then
		return nil
	end
	local classFile = gameAccountInfo.classFilename
	if classFile and classFile ~= "" and not IsSecret(classFile) then
		return classFile
	end
	local classID = gameAccountInfo.classID
	if type(classID) == "number" and not IsSecret(classID) and C_CreatureInfo and C_CreatureInfo.GetClassInfo then
		local classInfo = C_CreatureInfo.GetClassInfo(classID)
		local fallback = classInfo and classInfo.classFile
		if fallback and fallback ~= "" and not IsSecret(fallback) then
			return fallback
		end
	end
	return GetClassFileFromName(gameAccountInfo.className)
end

local function RestoreLegacyButton(button)
	local state = legacyStates[button]
	if not state or not button.name then
		return
	end
	button.name:SetText(state.text)
	button.name:SetTextColor(unpack(state.color))
	legacyStates[button] = nil
end

local function StyleLegacyButton(button, nativeUpdated)
	if not Feature._enabled or not button or not button.name then
		return
	end
	if nativeUpdated then
		legacyStates[button] = nil
	else
		RestoreLegacyButton(button)
	end
	if type(button.id) ~= "number" then
		return
	end
	local text = button.name:GetText()
	if not text or IsSecret(text) then
		return
	end
	local color, styledText
	if button.buttonType == _G.FRIENDS_BUTTON_TYPE_WOW then
		local info = C_FriendList.GetFriendInfoByIndex(button.id)
		if not info or not info.connected or IsSecret(info.name) then
			return
		end
		color = GetClassColor(GetLegacyClassFile(info))
		if color and text:sub(1, #info.name) == info.name then
			styledText = color:WrapTextInColorCode(info.name) .. text:sub(#info.name + 1)
		end
	elseif button.buttonType == _G.FRIENDS_BUTTON_TYPE_BNET then
		local accountInfo = C_BattleNet.GetFriendAccountInfo(button.id)
		local gameAccountInfo = accountInfo and accountInfo.gameAccountInfo
		if not gameAccountInfo or gameAccountInfo.clientProgram ~= BNET_CLIENT_WOW then
			return
		end
		color = GetClassColor(GetGameAccountClassFile(gameAccountInfo))
		local accountName = BNet_GetBNetAccountName(accountInfo)
		if color and accountName and not IsSecret(accountName) and text:sub(1, #accountName + 1) == accountName .. " " then
			local suffix = text:sub(#accountName + 2)
			local payload = suffix:match("^|c%x%x%x%x%x%x%x%x(.*)|r$")
			if payload then
				styledText = accountName .. " " .. color:WrapTextInColorCode(payload)
			end
		end
	end
	if not styledText then
		return
	end
	legacyStates[button] = { text = text, color = { button.name:GetTextColor() } }
	button.name:SetText(styledText)
end

local function GetSocialClassFile(card)
	local accountInfo = card.elementData and card.elementData.accountInfo
	return GetGameAccountClassFile(accountInfo and accountInfo.gameAccountInfo)
end

local function RestoreSocialCard(card)
	local state = socialStates[card]
	if not state or not card.Name then
		return
	end
	card.Name:SetText(state.text)
	card.Name:SetTextColor(unpack(state.color))
	socialStates[card] = nil
end

local function StyleSocialCard(card, nativeUpdated)
	if not Feature._enabled or not card or not card.Name then
		return
	end
	if nativeUpdated then
		socialStates[card] = nil
	else
		RestoreSocialCard(card)
	end
	local color = GetClassColor(GetSocialClassFile(card))
	if not color then
		return
	end
	local text = card.Name:GetText()
	local accountInfo = card.elementData and card.elementData.accountInfo
	local formattedName = FriendsListUtil and FriendsListUtil.GetFormattedCharacterName
		and FriendsListUtil.GetFormattedCharacterName(accountInfo)
	if not text or IsSecret(text) or not formattedName or IsSecret(formattedName) then
		return
	end
	socialStates[card] = { text = text, color = { card.Name:GetTextColor() } }
	card.Name:SetText(color:WrapTextInColorCode(formattedName))
end

local function StyleVisibleRows()
	local legacyScrollBox = _G.FriendsListFrame and FriendsListFrame.ScrollBox
	if legacyScrollBox and legacyScrollBox.ForEachFrame then
		legacyScrollBox:ForEachFrame(function(button)
			StyleLegacyButton(button, false)
		end)
	end
	local socialScrollBox = _G.SocialUIFrame and SocialUIFrame.FriendsList and SocialUIFrame.FriendsList.ScrollBox
	if socialScrollBox and socialScrollBox.ForEachFrame then
		socialScrollBox:ForEachFrame(function(card)
			StyleSocialCard(card, false)
		end)
	end
end

local function InstallLegacyHook()
	if Feature._legacyHooked or not _G.FriendsFrame_UpdateFriendButton then
		return
	end
	Feature._legacyHooked = true
	hooksecurefunc("FriendsFrame_UpdateFriendButton", function(button)
		StyleLegacyButton(button, true)
	end)
end

local function InstallSocialHook()
	local mixin = _G.FriendsListSocialCardMixin
	if Feature._socialHooked or not mixin or not mixin.RefreshFriendCharacterDataDisplayText then
		return
	end
	Feature._socialHooked = true
	hooksecurefunc(mixin, "RefreshFriendCharacterDataDisplayText", function(card)
		StyleSocialCard(card, true)
	end)
end

local function InstallHooks()
	InstallLegacyHook()
	InstallSocialHook()
end

function Feature:Enable()
	if self._enabled then
		return
	end
	self._enabled = true
	InstallHooks()
	StyleVisibleRows()
end

function Feature:Disable()
	if not self._enabled then
		return
	end
	self._enabled = false
	for button in pairs(legacyStates) do
		RestoreLegacyButton(button)
	end
	for card in pairs(socialStates) do
		RestoreSocialCard(card)
	end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, _, addonName)
	if addonName ~= "Blizzard_FriendsFrame" and addonName ~= "Blizzard_SocialUI" then
		return
	end
	InstallHooks()
	if Feature._enabled then
		C_Timer.After(0, function()
			if Feature._enabled then
				StyleVisibleRows()
			end
		end)
	end
end)
