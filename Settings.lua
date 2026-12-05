local ADDON_NAME, NS = ...

local function CreateCheckbox(parent, label, tooltip, key, y, x, onChanged)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", x or 16, y)

	cb._key = key

	local text = cb.Text or cb:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	if not cb.Text then
		cb.Text = text
		text:SetPoint("LEFT", cb, "RIGHT", 6, 0)
	end
	cb.Text:SetText(label)

	cb.tooltipText = tooltip

	cb:SetChecked(NS.DB and NS.DB[key] and true or false)

	cb:SetScript("OnClick", function(self)
		_G.BetterUIDB = _G.BetterUIDB or {}
		_G.BetterUIDB[self._key] = self:GetChecked() and true or false
		NS.DB = _G.BetterUIDB
		if onChanged then onChanged(); return end

		if NS.ApplySettings then
			NS.ApplySettings()
			if NS.FireSettingChanged then
				NS.FireSettingChanged()
			end
		end
	end)

	cb:SetScript("OnEnter", function(self)
		if not self.tooltipText then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tooltipText)
		GameTooltip:Show()
	end)

	cb:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	return cb
end

local function SetCheckboxEnabled(cb, enabled)
	if not cb then
		return
	end
	cb:SetEnabled(enabled)

	if cb.Text and cb.Text.SetTextColor then
		if enabled then
			cb.Text:SetTextColor(1, 0.82, 0)
		else
			cb.Text:SetTextColor(0.5, 0.5, 0.5)
		end
	end
end

local function SetSliderEnabled(slider, enabled)
	if not slider then
		return
	end
	if slider.SetEnabled then
		slider:SetEnabled(enabled)
	end
	if slider._valueBox then
		slider._valueBox:SetEnabled(enabled)
	end

	local function SetFS(fs)
		if not fs or not fs.SetTextColor then
			return
		end
		if enabled then
			fs:SetTextColor(1, 0.82, 0)
		else
			fs:SetTextColor(0.5, 0.5, 0.5)
		end
	end

	SetFS(slider.Text)
	SetFS(slider.Low)
	SetFS(slider.High)

	if slider.EnableMouse then
		slider:EnableMouse(enabled)
	end
end


local function AttachSliderValueBox(slider, parent, minimum, maximum, decimals)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(58, 20)
	box:SetPoint("LEFT", slider, "RIGHT", 16, 0)
	box:SetAutoFocus(false)
	box:SetJustifyH("CENTER")
	box:SetMaxLetters(8)
	box:SetNumeric(false)
	slider._valueBox = box

	decimals = math.max(0, math.floor(tonumber(decimals) or 0))

	local function FormatValue(value)
		value = tonumber(value) or minimum
		if decimals == 0 then
			return tostring(math.floor(value + 0.5))
		end
		return ("%." .. decimals .. "f"):format(value):gsub("0+$", ""):gsub("%.$", "")
	end

	local function SyncValue(value)
		if not box:HasFocus() then
			box:SetText(FormatValue(value))
		end
	end

	local function CommitValue()
		local text = box:GetText():gsub(",", ".")
		local value = tonumber(text)
		if not value then
			SyncValue(slider:GetValue())
			box:ClearFocus()
			return
		end

		value = math.max(minimum, math.min(maximum, value))
		if decimals == 0 then
			value = math.floor(value + 0.5)
		else
			local scale = 10 ^ decimals
			value = math.floor(value * scale + 0.5) / scale
		end

		slider:SetValue(value)
		box:ClearFocus()
		box:SetText(FormatValue(slider:GetValue()))
	end

	box:SetScript("OnEnterPressed", CommitValue)
	box:SetScript("OnEditFocusLost", function()
		SyncValue(slider:GetValue())
	end)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		self:SetText(FormatValue(slider:GetValue()))
	end)

	slider:HookScript("OnValueChanged", function(_, value)
		SyncValue(value)
	end)
	SyncValue(slider:GetValue())

	return box
end

local SEGMENTED_RESOURCE_OPTIONS = {
	MONK = { key = "enableChiBar", label = "Replace Chi (Windwalker)", tip = "Replaces Windwalker Chi with rectangular segments. Inactive in other Monk specializations." },
	ROGUE = { key = "enableComboPointBar", label = "Replace Combo Points", tip = "Replaces Combo Points with red segments. Empty supercharged slots have a blue outline; occupied supercharged slots fill blue." },
	DRUID = { key = "enableComboPointBar", label = "Replace Combo Points (Cat Form)", tip = "Replaces Blizzard's Cat Form Combo Points. Independent of the Balance-only continuous power bar." },
	PALADIN = { key = "enableClassResourceBar", label = "Replace Holy Power", tip = "Displays Holy Power as rectangular segments." },
	MAGE = { key = "enableClassResourceBar", label = "Replace Arcane Charges (Arcane)", tip = "Displays Arcane Charges as rectangular segments. Inactive in Fire and Frost." },
	WARLOCK = { key = "enableClassResourceBar", label = "Replace Soul Shards", tip = "Displays Soul Shards as rectangular segments, including fractional shard progress for Destruction." },
	DEATHKNIGHT = { key = "enableClassResourceBar", label = "Replace Runes", tip = "Displays six independent Rune recharge bars in Blizzard's order. Recharge animates only while needed." },
	EVOKER = { key = "enableClassResourceBar", label = "Replace Essence", tip = "Displays Essence as rectangular segments with partial recharge progress." },
	SHAMAN = { key = "enableMaelstromWeaponBar", label = "Show Maelstrom Weapon (Enhancement)", tip = "Shows Maelstrom Weapon buff stacks as rectangular segments inside the Personal Resource Display. Enhancement only; follows Blizzard's current stack limit." },
}

local function ResourceHeading(parent, title, y)
	local label = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("TOPLEFT", 20, y)
	label:SetText(title)
	return y - 24
end

local function ResourceNote(parent, text, y, height)
	local note = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 32, y)
	note:SetWidth(500)
	note:SetJustifyH("LEFT")
	note:SetText(text)
	return y - (height or 32), note
end

local function ResourceScopeNote()
	if NS.CharacterSettingsPendingRestart then return "Restart WoW to activate per-character storage." end
	return "Saved for this character."
end

local function CreateResourceSlider(parent, key, label, minimum, maximum, fallback, y, onChanged, options)
	options = options or {}
	local step, decimals = options.step or 1, options.decimals or 0
	local function Round(value)
		return math.floor(value / step + 0.5) * step
	end
	local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
	slider:SetPoint("TOPLEFT", 32, y)
	slider:SetMinMaxValues(minimum, maximum)
	slider:SetValueStep(step)
	slider:SetObeyStepOnDrag(true)
	slider:SetWidth(240)
	slider.Low:SetText(tostring(minimum))
	slider.High:SetText(tostring(maximum))
	slider._key = key
	local function SetLabel(value)
		slider.Text:SetText(label .. ": " .. (("%." .. decimals .. "f"):format(value)))
	end
	slider:SetScript("OnValueChanged", function(self, value)
		value = Round(value)
		SetLabel(value)
		if self._buiRefreshing then return end
		local db = _G.BetterUIDB or NS.DB
		if not db then return end
		db[key] = value
		if onChanged then onChanged() end
		if not options.targeted and NS.FireSettingChanged then NS.FireSettingChanged() end
	end)
	function slider:RefreshResourceValue(enabled, nativeValue)
		local db = _G.BetterUIDB or NS.DB or {}
		local value = tonumber(db[key]) or nativeValue or fallback
		value = Round(math.max(minimum, math.min(maximum, value)))
		self._buiRefreshing = true
		self:SetValue(value)
		SetLabel(value)
		self._buiRefreshing = false
		SetSliderEnabled(self, enabled)
	end
	slider:RefreshResourceValue(false)
	AttachSliderValueBox(slider, parent, minimum, maximum, decimals)
	return slider
end

local function ParseActionBarIDs(value)
	local ids = {}
	for id in tostring(value or ""):gmatch("%d+") do
		id = tonumber(id)
		if id and id >= 1 and id <= 12 then
			ids[id] = true
		end
	end
	return ids
end

local function SerializeActionBarIDs(ids)
	local values = {}
	for id = 1, 12 do
		if ids[id] then
			values[#values + 1] = id
		end
	end
	return table.concat(values, ",")
end

local function CreateActionBarCheckbox(parent, key, barID, x, y, tooltip)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", x, y)
	cb._key = key
	cb._barID = barID
	cb.tooltipText = tooltip

	local db = _G.BetterUIDB or NS.DB or {}
	cb:SetChecked(ParseActionBarIDs(db[key])[barID] and true or false)

	cb:SetScript("OnClick", function(self)
		_G.BetterUIDB = _G.BetterUIDB or {}
		local ids = ParseActionBarIDs(_G.BetterUIDB[self._key])
		ids[self._barID] = self:GetChecked() and true or nil
		_G.BetterUIDB[self._key] = SerializeActionBarIDs(ids)
		NS.DB = _G.BetterUIDB

		if NS.ApplySettings then
			NS.ApplySettings()
		end
		if NS.FireSettingChanged then
			NS.FireSettingChanged()
		end
	end)

	cb:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tooltipText)
		GameTooltip:Show()
	end)
	cb:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)

	return cb
end

local function CreateScrollableContent(panel)
	local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -8)
	scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -32, 8)

	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(math.max(1, panel:GetWidth() - 48), 1)
	scroll:SetScrollChild(content)

	panel._buiScrollFrame = scroll
	panel._buiScrollContent = content

	panel:HookScript("OnSizeChanged", function(self, width)
		if self._buiScrollContent then
			self._buiScrollContent:SetWidth(math.max(1, width - 48))
		end
	end)

	return content
end

local SECTION_HEADER_HEIGHT = 24
local SECTION_CONTENT_OFFSET = 28
local SECTION_SPACING = 8
local GROUP_HEADER_HEIGHT = 18
local function ActiveSettingsSpec()
	local index = GetSpecialization and GetSpecialization()
	if issecretvalue and issecretvalue(index) then return end
	local spec = index and GetSpecializationInfo and GetSpecializationInfo(index)
	if not (issecretvalue and issecretvalue(spec)) then return spec end
end
local SECTION_SPECS = { bladeFlurry = 260, envenom = 259, assassinationCounter = 259, brewmaster = 268 }
local LEGACY_SECTION_KEYS = {
	characterWindow = "general",
	social = "general",
}

local SETTINGS_GROUPS = {
	{
		title = "Configuration",
		sections = { "configSharing" },
	},
	{
		title = "Frames & Visuals",
		sections = { "unitFrames", "barAppearance", "editMode", "partyDefensives", "partyOffensives", "playerCastBar", "bossAbilities", "damageMeter", "objectiveTracker", "totemFrame", "chat", "whisperAlerts", "centerCross", "skyriding", "actionBars", "mouseoverFrames", "social" },
	},
	{
		title = "Combat & Tracking",
		sections = { "playerAuras", "cooldownManager", "generalUtility", "customUtility", "trackedBuffs", "dungeonPreparation", "talentReminders", "pullCountdown", "spellHistory", "mythicPlus" },
	},
	{
		title = "Personal Resources & Class Tools",
		sections = { "continuousResources", "segmentedResources", "monkCastBar", "brewmaster", "bladeFlurry", "envenom", "assassinationCounter", "rogue", "encounterPoisons", "tricksOfTheTrade" },
	},
	{
		title = "Character & Utility",
		sections = { "characterWindow", "equipmentAudit", "merchantAssistant", "talkingHead", "performance" },
	},
}

local function CreateSettingsGroupHeader(root, title)
	local header = CreateFrame("Frame", nil, root)
	header:SetHeight(GROUP_HEADER_HEIGHT)

	local label = header:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("LEFT", header, "LEFT", 12, 0)
	label:SetText(title)

	local line = header:CreateTexture(nil, "ARTWORK")
	line:SetPoint("LEFT", label, "RIGHT", 10, 0)
	line:SetPoint("RIGHT", header, "RIGHT", -12, 0)
	line:SetHeight(1)
	line:SetColorTexture(1, 0.82, 0, 0.18)

	return header
end

