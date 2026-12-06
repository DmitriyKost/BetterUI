local _, NS = ...
local Feature = NS.Features.MouseoverFrames
local window, left, right, nameBox, note, title, add, remove
local mode, selected, refreshing = "frames", 1, false
local selectedFrameKey = "bar1"
local rows, controls, memberChecks = {}, {}, {}
local Refresh
local function Editable() return window and window:IsShown() and not InCombatLockdown() end
local function Config(write)
	local singles, groups = Feature:GetConfig()
	if mode == "groups" then return groups[selected] end
	local key = selectedFrameKey
	if not singles[key] and write then singles[key] = {} end
	return singles[key] or {}
end
local function Changed()
	Feature:Refresh()
	if Editable() then Refresh() end
end
local function Text(parent, text, x, y, width)
	local label = NS.ReminderStyle.Text(parent, "GameFontHighlightSmall")
	label:SetPoint("TOPLEFT", x, y); label:SetWidth(width or 520); label:SetJustifyH("LEFT"); label:SetText(text)
	return label
end
local function Check(parent, text, x, y, callback)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check:SetPoint("TOPLEFT", x, y); check.Text:SetText(text)
	check:SetScript("OnClick", function(self) if Editable() and not refreshing then callback(self:GetChecked() == true) end end)
	return check
