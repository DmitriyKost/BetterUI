local _, NS = ...

local Feature = {}
NS.Features.SocialFriends = Feature

local legacyStates = setmetatable({}, { __mode = "k" })
local socialStates = setmetatable({}, { __mode = "k" })
local iconStates = setmetatable({}, { __mode = "k" })
local iconMasks = setmetatable({}, { __mode = "k" })
local iconBorders = setmetatable({}, { __mode = "k" })
local function DB() return NS.DB or BetterUIDB or {} end

local function IsSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function GetClassColor(classFile)
	if IsSecret(classFile) or not classFile then
		return nil
	end
	if C_ClassColor and C_ClassColor.GetClassColor then
		return C_ClassColor.GetClassColor(classFile)
	end
	return RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
end

local function GetClassFileFromName(className)
	if IsSecret(className) or not className then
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
	if not IsSecret(guid) and guid then
		local _, classFile = GetPlayerInfoByGUID(guid)
		if not IsSecret(classFile) and classFile then
			return classFile
		end
	end
	return GetClassFileFromName(info and info.className)
end

local function GetGameAccountClassFile(gameAccountInfo)
	if IsSecret(gameAccountInfo) or not gameAccountInfo or IsSecret(gameAccountInfo.clientProgram)
		or gameAccountInfo.clientProgram ~= BNET_CLIENT_WOW
		or IsSecret(gameAccountInfo.isOnline) or not gameAccountInfo.isOnline
		or IsSecret(gameAccountInfo.characterName) or not gameAccountInfo.characterName then
		return nil
	end
	local classFile = gameAccountInfo.classFilename
	if not IsSecret(classFile) and classFile and classFile ~= "" then
		return classFile
	end
	local classID = gameAccountInfo.classID
	if type(classID) == "number" and not IsSecret(classID) and C_CreatureInfo and C_CreatureInfo.GetClassInfo then
		local classInfo = C_CreatureInfo.GetClassInfo(classID)
		local fallback
		if not IsSecret(classInfo) and classInfo then fallback = classInfo.classFile end
		if not IsSecret(fallback) and fallback and fallback ~= "" then
			return fallback
		end
	end
	return GetClassFileFromName(gameAccountInfo.className)
end

local function SyncIconBorder(texture)
	local border = iconBorders[texture]
	if not border then return end
	if not iconStates[texture] then border.frame:SetAlpha(0); return end
	border.frame:SetAlphaFromBoolean(texture:IsShown())
	border.ring:SetAlpha(texture:GetAlpha())
end

local function ApplyIconBorder(texture)
	local border = iconBorders[texture]
	if not border then
		local width, height = texture:GetWidth(), texture:GetHeight()
		if IsSecret(width) or IsSecret(height) or type(width) ~= "number" or type(height) ~= "number"
			or width <= 0 or height <= 0 then return end
		local frame = CreateFrame("Frame", nil, texture:GetParent())
		frame:SetAllPoints(texture); frame:EnableMouse(false)
		local ring = frame:CreateTexture(nil, "OVERLAY")
		ring:SetAtlas("voicechat-portrait-ring", false)
		-- Match Blizzard's voice portrait proportions: 31-unit ring around
		-- a 22-unit portrait. Native game-icon bounds remain untouched.
		local x, y = width * 4.5 / 22, height * 4.5 / 22
		ring:SetPoint("TOPLEFT", texture, "TOPLEFT", -x, y)
		ring:SetPoint("BOTTOMRIGHT", texture, "BOTTOMRIGHT", x, -y)
		border = { frame = frame, ring = ring }; iconBorders[texture] = border
		-- Native alpha/show changes occur after the title-icon setter, and RAF
		-- summon buttons can hide only the texture rather than its parent.
		for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAlpha" }) do
			hooksecurefunc(texture, method, function() SyncIconBorder(texture) end)
		end
	end
	SyncIconBorder(texture)
end

local function RestoreIcon(texture)
	local state = iconStates[texture]
	if not state then return end
	if iconMasks[texture] then texture:RemoveMaskTexture(iconMasks[texture]) end
	if state.atlas then texture:SetAtlas(state.atlas, false) else texture:SetTexture(state.texture) end
	texture:SetTexCoord(unpack(state.coords))
	iconStates[texture] = nil
	SyncIconBorder(texture)
end

