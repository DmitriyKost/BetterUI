-- Addon-owned Edit Mode selections. Never register synthetic Blizzard systems
-- or modify native layout/selection tables. No gameplay polling.
local _, NS = ...
local Editor = { entries = {}, active = false }
NS.AddonEditMode = Editor
local driver = CreateFrame("Frame")
local nativeSelectionAppearance = setmetatable({}, { __mode = "k" })
local advancedWindows = setmetatable({}, { __mode = "k" })
local function DB() return NS.DB or BetterUIDB or {} end
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Number(value) value = Public(value); return type(value) == "number" and value == value and math.abs(value) < math.huge and value end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local result = {}; for key, child in pairs(value) do result[key] = Copy(child) end; return result
end
local function Capture(entry)
	if entry.capture then return entry.capture() end
	local values = {}
	for _, key in ipairs(entry.keys) do values[key] = Copy(DB()[key]) end
	return values
end
local function Snapshot(entry) entry.saved = Capture(entry) end
local function Equal(a, b)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, value in pairs(a) do if not Equal(value, b[key]) then return false end end
	for key in pairs(b) do if a[key] == nil then return false end end
	return true
end
local function RestoreSettings(entry)
	if entry.restore then entry.restore(entry.saved); return end
	for _, key in ipairs(entry.keys) do DB()[key] = Copy(entry.saved[key]) end
end
function Editor:Register(entry)
	assert(not self.entries[entry.id], "Duplicate Edit Mode entry")
	self.entries[entry.id] = entry
end
function Editor:IsEditing(id)
	local entry = self.entries[id]
	return self.active and entry and entry.participating == true
end
function Editor:RefreshPreview(id)
	local entry = self.entries[id]
	if self:IsEditing(id) and not InCombatLockdown() and entry.preview then
		if not entry.enabled() then self:RefreshEntries(); return end
		entry.preview()
	end
end
local function AnchorSelection(entry)
	local inset = entry.selectionInsets
	if not inset then entry.selection:SetAllPoints(entry.frame); return end
	entry.selection:ClearAllPoints()
	entry.selection:SetPoint("TOPLEFT", entry.frame, "TOPLEFT", -(inset.left or 0), inset.top or 0)
	entry.selection:SetPoint("BOTTOMRIGHT", entry.frame, "BOTTOMRIGHT", inset.right or 0, -(inset.bottom or 0))
end
function Editor:UpdateSelectionInteraction(entry)
	if not entry.selection then return end
	entry.selection:EnableMouse(not self.advanced)
	-- Match EditModeSystemSelectionBaseTemplate, not the dialog layer used
	-- for settings windows. A DIALOG outline can render over HUD Edit Mode.
	entry.selection:SetFrameStrata("MEDIUM")
	entry.selection:SetFrameLevel(1000)
end
function Editor:UpdateNativeSelectionAppearance()
	if InCombatLockdown() then return end
	if self.active and self.advanced then
		local manager = _G.EditModeManagerFrame
		-- Cosmetic regions only: the native hide/lock/show methods also rebuild
		-- party/raid previews and can install a tainted CompactUnitFrame OnUpdate.
		-- Keep all snapshots external and leave native selection/layout state alone.
		local function Suppress(selection)
			if selection and not (selection.IsForbidden and selection:IsForbidden())
				and not nativeSelectionAppearance[selection] then
				local alpha, mouse = Number(selection:GetAlpha()), Public(selection:IsMouseEnabled())
				if alpha and type(mouse) == "boolean" then
					nativeSelectionAppearance[selection] = { alpha = alpha, mouse = mouse }
					selection:SetAlpha(0); selection:EnableMouse(false)
				end
			end
		end
		-- Do not Hide/Show the grid: those scripts mutate native magnetism state.
		if manager then Suppress(manager.Grid) end
		-- The registry table can be protected. Use the same public lookup as
		-- EditModeStyle, including singleton and indexed systems.
		if manager and manager.GetRegisteredSystemFrame and Enum and Enum.EditModeSystem then
			local function Find(system, index)
				local frame = manager:GetRegisteredSystemFrame(system, index)
				if frame and not (frame.IsForbidden and frame:IsForbidden()) then Suppress(frame.Selection) end
			end
			local indices = { [0] = true }
			for index = 1, NUM_CHAT_WINDOWS or 10 do indices[index] = true end
			for name, values in pairs(Enum) do
				if type(name) == "string" and name:match("^EditMode.*SystemIndices$") and type(values) == "table" then
					for _, index in pairs(values) do if type(index) == "number" then indices[index] = true end end
				end
			end
			for _, system in pairs(Enum.EditModeSystem) do
				Find(system)
				for index in pairs(indices) do Find(system, index) end
			end
		end
	else
		for selection, state in pairs(nativeSelectionAppearance) do
			if not (selection.IsForbidden and selection:IsForbidden()) then
				selection:SetAlpha(state.alpha); selection:EnableMouse(state.mouse)
			end
			nativeSelectionAppearance[selection] = nil
		end
	end
