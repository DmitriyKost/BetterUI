-- The nearest native events get an independent presentation; the original view
-- retains only remaining Long events. Protected spell fields go to native sinks.
local _, NS = ...
local Feature = {}
NS.Features.BossUpcoming = Feature
local driver = CreateFrame("Frame")
local host, rows, queued, generation = nil, {}, false, 0
local layoutKey
local masks = setmetatable({}, { __mode = "k" })
local dividers = setmetatable({}, { __mode = "k" })
local viewDeactivated = false
local fonts = {}
local events = { "ENCOUNTER_TIMELINE_EVENT_ADDED", "ENCOUNTER_TIMELINE_EVENT_REMOVED",
	"ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED", "ENCOUNTER_TIMELINE_EVENT_TRACK_CHANGED",
	"ENCOUNTER_TIMELINE_LAYOUT_UPDATED", "ENCOUNTER_TIMELINE_STATE_UPDATED",
	"ENCOUNTER_TIMELINE_VIEW_ACTIVATED", "ENCOUNTER_TIMELINE_VIEW_DEACTIVATED",
	"PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }
local function DB() return NS.DB or BetterUIDB or {} end
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Number(value) value = Public(value); return type(value) == "number" and value == value and math.abs(value) < math.huge and value end
local function Setting(key, fallback, minimum, maximum)
	return math.max(minimum, math.min(maximum, Number(DB()[key]) or fallback))
end
local function Count() return math.floor(Setting("bossUpcomingCount", 3, 1, 6)) end
local function Editing() return NS.AddonEditMode and NS.AddonEditMode:IsEditing("bossUpcoming") end
local function View() return _G.EncounterTimeline and EncounterTimeline.TimerView end
local function Available()
	return C_EncounterTimeline and C_EncounterTimeline.GetSortedEventList and C_EncounterTimeline.GetEventTimer
		and C_EncounterTimeline.GetEventTrack and C_EncounterTimeline.IsFeatureEnabled
end
local function Font(height)
	if fonts[height] then return fonts[height] end
	local base = SystemFont_NamePlateCastBar
	if not base or not base.GetFontObjectForAlphabet or not CreateFontFamily then return base or GameFontHighlightSmall end
	local members = {}
	for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
		local member = base:GetFontObjectForAlphabet(alphabet)
		if member then
			local file = Public(member:GetFont())
			if type(file) == "string" then members[#members + 1] = { alphabet = alphabet, file = file, height = height, flags = "OUTLINE" } end
		end
	end
	if #members == 0 then return base end
	fonts[height] = CreateFontFamily("BetterUIBossUpcomingFont" .. height, members)
	return fonts[height]
end
local function SetMasked(region, hidden)
	if not region or region.IsForbidden and region:IsForbidden() then return end
	local state = masks[region]
	if not state then
		if not hidden then return end
		state = { alpha = Number(region:GetAlpha()) or 1 }
		masks[region] = state
		hooksecurefunc(region, "SetAlpha", function(_, value)
			if not state.hidden or state.setting then return end
			state.alpha = Number(value) or state.alpha
			state.setting = true; region:SetAlpha(0); state.setting = false
		end)
	end
	if state.hidden == hidden then return end
	state.hidden = hidden
	if hidden then state.alpha = Number(region:GetAlpha()) or state.alpha end
	state.setting = true; region:SetAlpha(hidden and 0 or state.alpha); state.setting = false
end
local function RestoreNative()
	for region in pairs(masks) do SetMasked(region, false) end
end
local function MaskDivider(region, hidden)
	if not region or region.IsForbidden and region:IsForbidden() then return end
	local state = dividers[region]
	if not state then
		if not hidden then return end
		state = { shown = region:IsShown() }; dividers[region] = state
		local function Requested(shown)
			if not state.hidden or state.setting then return end
			state.shown = shown
			state.setting = true; region:Hide(); state.setting = false
		end
		hooksecurefunc(region, "Show", function() Requested(true) end)
		hooksecurefunc(region, "SetShown", function(_, shown) if type(Public(shown)) == "boolean" then Requested(shown) end end)
		hooksecurefunc(region, "Hide", function() if state.hidden and not state.setting then state.shown = false end end)
		-- AnimateHide may return early because our cosmetic Hide already hid
		-- the line. Still remember the native intent for eventual restoration.
		if region.AnimateHide then hooksecurefunc(region, "AnimateHide", function() Requested(false) end) end
	end
	if state.hidden == hidden then return end
	if hidden then state.shown = region:IsShown() end
	state.hidden, state.setting = hidden, true
	region:SetShown(not hidden and state.shown)
	state.setting = false
end
local function ClearRows()
	for _, row in ipairs(rows) do
		row.timer = nil; row:Hide(); row:SetMinMaxValues(0, 0)
	end
	if host then host:SetScript("OnUpdate", nil) end
end
local function Create()
	if host then return true end
	if InCombatLockdown() then return false end
	host = CreateFrame("Frame", "BetterUIBossUpcoming", UIParent)
	host:Hide(); host:SetClampedToScreen(true); host:SetMovable(true)
	for index = 1, 6 do
		local row = CreateFrame("StatusBar", nil, host)
		row:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		local bg = row:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(); bg:SetColorTexture(.12, .12, .12, .9)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.name = row:CreateFontString(nil, "OVERLAY")
		row.time = row:CreateFontString(nil, "OVERLAY")
		row.time:SetWidth(44)
		row.edges = {}
		for index = 1, 4 do
			local edge = row:CreateTexture(nil, "OVERLAY", nil, 7)
			edge:SetColorTexture(0, 0, 0, 1)
			row.edges[index] = edge
		end
		rows[index] = row
	end
	return true
end
function Feature:RestorePosition()
	if not host or InCombatLockdown() then return end
	local p = DB().bossUpcomingPosition
	host:ClearAllPoints(); host:SetPoint("CENTER", UIParent, "CENTER",
		type(p) == "table" and Number(p.x) or 330, type(p) == "table" and Number(p.y) or 100)
end
function Feature:SavePosition()
	if not host or InCombatLockdown() then return end
	local x, y = host:GetCenter(); local a, b = UIParent:GetCenter()
	if Number(x) and Number(y) and Number(a) and Number(b) then DB().bossUpcomingPosition = { x = x - a, y = y - b } end
end
function Feature:ResetPosition() DB().bossUpcomingPosition = nil; self:RestorePosition() end
function Feature:GetHoverFrame() return host end
function Feature:ClearEditModePreview() if host then ClearRows(); host:Hide() end end
local function Layout()
	if InCombatLockdown() then return end
	local width, height = Setting("bossUpcomingWidth", 260, 160, 500), Setting("bossUpcomingHeight", 20, 14, 36)
	local count = Count()
	local size = Setting("bossUpcomingFontSize", 12, 8, 24)
	local view = View()
	local flipped = view and view.ShouldFlipHorizontally and Public(view:ShouldFlipHorizontally()) == true or false
	local scale = Number(host:GetEffectiveScale()) or 1
	local key = width .. ":" .. height .. ":" .. count .. ":" .. size .. ":" .. tostring(flipped) .. ":" .. scale
	if key == layoutKey then return end
	layoutKey = key
	local iconSize = height * 34 / 26 -- Native icon-to-bar ratio.
	local pitch = math.max(height, iconSize) + 6
	host:SetSize(width + iconSize + 4, count * pitch - 6)
	for index, row in ipairs(rows) do
		row:ClearAllPoints(); row:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", flipped and 0 or iconSize + 4, (index - 1) * pitch + (iconSize - height) / 2)
		row:SetSize(width, height); row.icon:SetSize(iconSize, iconSize)
		row.icon:ClearAllPoints(); row.icon:SetPoint(flipped and "LEFT" or "RIGHT", row, flipped and "RIGHT" or "LEFT", flipped and 4 or -4, 0)
		row:SetFillStyle(flipped and Enum.StatusBarFillStyle.Reverse or Enum.StatusBarFillStyle.Standard)
		local font = Font(size)
		row.name:SetFontObject(font); row.time:SetFontObject(font)
		-- FontObject assignment can reset formatting. Reassert it afterwards;
		-- constrain vertically as well as disabling wrap, like the native label.
		row.name:SetWordWrap(false); row.time:SetWordWrap(false)
		row.name:SetJustifyV("MIDDLE"); row.time:SetJustifyV("MIDDLE")
		row.name:SetJustifyH(flipped and "RIGHT" or "LEFT"); row.time:SetJustifyH("LEFT")
		row.name:ClearAllPoints(); row.time:ClearAllPoints()
		row.time:SetPoint(flipped and "LEFT" or "RIGHT", row, flipped and "LEFT" or "RIGHT", flipped and 5 or -5, 0)
		row.name:SetPoint("TOP", row, "TOP"); row.name:SetPoint("BOTTOM", row, "BOTTOM")
		row.name:SetPoint("LEFT", flipped and row.time or row, flipped and "RIGHT" or "LEFT", flipped and 10 or 5, 0)
		row.name:SetPoint("RIGHT", flipped and row or row.time, flipped and "RIGHT" or "LEFT", flipped and -5 or -10, 0)
		row.name:SetShadowOffset(0, 0); row.time:SetShadowOffset(0, 0)
		row:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\Buttons\\WHITE8X8") or "Interface\\Buttons\\WHITE8X8")
		NS.Features.BossAbilities:LayoutBarBorder(row, row)
	end
	Feature:RestorePosition()
end
local function UpdateTime(row, remaining)
	local value = Number(remaining)
	if value and value <= 0 then row.time:SetText("")
	elseif value and value >= 1 then
		if EncounterTimelineSecondsFormatter then row.time:SetText(EncounterTimelineSecondsFormatter:Format(value))
		else row.time:SetFormattedText("%.0fs", value) end
	else row.time:SetFormattedText("%.1f", remaining) end
end
local function Color(row)
	local feature = NS.Features.BossAbilities
	if feature then row:SetStatusBarColor(feature:GetBarColor()) else row:SetStatusBarColor(.70, .18, .16) end
end
function Feature:Refresh()
	if not self._enabled or not Create() then return end
	Layout(); ClearRows()
	local view = View()
	-- Hide only the cosmetic Line, never its view or native layout lifecycle.
	-- Neither frame nor vertex alpha reliably suppresses its animated output.
	MaskDivider(view and view.TrackDivider, true)
	local count = Count()
	if Editing() then
		RestoreNative()
		for index = 1, count do
			local row = rows[index]; Color(row)
			row:SetMinMaxValues(0, 15); row:SetValue(math.min(15, index * 4))
			row.name:SetText("Upcoming ability " .. index); UpdateTime(row, index * 4)
			row.icon:SetTexture(136116); row:Show()
		end
		host:Show(); return
	end
	if viewDeactivated or not Available() or not C_EncounterTimeline.IsFeatureEnabled() or not view or not view:IsShown() then
		host:Hide(); return
	end
	local ids = C_EncounterTimeline.GetSortedEventList(nil, nil, true, true)
	local long, selected, used = {}, {}, 0
	for _, id in ipairs(ids) do
		long[id] = Public(C_EncounterTimeline.GetEventTrack(id)) == Enum.EncounterTimelineTrack.Long
		if used < count then
			local info, timer = C_EncounterTimeline.GetEventInfo(id), C_EncounterTimeline.GetEventTimer(id)
			if info and timer then
				used = used + 1
				selected[id] = true
				local row = rows[used]; row.timer = timer
				row.name:SetText(info.spellName); row.icon:SetTexture(info.iconFileID)
				Color(row)
				row:SetTimerDuration(timer, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
				UpdateTime(row, timer:GetRemainingDuration()); row:Show()
			end
		end
	end
	-- Change presentation only. Native instances, sorting, anchors, countdowns,
	-- sounds and finish animations continue to run in their original owners.
	for frame in view:EnumerateEventFrames() do
		if not (frame.IsForbidden and frame:IsForbidden()) then
			local id = Public(frame:GetEventID())
			-- Terminal/removed events disappear from the API list before their
			-- native outro frames disappear. Keep that identity's existing mask
			-- until reuse; never reveal it merely because the live list emptied.
			if long[id] ~= nil then SetMasked(frame, used > 0 and (selected[id] == true or long[id] == false)) end
		end
	end
	host:SetShown(used > 0)
	if used > 0 then
		host:SetScript("OnUpdate", function()
			for _, row in ipairs(rows) do if row.timer then UpdateTime(row, row.timer:GetRemainingDuration()) end end
		end)
	end
end
local function Queue()
	if queued or not Feature._enabled then return end
	queued = true
	local token = generation
	C_Timer.After(0, function() if token ~= generation then return end; queued = false; Feature:Refresh() end)
end
function Feature:Enable()
	if not self._enabled then
		self._enabled = true; viewDeactivated = false
		for _, event in ipairs(events) do driver:RegisterEvent(event) end
		EventRegistry:RegisterCallback("EncounterTimeline.OnEventFrameAcquired", function(_, view)
			if view ~= View() then return end
			-- Initialization is complete, but the native intro has not played.
			-- Reclassify pooled identities synchronously before they can show.
			self:Refresh(); Queue()
		end, self)
		EventRegistry:RegisterCallback("EncounterTimeline.OnViewSizeChanged", Queue, self)
		-- The release callback runs BEFORE pool Reset/Hide. Leave masks intact
		-- through that interval; acquisition owns their next identity decision.
		EventRegistry:RegisterCallback("EncounterTimeline.OnEventFrameReleased", function(_, view) if view == View() then Queue() end end, self)
	end
	self:Refresh()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; generation = generation + 1; queued = false
	driver:UnregisterAllEvents(); EventRegistry:UnregisterCallback("EncounterTimeline.OnEventFrameAcquired", self)
	EventRegistry:UnregisterCallback("EncounterTimeline.OnEventFrameReleased", self)
	EventRegistry:UnregisterCallback("EncounterTimeline.OnViewSizeChanged", self)
	RestoreNative(); ClearRows(); if host then host:Hide() end
	for region in pairs(dividers) do MaskDivider(region, false) end
end
function Feature:RefreshSettings()
	layoutKey = nil
	if DB().enableBossAbilities and DB().bossAbilitiesSeparateUpcoming then self:Enable() else self:Disable() end
	if NS.AddonEditMode then NS.AddonEditMode:RefreshEntries() end
end
driver:SetScript("OnEvent", function(_, event, viewType)
	if event == "ENCOUNTER_TIMELINE_VIEW_DEACTIVATED" or event == "ENCOUNTER_TIMELINE_VIEW_ACTIVATED" then
		local view = View()
		if viewType and view and view.GetViewType and Public(viewType) ~= Public(view:GetViewType()) then return end
		viewDeactivated = event == "ENCOUNTER_TIMELINE_VIEW_DEACTIVATED"
		if viewDeactivated then
			generation = generation + 1; queued = false
			ClearRows(); if host then host:Hide() end
			return
		end
	end
	if event == "ENCOUNTER_TIMELINE_EVENT_REMOVED" or event == "ENCOUNTER_TIMELINE_EVENT_STATE_CHANGED" then Feature:Refresh() end
	Queue()
end)
