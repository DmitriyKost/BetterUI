local root = (arg[1] or '.') .. '/'
local objects, callbacks, combat, closed, opened, renderBuilds = {}, {}, false, 0, 0, 0
local function Object(parent)
	local o = { parent = parent, children = {}, shown = true, scripts = {}, alpha = 1 }
	objects[#objects + 1] = o; if parent then parent.children[#parent.children + 1] = o end
	local function Check() assert(not rawget(o, 'forbidden'), 'Touched exported aura subtree') end
	function o:SetScript(key, fn) Check(); self.scripts[key] = fn end
	function o:Show() Check(); local old = self.shown; self.shown = true; if not old and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function o:Hide() Check(); local old = self.shown; self.shown = false; if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(v) if v then self:Show() else self:Hide() end end
	function o:IsShown() Check(); return self.shown end
	function o:IsVisible() Check(); return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetSize(w, h) Check(); self.width, self.height = w, h end
	function o:SetWidth(w) Check(); self.width = w end
	function o:SetHeight(h) Check(); self.height = h end
	function o:SetScale(v) Check(); self.scale = v end
	function o:GetEffectiveScale() Check(); return 1 end
	function o:GetWidth() Check(); return rawget(self, 'width') or 1200 end
	function o:GetHeight() Check(); return rawget(self, 'height') or 900 end
	function o:SetPoint(...) Check(); self.point = { ... } end
	function o:GetCenter() Check(); return 500, 300 end
	function o:SetAlpha(v) Check(); self.alpha = v end
	function o:GetFrameLevel() Check(); return 1 end
	function o:GetFont() Check(); return 'font', 12, 'OUTLINE' end
	function o:CreateTexture() Check(); return Object(self) end
	o.CreateFontString, o.CreateMaskTexture = o.CreateTexture, o.CreateTexture
	function o:CreateAnimationGroup() Check(); return Object(self) end
	o.CreateAnimation = o.CreateAnimationGroup
	function o:SetStatusBarTexture() Check(); self.barTexture = Object(self) end
	function o:GetStatusBarTexture() Check(); return self.barTexture end
	function o:SetText(v) Check(); self.text = v end
	function o:GetText() Check(); return rawget(self, 'text') or '' end
	function o:SetPropagateKeyboardInput(v) Check(); assert(not combat); self.propagate = v end
	function o:SetUnit(v) Check(); assert(v == 'player', 'Invalid binding'); self.unit = v end
	function o:SetEnabled(v) Check(); self.enabled = v end
	function o:SetFlowLayoutMaximumLineSize(v) Check(); self.maximumLineSize = v end
	function o:SetChecked(v) Check(); self.checked = v end
	function o:GetChecked() Check(); return rawget(self, 'checked') end
	function o:SetValue(v) Check(); self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
	function o:HookScript(key, fn) Check(); local old = self.scripts[key]; self.scripts[key] = function(...) if old then old(...) end; fn(...) end end
	function o:SetScrollChild(child) Check(); self.scrollChild = child end
	function o:SetVerticalScroll(v) Check(); self.offset = v end
	function o:GetVerticalScroll() Check(); return rawget(self, 'offset') or 0 end
	function o:GetVerticalScrollRange() Check(); local child = rawget(self, 'scrollChild'); return math.max(0, (child and child:GetHeight() or 0) - self:GetHeight()) end
	function o:IsMouseOver() Check(); return rawget(self, 'mouseOver') == true end
	function o:SetMovable(v) Check(); self.movable = v end
	function o:StartMoving() Check(); assert(self.movable, 'Frame is not movable'); self.moving = true end
	function o:StopMovingOrSizing() Check(); self.moving = false end
	function o:RegisterEvent(event) Check(); self.events = rawget(self, 'events') or {}; self.events[event] = true end
	function o:UnregisterAllEvents() Check(); self.events = {} end
	local function Freeze(frame) frame.forbidden = true; for _, child in ipairs(frame.children) do Freeze(child) end end
	function o:AddAuraGroup(key, filter, options)
		Check(); assert(filter == 'HELPFUL' and options.maxFrameCount == 1)
		renderBuilds = renderBuilds + 1
		local button = Object(self); self.auraGroups = rawget(self, 'auraGroups') or {}; assert(not self.auraGroups[key], 'Duplicate native aura group key')
		self.auraGroups[key] = { options = options, button = button, enabled = true }
		function button:SetApplicationBar(_, opts) self.stackOptions = opts end
		function button:SetDurationBar(_, opts) self.durationOptions = opts end
		function button:SetDurationText(_, opts) self.textOptions = opts end
		function button:SetIcon(icon) self.iconRegion = icon end
		options.initializeFrame(button); Freeze(button)
	end
	-- No RemoveAuraGroup exists on CustomAuraContainer's public API.
	function o:SetAuraGroupEnabled(key, enabled) Check(); assert(self.auraGroups[key]); self.auraGroups[key].enabled = enabled end
	function o:SetAuraGroupLayout(key, layout) Check(); assert(self.auraGroups[key]); self.auraGroups[key].options.layout = layout end
	function o:AddAuraSlot(key, filter, options)
		Check(); assert(filter == 'HELPFUL'); renderBuilds = renderBuilds + 1
		self.auraSlots = rawget(self, 'auraSlots') or {}; assert(not self.auraSlots[key])
		local button = Object(self)
		function button:SetIcon(icon) self.iconRegion = icon end
		function button:SetApplicationBar(_, opts) self.stackOptions = opts end
		function button:SetDurationBar(_, opts) self.durationOptions = opts end
		function button:SetDurationText(_, opts) self.textOptions = opts end
		options.initializeFrame(button); Freeze(button)
		self.auraSlots[key] = { button = button, options = options, enabled = true }
		return button
	end
	function o:SetAuraSlotEnabled(key, enabled) Check(); assert(self.auraSlots[key]); self.auraSlots[key].enabled = enabled end
	return setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Enable') or key:match('^Register') or key:match('^Clear')
			or key:match('^Update') or key:match('^Add') or key == 'Raise' then return function() Check() end end
	end })