end
function Editor:UpdateSelectionVisibility()
	self:UpdateNativeSelectionAppearance()
	if self.selectionRoot then
		self.selectionRoot:SetShown(self.active and not self.advanced and not self.nativeSelectionsHidden and not InCombatLockdown())
	end
end
function Editor:NativeSelectionsChanged(hidden)
	self.nativeSelectionsHidden = hidden or nil
	if hidden and self.active then
		self.selected = nil
		for _, entry in pairs(self.entries) do
			if entry.dragging then
				entry.frame:StopMovingOrSizing(); entry.dragging = nil
				if not InCombatLockdown() then entry.savePosition() end
			end
			if entry.panel then entry.panel:Hide() end
		end
		self:UpdateDirty()
	end
	self:UpdateSelectionVisibility()
end
function Editor:UpdateDirty()
	local dirty = false
	if self.active and not self.advanced then
		for _, entry in pairs(self.entries) do
			if entry.participating and not Equal(Capture(entry), entry.saved) then dirty = true; break end
		end
	end
	self.dirty = dirty
	for _, entry in pairs(self.entries) do if entry.panel then
		local enabled = self.active and dirty and not self.advanced and not InCombatLockdown()
		entry.panel.Apply:SetEnabled(enabled); entry.panel.Discard:SetEnabled(enabled)
		if entry.panel.Advanced then entry.panel.Advanced:SetText(dirty and "Apply & advanced options..." or "Advanced options...") end
	end end
	return dirty
end
local function PaintSelection(selection)
	local opacity = tonumber(DB().editModeHighlightOpacity) or 100
	opacity = math.max(0, math.min(100, opacity)) / 100
	for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }) do
		if selection[key] then selection[key]:SetAlpha(opacity) end
	end
	if selection.MouseOverHighlight then selection.MouseOverHighlight:SetAlpha(.4 * opacity) end
end
function Editor:Deselect(entry)
	if entry.panel then entry.panel:Hide() end
	if self.selected == entry then self.selected = nil end
	if self:IsEditing(entry.id) and entry.selection then
		entry.selection:ShowHighlighted(); PaintSelection(entry.selection)
	end
end
function Editor:Save()
	if not self.active or InCombatLockdown() then return end
	if not self:UpdateDirty() then return end
	for _, entry in pairs(self.entries) do if entry.participating then Snapshot(entry) end end
	self.dirty = false
	self:UpdateDirty()
	if NS.EditModeProfiles then NS.EditModeProfiles:SaveCurrent() end
	if NS.FireSettingChanged then NS.FireSettingChanged() end
end
function Editor:Cancel()
	if not self.active or InCombatLockdown() then return end
	if not self:UpdateDirty() then return end
	for _, entry in pairs(self.entries) do if entry.participating then
		RestoreSettings(entry)
		entry.refresh(); entry.restorePosition()
	end end
	self.dirty = false
	self:UpdateDirty()
	if self.selected then self:Select(self.selected) end
end
function Editor:Change(entry, control, value)
	if not self:IsEditing(entry.id) or InCombatLockdown() then return end
	control.set(value); entry.refresh(); self:UpdateDirty()
end
function Editor:OpenAdvanced(entry)
	if not self:IsEditing(entry.id) or InCombatLockdown() or not entry.openAdvanced then return end
	-- Keep preview ownership while the main settings window is open. Advanced
	-- settings are immediate normal settings, not a draft to roll back later.
	self:Save(); self:PauseForAdvanced(entry); entry.openAdvanced()
