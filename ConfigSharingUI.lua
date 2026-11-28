local _, NS = ...
local Sharing = NS.ConfigSharing
local state
local BuildTransferPage
local function Button(parent, text, width, height, x, y, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(width, height); button:SetPoint("TOPLEFT", x, y)
	local bg = button:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(button); bg:SetColorTexture(0.14, 0.14, 0.14, 1)
	local hover = button:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(button); hover:SetColorTexture(1, 0.82, 0.2, 0.08)
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", 10, 0); label:SetPoint("RIGHT", -10, 0); label:SetJustifyH("CENTER")
	button:SetFontString(label); button:SetText(text)
	button:SetScript("OnClick", function(self) if not InCombatLockdown() and parent:IsShown() then onClick(self) end end)
	return button
end
function Sharing:OpenWindow()
	if InCombatLockdown() then NS.Print("Profile copying is unavailable during combat."); return end
	if NS.CloseSettings then NS.CloseSettings() end
	self:SaveSnapshot()
	if state then state.window:Show(); state.window:Raise(); state.refresh(); return state end
	state = { page = 1, rows = {} }
	local window = CreateFrame("Frame", "BetterUIConfigSharing", UIParent)
	state.window = window; window:Hide(); window:SetSize(640, 510); window:SetPoint("CENTER")
	window:SetFrameStrata("FULLSCREEN_DIALOG"); window:SetFrameLevel(700); window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
	local bg = window:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(window); bg:SetColorTexture(0.06, 0.06, 0.06, 1)
	local header = CreateFrame("Button", nil, window); header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(32)
	local strip = header:CreateTexture(nil, "BACKGROUND"); strip:SetAllPoints(header); strip:SetColorTexture(0.12, 0.12, 0.12, 1)
	local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("LEFT", 12, 0); title:SetText("BetterUI — Copy appearance")
	header:RegisterForDrag("LeftButton"); header:SetScript("OnDragStart", function() window:StartMoving() end)
	header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT"); close:SetScript("OnClick", function() window:Hide() end)
	local copyPage = CreateFrame("Frame", nil, window); copyPage:SetAllPoints(window); state.copyPage = copyPage
	local function Label(text, y, height, parent)
		local label = (parent or copyPage):CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("TOPLEFT", 16, y); label:SetPoint("RIGHT", -16, 0); label:SetHeight(height); label:SetJustifyH("LEFT"); label:SetText(text)
		return label
	end
	local targetLabel = Label("", -44, 28, window)
	Label("Choose a saved character/spec to copy sizes, spacing, fonts and positions. Your abilities, items and feature switches stay unchanged. Account-wide styles are already shared.", -76, 36)
	local empty = Label("No other saved profiles yet. Log into the source character/spec once, then return here.", -160, 72)
	local summary = Label("Select a source profile above. Nothing changes until you copy.", -390, 62)
	local pageLabel = Label("", -354, 24)
	local previous, nextPage, apply
	local function Enable(button, enabled)
		button:SetEnabled(enabled); button:GetFontString():SetTextColor(enabled and 1 or 0.5, enabled and 1 or 0.5, enabled and 1 or 0.5)
	end
	state.refresh = function()
		if InCombatLockdown() or not window:IsShown() then return end
		local target, entries, selected = Sharing:GetTarget(), {}, nil
		targetLabel:SetText(target and ("Copy to: " .. target.name .. "-" .. target.realm .. " / " .. target.specName) or "Copy to: current character/spec")
		if not copyPage:IsShown() then
			if state.transfer then state.transfer.refresh() end
			return
		end
		for _, entry in ipairs(Sharing:GetSnapshots()) do
			local data = entry.data
			if not target or data.name ~= target.name or data.realm ~= target.realm or data.spec ~= target.spec then
				entries[#entries + 1] = entry
				if entry.key == state.sourceKey then selected = entry end
			end
		end
		state.data = selected and selected.data or nil
		if not selected then state.sourceKey = nil end
		local pages = math.max(1, math.ceil(#entries / 6)); state.page = math.min(state.page, pages)
		empty:SetShown(#entries == 0); previous:SetShown(pages > 1); nextPage:SetShown(pages > 1); pageLabel:SetShown(pages > 1)
		pageLabel:SetText("Page " .. state.page .. " / " .. pages)
		Enable(previous, state.page > 1); Enable(nextPage, state.page < pages)
		for index, row in ipairs(state.rows) do
			row.source = entries[(state.page - 1) * 6 + index]; row:SetShown(row.source ~= nil)
			if row.source then
				local data = row.source.data
				row.name:SetText(data.name .. "-" .. data.realm .. " / " .. data.specName)
				local saved = date and date("%d %b %H:%M", data.time) or tostring(data.time)
				row.detail:SetText(data.class .. "  ·  " .. saved)
				row.mark:SetShown(row.source.key == state.sourceKey)
			end
		end
		local plan, message
		if state.data then plan, message = Sharing:Plan(state.data) end
		Enable(apply, plan ~= nil and #plan > 0)
		summary:SetText(state.data and ("From " .. state.data.name .. " / " .. state.data.specName .. "\n" .. (plan and plan.summary or message))
			or (#entries == 0 and "Snapshots appear after logging into each character/spec. Native Blizzard Edit Mode layouts use Blizzard's own sharing."
			or "Select a source above, then Copy appearance & reload."))
	end
	for index = 1, 6 do
		local row = CreateFrame("Button", nil, copyPage); row:SetSize(608, 36); row:SetPoint("TOPLEFT", 16, -120 - (index - 1) * 38)
		local base = row:CreateTexture(nil, "BACKGROUND"); base:SetAllPoints(row); base:SetColorTexture(0.12, 0.12, 0.12, 0.8)
		local hover = row:CreateTexture(nil, "HIGHLIGHT"); hover:SetAllPoints(row); hover:SetColorTexture(1, 1, 1, 0.06)
		row.mark = row:CreateTexture(nil, "OVERLAY"); row.mark:SetColorTexture(1, 0.82, 0.2, 1)
		row.mark:SetPoint("TOPLEFT"); row.mark:SetPoint("BOTTOMLEFT"); row.mark:SetWidth(3)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); row.name:SetPoint("TOPLEFT", 12, -4); row.name:SetPoint("RIGHT", -12, 0); row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false); row.name:SetHeight(14)
		row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.detail:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2); row.detail:SetTextColor(0.65, 0.65, 0.65)
		row:SetScript("OnClick", function(self)
			if InCombatLockdown() or not window:IsShown() or not copyPage:IsShown() or not self.source then return end
			state.sourceKey = self.source.key; state.refresh()
		end)
		state.rows[index] = row
	end
	previous = Button(copyPage, "Previous", 80, 24, 434, -354, function() state.page = math.max(1, state.page - 1); state.refresh() end)
	nextPage = Button(copyPage, "Next", 80, 24, 524, -354, function() state.page = state.page + 1; state.refresh() end)
	apply = Button(copyPage, "Copy appearance & reload", 260, 30, 16, -466, function()
		if not window:IsShown() then return end
		if not state.data then return end
		local ok, message = Sharing:Apply(state.data)
		if ok then ReloadUI() else summary:SetText(message) end
	end)
	local navigation
	navigation = Button(window, "Import / Export strings", 220, 30, 404, -466, function()
		if copyPage:IsShown() then
			if not state.transfer then state.transfer = BuildTransferPage(window) end
			copyPage:Hide(); state.transfer.frame:Show(); navigation:SetText("Back to profiles")
		else
			state.transfer.edit:ClearFocus(); state.transfer.frame:Hide(); copyPage:Show(); navigation:SetText("Import / Export strings")
		end
		state.refresh()
	end)
	state.apply, state.summary = apply, summary
	window:SetScript("OnShow", function(self)
		if InCombatLockdown() then self:Hide(); return end
		self:Raise()
		self:SetScale(math.min(1, math.max(1, UIParent:GetWidth() - 40) / 640, math.max(1, UIParent:GetHeight() - 40) / 510))
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
	end)
	window:SetScript("OnHide", function(self)
		self:UnregisterEvent("PLAYER_REGEN_DISABLED"); self:StopMovingOrSizing()
		if state.transfer then state.transfer.edit:ClearFocus() end
	end)
	window:SetScript("OnEvent", function(self) self:Hide() end)
	UISpecialFrames[#UISpecialFrames + 1] = "BetterUIConfigSharing"
	window:Show(); state.refresh(); return state
end
NS.RefreshConfigSharingWindow = function()
	if state then state.refresh() end
end
function Sharing:CloseWindow() if state then state.window:Hide() end end

BuildTransferPage = function(owner)
	local transfer = { text = "", textKey = "" }
	local window = CreateFrame("Frame", nil, owner); window:SetAllPoints(owner); window:Hide()
	transfer.frame = window
	local description = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	description:SetPoint("TOPLEFT", 16, -76); description:SetPoint("RIGHT", -16, 0); description:SetHeight(36); description:SetJustifyH("LEFT")
	description:SetText("Export: press Export current, then Ctrl+C. Import: paste with Ctrl+V, then Read import. Only portable appearance/layout is shared; tracked abilities and enable switches stay unchanged.")
	local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -120); scroll:SetPoint("TOPRIGHT", -36, -120); scroll:SetHeight(210)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal); edit:SetSize(580, 210); edit:SetMaxLetters(131072)
	scroll:SetScrollChild(edit)
	local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("TOPLEFT", 16, -388); status:SetPoint("RIGHT", -16, 0); status:SetHeight(70); status:SetJustifyH("LEFT")
	local apply
	transfer.refresh = function()
		if InCombatLockdown() or not owner:IsShown() or not window:IsShown() then return end
		local plan, message
		if transfer.data then plan, message = Sharing:Plan(transfer.data) end
		apply:SetEnabled(plan ~= nil and #plan > 0)
		apply:GetFontString():SetTextColor(plan and 1 or 0.5, plan and 1 or 0.5, plan and 1 or 0.5)
		if transfer.data then
			local target = Sharing:GetTarget()
			if plan and #plan == 0 then status:SetText("No portable appearance settings were found in this profile."); return end
			status:SetText((plan and "Ready to import. " or "") .. (target and ("To " .. target.name .. " / " .. target.specName .. "\n") or "")
				.. "From " .. transfer.data.name .. " / " .. transfer.data.specName .. "\n" .. (plan and plan.summary or message))
		else status:SetText(transfer.error or "Paste an appearance string, then Read import to review it before applying.") end
	end
	edit:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		if text == transfer.text then return end
		local key = text:gsub("%s", "")
		local changed = key ~= transfer.textKey
		transfer.text, transfer.textKey = text, key
		local _, height = self:GetFont(); self:SetHeight(math.max(210, self:GetNumLines() * (height or 14) + 8)); scroll:UpdateScrollChildRect()
		if transfer.writing or not changed then return end
		transfer.data, transfer.error = nil, nil; transfer.refresh()
	end)
	edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	Button(window, "Export current", 180, 28, 16, -344, function()
		if not owner:IsShown() then return end
		local text, message = Sharing:Export(); if not text then status:SetText(message); return end
		transfer.writing = true; edit:SetText(text); transfer.writing = false
		transfer.text, transfer.textKey, transfer.data, transfer.error = text, text:gsub("%s", ""), nil, nil; transfer.refresh()
		edit:SetFocus(); edit:HighlightText(); status:SetText("Export ready. Ctrl+C copies the selected text. Share it or paste into this dialog on the destination installation.")
	end)
	Button(window, "Read import", 180, 28, 212, -344, function()
		if not owner:IsShown() then return end
		edit:ClearFocus()
		local text = edit:GetText()
		local data, message = Sharing:Decode(text)
		transfer.text, transfer.textKey, transfer.data, transfer.error = text, text:gsub("%s", ""), data, message; transfer.refresh()
	end)
	apply = Button(window, "Import & reload", 260, 30, 16, -466, function()
		if not owner:IsShown() then return end
		if not transfer.data then return end
		local ok, message = Sharing:Apply(transfer.data); if ok then ReloadUI() else status:SetText(message) end
	end)
	transfer.edit, transfer.status, transfer.apply = edit, status, apply
	return transfer
end
