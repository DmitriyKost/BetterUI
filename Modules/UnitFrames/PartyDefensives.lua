local _, NS = ...
local Feature = {}
NS.Features.PartyDefensives = Feature
local BASE_SIZE = 20

-- Audited against SimC's 12.1.5.70575 class/spec/trait export and current buff
-- records. A valid GetSpellInfo result does NOT prove an ability is current.
-- [1] is the stable display/selection ID; auras overrides cast IDs with actual
-- helpful effects. abilityID records the current talent/cast behind a buff.
-- See tests/PARTY_DEFENSIVES_1215_AUDIT.md for the pinned sources and removals.
Feature.catalogueVersion = "12.1.5.70575"
Feature.classes = {
	{ "DEATHKNIGHT", "Death Knight", { { 48707 }, { 48792 }, { 49039 }, { 55233 }, { 49028, auras = { 81256 } }, { 195181, abilityID = 195182 }, { 51052, auras = { 145629 } } } },
	{ "DEMONHUNTER", "Demon Hunter", { { 212800, abilityID = 198589 }, { 196718, auras = { 209426 } }, { 203720, auras = { 203819 } }, { 187827 }, { 263648, abilityID = 1265924 } } },
	{ "DRUID", "Druid", { { 22812 }, { 61336 }, { 192081 }, { 22842 }, { 102342 } } },
	{ "EVOKER", "Evoker", { { 363916 }, { 374348, auras = { 374349 } }, { 357170 }, { 374227 } } },
	{ "HUNTER", "Hunter", { { 186265 }, { 264735 }, { 53480 }, { 5384 } } },
	{ "MAGE", "Mage", { { 45438 }, { 414658 }, { 55342 }, { 342245, auras = { 110909 } }, { 110959, auras = { 113862 } }, { 11426 }, { 235450 }, { 235313 } } },
	{ "MONK", "Monk", { { 115203, abilityID = 388917, auras = { 120954 } }, { 322507 }, { 1241059 }, { 116849 }, { 122470, auras = { 125174 } } } },
	{ "PALADIN", "Paladin", { { 642 }, { 498 }, { 31850 }, { 86659 }, { 184662, abilityID = 1261562 }, { 1022 }, { 204018 }, { 6940 }, { 53600, auras = { 132403 } } } },
	{ "PRIEST", "Priest", { { 19236 }, { 47585 }, { 586 }, { 33206 }, { 47788 }, { 62618, auras = { 81782 } }, { 17 } } },
	{ "ROGUE", "Rogue", { { 31224 }, { 5277 }, { 1966 }, { 185311 }, { 45182, abilityID = 31230 }, { 1856, auras = { 11327 } } } },
	{ "SHAMAN", "Shaman", { { 108271 }, { 98008, auras = { 98007 } } } },
	{ "WARLOCK", "Warlock", { { 104773 }, { 108416 } } },
	{ "WARRIOR", "Warrior", { { 871 }, { 118038 }, { 184364 }, { 97462, auras = { 97463 } }, { 23920 }, { 190456 }, { 2565, auras = { 132404 } }, { 3411, auras = { 147833 } } } },
}
-- Shared renderer; each feature owns its filters, frame registry and driver.
local function InitializePartyAuraFeature(Feature, offensive)
local group = offensive and "offensives" or "defensives"
local frames, targets = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local driver = CreateFrame("Frame")
local queued, filters
local units = { player = true, party1 = true, party2 = true, party3 = true, party4 = true }
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function RawDB() return NS.DB or BetterUIDB or {} end
local function Key(key)
	if not offensive then return key end
	if key == "enablePartyDefensives" then return "enablePartyOffensives" end
	return (key:gsub("^partyDefensive", "partyOffensive"))
end
local settings = setmetatable({}, { __index = function(_, key) return RawDB()[Key(key)] end,
	__newindex = function(_, key, value) RawDB()[Key(key)] = value end })
local function DB() return settings end
local function Clamp(value, low, high, default)
	if Secret(value) then return default end
	value = tonumber(value)
	if not value or value ~= value then return default end
	return math.max(low, math.min(high, math.floor(value + 0.5)))
