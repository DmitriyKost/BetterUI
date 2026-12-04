local _, NS = ...
local Feature = {}; NS.Features.TrackedBuffs = Feature
local driver = CreateFrame("Frame")
local hosts, window, refreshWindow = {}, nil, nil
local durationFormatter
local colors = { { "Gold", 1, .82, .2 }, { "Red", 1, .2, .15 }, { "Green", .2, 1, .35 },
	{ "Blue", .25, .6, 1 }, { "Purple", .8, .35, 1 }, { "White", 1, 1, 1 } }
local function DB() return NS.DB or BetterUIDB or {} end
local function Public(v) return not (issecretvalue and issecretvalue(v)) end
local function Integer(v, low, high, fallback)
	if not Public(v) or type(v) ~= "number" or v ~= v then return fallback end
	return math.max(low, math.min(high, math.floor(v)))
end
local function Copy(v)
	if type(v) ~= "table" then return v end
	local t = {}; for k, value in pairs(v) do t[k] = Copy(value) end; return t
end
local function Groups() return DB().trackedBuffsGroups or {} end
function Feature:GetGroup(key)
	for _, group in ipairs(Groups()) do if group.key == key then return group end end
end
local function Editing(key) return NS.AddonEditMode and NS.AddonEditMode:IsEditing("trackedBuffs:" .. key) end
local function Name(id)
	local info = C_Spell.GetSpellInfo(id)
	if Public(info) and info and Public(info.name) then return info.name, info.iconID end
	return tostring(id), 134400
end
local function Options(group)
	return { format = group.format == "bars" and "bars" or "icons", size = Integer(group.size, 20, 64, 36),
		width = Integer(group.width, 100, 500, 220), columns = Integer(group.columns, 1, 16, 6),
		spacing = Integer(group.spacing, 0, 20, 4), opacity = Integer(group.opacity, 0, 100, 100),
		alignment = (group.alignment == "center" or group.alignment == "right") and group.alignment or "left",
		fixed = group.fixed == true }
end
local function SlotPosition(n, total, columns, options, width)
	local row, column = math.floor((n - 1) / columns), (n - 1) % columns
	local count = math.min(columns, total - row * columns)
	local rowWidth = options.format == "bars" and options.width or count * (options.size + options.spacing) - options.spacing
	local offset = options.fixed and (options.alignment == "right" and width - rowWidth or options.alignment == "center" and (width - rowWidth) / 2 or 0) or 0
	return offset + column * (options.size + options.spacing), -row * (options.size + options.spacing)
end
local function Ready()
	if InCombatLockdown() then return false end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	if not loaded then C_AddOns.LoadAddOn("Blizzard_AuraContainer"); _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") end
	return Public(loaded) and loaded == true
end
local function Font(parent, point, size)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
	local face, _, flags = text:GetFont(); text:SetFont(face, size, flags)
	text:SetPoint(point, parent, point, point == "BOTTOMRIGHT" and -2 or 0, 0)
	return text
end
local function DurationFormatter()
	if durationFormatter then return durationFormatter end
	durationFormatter = C_StringUtil.CreateNumericRuleFormatter()
	durationFormatter:AddBreakpoint({ threshold = 0, step = .1, rounding = Enum.NumericRuleFormatRounding.Up, format = "%.1f" })
	durationFormatter:AddBreakpoint({ threshold = 10, step = 1, rounding = Enum.NumericRuleFormatRounding.Up, format = "%d" })
	for _, rule in ipairs({ { 60, "m" }, { 3600, "h" }, { 86400, "d" } }) do
		durationFormatter:AddBreakpoint({ threshold = rule[1], format = "%d" .. rule[2],
			components = { { div = rule[1], step = 1, rounding = Enum.NumericRuleFormatRounding.Up } } })
	end
	return durationFormatter
end
local function LayoutIcon(host, icon, size)
	host:SetSize(size, size)
	local scale = host:GetEffectiveScale()
	local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
	local inset = 3 * pixel / scale
	icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", host, "TOPLEFT", inset, -inset)
	icon:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -inset, inset)
	local crop = NS.BarAppearance and NS.BarAppearance:IconCrop() or .08
	icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
end
local function CreateIcon(parent, size)
	local host = CreateFrame("Frame", nil, parent); host:SetPoint("TOPLEFT"); host:EnableMouse(false)
	local background = host:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(); background:SetColorTexture(0, 0, 0, 1)
	local icon = host:CreateTexture(nil, "ARTWORK")
	LayoutIcon(host, icon, size)
	return host, icon
