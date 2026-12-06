local root = (arg[1] or ".") .. "/"
local function Read(path)
	local f = assert(io.open(root .. path)); local text = f:read("*a"); f:close(); return text
end
local secret = setmetatable({}, { __tostring = function() error("Formatted restricted data") end })
local objects, accounts, legacyRows, socialRows = {}, {}, {}, {}
local maskAllocations = 0
local function CreateMask()
	maskAllocations = maskAllocations + 1
	local mask = {}
	function mask:SetTexture(path) self.path = path end
	function mask:SetAllPoints(target) self.target = target end
	return mask
end
local function Texture(parent)
	local texture = { parent = parent, atlas = "native-wow", coords = { 0.1, 0.9, 0.2, 0.8 }, alpha = 0.6, shown = true, width = 32 }
	function texture:GetParent() return self.parent end
	function texture:GetWidth() return self.width end
	function texture:GetHeight() return self.width end
	function texture:GetAlpha() return self.alpha end
	function texture:SetAlpha(value) self.alpha = value end
	function texture:IsShown() return self.shown end
	function texture:Show() self.shown = true end
	function texture:Hide() self.shown = false end
	function texture:SetShown(value) self.shown = value end
	function texture:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
	function texture:IsForbidden() return self.forbidden end
	function texture:GetAtlas() return self.atlas end
	function texture:GetTexture() return self.asset end
	function texture:GetTexCoord() return unpack(self.coords) end
	function texture:SetAtlas(atlas, size) assert(atlas ~= secret and size == false); self.atlas, self.asset = atlas, nil end
	function texture:SetTexture(asset) assert(asset ~= secret); self.asset, self.atlas = asset, nil end
	function texture:SetTexCoord(...) self.coords = { ... } end
	function texture:AddMaskTexture(mask) self.mask = mask end
	function texture:RemoveMaskTexture(mask) if self.mask == mask then self.mask = nil end end
	return texture
end
local function Name(text)
	local name = { text = text, color = { 1, 0.8, 0, 1 } }
	function name:GetText() return self.text end
	function name:SetText(value) self.text = value end
	function name:GetTextColor() return unpack(self.color) end
	function name:SetTextColor(...) self.color = { ... } end
	return name
end
local function Account(class, client)
	return { gameAccountInfo = { classFilename = class, clientProgram = client or "WoW", characterName = "Friend", isOnline = true } }