end
local ui = Object()
local ns = { Features = {}, DB = { enableTrackedBuffs = true }, ReminderStyle = { Header = function() end } }
local menuEntries = {}
local env = setmetatable({ UIParent = ui, UISpecialFrames = {}, BetterUIDB = {},
	InCombatLockdown = function() return combat end,
	C_AddOns = { IsAddOnLoaded = function() return true, true end },
	C_Spell = { GetSpellInfo = function(id) return { name = 'Buff ' .. id, iconID = id + 100 } end },
	Enum = { NumericRuleFormatRounding = { Up = 1 }, StatusBarTimerDirection = { RemainingTime = 1 }, CooldownViewerCategory = { TrackedBuff = 2, TrackedBar = 3, HiddenPassive = -2 } },
	C_StringUtil = { CreateNumericRuleFormatter = function()
		local f = { rules = {} }
		function f:AddBreakpoint(rule) self.rules[#self.rules + 1] = rule end
		function f:Format(value)
			local chosen; for _, rule in ipairs(self.rules) do if value >= rule.threshold then chosen = rule end end
			assert(chosen)
			if chosen.step then value = math.ceil(value / chosen.step) * chosen.step end
			if chosen.components then
				local c = chosen.components[1]; value = math.ceil(value / c.div / c.step) * c.step
			end
			return string.format(chosen.format, value)
		end
		return f
	end },
	C_CooldownViewer = { GetCooldownViewerCategorySet = function(category) assert(category == 2 or category == 3, 'Invalid native CDM category'); return { 5,6,7,8,9,10,11,12,13,14,15 } end,
		GetCooldownViewerCooldownInfo = function(id) return { spellID = id + 118, linkedSpellIDs = { id + 119 } } end },
	GetCursorPosition = function() return 500, 300 end,
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
	MenuUtil = { CreateContextMenu = function(_, build)
		menuEntries = {}; build(nil, { CreateRadio = function(_, text, selected, callback)
			menuEntries[#menuEntries + 1] = { text = text, selected = selected, callback = callback }
		end })
	end },
}, { __index = _G }); env._G = env
env.CreateFrame = function(_, name, parent, template)
	local o = Object(parent); if name then env[name] = o end
	if template == 'UICheckButtonTemplate' then o.Text = Object(o) end
	if template == 'OptionsSliderTemplate' then o.Text, o.Low, o.High = Object(o), Object(o), Object(o) end
	return o
end
local chunk = assert(loadfile(root .. 'Modules/Cooldowns/TrackedBuffs.lua')); setfenv(chunk, env); chunk('BetterUI', ns)
local feature = ns.Features.TrackedBuffs
combat = true; local before = #objects
assert(not feature:AddGroup()); feature:OpenManager(); assert(#objects == before)
combat = false
local key = feature:AddGroup(); assert(key == 'group1')
local group = feature:GetGroup(key); group.entries = { { spellID = 123, glow = 'stacks', stacks = 6, color = 2, pulse = true } }
feature:RefreshSettings()
local container
for _, o in ipairs(objects) do if rawget(o, 'auraGroups') and o.auraGroups.buff1 then container = o end end
assert(container.unit == 'player' and container.enabled)
assert(container.auraGroups.buff1.options.candidateFilters.includeSpellIDs[123])
assert(container.auraGroups.buff1.button.stackOptions.minApplications == 6)
assert(container.auraGroups.buff1.button.forbidden)
local formatter = container.auraGroups.buff1.button.textOptions.textFormatter
assert(formatter and formatter:Format(5) == '5.0' and formatter:Format(4.23) == '4.3'
	and formatter:Format(12) == '12' and formatter:Format(60) == '1m',
	'Native duration binding used generic units or omitted tenths below ten seconds')
local allocated = #objects
feature:Apply(); assert(#objects == allocated, 'Stable refresh rebuilt native frames')
group.x, group.y = 30, -40; feature:Apply(); assert(#objects == allocated, 'Position change rebuilt native frames')
group.columns = 5; feature:Apply(); assert(#objects == allocated and container.auraGroups.buff1.enabled,
	'Columns-only change attempted unsupported removal or rebuilt immutable artwork')
group.spacing = 8; feature:Apply(); assert(#objects == allocated and container.auraGroups.buff1.options.layout.elementSpacing == 0
	and container.auraGroups.buff1.options.layout.groupSpacing == 8)
group.format = 'bars'; feature:Apply()
local function ActiveGroup()
	local active
	for _, g in pairs(container.auraGroups) do if g.enabled then assert(not active, 'Old renderer remained enabled'); active = g end end
	return assert(active)
end
assert(ActiveGroup().button.durationOptions.direction == 1)
assert(ActiveGroup().options.layout.forceNewLine and ActiveGroup().button.textOptions.textFormatter == formatter)
allocated = #objects
group.format = 'icons'; feature:Apply(); assert(#objects == allocated and container.auraGroups.buff1.enabled, 'Returning to icon format did not reuse native provider')
group.format = 'bars'; feature:Apply(); assert(#objects == allocated and ActiveGroup().button.durationOptions, 'Returning to bar format allocated another provider')
local editing = true
ns.AddonEditMode = { entries = {}, IsEditing = function() return editing end,
	Register = function(self, entry) self.entries[entry.id] = entry end, RefreshEntries = function() end,
	AdvancedWindowShown = function() opened = opened + 1 end, AdvancedWindowHidden = function() closed = closed + 1 end }
feature:Apply(); assert(not container.enabled, 'Edit Mode evaluated gameplay aura state')
local entry = ns.AddonEditMode.entries['trackedBuffs:' .. key]
assert(entry and entry.enabled())
local host = entry.getFrame()
host:StartMoving(); assert(host.moving, 'Tracked-buff Edit Mode host cannot be dragged')
host:StopMovingOrSizing(); entry.savePosition()
assert(not host.moving and group.x == 0 and group.y == 0, 'Tracked-buff drag did not stop/save its position')
local appearance = entry.capture(); group.entries[1].glow = 'active'; group.size = 50; entry.restore(appearance)
assert(group.size == nil and group.entries[1].glow == 'active', 'Appearance restore rolled back glow rules')
editing = false; feature:Apply(); assert(container.enabled)
feature:OpenManager(key); local manager = env.BetterUITrackedBuffsManager
assert(manager.shown and opened == 1)
assert(manager.width == 960 and manager.height == 720 and manager.viewport.scrollChild.width == 564
	and manager.inspectorContent.width == 314, 'Manager geometry diverged from Custom Utility boards/inspector')
local board, controls = manager.boards[key], manager.controls
assert(#board.buttons == 17 and board.buttons[1].icon and board.buttons[1].number and board.buttons[2].add.shown)
assert(not controls.glow.enabled and not controls.stacks.enabled and not controls.remove.enabled,
	'Entry controls were enabled without a selected icon')
board.buttons[1].scripts.OnClick(board.buttons[1])
assert(manager.index == 1 and board.buttons[1].selection.shown and controls.glow.enabled)
controls.glow.scripts.OnClick(controls.glow)
assert(#menuEntries == 3 and menuEntries[2].text == 'While buff is active', 'Glow control is not a named native radio menu')
menuEntries[3].callback(); assert(group.entries[1].glow == 'stacks' and controls.stacks.enabled)
controls.stacks:SetValue(8); controls.stacks.scripts.OnMouseUp(controls.stacks); assert(group.entries[1].stacks == 8)
controls.color.scripts.OnClick(controls.color); menuEntries[3].callback(); assert(group.entries[1].color == 3)
controls.pulse:SetChecked(true); controls.pulse.scripts.OnClick(controls.pulse); assert(group.entries[1].pulse)
local buildsBefore = renderBuilds
for value = 36, 45 do controls.sliders.size:SetValue(value) end
assert(renderBuilds == buildsBefore, 'Dragging a slider rebuilt native aura providers synchronously')
for _, job in ipairs(callbacks) do job() end; callbacks = {}
assert(group.size == 45 and renderBuilds == buildsBefore + 1, 'Slider burst did not coalesce to its final appearance')
board.header.scripts.OnClick(); assert(manager.index == nil and not board.buttons[1].selection.shown and not controls.glow.enabled)
manager.inspectorScroll.height = 300
board.buttons[2].scripts.OnClick(board.buttons[2]); assert(manager.inspectorScroll.offset == 644, 'Plus slot did not browse to the picker')
local results = manager.choiceRows[1].parent.parent
local beforeScroll = #objects
results:SetVerticalScroll(196); results.scripts.OnVerticalScroll(results, 196)
assert(manager.choiceRows[1].choice.spellID == 130 and #manager.choiceRows == 7 and #objects == beforeScroll,
	'Buff catalogue cannot scroll beyond seven results or recreates rows')
manager.choiceRows[1].scripts.OnClick(manager.choiceRows[1])
assert(#group.entries == 2 and group.entries[2].spellID == 130 and group.entries[2].auraIDs[1] == 131
	and manager.index == 2 and manager.inspectorScroll.offset == 0, 'Picker add lost linked metadata/selection')
local secondKey = feature:AddGroup(); feature:OpenManager(secondKey)
group = feature:GetGroup(key)
local second = feature:GetGroup(secondKey); local destination = manager.boards[secondKey].buttons[1]
manager.viewport.mouseOver = true
board.buttons[2].scripts.OnDragStart(); assert(manager.ghost.shown and manager.ghost.moving)
destination.mouseOver = true; board.buttons[2].scripts.OnDragStop(); destination.mouseOver = false
assert(#group.entries == 1 and #second.entries == 1 and second.entries[1].spellID == 130
	and manager.selected == secondKey and manager.index == 1 and not manager.ghost.shown,
	'Cross-group drag did not preserve the buff or follow selection')
for _, job in ipairs(callbacks) do job() end; callbacks = {}
destination.scripts.OnDragStart(); manager.viewport.mouseOver = false; board.buttons[2].mouseOver = true
destination.scripts.OnDragStop(); board.buttons[2].mouseOver = false
assert(#second.entries == 1 and #group.entries == 1, 'Drop outside clipped board viewport changed entries')
for _, job in ipairs(callbacks) do job() end; callbacks = {}
manager.viewport.mouseOver = true; destination.scripts.OnDragStart()
manager.scripts.OnKeyDown(manager, 'A'); assert(manager.propagate)
manager.scripts.OnKeyDown(manager, 'ESCAPE'); assert(not manager.shown and not manager.propagate and closed == 1)
assert(not manager.ghost.shown and not manager.ghost.moving and not next(manager.release.events), 'Closing manager retained drag/listener')
feature:OpenManager(key); assert(manager.shown and opened == 2 and manager.selected == key and manager.index == nil)
assert(manager.boards[key] == board, 'Cached manager rebuilt group boards')
local cachedObjects = #objects
ui.width, ui.height = 800, 600; feature:OpenManager(key)
assert(manager.width * manager.scale <= 760.001 and manager.height * manager.scale <= 560.001
	and manager.inspectorContent.height == 944 and #objects == cachedObjects,
	'Cached manager does not fit smaller screens or recreates controls')
ui.width, ui.height = 1200, 900; feature:OpenManager(key)
assert(manager.width == 960 and manager.height == 720 and manager.scale == 1)
controls.sliders.size:SetValue(46)
combat = true; manager.scripts.OnEvent(manager, 'PLAYER_REGEN_DISABLED'); assert(not manager.shown and closed == 2)
for _, job in ipairs(callbacks) do job() end; callbacks = {}
assert(feature:GetGroup(key).size == 45, 'Queued slider work mutated a closed/combat view')
feature:Disable(); assert(container.parent.alpha == 0)
combat = false; feature:Apply(); assert(not container.enabled and not manager.shown)
feature:RemoveGroup(key); assert(not entry.enabled())
local nextKey = feature:AddGroup(); assert(nextKey ~= key, 'Reused removed stable group identity')
-- Native flow layout carries trailing element spacing across group boundaries.
-- Model that boundary (not just the configured column formula), using the actual
-- group registrations/layout delegates produced by this module.
local layoutGroup = feature:GetGroup(nextKey); layoutGroup.entries = {}; layoutGroup.columns = 16
for id = 1, 16 do layoutGroup.entries[id] = { spellID = 1000 + id } end
ns.DB.enableTrackedBuffs = true; feature:RefreshSettings()
local layoutHost = ns.AddonEditMode.entries['trackedBuffs:' .. nextKey].getFrame()
local layoutContainer
for _, o in ipairs(objects) do
	if rawget(o, 'auraGroups') and o.parent.parent == layoutHost then layoutContainer = o end
end
local function Positions(absent)
	local groups = {}
	for _, g in pairs(layoutContainer.auraGroups) do
		if g.enabled then
			local id = next(g.options.candidateFilters.includeSpellIDs)
			if not absent or not absent[id] then groups[#groups + 1] = { id = id, g = g } end
		end
	end
	table.sort(groups, function(a, b) return a.g.options.layout.layoutIndex < b.g.options.layout.layoutIndex end)
	local x, y, primary, cross, positions = 0, 0, 0, 0, {}
	for _, data in ipairs(groups) do
		local l = data.g.options.layout
		local function Wrap() x, y, primary, cross = 0, y - cross - l.lineSpacing, 0, 0 end
		if primary > 0 then
			if l.forceNewLine or primary + l.groupSpacing > layoutContainer.maximumLineSize then Wrap()
			else x, primary = x + l.groupSpacing, primary + l.groupSpacing end
		end
		if primary > 0 and primary + l.elementWidth > layoutContainer.maximumLineSize then Wrap() end
		positions[#positions + 1] = { id = data.id, x = x, y = y }
		x = x + l.elementWidth + l.elementSpacing; primary = primary + l.elementWidth + l.elementSpacing
		cross = math.max(cross, l.elementHeight)
	end
	return positions
end
local pos = Positions()
assert(#pos == 16 and pos[16].y == 0 and pos[16].x == 600,
	'16 columns wrapped early or accumulated doubled inter-group spacing')
local configured = layoutGroup.entries
layoutGroup.entries = { configured[1], configured[2], configured[3] }; feature:Apply()
pos = Positions()
assert(#pos == 3 and pos[3].x == 80 and pos[3].y == 0,
	'Three configured buffs at 16 columns still behave like a two-column group')
layoutGroup.entries = configured; feature:Apply()
local built = renderBuilds
layoutGroup.columns = 2; feature:Apply(); pos = Positions()
assert(pos[2].x == 40 and pos[2].y == 0 and pos[3].x == 0 and pos[3].y == -40)
layoutGroup.columns = 16
layoutGroup.entries[1], layoutGroup.entries[16] = layoutGroup.entries[16], layoutGroup.entries[1]
feature:Apply(); pos = Positions()
assert(renderBuilds == built and pos[1].id == 1016 and pos[16].id == 1001 and pos[16].y == 0,
	'Reordering reused renderer variants kept registration order instead of saved display order')
local compact = Positions({ [1002] = true, [1003] = true })
assert(#compact == 14 and compact[2].id == 1004 and compact[2].x == 40 and compact[14].y == 0,
	'Absent buffs left gaps or changed the remaining saved order')
editing = true; feature:Apply()
local preview = layoutHost.children[2]
assert(#preview.children == 16 and preview.children[16].point[4] == 600 and preview.children[16].point[5] == 0,
	'Preview did not match the native single-row 16-column layout')
local liveIcon
for _, g in pairs(layoutContainer.auraGroups) do if g.enabled then liveIcon = g.button.iconRegion; break end end
local previewIcon = preview.children[1].icon
assert(liveIcon.point[4] == -3 and liveIcon.point[5] == 3 and previewIcon.point[4] == -3 and previewIcon.point[5] == 3,
	'Live and preview artwork do not use the same three-physical-pixel inset')
local layoutEntry = ns.AddonEditMode.entries['trackedBuffs:' .. nextKey]
local opacity
for _, control in ipairs(layoutEntry.controls) do if control.label == 'Group opacity (%)' then opacity = control end end
assert(opacity and opacity.get() == 100 and layoutHost.alpha == 1, 'Group opacity lacks a full-opacity default/Edit Mode control')
local snapshot, beforeOpacity = layoutEntry.capture(), renderBuilds
opacity.set(40); feature:Apply()
assert(layoutHost.alpha == .4 and renderBuilds == beforeOpacity, 'Opacity did not fade the entire group or rebuilt exported renderers')
opacity.set(0); feature:Apply(); assert(layoutHost.alpha == 0, 'Explicit zero opacity was overwritten')
layoutEntry.restore(snapshot); feature:Apply(); assert(opacity.get() == 100 and layoutHost.alpha == 1, 'Appearance discard did not restore group opacity')
editing = false; feature:Apply()
feature:OpenManager(nextKey)
controls.sliders.opacity:SetValue(65); controls.sliders.opacity.scripts.OnMouseUp(controls.sliders.opacity)
assert(feature:GetGroup(nextKey).opacity == 65 and layoutHost.alpha == .65 and renderBuilds == beforeOpacity,
	'Manager opacity slider failed to fade the live group without rebuilding native artwork')
manager.scripts.OnKeyDown(manager, 'ESCAPE')
local function AnchoredPositions(absent)
	local positions, liveWidth = Positions(absent), 0
	for _, p in ipairs(positions) do liveWidth = math.max(liveWidth, p.x + 36) end
	local anchor = layoutContainer.point[1]
	local offset = anchor == 'TOPRIGHT' and layoutHost.width - liveWidth or anchor == 'TOP' and (layoutHost.width - liveWidth) / 2 or 0
	for _, p in ipairs(positions) do p.x = p.x + offset end
	return positions
end
local absent = {}; for id = 1003, 1016 do absent[id] = true end
beforeOpacity = renderBuilds
feature:OpenManager(nextKey)
controls.alignment.scripts.OnClick(controls.alignment)
assert(#menuEntries == 3 and menuEntries[1].text == 'Left' and menuEntries[2].text == 'Center' and menuEntries[3].text == 'Right')
menuEntries[2].callback()
assert(layoutGroup.alignment == 'center' and layoutContainer.point[1] == 'TOP' and renderBuilds == beforeOpacity,
	'Center alignment does not anchor native live bounds without rebuilding/reading aura widgets')
pos = AnchoredPositions(absent)
assert(#pos == 2 and pos[1].x == 280 and pos[2].x == 320, 'Centered two-buff row did not grow symmetrically inside the group anchor')
controls.alignment.scripts.OnClick(controls.alignment); menuEntries[3].callback()
pos = AnchoredPositions(absent)
assert(layoutContainer.point[1] == 'TOPRIGHT' and pos[1].x == 560 and pos[2].x == 600,
	'Right alignment failed to keep the row right edge pinned as buffs appear')
controls.alignment.scripts.OnClick(controls.alignment); menuEntries[1].callback()
pos = AnchoredPositions(absent); assert(layoutContainer.point[1] == 'TOPLEFT' and pos[1].x == 0 and pos[2].x == 40)
local alignmentSnapshot = layoutEntry.capture()
controls.fixed:SetChecked(true); controls.fixed.scripts.OnClick(controls.fixed)
assert(layoutGroup.fixed and next(layoutContainer.auraSlots), 'Fixed-position mode did not create native slots')
for _, g in pairs(layoutContainer.auraGroups) do assert(not g.enabled, 'Compact renderer remained active in fixed mode') end
local slotPositions = {}
for _, slot in pairs(layoutContainer.auraSlots) do if slot.enabled then
	local id = next(slot.options.candidateFilters.includeSpellIDs)
	slotPositions[id] = slot.button.point[4]
	assert(slot.button.forbidden and slot.button.point[2] == layoutContainer.parent,
		'Fixed aura slot was not anchored before export to stable addon-owned geometry')
end end
assert(slotPositions[1016] == 0 and slotPositions[1001] == 600 and slotPositions[1004] == 120,
	'Fixed positions followed buff presence rather than the saved group order')
local fixedBuilds = renderBuilds
controls.fixed:SetChecked(false); controls.fixed.scripts.OnClick(controls.fixed)
for _, slot in pairs(layoutContainer.auraSlots) do assert(not slot.enabled, 'Fixed slot remained active after compact-mode return') end
assert(renderBuilds == fixedBuilds and #Positions() == 16, 'Compact return failed to reuse original flow renderers')
controls.fixed:SetChecked(true); controls.fixed.scripts.OnClick(controls.fixed)
assert(renderBuilds == fixedBuilds, 'Fixed-mode round trip recreated exported slots')
layoutGroup.columns = 6; layoutGroup.alignment = 'right'; editing = true; feature:Apply()
local lastPreview = preview.children[16]
local liveLast
for _, slot in pairs(layoutContainer.auraSlots) do if slot.enabled and slot.options.candidateFilters.includeSpellIDs[1001] then liveLast = slot.button end end
assert(lastPreview.point[4] == 200 and lastPreview.point[5] == -80
	and liveLast.point[4] == lastPreview.point[4] and liveLast.point[5] == lastPreview.point[5],
	'Right-aligned partial fixed row disagrees with its preview')
layoutEntry.restore(alignmentSnapshot); feature:Apply()
assert(layoutGroup.fixed == nil and layoutGroup.alignment == 'left' and layoutGroup.columns == 16,
	'Appearance undo did not restore alignment/fixed-position settings')
manager.scripts.OnKeyDown(manager, 'ESCAPE')
print('PASS tracked buffs: native rendering/stack gate, forbidden ownership, valid CDM categories, CU-style boards/inspector, menus, virtual picker, drag transfer/cancel, cached fit and Escape/combat')