end
function Editor:PauseForAdvanced(entry)
	if not self.active or InCombatLockdown() then return end
	self.advanced, self.advancedEntry = true, entry
	for _, target in pairs(self.entries) do
		self:UpdateSelectionInteraction(target)
		if target.panel then target.panel:Hide() end
	end
	self:UpdateDirty()
	self:UpdateSelectionVisibility()
end
function Editor:ResumeAdvanced()
	if not self.advanced or next(advancedWindows) then return end
	for _, entry in pairs(self.entries) do if entry.participating then Snapshot(entry) end end
	if NS.EditModeProfiles then NS.EditModeProfiles:SaveCurrent() end
	local selected = self.advancedEntry
	self.advanced, self.advancedEntry = nil, nil
	if not self.active or InCombatLockdown() then return end
	self:RefreshEntries()
	for _, entry in pairs(self.entries) do self:UpdateSelectionInteraction(entry) end
	self:UpdateSelectionVisibility()
	if selected and self:IsEditing(selected.id) then self:Select(selected) end
	self:UpdateDirty()
end
function Editor:AdvancedWindowShown(window)
	if not self.active or InCombatLockdown() then return end
	advancedWindows[window] = true
	if not self.advanced then self:Save(); self:PauseForAdvanced(self.selected) end
end
function Editor:AdvancedWindowHidden(window)
	advancedWindows[window] = nil
	self:ResumeAdvanced()
end
local function Text(parent, text, x, y)
	local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("TOPLEFT", x, y); label:SetText(text); return label
end
local function Button(parent, label, x, y, width, callback)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width, 24); button:SetPoint("TOPLEFT", x, y); button:SetText(label)
	button:SetScript("OnClick", function() if Editor.active and not InCombatLockdown() then callback() end end)
	return button
end
function Editor:CreatePanel(entry)
	local panel = CreateFrame("Frame", nil, UIParent)
	panel:SetFrameStrata("FULLSCREEN_DIALOG"); panel:SetFrameLevel(500); panel:SetClampedToScreen(true); panel:EnableMouse(true)
	panel:SetMovable(true)
	local header = CreateFrame("Frame", nil, panel)
	header:SetPoint("TOPLEFT", 10, -4); header:SetPoint("TOPRIGHT", -40, -4); header:SetHeight(36)
	header:EnableMouse(true); header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function()
		if not Editor:IsEditing(entry.id) or InCombatLockdown() then return end
		panel.dragging = true; panel:StartMoving()
	end)
	header:SetScript("OnDragStop", function()
		if not panel.dragging then return end
		panel:StopMovingOrSizing(); panel.dragging = nil; panel.userPlaced = true
	end)
	panel:SetScript("OnHide", function()
		if panel.dragging then panel:StopMovingOrSizing(); panel.dragging = nil end
	end)
	panel.Header = header
	local border = CreateFrame("Frame", nil, panel, "DialogBorderTemplate"); border:SetAllPoints(panel)
	panel.Title = Text(panel, entry.label, 20, -20)
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2); close:SetScript("OnClick", function() Editor:Deselect(entry) end)
	panel.Close = close
	Text(panel, "Drag selection to move. Edits apply to your current BetterUI settings.", 20, -48):SetWidth(360)
	local y = -88
	for _, control in ipairs(entry.controls or {}) do
		local option = control
		if option.kind == "check" then
			local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
			check:SetPoint("TOPLEFT", 16, y); check.Text:SetText(option.label)
			check:SetScript("OnClick", function(self) Editor:Change(entry, option, self:GetChecked() and true or false) end)
			control.widget = check; y = y - 32
		elseif option.kind == "slider" then
			local slider = CreateFrame("Slider", nil, panel, "OptionsSliderTemplate")
			slider:SetPoint("TOPLEFT", 28, y - 16); slider:SetWidth(330)
			slider:SetMinMaxValues(option.min, option.max); slider:SetValueStep(option.step or 1); slider:SetObeyStepOnDrag(true)
			slider.Low:SetText(tostring(option.min)); slider.High:SetText(tostring(option.max))
			slider:SetScript("OnValueChanged", function(self, value)
				local step = option.step or 1; value = math.floor(value / step + .5) * step
				self.Text:SetFormattedText("%s: %g", option.label, value)
				if not self.refreshing then Editor:Change(entry, option, value) end
			end)
			control.widget = slider; y = y - 66
		elseif option.kind == "order" then
			control.widget = Button(panel, "", 20, y, 190, function()
				Editor:Change(entry, option, option.get()); Editor:Select(entry)
			end)
			Button(panel, "Earlier", 218, y, 74, function()
				Editor:Change(entry, { set = function() option.move(-1) end }, nil); Editor:Select(entry)
			end)
			Button(panel, "Later", 300, y, 74, function()
				Editor:Change(entry, { set = function() option.move(1) end }, nil); Editor:Select(entry)
			end)
			y = y - 34
		end
	end
	Text(panel, "Position: X / Y (screen center)", 20, y); y = y - 26
	panel.positionBoxes = {}
	for index = 1, 2 do
		local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
		box:SetSize(110, 24); box:SetPoint("TOPLEFT", 28 + (index - 1) * 140, y); box:SetAutoFocus(false)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		box:SetScript("OnEnterPressed", function(self)
			if not Editor:IsEditing(entry.id) or InCombatLockdown() then self:ClearFocus(); return end
			local x, z = Number(tonumber(panel.positionBoxes[1]:GetText())), Number(tonumber(panel.positionBoxes[2]:GetText()))
			if x and z and math.abs(x) <= 10000 and math.abs(z) <= 10000 then
				entry.setPosition(x, z); Editor.dirty = true; entry.restorePosition()
			end
			self:ClearFocus(); Editor:Select(entry)
		end)
		panel.positionBoxes[index] = box
	end
	y = y - 40
	Button(panel, "Reset position", 20, y, 130, function() entry.resetPosition(); Editor.dirty = true; Editor:Select(entry) end)
	y = y - 36
	panel.Apply = Button(panel, "Apply BetterUI", 20, y, 160, function() Editor:Save() end)
	panel.Discard = Button(panel, "Discard edits", 194, y, 160, function() Editor:Cancel() end)
	if entry.openAdvanced then
		y = y - 34
		panel.Advanced = Button(panel, "Apply & advanced options...", 20, y, 334, function() Editor:OpenAdvanced(entry) end)
	end
	Text(panel, "Closing Edit Mode discards unapplied BetterUI edits.", 20, y - 36):SetWidth(360)
	panel:SetSize(400, -y + 76); panel:Hide(); entry.panel = panel
	return panel
