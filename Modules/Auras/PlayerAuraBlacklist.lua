local ADDON_NAME, NS = ...

local Feature = {}
NS.Features.PlayerAuraBlacklist = Feature

local eventFrame = CreateFrame("Frame")
local attachedFrames = setmetatable({}, { __mode = "k" })
local hookedButtons = setmetatable({}, { __mode = "k" })
local hiddenButtons = setmetatable({}, { __mode = "k" })
local blockedBuffs, blockedDebuffs = {}, {}
local debuffDisplays = {}
local suppressedDebuffFrames = setmetatable({}, { __mode = "k" })
local activeDebuffDisplay
local DEBUFF_GROUP = "betterui-player-debuffs"
-- Retain the existing list as the debuff list; buffs have independent storage.
local listKeys = { buffs = "playerAuraBuffBlacklist", debuffs = "playerAuraBlacklist" }

local function IsSecret(value)
	return issecretvalue and issecretvalue(value)
end

local function ParseSpellIDs(text)
	local ids, seen = {}, {}
	for token in tostring(text or ""):gmatch("[^,%s;]+") do
		local id = tonumber(token)
		if not token:match("^%d+$") or not id or id < 1 or id > 2147483647 then
			return nil, "Use positive spell IDs separated by commas or spaces."
		end
		if not seen[id] then
			seen[id] = true
			ids[#ids + 1] = id
		end
	end
	table.sort(ids)
	return ids
end

function Feature:GetSecrecyStatus(id)
	if not C_Secrets or not C_Secrets.GetSpellAuraSecrecy or not Enum.SecrecyLevel then
		return "unknown"
	end
	local secrecy = C_Secrets.GetSpellAuraSecrecy(id)
	if IsSecret(secrecy) then
		return "unknown"
	end
	if secrecy == Enum.SecrecyLevel.NeverSecret then
		return "never"
	elseif secrecy == Enum.SecrecyLevel.AlwaysSecret then
		return "always"
	elseif secrecy == Enum.SecrecyLevel.ContextuallySecret then
		return "contextual"
	end
	return "unknown"
end

local function LoadConfiguration()
	local db = _G.BetterUIDB or NS.DB or {}
	local buffText = db.playerAuraBuffBlacklist or ""
	local debuffText = db.playerAuraBlacklist or NS.DefaultPlayerAuraBlacklist
	local buffs = db.playerAuraBlacklistBuffs ~= false
	local debuffs = db.playerAuraBlacklistDebuffs ~= false
	if Feature._buffText == buffText and Feature._debuffText == debuffText
		and Feature._buffs == buffs and Feature._debuffs == debuffs then
		return false
	end
	Feature._buffText, Feature._debuffText = buffText, debuffText
	Feature._buffs, Feature._debuffs = buffs, debuffs
	blockedBuffs, blockedDebuffs = {}, {}
	if buffs then
		for _, id in ipairs(ParseSpellIDs(buffText) or {}) do
			blockedBuffs[id] = true
		end
	end
	for _, id in ipairs(ParseSpellIDs(debuffText) or {}) do
		-- Harmful player aura identities can be hidden even if currently readable.
		-- Only stable NeverSecret IDs belong in the player-debuff blacklist.
		if debuffs and Feature:GetSecrecyStatus(id) == "never" then
			blockedDebuffs[id] = true
		end
	end
	return true
end

local function IsEditing()
	return EditModeManagerFrame and EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive()
end

local function CanChangeButton(button)
	if button.IsForbidden and button:IsForbidden() then
		return false
	end
	local protected = button:IsProtected()
	if IsSecret(protected) or (protected and InCombatLockdown()) then
		Feature._pendingRefresh = true
		return false
	end
	return true
end

local function RestoreButton(button)
	local saved = hiddenButtons[button]
	if saved and CanChangeButton(button) then
		hiddenButtons[button] = nil
		button:SetAlpha(saved.alpha)
		button:EnableMouse(saved.mouse)
	end
end

local function SuppressDebuffFrame(frame)
	local saved = suppressedDebuffFrames[frame]
	if not saved then
		saved = {}
		suppressedDebuffFrames[frame] = saved
		local function Conceal(self)
			if saved.active and not saved.setting and CanChangeButton(self) then
				saved.setting = true
				self:Hide()
				saved.setting = false
			end
		end
		hooksecurefunc(frame, "Show", function(self)
			if saved.active and not saved.setting then
				saved.shown = true
				Conceal(self)
			end
		end)
		hooksecurefunc(frame, "Hide", function()
			if saved.active and not saved.setting then
				saved.shown = false
			end
		end)
		hooksecurefunc(frame, "SetShown", function(self, shown)
			if saved.active and not saved.setting then
				saved.shown = shown
				Conceal(self)
			end
		end)
	end
	if not saved.active then
		saved.shown = frame:IsShown()
	end
	saved.active = true
	saved.setting = true
	frame:Hide()
	saved.setting = false
end

local function StopDebuffDisplay()
	if activeDebuffDisplay then
		activeDebuffDisplay.container:SetEnabled(false)
		activeDebuffDisplay.host:Hide()
		activeDebuffDisplay = nil
	end
	for frame, saved in pairs(suppressedDebuffFrames) do
		if saved.active and CanChangeButton(frame) then
			saved.active = false
			saved.setting = true
			frame:SetShown(saved.shown)
			saved.setting = false
		end
	end
end

local function GetDebuffDisplayOptions(frame)
	local native = frame.AuraContainer
	if not native then
		return nil
	end
	local horizontal, right, top = native.isHorizontal, native.addIconsToRight, native.addIconsToTop
	local stride, padding, scale = native.iconStride, native.iconPadding, native.iconScale
	local dispelIcons = native.showDispelType
	if IsSecret(horizontal) or IsSecret(right) or IsSecret(top) or IsSecret(stride)
		or IsSecret(padding) or IsSecret(scale) or IsSecret(dispelIcons)
		or type(stride) ~= "number" or stride < 1 or type(padding) ~= "number"
		or padding < 0 or (scale ~= nil and (type(scale) ~= "number" or scale <= 0)) then
		return nil
	end
	local options = {
		horizontal = horizontal, right = right, top = top,
		stride = stride, padding = padding, scale = scale or 1,
		duration = not GetCVarBool or GetCVarBool("buffDurations"),
		symbols = GetCVarBool and GetCVarBool("colorblindMode") or false,
		dispelIcons = dispelIcons == true,
	}
	options.width, options.height = horizontal and 30 or 60, horizontal and 40 or 30
	options.anchor = top and (right and "BOTTOMLEFT" or "BOTTOMRIGHT") or (right and "TOPLEFT" or "TOPRIGHT")
	if horizontal then
		options.iconPoint = top and "BOTTOM" or "TOP"
		options.durationPoint, options.durationRelativePoint = top and "BOTTOM" or "TOP", top and "TOP" or "BOTTOM"
	else
		options.iconPoint = right and "LEFT" or "RIGHT"
		options.durationPoint, options.durationRelativePoint = right and "LEFT" or "RIGHT", right and "RIGHT" or "LEFT"
	end
	-- Only finite visual variants enter the cache; stride, scale, and padding
	-- edits reuse a renderer instead of allocating another pool on each edit.
	options.key = options.iconPoint .. (horizontal and "H" or "V")
		.. (options.duration and "D" or "-") .. (options.symbols and "S" or "-")
		.. (options.dispelIcons and "I" or "-")
	return options
end

local function CreateDebuffDisplay(frame, options)
	if InCombatLockdown() then
		Feature._pendingRefresh = true
		return nil
	end
	if not C_AddOns or not C_AddOns.IsAddOnLoaded or not C_AddOns.LoadAddOn then
		return nil
	end
	if not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
		local loaded = C_AddOns.LoadAddOn("Blizzard_AuraContainer")
		if not loaded then
			return nil
		end
	end
	local level = frame:GetFrameLevel()
	if IsSecret(level) or type(level) ~= "number" then
		return nil
	end
	local host = CreateFrame("Frame", nil, frame)
	host:Hide()
	host:SetSize(1, 1)
	host:SetFrameLevel(level + 1)
	-- Keep a partial construction inert if a client-side template fails. Never
	-- repeatedly allocate failed renderers from subsequent UNIT_AURA events.
	local display = { host = host, ready = false, key = options.key }
	debuffDisplays[options.key] = display
	local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
	display.container = container
	container:SetEnabled(false)
	local maxFrameCount = frame.maxAuras or _G.DEBUFF_MAX_DISPLAY or 16
	container:AddAuraGroup(DEBUFF_GROUP, "HARMFUL", {
		templateNames = { "AuraButtonArtTemplate" },
		candidateFilters = { excludeSpellIDs = blockedDebuffs },
		maxFrameCount = maxFrameCount,
		sortMethod = AuraContainerSortMethod.AuraInstanceIDOnly,
		initializeFrame = function(button)
			button:SetSize(options.width, options.height)
			button.Icon:ClearAllPoints()
			button.Icon:SetPoint(options.iconPoint, button, options.iconPoint)
			button.Duration:ClearAllPoints()
			button.Duration:SetPoint(options.durationPoint, button.Icon, options.durationRelativePoint)
			button.TempEnchantBorder:Hide()
			button.Symbol:Hide()
			if NS.AuraIconStyle then NS.AuraIconStyle:Style(button, button.Icon, true) end
			button:SetIcon(button.Icon)
			button:SetApplicationCount(button.Count)
			if options.duration then
				button.Duration:Show()
				button:SetDurationText(button.Duration)
			end
			if options.symbols then
				button:SetDispelTypeText(button.Symbol)
			end
			button:AddDispelTypeTexture(button.DebuffBorder, {
				showWithoutDispelType = true,
				style = options.dispelIcons and Enum.CustomAuraButtonDispelTypeTextureStyle.BorderWithIcon
					or Enum.CustomAuraButtonDispelTypeTextureStyle.Border,
			})
			button:EnableMouse(true)
			button:SetTooltipAnchorPoint("ANCHOR_BOTTOMLEFT")
		end,
	})
	display.filters = blockedDebuffs
	display.ready = true
	return display
end

local function UpdateDebuffDisplayData(display, unit)
	-- These public methods delegate into Blizzard's secure container. Changing
	-- a known filter map or unit token does not require touching aura children.
	if display.filters ~= blockedDebuffs then
		display.container:SetAuraGroupCandidateFilters(DEBUFF_GROUP, { excludeSpellIDs = blockedDebuffs })
		display.filters = blockedDebuffs
	end
	if display.unit ~= unit then
		display.container:SetUnit(unit)
		display.unit = unit
	end
end

local function UpdateDebuffDisplay()
	if not Feature._enabled or not next(blockedDebuffs) or IsEditing() then
		StopDebuffDisplay()
		return
	end
	local frame = _G.DebuffFrame
	if not frame then
		return
	end
	local options = GetDebuffDisplayOptions(frame)
	if not options then
		StopDebuffDisplay()
		return
	end
	local unit = _G.PlayerFrame and PlayerFrame.unit
	if IsSecret(unit) then
		StopDebuffDisplay()
		return
	end
	unit = unit or "player"
	if InCombatLockdown() then
		Feature._pendingRefresh = true
		-- An already configured native container continues processing all aura
		-- changes in combat; only structural layout work waits for combat end.
		if activeDebuffDisplay then
			UpdateDebuffDisplayData(activeDebuffDisplay, unit)
		end
		return
	end
	local nativeFrames = { frame.AuraContainer }
	for _, anchor in ipairs(frame.PrivateAuraAnchors or {}) do
		nativeFrames[#nativeFrames + 1] = anchor
	end
	for _, native in ipairs(nativeFrames) do
		if native.IsForbidden and native:IsForbidden() then
			StopDebuffDisplay()
			return
		end
		local protected = native:IsProtected()
		if IsSecret(protected) or protected then
			StopDebuffDisplay()
			return
		end
	end
	local display = debuffDisplays[options.key] or CreateDebuffDisplay(frame, options)
	if not display or not display.ready then
		StopDebuffDisplay()
		return
	end
	if activeDebuffDisplay and activeDebuffDisplay ~= display then
		activeDebuffDisplay.container:SetEnabled(false)
		activeDebuffDisplay.host:Hide()
	end
	local container = display.container
	display.host:ClearAllPoints()
	display.host:SetPoint(options.anchor, frame.AuraContainer, options.anchor)
	display.host:SetScale(options.scale)
	container:ClearAllPoints()
	container:SetPoint(options.anchor, display.host, options.anchor)
	container:SetFlowLayoutAxis(options.horizontal and AnchorUtil.FlowLayoutAxis.Horizontal or AnchorUtil.FlowLayoutAxis.Vertical)
	container:SetFlowLayoutAnchorPoint(options.anchor)
	container:SetFlowLayoutGrowthDirection(options.right and AnchorUtil.FlowDirection.Right or AnchorUtil.FlowDirection.Left,
		options.top and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
	container:SetFlowLayoutMaximumLineSize((30 + options.padding) * options.stride - options.padding)
	container:SetAuraGroupLayout(DEBUFF_GROUP, { elementSpacing = options.padding, lineSpacing = options.padding })
	UpdateDebuffDisplayData(display, unit)
	for _, native in ipairs(nativeFrames) do
		SuppressDebuffFrame(native)
	end
	activeDebuffDisplay = display
	container:SetEnabled(true)
	display.host:Show()
end

local function CanQueryIndexedAuras()
	if not C_Secrets or not C_Secrets.ShouldAurasBeSecret then
		return false
	end
	-- RequiresUnitAuraAccess is a global gate on indexed getters. A slot may
	-- be NeverSecret while that gate still rejects every tainted indexed call.
	local restricted = C_Secrets.ShouldAurasBeSecret()
	return not IsSecret(restricted) and restricted == false
end

local function ShouldHideButton(button, harmful)
	-- Debuffs are filtered exclusively inside the native aura container.
	if harmful then
		return false
	end
	local blocked = blockedBuffs
	if not next(blocked) or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex
		or not CanQueryIndexedAuras() then
		return false
	end
	local info = button.buttonInfo
	if not info or IsSecret(info.auraType) or IsSecret(info.index) then
		return false
	end
	if info.auraType ~= "Buff" or type(info.index) ~= "number" then
		return false
	end
	local unit = button.unit
	local filter = "HELPFUL"
	if IsSecret(unit) or not C_Secrets or not C_Secrets.ShouldUnitAuraIndexBeSecret then
		return false
	end
	unit = unit or "player"
	-- Global access and this individual slot must both permit the query.
	local restricted = C_Secrets.ShouldUnitAuraIndexBeSecret(unit, info.index, filter)
	if IsSecret(restricted) or restricted ~= false then
		return false
	end
	local aura = C_UnitAuras.GetAuraDataByIndex(unit, info.index, filter)
	return aura ~= nil and not IsSecret(aura.spellId) and blocked[aura.spellId] == true
end

local function LayoutButtons(frame, buttons)
	local container = frame.AuraContainer
	if not container then
		return false
	end
	local horizontal, right, top = container.isHorizontal, container.addIconsToRight, container.addIconsToTop
	local stride, padding = container.iconStride, container.iconPadding
	if IsSecret(horizontal) or IsSecret(right) or IsSecret(top) or IsSecret(stride) or IsSecret(padding)
		or type(stride) ~= "number" or stride < 1 or type(padding) ~= "number" then
		return false
	end
	local layoutButtons = buttons
	local consolidated = frame == _G.BuffFrame and frame.ConsolidatedBuffs
	if consolidated and consolidated:IsShown() then
		layoutButtons = { consolidated }
		for _, button in ipairs(buttons) do
			layoutButtons[#layoutButtons + 1] = button
		end
	end
	for _, button in ipairs(layoutButtons) do
		if not CanChangeButton(button) then
			return false
		end
	end
	local anchor = top and (right and "BOTTOMLEFT" or "BOTTOMRIGHT") or (right and "TOPLEFT" or "TOPRIGHT")
	-- Dimensions of ordinary player aura buttons in BuffFrame's native grid.
	local width, height = horizontal and 30 or 60, horizontal and 40 or 30
	for index, button in ipairs(layoutButtons) do
		local offset = index - 1
		local along, across = offset % stride, math.floor(offset / stride)
		local column, row = horizontal and along or across, horizontal and across or along
		button:ClearAllPoints()
		button:SetPoint(anchor, container, anchor,
			column * (width + padding) * (right and 1 or -1),
			row * (height + padding) * (top and 1 or -1))
	end
	return true
end

local QueueRefresh

local function AttachFrame(frame, harmful)
	if not frame or not frame.auraFrames then
		return false
	end
	local state = attachedFrames[frame]
	local changed = not state
	if not state then
		state = { harmful = harmful }
		attachedFrames[frame] = state
	end
	local blocked = harmful and blockedDebuffs or blockedBuffs
	if next(blocked) then
		for _, button in ipairs(frame.auraFrames) do
			if not IsSecret(button.isAuraAnchor) and not button.isAuraAnchor and button.Icon and not hookedButtons[button] then
				hookedButtons[button] = true
				-- Observe only a native C texture setter, never a Blizzard Lua updater.
				hooksecurefunc(button.Icon, "SetTexture", function()
					if Feature._enabled then
						QueueRefresh()
					end
				end)
				-- Blizzard's warning fader writes button alpha from native OnUpdate.
				-- Keep filtered buttons transparent without hooking that Lua updater.
				hooksecurefunc(button, "SetAlpha", function(self, alpha)
					local saved = hiddenButtons[self]
					if not saved or saved.settingAlpha or not Feature._enabled or IsEditing() then
						return
					end
					saved.alpha = alpha
					saved.settingAlpha = true
					self:SetAlpha(0)
					saved.settingAlpha = false
				end)
			end
		end
	end
	return changed
end

local function TryAttach()
	local changed = AttachFrame(_G.BuffFrame, false)
	local consolidated = _G.BuffFrame and BuffFrame.ConsolidatedBuffs
	local tooltip = consolidated and consolidated.Tooltip
	changed = AttachFrame(tooltip and tooltip.Auras, false) or changed
	return changed
end

local function RefreshFrame(frame, state, filtering)
	local visible, native = {}, {}
	local hidden = false
	for _, button in ipairs(frame.auraFrames) do
		-- Private anchors and their descendants are never changed or queried.
		if not IsSecret(button.isAuraAnchor) and not button.isAuraAnchor then
			local valid = button.hasValidInfo
			if not IsSecret(valid) and valid then
				native[#native + 1] = button
				local hide = filtering and ShouldHideButton(button, state.harmful)
				if hide and CanChangeButton(button) then
					local mouse = button:IsMouseEnabled()
					if not IsSecret(mouse) then
						hiddenButtons[button] = hiddenButtons[button] or { alpha = button:GetAlpha(), mouse = mouse }
						local saved = hiddenButtons[button]
						saved.settingAlpha = true
						button:SetAlpha(0)
						saved.settingAlpha = false
						button:EnableMouse(false)
					end
				else
					RestoreButton(button)
				end
				if hiddenButtons[button] then
					hidden = true
				else
					visible[#visible + 1] = button
				end
			else
				RestoreButton(button)
			end
		end
	end
	if IsEditing() then
		-- Blizzard alone positions its Edit Mode examples.
		state.reflowed = nil
	elseif hidden then
		if LayoutButtons(frame, visible) then
			state.reflowed = true
		end
	elseif state.reflowed and LayoutButtons(frame, native) then
		state.reflowed = nil
	end
end

QueueRefresh = function()
	if Feature._refreshQueued then
		return
	end
	Feature._refreshQueued = true
	C_Timer.After(0, function()
		Feature._refreshQueued = false
		Feature._pendingRefresh = false
		if Feature._enabled then
			TryAttach()
		end
		local filtering = Feature._enabled and not IsEditing() and CanQueryIndexedAuras()
		for frame, state in pairs(attachedFrames) do
			RefreshFrame(frame, state, filtering)
		end
		UpdateDebuffDisplay()
	end)
end

function Feature:GetDefaultBlacklist(kind)
	return kind == "debuffs" and NS.DefaultPlayerAuraBlacklist or ""
end

function Feature:GetEntries(kind)
	local db = _G.BetterUIDB or NS.DB or {}
	local key = listKeys[kind]
	if not key then
		return {}
	end
	return ParseSpellIDs(db[key] or self:GetDefaultBlacklist(kind)) or {}
end

function Feature:SetBlacklist(kind, text)
	local key = listKeys[kind]
	if not key then
		return false, "Choose the Buffs or Debuffs blacklist."
	end
	local ids, err = ParseSpellIDs(text)
	if not ids then
		return false, err
	end
	local formatted = {}
	for index, id in ipairs(ids) do
		formatted[index] = tostring(id)
	end
	_G.BetterUIDB = _G.BetterUIDB or NS.DB or {}
	BetterUIDB[key] = table.concat(formatted, ", ")
	NS.DB = BetterUIDB
	if self._enabled then
		LoadConfiguration()
		TryAttach()
		QueueRefresh()
	end
	return true, #ids
end

function Feature:Enable()
	local changed = LoadConfiguration()
	local wasEnabled = self._enabled
	self._enabled = true
	local attached = TryAttach()
	if not wasEnabled or changed or attached then
		QueueRefresh()
	end
end

function Feature:Disable()
	if not self._enabled then
		return
	end
	self._enabled = false
	QueueRefresh()
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("CVAR_UPDATE")
eventFrame:RegisterUnitEvent("UNIT_AURA", "player", "vehicle")
EventRegistry:RegisterCallback("EditMode.Enter", function()
	if Feature._enabled then
		QueueRefresh()
	end
end, eventFrame)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	if Feature._enabled then
		QueueRefresh()
	end
end, eventFrame)
eventFrame:SetScript("OnEvent", function(_, event, addonName)
	if event == "CVAR_UPDATE" then
		if Feature._enabled and not IsSecret(addonName) and type(addonName) == "string" then
			local name = addonName:lower()
			if name == "buffdurations" or name == "colorblindmode" then
				QueueRefresh()
			end
		end
	elseif event == "UNIT_AURA" then
		if Feature._enabled then
			local unit = _G.PlayerFrame and PlayerFrame.unit
			local changedUnit = IsSecret(unit) or (activeDebuffDisplay and activeDebuffDisplay.unit ~= (unit or "player"))
			local buffsNeedRefresh = next(blockedBuffs) and (CanQueryIndexedAuras() or next(hiddenButtons))
			if buffsNeedRefresh or changedUnit or (next(blockedDebuffs) and not activeDebuffDisplay) then
				QueueRefresh()
			end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if Feature._enabled or Feature._pendingRefresh then
			QueueRefresh()
		end
	elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_DISABLED"
		or event == "ADDON_RESTRICTION_STATE_CHANGED" or event == "EDIT_MODE_LAYOUTS_UPDATED" then
		if Feature._enabled then
			-- Restriction predicates still report inactive during the synchronous
			-- activation event; QueueRefresh checks them on the next frame.
			QueueRefresh()
		end
	elseif Feature._enabled and (addonName == ADDON_NAME or addonName == "Blizzard_BuffFrame") then
		if TryAttach() then
			QueueRefresh()
		end
	end
end)