end
local function Legacy(id)
	local row = { id = id, buttonType = 2, name = Name("Account |cffffffffFriend|r") }
	function row:IsForbidden() return false end
	row.CreateMaskTexture = CreateMask
	row.gameIcon = Texture(row); legacyRows[#legacyRows + 1] = row
	return row
end
local function Card(account)
	local card = { elementData = { accountInfo = account }, Name = Name("Friend") }
	function card:IsForbidden() return false end
	card.GameIconHolder = { parent = card, shown = true }
	function card.GameIconHolder:GetParent() return self.parent end
	function card.GameIconHolder:IsForbidden() return false end
	card.GameIconHolder.CreateMaskTexture = CreateMask
	card.GameIconHolder.Icon = Texture(card.GameIconHolder)
	socialRows[#socialRows + 1] = card
	return card
end
local ns = { Features = {}, DB = { enableSocialFriendClassColors = false, socialFriendClassIcons = true } }
local colors = { ROGUE = true, MAGE = true, DRUID = true, EVOKER = true }
local color = { WrapTextInColorCode = function(_, text) return "|cffffcc00" .. text .. "|r" end }
local env = setmetatable({
	BNET_CLIENT_WOW = "WoW", FRIENDS_BUTTON_TYPE_WOW = 1, FRIENDS_BUTTON_TYPE_BNET = 2,
	issecretvalue = function(value) return value == secret end,
	C_ClassColor = { GetClassColor = function(class) assert(class ~= secret); return colors[class] and color end },
	GetClassAtlas = function(class) assert(colors[class]); return "classicon-" .. class end,
	C_CreatureInfo = { GetClassInfo = function(id) assert(id ~= secret); return id == 13 and { classFile = "EVOKER" } end },
	LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue" }, LOCALIZED_CLASS_NAMES_FEMALE = { DRUID = "Druidess" },
	C_BattleNet = { GetFriendAccountInfo = function(id) assert(id ~= secret); return accounts[id] end },
	C_Texture = { SetTitleIconTexture = function(texture, client)
		texture.atlas, texture.asset, texture.coords = "native-" .. client, nil, { 0.1, 0.9, 0.2, 0.8 }
	end },
	BNet_GetBNetAccountName = function() return "Account" end,
	FriendsListUtil = { GetFormattedCharacterName = function() return "Friend" end },
	C_Timer = { After = function(_, fn) fn() end },
	CreateFrame = function(_, _, parent)
		local frame = { parent = parent }; objects[#objects + 1] = frame
		function frame:RegisterEvent() end
		function frame:SetScript(_, fn) self.event = fn end
		function frame:SetAllPoints(target) self.target = target end
		function frame:EnableMouse(value) self.mouse = value end
		function frame:SetAlpha(value) self.alpha = value end
		function frame:SetAlphaFromBoolean(value) self.alpha = value and 1 or 0 end
		function frame:CreateTexture() self.ring = Texture(self); return self.ring end
		return frame
	end,
	FriendsFrame_UpdateFriendButton = function(row)
		local game = accounts[row.id].gameAccountInfo
		if game.isOnline then
			-- References env at call time, like native callers using C_Texture.
			_G.__socialTestTitleSetter(row.gameIcon, game.clientProgram)
		end
		row.gameIcon:SetShown(game.isOnline and not row.summonShown)
		row.name:SetText("Account |cffffffffFriend|r")
	end,
}, { __index = _G }); env._G = env
env.FriendsListFrame = { ScrollBox = { ForEachFrame = function(_, fn) for _, row in ipairs(legacyRows) do fn(row) end end } }
env.SocialUIFrame = { FriendsList = { ScrollBox = { ForEachFrame = function(_, fn) for _, card in ipairs(socialRows) do fn(card) end end } } }
env.hooksecurefunc = function(target, method, hook)
	if type(target) == "string" then hook, method, target = method, target, env end
	local original = assert(target[method])
	target[method] = function(...) local result = original(...); hook(...); return result end
end
-- Existing rows predate our hooks; newly initialized rows use the same C setter.
accounts[1] = Account("ROGUE")
local row, card = Legacy(1), Card(Account("MAGE"))
local loader = assert(loadstring(Read("Modules/Social/SocialFriends.lua"))); setfenv(loader, env); loader("BetterUI", ns)
local feature = ns.Features.SocialFriends
feature:Enable()
assert(row.gameIcon.atlas == "classicon-ROGUE" and card.GameIconHolder.Icon.atlas == "classicon-MAGE")
assert(row.gameIcon.mask and row.gameIcon.mask.path == "Interface\\CharacterFrame\\TempPortraitAlphaMask"
	and row.gameIcon.mask.target == row.gameIcon and card.GameIconHolder.Icon.mask,
	"Class icons are not circularly masked")
local initialMasks = maskAllocations
local function Border(texture)
	for _, object in ipairs(objects) do if object.target == texture and object.ring then return object end end
end
local legacyBorder, socialBorder = assert(Border(row.gameIcon)), assert(Border(card.GameIconHolder.Icon))
assert(legacyBorder.ring.atlas == "voicechat-portrait-ring" and legacyBorder.mouse == false
	and legacyBorder.alpha == 1 and legacyBorder.ring.alpha == 0.6, "Native portrait ring or fade synchronization missing")
local allocatedBorders = #objects
feature:Enable()
assert(maskAllocations == initialMasks, "Settings refresh reallocates circle masks")
assert(#objects == allocatedBorders, "Settings refresh reallocates portrait frames")
row.gameIcon:SetAlpha(0.4); assert(legacyBorder.ring.alpha == 0.4)
row.gameIcon:SetAlpha(0.6)
assert(row.name.text == "Account |cffffffffFriend|r" and card.Name.text == "Friend", "Icons-only preference changed text")
assert(row.gameIcon.alpha == 0.6 and row.gameIcon.width == 32, "Class replacement changed native fade/size")
-- Ensure the native fake calls the hooked C table rather than a cached function.
_G.__socialTestTitleSetter = function(...) return env.C_Texture.SetTitleIconTexture(...) end
accounts[1] = Account("DRUID"); env.FriendsFrame_UpdateFriendButton(row)
assert(row.gameIcon.atlas == "classicon-DRUID", "Pooled legacy row retained old class")
row.summonShown = true; env.FriendsFrame_UpdateFriendButton(row)
assert(not row.gameIcon.shown, "Class replacement exposed game icon over summon button")
assert(legacyBorder.alpha == 0, "Portrait ring covers the summon button after native texture hide")
accounts[1] = Account("DRUID", "D3"); env.FriendsFrame_UpdateFriendButton(row)
assert(row.gameIcon.atlas == "native-D3", "Another game's title icon was replaced")
assert(not row.gameIcon.mask, "Another game's icon retained the circle mask")
assert(legacyBorder.alpha == 0, "Another game's icon retained portrait trim")
local otherGame = Card(Account("MAGE", "D3")); env.C_Texture.SetTitleIconTexture(otherGame.GameIconHolder.Icon, "D3")
assert(otherGame.GameIconHolder.Icon.atlas == "native-D3", "Non-WoW Social card received a class icon")
card.elementData.accountInfo = Account("EVOKER"); env.C_Texture.SetTitleIconTexture(card.GameIconHolder.Icon, "WoW")
assert(card.GameIconHolder.Icon.atlas == "classicon-EVOKER", "Copied/previously-created Social card methods bypassed icon hook")
card.elementData.accountInfo = Account("MAGE"); card.elementData.accountInfo.gameAccountInfo.isOnline = false
env.C_Texture.SetTitleIconTexture(card.GameIconHolder.Icon, "WoW")
assert(card.GameIconHolder.Icon.atlas == "native-WoW")
for _, field in ipairs({ "classFilename", "characterName", "clientProgram", "isOnline" }) do
	card.elementData.accountInfo = Account("MAGE"); card.elementData.accountInfo.gameAccountInfo[field] = secret
	env.C_Texture.SetTitleIconTexture(card.GameIconHolder.Icon, "WoW")
	assert(card.GameIconHolder.Icon.atlas == "native-WoW", "Restricted class/account data replaced native icon")
end
card.elementData.accountInfo = Account(nil); card.elementData.accountInfo.gameAccountInfo.classID = 13
env.C_Texture.SetTitleIconTexture(card.GameIconHolder.Icon, "WoW")
assert(card.GameIconHolder.Icon.atlas == "classicon-EVOKER", "Class ID fallback failed")
card.elementData.accountInfo = Account(nil); card.elementData.accountInfo.gameAccountInfo.className = "Druidess"
env.C_Texture.SetTitleIconTexture(card.GameIconHolder.Icon, "WoW")
assert(card.GameIconHolder.Icon.atlas == "classicon-DRUID", "Localized class-name fallback failed")
ns.DB.socialFriendClassIcons = false; ns.DB.enableSocialFriendClassColors = true; feature:Enable()
assert(card.GameIconHolder.Icon.atlas == "native-WoW" and row.gameIcon.atlas == "native-D3", "Icon opt-out failed to restore current native art")
accounts[1] = Account("ROGUE"); row.summonShown = false; env.FriendsFrame_UpdateFriendButton(row)
assert(row.name.text == "Account |cffffcc00Friend|r", "Existing nickname/Battle.net color behavior regressed")
ns.DB.socialFriendClassIcons = true; feature:Enable()
assert(row.gameIcon.atlas == "classicon-ROGUE")
feature:Disable()
assert(row.gameIcon.atlas == "native-WoW" and row.name.text == "Account |cffffffffFriend|r")
assert(not row.gameIcon.mask and not card.GameIconHolder.Icon.mask, "Disable retained circular masking")
assert(legacyBorder.alpha == 0 and socialBorder.alpha == 0, "Disable retained portrait rings")
row.gameIcon:Show(); row.gameIcon:SetAlpha(1)
assert(legacyBorder.alpha == 0, "Late native show/alpha update revived disabled decoration")
row.gameIcon:SetAlpha(0.6)
assert(row.gameIcon.coords[1] == 0.1 and row.gameIcon.coords[4] == 0.8 and row.gameIcon.alpha == 0.6)
-- Non-atlas native assets also restore; restricted assets remain untouched.
row.gameIcon.atlas, row.gameIcon.asset = nil, 12345
feature:Enable(); assert(row.gameIcon.atlas == "classicon-ROGUE")
feature:Disable(); assert(row.gameIcon.asset == 12345 and row.gameIcon.atlas == nil)
row.gameIcon.asset = secret; feature:Enable(); assert(row.gameIcon.asset == secret and row.gameIcon.atlas == nil)
local unrelated = Texture({}); env.C_Texture.SetTitleIconTexture(unrelated, "WoW")
assert(unrelated.atlas == "native-WoW", "Unrelated game icon was styled")
local forbidden = Texture({}); forbidden.forbidden = true
function forbidden:GetParent() error("Accessed forbidden texture ancestry") end
env.C_Texture.SetTitleIconTexture(forbidden, "WoW")
feature:Disable(); _G.__socialTestTitleSetter = nil
assert(Read("Core/Core.lua"):find('ApplyFeature("SocialFriends", db.enableSocialFriendClassColors or db.socialFriendClassIcons)', 1, true))
assert(Read("Core/Settings.lua"):find('"Replace WoW game icons with class icons"', 1, true))
print("PASS social icons: existing/new pooled rows, independent name colors, native fade/size/summon visibility, game/class/online changes, restricted fallback and restoration")