end
function Editor:Select(entry)
	if not self:IsEditing(entry.id) or self.advanced or self.nativeSelectionsHidden or InCombatLockdown() or not entry.selection then return end
	for _, other in pairs(self.entries) do
		if other.panel then other.panel:Hide() end
		if other.selection and other.participating then other.selection:ShowHighlighted(); PaintSelection(other.selection) end
	end
	self.selected = entry; entry.selection:ShowSelected(); PaintSelection(entry.selection)
	local panel = entry.panel or self:CreatePanel(entry)
	panel.Title:SetText(entry.label)
	for _, option in ipairs(entry.controls or {}) do
		if option.kind == "check" then option.widget:SetChecked(option.get() and true or false)
		elseif option.kind == "slider" then
			option.widget.refreshing = true; option.widget:SetValue(option.get()); option.widget.refreshing = nil
		elseif option.kind == "order" then option.widget:SetText(option.label .. ": " .. option.get()) end
	end
	local x, y = entry.frame:GetCenter(); local px, py = UIParent:GetCenter()
	if Number(x) and Number(y) and Number(px) and Number(py) then
		panel.positionBoxes[1]:SetText(string.format("%.1f", x - px)); panel.positionBoxes[2]:SetText(string.format("%.1f", y - py))
	end
	local height = Number(UIParent:GetHeight())
	panel:SetScale(height and math.min(1, math.max(.5, (height - 60) / panel:GetHeight())) or 1)
	if not panel.userPlaced then panel:ClearAllPoints(); panel:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
	panel:Show()
	panel:Raise()
	self:UpdateDirty()