local function StyleIcon(texture, gameAccountInfo, nativeUpdated)
	if IsSecret(texture) or not texture or (texture.IsForbidden and texture:IsForbidden()) then return end
	-- The title-icon API has just supplied fresh art; do not restore an old
	-- pooled row's snapshot over it. Manual settings refresh restores first.
	if nativeUpdated then
		if iconMasks[texture] then texture:RemoveMaskTexture(iconMasks[texture]) end
		iconStates[texture] = nil
		SyncIconBorder(texture)
	else RestoreIcon(texture) end
	if not Feature._enabled or not DB().socialFriendClassIcons then return end
	local classFile = GetGameAccountClassFile(gameAccountInfo)
	if not classFile or not GetClassColor(classFile) or not GetClassAtlas then return end
	local atlas, asset = texture:GetAtlas(), texture:GetTexture()
	local coords = { texture:GetTexCoord() }
	if IsSecret(atlas) or IsSecret(asset) then return end
	for _, value in ipairs(coords) do if IsSecret(value) then return end end
	if #coords ~= 4 and #coords ~= 8 then return end
	if not atlas and not asset then return end
	iconStates[texture] = { atlas = atlas, texture = asset, coords = coords }
	texture:SetAtlas(GetClassAtlas(classFile), false)
	local mask = iconMasks[texture]
	if not mask then
		mask = texture:GetParent():CreateMaskTexture()
		mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(texture)
		iconMasks[texture] = mask
	end
	texture:AddMaskTexture(mask)
	ApplyIconBorder(texture)
end

local function StyleRowIcon(row, nativeUpdated)
	if not row or (row.IsForbidden and row:IsForbidden()) then return end
	if row.GameIconHolder and row.GameIconHolder.Icon then
		local account = row.elementData and row.elementData.accountInfo
		StyleIcon(row.GameIconHolder.Icon, account and account.gameAccountInfo, nativeUpdated)
	elseif row.gameIcon then
		local account
		if not IsSecret(row.buttonType) and row.buttonType == _G.FRIENDS_BUTTON_TYPE_BNET
			and not IsSecret(row.id) and type(row.id) == "number" then
			account = C_BattleNet.GetFriendAccountInfo(row.id)
		end
		StyleIcon(row.gameIcon, account and account.gameAccountInfo, nativeUpdated)
	end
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
	if not DB().enableSocialFriendClassColors then return end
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
	if not DB().enableSocialFriendClassColors then return end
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
			StyleRowIcon(button, false)
			StyleLegacyButton(button, false)
		end)
	end
	local socialScrollBox = _G.SocialUIFrame and SocialUIFrame.FriendsList and SocialUIFrame.FriendsList.ScrollBox
	if socialScrollBox and socialScrollBox.ForEachFrame then
		socialScrollBox:ForEachFrame(function(card)
			StyleRowIcon(card, false)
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
	if not Feature._iconHooked and C_Texture and type(C_Texture.SetTitleIconTexture) == "function" then
		Feature._iconHooked = true
		-- Observe the actual C title-icon setter, rather than a mixin method
		-- copied before our hook. This covers existing and newly pooled rows.
		hooksecurefunc(C_Texture, "SetTitleIconTexture", function(texture)
			if not Feature._enabled or IsSecret(texture) or not texture
				or (texture.IsForbidden and texture:IsForbidden()) then return end
			local parent = texture:GetParent()
			if not parent or (parent.IsForbidden and parent:IsForbidden()) then return end
			if parent.gameIcon == texture then StyleRowIcon(parent, true); return end
			if parent.Icon ~= texture then return end
			local card = parent:GetParent()
			if card and not (card.IsForbidden and card:IsForbidden()) and card.GameIconHolder == parent then StyleRowIcon(card, true) end
		end)
	end
	InstallLegacyHook()
	InstallSocialHook()
end

function Feature:Enable()
	self._enabled = true
	if not DB().socialFriendClassIcons then for texture in pairs(iconStates) do RestoreIcon(texture) end end
	if not DB().enableSocialFriendClassColors then
		for button in pairs(legacyStates) do RestoreLegacyButton(button) end
		for card in pairs(socialStates) do RestoreSocialCard(card) end
	end
	InstallHooks()
	StyleVisibleRows()
end

function Feature:Disable()
	if not self._enabled then
		return
	end
	self._enabled = false
	for texture in pairs(iconStates) do RestoreIcon(texture) end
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
