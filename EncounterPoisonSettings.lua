local _, NS = ...
local Feature = NS.Features.EncounterPoisonReminder
function Feature:BuildSettings(content)
	local boss, poison, phase, query, page, savedPage, spec = nil, nil, "before", "", 1, 1, nil
	local catalog, instances, selectedInstance, rows, saved, tiles = nil, nil, nil, {}, {}, {}
	local Render
	local function Available() return content:IsVisible() and not InCombatLockdown() end
	local function Label(text, x, y, width, height)
		local label = NS.ReminderStyle.Text(content, "GameFontHighlightSmall"); label:SetPoint("TOPLEFT", x, y); label:SetWidth(width); label:SetHeight(height or 20); label:SetJustifyH("LEFT"); label:SetText(text); return label
	end
	local function Button(text, x, y, width, callback)
		local button = NS.ReminderStyle.Button(content, text, width, 24); button:SetPoint("TOPLEFT", x, y)
		button:SetScript("OnClick", function() if Available() then callback() end end); return button
	end
	Label("Select a dungeon or raid, optionally select a boss, then choose a poison. Shows once per visit/run; dismiss or apply the poison.", 16, -4, 500, 36)
	local search = CreateFrame("EditBox", nil, content, "InputBoxTemplate")
	search:SetPoint("TOPLEFT", 22, -50); search:SetSize(310, 24); search:SetAutoFocus(false); search:SetMaxLetters(100); search:EnableMouse(true)
	search:SetFontObject(GameFontHighlight)
	local hint = Label("Search dungeons and raids...", 28, -54, 290)
	local resultCount = Label("", 240, -222, 270)
	Button("Back to instances", 16, -256, 170, function()
		selectedInstance, boss, query, page = nil, nil, "", 1; search:SetText(""); Render()
	end)
	local instanceLabel = Label("No instance selected", 200, -258, 306, 20)
	local selected = Label("All encounters in this instance", 16, -282, 500, 16)
	local function UseName()
		if not selectedInstance then return end
		local named = self:NamedEncounter(search:GetText())
		if not named then return end
		boss = named
		for _, entry in ipairs(catalog or {}) do if entry.instance == selectedInstance.name and entry.name:lower() == named.name:lower() then boss = entry; break end end
		search:ClearFocus(); Render()
	end
	local useName = Button("Use exact name", 344, -50, 160, UseName)
	local before = Button("Before encounter", 16, -300, 170, function() phase = "before"; Render() end)
	local after = Button("After its defeat", 196, -300, 170, function() phase = "after"; Render() end)
	local function Readable(value) if not (issecretvalue and issecretvalue(value)) then return value end end
	for index, entry in ipairs(self.Poisons) do
		local tile = CreateFrame("Button", nil, content); tile:SetSize(64, 66); tile:SetPoint("TOPLEFT", 16 + (index - 1) * 71, -338)
		local icon = tile:CreateTexture(nil, "ARTWORK"); icon:SetPoint("TOP", 0, 0); icon:SetSize(36, 36); icon:SetTexture(C_Spell.GetSpellTexture(entry.id))
		local label = NS.ReminderStyle.Text(tile, "GameFontHighlightSmall"); label:SetPoint("TOP", 0, -40); label:SetWidth(70); label:SetText(entry.name)
		tile:SetScript("OnClick", function()
			if Available() and C_SpellBook and Readable(C_SpellBook.IsSpellKnown(entry.id)) == true then poison = entry.id; Render() end
		end)
		tile:SetScript("OnEnter", function() if Available() then GameTooltip:SetOwner(tile, "ANCHOR_RIGHT"); GameTooltip:SetSpellByID(entry.id); GameTooltip:Show() end end)
		tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
		tiles[#tiles + 1] = { icon = icon, label = label, id = entry.id }
	end
	local status = Label("", 16, -444, 500, 36)
	local add = Button("Add reminder", 16, -410, 170, function()
		if not selectedInstance or not poison then status:SetText("Select an instance and one poison. The boss is optional."); return end
		local selection = {}; for key, value in pairs(boss or {}) do selection[key] = value end
		selection.instanceName = selectedInstance.name
		if self:Add(selection, poison, boss and phase or "before") then status:SetText("Reminder added. Shows once per visit/run."); Render() else status:SetText("Already saved, or no room for another reminder.") end
	end)
	for index = 1, 4 do
		local row = Button("", 16, -84 - (index - 1) * 32, 490, function() end)
		row.art = row:CreateTexture(nil, "ARTWORK"); row.art:SetSize(22, 22); row.art:SetPoint("LEFT", 4, 0)
		rows[index] = row
	end
	local previous = Button("Previous", 16, -216, 100, function() page = math.max(1, page - 1); Render() end)
	local nextButton = Button("Next", 126, -216, 100, function() page = page + 1; Render() end)
	Label("Saved encounter reminders", 16, -486, 500)
	for index = 1, 4 do
		local label = Label("", 16, -512 - (index - 1) * 46, 440, 42)
		local remove = Button("X", 470, -512 - (index - 1) * 46, 30, function() end)
		saved[index] = { label = label, remove = remove }
	end
	local savedPrevious = Button("Previous", 16, -704, 100, function() savedPage = math.max(1, savedPage - 1); Render() end)
	local savedNext = Button("Next", 126, -704, 100, function() savedPage = savedPage + 1; Render() end)
	Render = function()
		if not Available() then return end
		local current = self:Spec()
		if current ~= spec then spec, boss, poison, selectedInstance, savedPage = current, nil, nil, nil, 1 end
		if not instances then instances = self:GetInstances() end
		if not catalog then catalog = self:GetEncounters() end
		local filtered = {}
		for _, entry in ipairs(selectedInstance and catalog or instances) do
			local same = not selectedInstance or entry.journalInstance == selectedInstance.id or entry.instance == selectedInstance.name
			if same and entry.name:lower():find(query, 1, true) then filtered[#filtered + 1] = entry end
		end
		page = math.max(1, math.min(page, math.max(1, math.ceil(#filtered / 4))))
		for index, row in ipairs(rows) do
			local entry = filtered[(page - 1) * 4 + index]; row:SetShown(entry ~= nil)
			if entry then row:SetText((boss == entry and "|cffffd100" or "") .. entry.name .. (boss == entry and "|r" or ""))
				row.art:SetShown(entry.icon ~= nil)
				if entry.icon then
					row.art:SetTexture(entry.icon)
					if entry.texCoords then row.art:SetTexCoord(unpack(entry.texCoords)) else row.art:SetTexCoord(0, 1, 0, 1) end
				end
				row:SetScript("OnClick", function()
					if not Available() then return end
					if not selectedInstance then selectedInstance = entry; boss = nil; query, page = "", 1; search:SetText("")
					elseif boss == entry then boss = nil else boss = entry end
					search:ClearFocus(); Render()
				end)
			end
		end
		resultCount:SetText(#filtered .. (selectedInstance and " encounters (optional)" or " instances")); hint:SetShown(query == "")
		hint:SetText(selectedInstance and "Optional: English boss / enemy name..." or "Search dungeons and raids...")
		useName:SetEnabled(selectedInstance ~= nil and self:NamedEncounter(search:GetText()) ~= nil)
		instanceLabel:SetText(selectedInstance and selectedInstance.name or "Select an instance above")
		previous:SetEnabled(page > 1); nextButton:SetEnabled(page * 4 < #filtered)
		selected:SetText(boss and ("Encounter: " .. boss.name) or "All encounters in this instance (no boss restriction)")
		if not boss then phase = "before" end
		before:SetShown(boss ~= nil); after:SetShown(boss ~= nil)
		before:SetText(phase == "before" and "|cffffd100Before encounter|r" or "Before encounter")
		after:SetText(phase == "after" and "|cffffd100After its defeat|r" or "After its defeat")
		for _, tile in ipairs(tiles) do
			local known = C_SpellBook and Readable(C_SpellBook.IsSpellKnown(tile.id)) == true
			tile.icon:SetDesaturated(not known); tile.icon:SetAlpha(known and 1 or .3)
			if poison == tile.id then tile.label:SetTextColor(0, 1, 1, 1) else tile.label:SetTextColor(1, 1, 1, 1) end
		end
		add:SetEnabled(selectedInstance ~= nil and poison ~= nil)
		before:SetEnabled(boss ~= nil); after:SetEnabled(boss ~= nil)
		local rules = self:GetRules()
		savedPage = math.max(1, math.min(savedPage, math.max(1, math.ceil(#rules / 4))))
		for index, row in ipairs(saved) do
			local position = (savedPage - 1) * 4 + index; local rule = rules[position]
			row.label:SetShown(rule ~= nil); row.remove:SetShown(rule ~= nil)
			if rule then
				local name = tostring(rule.poison); for _, entry in ipairs(self.Poisons) do if entry.id == rule.poison then name = entry.name end end
				row.label:SetText((rule.instance or "Exact encounter name") .. (rule.name and (" - " .. rule.name) or " (whole instance)") .. "\n" .. (rule.phase == "after" and "After defeat: " or "Use: ") .. name .. " Poison")
				row.remove:SetScript("OnClick", function() if Available() then self:Remove(position); Render() end end)
			end
		end
		savedPrevious:SetEnabled(savedPage > 1); savedNext:SetEnabled(savedPage * 4 < #rules)
	end
	search:SetScript("OnTextChanged", function(edit)
		if not Available() then return end
		query, page, boss = edit:GetText():lower():match("^%s*(.-)%s*$"), 1, nil; Render()
	end)
	search:SetScript("OnEnterPressed", function() if Available() then UseName() end end)
	search:SetScript("OnEscapePressed", function() search:ClearFocus() end)
	content:HookScript("OnShow", function() catalog, instances = nil, nil; Render() end)
	content:HookScript("OnHide", function() search:ClearFocus(); if GameTooltip then GameTooltip:Hide() end end)
	Render()
	return 746
end
