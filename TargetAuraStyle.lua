-- Original presentation around Blizzard's secure aura renderer. No aura reads.
local _, NS = ...
local Feature = {}
NS.TargetAuraStyle = Feature
local driver = CreateFrame("Frame")
local displays = {}
local suppressed = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local queued, pending
local Queue
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Accessible(value)
	return not Secret(value) and value and not (value.IsForbidden and value:IsForbidden())
end
local function Number(value, fallback)
	return not Secret(value) and type(value) == "number" and value == value and value > 0 and value < 10000 and value or fallback
end
local function LoadRenderer()
	if not C_AddOns or not C_AddOns.IsAddOnLoaded then return false end
	local loaded, loading = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	if loaded or loading then return true end
	return C_AddOns.LoadAddOn("Blizzard_AuraContainer") and true or false
end
local function Configuration(native)
	local result = {}
	for _, kind in ipairs({ { "buffs", "Buff", "HELPFUL", 32 }, { "debuffs", "Debuff", "HARMFUL|INCLUDE_NAME_PLATE_ONLY", 16 } }) do
		local filterMethod, countMethod = native["Get" .. kind[2] .. "FilterString"], native["GetMax" .. kind[2] .. "s"]
		local filter = filterMethod and filterMethod(native)
		local count = countMethod and countMethod(native)
		result[kind[1]] = {
			filter = not Secret(filter) and type(filter) == "string" and filter ~= "" and filter or kind[3],
			maximum = not Secret(count) and type(count) == "number" and count >= 0 and count <= 128
				and count == math.floor(count) and count or kind[4],
		}
	end
	return result