end
function Feature:GetSpells(class)
	if class == "CUSTOM" then
		local spells = {}; for id, enabled in pairs(DB().partyDefensiveExtraSpells or {}) do if enabled and type(id) == "number" then spells[#spells + 1] = { id } end end
		table.sort(spells, function(a, b) return a[1] < b[1] end); return spells
	end
	for _, entry in ipairs(self.classes) do if entry[1] == class then return entry[3] end end
	return {}
end
function Feature:AddSpell(text)
	local input = tostring(text or ""):match("spell:(%d+)") or tonumber(text) or text
	local info = C_Spell.GetSpellInfo(input)
	if Secret(info) or not info or Secret(info.spellID) or type(info.spellID) ~= "number"
		or info.spellID < 1 or info.spellID > 2147483647 or info.spellID ~= math.floor(info.spellID) then return false end
	local saved, count = {}, 0
	for id, value in pairs(DB().partyDefensiveExtraSpells or {}) do saved[id] = value; count = count + 1 end
	if count >= 64 and not saved[info.spellID] then return false end
	saved[info.spellID] = true; DB().partyDefensiveExtraSpells = saved; self:SetSelected(info.spellID, true); return true
end
function Feature:RemoveSpell(id)
	local saved = {}; for key, value in pairs(DB().partyDefensiveExtraSpells or {}) do if key ~= id then saved[key] = value end end
	DB().partyDefensiveExtraSpells = saved; self:RefreshSettings()
end
function Feature:IsSelected(id)
	local disabled = DB().partyDefensiveDisabledSpells
	return type(disabled) ~= "table" or disabled[id] ~= true
end
function Feature:SetSelected(id, selected)
	local saved = {}; for key, value in pairs(DB().partyDefensiveDisabledSpells or {}) do saved[key] = value end
	saved[id] = not selected or nil
	DB().partyDefensiveDisabledSpells = saved; self:RefreshSettings()
end
function Feature:SelectClass(class, selected)
	local saved = {}; for key, value in pairs(DB().partyDefensiveDisabledSpells or {}) do saved[key] = value end
	for _, spell in ipairs(self:GetSpells(class)) do saved[spell[1]] = not selected or nil end
	DB().partyDefensiveDisabledSpells = saved; self:RefreshSettings()
end
local function BuildFilters()
	local result = {}
	for _, class in ipairs(Feature.classes) do
		for _, spell in ipairs(class[3]) do
			if Feature:IsSelected(spell[1]) then for _, id in ipairs(spell.auras or spell) do result[id] = true end end
		end
	end
	for _, spell in ipairs(Feature:GetSpells("CUSTOM")) do if Feature:IsSelected(spell[1]) then result[spell[1]] = true end end
	if filters then
		local same = true
		for id in pairs(result) do if not filters[id] then same = false; break end end
		if same then for id in pairs(filters) do if not result[id] then same = false; break end end end
		if same then return filters end
	end
	return result
end
local function Unit(frame)
	local unit = frame.unit
	if not Secret(unit) and type(unit) == "string" and units[unit] then return unit end
	return nil
end
local function Eligible()
	return IsInGroup() and not IsInRaid()
end
local function LoadContainer()
	local loaded, loading = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
	if loaded or loading then return true end
	return C_AddOns.LoadAddOn("Blizzard_AuraContainer") and true or false
end
local function IsEditing()
	local manager = EditModeManagerFrame
	if not manager or not manager.IsEditModeActive then return false end
	local editing = manager:IsEditModeActive()
	return not Secret(editing) and editing == true
end
local function Layout()
	local maximum = Clamp(DB().partyDefensiveMaxIcons, 1, 12, 8)
	local columns = math.min(maximum, Clamp(DB().partyDefensiveColumns, 1, 12, 12))
	local rows = math.ceil(maximum / columns)
	return columns, rows, DB().partyDefensiveFillOrder == "column"
end
local function ApplyFlow(container)
	local columns, rows, columnFirst = Layout()
	local right = offensive and DB().partyDefensiveAlignment ~= "left"
	container:SetFlowLayoutAnchorPoint(right and "TOPRIGHT" or "TOPLEFT")
	container:SetFlowLayoutAxis(columnFirst and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
	container:SetFlowLayoutGrowthDirection(right and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
	local length = columnFirst and rows or columns
	container:SetFlowLayoutMaximumLineSize(length * BASE_SIZE + (length - 1) * 2)
end
local function Artwork(button)
	button:SetSize(BASE_SIZE, BASE_SIZE); button:EnableMouse(false); button:SetIgnoreParentAlpha(false)
	local icon = button:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(button); icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	for _, edge in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local border = button:CreateTexture(nil, "OVERLAY", nil, 7); border:SetColorTexture(0, 0, 0, 1)
		if edge == "TOP" or edge == "BOTTOM" then
			border:SetHeight(1); border:SetPoint(edge .. "LEFT", button, edge .. "LEFT"); border:SetPoint(edge .. "RIGHT", button, edge .. "RIGHT")
		else border:SetWidth(1); border:SetPoint("TOP" .. edge, button, "TOP" .. edge); border:SetPoint("BOTTOM" .. edge, button, "BOTTOM" .. edge) end
	end
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetIgnoreParentAlpha(false)
	cooldown:SetAllPoints(button); cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(false); cooldown:SetCountdownFont("GameFontHighlightOutline")
	if NS.AuraIconStyle then NS.AuraIconStyle:Style(button, icon, true, cooldown) end
	return icon, cooldown
end
local function PreviewSpells()
	local selected, seen = {}, {}
	local function Add(spell)
		local id = spell[1]
		if Feature:IsSelected(id) and not seen[id] then selected[#selected + 1] = id; seen[id] = true end
	end
	-- Put the example requested for this feature first, then fill the row with
	-- other selected class presets. These are samples, never asserted buffs.
	for _, spell in ipairs(Feature:GetSpells("ROGUE")) do Add(spell) end
	for _, class in ipairs(Feature.classes) do for _, spell in ipairs(class[3]) do Add(spell) end end
	for _, spell in ipairs(Feature:GetSpells("CUSTOM")) do Add(spell) end
	return selected
end
local function Preview(display, spells)
	if not display.preview then
		display.preview = CreateFrame("Frame", nil, display.host)
		display.preview:SetAllPoints(display.host); display.preview:EnableMouse(false)
		display.samples = {}
	end
	local count = math.min(#spells, Clamp(DB().partyDefensiveMaxIcons, 1, 12, 8))
	local columns, rows, columnFirst = Layout()
	local right = offensive and DB().partyDefensiveAlignment ~= "left"
	for index = 1, count do
		local sample = display.samples[index]
		if not sample then
			local frame = CreateFrame("Frame", nil, display.preview)
			local icon, cooldown = Artwork(frame); cooldown:Hide()
			local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline"); text:SetPoint("CENTER"); text:SetTextColor(1, 1, 1, 1)
			sample = { frame = frame, icon = icon, text = text }; display.samples[index] = sample
		end
		local info = C_Spell.GetSpellInfo(spells[index])
		local icon = not Secret(info) and info and info.iconID
		if Secret(icon) then icon = nil end
		sample.spellID = spells[index]; sample.icon:SetTexture(icon or 134400)
		sample.text:SetText(tostring(16 - index))
		local column, row
		if columnFirst then column, row = math.floor((index - 1) / rows), (index - 1) % rows
		else column, row = (index - 1) % columns, math.floor((index - 1) / columns) end
		local point = right and "TOPRIGHT" or "TOPLEFT"
		sample.frame:ClearAllPoints(); sample.frame:SetPoint(point, display.preview, point, (right and -1 or 1) * column * (BASE_SIZE + 2), -row * (BASE_SIZE + 2))
		sample.frame:Show()
	end
	for index = count + 1, #display.samples do display.samples[index].frame:Hide() end
	display.preview:SetAlpha(1)
	display.preview:SetShown(count > 0)
end
-- Only marshal the public per-frame scalar settings consumed by Blizzard's
-- private aura renderer. Never access its forbidden aura buttons or Lua lists.
local function NotifyCenter(frame)
	local marker = frame:GetAttribute("update-settings")
	if Secret(marker) then marker = nil end
	frame:SetAttribute("update-settings", marker ~= true)
end
local function RestoreCenter(frame, display)
	if not display.centerActive then return end
	if InCombatLockdown() then Feature._pending = true; return end
	display.centerActive = false
	frame:SetAttribute("show-big-defensive", display.centerOriginal)
	-- The value is ignored by Blizzard's handler. Toggle it so an unchanged
	-- true value cannot leave the secure renderer using a stale setting.
	NotifyCenter(frame)
end
local function SuppressCenter(frame, display)
	if not display.replaceCenter then return end
	if InCombatLockdown() then Feature._pending = true; return end
	local original = frame:GetAttribute("show-big-defensive")
	if Secret(original) or (original ~= nil and type(original) ~= "boolean") then return end
	local first = not display.centerActive
	if first or original ~= false then display.centerOriginal = original end
	display.centerActive = true
	if original ~= false then frame:SetAttribute("show-big-defensive", false); return true end
	return first
end
local function UpdateCenter(frame, display, replace)
	display.replaceCenter = replace and true or false
	if not frame.SetPrivateAuraAnchorSettings or not frame.SetAttribute or not frame.GetAttribute then return end
	if replace then
		if not display.centerHook then
			hooksecurefunc(frame, "SetPrivateAuraAnchorSettings", function()
				if display.replaceCenter then
					-- Native settings were just rebuilt, including an explicit false.
					local value = frame:GetAttribute("show-big-defensive")
					if not Secret(value) and (value == nil or type(value) == "boolean") then display.centerOriginal = value end
					if not InCombatLockdown() then display.centerActive = false end
					if SuppressCenter(frame, display) then
						NotifyCenter(frame)
					end
				end
			end)
			display.centerHook = true
		end
		if SuppressCenter(frame, display) then NotifyCenter(frame) end
	else RestoreCenter(frame, display) end
end
local function CreateDisplay(frame)
	local level = frame:GetFrameLevel()
	if Secret(level) or type(level) ~= "number" or not LoadContainer() then return nil end
	local host = CreateFrame("Frame", nil, frame)
	host:SetSize(1, 1); host:SetFrameLevel(level + 12); host:EnableMouse(false)
	local display = { host = host }
	frames[frame] = display
	local size = BASE_SIZE
	local container = CreateFrame("AuraContainer", nil, host, "CustomAuraContainerTemplate")
	display.container = container
	container:SetEditModePreviewEnabled(false)
	container:SetPoint("TOPLEFT", host, "TOPLEFT"); container:SetEnabled(false)
	ApplyFlow(container)
	container:AddAuraGroup(group, "HELPFUL", {
		candidateFilters = { includeSpellIDs = filters },
		maxFrameCount = Clamp(DB().partyDefensiveMaxIcons, 1, 12, 8),
		layout = { elementSpacing = 2, lineSpacing = 2, elementWidth = size, elementHeight = size },
		initializeFrame = function(button)
			-- Aura buttons become forbidden after initialization. Never retain
			-- or hook them; only configure their public presentation here.
			local icon, cooldown = Artwork(button)
			button:SetIcon(icon)
			button:SetDurationCooldown(cooldown)
		end,
	})
	display.filters = filters
	display.size = size
	return display
end
local function Discover()
	local found = {}
	for index = 1, 5 do local frame = _G["CompactPartyFrameMember" .. index]; if frame then found[frame] = true end end
	return found
end
local function Refresh()
	if not Feature._enabled then return end
	local combat, editing = InCombatLockdown(), IsEditing()
	local activeParty = not editing and Eligible()
	local eligible = activeParty and next(filters) ~= nil
	local samples = editing and not combat and PreviewSpells()
	local found = Discover()
	for frame in pairs(found) do
		if not (frame.IsForbidden and frame:IsForbidden()) then
			targets[frame] = true
			local unit = Unit(frame)
			local visibility = frame:IsVisible()
			local visible = Secret(visibility) or visibility
			local display = frames[frame]
			if display and display.preview and not editing then display.preview:SetAlpha(0) end
			if combat then Feature._pending = true
			else
				if not display and (activeParty or (samples and #samples > 0)) and visible then display = CreateDisplay(frame) end
				if display then
					-- Scale the addon-owned host instead of rebuilding forbidden
					-- aura-button pools for every size-slider step.
					local scale = Clamp(DB().partyDefensiveIconSize, 12, 36, 20) / BASE_SIZE
					local columns, rows = Layout()
					display.host:SetSize(columns * (BASE_SIZE + 2) - 2, rows * (BASE_SIZE + 2) - 2)
					display.host:SetScale(scale)
					display.host:ClearAllPoints()
					local x = Clamp(DB().partyDefensiveOffsetX, -200, 200, 0) / scale
					local y = Clamp(DB().partyDefensiveOffsetY, -200, 200, 0) / scale
					if DB().partyDefensivePlacement == "left" or (offensive and DB().partyDefensivePlacement == nil) then
						local columns = Layout()
						display.host:SetPoint("TOPLEFT", frame, "TOPLEFT", x - (columns * (BASE_SIZE + 2) - 2) - 6 / scale, y)
					elseif DB().partyDefensivePlacement == "outside" then
						display.host:SetPoint("TOPLEFT", frame, "TOPRIGHT", (x + 6 / scale), y)
					else
						local columns, rows = Layout()
						display.host:SetPoint("TOPLEFT", frame, "CENTER", x - (columns * (BASE_SIZE + 2) - 2) / 2,
							y + (rows * (BASE_SIZE + 2) - 2) / 2)
					end
					if display.filters ~= filters then
						display.container:SetAuraGroupCandidateFilters(group, { includeSpellIDs = filters })
						display.filters = filters
					end
					display.container:SetAuraGroupMaxFrameCount(group, Clamp(DB().partyDefensiveMaxIcons, 1, 12, 8))
					ApplyFlow(display.container)
					-- Anchor the native container's actual content to the chosen
					-- edge of our reserved grid; no restricted aura-count reads.
					local point = offensive and DB().partyDefensiveAlignment ~= "left" and "TOPRIGHT" or "TOPLEFT"
					display.container:ClearAllPoints(); display.container:SetPoint(point, display.host, point)
					display.host:Show()
					if samples and visible then Preview(display, samples)
					elseif display.preview then display.preview:Hide() end
				end
			end
			if display and display.container then
				if not offensive then UpdateCenter(frame, display, DB().partyDefensiveReplaceNative ~= false and (activeParty or editing) and visible) end
				if unit and display.unit ~= unit then display.container:SetUnit(unit); display.unit = unit end
				display.container:SetEnabled(eligible and visible and unit ~= nil)
			end
		end
	end
	for frame, display in pairs(frames) do
		if not found[frame] and display.container then
			UpdateCenter(frame, display, false)
			display.container:SetEnabled(false)
			if not combat and display.preview then display.preview:Hide() end
		end
	end
end
local function Queue()
	if not Feature._enabled or queued then return end
	queued = true
	C_Timer.After(0, function() queued = false; if Feature._enabled then Refresh() end end)
end
local function EditModeChanged()
	if not IsEditing() then
		for _, display in pairs(frames) do if display.preview then display.preview:SetAlpha(0) end end
	end
	Queue()
end
function Feature:RefreshSettings()
	filters = BuildFilters()
	if DB().enablePartyDefensives then self:Enable() else self:Disable() end
end
function Feature:Enable()
	if not self._enabled then
		self._enabled = true
		for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do driver:RegisterEvent(event) end
		if EventRegistry then
			EventRegistry:RegisterCallback("EditMode.Enter", EditModeChanged, self)
			EventRegistry:RegisterCallback("EditMode.Exit", EditModeChanged, self)
			self._editModeCallback = true
		end
	end
	filters = filters or BuildFilters()
	if not self._unitHook and type(CompactUnitFrame_SetUnit) == "function" then
		hooksecurefunc("CompactUnitFrame_SetUnit", function(frame) if Feature._enabled and targets[frame] then Queue() end end)
		self._unitHook = true
	end
	Queue()
end
function Feature:Disable()
	if not self._enabled and not self._pending then return end
	self._enabled = false; driver:UnregisterAllEvents()
	for frame, display in pairs(frames) do
		display.replaceCenter = false
		if display.preview then display.preview:SetAlpha(0) end
		if not InCombatLockdown() then RestoreCenter(frame, display) end
	end
	if self._editModeCallback then
		EventRegistry:UnregisterCallback("EditMode.Enter", self)
		EventRegistry:UnregisterCallback("EditMode.Exit", self)
		self._editModeCallback = nil
	end
	if InCombatLockdown() then self._pending = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	self._pending = nil
	for _, display in pairs(frames) do
		display.container:SetEnabled(false); display.host:Hide()
		if display.preview then display.preview:Hide() end
	end
end
driver:SetScript("OnEvent", function(_, event, name)
	if not Feature._enabled then if event == "PLAYER_REGEN_ENABLED" then Feature:Disable() end; return end
	if event == "ADDON_LOADED" then
		if Secret(name) or (name ~= "Blizzard_UnitFrame" and name ~= "Blizzard_CompactRaidFrames") then return end
		Feature:Enable()
	end
	if event == "PLAYER_REGEN_ENABLED" then Feature._pending = nil end
	Queue()
end)
Feature.displays = frames
if not offensive then
	function Feature:PrintCenterDiagnostics()
		local function Value(value) if Secret(value) then return "secret" end; return tostring(value) end
		NS.Print("Party center: enabled=" .. Value(self._enabled == true) .. ", replace=" .. Value(DB().partyDefensiveReplaceNative ~= false)
			.. ", inRaid=" .. Value(IsInRaid()) .. ", combat=" .. Value(InCombatLockdown()))
		for index = 1, 5 do
			local frame = _G["CompactPartyFrameMember" .. index]
			if frame and not (frame.IsForbidden and frame:IsForbidden()) then
				local display = frames[frame]
				NS.Print("Slot " .. index .. ": unit=" .. Value(frame.unit) .. ", display=" .. Value(display ~= nil)
					.. ", replace=" .. Value(display and display.replaceCenter) .. ", active=" .. Value(display and display.centerActive)
					.. ", native=" .. Value(frame:GetAttribute("show-big-defensive"))
					.. ", marker=" .. Value(frame:GetAttribute("update-settings")))
			end
		end
	end
end
end
NS.InitializePartyAuraFeature = InitializePartyAuraFeature
InitializePartyAuraFeature(Feature, false)