end
local function Slider(key, label, low, high, step, default, y, factor)
	factor = factor or 1
	local slider = CreateFrame("Slider", nil, right, "OptionsSliderTemplate")
	slider:SetPoint("TOPLEFT", 26, y); slider:SetWidth(420)
	slider:SetMinMaxValues(low, high); slider:SetValueStep(step); slider:SetObeyStepOnDrag(true)
	slider.Low:SetText(tostring(low)); slider.High:SetText(tostring(high))
	slider:SetScript("OnValueChanged", function(self, value)
		self.Text:SetText(label .. ": " .. string.format("%.2f", value))
		if not refreshing and Editable() then Config(true)[key] = value / factor; Feature:Refresh() end
	end)
	controls[#controls + 1] = { widget = slider, key = key, default = default, factor = factor }
end
local function Scroll(parent, x, y, width, bottom)
	local scroll = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", x, y); scroll:SetPoint("BOTTOMLEFT", x, bottom); scroll:SetWidth(width)
	local child = CreateFrame("Frame", nil, scroll); child:SetSize(width, 900); scroll:SetScrollChild(child)
	return child
end
local function Create()
	window = CreateFrame("Frame", "BetterUIHoverEditor", UIParent, "BackdropTemplate")
	window:Hide(); window:SetSize(900, 680); window:SetFrameStrata("FULLSCREEN_DIALOG"); window:SetFrameLevel(700)
	window:SetMovable(true); window:SetClampedToScreen(true); window:EnableMouse(true)
	window:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	window:SetBackdropColor(.07, .07, .07, 1); window:SetBackdropBorderColor(0, 0, 0, 1)
	Feature.editor = window
	local header = CreateFrame("Button", nil, window)
	header:SetPoint("TOPLEFT", 2, -2); header:SetPoint("TOPRIGHT", -2, -2); NS.ReminderStyle.Header(header, "MOUSEOVER VISIBILITY")
	header:RegisterForDrag("LeftButton"); header:SetScript("OnDragStart", function() if Editable() then window:StartMoving() end end)
	header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local close = NS.ReminderStyle.CloseButton(header, function() window:Hide() end); close:SetPoint("TOPRIGHT")
	Text(window, "Account-wide. Disable Mouseover Action Settings before enabling this replacement.\nUnchecked instance types use hover. Unconfigured frames retain native behavior.", 16, -34, 850)
	for index, value in ipairs({ "frames", "groups" }) do
		local key = value
		local button = NS.ReminderStyle.Button(window, key == "frames" and "Individual frames" or "Linked groups", 180)
		button:SetPoint("TOPLEFT", 16 + (index - 1) * 190, -74)
		button:SetScript("OnClick", function() if Editable() then mode, selected = key, 1; Refresh() end end)
	end
	left = Scroll(window, 16, -112, 240, 54)
	right = Scroll(window, 296, -112, 558, 18)
	title = Text(right, "", 8, -4)
	note = Text(right, "", 8, -26)
	note:SetHeight(38)
	nameBox = CreateFrame("EditBox", nil, right, "InputBoxTemplate")
	nameBox:SetSize(300, 24); nameBox:SetPoint("TOPLEFT", 16, -72); nameBox:SetAutoFocus(false)
	local function Rename(self)
		if not Editable() or refreshing or mode ~= "groups" then return end
		local text = self:GetText():match("^%s*(.-)%s*$")
		if text ~= "" then Config().name = text:sub(1, 40); Changed() end
	end
	nameBox:SetScript("OnEnterPressed", function(self) Rename(self); self:ClearFocus() end)
	nameBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local enabled = Check(right, "Use hover visibility for this frame / group", 8, -108, function(value) Config(true).enabled = value; Changed() end)
	controls[#controls + 1] = { widget = enabled, key = "enabled", check = true }
	Text(right, "Always show in (unchecked = hover)", 8, -150)
	for index, entry in ipairs(Feature:GetInstances()) do
		local key = entry[1]
		local check = Check(right, entry[2], 8 + ((index - 1) % 2) * 265, -176 - math.floor((index - 1) / 2) * 32, function(value)
			local config = Config(true); config.always = config.always or {}; config.always[key] = value; Changed()
		end)
		controls[#controls + 1] = { widget = check, instance = key, check = true }
	end
	local combat = Check(right, "Always show in combat (any location)", 8, -270, function(value) Config(true).combat = value; Changed() end)
	controls[#controls + 1] = { widget = combat, key = "combat", check = true }
	Slider("minimum", "Hidden opacity (%)", 0, 100, 1, 0, -306, 100)
	Slider("delay", "Delay before hiding (seconds)", 0, 10, .1, 2.5, -378)
	Slider("fadeIn", "Fade in (seconds)", 0, 2, .01, .16, -450)
	Slider("fadeOut", "Fade out (seconds)", 0, 2, .01, .25, -522)
	Text(right, "Group members (each frame can belong to one group)", 8, -578)
	add = NS.ReminderStyle.Button(window, "Add group", 114, 26); add:SetPoint("BOTTOMLEFT", 16, 14)
	add:SetScript("OnClick", function()
		if not Editable() then return end
		local _, groups = Feature:GetConfig(); if #groups >= 8 then return end
		groups[#groups + 1] = { name = "Group " .. (#groups + 1), enabled = true, members = {} }
		mode, selected = "groups", #groups; Changed()
	end)
	remove = NS.ReminderStyle.Button(window, "Remove group", 126, 26); remove:SetPoint("LEFT", add, "RIGHT", 8, 0)
	remove:SetScript("OnClick", function()
		if not Editable() or mode ~= "groups" then return end
		local _, groups = Feature:GetConfig(); table.remove(groups, selected); selected = math.max(1, math.min(selected, #groups)); Changed()
	end)
	window:SetScript("OnEvent", function() window:Hide() end)
	window:SetScript("OnShow", function() window:RegisterEvent("PLAYER_REGEN_DISABLED") end)
	window:SetScript("OnHide", function()
		window:StopMovingOrSizing(); nameBox:ClearFocus(); window:UnregisterAllEvents()
	end)
	UISpecialFrames[#UISpecialFrames + 1] = "BetterUIHoverEditor"
end
Refresh = function()
	if not Editable() then return end
	refreshing = true
	local singles, groups = Feature:GetConfig()
	local list = mode == "groups" and groups or Feature:GetCatalog()
	if mode == "frames" then
		local found
		for index, entry in ipairs(list) do if entry[1] == selectedFrameKey then selected, found = index, true; break end end
		if not found then selected, selectedFrameKey = 1, list[1][1] end
	end
	selected = math.max(1, math.min(selected, #list))
	for index = 1, math.max(#list, #rows) do
		local entry = list[index]
		if entry then
			if not rows[index] then
				local rowIndex = index
				local row = NS.ReminderStyle.Button(left, "", 230, 26); rows[index] = row
				row:SetPoint("TOPLEFT", 0, -(index - 1) * 30); row:GetFontString():SetJustifyH("LEFT")
				row:SetScript("OnClick", function()
					if not Editable() then return end
					nameBox:ClearFocus(); selected = rowIndex
					if mode == "frames" then selectedFrameKey = Feature:GetCatalog()[rowIndex][1] end
					Refresh()
				end)
			end
			rows[index]:SetText((mode == "groups" and (entry.name or "Group " .. index) or entry[2]))
			rows[index].Background:SetColorTexture(index == selected and .28 or .14, index == selected and .23 or .14, .14, 1)
			rows[index]:Show()
		elseif rows[index] then rows[index]:Hide() end
	end
	left:SetHeight(math.max(1, #list * 30))
	add:SetEnabled(#groups < 8); remove:SetEnabled(mode == "groups" and #groups > 0)
	right:Show()
	if #list == 0 then right:Hide(); refreshing = false; return end
	local config = Config()
	local owner = mode == "frames" and Feature:FindGroup(Feature:GetCatalog()[selected][1])
	local editable = not owner
	title:SetText(mode == "groups" and (config.name or "Group " .. selected) or Feature:GetCatalog()[selected][2])
	note:SetText(owner and ("Controlled by group " .. owner .. ". Edit it under Linked groups, or remove its membership first.")
		or "Independent rules. These choices apply only to this frame or this linked group.")
	nameBox:SetShown(mode == "groups"); if mode == "groups" then nameBox:SetText(config.name or "Group " .. selected) end
	for _, control in ipairs(controls) do
		if control.instance then control.widget:SetChecked(config.always and config.always[control.instance] == true)
		elseif control.check then control.widget:SetChecked(config[control.key] == true)
		else control.widget:SetValue((tonumber(config[control.key]) or control.default) * control.factor) end
		control.widget:SetEnabled(editable)
	end
	local entries = Feature:GetCatalog()
	for index = 1, math.max(#entries, #memberChecks) do
		local entry = entries[index]
		local check = memberChecks[index]
		if entry then
			if not check then
				check = Check(right, entry[2], 8 + ((index - 1) % 2) * 265, -604 - math.floor((index - 1) / 2) * 30, function(value)
					if mode ~= "groups" then return end
					local config = Config(); config.members = config.members or {}; config.members[memberChecks[index].key] = value; Changed()
				end)
				memberChecks[index] = check
			end
			check.key = entry[1]; check.Text:SetText(entry[2]); check:Show()
			local group = Feature:FindGroup(entry[1])
			check:SetChecked(mode == "groups" and config.members and config.members[entry[1]] == true)
			check:SetEnabled(mode == "groups" and (not group or group == selected))
		elseif check then check:Hide() end
	end
	right:SetHeight(math.max(930, 640 + math.ceil(#entries / 2) * 30))
	refreshing = false
end
function Feature:OpenEditor()
	if InCombatLockdown() then NS.Print("Mouseover visibility settings are unavailable in combat."); return end
	-- Hand off rather than leave the main settings window behind this editor.
	-- Otherwise closing only the editor leaves ForceReveal's settings override
	-- active, making freshly configured groups appear to require a reload.
	if NS.CloseSettings then NS.CloseSettings() end
	if not window then Create() end
	window:SetScale(math.min(1, math.max(1, UIParent:GetWidth() - 40) / 900, math.max(1, UIParent:GetHeight() - 40) / 680))
	window:ClearAllPoints(); window:SetPoint("CENTER"); window:Show(); window:Raise(); Refresh()
end