end
local function Initialize(button, harmful, size, highlightRemovable)
	-- Everything is constructed before display elements are exported. A first
	-- aura may arrive during combat; it is a new native-created custom button,
	-- not an existing protected unit/action button being rearranged.
	button:SetSize(size, size)
	button:SetHitRectInsets(0, 0, 0, 0)
	local icon = button:CreateTexture(nil, "BACKGROUND"); icon:SetAllPoints(button)
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(icon); cooldown:SetReverse(true)
	cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false); cooldown:SetHideCountdownNumbers(true)
	local textLayer = CreateFrame("Frame", nil, button)
	textLayer:SetAllPoints(button); textLayer:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local count = textLayer:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -2, 2); count:SetJustifyH("RIGHT")
	-- Use the shared font/crop builder without adding fields to the native
	-- aura button or accessing regions again after secure ownership transfer.
	NS.AuraIconStyle:Style(button, icon, true, cooldown, count)
	local registrations = {}
	if harmful then
		local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
		local scale = Number(button:GetEffectiveScale(), 1)
		for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			local edge = textLayer:CreateTexture(nil, "ARTWORK")
			edge:SetColorTexture(1, 1, 1, 1)
			if side == "TOP" or side == "BOTTOM" then
				edge:SetHeight(2 * pixel / scale)
				edge:SetPoint(side .. "LEFT", icon, side .. "LEFT")
				edge:SetPoint(side .. "RIGHT", icon, side .. "RIGHT")
			else
				edge:SetWidth(2 * pixel / scale)
				edge:SetPoint("TOP" .. side, icon, "TOP" .. side)
				edge:SetPoint("BOTTOM" .. side, icon, "BOTTOM" .. side)
			end
			registrations[#registrations + 1] = { edge, {
				style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
				showWhenHarmful = true, showWhenHelpful = false, showWithoutDispelType = true,
			} }
		end
	elseif highlightRemovable and NS.CooldownIconStyle then
		-- Reuse the shared square gold halo even when CDM square styling is
		-- off: square aura styling is independent. Export individual textures
		-- so native dispel properties own their visibility, not an aura query.
		local glow, halo, edges = NS.CooldownIconStyle:CreateGlow(button, button, 0, true)
		if glow then
			textLayer:SetFrameLevel(glow:GetFrameLevel() + 1)
			local gold = CreateColor(1, .82, .2)
			local colors = { Magic = gold, Curse = gold, Disease = gold, Poison = gold, Bleed = gold, Enrage = gold }
			for _, texture in pairs(halo) do
				texture:SetVertexColor(1, 1, 1, 1); texture:SetAlpha(.75)
				registrations[#registrations + 1] = { texture, {
					style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
					showWhenHelpful = true, showWhenHarmful = false, showWithoutDispelType = false,
					customDispelColorMap = colors,
				} }
			end
			for _, texture in pairs(edges) do
				texture:SetColorTexture(1, 1, 1, .3)
				registrations[#registrations + 1] = { texture, {
					style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
					showWhenHelpful = true, showWhenHarmful = false, showWithoutDispelType = false,
					customDispelColorMap = colors,
				} }
			end
		end
	else
		-- Native renderer chooses visibility from dispel/stealable properties;
		-- Lua never branches on an enemy aura's identity or restricted flags.
		local function Glow(options)
			local texture = textLayer:CreateTexture(nil, "ARTWORK")
			texture:SetBlendMode("ADD")
			texture:SetPoint("TOPLEFT", icon, "TOPLEFT", -3, 3)
			texture:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -3)
			options.style = Enum.CustomAuraButtonDispelTypeTextureStyle.CustomAsset
			options.showWhenHarmful, options.showWhenHelpful = false, true
			registrations[#registrations + 1] = { texture, options }
		end
		local asset = { asset = "Interface\\TargetingFrame\\UI-TargetingFrame-Stealable" }
		Glow({ stealableFilter = Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable,
			showWithoutDispelType = true, customDispelAssetMap = { Magic = asset, None = asset } })
		Glow({ showWithoutDispelType = false, customDispelAssetMap = { Enrage = asset } })
	end
	button:SetTooltipAnchorPoint("ANCHOR_BOTTOMLEFT")
	button:EnableMouse(true)
	button:SetIcon(icon)
	button:SetDurationCooldown(cooldown)
	button:SetApplicationCount(count)
	for _, entry in ipairs(registrations) do button:AddDispelTypeTexture(entry[1], entry[2]) end
end
local function IsHostile(unit)
	local attackable = UnitCanAttack and UnitCanAttack("player", unit)
	return not Secret(attackable) and attackable == true
end
local function Groups(config, hostile)
	local helpful = config.buffs.filter
	return {
		{ key = "importantBuffs", filter = helpful .. "|IMPORTANT", maximum = config.buffs.maximum,
			size = 28, enabled = hostile, highlightRemovable = true },
		{ key = "dispellableBuffs", filter = helpful .. "|DISPELLABLE|!IMPORTANT", maximum = config.buffs.maximum,
			size = 28, enabled = hostile, highlightRemovable = true },
		{ key = "buffs", filter = helpful .. (hostile and "|!IMPORTANT|!DISPELLABLE" or ""),
			maximum = config.buffs.maximum, size = 21, enabled = true },
		{ key = "debuffs", filter = config.debuffs.filter .. (hostile and "|PLAYER" or ""), maximum = config.debuffs.maximum,
			size = 21, enabled = true, harmful = true },
		{ key = "importantDebuffs", filter = config.debuffs.filter .. "|!PLAYER|IMPORTANT", maximum = config.debuffs.maximum,
			size = 21, enabled = hostile, harmful = true },
		{ key = "crowdControlDebuffs", filter = config.debuffs.filter .. "|!PLAYER|CROWD_CONTROL|!IMPORTANT", maximum = config.debuffs.maximum,
			size = 21, enabled = hostile, harmful = true },
	}
end
local function UpdateGroups(display, config, unit)
	local groups = Groups(config, IsHostile(unit))
	for index, group in ipairs(groups) do
		local previous = display.groups[index]
		if previous.filter ~= group.filter then display.container:SetAuraGroupFilterString(group.key, group.filter) end
		if previous.maximum ~= group.maximum then display.container:SetAuraGroupMaxFrameCount(group.key, group.maximum) end
		if previous.enabled ~= group.enabled then display.container:SetAuraGroupEnabled(group.key, group.enabled) end
	end
	display.groups, display.config = groups, config
end
local function Suppress(native)
	local state = suppressed[native]
	if not state then
		local alpha = native:GetAlpha()
		state = { alpha = not Secret(alpha) and type(alpha) == "number" and alpha or 1 }; suppressed[native] = state
		-- Alpha does not disable native aura-button mouse input. Preserve the
		-- renderer/layout but intercept motion over its old invisible footprint.
		-- This frame is outside all renderer-owned aura-button subtrees.
		local blocker = CreateFrame("Frame", nil, native)
		blocker:SetAllPoints(native); blocker:SetMouseMotionEnabled(true); blocker:SetMouseClickEnabled(false)
		blocker:SetScript("OnEnter", function() end)
		state.blocker = blocker
		hooksecurefunc(native, "SetAlpha", function(_, alpha)
			if state.setting or not state.active then return end
			if not Secret(alpha) and type(alpha) == "number" then state.alpha = alpha end
			state.setting = true; native:SetAlpha(0); state.setting = nil
		end)
	end
	state.active = true
	state.setting = true; native:SetAlpha(0); state.setting = nil
	state.blocker:SetFrameLevel(Number(native:GetFrameLevel(), 1) + 100)
	state.blocker:Show()
	return state.blocker:GetFrameLevel()
end
local function Refresh()
	if InCombatLockdown() then pending = true; return end
	pending = nil
	if not Feature._enabled then
		for _, display in pairs(displays) do display.container:SetEnabled(false); display.host:Hide() end
		for native, state in pairs(suppressed) do
			if state.active then state.active = false; state.blocker:Hide(); native:SetAlpha(state.alpha) end
		end
		driver:UnregisterAllEvents()
		return
	end
	if not LoadRenderer() then return end
	for _, definition in ipairs({ { "TargetFrame", "target" }, { "FocusFrame", "focus" } }) do
		local root, unit = _G[definition[1]], definition[2]
		if Accessible(root) and root.GetAuraContainer then
			local native = root:GetAuraContainer()
			if Accessible(native) then
				local config = Configuration(native)
				local display = displays[unit]
				if not display then
					local host = CreateFrame("Frame", nil, root)
					host:SetSize(1, 1); host:Hide()
					local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
					container:SetEnabled(false); container:SetPoint("TOPLEFT", host, "TOPLEFT")
					container:SetFlowLayoutAxis(AnchorUtil.FlowLayoutAxis.Horizontal)
					container:SetFlowLayoutAnchorPoint("TOPLEFT")
					container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
					container:SetFlowLayoutMaximumLineSize(122)
					local groups = Groups(config, IsHostile(unit))
					for _, group in ipairs(groups) do
						local size, harmful, highlightRemovable = group.size, group.harmful, group.highlightRemovable
						container:AddAuraGroup(group.key, group.filter, { maxFrameCount = group.maximum,
							layout = { elementWidth = size, elementHeight = size, elementSpacing = 3, lineSpacing = 3 },
								initializeFrame = function(button) Initialize(button, harmful, size, highlightRemovable) end })
						container:SetAuraGroupEnabled(group.key, group.enabled)
					end
					container:SetUnit(unit)
					display = { host = host, container = container, config = config, groups = groups, native = native }; displays[unit] = display
				end
				display.native = native
				UpdateGroups(display, config, unit)
				local anchor = NS.GetStyledUnitAuraAnchor and NS.GetStyledUnitAuraAnchor(root)
				local top = not Secret(root.buffsOnTop) and root.buffsOnTop == true
				display.host:ClearAllPoints()
				if anchor then
					display.host:SetPoint(top and "BOTTOMLEFT" or "TOPLEFT", anchor, top and "TOPLEFT" or "BOTTOMLEFT", 0, top and 6 or -32)
					display.container:SetFlowLayoutMaximumLineSize(Number(anchor:GetWidth(), 122))
				else
					local artwork = root.TargetFrameContainer and root.TargetFrameContainer.FrameTexture
					display.host:SetPoint(top and "BOTTOMLEFT" or "TOPLEFT", artwork or root, top and "TOPLEFT" or "BOTTOMLEFT", 5, top and -6 or 9)
				end
				display.container:SetFlowLayoutAnchorPoint(top and "BOTTOMLEFT" or "TOPLEFT")
				display.container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, top and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
				display.container:ClearAllPoints(); display.container:SetPoint(top and "BOTTOMLEFT" or "TOPLEFT", display.host, top and "BOTTOMLEFT" or "TOPLEFT")
				display.container:SetEnabled(true); display.host:Show()
				local blockerLevel = Suppress(native)
				-- TargetFrame's native aura container is nested under content
				-- frames. A default-level sibling under root can render visibly
				-- yet lose hit-testing to those invisible native aura buttons.
				display.host:SetFrameLevel(blockerLevel + 10)
				if not hooked[root] then
					hooked[root] = true
					for _, method in ipairs({ "ConfigureAuraContainer", "AnchorAuraContainer" }) do
						if root[method] then hooksecurefunc(root, method, function() if Feature._enabled then Queue() end end) end
					end
				end
			end
		end
	end
end
Queue = function()
	if InCombatLockdown() then pending = true; return end
	if queued then return end
	queued = true; C_Timer.After(0, function() queued = nil; Refresh() end)
end
function Feature:Enable()
	self._enabled = true
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ADDON_LOADED", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED",
		"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_FACTION", "UNIT_FLAGS" }) do driver:RegisterEvent(event) end
	Queue()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; Queue()
