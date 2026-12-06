-- Presentation only: never read aura identities, dispel types or durations.
local _, NS = ...
local Feature = {}
NS.Features.SquareAuraIcons = Feature
NS.AuraIconStyle = Feature
local driver = CreateFrame("Frame")
local states = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local textHooks = setmetatable({}, { __mode = "k" })
local fontFamilies = {}
local queued, pending, styling
local Queue
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Accessible(object)
	return not Secret(object) and object and not (object.IsForbidden and object:IsForbidden())
end
function Feature:IsSelected() return (NS.DB or BetterUIDB or {}).squareAuraIcons == true end
local function StyleText(text, size, owned)
	if not Accessible(text) or not text.SetFontObject then return end
	local base = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	local font = fontFamilies[size]
	if not font and base and base.GetFontObjectForAlphabet and CreateFontFamily then
		local definitions = {}
		for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
			local member = base:GetFontObjectForAlphabet(alphabet)
			if member then
				local file = member:GetFont()
				definitions[#definitions + 1] = { alphabet = alphabet, file = file, height = size, flags = "OUTLINE" }
			end
		end
		font = CreateFontFamily("BetterUIAuraFont" .. size, definitions); fontFamilies[size] = font
	end
	if font then text:SetFontObject(font)
	elseif base and base.GetFont then
		local file = base:GetFont(); text:SetFont(file, size, "OUTLINE")
	end
	text:SetTextColor(1, 1, 1, 1)
	if text.SetVertexColor then text:SetVertexColor(1, 1, 1, 1) end
	text:SetShadowOffset(0, 0)
	if not owned and not textHooks[text] then
		textHooks[text] = true
		for _, method in ipairs({ "SetTextColor", "SetVertexColor", "SetFont", "SetFontObject", "SetTextHeight" }) do
			if text[method] then
				hooksecurefunc(text, method, function()
					if Feature._enabled and not styling and Accessible(text) then
						styling = true; StyleText(text, size, true); styling = nil
					end
				end)
			end
		end
	end
end
function Feature:Style(button, icon, owned, cooldown, countText, durationText)
	if not self:IsSelected() or (InCombatLockdown() and not owned) or styling then return end
	if not Accessible(button) or not Accessible(icon) or not icon.SetTexCoord then return end
	local scale = button:GetEffectiveScale()
	if Secret(scale) or type(scale) ~= "number" or scale <= 0 then return end
	local masks = {}
	if icon.GetNumMaskTextures then
		local count = icon:GetNumMaskTextures()
		if Secret(count) or type(count) ~= "number" or count > 16 or count < 0 then return end
		for index = 1, count do
			local mask = icon:GetMaskTexture(index)
			if not Accessible(mask) then return end
			masks[#masks + 1] = mask
		end
	end
	styling = true
	for _, mask in ipairs(masks) do icon:RemoveMaskTexture(mask) end
	local crop = NS.BarAppearance and NS.BarAppearance:IconCrop() or .08
	icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	local state = states[icon]
	if not state then
		state = { edges = {} }; states[icon] = state
		for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			-- On the button's artwork layer, BELOW native OVERLAY dispel/type
			-- borders, stealable/enrage highlights, counts and cooldown text.
			local line = button:CreateTexture(nil, "ARTWORK", nil, 7)
			line:SetColorTexture(0, 0, 0, 1)
			state.edges[side] = line
			if side == "TOP" or side == "BOTTOM" then
				line:SetPoint(side .. "LEFT", icon, side .. "LEFT")
				line:SetPoint(side .. "RIGHT", icon, side .. "RIGHT")
			else
				line:SetPoint("TOP" .. side, icon, "TOP" .. side)
				line:SetPoint("BOTTOM" .. side, icon, "BOTTOM" .. side)
			end
		end
		if self._enabled and not owned then
			-- Owned secure-aura constructors run before Enable and intentionally
			-- get no hooks: after export, those regions may become forbidden.
			hooksecurefunc(icon, "SetTexCoord", function() if Feature._enabled and not styling then Queue() end end)
		end
	end
	local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
	local thickness = 4 * pixel / scale
	for side, line in pairs(state.edges) do
		if side == "TOP" or side == "BOTTOM" then line:SetHeight(thickness) else line:SetWidth(thickness) end
	end
	local enchant = button.TempEnchantBorder
	if Accessible(enchant) and enchant.IsShown then
		if not state.enchantEdges then
			local edges = {}
			state.enchantEdges = edges
			for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
				local line = button:CreateTexture(nil, "OVERLAY", nil, -1)
				line:SetColorTexture(.7, 0, 1, 1)
				edges[side] = line
				if side == "TOP" or side == "BOTTOM" then
					line:SetPoint(side .. "LEFT", icon, side .. "LEFT", -1, side == "TOP" and 1 or -1)
					line:SetPoint(side .. "RIGHT", icon, side .. "RIGHT", 1, side == "TOP" and 1 or -1)
				else
					line:SetPoint("TOP" .. side, icon, "TOP" .. side, side == "LEFT" and -1 or 1, 1)
					line:SetPoint("BOTTOM" .. side, icon, "BOTTOM" .. side, side == "LEFT" and -1 or 1, -1)
				end
			end
			local settingAlpha
			local function SyncEnchant()
				if settingAlpha or not Feature:IsSelected() or not Accessible(enchant) then return end
				settingAlpha = true
				-- The original asset's pixels are intrinsically rounded. Keep its
				-- native visibility as the signal, but never render that bitmap.
				enchant:SetAlpha(0)
				for _, line in pairs(edges) do line:SetAlphaFromBoolean(enchant:IsShown(), 1, 0) end
				settingAlpha = nil
			end
			state.syncEnchant = SyncEnchant
			if not owned then
				for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAlpha", "SetAlphaFromBoolean" }) do
					if enchant[method] then hooksecurefunc(enchant, method, SyncEnchant) end
				end
			end
		end
		for side, line in pairs(state.enchantEdges) do
			if side == "TOP" or side == "BOTTOM" then line:SetHeight(2 * pixel / scale)
			else line:SetWidth(2 * pixel / scale) end
		end
		state.syncEnchant()
	end
	StyleText(durationText or button.Duration, 12, owned)
	StyleText(countText or button.Count, 12, owned)
	cooldown = cooldown or button.Cooldown
	if Accessible(cooldown) then
		cooldown:ClearAllPoints(); cooldown:SetAllPoints(icon)
		cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8")
		cooldown:SetEdgeTexture("Interface\\Buttons\\WHITE8X8", 1, 1, 1, 0)
		cooldown:SetDrawBling(false)
	end
	styling = nil
end
local function Button(button)
	if not Accessible(button) then return end
	local icon = button.Icon or button.icon
	if Accessible(icon) and icon.SetTexCoord then Feature:Style(button, icon) end
end
local function Discover(root, depth)
	if not Accessible(root) then return end
	Button(root)
	if depth <= 0 then return end
	if root.auraFrames and not Secret(root.auraFrames) then
		for _, button in ipairs(root.auraFrames) do Button(button) end
	end
	if root.AuraFramePool and root.AuraFramePool.EnumerateActive then
		for button in root.AuraFramePool:EnumerateActive() do Button(button) end
	end
	if root.GetChildren then
		for _, child in ipairs({ root:GetChildren() }) do Discover(child, depth - 1) end
	end
end
local function Refresh()
	if not Feature._enabled then return end
	if InCombatLockdown() then pending = true; return end
	pending = nil
	for _, name in ipairs({ "BuffFrame", "DebuffFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame",
		"CompactPartyFrame", "CompactRaidFrameContainer", "BossTargetFrameContainer", "ArenaEnemyFrames" }) do
		local root = _G[name]
		if Accessible(root) then
			-- Unit-frame traversal stays restricted to aura containers/pools;
			-- never square portraits, class resources or unrelated frame icons.
			if name == "BuffFrame" or name == "DebuffFrame" then
				Discover(root, 2)
				if root.UpdateAuraButtons and not hooked[root] then
					hooked[root] = true; hooksecurefunc(root, "UpdateAuraButtons", Queue)
				end
			else
				local function Unit(unit)
					if not Accessible(unit) then return end
					local content = unit.TargetFrameContent
					local main = content and content.TargetFrameContentMain
					if main then Discover(main.Auras, 2) end
					local contextual = content and content.TargetFrameContentContextual
					if contextual then Discover(contextual.Auras, 2) end
					Discover(unit.AuraFrameContainer, 1)
					Discover(unit.Auras, 2)
					-- buffs/debuffs can be forbidden tables even on an accessible
					-- unit button. issecretvalue/type do not make them iterable.
					-- Discover accessible aura children and the public pool only.
					if unit.AuraFramePool and unit.AuraFramePool.EnumerateActive then
						for button in unit.AuraFramePool:EnumerateActive() do Button(button) end
					end
				end
				local function Units(parent, depth)
					if not Accessible(parent) then return end
					Unit(parent)
					if depth > 0 and parent.GetChildren then
						for _, child in ipairs({ parent:GetChildren() }) do Units(child, depth - 1) end
					end
				end
				Units(root, 2)
			end
		end
	end
	-- Older/public target and focus implementations expose numbered aura
	-- buttons instead of the secure contextual container. Never inspect their
	-- aura data; this is only discovery of existing accessible art regions.
	for _, prefix in ipairs({ "TargetFrame", "FocusFrame" }) do
		for index = 1, 40 do
			Button(_G[prefix .. "Buff" .. index]); Button(_G[prefix .. "Debuff" .. index])
		end
	end
end
Queue = function()
	if not Feature._enabled then return end
	if InCombatLockdown() then pending = true; return end
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = nil; Refresh() end)
end
function Feature:Enable()
	if self._enabled then Queue(); return end
	self._enabled = true
	if NS.TargetAuraStyle then NS.TargetAuraStyle:Enable() end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
		"GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "UNIT_AURA", "UI_SCALE_CHANGED" }) do driver:RegisterEvent(event) end
	Queue()
end
function Feature:Disable()
	-- Settings reload on either toggle: rebuilding native art is the only
	-- restoration path for regions transferred to secure aura ownership.
	if not self._enabled then return end
	self._enabled = false; pending = nil; driver:UnregisterAllEvents()
	if NS.TargetAuraStyle then NS.TargetAuraStyle:Disable() end
end
driver:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" and not pending then return end
	Queue()
end)