end
local function Initialize(button, options, entry)
	-- Everything below is configured BEFORE native export. Do not retain or
	-- inspect the button or any descendants after initializeFrame returns.
	local bars = options.format == "bars"
	button:SetSize(bars and options.width or options.size, options.size); button:EnableMouse(false)
	local iconHost, icon = CreateIcon(button, options.size)
	local bar, name, gate, animation, stacks
	if bars then
		bar = CreateFrame("StatusBar", nil, button)
		bar:SetPoint("TOPLEFT", button, "TOPLEFT", options.size + 2, 0); bar:SetPoint("BOTTOMRIGHT")
		bar:SetStatusBarTexture("Interface\\AddOns\\BetterUI\\Smooth")
		bar:SetStatusBarColor(.42, .42, .42, 1)
		local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(.08, .08, .08, 1)
		name = Font(bar, "LEFT", 12); name:SetPoint("LEFT", 5, 0); name:SetPoint("RIGHT", -42, 0); name:SetJustifyH("LEFT")
	end
	local textHost = CreateFrame("Frame", nil, button); textHost:SetAllPoints(button); textHost:SetFrameLevel(button:GetFrameLevel() + 10)
	local timer = Font(textHost, bars and "RIGHT" or "CENTER", 12)
	if bars then timer:SetPoint("RIGHT", -4, 0) end
	local count = Font(iconHost, "BOTTOMRIGHT", 12)
	local glowMode = entry.glow or "off"
	if glowMode ~= "off" then
		gate = CreateFrame("StatusBar", nil, iconHost); gate:SetAllPoints(iconHost)
		gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8"); gate:GetStatusBarTexture():SetAlpha(0)
		local glow = gate:CreateTexture(nil, "OVERLAY")
		glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow"); glow:SetBlendMode("ADD")
		glow:SetPoint("TOPLEFT", iconHost, "TOPLEFT", -7, 7); glow:SetPoint("BOTTOMRIGHT", iconHost, "BOTTOMRIGHT", 7, -7)
		local color = colors[Integer(entry.color, 1, #colors, 1)]; glow:SetVertexColor(color[2], color[3], color[4])
		if entry.pulse then
			animation = glow:CreateAnimationGroup(); animation:SetLooping("REPEAT")
			for index, alpha in ipairs({ { .35, 1 }, { 1, .35 } }) do
				local a = animation:CreateAnimation("Alpha"); a:SetFromAlpha(alpha[1]); a:SetToAlpha(alpha[2]); a:SetDuration(.65); a:SetOrder(index)
			end
		end
		if glowMode == "stacks" then
			stacks = Integer(entry.stacks, 1, 999, 6)
		end
	end
	local cd
	if not bar then
		cd = CreateFrame("Cooldown", nil, iconHost); cd:SetAllPoints(icon)
		cd:SetHideCountdownNumbers(true); cd:SetDrawEdge(false); cd:SetDrawBling(false)
	end
	-- No region construction or cosmetic changes after this ownership transfer.
	button:SetIcon(icon); button:SetApplicationCount(count); button:SetDurationText(timer, { textFormatter = DurationFormatter() })
	if name then button:SetSpellName(name) end
	if animation then button:AddAuraShownAnimation(animation) end
	if stacks then button:SetApplicationBar(gate, { minApplications = stacks, maxApplications = stacks + 1 }) end
	if bar then button:SetDurationBar(bar, { direction = Enum.StatusBarTimerDirection.RemainingTime }) end
	if cd then button:SetDurationCooldown(cd) end
end
local function Signature(group, options)
	local result = { options.format, options.size, options.width, options.columns, options.spacing, options.alignment or "left", tostring(options.fixed == true) }
	for _, entry in ipairs(group.entries or {}) do
		result[#result + 1] = table.concat({ entry.spellID, entry.glow or "off", entry.stacks or 6, entry.color or 1, tostring(entry.pulse == true) }, ":")
		for _, id in ipairs(entry.auraIDs or {}) do result[#result + 1] = id end
	end
	return table.concat(result, "|")
end
function Feature:AddGroup()
	if InCombatLockdown() or #Groups() >= 8 then return end
	local saved = Copy(Groups()); local serial = Integer(DB().trackedBuffsSerial, 0, 1000000, 0) + 1
	local key = "group" .. serial
	saved[#saved + 1] = { key = key, name = "Tracked Buffs " .. serial, enabled = true, entries = {} }
	DB().trackedBuffsSerial, DB().trackedBuffsGroups = serial, saved
	self:RefreshSettings(); return key
end
function Feature:RemoveGroup(key)
	if InCombatLockdown() then return end
	local saved = Copy(Groups()); for index, group in ipairs(saved) do if group.key == key then table.remove(saved, index); break end end
	DB().trackedBuffsGroups = saved; self:RefreshSettings()
end
function Feature:Change(key, field, value)
	if InCombatLockdown() then return end
	local group = self:GetGroup(key); if not group then return end
	group[field] = Copy(value); self:RefreshSettings()
end
function Feature:Apply()
	if InCombatLockdown() then self.pending = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	self.pending = nil
	local alive = {}
	for index, group in ipairs(Groups()) do
		alive[group.key] = true
		local state = hosts[group.key]
		if self._enabled and group.enabled ~= false and Ready() then
			if not state then
				local host = CreateFrame("Frame", nil, UIParent); host:EnableMouse(false); host:SetMovable(true)
				local root = CreateFrame("Frame", nil, host); root:SetAllPoints(host); root:EnableMouse(false)
				local container = CreateFrame("AuraContainer", nil, root, "CustomAuraContainerTemplate")
				container:SetPoint("TOPLEFT"); container:SetUnit("player"); container:SetEnabled(false)
				state = { host = host, root = root, container = container, preview = CreateFrame("Frame", nil, host),
					previews = {}, active = {}, renderers = {}, slotRenderers = {}, activeSlots = {}, serial = 0 }
				state.preview:SetAllPoints(host); hosts[group.key] = state
			end
			local options = Options(group); local bars = options.format == "bars"
			local total = math.max(1, math.min(16, #(group.entries or {})))
			local columns = bars and 1 or math.min(options.columns, total)
			local w = bars and options.width or columns * (options.size + options.spacing) - options.spacing
			local h = math.ceil(total / columns) * (options.size + options.spacing) - options.spacing
			state.host:SetSize(w, h); state.host:SetAlpha(options.opacity / 100); state.host:ClearAllPoints()
			state.host:SetPoint("CENTER", UIParent, "CENTER", group.x or (index - 1) * 70, group.y or -180)
			local signature = Signature(group, options)
			if state.signature ~= signature then
				state.container:SetEnabled(false)
				for _, key in ipairs(state.active) do state.container:SetAuraGroupEnabled(key, false) end
				for _, key in ipairs(state.activeSlots) do state.container:SetAuraSlotEnabled(key, false) end
				local active, activeSlots = {}, {}; state.container:SetSize(w, h)
				-- Native flow owns its secret live bounds. Relative anchoring centers
				-- or right-aligns those bounds without reading aura visibility/size.
				local anchor = options.alignment == "right" and "TOPRIGHT" or options.alignment == "center" and "TOP" or "TOPLEFT"
				state.container:ClearAllPoints(); state.container:SetPoint(anchor, state.root, anchor)
				state.container:SetFlowLayoutMaximumLineSize(w)
				for n, entry in ipairs(group.entries or {}) do if n <= 16 then
					local entry = Copy(entry); local ids = { [entry.spellID] = true }
					for _, id in ipairs(entry.auraIDs or {}) do ids[id] = true end
					local layout = { layoutIndex = n, forceNewLine = bars, elementWidth = bars and options.width or options.size,
						elementHeight = options.size, elementSpacing = 0, groupSpacing = options.spacing,
						lineSpacing = options.spacing, groupLineSpacing = options.spacing }
					-- Each group supplies ONE buff. Flow layout carries trailing
					-- elementSpacing into the next group, so adding groupSpacing too
					-- doubles the gap and wraps before the configured column limit.
					-- Layout is mutable through native delegates; exported artwork is
					-- not. Cache immutable renderer variants and enable only this setup.
					-- The public container has no group-removal method.
					local renderKey = Signature({ entries = { entry } }, { format = options.format,
						size = options.size, width = options.width, columns = 0, spacing = 0 })
					if options.fixed then
						local x, y = SlotPosition(n, total, columns, options, w)
						local slotKey = renderKey .. "@" .. x .. ":" .. y
						local key = state.slotRenderers[slotKey]
						if not key then
							state.serial = state.serial + 1; key = "slot" .. state.serial
							-- Slots are outside flow layout; anchor before export and
							-- never retain/read the returned forbidden aura frame.
							state.container:AddAuraSlot(key, "HELPFUL", { candidateFilters = { includeSpellIDs = ids },
								initializeFrame = function(button)
									button:SetPoint("TOPLEFT", state.root, "TOPLEFT", x, y); Initialize(button, options, entry)
								end })
							state.slotRenderers[slotKey] = key
						end
						state.container:SetAuraSlotEnabled(key, true); activeSlots[#activeSlots + 1] = key
					else
						local key = state.renderers[renderKey]
						if not key then
							state.serial = state.serial + 1; key = "buff" .. state.serial
							state.container:AddAuraGroup(key, "HELPFUL", { maxFrameCount = 1,
								candidateFilters = { includeSpellIDs = ids }, layout = layout,
								initializeFrame = function(button) Initialize(button, options, entry) end })
							state.renderers[renderKey] = key
						else state.container:SetAuraGroupLayout(key, layout) end
						state.container:SetAuraGroupEnabled(key, true); active[#active + 1] = key
					end
				end end
				state.active, state.activeSlots, state.signature = active, activeSlots, signature
			end
			local editing = Editing(group.key)
			state.root:SetAlpha(editing and 0 or 1); state.preview:SetShown(editing and true or false)
			if editing then
				for n = 1, total do
					local p = state.previews[n]
					if not p then
						p = CreateFrame("Frame", nil, state.preview); p:EnableMouse(false)
						p.iconHost, p.icon = CreateIcon(p, options.size)
						p.background = p:CreateTexture(nil, "BACKGROUND"); p.background:SetAllPoints(); p.background:SetColorTexture(.3, .3, .3, 1)
						p.name = Font(p, "LEFT", 12); p.name:SetJustifyH("LEFT"); state.previews[n] = p
					end
					local entry = (group.entries or {})[n]; local name, icon = Name(entry and entry.spellID or 0)
					local x, y = SlotPosition(n, total, columns, options, w)
					p:ClearAllPoints(); p:SetPoint("TOPLEFT", state.preview, "TOPLEFT", x, y)
					p:SetSize(bars and options.width or options.size, options.size)
					LayoutIcon(p.iconHost, p.icon, options.size); p.icon:SetTexture(icon)
					p.name:ClearAllPoints(); p.name:SetPoint("LEFT", options.size + 6, 0); p.name:SetPoint("RIGHT", -4, 0)
					p.name:SetText(entry and name or "Tracked Buffs preview"); p.name:SetShown(bars); p.background:SetShown(bars); p:Show()
				end
				for n = total + 1, #state.previews do state.previews[n]:Hide() end
			end
			state.container:SetEnabled(not editing); state.host:Show()
		elseif state then state.container:SetEnabled(false); state.host:Hide() end
	end
	for key, state in pairs(hosts) do if not alive[key] then state.container:SetEnabled(false); state.host:Hide() end end
	if self.SyncEditMode then self:SyncEditMode() end
end
function Feature:Enable() self._enabled = true; self:Apply() end
function Feature:Disable()
	self._enabled = false
	for _, state in pairs(hosts) do state.root:SetAlpha(0); state.preview:Hide() end
	self:Apply()
end
function Feature:RefreshSettings()
	self._enabled = DB().enableTrackedBuffs == true; self:Apply()
	if window and window:IsShown() and refreshWindow then refreshWindow() end
end
driver:SetScript("OnEvent", function() if not InCombatLockdown() then driver:UnregisterEvent("PLAYER_REGEN_ENABLED"); Feature:Apply() end end)

function Feature:SyncEditMode()
	local editor = NS.AddonEditMode; if not editor then return end
	for _, group in ipairs(Groups()) do
		local key = group.key; local id = "trackedBuffs:" .. key
		if not editor.entries[id] then
			local controls = {}
			for _, spec in ipairs({ { "size", "Icon/bar height", 20, 64 }, { "width", "Bar width", 100, 500 }, { "columns", "Icon columns", 1, 16 }, { "spacing", "Spacing", 0, 20 }, { "opacity", "Group opacity (%)", 0, 100 } }) do
				local field = spec[1]
				controls[#controls + 1] = { kind = "slider", label = spec[2], min = spec[3], max = spec[4],
					get = function() return Options(Feature:GetGroup(key) or {})[field] end,
					set = function(value) local g = Feature:GetGroup(key); if g then g[field] = value end end }
			end
			controls[#controls + 1] = { kind = "check", label = "Fixed buff positions", get = function() return (Feature:GetGroup(key) or {}).fixed == true end,
				set = function(value) local g = Feature:GetGroup(key); if g then g.fixed = value end end }
			editor:Register({ id = id, label = group.name or key, controls = controls, keys = {},
				enabled = function() local g = Feature:GetGroup(key); return Feature._enabled and g and g.enabled ~= false end,
				getFrame = function() return hosts[key] and hosts[key].host end,
				refresh = function() Feature:Apply() end, restorePosition = function() Feature:Apply() end,
				openAdvanced = function() Feature:OpenManager(key) end,
				setPosition = function(x, y) local g = Feature:GetGroup(key); if g then g.x, g.y = x, y end end,
				savePosition = function() local g, h = Feature:GetGroup(key), hosts[key]; if not g or not h then return end
					local x, y = h.host:GetCenter(); local px, py = UIParent:GetCenter(); g.x, g.y = x - px, y - py end,
				resetPosition = function() local g = Feature:GetGroup(key); if g then g.x, g.y = nil, nil end end,
				capture = function() local g = Feature:GetGroup(key) or {}; local r = {}
					for _, field in ipairs({ "size", "width", "columns", "spacing", "opacity", "alignment", "fixed", "x", "y" }) do r[field] = g[field] end; return r end,
				restore = function(r) local g = Feature:GetGroup(key); if g then
					for _, field in ipairs({ "size", "width", "columns", "spacing", "opacity", "alignment", "fixed", "x", "y" }) do g[field] = r[field] end end end })
		end
		editor.entries[id].label = group.name or key
	end
	editor:RefreshEntries()
end

local function Catalog()
	local found, result = {}, {}
	if C_CooldownViewer and Enum.CooldownViewerCategory then
		-- HiddenPassive (-2) is a settings-only pseudo-category, not an API
		-- category. allowUnlearned includes the catalogue's unavailable entries.
		for _, category in ipairs({ Enum.CooldownViewerCategory.TrackedBuff, Enum.CooldownViewerCategory.TrackedBar }) do
			local ids = C_CooldownViewer.GetCooldownViewerCategorySet(category, true)
			if Public(ids) and type(ids) == "table" then for _, cooldownID in ipairs(ids) do
				local info = C_CooldownViewer.GetCooldownViewerCooldownInfo(cooldownID)
				if Public(info) and type(info) == "table" and Public(info.spellID) and type(info.spellID) == "number" and not found[info.spellID] then
					local entry = { spellID = info.spellID, auraIDs = {}, glow = "off" }
					for _, field in ipairs({ "overrideSpellID", "overrideTooltipSpellID", "linkedSpellID" }) do
						local id = info[field]; if Public(id) and type(id) == "number" and id > 0 then entry.auraIDs[#entry.auraIDs + 1] = id end
					end
					if Public(info.linkedSpellIDs) and type(info.linkedSpellIDs) == "table" then
						for _, id in ipairs(info.linkedSpellIDs) do if Public(id) and type(id) == "number" then entry.auraIDs[#entry.auraIDs + 1] = id end end
					end
					found[info.spellID] = true; result[#result + 1] = entry
				end
			end end
		end
	end
	table.sort(result, function(a, b) return Name(a.spellID) < Name(b.spellID) end)
	return result
end
local function FitManager()
	local scale = math.min(1, math.max(1, UIParent:GetWidth() - 40) / 960)
	window:SetScale(scale); window:SetSize(960, math.min(720, math.max(1, UIParent:GetHeight() - 40) / scale))
end
local function FocusGroup(key)
	if not Feature:GetGroup(key) then return end
	window.selected, window.index = key, nil; window.inspectorScroll:SetVerticalScroll(0)
	refreshWindow()
	for index, group in ipairs(Groups()) do if group.key == key then
		window.viewport:SetVerticalScroll(math.min(window.viewport:GetVerticalScrollRange(), math.floor((index - 1) / 2) * 236)); break
	end end
end
function Feature:OpenManager(key)
	if InCombatLockdown() then return end
	if window then FitManager(); window:Show(); window:Raise(); FocusGroup(key); refreshWindow(); return window end
	window = CreateFrame("Frame", "BetterUITrackedBuffsManager", UIParent); window:Hide()
	window.selected = self:GetGroup(key) and key or (Groups()[1] and Groups()[1].key)
	window.boards = {}; FitManager(); window:SetPoint("CENTER", UIParent, "CENTER")
	window:SetFrameStrata("FULLSCREEN_DIALOG"); window:SetFrameLevel(700)
	window:SetClampedToScreen(true); window:EnableMouse(true); window:SetMovable(true)
	local background = window:CreateTexture(nil, "BACKGROUND"); background:SetAllPoints(); background:SetColorTexture(.07, .07, .07, .98)
	local title = CreateFrame("Button", nil, window); title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(30)
	NS.ReminderStyle.Header(title, "TRACKED BUFFS — CHARACTER GROUPS")
	title:RegisterForDrag("LeftButton"); title:SetScript("OnDragStart", function() window:StartMoving() end); title:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2); close:SetScript("OnClick", function() window:Hide() end)
	local hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 16, -36); hint:SetPoint("RIGHT", window, "RIGHT", -160, 0); hint:SetHeight(36); hint:SetJustifyH("LEFT")
	hint:SetText("Select groups/icons to edit on the right. Drag to arrange or move between groups. Use + or search to add buffs.")
	local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("BOTTOMLEFT", 16, 10); status:SetPoint("RIGHT", window, "RIGHT", -16, 0); status:SetHeight(36); status:SetJustifyH("LEFT")
	local list = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate"); list.scrollBarHideable = true
	list:SetPoint("TOPLEFT", 16, -80); list:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", 580, 54)
	local content = CreateFrame("Frame", nil, list); content:SetSize(564, 1); list:SetScrollChild(content)
	local inspectorScroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate"); inspectorScroll.scrollBarHideable = true
	inspectorScroll:SetPoint("TOPRIGHT", -34, -78); inspectorScroll:SetPoint("BOTTOMRIGHT", -34, 54); inspectorScroll:SetWidth(314)
	local inspector = CreateFrame("Frame", nil, inspectorScroll); inspector:SetSize(314, 944); inspectorScroll:SetScrollChild(inspector)
	window.viewport, window.inspectorScroll, window.inspectorContent = list, inspectorScroll, inspector
	local function Label(text, y)
		local t = inspector:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t:SetPoint("TOPLEFT", 0, y); t:SetPoint("RIGHT", inspector, "RIGHT"); t:SetJustifyH("LEFT"); t:SetText(text); return t
	end
	local function Button(parent, text, width, x, y, fn)
		local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate"); b:SetSize(width, 24); b:SetPoint("TOPLEFT", x, y); b:SetText(text); b:SetScript("OnClick", fn); return b
	end
	local function Group() return Feature:GetGroup(window.selected) end
	local function Entry() local g = Group(); return g and (g.entries or {})[window.index] end
	local function Changed() Feature:RefreshSettings() end
	local function Available() return window:IsShown() and not InCombatLockdown() end
	local function Check(text, y, fn)
		local b = CreateFrame("CheckButton", nil, inspector, "UICheckButtonTemplate"); b:SetPoint("TOPLEFT", 0, y); b.Text:SetText(text); b:SetScript("OnClick", fn); return b
	end
	local function Slider(label, y, low, high, fn)
		local s = CreateFrame("Slider", nil, inspector, "OptionsSliderTemplate"); s:SetPoint("TOPLEFT", 12, y); s:SetWidth(270)
		s:SetMinMaxValues(low, high); s:SetValueStep(1); s:SetObeyStepOnDrag(true); s.Low:SetText(low); s.High:SetText(high)
		local pending, revision = nil, 0
		s:SetScript("OnValueChanged", function(_, value)
			if window.refreshing or not Available() then return end
			value = Integer(value, low, high, low); s.Text:SetText(label .. ": " .. value)
			local group, entry, session = Group(), Entry(), window.editSession
			revision = revision + 1; local ticket = revision
			-- Native aura regions cannot be restyled after export. Coalesce knob
			-- movement instead of rebuilding their providers for every pixel step.
			pending = function() if Available() and Group() == group and Entry() == entry and window.editSession == session then fn(value) end end
			C_Timer.After(.15, function() if ticket == revision and pending then local action = pending; pending = nil; action() end end)
		end)
		s:HookScript("OnMouseUp", function()
			if pending then local action = pending; pending = nil; revision = revision + 1; action() end
		end)
		s.title = label; return s
	end
	local heading = Label("", 0)
	local shown = Check("Show group", -20, function(b) local g = Group(); if g then g.enabled = b:GetChecked() and true or false; Changed() end end)
	local format = Button(inspector, "Format", 314, 0, -56, function(self)
		local expected = Group()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			for _, choice in ipairs({ { "icons", "Icons" }, { "bars", "Bars" } }) do
				local value = choice[1]
				menu:CreateRadio(choice[2], function() return expected and (expected.format or "icons") == value end,
					function() if Available() and Group() == expected and expected then expected.format = value; Changed() end end)
			end
		end)
	end)
	local sliders = {}
	local alignmentNames = { left = "Left", center = "Center", right = "Right" }
	local alignment = Button(inspector, "Alignment", 314, 0, -88, function(self)
		local expected = Group()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			for _, value in ipairs({ "left", "center", "right" }) do
				local value = value
				menu:CreateRadio(alignmentNames[value], function() return expected and Options(expected).alignment == value end,
					function() if Available() and Group() == expected and expected then expected.alignment = value; Changed() end end)
			end
		end)
	end)
	local fixed = Check("Fixed positions (keep empty slots)", -116, function(b)
		local g = Group(); if g then g.fixed = b:GetChecked() and true or false; Changed() end
	end)
	for index, spec in ipairs({ { "size", "Icon size / bar height", 20, 64 }, { "spacing", "Spacing", 0, 20 }, { "columns", "Columns (1 = vertical)", 1, 16 }, { "width", "Bar width", 100, 500 }, { "opacity", "Group opacity (%)", 0, 100 } }) do
		local field = spec[1]
		sliders[field] = Slider(spec[2], -172 - (index - 1) * 46, spec[3], spec[4], function(value) local g = Group(); if g then g[field] = value; Changed() end end)
	end
	Label("Group name (Enter to save)", -392)
	local groupName = CreateFrame("EditBox", nil, inspector, "InputBoxTemplate"); groupName:SetPoint("TOPLEFT", 8, -412); groupName:SetSize(288, 24); groupName:SetAutoFocus(false)
	groupName:SetScript("OnEnterPressed", function(b) local g = Group(); if Available() and g then g.name = b:GetText():sub(1, 50); b:ClearFocus(); Changed() end end)
	groupName:SetScript("OnEscapePressed", function(b) b:ClearFocus() end)
	local reset = Button(inspector, "Reset position", 148, 0, -448, function() local g = Group(); if g then g.x, g.y = nil, nil; Changed() end end)
	local removeGroup = Button(inspector, "Remove empty group", 158, 156, -448, function()
		local g = Group(); if g and #(g.entries or {}) == 0 then Feature:RemoveGroup(g.key); window.index = nil; refreshWindow() end
	end)
	local entryLabel = Label("Select an icon to edit its glow.", -486); entryLabel:SetHeight(32)
	local glowModes = { { "off", "Off" }, { "active", "While buff is active" }, { "stacks", "At minimum stacks" } }
	local rule = Button(inspector, "Glow", 226, 0, -522, function(self)
		local expected = Entry()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			for _, choice in ipairs(glowModes) do
				local value = choice[1]
				menu:CreateRadio(choice[2], function() return expected and (expected.glow or "off") == value end,
					function() if Available() and Entry() == expected and expected then expected.glow = value; Changed() end end)
			end
		end)
	end)
	local removeEntry = Button(inspector, "Remove", 80, 234, -522, function() local g = Group(); if Entry() then table.remove(g.entries, window.index); window.index = nil; Changed() end end)
	local pulse = Check("Gentle pulse instead of steady", -550, function(b) local e = Entry(); if e then e.pulse = b:GetChecked() and true or false; Changed() end end)
	local stacks = Slider("Minimum stacks", -602, 1, 99, function(value) local e = Entry(); if e then e.stacks = value; Changed() end end)
	local color = Button(inspector, "Glow color", 314, 0, -640, function(self)
		local expected = Entry()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			for index, choice in ipairs(colors) do local value = index
				menu:CreateRadio(choice[1], function() return expected and Integer(expected.color, 1, #colors, 1) == value end,
					function() if Available() and Entry() == expected and expected then expected.color = value; Changed() end end)
			end
		end)
	end)
	local addTitle = Label("", -684)
	local catalog, filtered, rows = {}, {}, {}
	local search = CreateFrame("EditBox", nil, inspector, "InputBoxTemplate"); search:SetPoint("TOPLEFT", 8, -742); search:SetSize(288, 24); search:SetAutoFocus(false)
	local results = CreateFrame("ScrollFrame", nil, inspector, "UIPanelScrollFrameTemplate"); results.scrollBarHideable = true
	results:SetPoint("TOPLEFT", 0, -774); results:SetPoint("TOPRIGHT", inspector, "TOPRIGHT", -28, -774); results:SetHeight(162)
	local resultsBody = CreateFrame("Frame", nil, results); resultsBody:SetSize(280, 1); results:SetScrollChild(resultsBody)
	local function Tooltip(button, id)
		if not id then return end
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT"); GameTooltip:SetSpellByID(id)
	end
	local function LeaveTooltip(button) if GameTooltip:IsOwned(button) then GameTooltip:Hide() end end
	local function RenderChoices()
		local first = math.floor(results:GetVerticalScroll() / 28) + 1
		for index = 1, 7 do
			local row = rows[index]
			if not row then
				row = CreateFrame("Button", nil, resultsBody); rows[index] = row; row:SetHeight(28)
				row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(24, 24); row.icon:SetPoint("LEFT")
				row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.label:SetPoint("LEFT", row.icon, "RIGHT", 5, 0); row.label:SetPoint("RIGHT"); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
				row:SetScript("OnClick", function(self)
					local g, e = Group(), self.choice; if not Available() or not g or not e then return end
					if #(g.entries or {}) >= 16 then status:SetText("This group is full (16 buffs)."); return end
					for _, old in ipairs(g.entries or {}) do if old.spellID == e.spellID then status:SetText("This buff is already in the selected group."); return end end
					g.entries = g.entries or {}; g.entries[#g.entries + 1] = Copy(e); window.index = #g.entries
					inspectorScroll:SetVerticalScroll(0); Changed()
				end)
				row:SetScript("OnEnter", function(self) if self.choice then Tooltip(self, self.choice.spellID) end end); row:SetScript("OnLeave", LeaveTooltip)
			end
			local n = first + index - 1; row.choice = filtered[n]
			if row.choice then
				local name, icon = Name(row.choice.spellID)
				row:ClearAllPoints(); row:SetPoint("TOPLEFT", resultsBody, "TOPLEFT", 0, -(n - 1) * 28); row:SetPoint("RIGHT", resultsBody, "RIGHT")
				row.icon:SetTexture(icon); row.label:SetText(name .. " (" .. row.choice.spellID .. ")"); row:Show()
			else row:Hide() end
		end
	end
	local function FilterChoices()
		filtered = {}; local query = search:GetText():lower(); local numeric, exact = tonumber(query), false
		for _, e in ipairs(catalog) do
			if e.spellID == numeric then exact = true end
			if (Name(e.spellID) .. " " .. e.spellID):lower():find(query, 1, true) then filtered[#filtered + 1] = e end
		end
		if not exact and numeric and numeric > 0 and numeric <= 2147483647 and numeric == math.floor(numeric) then
			table.insert(filtered, 1, { spellID = numeric, glow = "off" })
		end
		resultsBody:SetHeight(math.max(1, #filtered * 28)); results:SetVerticalScroll(0); results:UpdateScrollChildRect(); RenderChoices()
	end
	local function Browse()
		FilterChoices(); inspectorScroll:SetVerticalScroll(math.max(0, 944 - inspectorScroll:GetHeight()))
	end
	Button(inspector, "Browse buffs", 236, 0, -710, Browse)
	Button(inspector, "Refresh", 70, 244, -710, function() if Available() then catalog = Catalog(); Browse() end end)
	search:SetScript("OnTextChanged", FilterChoices); search:SetScript("OnEscapePressed", function(b) b:ClearFocus() end)
	results:HookScript("OnVerticalScroll", RenderChoices)
	local ghost = CreateFrame("Frame", nil, UIParent); ghost:SetFrameStrata("TOOLTIP"); ghost:SetSize(42, 42); ghost:SetMovable(true); ghost:EnableMouse(false); ghost:SetAlpha(.85); ghost:Hide()
	local ghostIcon = ghost:CreateTexture(nil, "ARTWORK"); ghostIcon:SetAllPoints(ghost)
	local ghostMask = ghost:CreateMaskTexture(); ghostMask:SetAllPoints(ghost); ghostMask:SetAtlas("UI-HUD-CoolDownManager-Mask"); ghostIcon:AddMaskTexture(ghostMask)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(ghost, ghostIcon, ghostMask, nil, 2) end
	local release = CreateFrame("Frame"); local drag, suppressClick
	local function Cancel() drag = nil; release:UnregisterAllEvents(); ghost:StopMovingOrSizing(); ghost:Hide() end
	local function Finish()
		local moving = drag; if not moving then return end
		local source = Feature:GetGroup(moving.key)
		local target, position
		local overList = list:IsMouseOver()
		if Available() and list:IsVisible() and Public(overList) and overList == true and source and (source.entries or {})[moving.index] == moving.expected then
			for _, g in ipairs(Groups()) do
				local board = window.boards[g.key]
				if board then
					for n, button in ipairs(board.buttons) do if button:IsShown() and button:IsMouseOver() then target, position = g, math.min(n, #(g.entries or {}) + 1); break end end
					if not target and board.frame:IsMouseOver() then target, position = g, #(g.entries or {}) + 1 end
				end
				if target then break end
			end
		end
		Cancel(); suppressClick = true; C_Timer.After(0, function() suppressClick = false end)
		if target then
			local valid = target == source or #(target.entries or {}) < 16
			if target ~= source then for _, e in ipairs(target.entries or {}) do if e.spellID == moving.expected.spellID then valid = false end end end
			if valid then
				table.remove(source.entries, moving.index); target.entries = target.entries or {}
				position = math.min(position, #target.entries + 1); table.insert(target.entries, position, moving.expected)
				window.selected, window.index = target.key, position; Changed(); return
			else status:SetText("Destination is full or already contains this buff.") end
		end
		refreshWindow()
	end
	local function EnsureBoard(key)
		if window.boards[key] then return window.boards[key] end
		local frame = CreateFrame("Frame", nil, content); frame:SetSize(274, 224); frame:EnableMouse(true)
		local header = CreateFrame("Button", nil, frame); header:SetPoint("TOPLEFT"); header:SetSize(274, 22)
		local label = header:CreateFontString(nil, "OVERLAY", "GameFontNormal"); label:SetAllPoints(header); label:SetJustifyH("LEFT")
		header:SetScript("OnClick", function() window.selected, window.index = key, nil; inspectorScroll:SetVerticalScroll(0); refreshWindow() end)
		local board = { frame = frame, label = label, header = header, buttons = {} }; window.boards[key] = board
		for index = 1, 17 do
			local n = index; local b = CreateFrame("Button", nil, frame); board.buttons[index] = b
			b:SetSize(42, 42); b:SetPoint("TOPLEFT", ((index - 1) % 5) * 54, -24 - math.floor((index - 1) / 5) * 50)
			b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(b)
			local mask = b:CreateMaskTexture(); mask:SetAllPoints(b); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); b.icon:AddMaskTexture(mask)
			if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(b, b.icon, mask, nil, 2) end
			local top = CreateFrame("Frame", nil, b); top:SetAllPoints(b); top:EnableMouse(false); top:SetFrameLevel(b:GetFrameLevel() + 8)
			b.number = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline"); b.number:SetPoint("BOTTOMRIGHT", -2, 2); b.number:SetTextColor(0, 1, 1)
			b.add = top:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); b.add:SetAllPoints(top); b.add:SetText("+")
			b.selection = CreateFrame("Frame", nil, top); b.selection:SetAllPoints(b); b.selection:EnableMouse(false)
			for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
				local edge = b.selection:CreateTexture(nil, "OVERLAY"); edge:SetColorTexture(1, .82, .2, 1)
				if side == "TOP" or side == "BOTTOM" then edge:SetHeight(2); edge:SetPoint(side .. "LEFT"); edge:SetPoint(side .. "RIGHT")
				else edge:SetWidth(2); edge:SetPoint("TOP" .. side); edge:SetPoint("BOTTOM" .. side) end
			end
			local highlight = b:CreateTexture(nil, "HIGHLIGHT"); highlight:SetAllPoints(b); highlight:SetColorTexture(1, .82, .2, .2)
			b:RegisterForDrag("LeftButton"); b:SetScript("OnDragStart", function()
				local g = Feature:GetGroup(key); local e = g and (g.entries or {})[n]
				if not Available() or not e or (GetCursorInfo and GetCursorInfo()) then return end
				drag = { key = key, index = n, expected = e }; release:RegisterEvent("GLOBAL_MOUSE_UP")
				local _, icon = Name(e.spellID); ghostIcon:SetTexture(icon)
				local x, y = GetCursorPosition(); local scale = UIParent:GetEffectiveScale()
				ghost:ClearAllPoints(); ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale); ghost:Show(); ghost:StartMoving(); b:SetAlpha(.4)
			end)
			b:SetScript("OnDragStop", Finish)
			b:SetScript("OnClick", function(self)
				if drag or suppressClick or not Available() then return end
				window.selected, window.index = key, self.entry and n or nil; inspectorScroll:SetVerticalScroll(0); refreshWindow()
				if not self.entry then Browse() end
			end)
			b:SetScript("OnEnter", function(self) if not drag and self.entry then Tooltip(self, self.entry.spellID) end end); b:SetScript("OnLeave", LeaveTooltip)
		end
		return board
	end
	release:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then Finish() end end)
	Button(window, "Add group", 124, 818, -36, function()
		if not Available() then return end
		Cancel(); local added = Feature:AddGroup()
		if added then FocusGroup(added) else status:SetText("Up to eight groups are supported.") end
	end)
	refreshWindow = function()
		if not window:IsShown() then return end
		if not Group() then window.selected, window.index = Groups()[1] and Groups()[1].key, nil end
		local alive = {}; content:SetHeight(math.max(1, math.ceil(#Groups() / 2) * 236))
		for index, g in ipairs(Groups()) do
			alive[g.key] = true; local board = EnsureBoard(g.key); local entries = g.entries or {}
			board.frame:ClearAllPoints(); board.frame:SetPoint("TOPLEFT", content, "TOPLEFT", ((index - 1) % 2) * 284, -math.floor((index - 1) / 2) * 236); board.frame:Show()
			board.label:SetText((g.name or g.key) .. " — " .. #entries .. "/16"); board.label:SetTextColor(1, g.key == window.selected and .82 or 1, g.key == window.selected and .2 or 1)
			for n, b in ipairs(board.buttons) do
				b.entry = entries[n]; b.selection:SetShown(b.entry ~= nil and g.key == window.selected and n == window.index)
				if b.entry then local _, icon = Name(b.entry.spellID); b.icon:SetTexture(icon); b.icon:SetVertexColor(1, 1, 1); b.number:SetText(n); b.add:Hide(); b:SetAlpha(1); b:Show()
				elseif n == #entries + 1 and #entries < 16 then b.icon:SetTexture("Interface\\Buttons\\WHITE8X8"); b.icon:SetVertexColor(.16, .16, .16); b.number:SetText(""); b.add:Show(); b:SetAlpha(1); b:Show()
				else b:Hide() end
			end
		end
		for key, board in pairs(window.boards) do if not alive[key] then board.frame:Hide() end end
		window.refreshing = true
		local g, e = Group(), Entry(); local options = Options(g or {})
		heading:SetText(g and (g.name or g.key) .. " appearance" or "Add a group to begin")
		shown:SetChecked(g and g.enabled ~= false); shown:SetEnabled(g ~= nil); format:SetEnabled(g ~= nil)
		format:SetText("Format: " .. (options.format == "bars" and "Bars" or "Icons"))
		alignment:SetText("Alignment: " .. alignmentNames[options.alignment]); alignment:SetEnabled(g ~= nil)
		fixed:SetChecked(options.fixed); fixed:SetEnabled(g ~= nil)
		for field, s in pairs(sliders) do
			s:SetValue(options[field]); s.Text:SetText(s.title .. ": " .. options[field])
			s:SetEnabled(g ~= nil and (field ~= "width" or options.format == "bars") and (field ~= "columns" or options.format == "icons"))
		end
		groupName:SetText(g and (g.name or g.key) or ""); groupName:SetEnabled(g ~= nil)
		reset:SetEnabled(g ~= nil); removeGroup:SetEnabled(g ~= nil and #(g.entries or {}) == 0)
		local mode = e and e.glow or "off"; local modeName = "Off"; for _, item in ipairs(glowModes) do if mode == item[1] then modeName = item[2] end end
		entryLabel:SetText(e and Name(e.spellID) or "Select an icon to edit glow, or add below.")
		rule:SetText("Glow: " .. modeName); rule:SetEnabled(e ~= nil); removeEntry:SetEnabled(e ~= nil)
		pulse:SetChecked(e and e.pulse and true or false); pulse:SetEnabled(e ~= nil and mode ~= "off")
		stacks:SetValue(Integer(e and e.stacks, 1, 999, 6)); stacks.Text:SetText("Minimum stacks: " .. Integer(e and e.stacks, 1, 999, 6)); stacks:SetEnabled(e ~= nil and mode == "stacks")
		color:SetText("Glow color: " .. colors[Integer(e and e.color, 1, #colors, 1)][1]); color:SetEnabled(e ~= nil and mode ~= "off")
		addTitle:SetText("Add to " .. (g and (g.name or g.key) or "a group") .. " — Buffs")
		window.refreshing = false
	end
	window.search, window.choiceRows, window.ghost, window.release = search, rows, ghost, release
	window.controls = { shown = shown, sliders = sliders, format = format, alignment = alignment, fixed = fixed,
		glow = rule, pulse = pulse, stacks = stacks, color = color, remove = removeEntry, removeGroup = removeGroup }
	window:SetScript("OnShow", function(self)
		if InCombatLockdown() then self:Hide(); return end
		self.editSession = (self.editSession or 0) + 1
		FitManager(); self:EnableKeyboard(true); self:SetPropagateKeyboardInput(true); self:RegisterEvent("PLAYER_REGEN_DISABLED")
		if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowShown(self) end
		catalog = Catalog(); refreshWindow(); FilterChoices()
		status:SetText("Search names or IDs, then click a result to add it. Select a group header or icon to edit on the right.")
	end)
	window:SetScript("OnKeyDown", function(self, pressed) if not InCombatLockdown() then self:SetPropagateKeyboardInput(pressed ~= "ESCAPE"); if pressed == "ESCAPE" then self:Hide() end end end)
	window:SetScript("OnHide", function(self)
		self.editSession = (self.editSession or 0) + 1
		self:EnableKeyboard(false); self:UnregisterAllEvents(); self:StopMovingOrSizing(); Cancel(); search:ClearFocus(); groupName:ClearFocus()
		if NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
		if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowHidden(self) end
	end)
	window:SetScript("OnEvent", function(self) self:Hide() end)
	UISpecialFrames[#UISpecialFrames + 1] = "BetterUITrackedBuffsManager"
	window:Show(); window:Raise(); FocusGroup(key)
	if ScrollFrame_OnScrollRangeChanged then for _, scroll in ipairs({ list, inspectorScroll, results }) do ScrollFrame_OnScrollRangeChanged(scroll, 0, scroll:GetVerticalScrollRange()) end end
	return window
end