end
driver:SetScript("OnEvent", function(_, event, unit)
	if not Feature._enabled then if pending then Queue() end; return end
	local changedUnit
	if event == "PLAYER_TARGET_CHANGED" then changedUnit = "target"
	elseif event == "PLAYER_FOCUS_CHANGED" then changedUnit = "focus"
	elseif event == "UNIT_FACTION" or event == "UNIT_FLAGS" then
		if not Secret(unit) and unit ~= "player" and unit ~= "target" and unit ~= "focus" then return end
		changedUnit = not Secret(unit) and unit ~= "player" and unit or "both"
	end
	if changedUnit then
		-- Native container configuration, not protected geometry or aura reads.
		-- Reaction changes must work in combat too, so a friendly target never
		-- inherits large hostile-buff groups from the previous enemy.
		for token, display in pairs(displays) do
			if (changedUnit == token or changedUnit == "both") and Accessible(display.native) then
				UpdateGroups(display, Configuration(display.native), token)
				if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
					-- The token is unchanged, but now identifies a different unit.
					-- Like native TargetFrame:UpdateAuras, explicitly invalidate the
					-- renderer's old assignments even if filters/reaction are equal
					-- and the new unit sends no incremental UNIT_AURA update.
					display.container:UpdateAllAuras()
				end
			end
		end
		return
	end
	Queue()
end)
if NS.OnSettingChanged then NS.OnSettingChanged(function() if Feature._enabled then Queue() end end) end