end
function Editor:Selection(entry)
	if entry.selection then AnchorSelection(entry); self:UpdateSelectionInteraction(entry); return end
	-- UIParent sibling: never a descendant of a native aura-exported subtree.
	-- The native template has parentKey="Selection"; keep that assignment on
	-- our own host rather than writing a field onto Blizzard's UIParent.
	if not self.selectionRoot then
		self.selectionRoot = CreateFrame("Frame", nil, UIParent)
		self.selectionRoot:SetAllPoints(UIParent); self.selectionRoot:EnableMouse(false)
		self:UpdateSelectionVisibility()
	end
	local selection = CreateFrame("Frame", nil, self.selectionRoot, "EditModeSystemSelectionTemplate")
	entry.selection = selection; AnchorSelection(entry)
	selection:SetSystem({ GetSystemName = function() return entry.label end })
	selection:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then self:Select(entry) end end)
	selection:SetScript("OnDragStart", function()
		if not self:IsEditing(entry.id) or self.advanced or self.nativeSelectionsHidden or InCombatLockdown() then return end
		self:Select(entry); entry.dragging = true; entry.frame:StartMoving()
	end)
	selection:SetScript("OnDragStop", function()
		if not entry.dragging then return end
		entry.frame:StopMovingOrSizing(); entry.dragging = nil
		if self:IsEditing(entry.id) and not InCombatLockdown() then entry.savePosition(); self.dirty = true; self:Select(entry) end
	end)
	entry.selection = selection
	self:UpdateSelectionInteraction(entry)
end
function Editor:Prepare(entry)
	entry.participating = true; Snapshot(entry); entry.refresh()
	entry.frame = entry.getFrame()
	if entry.frame then self:Selection(entry); entry.selection:ShowHighlighted(); PaintSelection(entry.selection) end
end
local function NativeEditing()
	local manager = _G.EditModeManagerFrame
	if manager and manager.IsEditModeActive then
		local active = manager:IsEditModeActive()
		return not (issecretvalue and issecretvalue(active)) and active == true
	end
	return Editor.nativeActive == true
end
local function CombatMessage(message)
	if NS.Print then NS.Print(message) end
	if UIErrorsFrame then UIErrorsFrame:AddMessage(message, 1, .82, 0) end
end
function Editor:Enter()
	if InCombatLockdown() then
		if not self.combatWarning then CombatMessage("BetterUI layout editing is unavailable during combat.") end
		self.resumeAfterCombat = NativeEditing() or nil
		self.combatWarning = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return
	end
	if self.active then return end
	self:FinishRestore()
	local enabled = false
	for _, entry in pairs(self.entries) do if entry.enabled() then enabled = true; break end end
	if not enabled then return end
	self.active, self.dirty = true, false
	self:UpdateSelectionVisibility()
	driver:RegisterEvent("PLAYER_REGEN_DISABLED"); driver:RegisterEvent("PLAYER_LOGOUT")
	for _, entry in pairs(self.entries) do if entry.enabled() then self:Prepare(entry) end end
end
function Editor:Leave(reason)
	if not self.active then return end
	local combat = reason == "combat" or InCombatLockdown()
	if reason == "combat" then self.resumeAfterCombat = NativeEditing() or nil end
	if self.advanced then
		for _, entry in pairs(self.entries) do if entry.participating then Snapshot(entry) end end
		self.advanced, self.advancedEntry, self.dirty = nil, nil, false
	end
	if combat and reason ~= "logout" and not self.combatWarning then
		CombatMessage("BetterUI layout editing paused for combat. " .. (self.dirty and "Unapplied edits were discarded. " or "")
			.. "Controls return after combat if Edit Mode stays open.")
		self.combatWarning = true
	end
	self.active, self.selected = false, nil
	for window in pairs(advancedWindows) do advancedWindows[window] = nil end
	self:UpdateNativeSelectionAppearance()
	if self.selectionRoot then self.selectionRoot:Hide() end
	for _, entry in pairs(self.entries) do
		if entry.participating then
			if entry.dragging then entry.frame:StopMovingOrSizing(); entry.dragging = nil end
			if entry.selection then entry.selection:Hide() end
			if entry.panel then
				for _, box in ipairs(entry.panel.positionBoxes) do box:ClearFocus() end
				entry.panel:Hide()
			end
			RestoreSettings(entry)
			entry.participating, entry.restorePending, entry.saved = false, true, nil
			if entry.clearPreview then entry.clearPreview() end
		end
	end
	driver:UnregisterAllEvents()
	if combat then driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	else self:FinishRestore() end
