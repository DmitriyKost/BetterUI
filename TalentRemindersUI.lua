local _, NS = ...
local Feature = NS.Features.TalentReminders
local MAP_ICON, BUILD_ICON = "Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Book_09"
local FULL_COORDS = { 0, 1, 0, 1 }

function Feature:BuildSettings(content, changed, sliderFactory)
	local scope, requirement, instance, boss, selected = "dungeon", "talent"
	local policy = "require"
	local chosen = {}
	local rows, refresh, loading, expanded = {}, nil, false, false
	local where, what, add, summary, back
	local function Editable() return not InCombatLockdown() and content:IsVisible() end
	local function Text(parent, caption, font)
		local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
		text:SetJustifyH("LEFT"); text:SetText(caption); return text
	end
	local function Label(caption, y, height)
		local text = Text(content, caption); text:SetPoint("TOPLEFT", 16, y); text:SetPoint("TOPRIGHT", -16, y); text:SetHeight(height); return text
	end
	local function Button(parent, caption, width, x, y, action)
		local button = NS.ReminderStyle.Button(parent, caption, width, 26)
		button:SetPoint("TOPLEFT", x, y); button:SetScript("OnClick", function(self) if Editable() then action(self) end end); return button
	end
	local status = Label("", -458, 32)
	local function Message(text) status:SetText(text) end
	local function Targets()
		local out = {}; for _, item in pairs(chosen) do out[#out + 1] = item end
		table.sort(out, function(a, b) return a.id < b.id end); return out
	end
	local function Selection()
		local targets = Targets()
		local ready = selected and (scope == "boss" and instance and boss or scope ~= "boss" and #targets > 0)
		add:SetEnabled(ready and true or false)
		local description
		if scope == "boss" then description = boss and boss.name or (instance and instance.name) or "Choose a raid and boss"
		else description = targets[1] and (targets[1].name .. (#targets > 1 and (" + " .. (#targets - 1) .. " more") or "")) or "Choose encounters" end
		summary:SetText("For: " .. description .. "\n" .. (policy == "avoid" and "Avoid: " or "Requires: ") .. (selected and selected.name or "Choose a talent or build"))
		if back then back:SetText(scope == "boss" and "Back" or "Clear"); back:SetShown(scope == "boss" and instance ~= nil or scope ~= "boss" and #targets > 0) end
		if where then
			where.title:SetText(scope == "boss" and instance and ("Boss in " .. instance.name) or ("1. Where" .. (scope ~= "boss" and #targets > 0 and (" - " .. #targets .. " selected") or "")))
			where.title:SetPoint("TOPRIGHT", back and back:IsShown() and -72 or -8, -8)
		end
	end
	local function Segments(parent, options, current, choose)
		local tabs = {}
		local function Update()
			for key, tab in pairs(tabs) do tab.selected = current() == key; tab.active:SetShown(tab.selected) end
		end
		for index, option in ipairs(options) do
			local key = option[1]; local count = #options
			local tab = Button(parent, option[2], count == 3 and 76 or 116, 8 + (index - 1) * (count == 3 and 80 or 120), -30, function() choose(key); Update(); Selection() end)
			tab.active = tab:CreateTexture(nil, "OVERLAY"); tab.active:SetColorTexture(1, 0.78, 0.18, 1)
			tab.active:SetPoint("BOTTOMLEFT"); tab.active:SetPoint("BOTTOMRIGHT"); tab.active:SetHeight(2); tabs[key] = tab
		end
		Update()
	end
	local function Picker(caption, side, fallback, pick)
		local pane = CreateFrame("Frame", nil, content); pane:SetHeight(286)
		if side == "left" then
			pane:SetPoint("TOPLEFT", content, "TOPLEFT", 16, -92); pane:SetPoint("TOPRIGHT", content, "TOP", -6, -92)
		else pane:SetPoint("TOPLEFT", content, "TOP", 6, -92); pane:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, -92) end
		local bg = pane:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(pane); bg:SetColorTexture(0.10, 0.10, 0.10, 0.85)
		local title = Text(pane, caption, "GameFontHighlight"); title:SetPoint("TOPLEFT", 8, -8); title:SetPoint("TOPRIGHT", -8, -8); title:SetWordWrap(false); title:SetHeight(16)
		local search = CreateFrame("EditBox", nil, pane, "InputBoxTemplate"); search:SetAutoFocus(false); search:SetHeight(24)
		search:SetPoint("TOPLEFT", 12, -64); search:SetPoint("TOPRIGHT", -10, -64); search:SetMaxLetters(80)
		search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		local hint = Text(pane, "Type to filter..."); hint:SetPoint("LEFT", search, "LEFT", 3, 0)
		local picker = { pane = pane, title = title, search = search, data = {}, filtered = {}, rows = {}, page = 1, fallback = fallback }
		local count = Text(pane, ""); count:SetPoint("BOTTOMLEFT", 8, 10)
		local function Render()
			if not Editable() then return end
			local pages = math.max(1, math.ceil(#picker.filtered / 5)); picker.page = math.min(picker.page, pages)
			count:SetText(#picker.filtered .. " results - " .. picker.page .. "/" .. pages)
			picker.previous:SetEnabled(picker.page > 1); picker.next:SetEnabled(picker.page < pages)
			for index = 1, 5 do
				local row = picker.rows[index]
				if not row then
					row = CreateFrame("Button", nil, pane); picker.rows[index] = row
					local y = -98 - (index - 1) * 32
					row:SetHeight(32); row:SetPoint("TOPLEFT", pane, "TOPLEFT", 6, y); row:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -6, y)
					row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints(row)
					row.mark = row:CreateTexture(nil, "OVERLAY"); row.mark:SetColorTexture(1, 0.78, 0.18, 1); row.mark:SetPoint("TOPLEFT"); row.mark:SetPoint("BOTTOMLEFT"); row.mark:SetWidth(2)
					local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(row); hover:SetColorTexture(1, 1, 1, 0.08)
					row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(26, 26); row.icon:SetPoint("LEFT", 5, 0)
					row.label = Text(row, ""); row.label:SetPoint("LEFT", 37, 0); row.label:SetPoint("RIGHT", -4, 0); row.label:SetWordWrap(false)
					row:SetScript("OnClick", function(self) if not Editable() or not self.choice then return end; pick(self.choice); Selection() end)
					row:SetScript("OnEnter", function(self)
						if not Editable() or not self.choice or not self.choice.spellID then return end
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetSpellByID(self.choice.spellID)
					end)
					row:SetScript("OnLeave", function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
				end
				row.choice = picker.filtered[(picker.page - 1) * 5 + index]
				if row.choice then
					local active
					if picker.isSelected then active = picker.isSelected(row.choice) else active = picker.selected == row.choice end
					row.bg:SetColorTexture(0.22, 0.18, 0.10, active and 1 or 0); row.mark:SetShown(active)
					row.icon:SetTexture(row.choice.icon or picker.fallback); row.icon:SetTexCoord(unpack(row.choice.texCoords or FULL_COORDS)); row.label:SetText(row.choice.name); row:Show()
				else row:Hide() end
			end
			picker.empty:SetShown(#picker.filtered == 0)
			picker.empty:SetText(#picker.data == 0 and (side == "left" and "No encounter data yet. Open Adventure Guide, then reopen this section." or "No talent/build data. Apply or cancel pending changes in Talents, then reopen this section.") or "No matches. Try another name.")
		end
		picker.empty = Text(pane, "No matches. Try another name."); picker.empty:SetPoint("TOPLEFT", 10, -104); picker.empty:SetPoint("TOPRIGHT", -10, -104); picker.empty:SetHeight(48)
		picker.previous = Button(pane, "Prev", 46, 140, -258, function() picker.page = math.max(1, picker.page - 1); Render() end)
		picker.next = Button(pane, "Next", 46, 190, -258, function() picker.page = picker.page + 1; Render() end)
		function picker:Filter()
			if not Editable() or loading then return end
			local query = self.search:GetText():lower(); self.filtered = {}; self.page = 1
			hint:SetShown(query == "")
			for _, item in ipairs(self.data) do if item.name:lower():find(query, 1, true) then self.filtered[#self.filtered + 1] = item end end
			Render()
		end
		function picker:Load(data, selection)
			self.data, self.selected = data, selection; self:Filter()
		end
		picker.Render = Render
		search:SetScript("OnTextChanged", function() picker:Filter() end)
		return picker
	end
	local function ContextData()
		if scope == "boss" and instance then return Feature:GetBosses(instance.id) end
		local out = {}
		for _, item in ipairs(Feature:GetInstances()) do if item.kind == (scope == "dungeon" and "dungeon" or "raid") then out[#out + 1] = item end end
		return out
	end
	local function LoadContext()
		if not Editable() then return end
		where:Load(ContextData(), scope == "boss" and boss or instance)
	end
	local function LoadRequirements()
		if not Editable() then return end
		local data = requirement == "talent" and Feature:GetTalents() or Feature:GetBuilds()
		if selected then
			local previous = selected; selected = nil
			for _, entry in ipairs(data) do if (entry.entryID or entry.id) == (previous.entryID or previous.id) then selected = entry; break end end
		end
		what:Load(data, selected)
	end
	where = Picker("1. Where", "left", MAP_ICON, function(choice)
		if scope ~= "boss" then if chosen[choice.id] then chosen[choice.id] = nil else chosen[choice.id] = choice end; where.Render()
		elseif instance then boss = choice; where.selected = choice; where.Render()
		else instance, boss = choice, nil; where.selected = nil; where.search:SetText(""); LoadContext() end
	end)
	where.isSelected = function(choice) return scope == "boss" and boss == choice or scope ~= "boss" and chosen[choice.id] ~= nil end
	what = Picker("2. Required talent / build", "right", BUILD_ICON, function(choice) selected = choice; what.selected = choice; what.Render() end)
	Segments(where.pane, { { "dungeon", "Dungeon" }, { "raid", "Raid" }, { "boss", "Raid boss" } }, function() return scope end, function(key)
		if scope ~= key then scope, instance, boss = key, nil, nil; where.search:SetText(""); LoadContext() end
	end)
	Segments(what.pane, { { "talent", "Talent" }, { "build", "Saved build" } }, function() return requirement end, function(key)
		if requirement ~= key then requirement, selected = key, nil; what.search:SetText(""); LoadRequirements() end
	end)
	back = Button(where.pane, "Clear", 54, 0, 0, function() if scope == "boss" then instance, boss = nil, nil else chosen = {} end; where.search:SetText(""); LoadContext(); Selection() end)
	back:ClearAllPoints(); back:SetPoint("TOPRIGHT", -8, -4); back:SetHeight(20)
	summary = Label("", -384, 32)
	summary:ClearAllPoints(); summary:SetPoint("TOPLEFT", 196, -384); summary:SetPoint("TOPRIGHT", -16, -384)
	local policyTabs = {}
	for index, value in ipairs({ "require", "avoid" }) do
		local key = value
		local tab = Button(content, key == "require" and "Require" or "Avoid", 80, 16 + (index - 1) * 84, -386, function()
			policy = key
			for name, button in pairs(policyTabs) do button.active:SetShown(name == policy) end
			Selection()
		end)
		tab.active = tab:CreateTexture(nil, "OVERLAY"); tab.active:SetColorTexture(1, 0.78, 0.18, 1)
		tab.active:SetPoint("BOTTOMLEFT"); tab.active:SetPoint("BOTTOMRIGHT"); tab.active:SetHeight(2); tab.active:SetShown(key == policy)
		policyTabs[key] = tab
	end
	add = Button(content, "Add reminder", 146, 16, -424, function()
		local targets = Targets()
		if not selected or (scope == "boss" and (not instance or not boss)) or (scope ~= "boss" and #targets == 0) then return end
		local first = scope == "boss" and instance or targets[1]
		local savedScope = scope
		if scope ~= "boss" then
			savedScope = targets[1].kind
			for _, target in ipairs(targets) do if target.kind ~= savedScope then savedScope = "instances"; break end end
		end
		local rule = { scope = savedScope, instanceID = first.id, bossID = boss and boss.id, name = boss and boss.name or (first.name .. (#targets > 1 and (" + " .. (#targets - 1) .. " more") or "")),
			requirement = requirement, policy = policy, entryID = selected.entryID, spellID = selected.spellID, configID = selected.id, expectedName = selected.name,
			contextIcon = boss and boss.icon or first.icon, icon = selected.icon }
		if scope ~= "boss" then
			rule.instances = {}
			for _, target in ipairs(targets) do rule.instances[#rule.instances + 1] = { instanceID = target.id, name = target.name, kind = target.kind, contextIcon = target.icon } end
		end
		if Feature:AddRule(rule) then Message("Reminder saved."); refresh(); changed() else Message("Couldn't save. Refresh talents or check the 64-rule limit.") end
	end)
	-- Place status below the action strip rather than over the buttons.
	status:ClearAllPoints(); status:SetPoint("TOPLEFT", 16, -460); status:SetPoint("TOPRIGHT", -16, -460)
	Button(content, "Check now", 116, 170, -424, function() local _, message = Feature:Check(true); Message(message) end)
	Button(content, "Talents shortcut", 136, 294, -424, function() Feature:ShowTalentShortcut() end)
	local enabled = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate"); enabled:SetPoint("TOPLEFT", 16, -4); enabled.Text:SetText("Enable talent reminders")
	enabled:SetScript("OnClick", function(self)
		if not Editable() then return end
		NS.DB.enableTalentReminders = self:GetChecked() and true or false
		if NS.DB.enableTalentReminders then Feature:Enable() else Feature:Disable() end
		if NS.FireSettingChanged then NS.FireSettingChanged() end
		refresh()
	end)
	Label("Select encounters and a talent/build, then Require or Avoid. Avoid warns when that talent is taken or that build name is selected. Build checks are name-only. Rules are saved per specialization.", -38, 44)
	local upcoming = Button(content, "Upcoming boss: auto", 280, 16, -500, function(self)
		local context = Feature:Context(); if not context then Message("Enter a raid to select the upcoming boss."); return end
		MenuUtil.CreateContextMenu(self, function(_, menu)
			if menu.SetTag then menu:SetTag("MENU_BETTERUI_TALENT_UPCOMING_BOSS") end
			menu:CreateButton("Automatic target/focus detection", function() if not Editable() then return end; Feature:SetUpcomingBoss(nil); self:SetText("Upcoming boss: auto") end)
			for _, item in ipairs(Feature:GetBosses(context.instanceID)) do local value = item
				menu:CreateButton(("|T%s:20:20|t %s"):format(value.icon or MAP_ICON, value.name), function() if not Editable() then return end; Feature:SetUpcomingBoss(value.id); self:SetText("Upcoming: " .. value.name) end)
			end
		end)
	end)
	local appearance = CreateFrame("Frame", nil, content); appearance:SetPoint("TOPLEFT", 0, -540); appearance:SetPoint("TOPRIGHT", 0, -540); appearance:SetHeight(140); appearance:Hide()
	local appearanceToggle = Button(content, "Position & size", 150, 0, -4, function(self)
		expanded = not expanded; appearance:SetShown(expanded); self:SetText(expanded and "Hide position & size" or "Position & size"); refresh(); changed()
	end)
	appearanceToggle:ClearAllPoints(); appearanceToggle:SetPoint("TOPRIGHT", -16, -4)
	if NS.AddonEditMode then appearanceToggle:Hide() end
	local lock = CreateFrame("CheckButton", nil, appearance, "UICheckButtonTemplate"); lock:SetPoint("TOPLEFT", 16, -4); lock.Text:SetText("Lock reminder position")
	lock:SetScript("OnClick", function(self) if Editable() then NS.DB.talentReminderLocked = self:GetChecked() and true or false; Feature:ResetDismissals(); Feature:Check() end end)
	Button(appearance, "Reset position", 140, 304, -4, function() NS.DB.talentReminderPosition = nil; Feature:Check() end)
	local width = sliderFactory(appearance, "talentReminderWidth", "Reminder width", 220, 600, 340, -56, function() Feature:Check() end, { targeted = true })
	local savedHeading = Label("SAVED REMINDERS - click to enable/disable", -548, 24)
	refresh = function()
		local extra = expanded and 152 or 0
		savedHeading:ClearAllPoints(); savedHeading:SetPoint("TOPLEFT", 16, -548 - extra); savedHeading:SetPoint("TOPRIGHT", -16, -548 - extra)
		enabled:SetChecked(NS.DB.enableTalentReminders == true); lock:SetChecked(NS.DB.talentReminderLocked ~= false); width:RefreshResourceValue(NS.DB.enableTalentReminders == true)
		back:SetShown(scope == "boss" and instance ~= nil)
		local name = Feature:GetUpcomingBossName(); upcoming:SetText(name and ("Upcoming: " .. name) or "Upcoming boss: auto")
		Selection()
		for index, rule in ipairs(Feature:GetRules()) do
			local row = rows[index]
			if not row then
				row = CreateFrame("Button", nil, content); rows[index] = row; row:SetHeight(56)
				local bg = row:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(row); bg:SetColorTexture(0.12, 0.12, 0.12, 0.95)
				row.mark = row:CreateTexture(nil, "OVERLAY"); row.mark:SetPoint("TOPLEFT"); row.mark:SetPoint("BOTTOMLEFT"); row.mark:SetWidth(2)
				row.context = row:CreateTexture(nil, "ARTWORK"); row.context:SetSize(30, 30); row.context:SetPoint("LEFT", 8, 0)
				row.talent = row:CreateTexture(nil, "ARTWORK"); row.talent:SetSize(30, 30); row.talent:SetPoint("LEFT", 44, 0)
				row.text = Text(row, ""); row.text:SetPoint("TOPLEFT", 82, -6); row.text:SetPoint("BOTTOMRIGHT", -90, 6)
				row.remove = Button(row, "Remove", 74, 0, 0, function() end); row.remove:ClearAllPoints(); row.remove:SetPoint("RIGHT", -8, 0)
			end
			local position, saved = index, rule
			local y = -580 - extra - (index - 1) * 60
			row:ClearAllPoints(); row:SetPoint("TOPLEFT", content, "TOPLEFT", 16, y); row:SetPoint("TOPRIGHT", content, "TOPRIGHT", -16, y)
			local a, b, coords = Feature:GetRuleIcons(rule); row.context:SetTexture(a); row.context:SetTexCoord(unpack(coords)); row.talent:SetTexture(b)
			row.mark:SetColorTexture(rule.enabled == false and 0.4 or 0.9, rule.enabled == false and 0.4 or 0.68, 0.15, 1)
			row.text:SetText((rule.enabled == false and "[Off] " or "[On] ") .. rule.name .. "\n" .. (rule.policy == "avoid" and "Avoid: " or "Require: ") .. (rule.expectedName or "Unknown requirement"))
			row:SetScript("OnClick", function() if Editable() then Feature:SetRuleEnabled(position, saved.enabled == false); refresh() end end)
			row:SetScript("OnEnter", function(self)
				if not Editable() then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(saved.expectedName or "Talent reminder")
				for _, target in ipairs(saved.instances or { saved }) do GameTooltip:AddLine(target.name, 0.8, 0.8, 0.8, true) end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function(self) if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
			row.remove:SetScript("OnClick", function() if Editable() then Feature:RemoveRule(position); refresh(); changed() end end); row:Show()
		end
		for index = #Feature:GetRules() + 1, #rows do rows[index]:Hide() end
		return 586 + extra + #Feature:GetRules() * 60
	end
	local function RefreshPickers()
		if not Editable() then return end
		LoadContext(); LoadRequirements(); refresh()
	end
	local listener, pending = CreateFrame("Frame"), false
	listener:SetScript("OnEvent", function()
		if not Editable() or pending then return end
		pending = true; C_Timer.After(0, function() pending = false; if Editable() then LoadRequirements(); Selection() end end)
	end)
	content:HookScript("OnShow", function()
		if not Editable() then return end
		for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_LIST_UPDATED", "TRAIT_NODE_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "SELECTED_LOADOUT_CHANGED" }) do listener:RegisterEvent(event) end
		RefreshPickers()
	end)
	content:HookScript("OnHide", function() listener:UnregisterAllEvents(); where.search:ClearFocus(); what.search:ClearFocus(); if GameTooltip then GameTooltip:Hide() end end)
	self.RefreshPickerData = function() if Editable() then RefreshPickers() end end
	self.ResetEditor = function()
		instance, boss, selected, chosen = nil, nil, nil, {}; loading = true; where.search:SetText(""); what.search:SetText(""); loading = false
		where.search:ClearFocus(); what.search:ClearFocus(); RefreshPickers()
	end
	self.editor = { where = where, what = what, add = add, summary = summary }
	self.refreshSettings = refresh
	return refresh
end
