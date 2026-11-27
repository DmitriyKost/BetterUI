local _, NS = ...
local Appearance = NS.BarAppearance
function Appearance:BuildSettings(content)
	local stagedTexture, stagedColors, selected, stagedCrop = "default", {}, 1, 8
	local settingCrop
	local picker, generation = nil, 0
	local pickerToken = {}
	local popup, popupOwner
	local popupRows = {}
	local function Available() return not InCombatLockdown() and content:IsVisible() end
	local function OwnsPicker(current)
		if not current or not current.GetExtraInfo then return false end
		local info = current:GetExtraInfo()
		return not (issecretvalue and issecretvalue(info)) and info == pickerToken
	end
	local function ClosePicker()
		generation = generation + 1
		local current = picker; picker = nil
		if OwnsPicker(current) then current:Hide() end
	end
	local function CloseList() if popup then popup:Hide() end end
	local function ShowList(owner, choices, current, select)
		if not Available() then return end
		if popup and popup:IsShown() and popupOwner == owner then CloseList(); return end
		ClosePicker()
		if not popup then
			popup = CreateFrame("Frame", nil, UIParent)
			popup:Hide()
			popup:SetFrameStrata("TOOLTIP"); popup:SetClampedToScreen(true); popup:EnableMouse(true)
			local background = popup:CreateTexture(nil, "BACKGROUND")
			background:SetAllPoints(popup); background:SetColorTexture(.04, .04, .04, 1)
			popup:SetScript("OnShow", function(frame)
				frame:RegisterEvent("GLOBAL_MOUSE_DOWN"); frame:RegisterEvent("PLAYER_REGEN_DISABLED")
				frame:EnableKeyboard(true); frame:SetPropagateKeyboardInput(true)
			end)
			popup:SetScript("OnHide", function(frame) frame:UnregisterAllEvents(); frame:EnableKeyboard(false) end)
			popup:SetScript("OnKeyDown", function(frame, key)
				frame:SetPropagateKeyboardInput(key ~= "ESCAPE")
				if key == "ESCAPE" then frame:Hide() end
			end)
			popup:SetScript("OnEvent", function(frame, event)
				if event == "PLAYER_REGEN_DISABLED" then frame:Hide(); return end
				local over, overOwner = frame:IsMouseOver(), popupOwner and popupOwner:IsMouseOver()
				if not (issecretvalue and issecretvalue(over)) and over then return end
				if not (issecretvalue and issecretvalue(overOwner)) and overOwner then return end
				frame:Hide()
			end)
		end
		local scale, parentScale = content:GetEffectiveScale(), UIParent:GetEffectiveScale()
		if (issecretvalue and (issecretvalue(scale) or issecretvalue(parentScale)))
			or type(scale) ~= "number" or type(parentScale) ~= "number" or scale <= 0 or parentScale <= 0 then CloseList(); return end
		popupOwner = owner
		popup:SetScale(scale / parentScale); popup:SetSize(330, #choices * 24 + 8)
		popup:ClearAllPoints(); popup:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
		for index, choice in ipairs(choices) do
			local value = choice.key
			local row = popupRows[index]
			if not row then
				row = NS.ReminderStyle.Button(popup, "", 322, 23)
				row:SetPoint("TOPLEFT", popup, "TOPLEFT", 4, -4 - (index - 1) * 24)
				popupRows[index] = row
			end
			row:SetText(value == current and ("|cffffd100" .. choice.name .. "|r") or choice.name)
			row:SetScript("OnClick", function()
				if not Available() then return end
				CloseList(); select(value)
			end)
			row:Show()
		end
		for index = #choices + 1, #popupRows do popupRows[index]:Hide() end
		popup:Show()
	end
	local function Button(text, width, x, y)
		local button = NS.ReminderStyle.Button(content, text, width, 26)
		button:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
		return button
	end
	local function Label(text, x, y)
		local label = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("TOPLEFT", content, "TOPLEFT", x, y); label:SetJustifyH("LEFT"); label:SetText(text)
		return label
	end
	local note = Label("Account-wide bar fill, resource colors and icon artwork crop. Preview changes here, then Apply & reload to rebuild renderer-owned artwork safely.", 14, -6)
	note:SetWidth(500); note:SetHeight(42)
	local textureButton = Button("", 330, 14, -54)
	local colorButton = Button("", 280, 14, -190)
	local choose = Button("Color...", 90, 304, -190)
	local resetColor = Button("Default color", 110, 404, -190)
	local swatch = content:CreateTexture(nil, "ARTWORK")
	swatch:SetPoint("TOPLEFT", content, "TOPLEFT", 14, -230); swatch:SetSize(30, 18)
	local colorText = Label("", 52, -232)
	Label("Bar preview", 14, -94); Label("Segment preview", 14, -139)
	local function Preview(x, y, width, height)
		local bar = CreateFrame("StatusBar", nil, content)
		bar:SetPoint("TOPLEFT", content, "TOPLEFT", x, y); bar:SetSize(width, height)
		bar:SetMinMaxValues(0, 1); bar:SetValue(1)
		local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(bar); bg:SetColorTexture(.06, .06, .06, 1)
		return bar
	end
	local bar = Preview(14, -112, 300, 18)
	local segments = {}
	for index = 1, 6 do segments[index] = Preview(14 + (index - 1) * 50, -157, 46, 16) end
	local cropLabel = Label("", 14, -270)
	local cropSlider = CreateFrame("Slider", nil, content, "OptionsSliderTemplate")
	cropSlider:SetPoint("TOPLEFT", content, "TOPLEFT", 14, -302); cropSlider:SetSize(300, 18)
	cropSlider:SetMinMaxValues(0, 12); cropSlider:SetValueStep(1); cropSlider:SetObeyStepOnDrag(true)
	if cropSlider.Text then cropSlider.Text:SetText("") end
	if cropSlider.Low then cropSlider.Low:SetText("0%") end
	if cropSlider.High then cropSlider.High:SetText("12%") end
	local previews, selectedIcon = {}, "Interface\\Icons\\Ability_Rogue_Garrote"
	local plate = CreateFrame("Frame", nil, content)
	plate:SetPoint("TOPLEFT", content, "TOPLEFT", 14, -392); plate:SetSize(500, 100)
	local backdrop = plate:CreateTexture(nil, "BACKGROUND"); backdrop:SetAllPoints(plate)
	backdrop:SetColorTexture(.28, .28, .28, 1)
	for index, definition in ipairs({ { "Action bar (native)", "action", 40 }, { "CDM", "cdm", 40 },
		{ "Custom Utility", "utility", 36 }, { "Aura", "aura", 28 } }) do
		local host = CreateFrame("Button", nil, plate)
		host:SetSize(definition[3], definition[3]); host:SetPoint("CENTER", plate, "TOPLEFT", 62 + (index - 1) * 125, -59)
		local title = plate:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		title:SetPoint("TOP", plate, "TOPLEFT", 62 + (index - 1) * 125, -8); title:SetText(definition[1])
		local icon = host:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(host); icon:SetTexture(selectedIcon)
		local kind = definition[2]
		local db = NS.DB or BetterUIDB or {}
		local cropped = kind == "aura" and db.squareAuraIcons == true or (kind == "cdm" or kind == "utility") and db.squareCooldownIcons == true
		if kind == "action" then
			-- Native 45-unit buttons use a centered 64-unit padded mask and
			-- 46x45 top-left trim. Fitting that mask to the icon shrinks its
			-- transparent aperture and creates a false gap in the preview.
			local scale = definition[3] / 45
			local mask = host:CreateMaskTexture(); mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask")
			mask:SetSize(64 * scale, 64 * scale); mask:SetPoint("CENTER", icon, "CENTER"); icon:AddMaskTexture(mask)
			local trim = host:CreateTexture(nil, "OVERLAY"); trim:SetAtlas("UI-HUD-ActionBar-IconFrame")
			trim:SetSize(46 * scale, 45 * scale); trim:SetPoint("TOPLEFT", host, "TOPLEFT")
		elseif kind == "cdm" or kind == "utility" then
			local mask = host:CreateMaskTexture(); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); mask:SetAllPoints(icon); icon:AddMaskTexture(mask)
			local trim = host:CreateTexture(nil, "OVERLAY"); trim:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
			trim:SetPoint("TOPLEFT", host, "TOPLEFT", -8, 7); trim:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", 8, -7)
			if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(host, icon, mask, trim, 2, true) end
		elseif cropped and NS.AuraIconStyle then NS.AuraIconStyle:Style(host, icon, true) end
		previews[#previews + 1] = { host = host, icon = icon, cropped = cropped }
	end
	local cropNote = Label("Crop per edge. Default: 8%; try 0% with Clean Icons / HD artwork. Icon size, borders, spacing and hitboxes do not change.", 14, -348)
	cropNote:SetWidth(500); cropNote:SetHeight(36)
	local apply = Button("Apply & reload", 150, 14, -738)
	local defaults = Button("Restore defaults", 150, 174, -738)
	local searchEdit = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
	searchEdit:SetPoint("TOPLEFT", content, "TOPLEFT", 20, -526); searchEdit:SetSize(330, 24); searchEdit:SetAutoFocus(false)
	searchEdit:SetMaxLetters(160)
	Label("Preview icon: spell name / ID, item:ID, or drag an item/spell", 14, -502)
	local searchButton = Button("Search", 110, 370, -524)
	local searchStatus = Label("Type to search your spells and bag items. Preview choice is not saved.", 14, -558)
	searchStatus:SetWidth(500); searchStatus:SetHeight(28)
	local searchRows, searchCache, pendingItem = {}, nil, nil
	local function Refresh()
		local definition = self.Colors[selected]
		local color = stagedColors[definition.key] or definition.color
		local name = self.Textures[1].name
		for _, choice in ipairs(self.Textures) do if choice.key == stagedTexture then name = choice.name end end
		textureButton:SetText("Texture: " .. name); colorButton:SetText(definition.name)
		swatch:SetColorTexture(color[1], color[2], color[3], 1)
		colorText:SetText(string.format("%s #%02X%02X%02X", stagedColors[definition.key] and "Custom" or "Default",
			math.floor(color[1] * 255 + .5), math.floor(color[2] * 255 + .5), math.floor(color[3] * 255 + .5)))
		bar:SetStatusBarTexture(self:Texture("Interface\\AddOns\\BetterUI\\Smooth.tga", stagedTexture))
		bar:SetStatusBarColor(color[1], color[2], color[3])
		for _, segment in ipairs(segments) do
			segment:SetStatusBarTexture(self:Texture("Interface\\Buttons\\WHITE8X8", stagedTexture))
			segment:SetStatusBarColor(color[1], color[2], color[3])
		end
		cropLabel:SetText("Icon artwork crop: " .. stagedCrop .. "% per edge")
		settingCrop = true; cropSlider:SetValue(stagedCrop); settingCrop = nil
		local crop = self:IconCrop(stagedCrop)
		for _, preview in ipairs(previews) do
			preview.icon:SetTexture(selectedIcon)
			local amount = preview.cropped and crop or 0
			preview.icon:SetTexCoord(amount, 1 - amount, amount, 1 - amount)
		end
	end
	local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
	local function ChooseIcon(icon, name)
		if not Available() or not Public(icon) or (type(icon) ~= "number" and type(icon) ~= "string") then return false end
		selectedIcon = icon; Refresh(); searchEdit:ClearFocus()
		searchStatus:SetText("Preview: " .. name); return true
	end
	local function BuildSearchCache()
		if searchCache then return end
		searchCache = {}
		local utility = NS.Features and NS.Features.CustomUtility
		if not utility then return end
		for _, source in ipairs({ { "spell", "GetSpells" }, { "item", "GetBagItems" } }) do
			local list = utility[source[2]] and utility[source[2]](utility) or {}
			for _, entry in ipairs(list) do
				if entry.kind ~= "slot" and Public(entry.name) and type(entry.name) == "string"
					and Public(entry.icon) and Public(entry.id) and type(entry.id) == "number" then
					searchCache[#searchCache + 1] = { kind = source[1], id = entry.id, name = entry.name, icon = entry.icon }
				end
			end
		end
	end
	local function Search()
		if not Available() then return end
		pendingItem = nil; searchEdit:UnregisterAllEvents()
		local query = searchEdit:GetText():match("^%s*(.-)%s*$")
		local results, seen = {}, {}
		local function Add(kind, id, name, icon)
			if not Public(name) or type(name) ~= "string" or not Public(icon) then return end
			local key = kind .. ":" .. tostring(id)
			if not seen[key] then seen[key] = true; results[#results + 1] = { name = name, icon = icon, id = id, kind = kind } end
		end
		local itemID = tonumber(query:match("^item:(%d+)$"))
		local spellID = tonumber(query:match("^spell:(%d+)$")) or tonumber(query)
		local numeric = itemID or spellID
		if numeric and (numeric < 1 or numeric > 2147483647 or numeric ~= math.floor(numeric)) then
			for _, row in ipairs(searchRows) do row:Hide() end
			searchStatus:SetText("Use a positive integer spell or item ID."); return
		end
		if itemID and C_Item and C_Item.GetItemIconByID then
			local icon = C_Item.GetItemIconByID(itemID)
			if Public(icon) then
				local name = C_Item.GetItemNameByID and Public(C_Item.GetItemNameByID(itemID))
				Add("item", itemID, name or ("Item " .. itemID), icon)
			elseif C_Item.RequestLoadItemDataByID then
				pendingItem = itemID; searchEdit:RegisterEvent("ITEM_DATA_LOAD_RESULT"); C_Item.RequestLoadItemDataByID(itemID)
			end
		elseif query ~= "" then
			if C_Spell and C_Spell.GetSpellInfo then
				local info = C_Spell.GetSpellInfo(spellID or query)
				if Public(info) and type(info) == "table" then
					local id = Public(info.spellID) or spellID or query
					Add("spell", id, info.name, info.iconID)
				end
			end
			if not spellID then
				BuildSearchCache()
				local needle = query:lower()
				for _, entry in ipairs(searchCache) do
					if entry.name:lower():find(needle, 1, true) then Add(entry.kind, entry.id, entry.name, entry.icon) end
				end
			end
		end
		for index = 1, math.min(4, #results) do
			local entry = results[index]
			local row = searchRows[index]
			if not row then
				row = Button("", 500, 14, -590 - (index - 1) * 28)
				row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(20, 20); row.art:SetPoint("LEFT", 4, 0)
				searchRows[index] = row
			end
			row:SetText(entry.name .. " [" .. entry.kind .. ":" .. entry.id .. "]"); row.art:SetTexture(entry.icon)
			row:SetScript("OnClick", function() ChooseIcon(entry.icon, entry.name) end); row:Show()
			row.previewEntry = entry
		end
		for index = math.min(4, #results) + 1, #searchRows do searchRows[index]:Hide() end
		searchStatus:SetText(pendingItem and "Loading item icon..." or (#results == 0 and "No matches. Use a spell ID or item:ID, or drag an icon here."
			or (#results .. " matches" .. (#results > 4 and " - type more to narrow the first four results." or " - click an icon to preview."))))
	end
	local function Drop()
		if not Available() or not GetCursorInfo then return end
		local kind, id, bank, spell = GetCursorInfo()
		kind, id, bank, spell = Public(kind), Public(id), Public(bank), Public(spell)
		if kind == "spell" then
			if not spell and C_SpellBook and C_SpellBook.GetSpellBookItemInfo and type(id) == "number" then
				local info = C_SpellBook.GetSpellBookItemInfo(id, bank or Enum.SpellBookSpellBank.Player)
				spell = Public(info) and Public(info.spellID)
			end
			if type(spell) ~= "number" then return end
			searchEdit:SetText("spell:" .. spell)
		elseif kind == "item" and type(id) == "number" then searchEdit:SetText("item:" .. id)
		else return end
		Search()
		if searchRows[1] and searchRows[1]:IsShown() then
			local entry = searchRows[1].previewEntry
			if ChooseIcon(entry.icon, entry.name) and ClearCursor then ClearCursor() end
		end
	end
	searchEdit:SetScript("OnTextChanged", function() Search() end)
	searchEdit:SetScript("OnEnterPressed", Search)
	searchEdit:SetScript("OnEscapePressed", function() searchEdit:ClearFocus() end)
	searchEdit:SetScript("OnReceiveDrag", Drop)
	searchEdit:SetScript("OnEvent", function(_, _, id, success)
		if not Available() or not pendingItem or Public(id) ~= pendingItem then return end
		if Public(success) == true then Search()
		else pendingItem = nil; searchEdit:UnregisterAllEvents(); searchStatus:SetText("Item data unavailable. Check the ID and retry.") end
	end)
	searchButton:SetScript("OnClick", function() searchCache = nil; Search() end)
	for _, preview in ipairs(previews) do preview.host:SetScript("OnReceiveDrag", Drop) end
	cropSlider:SetScript("OnValueChanged", function(_, value)
		if settingCrop or not Available() then return end
		stagedCrop = math.floor(self:IconCrop(value) * 100 + .5); Refresh()
	end)
	textureButton:SetScript("OnClick", function()
		ShowList(textureButton, self.Textures, stagedTexture, function(key) stagedTexture = key; Refresh() end)
	end)
	colorButton:SetScript("OnClick", function()
		ShowList(colorButton, self.Colors, self.Colors[selected].key, function(key)
			for index, definition in ipairs(self.Colors) do if definition.key == key then selected = index; break end end
			Refresh()
		end)
	end)
	choose:SetScript("OnClick", function()
		if not Available() then return end
		CloseList()
		ClosePicker()
		if not ColorPickerFrame and C_AddOns then C_AddOns.LoadAddOn("Blizzard_ColorPickerFrame") end
		if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end
		local key = self.Colors[selected].key
		local original = stagedColors[key]
		local color = original or self.Colors[selected].color
		local serial = generation
		local function Update()
			if not Available() or serial ~= generation or not OwnsPicker(ColorPickerFrame) then return end
			local r, g, b = ColorPickerFrame:GetColorRGB()
			stagedColors[key] = { r, g, b }; Refresh()
		end
		picker = ColorPickerFrame
		picker:SetupColorPickerAndShow({ r = color[1], g = color[2], b = color[3], hasOpacity = false, extraInfo = pickerToken,
			swatchFunc = Update,
			cancelFunc = function()
				if not Available() or serial ~= generation or not OwnsPicker(ColorPickerFrame) then return end
				stagedColors[key] = original; Refresh()
			end,
		})
	end)
	resetColor:SetScript("OnClick", function()
		if Available() then CloseList(); ClosePicker(); stagedColors[self.Colors[selected].key] = nil; Refresh() end
	end)
	defaults:SetScript("OnClick", function()
		if Available() then CloseList(); ClosePicker(); stagedTexture, stagedColors, stagedCrop = "default", {}, 8; Refresh() end
	end)
	apply:SetScript("OnClick", function()
		if not Available() then return end
		CloseList()
		ClosePicker()
		local db = NS.DB or BetterUIDB
		db.barTextureStyle, db.barResourceColors = stagedTexture, self:CopyColors(stagedColors)
		db.iconArtworkCrop = stagedCrop
		ReloadUI()
	end)
	local function Load()
		CloseList()
		ClosePicker()
		local db = NS.DB or BetterUIDB or {}
		stagedTexture, stagedColors = "default", self:CopyColors(db.barResourceColors)
		stagedCrop = math.floor(self:IconCrop() * 100 + .5)
		for _, choice in ipairs(self.Textures) do if choice.key == db.barTextureStyle then stagedTexture = choice.key end end
		local class = UnitClassBase("player")
		for index, definition in ipairs(self.Colors) do
			if definition.key:find((class or "UNKNOWN") .. "_", 1, true) == 1 then selected = index; break end
		end
		Refresh()
	end
	content:HookScript("OnShow", Load)
	content:HookScript("OnHide", function()
		CloseList(); ClosePicker(); searchEdit:ClearFocus(); searchEdit:UnregisterAllEvents()
		searchCache, pendingItem = nil, nil
	end)
	Load()
	return 778
end