end
function Editor:FinishRestore()
	if InCombatLockdown() then return end
	self:UpdateNativeSelectionAppearance()
	self.combatWarning = nil
	for _, entry in pairs(self.entries) do if entry.restorePending then
		entry.restorePending = nil; entry.refresh(); entry.restorePosition()
	end end
	driver:UnregisterAllEvents()
end
driver:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		if InCombatLockdown() then return end
		local resume = Editor.resumeAfterCombat
		Editor.resumeAfterCombat = nil
		Editor:FinishRestore()
		if resume and NativeEditing() then Editor:Enter() end
	elseif event == "PLAYER_REGEN_DISABLED" then Editor:Leave("combat")
	else Editor.resumeAfterCombat = nil; Editor:Leave("logout") end
end)
EventRegistry:RegisterCallback("EditMode.Enter", function() Editor.nativeActive = true; Editor.nativeSelectionsHidden = nil; Editor:Enter() end, Editor)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	Editor.nativeActive, Editor.resumeAfterCombat = false, nil
	Editor.nativeSelectionsHidden = nil
	Editor:Leave()
end, Editor)
EventRegistry:RegisterCallback("EditMode.SavedLayouts", function() Editor:Save() end, Editor)
EventRegistry:RegisterCallback("BetterUI.SettingsClosed", function() Editor:ResumeAdvanced() end, Editor)
local function ClearSelection()
	if not Editor.active then return end
	Editor.selected = nil
	for _, entry in pairs(Editor.entries) do
		if entry.panel then entry.panel:Hide() end
		if entry.selection and entry.participating then entry.selection:ShowHighlighted(); PaintSelection(entry.selection) end
	end
end
EventRegistry:RegisterCallback("EditModeExternal.hideDialog", ClearSelection, Editor)
local hookedManagers = setmetatable({}, { __mode = "k" })
EventRegistry:RegisterCallback("EditMode.Enter", function()
	-- Callback owners are unordered. Install observers even when this runs
	-- before the callback that activates our editor; hooks only observe native UI.
	local manager = _G.EditModeManagerFrame
	if manager and manager.SelectSystem and not hookedManagers[manager] then
		hookedManagers[manager] = true; hooksecurefunc(manager, "SelectSystem", ClearSelection)
		if manager.HideSystemSelections then
			hooksecurefunc(manager, "HideSystemSelections", function() Editor:NativeSelectionsChanged(true) end)
		end
		if manager.ShowSystemSelections then
			hooksecurefunc(manager, "ShowSystemSelections", function()
				Editor:NativeSelectionsChanged(false)
			end)
		end
		if manager.RegisterSystemFrame then
			hooksecurefunc(manager, "RegisterSystemFrame", function()
				if Editor.active and Editor.advanced then Editor:UpdateNativeSelectionAppearance() end
			end)
		end
	end
end, driver)
function Editor:RefreshEntries()
	if not self.active or InCombatLockdown() or self.syncing then return end
	self.syncing = true
	for _, entry in pairs(self.entries) do
		if entry.enabled() and not entry.participating then self:Prepare(entry)
		elseif entry.enabled() and entry.participating and entry.getFrame() ~= entry.frame then
			entry.frame = entry.getFrame()
			if entry.frame then self:Selection(entry); entry.selection:ShowHighlighted(); PaintSelection(entry.selection) end
		elseif not entry.enabled() and entry.participating then
			if self.advanced then Snapshot(entry) end
			RestoreSettings(entry)
			entry.participating, entry.saved = false, nil
			if entry.selection then entry.selection:Hide() end
			if entry.panel then entry.panel:Hide() end
			if self.selected == entry then self.selected = nil end
			entry.refresh(); entry.restorePosition()
		end
	end
	self.syncing = nil
	self:UpdateDirty()
end
if NS.OnSettingChanged then NS.OnSettingChanged(function() Editor:RefreshEntries() end) end
EventRegistry:RegisterCallback("BetterUI.BeforeSpecProfileChange", function()
	local scoped
	for _, entry in pairs(Editor.entries) do if entry.specScoped and entry.participating then scoped = true; break end end
	if Editor.active and scoped then
		local dirty = Editor.dirty
		Editor:Leave()
		if NS.Print then NS.Print("BetterUI editing closed before the specialization change. " .. (dirty and "Unapplied edits were discarded. " or "") .. "Reopen Edit Mode for the new spec.") end
	end
end, Editor)
