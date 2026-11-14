local _, NS = ...
local Appearance = NS.BarAppearance
function Appearance:BuildSettings(content)
	local stagedTexture, stagedColors, selected = "default", {}, 1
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
	local note = Label("Account-wide bar fill and resource colors. Default preserves each feature's current look. Preview changes here, then Apply & reload to rebuild all bars safely.", 14, -6)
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
	local apply = Button("Apply & reload", 150, 14, -268)
	local defaults = Button("Restore defaults", 150, 174, -268)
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
	end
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
		if Available() then CloseList(); ClosePicker(); stagedTexture, stagedColors = "default", {}; Refresh() end
	end)
	apply:SetScript("OnClick", function()
		if not Available() then return end
		CloseList()
		ClosePicker()
		local db = NS.DB or BetterUIDB
		db.barTextureStyle, db.barResourceColors = stagedTexture, self:CopyColors(stagedColors)
		ReloadUI()
	end)
	local function Load()
		CloseList()
		ClosePicker()
		local db = NS.DB or BetterUIDB or {}
		stagedTexture, stagedColors = "default", self:CopyColors(db.barResourceColors)
		for _, choice in ipairs(self.Textures) do if choice.key == db.barTextureStyle then stagedTexture = choice.key end end
		local class = UnitClassBase("player")
		for index, definition in ipairs(self.Colors) do
			if definition.key:find((class or "UNKNOWN") .. "_", 1, true) == 1 then selected = index; break end
		end
		Refresh()
	end
	content:HookScript("OnShow", Load)
	content:HookScript("OnHide", function() CloseList(); ClosePicker() end)
	Load()
	return 306
end