local function BuildSettingsLayout(panel, root)
	local sectionsByKey = {}
	for _, section in ipairs(panel._buiSections) do
		sectionsByKey[section.key] = section
	end

	local entries = {}
	for groupIndex, definition in ipairs(SETTINGS_GROUPS) do
		local header = CreateSettingsGroupHeader(root, definition.title)
		header._buiSpacingBefore = groupIndex == 1 and 0 or 18
		entries[#entries + 1] = header
		for _, key in ipairs(definition.sections) do
			local section = sectionsByKey[key]
			if section then
				section._buiSpacingBefore = 4
				entries[#entries + 1] = section
			end
		end
	end
	panel._buiLayoutEntries = entries
end

local function CreateCollapsibleSection(panel, root, key, title)
	local section = CreateFrame("Frame", nil, root)
	section:SetPoint("LEFT", root, "LEFT")
	section:SetPoint("RIGHT", root, "RIGHT")

	local previous = panel._buiSections[#panel._buiSections]
	if previous then
		section:SetPoint("TOP", previous, "BOTTOM", 0, -SECTION_SPACING)
	else
		section:SetPoint("TOP", root, "TOP", 0, -60)
	end

	local header = CreateFrame("Button", nil, section)
	header:SetPoint("TOPLEFT", section, "TOPLEFT", 8, 0)
	header:SetPoint("TOPRIGHT", section, "TOPRIGHT", -8, 0)
	header:SetHeight(SECTION_HEADER_HEIGHT)

	local background = header:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.08, 0.08, 0.08, 0.7)

	local highlight = header:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 0.82, 0, 0.08)

	local indicator = header:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	indicator:SetPoint("LEFT", header, "LEFT", 8, 0)
	indicator:SetWidth(10)
	indicator:SetJustifyH("CENTER")

	local label = header:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	label:SetPoint("LEFT", indicator, "RIGHT", 7, 0)
	label:SetText(title)

	local content = CreateFrame("Frame", nil, section)
	content:SetPoint("TOPLEFT", section, "TOPLEFT", 0, -SECTION_CONTENT_OFFSET)
	content:SetPoint("TOPRIGHT", section, "TOPRIGHT", 0, -SECTION_CONTENT_OFFSET)

	section.Content = content
	section.Header = header
	section.Label = label
	section.Indicator = indicator
	section.key = key
	section.requiredSpec = SECTION_SPECS[key]
	if key == "segmentedResources" then
		section.requiredSpec = ({ MONK = 269, MAGE = 62, SHAMAN = 263 })[UnitClassBase("player")]
	end
	section.contentHeight = 0

	function section:RefreshHeight()
		local contentHeight = self.collapsed and 0 or self.contentHeight
		self.Content:SetShown(not self.collapsed)
		self:SetHeight(SECTION_HEADER_HEIGHT + (self.collapsed and 0 or 4 + contentHeight))
		self.Indicator:SetText(self.collapsed and "+" or "-")
		if panel._buiRefreshSectionLayout then
			panel._buiRefreshSectionLayout()
		end
	end

	function section:SetContentHeight(height)
		self.contentHeight = math.max(0, height or 0)
		self.Content:SetHeight(self.contentHeight)
		self:RefreshHeight()
	end

	function section:SetCollapsed(collapsed, persist)
		self.collapsed = collapsed and true or false
		if persist then
			_G.BetterUIDB = _G.BetterUIDB or {}
			_G.BetterUIDB.settingsCollapsedSections = _G.BetterUIDB.settingsCollapsedSections or {}
			_G.BetterUIDB.settingsCollapsedSections[self.key] = self.collapsed
			NS.DB = _G.BetterUIDB
		end
		self:RefreshHeight()
	end

	function section:RefreshCollapsedState()
		local collapsed = (_G.BetterUIDB or {}).settingsCollapsedSections
		local state = type(collapsed) == "table" and collapsed[self.key] or nil
		local legacyKey = LEGACY_SECTION_KEYS[self.key]
		if state == nil and legacyKey and type(collapsed) == "table" then
			state = collapsed[legacyKey]
		end
		self:SetCollapsed(state ~= false, false)
	end

	header:SetScript("OnClick", function()
		section:SetCollapsed(not section.collapsed, true)
	end)

	panel._buiSections[#panel._buiSections + 1] = section
	section:RefreshCollapsedState()
	return section
end

local function BuildPanelUI(panel)
	local root = CreateScrollableContent(panel)

	local title = root:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(ADDON_NAME)

	local sub = root:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	sub:SetText("Personal resources and selected class/combat tools are per character; other settings are account-wide.")

	panel._buiChecks = {}
	panel._buiActionBarChecks = {}
	panel._buiSections = {}
	panel._buiFocusSection = function(key)
		if InCombatLockdown() or not panel:IsShown() then return end
		local section
		for _, candidate in ipairs(panel._buiSections) do if candidate.key == key then section = candidate; break end end
		if not section or (section.requiredSpec and section.requiredSpec ~= ActiveSettingsSpec()) then return end
		section:SetCollapsed(false, true); panel._buiRefreshSectionLayout()
		local offset, previous = 60, false
		for _, entry in ipairs(panel._buiLayoutEntries or panel._buiSections) do
			if not entry.requiredSpec or entry.requiredSpec == ActiveSettingsSpec() then
				if previous then offset = offset + (entry._buiSpacingBefore or SECTION_SPACING) end
				if entry == section then
					local scroll = panel._buiScrollFrame
					if scroll then scroll:UpdateScrollChildRect(); scroll:SetVerticalScroll(math.min(math.max(0, offset - 8), scroll:GetVerticalScrollRange())) end
					return
				end
				offset, previous = offset + entry:GetHeight(), true
			end
		end
	end
	panel._buiRefreshSectionLayout = function()
		local height = 76
		local entries = panel._buiLayoutEntries or panel._buiSections
		local previous
		for i, entry in ipairs(entries) do
			local relevant = not entry.requiredSpec or entry.requiredSpec == ActiveSettingsSpec()
			entry:SetShown(relevant)
			if relevant then
				entry:ClearAllPoints()
				entry:SetPoint("LEFT", root, "LEFT")
				entry:SetPoint("RIGHT", root, "RIGHT")
				if previous then
					local spacing = entry._buiSpacingBefore or SECTION_SPACING
					entry:SetPoint("TOP", previous, "BOTTOM", 0, -spacing)
					height = height + spacing
				else
					entry:SetPoint("TOP", root, "TOP", 0, -60)
				end
				height = height + entry:GetHeight()
				previous = entry
			end
		end
		root:SetHeight(height)

		local scroll = panel._buiScrollFrame
		if scroll then
			scroll:UpdateScrollChildRect()
			local maxScroll = scroll:GetVerticalScrollRange()
			if scroll:GetVerticalScroll() > maxScroll then
				scroll:SetVerticalScroll(maxScroll)
			end
		end
	end

	do
		local section = CreateCollapsibleSection(panel, root, "chat", "Chat")
		local content, y = section.Content, -4
		local RefreshFont, hideScrollBar
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(content, "Style chat windows",
			"Styles normal chat and character/Battle.net pop-out whispers with charcoal panels, flat tabs and BetterUI fonts. Preserves message colors, text size, routing, docking and input behavior. Turning this off reloads the UI to restore Blizzard's fonts safely.",
			"enableChatStyle", y, 16, function()
				if InCombatLockdown() then return end
				if not (NS.DB or BetterUIDB or {}).enableChatStyle and NS.Features.ChatStyle._enabled then
					-- Disabling froze the client with deep native font recursion.
					-- Avoid the live restoration path. The checkbox
					-- already saved false; rebuild the UI instead of restoring live.
					ReloadUI()
					return
				end
				NS.Features.ChatStyle:RefreshSettings()
				if RefreshFont then RefreshFont() end
			end)
		y = ResourceNote(content, "Account-wide. Supports inline and pop-out whispers automatically. Turning styling off reloads the UI. Native settings control text size/opacity; Edit Mode controls placement. Whispers are not rerouted.", y - 34, 60)
		local label = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		label:SetPoint("TOPLEFT", content, "TOPLEFT", 16, y)
		label:SetText("Font (messages, tabs and input)")
		local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		button:SetSize(280, 24)
		button:SetPoint("TOPLEFT", content, "TOPLEFT", 16, y - 20)
		RefreshFont = function()
			button:SetText(NS.Features.ChatStyle:GetFontLabel())
			button:SetEnabled((NS.DB or BetterUIDB or {}).enableChatStyle == true)
			if hideScrollBar then
				SetCheckboxEnabled(hideScrollBar, (NS.DB or BetterUIDB or {}).enableChatStyle == true)
				hideScrollBar:SetChecked((NS.DB or BetterUIDB or {}).chatHideScrollBar == true)
			end
		end
		button:SetScript("OnClick", function(self)
			MenuUtil.CreateContextMenu(self, function(_, menu)
				menu:CreateTitle("Blizzard fonts")
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_CHAT_FONT") end
				for _, choice in ipairs(NS.Features.ChatStyle:GetFontChoices()) do
					local key = choice.key
					menu:CreateRadio(choice.name, function() return NS.Features.ChatStyle:GetFontKey() == key end, function()
						(NS.DB or BetterUIDB).chatFont = key
						NS.Features.ChatStyle:RefreshSettings()
						RefreshFont()
					end)
				end
			end)
		end)
		panel._buiRefreshChatEnabledState = RefreshFont
		RefreshFont()
		y = ResourceNote(content, "Uses bundled fonts with native language fallbacks. Size is unchanged; font changes wait until combat ends. Decorative fonts may be harder to read at small sizes.", y - 52, 44)
		hideScrollBar = CreateCheckbox(content, "Hide chat scrollbar",
			"Hides scrollbar visuals in styled chat and pop-out whispers. Mouse-wheel scrolling and the jump-to-bottom button remain native. Uncheck to restore the slider for long conversations; no reload needed.",
			"chatHideScrollBar", y, 16, function() NS.Features.ChatStyle:RefreshScrollbarSettings() end)
		panel._buiChecks[#panel._buiChecks + 1] = hideScrollBar
		RefreshFont()
		y = y - 32
		section:SetContentHeight(-y + 4)
	end

	if NS.Features.CenterCross then
		local section = CreateCollapsibleSection(panel, root, "centerCross", "Center-screen cross")
		local check = CreateCheckbox(section.Content, "Show a small white cross at screen center",
			"Account-wide, off by default. Combat-only, click-through cross, 16 pixels wide and tall, with 2-pixel strokes. Melee specs turn muted red when the hostile target is outside a known melee attack's range; invalid checks stay white.",
			"enableCenterCross", -4)
		panel._buiChecks[#panel._buiChecks + 1] = check
		section:SetContentHeight(36)
	end

	if NS.Features.WhisperAlerts then
		local feature = NS.Features.WhisperAlerts
		local section = CreateCollapsibleSection(panel, root, "whisperAlerts", "Whisper notifications")
		local content, refresh = section.Content
		local function Apply()
			if InCombatLockdown() or not content:IsVisible() then return end
			feature:RefreshSettings(); if refresh then refresh() end
		end
		local enabled = CreateCheckbox(content, "Enable whisper notifications",
			"Additional sound and/or a three-second badge for incoming character and Battle.net whispers. Works independently of chat styling and fading. Never reads the sender or message, opens chat, or changes routing.",
			"enableWhisperAlerts", -4, 16, Apply)
		local sound = CreateCheckbox(content, "Play stronger whisper sound",
			"Plays the selected sound on Master, at most once every two seconds during message bursts. Existing game whisper sounds remain unchanged; Master volume and mute still apply.",
			"whisperAlertPlaySound", -38, 32, Apply)
		local visual = CreateCheckbox(content, "Show three-second whisper badge",
			"Starts above main chat even while chat is faded. Use Esc > Edit Mode to preview and move it. Hides three seconds after the latest whisper; click to dismiss early. Does not mark conversations read or open whisper windows.",
			"whisperAlertVisual", -72, 32, Apply)
		for _, check in ipairs({ enabled, sound, visual }) do panel._buiChecks[#panel._buiChecks + 1] = check end
		local choice = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		choice:SetSize(240, 26); choice:SetPoint("TOPLEFT", 16, -114)
		choice:SetScript("OnClick", function()
			if InCombatLockdown() or not content:IsVisible() then return end
			feature:StopPreview(); feature:NextSound(); refresh()
		end)
		local preview = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		preview:SetSize(110, 26); preview:SetPoint("LEFT", choice, "RIGHT", 8, 0); preview:SetText("Preview")
		preview:SetScript("OnClick", function() if not InCombatLockdown() and content:IsVisible() then feature:Preview() end end)
		content:HookScript("OnHide", function() feature:StopPreview() end)
		refresh = function()
			local db = NS.DB or BetterUIDB or {}
			SetCheckboxEnabled(sound, db.enableWhisperAlerts == true); SetCheckboxEnabled(visual, db.enableWhisperAlerts == true)
			choice:SetText("Sound: " .. feature:GetSoundLabel() .. " (next)")
		end
		panel._buiRefreshWhisperAlerts = refresh; refresh()
		section:SetContentHeight(154)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "continuousResources", "Continuous Resource Bars")
		local content = section.Content
		local y = -4
		local class = UnitClassBase("player")
		local components, textChecks = {}, {}
		local definitions = {
			{ "enablePersonalResourceBars", "Enable personal bar styling", "Styles Blizzard's Personal Resource Display (PRD) below your character. Enabling this shows the selected bars once; later visibility choices in Edit Mode are respected." },
			{ "personalResourceHealth", "Style health bar", "Class-colored health with native heal/absorb predictions. Unchecking restores Blizzard's appearance; use Edit Mode to hide the bar." },
			{ "personalResourcePower", "Style primary power bar", class == "DRUID"
				and "Styles the current primary resource, including Cat Energy, Bear Rage and Balance Astral Power. Unchecking restores Blizzard's native power bar."
				or "Styles native continuous power such as Maelstrom, Insanity, Mana or Energy. Unchecking restores native styling. Use Edit Mode to hide the bar." },
		}
		if class == "MONK" or class == "PRIEST" or class == "EVOKER" or class == "DEMONHUNTER" then
			definitions[#definitions + 1] = { "personalResourceAltPower", "Style secondary power bar", "Styles a native secondary resource when your specialization provides one: Shadow Mana, Augmentation Ebon Might, Devourer Soul Fragments or basic Stagger. Enhanced Stagger has its own controls below." }
		end
		for _, spec in ipairs(definitions) do
			local check = CreateCheckbox(content, spec[2], spec[3], spec[1], y,
				spec[1] == "enablePersonalResourceBars" and 16 or 32)
			components[spec[1]] = check
			panel._buiChecks[#panel._buiChecks + 1] = check
			check:HookScript("OnClick", function(self)
				if panel._buiRefreshPRDSizes then panel._buiRefreshPRDSizes() end
				if not self:GetChecked() then return end
				local feature = NS.Features and NS.Features.PersonalResourceBars
				if feature and feature.RequestBlizzardComponents then
					feature:RequestBlizzardComponents(self._key)
				end
			end)
			y = y - 32
		end
		local energyCheck
		do
			energyCheck = CreateCheckbox(content, "Bottom-aligned primary resource; hide duplicate player power",
				"Uses the same lower row for Energy, Fury, Rage, Focus, Mana, Astral Power and other primary resources. Follows form/spec changes and hides duplicate power on the styled Player frame. Secondary Mana remains when it is a different resource. Enable segmented resources separately; hidden PRD bars are not forced visible.",
				"personalResourceEnergyBelowSegments", y, 32)
			panel._buiChecks[#panel._buiChecks + 1] = energyCheck
			y = y - 32
		end
		local gradientCheck
		if class == "ROGUE" or class == "MONK" then
			gradientCheck = CreateCheckbox(content, "Energy Color Gradient",
				"Smoothly changes visible Energy from deep red through terracotta, orange and gold to Blizzard's Energy color at 80%. Applies to Rogue and Monk Energy, including the bottom-aligned bar. Other resources keep their native colors. Off by default; the palette is fixed.",
				"personalResourceEnergyGradient", y, 32, function()
					local feature = NS.Features.PersonalResourceBars
					if feature and feature.RefreshEnergyGradient then feature:RefreshEnergyGradient() end
				end)
			panel._buiChecks[#panel._buiChecks + 1] = gradientCheck; y = y - 32
		end
		local editModeButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		editModeButton:SetPoint("TOPLEFT", 345, -4)
		editModeButton:SetSize(150, 22)
		editModeButton:SetText("Blizzard Edit Mode")
		editModeButton:SetScript("OnClick", function()
			if InCombatLockdown() then NS.Print("Leave combat before opening Edit Mode."); return end
			if _G.EditModeManagerFrame then ShowUIPanel(EditModeManagerFrame) end
		end)
		y = ResourceNote(content, ResourceScopeNote() .. " Show/hide, combat visibility, position and scale are controlled in Blizzard Edit Mode.", y)
		if class == "DRUID" then
			y = ResourceNote(content, "PRD follows your current resource: Cat Energy, Bear Rage or Balance Astral Power. Balance can retain secondary Mana on the player frame. The bottom-aligned layout uses the same position across forms.", y, 44)
		end
		y = ResourceHeading(content, "Text", y - 4)
		for index, spec in ipairs({
			{ "personalResourceHealthShowValue", "Health: number", "personalResourceHealth" },
			{ "personalResourceHealthShowPercent", "Health: percent", "personalResourceHealth" },
			{ "personalResourcePowerShowValue", "Power: number", "personalResourcePower" },
			{ "personalResourcePowerShowPercent", "Power: percent", "personalResourcePower" },
		}) do
			local column = (index - 1) % 2
			local check = CreateCheckbox(content, spec[2], "Controls this part of Blizzard's existing PRD text. Enable Show Bar Text in Edit Mode first. Resource text choices also apply to secondary bars.", spec[1], y, 32 + column * 240)
			textChecks[#textChecks + 1] = { check = check, component = spec[3] }
			panel._buiChecks[#panel._buiChecks + 1] = check
			if column == 1 then y = y - 32 end
		end
		y = ResourceNote(content, "Requires Blizzard's Show Bar Text option. Turn off both choices to hide a bar's text.", y)
		local textOptions = {}
		local function ApplyTextOptions()
			local feature = NS.Features.PersonalResourceBars
			if feature and NS.DB.enablePersonalResourceBars then feature:Enable() end
			local energy = NS.Features.EnergyResourceLayout
			if energy and energy.RefreshText then energy:RefreshText() end
			if NS.QueuePRDEnergyLayout then NS.QueuePRDEnergyLayout() end
		end
		for _, definition in ipairs({ { "Health", "personalResourceHealth" }, { "Power", "personalResourcePower" } }) do
			local label, prefix = definition[1], definition[2]
			local slider = CreateResourceSlider(content, prefix .. "FontSize", label .. " text size", 8, 24, 12,
				y - 14, ApplyTextOptions, { targeted = true })
			y = y - 62
			local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			button:SetSize(220, 24); button:SetPoint("TOPLEFT", 16, y)
			button:SetScript("OnClick", function(self)
				if InCombatLockdown() then return end
				MenuUtil.CreateContextMenu(self, function(_, menu)
					if menu.SetTag then menu:SetTag("MENU_BETTERUI_PRD_TEXT_ALIGNMENT") end
					for _, option in ipairs({ { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" } }) do
						local value = option[1]
						menu:CreateRadio(option[2], function() return (NS.DB[prefix .. "TextAlignment"] or "RIGHT") == value end,
							function()
								if InCombatLockdown() or not content:IsVisible() then return end
								NS.DB[prefix .. "TextAlignment"] = value
								ApplyTextOptions(); panel._buiRefreshPRDSizes()
							end)
					end
				end)
			end)
			textOptions[#textOptions + 1] = { slider = slider, button = button, prefix = prefix, label = label }
			y = y - 34
		end
		y = ResourceNote(content, "Text stays inside each bar with a 4-unit inset. With value and percentage both enabled, each gets its own half of the bar; alignment applies within each half. Power also controls the shared bottom resource bar.", y, 44)
		y = ResourceHeading(content, "Size", y - 4)
		local sizeNote
		y, sizeNote = ResourceNote(content, "", y, 40)
		local sizeSliders = {}
		for _, spec in ipairs({
			{ key = "personalResourceWidth", field = "width", label = "PRD width", low = 100, high = 300, step = 1 },
			{ key = "personalResourceHealthHeight", field = "healthHeight", label = "Health height", low = 10, high = 30, step = 1 },
			{ key = "personalResourcePowerHeight", field = "powerHeight", label = "Power / secondary height", low = 10, high = 30, step = 1 },
		}) do
			local config = spec
			local slider = CreateResourceSlider(content, config.key, config.label, config.low, config.high,
				config.field == "width" and 200 or 15, y, function()
					if NS.ApplyPersonalResourceDimensions then NS.ApplyPersonalResourceDimensions() end
				end)
			sizeSliders[#sizeSliders + 1] = { slider = slider, config = config }
			y = y - 50
		end
		panel._buiRefreshPRDSizes = function()
			local current = NS.GetPersonalResourceDimensions and NS.GetPersonalResourceDimensions()
				or { width = 200, healthHeight = 15, powerHeight = 15 }
			local db = _G.BetterUIDB or NS.DB or {}
			local enabled = db.enablePersonalResourceBars == true
			local enhancedStagger = class == "MONK" and db.enableStaggerBar == true
			SetCheckboxEnabled(energyCheck, enabled and db.personalResourcePower ~= false)
			if gradientCheck then SetCheckboxEnabled(gradientCheck, enabled and db.personalResourcePower ~= false) end
			for _, entry in ipairs(textOptions) do
				local active = enabled and db[entry.prefix] ~= false
				if entry.prefix == "personalResourcePower" then
					active = enabled and (db.personalResourcePower ~= false or (components.personalResourceAltPower ~= nil
						and db.personalResourceAltPower ~= false and not enhancedStagger))
				end
				entry.slider:RefreshResourceValue(active)
				entry.button:SetEnabled(active)
				entry.button:SetText(entry.label .. " text alignment: " .. (db[entry.prefix .. "TextAlignment"] or "RIGHT"):lower())
			end
			for key, check in pairs(components) do
				if key ~= "enablePersonalResourceBars" then
					SetCheckboxEnabled(check, enabled and not (key == "personalResourceAltPower" and enhancedStagger))
				end
			end
			for _, entry in ipairs(textChecks) do
				local hasBar = db[entry.component] ~= false
				if entry.component == "personalResourcePower" then
					hasBar = hasBar or (components.personalResourceAltPower ~= nil
						and db.personalResourceAltPower ~= false and not enhancedStagger)
				end
				SetCheckboxEnabled(entry.check, enabled and hasBar)
			end
			editModeButton:SetEnabled(not InCombatLockdown())
			if not enabled then sizeNote:SetText("Enable personal bar styling above to adjust sizes. Values are saved for this character.")
			elseif not current.customLayout then sizeNote:SetText("Sizing is locked by the Blizzard preset. Save a custom layout in Edit Mode to adjust these sizes.")
			else sizeNote:SetText("Untouched sizes follow Blizzard. Changes are saved for this character. Power height includes secondary bars; Enhanced Stagger has separate sizes.") end
			for _, entry in ipairs(sizeSliders) do
				local slider, config = entry.slider, entry.config
				slider:RefreshResourceValue(enabled and current.customLayout == true, current[config.field])
			end
		end
		panel._buiRefreshPRDSizes()
		section:SetContentHeight(-y + 4)
	end

	if UnitClassBase("player") == "MONK" then
		local section = CreateCollapsibleSection(panel, root, "monkCastBar", "Monk: Resource Cast Bar")
		local content, y = section.Content, -4
		local function Apply()
			local feature = NS.Features.PlayerCastBar
			if feature and feature.RefreshSettings then feature:RefreshSettings() end
			if NS.RefreshMonkResourceLayout then NS.RefreshMonkResourceLayout() end
			if panel._buiRefreshPlayerCastBarEnabledState then panel._buiRefreshPlayerCastBarEnabledState() end
			if panel._buiRefreshStaggerEnabledState then panel._buiRefreshStaggerEnabledState() end
		end
		local check = CreateCheckbox(content, "Cast bar above personal resources (all Monk specs)",
			"Moves the native player cast bar into the Blade Flurry-style resource slot, replacing its normal location. Preserves native cast/channel timing and restores its original position when disabled. Width follows Segmented Resources; changes defer in combat and Edit Mode.",
			"monkResourceCastBar", y, nil, function()
				if NS.DB.monkResourceCastBar and NS.EnsurePersonalResourceDisplay then NS.EnsurePersonalResourceDisplay({}) end
				Apply(); panel._buiRefreshMonkCastBar()
			end)
		panel._buiChecks[#panel._buiChecks + 1] = check
		y = ResourceNote(content, "Saved for this character. Brewmaster/Windwalker place the cast bar above Stagger/Chi; Mistweaver places it directly above Mana without an empty resource row. The same native bar is moved, so there is no duplicate. Width follows Segmented Resources. Edit Mode temporarily restores the normal position.", y - 36, 64)
		local width = CreateResourceSlider(content, "segmentedResourceBarWidth", "Width (shared with segmented resources)", 100, 400, 200, y - 14)
		y = y - 62
		local resourceHeight = CreateResourceSlider(content, "segmentedResourceBarHeight", "Chi / Stagger row height", 6, 30, 14, y - 14)
		y = y - 62
		local height = CreateResourceSlider(content, "monkResourceCastBarHeight", "Bar height", 6, 30, 10, y - 14, Apply, { targeted = true })
		y = y - 62
		local font = CreateResourceSlider(content, "monkResourceCastBarFontSize", "Cast text size", 8, 24, 12, y - 14, Apply, { targeted = true })
		panel._buiRefreshMonkCastBar = function()
			local shared = NS.IsMonkResourceLayoutSelected and NS.IsMonkResourceLayoutSelected() or NS.DB.monkResourceCastBar == true
			width:RefreshResourceValue(shared)
			resourceHeight:RefreshResourceValue(shared)
			height:RefreshResourceValue(NS.DB.monkResourceCastBar == true)
			font:RefreshResourceValue(NS.DB.monkResourceCastBar == true)
		end
		panel._buiRefreshMonkCastBar(); section:SetContentHeight(-y + 62)
	end

	if UnitClassBase("player") == "ROGUE" then
		local section = CreateCollapsibleSection(panel, root, "bladeFlurry", "Outlaw: Blade Flurry")
		local content, y = section.Content, -4
		local function Apply()
			local feature = NS.Features.BladeFlurryBar
			if feature then if NS.DB.enableBladeFlurryBar then feature:Enable() else feature:Disable() end end
		end
		local check = CreateCheckbox(content, "Show Blade Flurry duration bar", "Outlaw only. Orange remaining-duration bar directly above segmented combo points. Blizzard renders the active buff and remaining time; hidden when inactive.", "enableBladeFlurryBar", y, nil, function()
			local feature = NS.Features.BladeFlurryBar
			if NS.DB.enableBladeFlurryBar and feature then feature:RequestPrerequisites() end
			Apply(); panel._buiRefreshBladeFlurry()
		end)
		panel._buiChecks[#panel._buiChecks + 1] = check
		y = ResourceNote(content, "Saved for this character; Outlaw only. Width follows Segmented Resources. Follows PRD visibility and hides without Blade Flurry. Enabling requests the PRD master switch without revealing health or power bars.", y - 36, 48)
		local height = CreateResourceSlider(content, "bladeFlurryBarHeight", "Bar height", 6, 30, 10, y - 14, Apply, { targeted = true })
		y = y - 62
		local font = CreateResourceSlider(content, "bladeFlurryBarFontSize", "Countdown font size", 8, 24, 12, y - 14, Apply, { targeted = true })
		y = y - 62
		local alignment = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		alignment:SetSize(220, 24); alignment:SetPoint("TOPLEFT", 16, y)
		alignment:SetScript("OnClick", function(self)
			if InCombatLockdown() then return end
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_BLADE_FLURRY_ALIGNMENT") end
				for _, option in ipairs({ { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" } }) do
					local value = option[1]
					menu:CreateRadio(option[2], function() return (NS.DB.bladeFlurryBarTextAlignment or "RIGHT") == value end,
						function()
							if InCombatLockdown() or not content:IsVisible() then return end
							NS.DB.bladeFlurryBarTextAlignment = value
							Apply(); panel._buiRefreshBladeFlurry()
						end)
				end
			end)
		end)
		panel._buiRefreshBladeFlurry = function()
			height:RefreshResourceValue(NS.DB.enableBladeFlurryBar == true)
			font:RefreshResourceValue(NS.DB.enableBladeFlurryBar == true)
			alignment:SetEnabled(NS.DB.enableBladeFlurryBar == true)
			alignment:SetText("Text alignment: " .. (NS.DB.bladeFlurryBarTextAlignment or "RIGHT"):lower())
		end
		panel._buiRefreshBladeFlurry(); section:SetContentHeight(-y + 62)
	end

	if UnitClassBase("player") == "ROGUE" then
		local section = CreateCollapsibleSection(panel, root, "envenom", "Assassination: Envenom")
		local content, y = section.Content, -4
		local function Apply()
			local feature = NS.Features.EnvenomBar
			if feature then if NS.DB.enableEnvenomBar then feature:Enable() else feature:Disable() end end
		end
		local check = CreateCheckbox(content, "Show Envenom duration bar",
			"Assassination only. Remaining Envenom buff duration above segmented Combo Points, in the same position as Outlaw's Blade Flurry bar. Native aura rendering owns presence and timing; hidden when inactive.", "enableEnvenomBar", y, nil, function()
			local feature = NS.Features.EnvenomBar
			if NS.DB.enableEnvenomBar and feature then feature:RequestPrerequisites() end
			Apply(); panel._buiRefreshEnvenom()
		end)
		panel._buiChecks[#panel._buiChecks + 1] = check
		y = ResourceNote(content, "Uses Segmented Resources width. Height and text controls are independent of Blade Flurry. Edit Mode shows a static preview. Color is configurable under Bar Textures & Resource Colors.", y - 36, 44)
		local height = CreateResourceSlider(content, "envenomBarHeight", "Bar height", 6, 30, 10, y - 14, Apply, { targeted = true })
		y = y - 62
		local font = CreateResourceSlider(content, "envenomBarFontSize", "Countdown font size", 8, 24, 12, y - 14, Apply, { targeted = true })
		y = y - 62
		local alignment = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		alignment:SetSize(220, 24); alignment:SetPoint("TOPLEFT", 16, y)
		alignment:SetScript("OnClick", function(self)
			if InCombatLockdown() or not MenuUtil or not MenuUtil.CreateContextMenu then return end
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_ENVENOM_ALIGNMENT") end
				for _, option in ipairs({ { "LEFT", "Left" }, { "CENTER", "Center" }, { "RIGHT", "Right" } }) do
					local value = option[1]
					menu:CreateRadio(option[2], function() return (NS.DB.envenomBarTextAlignment or "RIGHT") == value end,
						function()
							if InCombatLockdown() or not content:IsVisible() then return end
							NS.DB.envenomBarTextAlignment = value; Apply(); panel._buiRefreshEnvenom()
						end)
				end
			end)
		end)
		panel._buiRefreshEnvenom = function()
			local enabled = NS.DB.enableEnvenomBar == true
			height:RefreshResourceValue(enabled); font:RefreshResourceValue(enabled); alignment:SetEnabled(enabled)
			alignment:SetText("Text alignment: " .. (NS.DB.envenomBarTextAlignment or "RIGHT"):lower())
		end
		panel._buiRefreshEnvenom(); section:SetContentHeight(-y + 62)
	end

	if UnitClassBase("player") == "ROGUE" then
		local section = CreateCollapsibleSection(panel, root, "assassinationCounter", "Assassination: Bleed coverage")
		local content, y = section.Content, -4
		local function Apply()
			local feature = NS.Features.AssassinationEnemyCounter
			if feature then
				if NS.DB.enableAssassinationEnemyCounter then feature:Enable() else feature:Disable() end
			end
		end
		local check = CreateCheckbox(content, "Show Garrote / Rupture CDM coverage",
			"Assassination only, in all locations. Top-centered duration and smaller bottom coverage on tracked CDM bleed icons. Green means all engaged enemies covered for that bleed; red means incomplete. Counts use a prediction model. Own modeled bleed applications also establish engagement on dummies without threat data.",
			"enableAssassinationEnemyCounter", y, nil, Apply)
		panel._buiChecks[#panel._buiChecks + 1] = check; y = y - 32
		y = ResourceNote(content, "This is a bleed predictor/model, not a conventional tracker of every server aura. Works everywhere. Predicted coverage assumes engaged enemies in Crimson Tempest range and up to two spread recipients per bleed. Restricted CP assumes a public maximum. Reloads, immunity, missed casts or lost nameplates can affect accuracy.", y - 8, 100)
		section:SetContentHeight(-y + 8)
	end

	if UnitClassBase("player") == "MONK" then
		local section = CreateCollapsibleSection(panel, root, "brewmaster", "Brewmaster: Stagger & Statue")
		local content, y = section.Content, -4
		y = ResourceNote(content, ResourceScopeNote() .. " Stagger activates in Brewmaster only and works independently of personal bar styling.", y)
		panel._buiStaggerEnable = CreateCheckbox(content, "Replace Stagger bar (Brewmaster)", "Adds uncapped Stagger percentage / pool text and severity colors, then hides the duplicate player-frame Stagger bar. The shared Monk resource layout uses Segmented Resources width/height; otherwise uses the dimensions below.", "enableStaggerBar", y)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiStaggerEnable
		y = y - 50
		y = ResourceNote(content, "With the shared Monk resource layout enabled, Stagger uses Segmented Resources width/height to match Chi. Its independent dimensions below are preserved for the standalone layout.", y, 40)

		local function CreateStaggerSlider(key, label, minimum, maximum, defaultValue)
			local slider = CreateResourceSlider(content, key, label, minimum, maximum, defaultValue, y)
			y = y - 50
			return slider
		end

		panel._buiStaggerWidth = CreateStaggerSlider("staggerBarWidth", "Enhanced Stagger width", 100, 400, 200)
		panel._buiStaggerHeight = CreateStaggerSlider("staggerBarHeight", "Enhanced Stagger height", 6, 30, 14)
		panel._buiStaggerFontSize = CreateStaggerSlider("staggerBarFontSize", "Enhanced Stagger font size", 8, 24, 12)

		panel._buiRefreshStaggerEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enableStaggerBar and true or false
			local shared = NS.IsMonkResourceLayoutSelected and NS.IsMonkResourceLayoutSelected()
			panel._buiStaggerWidth:RefreshResourceValue(enabled and not shared)
			panel._buiStaggerHeight:RefreshResourceValue(enabled and not shared)
			panel._buiStaggerFontSize:RefreshResourceValue(enabled)
			if panel._buiRefreshPRDSizes then panel._buiRefreshPRDSizes() end
		end
		panel._buiStaggerEnable:HookScript("OnClick", panel._buiRefreshStaggerEnabledState)
		panel._buiRefreshStaggerEnabledState()
		y = ResourceHeading(content, "Statue utility", y - 8)
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Enable Black Ox statue removal buttons",
			"Creates /click-safe destroytotem buttons.",
			"enableStatueKill",
			y
		)
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	local segmentedOption = SEGMENTED_RESOURCE_OPTIONS[UnitClassBase("player")]
	if segmentedOption then
		local section = CreateCollapsibleSection(panel, root, "segmentedResources", "Segmented Resources")
		local content, y = section.Content, -4
		y = ResourceNote(content, ResourceScopeNote() .. " Replaces point/shard/rune displays; independent of continuous health and power bars.", y)
		local check = CreateCheckbox(content, segmentedOption.label, segmentedOption.tip, segmentedOption.key, y,
			nil, segmentedOption.key == "enableMaelstromWeaponBar" and function()
				local feature = NS.Features.MaelstromWeaponBar
				if feature then
					if NS.DB.enableMaelstromWeaponBar then feature:RequestPrerequisites(); feature:Enable() else feature:Disable() end
				end
			end or nil)
		panel._buiChecks[#panel._buiChecks + 1] = check
		y = ResourceHeading(content, "Segment appearance", y - 42)
		local sliders = {}
		for _, spec in ipairs({
			{ "segmentedResourceBarWidth", "Total width", 100, 400, 200 },
			{ "segmentedResourceBarHeight", "Segment height", 6, 30, 14 },
			{ "segmentedResourceBarSpacing", "Gap between segments", 0, 8, 2 },
		}) do
			local key, label, low, high, default = unpack(spec)
			local slider = CreateResourceSlider(content, key, label, low, high, default, y)
			sliders[#sliders + 1] = slider
			y = y - 50
		end
		panel._buiRefreshSegmentedEnabledState = function()
			local db = _G.BetterUIDB or {}
			local enabled = db[segmentedOption.key] == true
			for _, slider in ipairs(sliders) do slider:RefreshResourceValue(enabled) end
		end
		check:HookScript("OnClick", panel._buiRefreshSegmentedEnabledState)
		panel._buiRefreshSegmentedEnabledState()
		section:SetContentHeight(-y + 4)
	end

	if UnitClassBase("player") == "ROGUE" then
		local section = CreateCollapsibleSection(panel, root, "rogue", "Rogue")
		local content = section.Content
		local y = -4

		panel._buiRoguePoisonEnable = CreateCheckbox(
			content,
			"Enable poison reminder",
			"Before a dungeon run, warns below the Dungeon Preparation minimum duration (34 minutes by default). During active Mythic+ runs or encounters, and outside dungeons, warns below five minutes. Guides a complete spec-appropriate setup when starting without poisons.",
			"enableRoguePoisonReminder",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiRoguePoisonEnable
		y = y - 30

		panel._buiRoguePoisonPvP = CreateCheckbox(
			content,
			"Use PvP poison suggestions",
			"Suggests Wound and Crippling Poison, with additional Assassination poisons when Dragon-Tempered Blades is selected.",
			"roguePoisonUsePvPSuggestions",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiRoguePoisonPvP
		y = y - 30

		panel._buiRoguePoisonLocked = CreateCheckbox(
			content,
			"Lock poison reminder position",
			"Prevents dragging the poison reminder while keeping its spell icons clickable.",
			"roguePoisonReminderLocked",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiRoguePoisonLocked
		if NS.AddonEditMode then panel._buiRoguePoisonLocked:Hide() end
		y = y - 30
		y = ResourceNote(content, ResourceScopeNote() .. " Missing/expiring poisons stay clickable. Esc > Edit Mode provides a non-clickable placement preview and icon controls. Changes wait for combat to end.", y, 44)
		local poisonSliders = {}
		for _, spec in ipairs({
			{ "roguePoisonIconSize", "Icon size", 24, 64, 36 },
			{ "roguePoisonSpacing", "Gap between icons", 0, 16, 6 },
		}) do
			poisonSliders[#poisonSliders + 1] = CreateResourceSlider(content, spec[1], spec[2], spec[3], spec[4], spec[5], y)
			y = y - 50
		end
		local resetPoison = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		resetPoison:SetPoint("TOPLEFT", 32, y)
		resetPoison:SetSize(140, 22)
		resetPoison:SetText("Reset position")
		resetPoison:SetScript("OnClick", function()
			local feature = NS.Features.RoguePoisonReminder
			if feature and feature.ResetPosition then feature:ResetPosition() end
		end)
		y = y - 34

		panel._buiRefreshRoguePoisonEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enableRoguePoisonReminder and true or false
			SetCheckboxEnabled(panel._buiRoguePoisonPvP, enabled)
			SetCheckboxEnabled(panel._buiRoguePoisonLocked, enabled)
			for _, slider in ipairs(poisonSliders) do slider:RefreshResourceValue(enabled) end
			resetPoison:SetEnabled(enabled)
		end
		panel._buiRoguePoisonEnable:HookScript("OnClick", panel._buiRefreshRoguePoisonEnabledState)
		panel._buiRefreshRoguePoisonEnabledState()
		section:SetContentHeight(-y + 4)
	end

	if UnitClassBase("player") == "ROGUE" and NS.Features.EncounterPoisonReminder then
		local feature = NS.Features.EncounterPoisonReminder
		local section = CreateCollapsibleSection(panel, root, "encounterPoisons", "Rogue: Encounter poison reminders")
		local content = section.Content
		local function Apply()
			if InCombatLockdown() or not content:IsVisible() then return end
			if NS.DB.enableEncounterPoisonReminder then feature:Enable() else feature:Disable() end
		end
		local enable = CreateCheckbox(content, "Enable encounter poison reminders", "Independent reminders for one specific poison in an instance, before a named boss/enemy or after its confirmed defeat. Does not change the normal poison setup.",
			"enableEncounterPoisonReminder", -4, nil, Apply)
		panel._buiChecks[#panel._buiChecks + 1] = enable
		local lock = CreateCheckbox(content, "Lock encounter reminder position", "Unlock to drag the ENCOUNTER POISON header outside combat.", "encounterPoisonLocked", -36, nil, Apply)
		if NS.AddonEditMode then lock:Hide() end
		panel._buiChecks[#panel._buiChecks + 1] = lock
		local reset = NS.ReminderStyle.Button(content, "Reset position", 140, 24); reset:SetPoint("TOPLEFT", 350, -36)
		reset:SetScript("OnClick", function() if not InCombatLockdown() and content:IsVisible() then NS.DB.encounterPoisonPosition = nil; feature:Refresh() end end)
		local editor = CreateFrame("Frame", nil, content); editor:SetPoint("TOPLEFT", 0, -78); editor:SetPoint("TOPRIGHT", 0, -78)
		local height = feature:BuildSettings(editor); editor:SetHeight(height); section:SetContentHeight(height + 84)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "characterWindow", "Character Window")
		local content = section.Content
		local y = -4

		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Show secondary stat rating in Character window",
			"Adds the numeric rating next to the % value (uses Blizzard's same font styling).",
			"enableCharSecondaryStatRatings",
			y
		)
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "social", "Social Window")
		local content = section.Content
		local y = -4

		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Class-color friend character names",
			"Colors online WoW character names by class in Blizzard's Friends and Social windows. BattleTags and entries without reliable class data keep Blizzard's colors.",
			"enableSocialFriendClassColors",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Replace WoW game icons with class icons",
			"Shows the online WoW character's class in place of the game icon in Friends and Social windows. Other games, offline friends and unavailable class data retain native icons. Summon buttons and Blizzard's icon visibility/fading are unchanged.",
			"socialFriendClassIcons",
			y
		)
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "unitFrames", "Unit Frames")
		local content = section.Content
		local y = -4

		local dependentChecks = {}
		local function ApplyUnitFrames()
			local feature = NS.Features and NS.Features.UnitFrames
			if feature then
				if (_G.BetterUIDB or NS.DB or {}).enableUnitFrames then feature:Enable() else feature:Disable() end
			end
			if panel._buiRefreshUnitFramesEnabledState then panel._buiRefreshUnitFramesEnabledState() end
		end
		panel._buiUnitFramesEnable = CreateCheckbox(
			content,
			"Enable minimalist unit-frame styling",
			"Applies portraitless health, power, and attached cast-bar styling while preserving Blizzard's unit logic and Edit Mode positioning.",
			"enableUnitFrames",
			y, 16, ApplyUnitFrames
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiUnitFramesEnable
		y = y - 30
		y = ResourceNote(content, "Account-wide settings. Blizzard Edit Mode controls supported frame positions and scale. Changes to protected layouts or restoration wait until combat ends.", y, 40)
		local function AddOption(key, label, tip, onChanged)
			local check = CreateCheckbox(content, label, tip, key, y, 32, onChanged or ApplyUnitFrames)
			dependentChecks[#dependentChecks + 1] = check
			panel._buiChecks[#panel._buiChecks + 1] = check
			y = y - 30
		end
		AddOption("unitFramesDimClassColors", "Dim Native Health Colors", "Uses 65% of native class-color RGB on Player, Pet, Target, Focus, Target-of-Target and Focus-Target health fills, native fallback NPC colors, and styled Damage Meter class fills. Compact party and raid health fills are dimmed in both class-color and native reaction/custom-color modes. Successfully inherited Platynator/BBP colors are not dimmed again. PRD, text, cast bars, shields and borders are unchanged. Restricted RGB retains native rendering. Off by default.", function()
			ApplyUnitFrames()
			local meter = NS.Features and NS.Features.DamageMeter
			if meter and meter.RefreshClassColors then meter:RefreshClassColors() end
		end)
		AddOption("unitFramesDimPowerColors", "Dim Power Colors", "Uses 65% of existing power-fill RGB on Player, Pet, Target, Focus and party frames. Preserves the native power hue and alpha. PRD, segmented resources, utility bars, cast bars, text and borders are excluded. Restricted RGB retains native rendering. Off by default.")
		y = ResourceHeading(content, "Player text", y)
		AddOption("unitFramesHidePlayerName", "Hide your name", "Hides only your name on the styled Player frame. Target, Focus, Pet and party names are unaffected.")
		AddOption("unitFramesHidePlayerLevel", "Hide your level at any level", "Hides only the Player frame's level, even below 90. Other frames follow the separate level-label setting below.")
		y = ResourceHeading(content, "Cast bars", y - 8)
		AddOption("unitFramesInterruptTick", "Target/Focus interrupt-ready tick", "Adds a white marker showing when your interrupt cooldown ends during a hostile Target/Focus cast or channel. Readiness colors remain active; uninterruptible casts stay gray. Multiple learned interrupts can show separate markers; all hide when any interrupt is ready.")
		y = ResourceHeading(content, "Level labels", y - 8)
		AddOption("unitFramesHideHighLevels", "Hide numeric levels 90 and above", "Hides numeric 90+ level labels on styled unit frames, including level 91-93 enemies. Lower levels and non-numeric classifications are unaffected. Hide your level above takes precedence on the Player frame.")
		y = ResourceHeading(content, "Party visibility", y - 8)
		AddOption("unitFramesHidePlayerPartyFrame", "Hide your own compact party frame", "Hides your own compact party frame and its ready-check icon. Your main Player frame and raid groups are unaffected.")
		y = ResourceNote(content, "The hidden party slot stays reserved. Blizzard controls member order, anchors, range behavior and auras; BetterUI does not move other party members into the gap.", y, 40)
		y = ResourceHeading(content, "Party label", y - 8)
		local partyModes = { { "name", "Name" }, { "percent", "Health %" }, { "value", "Health value" }, { "both", "Health value + %" } }
		local partyMode = NS.ReminderStyle.Button(content, "", 240, 26)
		partyMode:SetPoint("TOPLEFT", 32, y)
		panel._buiPartyTextMode = partyMode
		partyMode:SetScript("OnClick", function(self)
			if InCombatLockdown() or not content:IsVisible() or not (_G.BetterUIDB or NS.DB or {}).enableUnitFrames then return end
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_PARTY_HEALTH_TEXT") end
				for _, option in ipairs(partyModes) do
					local key = option[1]
					menu:CreateRadio(option[2], function() return (_G.BetterUIDB or NS.DB or {}).unitFramesPartyTextMode == key end, function()
						if InCombatLockdown() or not content:IsVisible() then return end
						(_G.BetterUIDB or NS.DB).unitFramesPartyTextMode = key
						ApplyUnitFrames()
					end)
				end
			end)
		end)
		y = ResourceNote(content, "Replaces nicknames on compact party frames only. Health values are abbreviated; raid, arena, and regular party frames retain their names. Blizzard's separate status text setting is unchanged.", y - 34, 40)
		y = ResourceHeading(content, "Aura icon styling", y - 8)
		local squareAuras = CreateCheckbox(content, "Square buff/debuff icons with black borders (reload)",
			"Account-wide, independent of unit-frame styling. Squares accessible aura artwork and uses native-rendered replacement containers for Target/Focus. Black borders, white outlined text, native debuff-type colors and stealable/enrage highlights. Target/Focus show stacks and cooldown swipes without numeric duration labels. Includes player auras and BetterUI party aura groups. Other private/forbidden native aura frames retain Blizzard's appearance. Reloads on change for safe restoration.",
			"squareAuraIcons", y, 16, function() if not InCombatLockdown() then ReloadUI() end end)
		panel._buiChecks[#panel._buiChecks + 1] = squareAuras
		y = y - 34
		panel._buiRefreshUnitFramesEnabledState = function()
			local enabled = (_G.BetterUIDB or NS.DB or {}).enableUnitFrames == true
			for _, check in ipairs(dependentChecks) do SetCheckboxEnabled(check, enabled) end
			partyMode:SetEnabled(enabled)
			local label = "Name"
			for _, option in ipairs(partyModes) do if option[1] == (_G.BetterUIDB or NS.DB or {}).unitFramesPartyTextMode then label = option[2] end end
			partyMode:SetText("Party label: " .. label)
		end
		panel._buiRefreshUnitFramesEnabledState()
		section:SetContentHeight(-y + 4)
	end

	if NS.Features.PlayerAuraBlacklist then
		local section = CreateCollapsibleSection(panel, root, "playerAuras", "Player Aura Blacklist")
		local content = section.Content
		local y = -4
		local filterChecks = {}
		local function ApplyAuraFiltering()
			local feature = NS.Features.PlayerAuraBlacklist
			if (_G.BetterUIDB or NS.DB or {}).enablePlayerAuraBlacklist then feature:Enable() else feature:Disable() end
			if panel._buiRefreshPlayerAuraBlacklist then panel._buiRefreshPlayerAuraBlacklist() end
		end
		y = ResourceNote(content, "Account-wide settings. Saved lists can be edited even when filtering is off; editing a list never enables filtering.", y, 40)
		y = ResourceHeading(content, "Active filtering", y)
		for _, definition in ipairs({
			{ "Enable Player aura filtering", "Applies the selected saved lists to your Player aura display. Disabling restores native presentation without clearing lists. Initial setup and protected layout changes wait until combat ends.", "enablePlayerAuraBlacklist" },
			{ "Apply saved Buff list", "Uses the independent Buff list while filtering is enabled. Buff filtering pauses while Blizzard locks general aura access. Weapon enchants remain visible.", "playerAuraBlacklistBuffs" },
			{ "Apply saved Debuff list", "Uses Blizzard's native aura container to exclude NeverSecret spell IDs, including Bloodlust lockouts during combat. Restricted debuffs and private auras remain visible.", "playerAuraBlacklistDebuffs" },
		}) do
			local check = CreateCheckbox(content, definition[1], definition[2], definition[3], y,
				definition[3] == "enablePlayerAuraBlacklist" and 16 or 32, ApplyAuraFiltering)
			panel._buiChecks[#panel._buiChecks + 1] = check
			if definition[3] ~= "enablePlayerAuraBlacklist" then filterChecks[#filterChecks + 1] = check end
			y = y - 30
		end

		y = ResourceHeading(content, "Tooltip details", y - 8)
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(content,
			"Show spell ID and secrecy in Player aura tooltips",
			"Adds details when hovering your buffs and debuffs, independently of filtering. Restricted or unknown identities are labeled unavailable. Secrecy is Blizzard's base classification, not a guarantee that the aura can currently be filtered.",
			"enablePlayerAuraTooltip", y, 32, function()
				local feature = NS.Features.PlayerAuraTooltip
				if feature then
					if (_G.BetterUIDB or NS.DB or {}).enablePlayerAuraTooltip then feature:Enable() else feature:Disable() end
				end
			end)
		y = y - 30
		y = ResourceHeading(content, "Saved lists", y - 8)
		local listState
		y, listState = ResourceNote(content, "", y, 40)
		local label = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		label:SetPoint("TOPLEFT", 20, y)
		label:SetText("Blacklisted auras")
		y = y - 22
		local activeKind = "debuffs"
		local buffTab = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		buffTab:SetSize(130, 22)
		buffTab:SetPoint("TOPLEFT", 20, y)
		buffTab:SetText("Buff blacklist")
		local debuffTab = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		debuffTab:SetSize(130, 22)
		debuffTab:SetPoint("LEFT", buffTab, "RIGHT", 8, 0)
		debuffTab:SetText("Debuff blacklist")
		y = y - 30
		local scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 20, y)
		scroll:SetSize(420, 200)
		local list = CreateFrame("Frame", nil, scroll)
		list:SetSize(420, 200)
		scroll:SetScrollChild(list)
		local empty = list:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		empty:SetPoint("TOPLEFT", 4, -8)
		empty:SetText("No auras blacklisted.")
		local rows, entries, requested = {}, {}, {}
		local secrecyStatuses = {
			never = {
				label = "Filterable", buffLabel = "Base: never secret", color = { 0.3, 1, 0.4 },
				debuffTip = "NeverSecret: Blizzard's native aura container can exclude this spell from the Player debuff display, including during combat and encounters.",
				buffTip = "Base secrecy: NeverSecret. Filtering still requires general aura access and a readable active spell ID. Filtering pauses during global aura lockdown.",
			},
			contextual = {
				label = "Context-dependent", buffLabel = "Base: contextual", color = { 1, 0.8, 0.25 },
				debuffTip = "ContextuallySecret: this identity may become restricted in combat or other contexts. BetterUI leaves this Player debuff visible, even if it is readable out of combat.",
				buffTip = "Base secrecy: ContextuallySecret. This buff can be filtered only while its spell ID is readable; visibility may change with restrictions.",
			},
			always = {
				label = "Restricted", buffLabel = "Base: always secret", color = { 1, 0.35, 0.3 },
				debuffTip = "AlwaysSecret: BetterUI cannot reliably identify and blacklist this Player debuff. Adding it to the list does not hide it.",
				buffTip = "Base secrecy: AlwaysSecret. Do not rely on this buff being filterable. BetterUI leaves auras with restricted identities untouched.",
			},
			unknown = {
				label = "Unknown", buffLabel = "Base: unknown", color = { 0.65, 0.65, 0.65 },
				debuffTip = "Secrecy information is unavailable or the spell has not loaded. BetterUI does not assume this Player debuff is filterable.",
				buffTip = "Base secrecy is unavailable. Actual filtering depends on whether the active aura's spell ID is readable.",
			},
		}
		local SaveList
		local function SpellInfo(id)
			local info = C_Spell.GetSpellInfo(id)
			if not info and not requested[id] and C_Spell.RequestLoadSpellData then
				requested[id] = true
				C_Spell.RequestLoadSpellData(id)
			end
			return info
		end
		panel._buiRefreshPlayerAuraBlacklist = function()
			local db = _G.BetterUIDB or NS.DB or {}
			local enabled = db.enablePlayerAuraBlacklist == true
			for _, check in ipairs(filterChecks) do SetCheckboxEnabled(check, enabled) end
			local applies = enabled and db[activeKind == "buffs" and "playerAuraBlacklistBuffs" or "playerAuraBlacklistDebuffs"] ~= false
			listState:SetText(not enabled and "Filtering is off. Edit either saved list below; nothing is hidden by this feature."
				or not applies and "This list is not applied. You can edit it now and enable it under Active filtering."
				or activeKind == "buffs" and "Buff list selected for filtering. Buff filtering pauses during aura restrictions."
				or "Debuff list selected for filtering. Only Filterable entries can be hidden; protected setup may wait for combat to end.")
			entries = NS.Features.PlayerAuraBlacklist:GetEntries(activeKind)
			buffTab:SetEnabled(activeKind ~= "buffs")
			debuffTab:SetEnabled(activeKind ~= "debuffs")
			label:SetText(activeKind == "buffs" and "Saved Buff list" or "Saved Debuff list")
			empty:SetShown(#entries == 0)
			for index, id in ipairs(entries) do
				local row = rows[index]
				if not row then
					row = CreateFrame("Frame", nil, list)
					row:SetSize(420, 34)
					row:SetPoint("TOPLEFT", 0, -(index - 1) * 36)
					row.icon = row:CreateTexture(nil, "ARTWORK")
					row.icon:SetSize(28, 28)
					row.icon:SetPoint("LEFT", 2, 0)
					row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
					row.name:SetPoint("TOPLEFT", 38, -3)
					row.name:SetWidth(292)
					row.name:SetJustifyH("LEFT")
					row.name:SetWordWrap(false)
					row.idText = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
					row.idText:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
					row.secrecyText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
					row.secrecyText:SetPoint("TOPRIGHT", row.name, "BOTTOMRIGHT", 0, -2)
					row.secrecyText:SetWidth(170)
					row.secrecyText:SetJustifyH("RIGHT")
					local remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
					remove:SetSize(76, 22)
					remove:SetPoint("RIGHT", -2, 0)
					remove:SetText("Remove")
					remove:SetScript("OnClick", function()
						local remaining = {}
						for _, currentID in ipairs(entries) do
							if currentID ~= row.spellID then
								remaining[#remaining + 1] = tostring(currentID)
							end
						end
						SaveList(table.concat(remaining, ", "), "Aura removed.")
					end)
					row:EnableMouse(true)
					row:SetScript("OnEnter", function(self)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						GameTooltip:SetSpellByID(self.spellID)
						GameTooltip:AddLine(" ")
						local status = self.secrecyStatus
						GameTooltip:AddLine(self.secrecyTip, status.color[1], status.color[2], status.color[3], true)
						GameTooltip:Show()
					end)
					row:SetScript("OnLeave", function()
						GameTooltip:Hide()
					end)
					rows[index] = row
				end
				row.spellID = id
				local info = SpellInfo(id)
				row.icon:SetTexture(info and info.iconID or 134400)
				row.name:SetText(info and info.name or "Unknown spell")
				row.idText:SetText(("Spell ID: %d"):format(id))
				local key = info and NS.Features.PlayerAuraBlacklist:GetSecrecyStatus(id) or "unknown"
				local secrecy = secrecyStatuses[key] or secrecyStatuses.unknown
				local buffs = activeKind == "buffs"
				row.secrecyStatus = secrecy
				row.secrecyTip = buffs and secrecy.buffTip or secrecy.debuffTip
				row.secrecyText:SetText(buffs and secrecy.buffLabel or secrecy.label)
				row.secrecyText:SetTextColor(unpack(secrecy.color))
				row:Show()
			end
			for index = #entries + 1, #rows do
				rows[index]:Hide()
			end
			local height = math.max(200, #entries * 36)
			list:SetHeight(height)
			scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), height - 200))
		end
		local loader = CreateFrame("Frame", nil, content)
		loader:SetScript("OnEvent", function(_, _, id, success)
			if requested[id] and success then
				requested[id] = nil
				if panel:IsShown() and not (InCombatLockdown and InCombatLockdown()) then panel._buiRefreshPlayerAuraBlacklist() end
			end
		end)
		content:HookScript("OnShow", function()
			if (InCombatLockdown and InCombatLockdown()) or not panel:IsShown() then return end
			loader:RegisterEvent("SPELL_DATA_LOAD_RESULT")
			panel._buiRefreshPlayerAuraBlacklist()
		end)
		content:HookScript("OnHide", function() loader:UnregisterEvent("SPELL_DATA_LOAD_RESULT") end)

		y = y - 214
		local addLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		addLabel:SetPoint("TOPLEFT", 20, y)
		addLabel:SetText("Add spell by name or ID:")
		y = y - 22
		local box = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
		box:SetAutoFocus(false)
		box:SetPoint("TOPLEFT", 24, y)
		box:SetSize(300, 22)
		box:SetMaxLetters(160)
		box:SetScript("OnEscapePressed", function(self)
			self:ClearFocus()
		end)
		local status = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		status:SetPoint("TOPLEFT", 20, y - 65)
		status:SetWidth(440)
		status:SetJustifyH("LEFT")
		SaveList = function(text, message)
			local feature = NS.Features.PlayerAuraBlacklist
			local ok, result = feature:SetBlacklist(activeKind, text)
			if ok then
				panel._buiRefreshPlayerAuraBlacklist()
				box:ClearFocus()
				status:SetTextColor(1, 1, 1)
				status:SetText(message or ("Saved %d auras."):format(result))
			else
				status:SetTextColor(1, 0.3, 0.3)
				status:SetText(result)
			end
		end
		local function SelectList(kind)
			activeKind = kind
			box:SetText("")
			box:ClearFocus()
			status:SetText("")
			scroll:SetVerticalScroll(0)
			panel._buiRefreshPlayerAuraBlacklist()
		end
		buffTab:SetScript("OnClick", function()
			SelectList("buffs")
		end)
		debuffTab:SetScript("OnClick", function()
			SelectList("debuffs")
		end)
		local function AddSpell()
			local text = box:GetText():match("^%s*(.-)%s*$")
			local numericID = text:match("^%d+$") and tonumber(text)
			if tonumber(text) and (not numericID or numericID < 1 or numericID > 2147483647) then
				status:SetTextColor(1, 0.3, 0.3)
				status:SetText("Enter a valid spell name or positive whole spell ID.")
				return
			end
			local info = text ~= "" and C_Spell.GetSpellInfo(numericID or text)
			local id = info and info.spellID or numericID
			if id and (id < 1 or id > 2147483647) then
				id = nil
			end
			if not id then
				status:SetTextColor(1, 0.3, 0.3)
				status:SetText("Spell not found. Try its exact spell ID.")
				return
			end
			local ids = {}
			for _, currentID in ipairs(entries) do
				ids[#ids + 1] = tostring(currentID)
			end
			ids[#ids + 1] = tostring(id)
			SaveList(table.concat(ids, ", "), (info and info.name or ("Spell " .. id)) .. " added to the saved " .. activeKind .. " list.")
			box:SetText("")
		end
		box:SetScript("OnEnterPressed", AddSpell)
		local add = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		add:SetSize(96, 22)
		add:SetPoint("LEFT", box, "RIGHT", 14, 0)
		add:SetText("Add")
		add:SetScript("OnClick", AddSpell)
		y = y - 32
		local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		reset:SetSize(140, 22)
		reset:SetPoint("TOPLEFT", 20, y)
		reset:SetText("Restore defaults")
		reset:SetScript("OnClick", function()
			SaveList(NS.Features.PlayerAuraBlacklist:GetDefaultBlacklist(activeKind), "Default " .. activeKind .. " blacklist restored.")
		end)
		local clear = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		clear:SetSize(110, 22)
		clear:SetPoint("LEFT", reset, "RIGHT", 10, 0)
		clear:SetText("Clear list")
		clear:SetScript("OnClick", function()
			SaveList("", "Blacklist cleared.")
		end)
		y = y - 56
		local note = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", 20, y)
		note:SetWidth(440)
		note:SetJustifyH("LEFT")
		note:SetText("Buffs and Debuffs have separate lists. Buffs default to empty; Debuffs default to Bloodlust lockouts and Deserter penalties. Controls affect only the selected list. Restricted debuffs and private auras remain untouched; protected layout changes defer in combat.")
		panel._buiRefreshPlayerAuraBlacklist()
		section:SetContentHeight(-y + note:GetStringHeight() + 12)
	end

	if NS.BarAppearance and NS.BarAppearance.BuildSettings then
		local section = CreateCollapsibleSection(panel, root, "barAppearance", "Bar Textures & Resource Colors")
		section:SetContentHeight(NS.BarAppearance:BuildSettings(section.Content))
	end

	do
		local section = CreateCollapsibleSection(panel, root, "editMode", "Edit Mode")
		local content, y = section.Content, -4
		y = ResourceNote(content, "Account-wide opacity of Edit Mode selection borders, fill and hover glow. Labels and dragging remain unchanged. 100% restores Blizzard's appearance; 0% hides only the selection artwork.", y, 48)
		local slider = CreateResourceSlider(content, "editModeHighlightOpacity", "Selection highlight opacity (%)", 0, 100, 100, y - 14,
			function() if NS.EditModeStyle then NS.EditModeStyle:RefreshSettings() end end, { targeted = true })
		panel._buiRefreshEditModeStyle = function() slider:RefreshResourceValue(true) end
		panel._buiRefreshEditModeStyle(); section:SetContentHeight(-y + 62)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "playerCastBar", "Player Cast Bar")
		local content = section.Content
		local y = -4

		local function RefreshCastBar()
			local feature = NS.Features and NS.Features.PlayerCastBar
			if feature and feature.RefreshSettings then feature:RefreshSettings() end
			if panel._buiRefreshPlayerCastBarEnabledState then panel._buiRefreshPlayerCastBarEnabledState() end
		end
		panel._buiPlayerCastBarEnable = CreateCheckbox(
			content,
			"Enable player cast bar styling",
			"Uses a flat rectangular player cast bar with semantic cast colors, readable text, and reduced visual effects.",
			"enablePlayerCastBar",
			y, 16, RefreshCastBar
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiPlayerCastBarEnable
		y = y - 30
		y = ResourceNote(content, "Account-wide styling. Size edits apply when combat, empowered casts and Edit Mode release the bar. Saved sizes are retained when styling is off.", y, 40)
		y = ResourceHeading(content, "Appearance", y)
		panel._buiPlayerCastBarWidth = CreateResourceSlider(content, "playerCastBarWidth", "Width", 150, 500, 240, y - 14,
			RefreshCastBar, { targeted = true })
		y = y - 64
		panel._buiPlayerCastBarHeight = CreateResourceSlider(content, "playerCastBarHeight", "Height", 10, 40, 18, y - 14,
			RefreshCastBar, { targeted = true })
		y = y - 64
		panel._buiPlayerCastBarFont = CreateResourceSlider(content, "playerCastBarFontSize", "Text size (normal mode)", 8, 24, 12, y - 14,
			RefreshCastBar, { targeted = true })
		y = y - 64
		y = ResourceHeading(content, "Placement", y)
		y = ResourceNote(content, "Blizzard Edit Mode controls position and overall scale. Width and height above are local UI units; Edit Mode scale also changes their visible size.", y, 40)
		local editMode = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		editMode:SetSize(180, 24)
		editMode:SetPoint("TOPLEFT", 32, y)
		editMode:SetText("Open Blizzard Edit Mode")
		editMode:SetScript("OnClick", function()
			if InCombatLockdown() then return end
			if _G.EditModeManagerFrame then ShowUIPanel(EditModeManagerFrame) end
		end)
		y = y - 34

		panel._buiRefreshPlayerCastBarEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enablePlayerCastBar and true or false
			local resource = NS.IsMonkResourceCastBarEnabled and NS.IsMonkResourceCastBarEnabled()
			panel._buiPlayerCastBarWidth:RefreshResourceValue(enabled and not resource)
			panel._buiPlayerCastBarHeight:RefreshResourceValue(enabled and not resource)
			panel._buiPlayerCastBarFont:RefreshResourceValue(enabled and not resource)
			editMode:SetEnabled(not InCombatLockdown())
		end
		panel._buiRefreshPlayerCastBarEnabledState()
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "bossAbilities", "Boss Abilities")
		local content = section.Content
		local y = -4

		panel._buiBossAbilitiesEnable = CreateCheckbox(
			content,
			"Enable Boss Abilities bar styling",
			"Uses a customizable flat fill, charcoal background, outlined text, and a two-pixel black border in the Bars view.",
			"enableBossAbilities",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiBossAbilitiesEnable
		y = y - 34

		local colorLabel = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		colorLabel:SetPoint("TOPLEFT", 32, y)
		colorLabel:SetText("Bar fill color")

		local colorSwatch = CreateFrame("Button", nil, content)
		colorSwatch:SetSize(24, 24)
		colorSwatch:SetPoint("LEFT", colorLabel, "RIGHT", 10, 0)
		colorSwatch.Border = colorSwatch:CreateTexture(nil, "BACKGROUND")
		colorSwatch.Border:SetAllPoints()
		colorSwatch.Border:SetColorTexture(0, 0, 0, 1)
		colorSwatch.Color = colorSwatch:CreateTexture(nil, "ARTWORK")
		colorSwatch.Color:SetPoint("TOPLEFT", 2, -2)
		colorSwatch.Color:SetPoint("BOTTOMRIGHT", -2, 2)

		local colorValue = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		colorValue:SetPoint("LEFT", colorSwatch, "RIGHT", 8, 0)

		local defaultButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		defaultButton:SetSize(70, 22)
		defaultButton:SetPoint("LEFT", colorValue, "RIGHT", 10, 0)
		defaultButton:SetText("Default")

		local split
		local function RefreshBossAbilitiesColor()
			local feature = NS.Features and NS.Features.BossAbilities
			local red, green, blue = 0.70, 0.18, 0.16
			if feature and feature.GetBarColor then
				red, green, blue = feature:GetBarColor()
			end
			colorSwatch.Color:SetColorTexture(red, green, blue, 1)
			colorValue:SetText(("#%02X%02X%02X"):format(
				math.floor((red * 255) + 0.5),
				math.floor((green * 255) + 0.5),
				math.floor((blue * 255) + 0.5)
			))
		end

		colorSwatch:SetScript("OnClick", function()
			local feature = NS.Features and NS.Features.BossAbilities
			if not feature or not feature.GetBarColor or not feature.SetBarColor then
				return
			end
			if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then
				pcall(C_AddOns.LoadAddOn, "Blizzard_ColorPickerFrame")
			end
			if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
				return
			end

			local red, green, blue = feature:GetBarColor()
			local function ApplyPickerColor()
				feature:SetBarColor(ColorPickerFrame:GetColorRGB())
				RefreshBossAbilitiesColor()
			end
			ColorPickerFrame:SetupColorPickerAndShow({
				r = red,
				g = green,
				b = blue,
				hasOpacity = false,
				swatchFunc = ApplyPickerColor,
				cancelFunc = function()
					feature:SetBarColor(red, green, blue)
					RefreshBossAbilitiesColor()
				end,
			})
		end)
		colorSwatch:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText("Choose the Boss Abilities bar fill color")
			GameTooltip:Show()
		end)
		colorSwatch:SetScript("OnLeave", function()
			GameTooltip:Hide()
		end)

		defaultButton:SetScript("OnClick", function()
			local feature = NS.Features and NS.Features.BossAbilities
			if feature and feature.ResetBarColor then
				feature:ResetBarColor()
				RefreshBossAbilitiesColor()
			end
		end)

		panel._buiRefreshBossAbilitiesEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enableBossAbilities and true or false
			SetCheckboxEnabled(split, enabled)
			colorSwatch:SetEnabled(enabled)
			defaultButton:SetEnabled(enabled)
			colorLabel:SetTextColor(enabled and 1 or 0.5, enabled and 0.82 or 0.5, enabled and 0 or 0.5)
			colorValue:SetTextColor(enabled and 1 or 0.5, enabled and 1 or 0.5, enabled and 1 or 0.5)
			RefreshBossAbilitiesColor()
		end
		panel._buiBossAbilitiesEnable:HookScript("OnClick", panel._buiRefreshBossAbilitiesEnabledState)
		panel._buiRefreshBossAbilitiesEnabledState()
		y = y - 30
		split = CreateCheckbox(content, "Separate upcoming abilities", "Moves the nearest abilities into their own Edit Mode view. The original list retains only remaining Long-track warnings. Set the count (1-6, default 3) in Edit Mode. Requires native Boss Abilities Bars view.", "bossAbilitiesSeparateUpcoming", y)
		panel._buiChecks[#panel._buiChecks + 1] = split
		panel._buiRefreshBossAbilitiesEnabledState()
		y = y - 34
		local hint = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		hint:SetPoint("TOPLEFT", 32, y); hint:SetWidth(480); hint:SetJustifyH("LEFT")
		hint:SetText("In Edit Mode choose how many nearest warnings to show separately (1-6). The original frame keeps remaining Long warnings; enable native long countdowns to see that queue.")
		y = y - 40
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "damageMeter", "Damage Meter")
		local content = section.Content
		local y = -4

		panel._buiDamageMeterEnable = CreateCheckbox(
			content,
			"Enable Damage Meter styling",
			"Applies smooth fills, outlined text, minimalist headers, and two-pixel bar borders to every Blizzard Damage Meter window. Secondary windows follow the primary Edit Mode size while retaining independent positions.",
			"enableDamageMeter",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiDamageMeterEnable
		y = y - 34
		y = ResourceNote(content, "Class fills follow Dim Native Health Colors under Unit Frames (65% RGB). Enemy Damage Taken uses a fixed dimmed-red fill. Other source colors and text are unchanged.", y, 44)
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "totemFrame", "Totem Frame")
		local content = section.Content
		local y = -4

		panel._buiTotemFrameEnable = CreateCheckbox(
			content,
			"Enable movable totem frame",
			"Use Esc > Edit Mode to move a static preview and configure its icons. Native timers and right-click dismissal are preserved; hover tooltips stay hidden while the feature is enabled.",
			"enableTotemFrame",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiTotemFrameEnable
		y = y - 30

		panel._buiTotemFrameUnlocked = CreateCheckbox(
			content,
			"Unlock position for dragging",
			"Shows draggable totem previews matching the selected appearance. Position changes are deferred during combat.",
			"totemFrameUnlocked",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiTotemFrameUnlocked
		if NS.AddonEditMode then panel._buiTotemFrameUnlocked:Hide() end
		if not NS.AddonEditMode then y = y - 30 end
		local styleTotems = CreateCheckbox(content, "Style icons: square with black borders", "Square icons with two-unit black borders and centered white duration text. Uncheck to retain Blizzard's circular icons. Appearance changes wait until combat ends.", "totemFrameStyleIcons", y, 32)
		panel._buiChecks[#panel._buiChecks + 1] = styleTotems
		y = ResourceNote(content, ResourceScopeNote() .. " Native timers and click behavior are preserved. Esc > Edit Mode provides the placement preview and appearance controls.", y - 34)
		local totemFont = CreateResourceSlider(content, "totemFrameFontSize", "Duration font size", 8, 18, 12, y)
		y = y - 50
		local resetTotems = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		resetTotems:SetPoint("TOPLEFT", 32, y)
		resetTotems:SetSize(140, 22)
		resetTotems:SetText("Reset position")
		resetTotems:SetScript("OnClick", function()
			local feature = NS.Features.TotemFrame
			if feature and feature.ResetPosition then feature:ResetPosition() end
		end)
		y = y - 34

		panel._buiRefreshTotemFrameEnabledState = function()
			local db = _G.BetterUIDB or NS.DB or {}
			local enabled = db.enableTotemFrame == true
			SetCheckboxEnabled(styleTotems, enabled)
			totemFont:RefreshResourceValue(enabled and db.totemFrameStyleIcons ~= false)
			resetTotems:SetEnabled(enabled)
			SetCheckboxEnabled(
				panel._buiTotemFrameUnlocked,
				(_G.BetterUIDB or {}).enableTotemFrame and true or false
			)
		end
		panel._buiTotemFrameEnable:HookScript("OnClick", panel._buiRefreshTotemFrameEnabledState)
		styleTotems:HookScript("OnClick", panel._buiRefreshTotemFrameEnabledState)
		panel._buiRefreshTotemFrameEnabledState()
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "cooldownManager", "Cooldown Manager")
		local content = section.Content
		local y = -4

		panel._buiCooldownManagerEnable = CreateCheckbox(
			content,
			"Enable Cooldown Manager tweaks",
			"Readability options, tracked-bar styling and optional aura trackers. Saved per-character; native icon masks and borders are not replaced.",
			"enableCooldownManager",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerEnable
		y = y - 30
		y = ResourceNote(content, ResourceScopeNote() .. " Blizzard Edit Mode controls viewer layout and scale. The shared square-icon appearance option below is account-wide. Bloodlust and combat resurrection are under General Utility.", y, 44)
		y = ResourceHeading(content, "Icon readability", y)
		panel._buiSquareCooldownIcons = CreateCheckbox(content, "Square icons — CDM & Custom Utility (reload)",
			"Account-wide appearance. Hard square corners, 8% crop on each edge, and an inset artwork footprint to retain visible padding. Applies to CDM icons, tracked buff-bar icons, addon trackers and Custom Utility (including its editor). Reloads the UI when changed to rebuild renderer-owned art safely. Independent of the CDM enhancements switch.",
			"squareCooldownIcons", y, 32, function() if not InCombatLockdown() then ReloadUI() end end)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiSquareCooldownIcons
		y = y - 30
		panel._buiSquareCooldownIconBorders = CreateCheckbox(content, "Black borders on square icons (reload)",
			"Optional four-screen-pixel black border inside the square artwork bounds, consistent across icon scales. Shared across CDM and Custom Utility; off by default. Reloads the UI when changed.",
			"squareCooldownIconBorders", y, 48, function() if not InCombatLockdown() then ReloadUI() end end)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiSquareCooldownIconBorders
		y = y - 30
		y = ResourceHeading(content, "Icon row alignment", y - 8)
		panel._buiCenteredCooldownRows = {}
		for _, definition in ipairs({
			{ "cooldownManagerCenterEssentialRows", "Center Essential CDM rows" },
			{ "cooldownManagerCenterUtilityRows", "Center Utility CDM rows" },
			{ "cooldownManagerCenterBuffRows", "Center Buff CDM rows" },
		}) do
			local check = CreateCheckbox(content, definition[2],
				"Centers short rows beneath the widest row of this viewer. Preserves native Left/Right ordering, icon size, padding and viewer position. Horizontal layouts only; unprotected icons remain centered during combat. Protected layouts defer until combat ends. Buff CDM currently has only one native row, which needs no row correction.",
				definition[1], y, 32)
			panel._buiChecks[#panel._buiChecks + 1] = check
			panel._buiCenteredCooldownRows[#panel._buiCenteredCooldownRows + 1] = check
			y = y - 30
		end

		panel._buiCooldownManagerTenths = CreateCheckbox(
			content,
			"Show tenths below 10 seconds",
			"Shows tenths when a tracked buff has less than 10 seconds remaining.",
			"cooldownManagerShowTenths",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerTenths
		y = y - 30

		panel._buiCooldownManagerReduceGlow = CreateCheckbox(
			content,
			"Steady proc glow",
			"Replaces the expanding burst and animated proc flash with a steady glow around Essential and Utility CDM icons. Blizzard still controls when procs appear and disappear. Action-bar buttons are unchanged.",
			"cooldownManagerReduceGlowAnimation",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerReduceGlow
		y = y - 30
		y = ResourceHeading(content, "Tracked buff bars", y - 8)

		panel._buiCooldownManagerStyleTrackedBars = CreateCheckbox(
			content,
			"Style tracked buff bars",
			"Uses neutral gray flat fills, charcoal backgrounds, and black borders for Blizzard's tracked buff bars.",
			"cooldownManagerStyleTrackedBars",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerStyleTrackedBars
		y = y - 50

		panel._buiCooldownManagerTrackedBarFontSize =
			CreateResourceSlider(content, "cooldownManagerTrackedBarFontSize", "Bar text size", 8, 18, 10, y)
		y = y - 50
		y = ResourceNote(content, "Fill colors: Default = neutral gray; Class = your class color; the swatch selects a custom color. These apply to bars, not icons.", y, 40)

		local colorHeader = content:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		colorHeader:SetPoint("TOPLEFT", 32, y)
		colorHeader:SetText("Tracked buff fill colors")
		y = y - 24

		local colorHost = CreateFrame("Frame", nil, content)
		colorHost:SetPoint("TOPLEFT", 32, y)
		colorHost:SetPoint("TOPRIGHT", -16, y)
		panel._buiTrackedBarColorRows = {}
		local colorBaseHeight = -y + 4
		local trackerHost = CreateFrame("Frame", nil, content)
		trackerHost:SetPoint("TOPLEFT", colorHost, "BOTTOMLEFT", -16, -16)
		trackerHost:SetPoint("TOPRIGHT", colorHost, "BOTTOMRIGHT", 0, -16)
		local trackerY = ResourceHeading(trackerHost, "Additional trackers", -4)
		local trackerStartY = trackerY
		panel._buiCooldownManagerPowerInfusion = CreateCheckbox(trackerHost, "Power Infusion — left of buff icons",
			"Shows Power Infusion while active, on the left of the Buff Cooldown Manager. Uses Blizzard-managed aura timing and follows the viewer's icon scale.",
			"cooldownManagerPowerInfusion", trackerY, 32)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerPowerInfusion
		trackerY = trackerY - 32
		local monk = UnitClassBase("player") == "MONK"
		if UnitClassBase("player") == "ROGUE" then
			panel._buiCooldownManagerRollTheBones = CreateCheckbox(trackerHost, "Roll the Bones — right of buff icons (Outlaw)",
				"One active outcome icon with duration (One of a Kind, Double Trouble, Triple Threat or Jackpot), or a missing-buff warning. Uses Blizzard aura rendering and follows Buff CDM size/scale.",
				"cooldownManagerOutlawRollTheBones", trackerY, 32)
			panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerRollTheBones
			trackerY = trackerY - 32
			panel._buiRTBSoundChecks = {}
			for _, definition in ipairs({
				{ "cooldownManagerRTBTripleSound", "Sound on Triple Threat" },
				{ "cooldownManagerRTBJackpotSound", "Sound on Jackpot" },
			}) do
				local check = CreateCheckbox(trackerHost, definition[2],
					"Plays the 1.2-second mechanical cash register when this aura is added. Requires the Outlaw RTB tracker. Blizzard handles aura sound triggering.",
					definition[1], trackerY, 48)
				panel._buiChecks[#panel._buiChecks + 1] = check
				panel._buiRTBSoundChecks[#panel._buiRTBSoundChecks + 1] = check
				trackerY = trackerY - 32
			end
			panel._buiRTBVolume = CreateResourceSlider(trackerHost, "cooldownManagerRTBSoundVolume", "RTB alert volume (%)", 0, 100, 100, trackerY - 14,
				function()
					local feature = NS.Features.CooldownManager
					if feature and feature._enabled then feature:Enable() end
				end, { targeted = true, step = 10 })
			trackerY = trackerY - 66
			local preview = CreateFrame("Button", nil, trackerHost, "UIPanelButtonTemplate")
			preview:SetSize(170, 24); preview:SetPoint("TOPLEFT", 48, trackerY); preview:SetText("Preview RTB sound")
			preview:SetScript("OnClick", function()
				if NS.RollTheBonesSound then NS.RollTheBonesSound:Preview() end
			end)
			preview:HookScript("OnHide", function()
				if NS.RollTheBonesSound then NS.RollTheBonesSound:StopPreview() end
			end)
			panel._buiRTBPreview = preview
			trackerHost:HookScript("OnHide", function()
				if NS.RollTheBonesSound then NS.RollTheBonesSound:StopPreview() end
			end)
			trackerY = trackerY - 34
			panel._buiOpportunityGlow = CreateCheckbox(trackerHost, "Opportunity — steady glow at 6 stacks",
				"Outlaw only. Steady gold glow at the six-stack cap around Opportunity in Buff CDM, including the icon beside a tracked buff bar. Matches the buff and linked-aura identities; no Pistol Shot entry required. No additional icon or pulses.",
				"cooldownManagerOpportunityGlow", trackerY, 32)
			panel._buiChecks[#panel._buiChecks + 1] = panel._buiOpportunityGlow
			trackerY = trackerY - 32
			panel._buiAncientArtsGlow = CreateCheckbox(trackerHost, "Ancient Arts — steady proc glow (Subtlety)",
				"Highlights the existing Ancient Arts buff icon (or tracked-bar icon) while the actual Apex proc is active. Steady shared gold glow, without pulses or an extra icon. Requires Ancient Arts tracked in Buff CDM.",
				"cooldownManagerAncientArtsGlow", trackerY, 32)
			panel._buiChecks[#panel._buiChecks + 1] = panel._buiAncientArtsGlow
			trackerY = trackerY - 32
		end
		if monk then
			panel._buiCooldownManagerHitCombo = CreateCheckbox(trackerHost, "Hit Combo — right of buff icons (Windwalker)",
				"Shows Hit Combo stacks on the right of Buff CDM, or a missing-buff warning. Requires Windwalker and the Hit Combo talent.",
				"cooldownManagerWindwalkerHitCombo", trackerY, 32)
			panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerHitCombo
			trackerY = trackerY - 32
			panel._buiCooldownManagerWindwalker = CreateCheckbox(trackerHost, "Heart of the Jade Serpent — split timers (Windwalker)",
				"Corrects overlapping regular, Unity Within and Zenith timers on the existing tracked Heart of the Jade Serpent icon. Does not add another icon.",
				"cooldownManagerWindwalkerHotJS", trackerY, 32)
			panel._buiChecks[#panel._buiChecks + 1] = panel._buiCooldownManagerWindwalker
			trackerY = trackerY - 32
		end
		local guideNote
		trackerY, guideNote = ResourceNote(trackerHost, "Buff CDM preview (sample icons, not live auras). Uses the current icon styling; additional trackers follow Buff CDM size/scale.", trackerY, 38)
		local guide = CreateFrame("Frame", nil, trackerHost)
		guide:SetPoint("TOPLEFT", 32, trackerY)
		guide:SetSize(440, 66)
		local function GuideIcon(spellID, x, labelText, text)
			local iconHost = CreateFrame("Frame", nil, guide)
			iconHost:SetPoint("TOPLEFT", x, 0)
			iconHost:SetSize(36, 36)
			local icon = iconHost:CreateTexture(nil, "ARTWORK")
			icon:SetAllPoints(iconHost)
			icon:SetTexture(C_Spell.GetSpellTexture(spellID) or 134400)
			local mask = iconHost:CreateMaskTexture()
			mask:SetAllPoints(iconHost)
			mask:SetAtlas("UI-HUD-CoolDownManager-Mask")
			icon:AddMaskTexture(mask)
			local trim = iconHost:CreateTexture(nil, "OVERLAY")
			trim:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
			trim:SetPoint("TOPLEFT", -8, 7); trim:SetPoint("BOTTOMRIGHT", 8, -7)
			if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(iconHost, icon, mask, trim, 2, true) end
			local timer = iconHost:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
			timer:SetPoint("CENTER")
			timer:SetText(text)
			local label = iconHost:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			label:SetPoint("TOP", iconHost, "BOTTOM", 0, -6)
			label:SetText(labelText)
			iconHost.Artwork, iconHost.Timer = icon, timer
			return iconHost
		end
		local piGuide = GuideIcon(10060, 24, "Power Infusion", "8.5")
		local buffGuide = {
			GuideIcon(13750, 120, "", "12"), GuideIcon(13877, 162, "Buff CDM", "8.5"), GuideIcon(1966, 204, "", "5"),
		}
		local hitGuide = monk and GuideIcon(196741, 310, "Hit Combo", "5") or nil
		local rollGuide = UnitClassBase("player") == "ROGUE" and GuideIcon(315508, 310, "Roll the Bones", "22") or nil
		local trackerHeight = -trackerY + 72
		trackerHost:SetHeight(trackerHeight)
		panel._buiBuffCDMPreview = buffGuide
		panel._buiRefreshCooldownSpec = function()
			if InCombatLockdown() then return end
			local spec, cursor = ActiveSettingsSpec(), trackerStartY
			local function Place(frame, required, height, x, offset)
				if not frame then return end
				local relevant = not required or spec == required
				frame:SetShown(relevant)
				if relevant then
					frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", trackerHost, "TOPLEFT", x or 32, cursor + (offset or 0))
					cursor = cursor - height
				end
			end
			Place(panel._buiCooldownManagerPowerInfusion, nil, 32)
			Place(panel._buiCooldownManagerRollTheBones, 260, 32)
			for _, check in ipairs(panel._buiRTBSoundChecks or {}) do Place(check, 260, 32, 48) end
			Place(panel._buiRTBVolume, 260, 66, 32, -14); Place(panel._buiRTBPreview, 260, 34, 48)
			Place(panel._buiOpportunityGlow, 260, 32); Place(panel._buiAncientArtsGlow, 261, 32)
			Place(panel._buiCooldownManagerHitCombo, 269, 32); Place(panel._buiCooldownManagerWindwalker, 269, 32)
			guideNote:ClearAllPoints(); guideNote:SetPoint("TOPLEFT", 32, cursor)
			guide:ClearAllPoints(); guide:SetPoint("TOPLEFT", 32, cursor - 38)
			if hitGuide then hitGuide:SetShown(spec == 269) end
			if rollGuide then rollGuide:SetShown(spec == 260) end
			local samples = ({ [259] = { 32645, 185311, 1966 }, [260] = { 13750, 13877, 1966 }, [261] = { 185422, 212283, 1269163 },
				[268] = { 119582, 115203, 322507 }, [269] = { 443421, 152173, 1249625 }, [270] = { 116680, 197908, 115867 } })[spec] or { 10060, 2825, 32182 }
			for index, host in ipairs(buffGuide) do host.Artwork:SetTexture(C_Spell.GetSpellTexture(samples[index]) or 134400) end
			trackerHeight = -cursor + 38 + 72; trackerHost:SetHeight(trackerHeight)
			section:SetContentHeight(colorBaseHeight + colorHost:GetHeight() + 16 + trackerHeight)
		end
		panel._buiRefreshCooldownSpec()

		local function OpenTrackedBarColorPicker(row)
			local feature = NS.Features and NS.Features.CooldownManager
			if not feature or not feature.GetTrackedBarColor then
				return
			end
			if not ColorPickerFrame and C_AddOns and C_AddOns.LoadAddOn then
				pcall(C_AddOns.LoadAddOn, "Blizzard_ColorPickerFrame")
			end
			if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then
				return
			end

			local red, green, blue, previousMode = feature:GetTrackedBarColor(row.spellID)
			local function ApplyPickerColor()
				local newRed, newGreen, newBlue = ColorPickerFrame:GetColorRGB()
				feature:SetTrackedBarColor(row.spellID, newRed, newGreen, newBlue)
				row.Color:SetColorTexture(newRed, newGreen, newBlue, 1)
				row.Class:SetEnabled(true)
				row.Default:SetEnabled(true)
			end
			local function CancelPicker()
				if previousMode == "custom" then
					feature:SetTrackedBarColor(row.spellID, red, green, blue)
				elseif previousMode == "class" then
					feature:UseTrackedBarClassColor(row.spellID)
				else
					feature:ClearTrackedBarColor(row.spellID)
				end
				local restoredRed, restoredGreen, restoredBlue, restoredMode =
					feature:GetTrackedBarColor(row.spellID)
				row.Color:SetColorTexture(restoredRed, restoredGreen, restoredBlue, 1)
				row.Class:SetEnabled(restoredMode ~= "class")
				row.Default:SetEnabled(restoredMode ~= "default")
			end

			ColorPickerFrame:SetupColorPickerAndShow({
				r = red,
				g = green,
				b = blue,
				hasOpacity = false,
				swatchFunc = ApplyPickerColor,
				cancelFunc = CancelPicker,
			})
		end

		local function CreateTrackedBarColorRow(index)
			local row = CreateFrame("Frame", nil, colorHost)
			row:SetHeight(26)
			row:SetPoint("TOPLEFT", 0, -((index - 1) * 28))
			row:SetPoint("TOPRIGHT", 0, -((index - 1) * 28))

			row.Icon = row:CreateTexture(nil, "ARTWORK")
			row.Icon:SetSize(20, 20)
			row.Icon:SetPoint("LEFT", 0, 0)
			local crop = NS.BarAppearance and NS.BarAppearance:IconCrop() or .08
			row.Icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)

			row.Name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 7, 0)
			row.Name:SetPoint("RIGHT", row, "RIGHT", -190, 0)
			row.Name:SetJustifyH("LEFT")

			row.Swatch = CreateFrame("Button", nil, row)
			row.Swatch:SetSize(22, 22)
			row.Swatch:SetPoint("RIGHT", row, "RIGHT", -148, 0)
			row.Swatch.Border = row.Swatch:CreateTexture(nil, "BACKGROUND")
			row.Swatch.Border:SetAllPoints()
			row.Swatch.Border:SetColorTexture(0, 0, 0, 1)
			row.Color = row.Swatch:CreateTexture(nil, "ARTWORK")
			row.Color:SetPoint("TOPLEFT", 2, -2)
			row.Color:SetPoint("BOTTOMRIGHT", -2, 2)
			row.Swatch:SetScript("OnClick", function()
				OpenTrackedBarColorPicker(row)
			end)
			row.Swatch:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Choose a custom fill color")
				GameTooltip:Show()
			end)
			row.Swatch:SetScript("OnLeave", function()
				GameTooltip:Hide()
			end)

			row.Class = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
			row.Class:SetSize(66, 22)
			row.Class:SetPoint("RIGHT", row, "RIGHT", -70, 0)
			row.Class:SetText("Class")
			row.Class:SetScript("OnClick", function()
				local feature = NS.Features and NS.Features.CooldownManager
				if feature then
					feature:UseTrackedBarClassColor(row.spellID)
					local red, green, blue = feature:GetTrackedBarColor(row.spellID)
					row.Color:SetColorTexture(red, green, blue, 1)
					row.Class:SetEnabled(false)
					row.Default:SetEnabled(true)
				end
			end)

			row.Default = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
			row.Default:SetSize(66, 22)
			row.Default:SetPoint("RIGHT", row, "RIGHT", 0, 0)
			row.Default:SetText("Default")
			row.Default:SetScript("OnClick", function()
				local feature = NS.Features and NS.Features.CooldownManager
				if feature then
					feature:ClearTrackedBarColor(row.spellID)
					local red, green, blue = feature:GetTrackedBarColor(row.spellID)
					row.Color:SetColorTexture(red, green, blue, 1)
					row.Class:SetEnabled(true)
					row.Default:SetEnabled(false)
				end
			end)
			return row
		end

		panel._buiRefreshTrackedBarColors = function()
			if InCombatLockdown and InCombatLockdown() then return end
			local feature = NS.Features and NS.Features.CooldownManager
			local buffs = feature and feature.GetTrackedBarBuffs and feature:GetTrackedBarBuffs() or {}
			local rows = panel._buiTrackedBarColorRows
			local stylingEnabled = (_G.BetterUIDB or {}).enableCooldownManager
				and (_G.BetterUIDB or {}).cooldownManagerStyleTrackedBars
			local rowCount = math.max(1, #buffs)

			for index = 1, rowCount do
				local row = rows[index]
				if not row then
					row = CreateTrackedBarColorRow(index)
					rows[index] = row
				end
				local buff = buffs[index]
				if buff then
					row.spellID = buff.spellID
					row.Icon:SetTexture(buff.icon or 134400)
					row.Icon:Show()
					row.Name:SetText(buff.name)
					local red, green, blue, mode = feature:GetTrackedBarColor(buff.spellID)
					row.Color:SetColorTexture(red, green, blue, 1)
					row.Swatch:SetEnabled(stylingEnabled and true or false)
					row.Class:SetEnabled(stylingEnabled and mode ~= "class" and true or false)
					row.Default:SetEnabled(stylingEnabled and mode ~= "default" and true or false)
					row.Swatch:Show()
					row.Class:Show()
					row.Default:Show()
				else
					row.spellID = nil
					row.Icon:Hide()
					row.Name:SetText("No tracked buff bars found for the current specialization.")
					row.Swatch:Hide()
					row.Class:Hide()
					row.Default:Hide()
				end
				row:Show()
			end
			for index = rowCount + 1, #rows do
				rows[index]:Hide()
			end
			colorHeader:SetTextColor(stylingEnabled and 1 or 0.5, stylingEnabled and 0.82 or 0.5, stylingEnabled and 0 or 0.5)
			colorHost:SetHeight(rowCount * 28)
			section:SetContentHeight(colorBaseHeight + (rowCount * 28) + 16 + trackerHeight)
		end

		panel._buiRefreshCooldownManagerEnabledState = function()
			SetCheckboxEnabled(panel._buiSquareCooldownIconBorders, NS.DB and NS.DB.squareCooldownIcons == true)
			local enabled = (_G.BetterUIDB or {}).enableCooldownManager and true or false
			local trackedBarStylingEnabled = enabled
				and (_G.BetterUIDB or {}).cooldownManagerStyleTrackedBars
				and true
				or false
			SetCheckboxEnabled(panel._buiCooldownManagerTenths, enabled)
			for _, check in ipairs(panel._buiCenteredCooldownRows) do SetCheckboxEnabled(check, enabled) end
			SetCheckboxEnabled(panel._buiCooldownManagerReduceGlow, enabled)
			SetCheckboxEnabled(panel._buiCooldownManagerStyleTrackedBars, enabled)
			panel._buiCooldownManagerTrackedBarFontSize:RefreshResourceValue(trackedBarStylingEnabled)
			SetCheckboxEnabled(panel._buiCooldownManagerPowerInfusion, enabled)
			SetCheckboxEnabled(panel._buiCooldownManagerWindwalker, enabled)
			SetCheckboxEnabled(panel._buiCooldownManagerHitCombo, enabled)
			SetCheckboxEnabled(panel._buiCooldownManagerRollTheBones, enabled)
			SetCheckboxEnabled(panel._buiOpportunityGlow, enabled)
			SetCheckboxEnabled(panel._buiAncientArtsGlow, enabled)
			local rtbEnabled = enabled and (NS.DB or {}).cooldownManagerOutlawRollTheBones == true
			for _, check in ipairs(panel._buiRTBSoundChecks or {}) do SetCheckboxEnabled(check, rtbEnabled) end
			if panel._buiRTBVolume then panel._buiRTBVolume:RefreshResourceValue(rtbEnabled) end
			if panel._buiRTBPreview then panel._buiRTBPreview:SetEnabled(true) end
			local db = _G.BetterUIDB or NS.DB or {}
			piGuide:SetAlpha(enabled and db.cooldownManagerPowerInfusion and 1 or 0.3)
			if hitGuide then hitGuide:SetAlpha(enabled and db.cooldownManagerWindwalkerHitCombo and 1 or 0.3) end
			if rollGuide then rollGuide:SetAlpha(enabled and db.cooldownManagerOutlawRollTheBones and 1 or 0.3) end
			panel._buiRefreshTrackedBarColors()
		end
		panel._buiCooldownManagerEnable:HookScript("OnClick", panel._buiRefreshCooldownManagerEnabledState)
		panel._buiCooldownManagerStyleTrackedBars:HookScript("OnClick", panel._buiRefreshCooldownManagerEnabledState)
		panel._buiCooldownManagerPowerInfusion:HookScript("OnClick", panel._buiRefreshCooldownManagerEnabledState)
		if panel._buiCooldownManagerHitCombo then
			panel._buiCooldownManagerHitCombo:HookScript("OnClick", panel._buiRefreshCooldownManagerEnabledState)
		end
		if panel._buiCooldownManagerRollTheBones then
			panel._buiCooldownManagerRollTheBones:HookScript("OnClick", panel._buiRefreshCooldownManagerEnabledState)
		end
		panel._buiRefreshCooldownManagerEnabledState()
		local trackedColorsRegistered
		local function RefreshVisibleTrackedColors()
			if (InCombatLockdown and InCombatLockdown()) or not panel:IsShown() or not content:IsVisible() then return end
			if not trackedColorsRegistered then
				EventRegistry:RegisterCallback("BetterUI.TrackedBarListChanged", RefreshVisibleTrackedColors, panel)
				trackedColorsRegistered = true
			end
			panel._buiRefreshTrackedBarColors()
		end
		content:HookScript("OnShow", RefreshVisibleTrackedColors)
		content:HookScript("OnHide", function()
			if trackedColorsRegistered then
				EventRegistry:UnregisterCallback("BetterUI.TrackedBarListChanged", panel)
				trackedColorsRegistered = nil
			end
		end)
		RefreshVisibleTrackedColors()
		panel._buiRefreshTrackedBarColors()
	end

	if NS.Features.DungeonPreparation then
		local feature = NS.Features.DungeonPreparation
		local section = CreateCollapsibleSection(panel, root, "dungeonPreparation", "Dungeon Preparation")
		local content, y = section.Content, -4
		local dependents, sliders, itemRows, checks = {}, {}, {}, {}
		local function RefreshRuntime()
			feature:RefreshSettings()
			if panel._buiRefreshDungeonPreparation then panel._buiRefreshDungeonPreparation() end
		end
		local function Check(key, text, tip, dependent)
			local check = CreateCheckbox(content, text, tip, key, y, dependent and 32 or 16, RefreshRuntime)
			panel._buiChecks[#panel._buiChecks + 1] = check
			checks[#checks + 1] = check
			if dependent then dependents[#dependents + 1] = check end
			y = y - 30
		end
		Check("enableDungeonPreparation", "Enable consumable preparation reminders", "Clickable reminders for your configured consumables. Secure buttons hide during combat; checks resume afterward.")
		local profileScope
		y, profileScope = ResourceNote(content, "", y, 60)
		y = ResourceHeading(content, "Shared reminder difficulty (account-wide)", y)
		local difficulties = CreateCheckbox(content, "Allow reminders outside Mythic dungeons",
			"Applies to Preparation and Talent reminders. Off by default: only Mythic and Mythic+ party instances. Enable to restore other difficulties and existing raid/world rules. Poison reminders retain their normal contexts everywhere. Edit Mode previews remain available anywhere; active-key/combat suppression is unchanged.",
			"remindersAllDifficulties", y, 16, function()
				for _, name in ipairs({ "DungeonPreparation", "TalentReminders" }) do
					local module = NS.Features[name]
					if module then
						if module.RefreshForLayout then module:RefreshForLayout() elseif module.RefreshSettings then module:RefreshSettings() end
					end
				end
				if panel._buiRefreshDungeonPreparation then panel._buiRefreshDungeonPreparation() end
			end)
		panel._buiChecks[#panel._buiChecks + 1] = difficulties; checks[#checks + 1] = difficulties; y = y - 34
		y = ResourceHeading(content, "Checks", y)
		Check("dungeonPrepOnEntry", "Check when entering a dungeon", "Checks party instances before a Mythic+ run has started. Leaving the instance clears the preparation window.", true)
		Check("dungeonPrepOnReadyCheck", "Check on ready checks", "Opens preparation reminders on a group ready check within the allowed difficulties. Enable the shared other-difficulties option for raid/world checks. The window stays active until dismissed or a key starts.", true)
		sliders[#sliders + 1] = CreateResourceSlider(content, "dungeonPrepMinimumMinutes", "Required buff duration (minutes)", 0, 120, 34, y - 14,
			RefreshRuntime, { targeted = true })
		y = y - 64
		y = ResourceNote(content, "34 minutes is the preparation target, not an automatically detected dungeon timer. Short buffs/coatings warn too; the longest accepted Food/Flask buff counts. Set 0 for missing-only checks.", y, 56)
		local checkNow = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		checkNow:SetSize(130, 24); checkNow:SetPoint("TOPLEFT", 32, y); checkNow:SetText("Check now")
		y = y - 36
		local checkResult
		y, checkResult = ResourceNote(content, "Only missing or unverifiable effects show reminders. If your chosen buffs are active, no icons are expected. Esc > Edit Mode provides a non-clickable placement preview.", y, 56)
		checkNow:SetScript("OnClick", function() checkResult:SetText(feature:CheckNow() or "") end)
		y = ResourceHeading(content, "Appearance & placement", y)
		for _, spec in ipairs({ { "dungeonPrepIconSize", "Icon size", 24, 64, 36 }, { "dungeonPrepSpacing", "Icon spacing", 0, 16, 6 } }) do
			sliders[#sliders + 1] = CreateResourceSlider(content, spec[1], spec[2], spec[3], spec[4], spec[5], y - 14,
				RefreshRuntime, { targeted = true }); y = y - 64
		end
		if not NS.AddonEditMode then Check("dungeonPrepLocked", "Lock reminder position", "Unlock for five stable preview slots (Food, Flask, Rune, MH and OH) and drag the PREPARATION header. Lock when positioned. Click the X to dismiss a check; combat automatically hides the row.", true) end
		local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		reset:SetSize(130, 24); reset:SetPoint("TOPLEFT", 32, y); reset:SetText("Reset position")
		reset:SetScript("OnClick", function() feature:ResetPosition() end)
		y = y - 36
		y = ResourceHeading(content, "Chosen consumables", y)
		y = ResourceNote(content, "CLICKABLE ITEM: used only when you click its reminder. ACCEPTABLE BUFFS: decide whether the reminder hides; any accepted buff must meet the required duration. The active buff may come from a different item.", y, 64)
		local status = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		local function Message(text) status:SetText(text or "") end
		local function MenuIcon(icon)
			if (issecretvalue and issecretvalue(icon)) or (type(icon) ~= "number" and type(icon) ~= "string") then icon = 134400 end
			if CreateTextureMarkup then return CreateTextureMarkup(icon, 64, 64, 18, 18, 0.0625, 0.9375, 0.0625, 0.9375) .. " " end
			return "|T" .. icon .. ":18:18|t "
		end
		local function SelectBuff(owner, key, field, title)
			local buffs, errorText = feature:GetActiveBuffs()
			if not buffs then Message(errorText); return end
			if not MenuUtil or not MenuUtil.CreateContextMenu then Message("Buff menu is unavailable."); return end
			MenuUtil.CreateContextMenu(owner, function(_, menu)
				menu:SetScrollMode(300); menu:CreateTitle(title)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_PREPARATION_BUFFS") end
				local multiple = field == "buffSpellID" and (key == "food" or key == "flask")
				menu:CreateButton(field == "eatingSpellID" and "Use automatic Eating detection" or "Clear buff selection", function()
					if multiple then feature:SetAcceptedBuffs(key, {}) else feature:SetConfiguration(key, { [field] = 0 }) end
					panel._buiRefreshDungeonPreparation()
				end)
				for _, buff in ipairs(buffs) do
					local id = buff.id
					local function Selected()
						if not multiple then return feature:GetConfiguration(key)[field] == id end
						for _, accepted in ipairs(feature:GetAcceptedBuffs(key)) do if accepted == id then return true end end
						return false
					end
					local function Choose()
						if multiple then
							local selected, ids = Selected(), {}
							for _, accepted in ipairs(feature:GetAcceptedBuffs(key)) do if accepted ~= id then ids[#ids + 1] = accepted end end
							if not selected then ids[#ids + 1] = id end
							feature:SetAcceptedBuffs(key, ids)
						else feature:SetConfiguration(key, { [field] = id }) end
						panel._buiRefreshDungeonPreparation()
						Message(field == "eatingSpellID" and "Eating effect saved. This timer is independent of the final Well Fed check."
							or multiple and "Acceptable buffs saved. The clickable item is unchanged." or "Matching buff saved.")
					end
					local text = MenuIcon(buff.icon or (C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id))) .. buff.name .. " (" .. id .. ")"
					if multiple then menu:CreateCheckbox(text, Selected, Choose)
					else menu:CreateRadio(text, Selected, Choose) end
				end
			end)
		end
		for _, slot in ipairs(feature:GetSlots()) do
			local key = slot.key
			y = ResourceHeading(content, slot.label, y - 8)
			local row = {}
			row.name = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			row.name:SetPoint("TOPLEFT", 32, y); row.name:SetWidth(480); row.name:SetJustifyH("LEFT")
			y = y - 24
			local drop = CreateFrame("Button", nil, content)
			drop:SetSize(30, 30); drop:SetPoint("TOPLEFT", 32, y); drop:EnableMouse(true)
			row.icon = drop:CreateTexture(nil, "ARTWORK"); row.icon:SetAllPoints(drop)
			local bags = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			bags:SetSize(190, 24); bags:SetPoint("TOPLEFT", 76, y); bags:SetText("Choose from bags")
			local clearItem = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			clearItem:SetSize(90, 24); clearItem:SetPoint("LEFT", bags, "RIGHT", 12, 0); clearItem:SetText("Clear item")
			y = y - 40
			local optional = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			optional:SetPoint("TOPLEFT", 32, y); optional:SetText("Optional: paste an item link or ID")
			y = y - 18
			local input = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
			input:SetSize(240, 24); input:SetPoint("TOPLEFT", 36, y); input:SetAutoFocus(false); input:SetMaxLetters(512)
			row.input = input
			input:SetScript("OnEscapePressed", function(self) self:ClearFocus(); panel._buiRefreshDungeonPreparation() end)
			local save = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			save:SetSize(90, 24); save:SetPoint("LEFT", input, "RIGHT", 12, 0); save:SetText("Save item")
			local function SaveItem()
				local text = input:GetText():match("^%s*(.-)%s*$")
				local id = text == "" and 0 or tonumber(text:match("item:(%d+)") or text:match("^(%d+)$"))
				if not id or not feature:SetConfiguration(key, { itemID = id }) then Message("Enter a positive item ID or item link. Leave empty to disable a slot."); return end
				if id > 0 and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
				input:ClearFocus(); panel._buiRefreshDungeonPreparation(); Message("Saved " .. slot.label .. " item.")
				return true
			end
			input:SetScript("OnEnterPressed", SaveItem); save:SetScript("OnClick", SaveItem)
			clearItem:SetScript("OnClick", function() input:SetText(""); SaveItem() end)
			local function ChooseBagItem(owner, allItems)
				local items, errorText = feature:GetBagItems(allItems, key)
				if not items then Message(errorText); return end
				if not MenuUtil or not MenuUtil.CreateContextMenu then Message("Item menu is unavailable. Drag an item onto the selector instead."); return end
				MenuUtil.CreateContextMenu(owner, function(_, menu)
					if menu.SetTag then menu:SetTag("MENU_BETTERUI_PREPARATION_ITEMS") end
					local titles = { food = "Food & drink", flask = "Flasks & phials", rune = "Runes & other consumables", weapon = "Main-hand coatings", weaponOffHand = "Off-hand coatings" }
					menu:SetScrollMode(300); menu:CreateTitle(allItems and "All items in your bags" or titles[key])
					menu:CreateButton(allItems and "Show slot category only" or "Show all bag items", function() ChooseBagItem(owner, not allItems) end)
					if #items == 0 then menu:CreateTitle("No matching items found") end
					for _, item in ipairs(items) do
						local id = item.id
						local description = menu:CreateRadio(MenuIcon(item.icon or C_Item.GetItemIconByID(id)) .. item.name .. (item.count and (" ×" .. item.count) or ""), function() return feature:GetConfiguration(key).itemID == id end,
							function() input:SetText(tostring(id)); SaveItem() end)
						if description and description.SetTooltip then description:SetTooltip(function(tooltip) tooltip:SetItemByID(id) end) end
					end
				end)
			end
			bags:SetScript("OnClick", function(self) ChooseBagItem(self, false) end)
			local function ReceiveItem()
				local kind, id = GetCursorInfo()
				if (issecretvalue and (issecretvalue(kind) or issecretvalue(id))) or kind ~= "item" or type(id) ~= "number" then
					Message("Drag an inventory item here. Spells, mounts and other cursor types are not item selections."); return
				end
				input:SetText(tostring(id))
				if SaveItem() then ClearCursor() end
			end
			drop:SetScript("OnReceiveDrag", ReceiveItem)
			drop:SetScript("OnClick", function() if GetCursorInfo() then ReceiveItem() end end)
			input:SetScript("OnReceiveDrag", ReceiveItem)
			drop:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				local id = feature:GetConfiguration(key).itemID or 0
				if id > 0 then GameTooltip:SetItemByID(id); GameTooltip:AddLine("Item ID: " .. id, 1, 1, 1)
				else GameTooltip:SetText("Drop an item from your bags here") end
				GameTooltip:Show()
			end)
			drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
			y = y - 38
			local select = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
			select:SetSize(190, 24); select:SetPoint("TOPLEFT", 32, y)
			if slot.targetSlot then
				select:SetText("Learn current coating")
				select:SetScript("OnClick", function()
					local present, id = feature:GetWeaponEnchant(slot.targetSlot)
					if (issecretvalue and (issecretvalue(present) or issecretvalue(id))) or not present or type(id) ~= "number" or id <= 0 then Message("Apply the desired temporary coating to this hand outside combat, then try again."); return end
					feature:SetConfiguration(key, { enchantID = id }); panel._buiRefreshDungeonPreparation(); Message("Matching coating saved.")
				end)
				local hand = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				hand:SetPoint("LEFT", select, "RIGHT", 12, 0)
				hand:SetText(slot.targetSlot == 16 and "Target: Main hand" or "Target: Off hand")
			else
				select:SetText((key == "food" or key == "flask") and "Add acceptable buffs" or "Select active buff")
				select:SetScript("OnClick", function(self)
					SelectBuff(self, key, "buffSpellID", (key == "food" or key == "flask") and "Accept any checked buff" or "Choose the resulting buff")
				end)
				if key == "food" then
					local eating = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
					eating:SetSize(190, 24); eating:SetPoint("LEFT", select, "RIGHT", 12, 0); eating:SetText("Select Eating effect")
					eating:SetScript("OnClick", function(self) SelectBuff(self, key, "eatingSpellID", "Choose Eating, not Well Fed") end)
				end
			end
			y = y - 32
			row.buff = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			row.buff:SetPoint("TOPLEFT", 32, y); row.buff:SetWidth(480); row.buff:SetJustifyH("LEFT")
			y = y - 28
			if key == "food" or key == "flask" then
				row.scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
				row.scroll:SetSize(440, 90); row.scroll:SetPoint("TOPLEFT", 32, y)
				row.list = CreateFrame("Frame", nil, row.scroll); row.list:SetSize(440, 90); row.scroll:SetScrollChild(row.list)
				row.acceptedRows = {}
				y = y - 102
			end
			if key == "food" then
				row.eating = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				row.eating:SetPoint("TOPLEFT", 32, y); row.eating:SetWidth(480); row.eating:SetJustifyH("LEFT")
				y = y - 40
			end
			itemRows[key] = row
		end
		status:SetPoint("TOPLEFT", 32, y); status:SetWidth(480); status:SetJustifyH("LEFT")
		y = y - 44
		panel._buiRefreshDungeonPreparation = function(profileChanged)
			local db = _G.BetterUIDB or NS.DB or {}
			local enabled = db.enableDungeonPreparation == true
			local specID, specName
			if NS.GetDungeonPreparationSpecialization then specID, specName = NS.GetDungeonPreparationSpecialization() end
			local scope = specID and ("Saved for " .. (specName or ("specialization " .. specID)) .. " on this character.")
				or "Saved separately for each specialization on this character; an unchosen spec uses your existing setup."
			if NS.CharacterSettingsPendingRestart then scope = "Restart WoW to activate specialization-specific storage." end
			profileScope:SetText(scope .. " Item, acceptable buffs, triggers, minimum duration, appearance and position are independent for each spec. Setup is editable while reminders are off.")
			for _, check in ipairs(checks) do check:SetChecked(db[check._key] and true or false) end
			if profileChanged then
				Message("")
				checkResult:SetText("Specialization changed. These controls now edit this spec's setup; use Check now to check its buffs.")
			end
			for _, check in ipairs(dependents) do SetCheckboxEnabled(check, enabled) end
			for _, slider in ipairs(sliders) do slider:RefreshResourceValue(enabled) end
			checkNow:SetEnabled(enabled); reset:SetEnabled(enabled)
			for key, row in pairs(itemRows) do
				local config = feature:GetConfiguration(key)
				local id = config.itemID or 0
				if profileChanged then row.input:ClearFocus() end
				if not row.input:HasFocus() then row.input:SetText(id > 0 and tostring(id) or "") end
				local name = id > 0 and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
				row.name:SetText(id > 0 and ("Click reminder to use: " .. (name or "Loading item") .. " — Item ID: " .. id) or "Clickable item: choose from bags or drag an item onto its icon.")
				row.icon:SetTexture(id > 0 and C_Item.GetItemIconByID(id) or 134400)
				if row.eating then
					local eatingID = config.eatingSpellID or 0
					row.eating:SetText(eatingID > 0 and ("Eating timer: " .. (C_Spell.GetSpellName(eatingID) or "Unknown effect") .. " (" .. eatingID .. ")")
						or "Eating timer: automatic Food / Food & Drink detection. Select Eating effect only for an unrecognized effect.")
				end
				if key == "weapon" or key == "weaponOffHand" then
					row.buff:SetText((config.enchantID or 0) > 0 and ("Required coating ID: " .. config.enchantID) or "Accepts any temporary coating until you learn an exact match.")
				elseif row.acceptedRows then
					local ids = feature:GetAcceptedBuffs(key)
					row.buff:SetText(#ids > 0 and ("Acceptable " .. key .. " buffs (" .. #ids .. "): hide reminder when any one meets duration.")
						or "No acceptable buffs yet. Add a genuine Well Fed / Flask effect while active.")
					for index, buffID in ipairs(ids) do
						local entry = row.acceptedRows[index]
						if not entry then
							entry = CreateFrame("Frame", nil, row.list); entry:SetSize(440, 24); entry:SetPoint("TOPLEFT", 0, -(index - 1) * 24)
							entry.Name = entry:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
							entry.Name:SetPoint("LEFT", 2, 0); entry.Name:SetWidth(340); entry.Name:SetJustifyH("LEFT"); entry.Name:SetWordWrap(false)
							local remove = CreateFrame("Button", nil, entry, "UIPanelButtonTemplate")
							remove:SetSize(76, 22); remove:SetPoint("RIGHT", -2, 0); remove:SetText("Remove")
							remove:SetScript("OnClick", function()
								local kept = {}; for _, accepted in ipairs(feature:GetAcceptedBuffs(key)) do if accepted ~= entry.buffID then kept[#kept + 1] = accepted end end
								feature:SetAcceptedBuffs(key, kept); panel._buiRefreshDungeonPreparation()
							end)
							row.acceptedRows[index] = entry
						end
						entry.buffID = buffID; entry.Name:SetText(MenuIcon(C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(buffID)) .. (C_Spell.GetSpellName(buffID) or "Unknown buff") .. " (" .. buffID .. ")"); entry:Show()
					end
					for index = #ids + 1, #row.acceptedRows do row.acceptedRows[index]:Hide() end
					local height = math.max(90, #ids * 24); row.list:SetHeight(height)
					row.scroll:SetVerticalScroll(math.min(row.scroll:GetVerticalScroll(), height - 90))
				else
					local buffID = config.buffSpellID or 0
					row.buff:SetText(buffID > 0 and ("Acceptable buff: " .. (C_Spell.GetSpellName(buffID) or "Unknown spell") .. " (" .. buffID .. ")") or "No acceptable buff selected. Apply the desired item, then select its resulting buff.")
				end
			end
		end
		NS.RefreshDungeonPreparationSettings = panel._buiRefreshDungeonPreparation
		panel._buiRefreshDungeonPreparation()
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "generalUtility", "General Utility")
		local content = section.Content
		local y = -4
		local function ApplyUtility()
			local feature = NS.Features and NS.Features.GeneralUtility
			if feature and feature.RefreshSettings then feature:RefreshSettings() end
			if panel._buiRefreshGeneralUtilityEnabledState then panel._buiRefreshGeneralUtilityEnabledState() end
		end
		panel._buiGeneralUtilityEnable = CreateCheckbox(content, "Enable general utility row",
			"Shows Bloodlust and combat resurrection in a separate movable row, independently of Blizzard's Cooldown Manager viewers.",
			"enableGeneralUtility", y, 16, ApplyUtility)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiGeneralUtilityEnable
		y = y - 30
		y = ResourceNote(content, ResourceScopeNote() .. " Uses Utility CDM artwork and text styling, with independent size and placement. Bloodlust still shows active buff, lockout, then readiness.", y, 40)
		y = ResourceHeading(content, "Trackers", y)
		panel._buiGeneralUtilityBloodlust = CreateCheckbox(content, "Track Bloodlust readiness",
			"Shows the active Bloodlust duration, then the lockout duration, and finally a ready icon.",
			"cooldownManagerBloodlustLockout", y, 32, ApplyUtility)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiGeneralUtilityBloodlust
		y = y - 30
		panel._buiGeneralUtilityBattleRes = CreateCheckbox(content, "Track combat resurrection charges",
			"Shows shared combat resurrection charges and recharge time in raids and active Mythic+ runs.",
			"cooldownManagerBattleRes", y, 32, ApplyUtility)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiGeneralUtilityBattleRes
		y = ResourceHeading(content, "Appearance", y - 42)
		panel._buiGeneralUtilitySliders = {}
		for _, option in ipairs({
			{ "generalUtilityIconSize", "Icon size", 24, 64, 40 },
			{ "generalUtilitySpacing", "Icon spacing", 0, 16, 4 },
		}) do
			local key, label, minimum, maximum, default = unpack(option)
			local slider = CreateResourceSlider(content, key, label, minimum, maximum, default, y,
				ApplyUtility, { targeted = true })
			panel._buiGeneralUtilitySliders[#panel._buiGeneralUtilitySliders + 1] = slider
			y = y - 50
		end
		y = ResourceHeading(content, "Placement", y)
		panel._buiGeneralUtilityLocked = CreateCheckbox(content, "Lock position",
			"Unlock to show the drag handle and dim previews. Lock after dragging the row into place.", "generalUtilityLocked", y, 32, ApplyUtility)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiGeneralUtilityLocked
		if NS.AddonEditMode then panel._buiGeneralUtilityLocked:Hide() end
		y = ResourceNote(content, NS.AddonEditMode and "Placement and live appearance: Esc > Edit Mode > select BetterUI General Utility. Use Apply BetterUI to save; closing without applying discards edits." or "Unlocked: selected trackers have dim placement previews when unavailable. Locked: combat resurrection follows native group-content eligibility; Bloodlust retains its ready icon.", y - 32, 54)
		local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		reset:SetPoint("TOPLEFT", 32, y)
		reset:SetSize(140, 22)
		reset:SetText("Reset position")
		reset:SetScript("OnClick", function()
			local feature = NS.Features and NS.Features.GeneralUtility
			if feature then feature:ResetPosition() end
		end)
		y = y - 40
		panel._buiRefreshGeneralUtilityEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enableGeneralUtility and true or false
			SetCheckboxEnabled(panel._buiGeneralUtilityLocked, enabled)
			SetCheckboxEnabled(panel._buiGeneralUtilityBloodlust, enabled)
			SetCheckboxEnabled(panel._buiGeneralUtilityBattleRes, enabled)
			for _, slider in ipairs(panel._buiGeneralUtilitySliders) do slider:RefreshResourceValue(enabled) end
			reset:SetEnabled(enabled)
		end
		panel._buiRefreshGeneralUtilityEnabledState()
		section:SetContentHeight(-y + 4)
	end

	local function BuildPartyAuraSection(feature, offensive)
		local prefix = offensive and "partyOffensive" or "partyDefensive"
		local enableKey = offensive and "enablePartyOffensives" or "enablePartyDefensives"
		local section = CreateCollapsibleSection(panel, root, offensive and "partyOffensives" or "partyDefensives", offensive and "Party Damage Cooldowns" or "Party Defensives")
		local content, y = section.Content, -4
		local selected, rows, sliders = "ROGUE", {}, {}
		local function Editable() return not InCombatLockdown() and content:IsVisible() end
		local function Edit(callback) return function(...) if Editable() then return callback(...) end end end
		local RefreshControls
		local function Changed() feature:RefreshSettings(); if RefreshControls then RefreshControls() end end
		local enable = CreateCheckbox(content, offensive and "Show selected active party damage cooldowns" or "Show selected active party defensives", "Shows selected active buffs on compact (raid-style) party frames. Works without the unit-frame reskin. Regular party frames and raid groups are excluded.", enableKey, y, 16, Changed)
		panel._buiChecks[#panel._buiChecks + 1] = enable
		y = ResourceNote(content, offensive and "Separate damage-buff display, on the left by default. Account-wide, with independent spell selections and layout. Shows buffs while active, not party cooldown readiness or pet-only summons. Edit Mode provides a solo preview."
			or "Requires raid-style party frames. Selected defensives replace Blizzard's centered indicator by default. Account-wide presets, including Cloak, Feint and Evasion. Edit Mode previews work solo. These track active buffs, not cooldown availability.", y - 34, 64)
		local replace
		if not offensive then
			replace = CreateCheckbox(content, "Hide Blizzard's large centered defensive icon", "Enabled by default with this display. Suppresses the native centered defensive indicator on compact party members. Normal buff/debuff slots stay intact. Disabling this display or entering a raid restores the native setting; combat changes wait until combat ends.", "partyDefensiveReplaceNative", y, 16, Changed)
			panel._buiChecks[#panel._buiChecks + 1] = replace
			y = y - 38
		end
		for _, option in ipairs({ { prefix .. "IconSize", "Icon size", 12, 36, 20 }, { prefix .. "MaxIcons", "Maximum simultaneous icons", 1, 12, offensive and 4 or 8 }, { prefix .. "Columns", "Columns", 1, 12, offensive and 1 or 12 }, { prefix .. "OffsetX", "Horizontal offset from chosen placement", -200, 200, 0 }, { prefix .. "OffsetY", "Vertical offset", -200, 200, 0 } }) do
			sliders[#sliders + 1] = CreateResourceSlider(content, option[1], option[2], option[3], option[4], option[5], y - 8, Changed, { targeted = true })
			y = y - 52
		end
		local function Button(text, width, x, offset, callback)
			local button = NS.ReminderStyle.Button(content, text, width, 24)
			button:SetPoint("TOPLEFT", content, "TOPLEFT", x, offset); button:SetSize(width, 24); button:SetText(text); button:SetScript("OnClick", Edit(callback)); return button
		end
		local fillOrder = Button("Fill order: row first", 240, 16, y, function(self)
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_PARTY_AURA_FILL_ORDER") end
				for _, option in ipairs({ { "row", "Row first (across, then down)" }, { "column", "Column first (down, then across)" } }) do
					local value = option[1]
					menu:CreateRadio(option[2], function() return ((NS.DB or BetterUIDB or {})[prefix .. "FillOrder"] or (offensive and "column" or "row")) == value end, Edit(function()
						local db = NS.DB or BetterUIDB
						if db[prefix .. "FillOrder"] ~= value then db[prefix .. "FillOrder"] = value; Changed() end
					end))
				end
			end)
		end)
		local placement = Button("Placement: inside frame", 240, 268, y, function(self)
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_PARTY_AURA_PLACEMENT") end
				for _, option in ipairs({ { "left", "Outside frame (left edge)" }, { "inside", "Inside frame (centered grid)" }, { "outside", "Outside frame (right edge)" } }) do
					local value = option[1]
					menu:CreateRadio(option[2], function() return ((NS.DB or BetterUIDB or {})[prefix .. "Placement"] or (offensive and "left" or "inside")) == value end,
						Edit(function() local db = NS.DB or BetterUIDB; if db[prefix .. "Placement"] ~= value then db[prefix .. "Placement"] = value; Changed() end end))
				end
			end)
		end)
		local alignment
		if offensive then
			y = y - 32
			alignment = Button("Alignment: right", 240, 16, y, function(self)
				MenuUtil.CreateContextMenu(self, function(_, menu)
					if menu.SetTag then menu:SetTag("MENU_BETTERUI_PARTY_AURA_ALIGNMENT") end
					for _, option in ipairs({ { "right", "Right aligned (grow left)" }, { "left", "Left aligned (grow right)" } }) do
						local value = option[1]
						menu:CreateRadio(option[2], function() return ((NS.DB or BetterUIDB or {}).partyOffensiveAlignment or "right") == value end,
							Edit(function() local db = NS.DB or BetterUIDB; if db.partyOffensiveAlignment ~= value then db.partyOffensiveAlignment = value; Changed() end end))
					end
				end)
			end)
		end
		y = ResourceNote(content, "Row first fills across your columns, then down. Column first fills down, then across; rows per column = maximum icons divided by columns, rounded up. Both layouts appear in Edit Mode's Party Frames preview.", y - 34, 56)
		y = ResourceHeading(content, offensive and "Damage-buff selection" or "Defensive selection", y - 8)
		local chooseClass = Button("Rogue", 200, 16, y, function(self)
			MenuUtil.CreateContextMenu(self, function(_, menu)
				if menu.SetTag then menu:SetTag("MENU_BETTERUI_PARTY_AURA_CLASS") end
				for _, class in ipairs(feature.classes) do
					local key = class[1]
					menu:CreateRadio((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key]) or class[2], function() return selected == key end,
						Edit(function() selected = key; RefreshControls() end))
				end
				menu:CreateRadio("Additional spells", function() return selected == "CUSTOM" end, Edit(function() selected = "CUSTOM"; RefreshControls() end))
			end)
		end)
		Button("Select all", 100, 228, y, function() feature:SelectClass(selected, true); RefreshControls() end)
		Button("Select none", 100, 340, y, function() feature:SelectClass(selected, false); RefreshControls() end)
		y = y - 36
		local input = CreateFrame("EditBox", nil, content, "InputBoxTemplate"); input:SetPoint("TOPLEFT", 20, y); input:SetSize(280, 24); input:SetAutoFocus(false)
		local status = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); status:SetPoint("TOPLEFT", 20, y - 28); status:SetPoint("RIGHT", content, "RIGHT", -16, 0); status:SetJustifyH("LEFT")
		Button("Add buff name / spell link / ID", 220, 316, y, function()
			if feature:AddSpell(input:GetText()) then selected = "CUSTOM"; input:SetText(""); input:ClearFocus(); status:SetText("Added to Additional spells."); RefreshControls()
			else status:SetText("Unknown spell or 64 custom-spell limit; your input is unchanged.") end
		end)
		input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		content:HookScript("OnHide", function() input:ClearFocus() end)
		y = ResourceNote(content, "Choose a class to configure its presets; the row uses your combined selections for every party member. Add missing helpful buff effects by name/link/ID. Effects without a lasting buff on the player cannot appear. Settings edits apply outside combat.", y - 58, 60)
		local top = y
		RefreshControls = function()
			local db = NS.DB or BetterUIDB or {}
			for _, slider in ipairs(sliders) do slider:RefreshResourceValue(db[enableKey] and true or false) end
			fillOrder:SetText("Fill order: " .. ((db[prefix .. "FillOrder"] or (offensive and "column" or "row")) == "column" and "column first" or "row first"))
			fillOrder:SetEnabled(db[enableKey] and true or false)
			local currentPlacement = db[prefix .. "Placement"] or (offensive and "left" or "inside")
			placement:SetText("Placement: " .. (currentPlacement == "left" and "left of frame" or currentPlacement == "outside" and "right of frame" or "inside frame"))
			placement:SetEnabled(db[enableKey] and true or false)
			if alignment then
				alignment:SetText("Alignment: " .. (db.partyOffensiveAlignment == "left" and "left" or "right"))
				alignment:SetEnabled(db[enableKey] and true or false)
			end
			if replace then SetCheckboxEnabled(replace, db[enableKey] and true or false) end
			local className = "Additional spells"
			for _, class in ipairs(feature.classes) do if class[1] == selected then className = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[selected]) or class[2] end end
			chooseClass:SetText(className)
			local spells = feature:GetSpells(selected)
			for index, spell in ipairs(spells) do
				local row = rows[index]
				if not row then
					row = CreateFrame("Frame", nil, content); rows[index] = row
					row:SetPoint("TOPLEFT", 16, top - (index - 1) * 32); row:SetSize(540, 30)
					row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"); row.check:SetPoint("LEFT", 0, 0)
					row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(24, 24); row.icon:SetPoint("LEFT", 32, 0)
					row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.label:SetPoint("LEFT", 62, 0); row.label:SetJustifyH("LEFT")
					row.remove = NS.ReminderStyle.Button(row, "Remove", 80, 24); row.remove:SetPoint("RIGHT")
				end
				local id = spell[1]
				local info = C_Spell.GetSpellInfo(id)
				local name, icon = "Spell #" .. id, 134400
				if not (issecretvalue and issecretvalue(info)) and info then
					if not (issecretvalue and issecretvalue(info.name)) and type(info.name) == "string" then name = info.name end
					if not (issecretvalue and issecretvalue(info.iconID)) then icon = info.iconID or icon end
				end
				row.check:SetChecked(feature:IsSelected(id)); row.icon:SetTexture(icon); row.label:SetText(name)
				row.check:SetScript("OnClick", Edit(function(self) feature:SetSelected(id, self:GetChecked() and true or false) end))
				row.remove:SetShown(selected == "CUSTOM"); row.remove:SetScript("OnClick", Edit(function() feature:RemoveSpell(id); RefreshControls() end))
				row:Show()
			end
			for index = #spells + 1, #rows do rows[index]:Hide() end
			section:SetContentHeight(-top + math.max(1, #spells) * 32 + 8)
		end
		panel[offensive and "_buiRefreshPartyOffensives" or "_buiRefreshPartyDefensives"] = RefreshControls
		RefreshControls()
	end
	if NS.Features.PartyDefensives then BuildPartyAuraSection(NS.Features.PartyDefensives, false) end
	if NS.Features.PartyOffensives then BuildPartyAuraSection(NS.Features.PartyOffensives, true) end

	if NS.Features.CustomUtility then
		local section = CreateCollapsibleSection(panel, root, "customUtility", "Custom Utility Displays")
		local feature, content, y = NS.Features.CustomUtility, section.Content, -4
		local dependents = {}
		local RefreshControls
		local function Changed() feature:RefreshSettings() end
		local function Check(label, tooltip, key, dependent)
			local check = CreateCheckbox(content, label, tooltip, key, y, 16, Changed)
			panel._buiChecks[#panel._buiChecks + 1] = check
			if dependent then dependents[#dependents + 1] = check end
			y = y - 30
		end
		Check("Enable custom utility displays", "Independent display-only spell/item trackers. Your existing action bars and keybinds are unchanged.", "enableCustomUtility")
		local scope
		local placement = NS.AddonEditMode and " Move/resize each group in Esc > Edit Mode. The manager edits contents and glows." or " Manage groups, entries, appearance and glow settings in one editor. Unlock to move displays in-game."
		y, scope = ResourceNote(content, feature:GetScopeText() .. placement, y, 52)
		if not NS.AddonEditMode then Check("Lock group positions", "Hides drag headers and empty preview slots. Existing entries still show cooldowns and glows.", "customUtilityLocked", true) end
		Check("Show icon tooltips", "Allows hover tooltips on custom utility icons. Native contextual pings work independently of this option. Normal clicks pass through and never cast/use anything.", "customUtilityShowTooltips", true)
		Check("Use Midnight potion icons", "Uses Silvermoon Health Potion and Light's Potential artwork for generic Health/Combat potion categories. Uncheck to restore Blizzard's generic icons. Cooldown tracking is unchanged.", "customUtilityModernPotionIcons", true)
		local briefDuration = CreateResourceSlider(content, "customUtilityReadyGlowSeconds", "Brief ready glow (seconds)", 1, 10, 3, y - 10, Changed, { targeted = true })
		y = y - 62
		local manage = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		manage:SetPoint("TOPLEFT", 16, y); manage:SetSize(260, 28); manage:SetText("Manage groups and cooldowns")
		manage:SetScript("OnClick", function() feature:OpenEditor() end)
		y = ResourceNote(content, "One editor contains Group 1, Group 2 and any groups you add. Select a group to change its layout; select an icon to change its glow. Search and add entries in the same window.", y - 38, 60)
		RefreshControls = function()
			scope:SetText(feature:GetScopeText() .. placement)
			local enabled = (NS.DB or BetterUIDB or {}).enableCustomUtility and true or false
			briefDuration:RefreshResourceValue(enabled)
			for _, check in ipairs(dependents) do SetCheckboxEnabled(check, enabled) end
		end
		section:SetContentHeight(-y + 8)
		feature.settingsRefresh = function() if panel:IsShown() then RefreshControls() end end
		panel._buiRefreshCustomUtility = RefreshControls
		RefreshControls()
	end
	if NS.Features.TrackedBuffs then
		local section = CreateCollapsibleSection(panel, root, "trackedBuffs", "Tracked Buffs")
		local content, feature = section.Content, NS.Features.TrackedBuffs
		local check = CreateCheckbox(content, "Enable independent tracked-buff views", "Player buffs in multiple icon/bar groups, independent of Blizzard's viewer. Saved per character.", "enableTrackedBuffs", -4, 16, function() feature:RefreshSettings() end)
		panel._buiChecks[#panel._buiChecks + 1] = check
		local manage = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		manage:SetPoint("TOPLEFT", 16, -42); manage:SetSize(260, 28); manage:SetText("Manage tracked-buff groups")
		manage:SetScript("OnClick", function() feature:OpenManager() end)
		ResourceNote(content, "Add independent groups, select icons or bars, and configure each buff's active/stack glow, color and pulse. Move/resize groups in Esc > Edit Mode.", -82, 64)
		section:SetContentHeight(156)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "spellHistory", "Spell History")
		local content = section.Content
		local y = -4
		local function ApplySpellHistory()
			local feature = NS.Features and NS.Features.SpellHistory
			if feature and feature.RefreshSettings then feature:RefreshSettings() end
			if panel._buiRefreshSpellHistoryEnabledState then panel._buiRefreshSpellHistoryEnabledState() end
		end

		panel._buiSpellHistoryEnable = CreateCheckbox(
			content,
			"Enable spell history",
			"Shows recent successful player-initiated spell casts and item-use spells, with time between actions.",
			"enableSpellHistory",
			y, 16, ApplySpellHistory
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiSpellHistoryEnable
		y = y - 30
		y = ResourceNote(content, ResourceScopeNote() .. " Recent actions appear as an icon row. This is an action history, not a damage log.", y)
		y = ResourceHeading(content, "Recording", y)

		panel._buiSpellHistoryLocationChecks = {}
		local locations = {
			{ "Record in the world", "spellHistoryRecordWorld" },
			{ "Record in dungeons", "spellHistoryRecordDungeons" },
			{ "Record in raids", "spellHistoryRecordRaids" },
			{ "Record in arenas", "spellHistoryRecordArenas" },
			{ "Record in battlegrounds", "spellHistoryRecordBattlegrounds" },
		}
		for i = 1, #locations do
			local option = locations[i]
			local checkbox = CreateCheckbox(
				content,
				option[1],
				"Allow spell history recording in this content type.",
				option[2],
				y,
				32, ApplySpellHistory
			)
			panel._buiSpellHistoryLocationChecks[#panel._buiSpellHistoryLocationChecks + 1] = checkbox
			panel._buiChecks[#panel._buiChecks + 1] = checkbox
			y = y - 28
		end
		y = ResourceHeading(content, "Appearance", y - 12)
		panel._buiSpellHistoryIconSize = CreateResourceSlider(content, "spellHistoryIconSize", "Icon size", 24, 64, 38, y,
			ApplySpellHistory, { targeted = true })
		y = y - 50
		panel._buiSpellHistoryQueueSize = CreateResourceSlider(content, "spellHistoryQueueSize", "Visible icons", 3, 12, 6, y,
			ApplySpellHistory, { targeted = true })
		y = y - 50
		y = ResourceHeading(content, "Placement", y)
		panel._buiSpellHistoryLocked = CreateCheckbox(content, "Lock position", "Unlock to drag the row and show dim empty slots for positioning.",
			"spellHistoryLocked", y, 32, ApplySpellHistory)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiSpellHistoryLocked
		if NS.AddonEditMode then panel._buiSpellHistoryLocked:Hide() end
		y = ResourceNote(content, NS.AddonEditMode and "Placement and live appearance: Esc > Edit Mode > select BetterUI Spell History. Empty slots preview there; outside editing the row follows recording visibility. Apply BetterUI saves your edits." or "Unlocked: dim preview slots remain visible for placement. Locked: the row hides when empty or outside selected content.", y - 32, 54)

		local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		reset:SetSize(140, 22)
		reset:SetPoint("TOPLEFT", 32, y)
		reset:SetText("Reset position")
		reset:SetScript("OnClick", function()
			local feature = NS.Features and NS.Features.SpellHistory
			if feature and feature.ResetPosition then
				feature:ResetPosition()
			end
		end)
		panel._buiSpellHistoryReset = reset
		y = y - 40

		panel._buiRefreshSpellHistoryEnabledState = function()
			local enabled = (_G.BetterUIDB or {}).enableSpellHistory and true or false
			SetCheckboxEnabled(panel._buiSpellHistoryLocked, enabled)
			for i = 1, #panel._buiSpellHistoryLocationChecks do
				SetCheckboxEnabled(panel._buiSpellHistoryLocationChecks[i], enabled)
			end
			panel._buiSpellHistoryIconSize:RefreshResourceValue(enabled)
			panel._buiSpellHistoryQueueSize:RefreshResourceValue(enabled)
			panel._buiSpellHistoryReset:SetEnabled(enabled)
		end
		panel._buiSpellHistoryEnable:HookScript("OnClick", panel._buiRefreshSpellHistoryEnabledState)
		panel._buiRefreshSpellHistoryEnabledState()
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "mythicPlus", "Mythic+")
		local content = section.Content
		local y = -4

		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Enable Mythic+ timer enhancements",
			"Styles the Mythic+ timer, calculates enemy forces to two decimal places from Blizzard's weighted count and total, and adds a pre-run countdown preview. The Objective Tracker setting applies the same visual style to all tracked content.",
			"enableMythicPlusTimer",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(content,
			"Show elapsed / time limit", "Displays key time as elapsed / limit (12:34 / 34:00) instead of remaining time. Requires Mythic+ timer enhancements; the pre-run countdown and expired warning are unchanged.",
			"mythicPlusElapsedTimer", y, 32, function()
				local feature = NS.Features.MythicPlusTimer
				if feature then feature:RefreshClockFormat() end
			end)
		y = y - 30

		panel._buiMythicPlusEnable = CreateCheckbox(
			content,
			"Enable Mythic+ Group Finder tweaks",
			"Enhances Mythic+ dungeon icons with earned portals and optional run and keystone details.",
			"enableMythicPlusTweaks",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMythicPlusEnable
		y = y - 30

		panel._buiMythicPlusStats = CreateCheckbox(
			content,
			"Show level / time / score on icons",
			"Renders best run level, clear time, and dungeon score on each icon.",
			"mythicPlusShowRunStats",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMythicPlusStats
		y = y - 30

		panel._buiMythicPlusKeyHighlight = CreateCheckbox(
			content,
			"Highlight your owned keystone",
			"Adds a gold border to your keystone's dungeon icon and its level to the tooltip.",
			"mythicPlusHighlightOwnedKeystone",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMythicPlusKeyHighlight

		panel._buiRefreshMythicPlusEnabledState = function()
			local db = _G.BetterUIDB or {}
			local enabled = db.enableMythicPlusTweaks and true or false
			SetCheckboxEnabled(panel._buiMythicPlusStats, enabled)
			SetCheckboxEnabled(panel._buiMythicPlusKeyHighlight, enabled)
		end

		panel._buiMythicPlusEnable:HookScript("OnClick", panel._buiRefreshMythicPlusEnabledState)
		panel._buiRefreshMythicPlusEnabledState()
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "equipmentAudit", "Equipment Audit")
		local content = section.Content
		local y = -4

		panel._buiEquipmentAuditOptions = {}
		panel._buiEquipmentAuditEnable = CreateCheckbox(
			content,
			"Enable equipment audit",
			"Shows item levels, enchant badges, and socket indicators on character and inspect frames.",
			"enableCharacterEquipmentAudit",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiEquipmentAuditEnable
		y = y - 30

		local options = {
			{
				label = "Show item levels",
				tooltip = "Show item level text on equipped items.",
				key = "equipmentAuditShowItemLevels",
			},
			{
				label = "Show average item level",
				tooltip = "Show Blizzard's equipped average item level on character and inspect panels.",
				key = "equipmentAuditShowAverageItemLevel",
			},
			{
				label = "Show item levels in bags",
				tooltip = "Show item level text on equippable items in your bags.",
				key = "equipmentAuditShowBagItemLevels",
			},
			{
				label = "Show enchant indicators",
				tooltip = "Show enchant badges on enchanted items.",
				key = "equipmentAuditShowEnchants",
			},
			{
				label = "Show socket indicators",
				tooltip = "Show gem and empty-socket indicators.",
				key = "equipmentAuditShowSockets",
			},
			{
				label = "Enable on Character frame",
				tooltip = "Show equipment audit information on your character panel.",
				key = "equipmentAuditShowCharacterFrame",
			},
			{
				label = "Enable on Inspect frame",
				tooltip = "Show equipment audit information when inspecting another player.",
				key = "equipmentAuditShowInspectFrame",
			},
		}

		for i = 1, #options do
			local option = options[i]
			local cb = CreateCheckbox(content, option.label, option.tooltip, option.key, y, 32)
			panel._buiEquipmentAuditOptions[#panel._buiEquipmentAuditOptions + 1] = cb
			panel._buiChecks[#panel._buiChecks + 1] = cb
			y = y - 28
		end

		panel._buiRefreshEquipmentAuditEnabledState = function()
			local enabled = _G.BetterUIDB and _G.BetterUIDB.enableCharacterEquipmentAudit and true or false
			for i = 1, #panel._buiEquipmentAuditOptions do
				SetCheckboxEnabled(panel._buiEquipmentAuditOptions[i], enabled)
			end
		end

		panel._buiEquipmentAuditEnable:HookScript("OnClick", panel._buiRefreshEquipmentAuditEnabledState)
		panel._buiRefreshEquipmentAuditEnabledState()
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "merchantAssistant", "Merchant Assistant")
		local content = section.Content
		local y = -4

		panel._buiMerchantEnable = CreateCheckbox(
			content,
			"Enable Merchant Assistant",
			"Run selected selling and repair actions when a merchant opens.",
			"enableMerchantAssistant",
			y
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMerchantEnable
		y = y - 30

		panel._buiMerchantSellJunk =
			CreateCheckbox(content, "Automatically sell junk", "Sell all poor-quality items.", "merchantSellJunk", y, 32)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMerchantSellJunk
		y = y - 28

		panel._buiMerchantAutoRepair = CreateCheckbox(
			content,
			"Automatically repair equipment",
			"Repair all damaged equipment when possible.",
			"merchantAutoRepair",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMerchantAutoRepair
		y = y - 28

		panel._buiMerchantGuildRepair = CreateCheckbox(
			content,
			"Prefer guild repair funds",
			"Use available guild repair funds before personal money.",
			"merchantUseGuildRepair",
			y,
			32
		)
		panel._buiChecks[#panel._buiChecks + 1] = panel._buiMerchantGuildRepair

		panel._buiRefreshMerchantEnabledState = function()
			local db = _G.BetterUIDB or {}
			local enabled = db.enableMerchantAssistant and true or false
			SetCheckboxEnabled(panel._buiMerchantSellJunk, enabled)
			SetCheckboxEnabled(panel._buiMerchantAutoRepair, enabled)
			SetCheckboxEnabled(panel._buiMerchantGuildRepair, enabled and db.merchantAutoRepair and true or false)
		end

		panel._buiMerchantEnable:HookScript("OnClick", panel._buiRefreshMerchantEnabledState)
		panel._buiMerchantAutoRepair:HookScript("OnClick", panel._buiRefreshMerchantEnabledState)
		panel._buiRefreshMerchantEnabledState()
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "talkingHead", "Dialogue & Cinematics")
		local content = section.Content
		local y = -4

		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Hide in the world",
			"Immediately dismisses Talking Head dialogue in non-instanced outdoor content.",
			"hideTalkingHeadInWorld",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Hide in dungeons",
			"Immediately dismisses Talking Head dialogue in party instances.",
			"hideTalkingHeadInDungeons",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Hide in raids",
			"Immediately dismisses Talking Head dialogue in raid instances.",
			"hideTalkingHeadInRaids",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Hide in delves",
			"Immediately dismisses Talking Head dialogue while a delve is in progress. Ordinary scenarios are unchanged.",
			"hideTalkingHeadInDelves",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Hide in PvP",
			"Immediately dismisses Talking Head dialogue in arenas and battlegrounds. Outdoor War Mode follows the world option.",
			"hideTalkingHeadInPvP",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Skip dungeon cinematics",
			"Skips cancellable in-engine cinematics, cancellable scenes and pre-rendered movies in party instances. Non-cancellable scenes and vehicle rides are unchanged.",
			"skipDungeonCinematics",
			y
		)
		y = y - 30
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			content,
			"Skip raid cinematics",
			"Skips cancellable in-engine cinematics, cancellable scenes and pre-rendered movies in raid instances. Non-cancellable scenes and vehicle rides are unchanged.",
			"skipRaidCinematics",
			y
		)
		y = y - 30
		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "actionBars", "Action Bar Control Center")
		local content = section.Content
		local y = -4
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(content, "Hide stance / shapeshift bar",
			"Hides the native stance/form bar and its click targets. Native stance keybindings still work. Changes defer until combat ends; unchecking restores the original parent and Edit Mode placement.",
			"hideStanceBar", y, 16, function()
				local feature = NS.Features.StanceBarHider
				if feature then
					if (NS.DB or BetterUIDB).hideStanceBar then feature:Enable() else feature:Disable() end
				end
			end)
		y = y - 32

		local description = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		description:SetPoint("TOPLEFT", 16, y)
		description:SetText("Choose which adjustments apply to each Blizzard action bar.")
		y = y - 30

		local barHeader = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		barHeader:SetPoint("TOPLEFT", 24, y)
		barHeader:SetText("Action bar")

		local borderHeader = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		borderHeader:SetPoint("TOPLEFT", 190, y)
		borderHeader:SetText("Hide border")

		local macroHeader = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		macroHeader:SetPoint("TOPLEFT", 292, y)
		macroHeader:SetText("Hide macro")

		local clickHeader = content:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		clickHeader:SetPoint("TOPLEFT", 394, y)
		clickHeader:SetText("Click-through")
		y = y - 24

		local columns = {
			{
				key = "hideActionBarBorders",
				x = 210,
				tooltip = "Hide the decorative border around buttons on Action Bar %d.",
			},
			{
				key = "hideActionBarMacroText",
				x = 310,
				tooltip = "Hide macro names on Action Bar %d.",
			},
			{
				key = "clickThroughActionBars",
				x = 420,
				tooltip = "Prevent mouse clicks from activating buttons on Action Bar %d. Keybinds still work.",
			},
		}

		for barID = 1, 8 do
			local label = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
			label:SetPoint("TOPLEFT", 24, y - 5)
			label:SetText(barID == 1 and "Action Bar 1 (Main)" or ("Action Bar %d"):format(barID))

			for column = 1, #columns do
				local option = columns[column]
				local cb = CreateActionBarCheckbox(
					content,
					option.key,
					barID,
					option.x,
					y,
					option.tooltip:format(barID)
				)
				panel._buiActionBarChecks[#panel._buiActionBarChecks + 1] = cb
			end

			y = y - 28
		end

		y = y - 8
		section:SetContentHeight(-y + 4)
	end

	if NS.Features.PullCountdown then
		local feature = NS.Features.PullCountdown
		local section = CreateCollapsibleSection(panel, root, "pullCountdown", "Pull countdown")
		local content = section.Content
		local function Apply()
			if not InCombatLockdown() and content:IsVisible() then
				feature:RefreshSettings()
				if panel._buiRefreshPullCountdown then panel._buiRefreshPullCountdown() end
			end
		end
		local enable = CreateCheckbox(content, "Minimal final-five countdown", "Small white outlined numbers and native countdown ticks only for the final five seconds. The native finish cue remains. Out of combat only.", "enablePullCountdown", -4, nil, Apply)
		local timeline = CreateCheckbox(content, "Show pull in Blizzard's Boss Timeline", "Mirrors received native group countdowns as a local Pull event for their full duration. Each recipient needs this bridge and their timeline enabled; other boss mods control their own presentation.", "pullCountdownTimeline", -38, 32, Apply)
		local lock = CreateCheckbox(content, "Lock countdown position", "Unlock for a static 5 preview and drag it; lock again for gameplay.", "pullCountdownLocked", -72, 32, Apply)
		if NS.AddonEditMode then lock:Hide() end
		for _, check in ipairs({ enable, timeline, lock }) do panel._buiChecks[#panel._buiChecks + 1] = check end
		local size = CreateResourceSlider(content, "pullCountdownFontSize", "Countdown text size", 16, 64, 32, -122, Apply, { targeted = true })
		local activate = NS.ReminderStyle.Button(content, "Enable Blizzard Boss Timeline", 260, 24); activate:SetPoint("TOPLEFT", 32, -184)
		activate:SetScript("OnClick", function() if not InCombatLockdown() and content:IsVisible() then feature:EnableTimeline() end end)
		local reset = NS.ReminderStyle.Button(content, "Reset position", 140, 24); reset:SetPoint("TOPLEFT", 302, -184)
		reset:SetScript("OnClick", function() if not InCombatLockdown() and content:IsVisible() then feature:ResetPosition() end end)
		local _, help = ResourceNote(content, "Esc > Edit Mode edits placement, font and the Mythic+ preparation style. Pull timers: final-five ticks. M+ preparation: white 10-to-1 with native audio. /buipull 10 starts; /buipull 0 cancels. Recipients need their own bridge for the timeline bar.", 0, 72)
		help:ClearAllPoints(); help:SetPoint("TOPLEFT", activate, "BOTTOMLEFT", 0, -12)
		panel._buiRefreshPullCountdown = function()
			local enabled = NS.DB.enablePullCountdown == true
			SetCheckboxEnabled(timeline, enabled); SetCheckboxEnabled(lock, enabled); size:RefreshResourceValue(enabled); reset:SetEnabled(enabled)
		end
		panel._buiRefreshPullCountdown(); section:SetContentHeight(310)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "performance", "Performance Monitor")
		local content = section.Content
		local y = -4
		local function ApplyPerformance()
			if InCombatLockdown() or not content:IsVisible() then return end
			local feature = NS.Features and NS.Features.Performance
			if feature and feature.RefreshSettings then feature:RefreshSettings() end
			if panel._buiRefreshPerformanceEnabledState then panel._buiRefreshPerformanceEnabledState() end
		end
		local checks = {}
		local function AddCheck(key, label, tip, master)
			local check = CreateCheckbox(content, label, tip, key, y, master and 16 or 32, ApplyPerformance)
			panel._buiChecks[#panel._buiChecks + 1] = check
			if not master then checks[#checks + 1] = check end
			y = y - 30
			return check
		end
		panel._buiPerfEnable = AddCheck("enablePerformanceMonitor", "Enable performance monitor", "Movable FPS and latency text. General appearance and position are account-wide.", true)
		y = ResourceNote(content, "Account-wide settings. FPS and network latency are sampled at your chosen interval; no samples run when disabled or when all metrics are off.", y, 40)
		y = ResourceHeading(content, "Segments - order, visibility and text size", y)
		local definitions = {
			{ id = "fps", key = "perfShowFPS", name = "FPS" }, { id = "home", key = "perfShowHomeMS", name = "Home latency" },
			{ id = "world", key = "perfShowWorldMS", name = "World latency" }, { id = "time", key = "perfShowTime", name = "Local time (24h)" },
		}
		local rows = {}; panel._buiPerfSegmentRows = rows
		local function Order()
			local feature = NS.Features.Performance
			if feature and feature.GetOrder then return feature:GetOrder() end
			return { "fps", "home", "world", "time" }
		end
		local rowY = y
		for _, definition in ipairs(definitions) do
			local id = definition.id
			local row = CreateFrame("Frame", nil, content); row:SetHeight(54); row:SetPoint("LEFT"); row:SetPoint("RIGHT")
			local check = CreateCheckbox(row, definition.name, "Enable this segment. Size and order are saved independently; disabling preserves both.", definition.key, -4, 32, ApplyPerformance)
			panel._buiChecks[#panel._buiChecks + 1] = check; checks[#checks + 1] = check
			local slider = CreateFrame("Slider", nil, row, "OptionsSliderTemplate")
			slider:SetPoint("TOPLEFT", 235, -20); slider:SetWidth(130); slider:SetMinMaxValues(8, 32); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
			slider.Low:SetText("8"); slider.High:SetText("32")
			slider:SetScript("OnValueChanged", function(self, value)
				value = math.floor(value + .5); self.Text:SetText("Text size: " .. value)
				if self.refreshing or InCombatLockdown() or not content:IsVisible() then return end
				local db = NS.DB; if type(db.perfFontSizes) ~= "table" then db.perfFontSizes = {} end
				db.perfFontSizes[id] = value; ApplyPerformance()
			end)
			local entry = { frame = row, check = check, slider = slider }; rows[id] = entry
			for _, action in ipairs({ { "Up", -1, 390 }, { "Down", 1, 440 } }) do
				local button = NS.ReminderStyle.Button(row, action[1], 46, 24); button:SetPoint("TOPLEFT", action[3], -8)
				button:SetScript("OnClick", function()
					if InCombatLockdown() or not content:IsVisible() then return end
					local feature = NS.Features.Performance
					if feature and feature.MoveSegment then feature:MoveSegment(id, action[2]); panel._buiRefreshPerformanceEnabledState() end
				end)
				entry[action[1]] = button
			end
		end
		y = y - #definitions * 54
		panel._buiPerfIntervalSlider = CreateResourceSlider(content, "perfUpdateInterval", "Refresh interval (seconds)", 0.25, 2, 0.5, y - 14,
			ApplyPerformance, { targeted = true, step = 0.01, decimals = 2 })
		y = ResourceNote(content, "Example: 100fps  H 22ms  W 33ms  14:05. H/W appear only when both latencies are enabled. Clock uses local 24-hour time. Appearance changes do not restart sampling.", y - 66, 48)
		y = ResourceHeading(content, "Appearance", y)
		panel._buiPerfUseClassColor = AddCheck("perfUseClassColor", "Use class color", "Uncheck for white text.")
		panel._buiPerfVertical = AddCheck("perfVertical", "Stack metrics vertically", "Uncheck for a single horizontal line.")
		panel._buiPerfSpacing = CreateResourceSlider(content, "perfSegmentSpacing", "Space between segments", 0, 40, 8, y - 14, ApplyPerformance, { targeted = true })
		y = y - 66
		panel._buiPerfPadding = CreateResourceSlider(content, "perfPadding", "Outer padding", 0, 24, 2, y - 14, ApplyPerformance, { targeted = true })
		y = ResourceHeading(content, "Placement", y - 66)
		panel._buiPerfLocked = AddCheck("perfLocked", "Lock position", "Unlock and drag the text to reposition it.")
		if NS.AddonEditMode then
			panel._buiPerfLocked:Hide()
			y = ResourceNote(content, "Placement and segment appearance: Esc > Edit Mode > select BetterUI Performance Monitor. Apply BetterUI saves; closing without applying discards edits.", y, 54)
		end

	do
		local button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		button:SetSize(140, 22)
		button:SetPoint("TOPLEFT", 32, y)
		button:SetText("Reset position")
		button:SetScript("OnClick", function()
			local feature = NS.Features and NS.Features.Performance
			if feature and feature.ResetPosition then
				feature:ResetPosition()
			end
		end)
		panel._buiPerfResetButton = button
		y = y - 40
	end
		panel._buiRefreshPerformanceEnabledState = function()
			local db = _G.BetterUIDB or NS.DB or {}
			local enabled = db.enablePerformanceMonitor == true
			for _, check in ipairs(checks) do SetCheckboxEnabled(check, enabled) end
			local order = Order()
			for index, id in ipairs(order) do
				local entry = rows[id]; entry.frame:ClearAllPoints(); entry.frame:SetPoint("TOPLEFT", 0, rowY - (index - 1) * 54); entry.frame:SetPoint("TOPRIGHT", 0, rowY - (index - 1) * 54)
				local sizes = db.perfFontSizes
				local size = type(sizes) == "table" and tonumber(sizes[id]) or nil
				size = math.max(8, math.min(32, size or tonumber(db.perfFontSize) or 12))
				local feature = NS.Features.Performance
				if feature and feature.GetFontSize then size = feature:GetFontSize(id) end
				entry.slider.refreshing = true; entry.slider:SetValue(size); entry.slider.Text:SetText("Text size: " .. math.floor(size + .5)); entry.slider.refreshing = nil
				SetSliderEnabled(entry.slider, enabled); entry.Up:SetEnabled(enabled and index > 1); entry.Down:SetEnabled(enabled and index < #order)
			end
			panel._buiPerfSpacing:RefreshResourceValue(enabled); panel._buiPerfPadding:RefreshResourceValue(enabled)
			panel._buiPerfIntervalSlider:RefreshResourceValue(enabled and (db.perfShowFPS or db.perfShowHomeMS or db.perfShowWorldMS or db.perfShowTime) == true)
			panel._buiPerfResetButton:SetEnabled(enabled)
		end
		panel._buiRefreshPerformanceEnabledState()

		section:SetContentHeight(-y + 4)
	end

	do
		local section = CreateCollapsibleSection(panel, root, "objectiveTracker", "Objective Tracker")
		panel._buiChecks[#panel._buiChecks + 1] = CreateCheckbox(
			section.Content,
			"Reskin the entire Objective Tracker",
			"Applies outlined text, minimalist headers and objective markers, flat progress and timer bars, and two-pixel borders to quests, achievements, scenarios, delves, and other tracked objectives.",
			"enableObjectiveTracker",
			-4
		)
		section:SetContentHeight(38)
	end

	if NS.Features.TalentReminders and NS.Features.TalentReminders.BuildSettings then
		local section = CreateCollapsibleSection(panel, root, "talentReminders", "Talent reminders")
		local refresh
		refresh = NS.Features.TalentReminders:BuildSettings(section.Content, function() if refresh then section:SetContentHeight(refresh()) end end, CreateResourceSlider)
		panel._buiRefreshTalentReminders = function() section:SetContentHeight(refresh()) end
		NS.RefreshTalentReminderSettings = function()
			if panel:IsShown() and not InCombatLockdown() then
				if NS.Features.TalentReminders.ResetEditor then NS.Features.TalentReminders:ResetEditor() end
				panel._buiRefreshTalentReminders()
			end
		end
		panel._buiRefreshTalentReminders()
	end
	if NS.Features.MouseoverFrames then
		local section = CreateCollapsibleSection(panel, root, "mouseoverFrames", "Mouseover visibility")
		local cb = CreateCheckbox(section.Content, "Enable mouseover visibility",
			"Fade selected frames individually or in linked groups. Disable Mouseover Action Settings before enabling this replacement.",
			"enableMouseoverFrames", -4, 16, function()
				local feature = NS.Features.MouseoverFrames
				if NS.DB.enableMouseoverFrames then feature:Enable() else feature:Disable() end
			end)
		panel._buiChecks[#panel._buiChecks + 1] = cb
		local open = CreateFrame("Button", nil, section.Content, "UIPanelButtonTemplate")
		open:SetSize(260, 26); open:SetPoint("TOPLEFT", 16, -42); open:SetText("Configure frames and groups")
		open:SetScript("OnClick", function() NS.Features.MouseoverFrames:OpenEditor() end)
		section:SetContentHeight(82)
	end
	if NS.Features.TricksOfTheTrade and UnitClassBase("player") == "ROGUE" then
		local feature = NS.Features.TricksOfTheTrade
		local section = CreateCollapsibleSection(panel, root, "tricksOfTheTrade", "Rogue: Tricks of the Trade")
		local content, children, refresh = section.Content, {}
		local function Apply()
			if InCombatLockdown() or not content:IsVisible() then return end
			feature:RefreshSettings(); if refresh then refresh() end
		end
		for index, definition in ipairs({
			{ "enableTricksOfTheTrade", "Show Tricks active duration on tracked icons", "Overlays your actual Tricks buff duration with a gold sweep on Essential/Utility CDM and Custom Utility spell icons. Does not add an extra icon or estimate duration from a cast." },
			{ "tricksWarningDungeons", "Warn when missing in dungeons", "Requires the So Tricky Trickster hero talent. Shows a red exclamation on the tracked icon while neither of your Tricks auras is present. Includes normal, heroic, mythic and Mythic+." },
			{ "tricksWarningRaids", "Warn when missing in raids", "Shows the missing-buff warning in raid instances." },
			{ "tricksWarningArenas", "Warn when missing in arenas", "Optional arena warning; off by default." },
			{ "tricksWarningBattlegrounds", "Warn when missing in battlegrounds", "Optional battleground warning; off by default." },
		}) do
			local cb = CreateCheckbox(content, definition[2], definition[3], definition[1], -4 - (index - 1) * 34, 16, Apply)
			panel._buiChecks[#panel._buiChecks + 1] = cb
			if index > 1 then children[#children + 1] = cb end
		end
		ResourceNote(content, "Red dim icon + !: missing (So Tricky and enabled locations only). Blue icon with centered timer: armed, waiting for damage. Gold sweep: actively redirecting. Native aura timing, including extended duration. Active/armed displays work everywhere.", -180, 72)
		refresh = function()
			for _, cb in ipairs(children) do SetCheckboxEnabled(cb, (NS.DB or BetterUIDB or {}).enableTricksOfTheTrade == true) end
		end
		panel._buiRefreshTricksOfTheTrade = refresh; refresh(); section:SetContentHeight(270)
	end
	if NS.Features.SkyridingHUD then
		local feature = NS.Features.SkyridingHUD
		local section = CreateCollapsibleSection(panel, root, "skyriding", "Skyriding HUD")
		local content, controls, refresh = section.Content, {}
		local function Apply()
			if InCombatLockdown() or not content:IsVisible() then return end
			feature:RefreshSettings(); if refresh then refresh() end
		end
		for index, definition in ipairs({
			{ "enableSkyridingHUD", "Show Skyriding HUD", "Standalone Vigor, forward speed and Whirling Surge / Lightning Rush cooldown display. Visible on Skyriding mounts, including while grounded; independent of action-bar fading." },
			{ "skyridingHUDLocked", "Lock position", "Uncheck to show the header/preview and drag the HUD outside combat. Locking hides it when not Skyriding." },
			{ "skyridingHUDSecondWind", "Show Second Wind", "Shows its separate charge count and native recharge. Lightning Rush also shows Static Charge stacks through Blizzard's aura renderer." },
		}) do
			local cb = CreateCheckbox(content, definition[2], definition[3], definition[1], -4 - (index - 1) * 34, 16, Apply)
			panel._buiChecks[#panel._buiChecks + 1] = cb; controls[#controls + 1] = cb
			if NS.AddonEditMode and definition[1] == "skyridingHUDLocked" then cb:Hide() end
		end
		local y = ResourceNote(content, "Account-wide. Esc > Edit Mode provides a static placement preview. Speed is relative to 7 yd/s running. Auto-selects the surge override; Lightning Rush stacks are distinct from its cooldown. No action buttons are replaced or clicked.", -110, 60)
		local width = CreateResourceSlider(content, "skyridingHUDWidth", "Vigor row width", 120, 400, 200, y - 16, Apply, { targeted = true })
		local height = CreateResourceSlider(content, "skyridingHUDHeight", "Vigor row height", 8, 24, 12, y - 94, Apply, { targeted = true })
		local reset = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
		reset:SetSize(180, 26); reset:SetPoint("TOPLEFT", 16, y - 166); reset:SetText("Reset position")
		reset:SetScript("OnClick", function() if not InCombatLockdown() and content:IsVisible() then feature:ResetPosition() end end)
		refresh = function()
			local enabled = (NS.DB or BetterUIDB or {}).enableSkyridingHUD == true
			for index = 2, #controls do SetCheckboxEnabled(controls[index], enabled) end
			width:RefreshResourceValue(enabled); height:RefreshResourceValue(enabled); reset:SetEnabled(enabled)
		end
		panel._buiRefreshSkyridingHUD = refresh; refresh(); section:SetContentHeight(-y + 206)
	end
	if NS.ConfigSharing then
		local section = CreateCollapsibleSection(panel, root, "configSharing", "Appearance profiles")
		local note = section.Content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		note:SetPoint("TOPLEFT", 16, -4); note:SetPoint("RIGHT", -16, 0); note:SetHeight(54); note:SetJustifyH("LEFT")
		note:SetText("Copy portable layouts and visuals from a saved character/spec, or use Import / Export strings to share them. Abilities, items, buffs and enable switches are preserved. Account-wide styling is already shared locally.")
		local open = CreateFrame("Button", nil, section.Content, "UIPanelButtonTemplate")
		open:SetSize(280, 28); open:SetPoint("TOPLEFT", 16, -66); open:SetText("Copy appearance from another profile")
		open:SetScript("OnClick", function() NS.ConfigSharing:OpenWindow() end)
		section:SetContentHeight(104)
		if NS.EditModeProfiles then
			local content = section.Content
			note:ClearAllPoints(); note:SetPoint("TOPLEFT", 16, -164); note:SetPoint("RIGHT", -16, 0)
			note:SetText("Native layouts share portable appearance and compatible display enables. Update once on a configured character to record selections for older profiles. Copy/import supplies appearance only; tracking remains private.")
			open:ClearAllPoints(); open:SetPoint("TOPLEFT", 16, -226)
			local status = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			status:SetPoint("TOPLEFT", 16, -44); status:SetPoint("RIGHT", -16, 0); status:SetHeight(36); status:SetJustifyH("LEFT")
			local refresh
			local shared = CreateCheckbox(content, "Use Blizzard Edit Mode layouts as shared appearance profiles",
				"Account layouts reuse appearance and enable selected compatible display features. Class-specific selections apply to matching classes; spells/items and reminder rules stay private. Character layouts stay isolated; original appearance is backed up before first sync.",
				"editModeAppearanceEnabled", -4, 16, function()
					if InCombatLockdown() or not content:IsVisible() then return end
					NS.EditModeProfiles:Refresh(true); if refresh then refresh() end
				end)
			panel._buiChecks[#panel._buiChecks + 1] = shared
			local save = NS.ReminderStyle.Button(content, "Update layout look & selected features", 270, 24); save:SetPoint("TOPLEFT", 16, -88)
			save:SetScript("OnClick", function()
				if InCombatLockdown() or not content:IsVisible() then return end
				NS.EditModeProfiles:SaveCurrent(true); refresh()
			end)
			local original = NS.ReminderStyle.Button(content, "Use pre-sync look for this layout", 270, 24); original:SetPoint("TOPLEFT", 16, -122)
			original:SetScript("OnClick", function()
				if InCombatLockdown() or not content:IsVisible() then return end
				NS.EditModeProfiles:UseOriginalAppearance(); refresh()
			end)
			refresh = function()
				status:SetText(NS.EditModeProfiles:GetStatus())
				save:SetEnabled((NS.DB or {}).editModeAppearanceEnabled ~= false)
				original:SetEnabled((NS.DB or {}).editModeAppearanceEnabled ~= false and NS.EditModeProfiles:HasOriginalAppearance() and true or false)
			end
			panel._buiRefreshEditModeProfiles = refresh; refresh(); section:SetContentHeight(268)
		end
	end
	BuildSettingsLayout(panel, root)
	panel._buiRefreshSectionLayout()
	panel._buiRefreshSpecialization = function()
		if InCombatLockdown() or not panel:IsShown() then return end
		if panel._buiRefreshCooldownSpec then panel._buiRefreshCooldownSpec() end
		panel._buiRefreshSectionLayout()
	end
	local specEvents = CreateFrame("Frame")
	local specQueued = false
	specEvents:SetScript("OnEvent", function()
		if specQueued or InCombatLockdown() or not panel:IsShown() then return end
		specQueued = true
		C_Timer.After(0, function()
			specQueued = false
			if panel:IsShown() and not InCombatLockdown() then panel._buiRefreshSpecialization() end
		end)
	end)
	panel:HookScript("OnHide", function() specEvents:UnregisterAllEvents() end)

	panel:SetScript("OnShow", function(self)
		_G.BetterUIDB = _G.BetterUIDB or {}
		if self._buiRefreshEditModeProfiles then self._buiRefreshEditModeProfiles() end
		specEvents:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
		specEvents:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
		self._buiRefreshSpecialization()
		if self._buiRefreshPlayerAuraBlacklist then
			self._buiRefreshPlayerAuraBlacklist()
		end
		for i = 1, #self._buiSections do
			self._buiSections[i]:RefreshCollapsedState()
		end
		for i = 1, #self._buiChecks do
			local cb = self._buiChecks[i]
			cb:SetChecked(_G.BetterUIDB[cb._key] and true or false)
		end
		if self._buiRefreshPRDSizes then self._buiRefreshPRDSizes() end
		if self._buiRefreshStaggerEnabledState then self._buiRefreshStaggerEnabledState() end
		if self._buiRefreshEditModeStyle then self._buiRefreshEditModeStyle() end
		if self._buiRefreshBladeFlurry then self._buiRefreshBladeFlurry() end
		if self._buiRefreshEnvenom then self._buiRefreshEnvenom() end
		if self._buiRefreshSegmentedEnabledState then self._buiRefreshSegmentedEnabledState() end
		if self._buiRefreshUnitFramesEnabledState then self._buiRefreshUnitFramesEnabledState() end
		if self._buiRefreshChatEnabledState then self._buiRefreshChatEnabledState() end
		if self._buiRefreshWhisperAlerts then self._buiRefreshWhisperAlerts() end
		if self._buiRefreshSkyridingHUD then self._buiRefreshSkyridingHUD() end
		if self._buiRefreshPullCountdown then self._buiRefreshPullCountdown() end
		if self._buiRefreshTricksOfTheTrade then self._buiRefreshTricksOfTheTrade() end
		if self._buiRefreshCustomUtility then self._buiRefreshCustomUtility() end
		if self._buiRefreshTalentReminders then self._buiRefreshTalentReminders() end
		if self._buiRefreshPartyDefensives then self._buiRefreshPartyDefensives() end
		if self._buiRefreshPartyOffensives then self._buiRefreshPartyOffensives() end
		if self._buiRefreshDungeonPreparation then self._buiRefreshDungeonPreparation() end
		for i = 1, #self._buiActionBarChecks do
			local cb = self._buiActionBarChecks[i]
			local ids = ParseActionBarIDs(_G.BetterUIDB[cb._key])
			cb:SetChecked(ids[cb._barID] and true or false)
		end
		if self._buiRefreshEquipmentAuditEnabledState then
			self._buiRefreshEquipmentAuditEnabledState()
		end
		if self._buiRefreshMythicPlusEnabledState then
			self._buiRefreshMythicPlusEnabledState()
		end
		if self._buiRefreshRoguePoisonEnabledState then
			self._buiRefreshRoguePoisonEnabledState()
		end
		if self._buiRefreshSpellHistoryEnabledState then
			self._buiRefreshSpellHistoryEnabledState()
		end
		if self._buiRefreshPlayerCastBarEnabledState then
			self._buiRefreshPlayerCastBarEnabledState()
		end
		if self._buiRefreshBossAbilitiesEnabledState then
			self._buiRefreshBossAbilitiesEnabledState()
		end
		if self._buiRefreshTotemFrameEnabledState then
			self._buiRefreshTotemFrameEnabledState()
		end
		if self._buiRefreshCooldownManagerEnabledState then
			self._buiRefreshCooldownManagerEnabledState()
		end
		if self._buiRefreshGeneralUtilityEnabledState then
			self._buiRefreshGeneralUtilityEnabledState()
		end
		if self._buiRefreshMerchantEnabledState then
			self._buiRefreshMerchantEnabledState()
		end
		if self._buiRefreshPerformanceEnabledState then
			self._buiRefreshPerformanceEnabledState()
		end
	end)
end

local standaloneWindow
local function FitStandaloneSettings(window)
	-- Keep a usable layout width rather than clipping fixed-width controls
	-- on narrow displays. This runs on explicit open, never during combat.
	local scale = math.min(1, math.max(1, UIParent:GetWidth() - 40) / 760)
	window:SetScale(scale)
	window:SetSize(760, math.min(760, math.max(1, UIParent:GetHeight() - 60) / scale))
end
local function OpenStandaloneSettings()
	if InCombatLockdown() then
		if NS.Print then NS.Print("Settings are unavailable during combat.") end
		return
	end
	if NS.ConfigSharing and NS.ConfigSharing.CloseWindow then NS.ConfigSharing:CloseWindow() end
	if not standaloneWindow then
		local window = CreateFrame("Frame", "BetterUIOptionsFrame", UIParent)
		window:Hide()
		window:SetFrameStrata("HIGH")
		FitStandaloneSettings(window)
		window:SetPoint("CENTER", UIParent, "CENTER")
		window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
		local background = window:CreateTexture(nil, "BACKGROUND")
		background:SetAllPoints(window); background:SetColorTexture(0.06, 0.06, 0.06, 0.98)
		local header = CreateFrame("Button", nil, window)
		header:SetPoint("TOPLEFT", 0, 0); header:SetPoint("TOPRIGHT", 0, 0); header:SetHeight(32)
		local strip = header:CreateTexture(nil, "BACKGROUND")
		strip:SetAllPoints(header); strip:SetColorTexture(0.12, 0.12, 0.12, 1)
		local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		title:SetPoint("LEFT", 12, 0); title:SetText("BetterUI")
		header:RegisterForDrag("LeftButton")
		header:SetScript("OnDragStart", function() window:StartMoving() end)
		header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
		local close = CreateFrame("Button", nil, window, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)
		close:SetScript("OnClick", function() window:Hide() end)
		local panel = CreateFrame("Frame", nil, window)
		panel:SetPoint("TOPLEFT", 8, -36); panel:SetPoint("BOTTOMRIGHT", -8, 8)
		panel:Hide()
		BuildPanelUI(panel)
		window._buiPanel = panel
		window:SetScript("OnShow", function(self)
			if InCombatLockdown() then self:Hide(); return end
			self:EnableKeyboard(true); self:SetPropagateKeyboardInput(true)
			self:RegisterEvent("PLAYER_REGEN_DISABLED"); panel:Show()
			if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowShown(self) end
		end)
		window:SetScript("OnKeyDown", function(self, key)
			if InCombatLockdown() then return end
			-- Consume Escape before the native binding can also exit Edit Mode.
			-- OnHide emits SettingsClosed, which resumes our selection session.
			self:SetPropagateKeyboardInput(key ~= "ESCAPE")
			if key == "ESCAPE" then self:Hide() end
		end)
		window:SetScript("OnHide", function(self)
			self:EnableKeyboard(false)
			self:UnregisterEvent("PLAYER_REGEN_DISABLED"); self:StopMovingOrSizing(); panel:Hide()
			self._buiFocusRequest = (self._buiFocusRequest or 0) + 1
			self:SetFrameStrata("HIGH")
			if NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
			if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowHidden(self) end
			if EventRegistry and EventRegistry.TriggerEvent then EventRegistry:TriggerEvent("BetterUI.SettingsClosed") end
		end)
		window:SetScript("OnEvent", function(self) self:Hide() end)
		UISpecialFrames[#UISpecialFrames + 1] = "BetterUIOptionsFrame"
		standaloneWindow = window
	end
	-- The editor is not a UIPanel: bags, character and spellbook windows can
	-- coexist with it. The Blizzard category below is only a launcher.
	if SettingsPanel and SettingsPanel:IsShown() then SettingsPanel:Hide() end
	FitStandaloneSettings(standaloneWindow)
	standaloneWindow._buiFocusRequest = (standaloneWindow._buiFocusRequest or 0) + 1
	standaloneWindow:Show()
	return standaloneWindow
end
NS.OpenSettings = OpenStandaloneSettings
NS.OpenSettingsSection = function(key)
	if InCombatLockdown() then
		if NS.Print then NS.Print("Settings are unavailable during combat.") end
		return
	end
	local window = OpenStandaloneSettings()
	if not window or type(key) ~= "string" then return window end
	window:SetFrameStrata("FULLSCREEN_DIALOG"); window:Raise()
	window._buiFocusRequest = (window._buiFocusRequest or 0) + 1
	local request = window._buiFocusRequest
	window._buiPanel._buiFocusSection(key)
	C_Timer.After(0, function()
		if not InCombatLockdown() and window:IsShown() and window._buiFocusRequest == request then window._buiPanel._buiFocusSection(key) end
	end)
	return window
end
NS.IsSettingsOpen = function() return standaloneWindow and standaloneWindow:IsShown() or false end
NS.CloseSettings = function() if standaloneWindow then standaloneWindow:Hide() end end

local function RegisterSettingsCategory()
	if not Settings or not Settings.RegisterCanvasLayoutCategory or not Settings.RegisterAddOnCategory then
		C_Timer.After(0.5, RegisterSettingsCategory)
		return
	end

	local panel = CreateFrame("Frame")
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16); title:SetText("BetterUI")
	local description = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	description:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -16)
	description:SetWidth(540); description:SetJustifyH("LEFT")
	description:SetText("Open the movable BetterUI editor to configure settings alongside your bags, spellbook and character window. You can also type /bui.")
	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(240, 28); open:SetPoint("TOPLEFT", description, "BOTTOMLEFT", 0, -20)
	open:SetText("Open BetterUI settings"); open:SetScript("OnClick", OpenStandaloneSettings)

	local category = Settings.RegisterCanvasLayoutCategory(panel, ADDON_NAME, ADDON_NAME)
	Settings.RegisterAddOnCategory(category)

	NS.SettingsCategoryID = category:GetID()
end

SLASH_BETTERUI1 = "/bui"
SlashCmdList.BETTERUI = function(message)
	if message and message:lower():match("^%s*chatdebug%s*$") then
		local feature = NS.Features.ChatStyle
		if feature and feature.PrintTaintDiagnostics then feature:PrintTaintDiagnostics() end
		return
	end
	if message and message:lower():match("^%s*tricksdebug%s*$") then
		if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:PrintDiagnostics() end
		return
	end
	if message and message:lower():match("^%s*procglowdebug%s*$") then
		local feature = NS.Features.CooldownManager
		if feature and feature.DebugProcGlow then feature:DebugProcGlow() end
		return
	end
	if message and message:lower():match("^%s*actiondebug%s*$") then
		if NS.PrintActionBarDiagnostics then NS.PrintActionBarDiagnostics() end
		return
	end
	if message and message:lower():match("^%s*partydefdebug%s*$") then
		local feature = NS.Features and NS.Features.PartyDefensives
		if feature and feature.PrintCenterDiagnostics then feature:PrintCenterDiagnostics() end
		return
	end
	if message and message:lower():match("^%s*absorbdebug%s*$") then
		local feature = NS.Features.UnitFrames
		if feature and feature.PrintAbsorbDiagnostics then feature:PrintAbsorbDiagnostics() end
		return
	end
	if message and message:lower():match("^%s*chattest%s*$") then
		local feature = NS.Features.ChatStyle
		if feature and feature.ToggleFontProbe then feature:ToggleFontProbe() end
		return
	end
	if message and message:lower():match("^%s*chatdebug%s*$") then
		local feature = NS.Features.ChatStyle
		if feature and feature.PrintDiagnostics then feature:PrintDiagnostics() end
		return
	end
	OpenStandaloneSettings()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, addon)
	if addon ~= ADDON_NAME then
		return
	end
	RegisterSettingsCategory()
end)
