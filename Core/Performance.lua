-- Temporary callback-level CDM audit. No wrappers or timer exist until requested.
local function InstallCallbackAudit(NS)
	local session
	local function Stop(quiet)
		local capture = session
		if not capture then return end
		session = nil
		if capture.timer then capture.timer:Cancel() end
		for _, entry in ipairs(capture.entries) do
			if entry.probe.get() == entry.wrapper then entry.probe.set(entry.original) end
		end
		local seconds = math.max(.001, GetTime() - capture.started)
		if quiet then return end
		table.sort(capture.entries, function(a, b) return a.selfTime > b.selfTime end)
		NS.Print(string.format("Callback capture %.1fs (temporary instrumentation; self time excludes measured child callbacks):", seconds))
		for _, entry in ipairs(capture.entries) do
			if entry.calls > 0 then
				NS.Print(string.format("%s: %.1f calls/s; self %.3f ms/s; inclusive %.3f ms/s; max %.3f ms",
					entry.probe.name, entry.calls / seconds, entry.selfTime / seconds, entry.total / seconds, entry.peak))
			end
		end
		NS.Print("Capture stopped; original callbacks restored. This covers registered Lua paths, not all native rendering or addon work.")
	end
	local function Start(seconds)
		if type(debugprofilestop) ~= "function" or not NS.PerformanceProbes then NS.Print("Callback timing is unavailable."); return end
		Stop(true)
		local capture = { started = GetTime(), entries = {}, stack = {} }
		session = capture
		local probes = {}
		for _, probe in ipairs(NS.PerformanceProbes) do probes[#probes + 1] = probe end
		for _, provider in ipairs(NS.PerformanceProbeProviders or {}) do
			for _, probe in ipairs(provider()) do probes[#probes + 1] = probe end
		end
		for _, probe in ipairs(probes) do
			local fn = probe.get()
			if type(fn) == "function" then
				local entry = { probe = probe, original = fn, calls = 0, total = 0, selfTime = 0, peak = 0 }
				entry.wrapper = function(...)
					if session ~= capture then return fn(...) end
					local stack = capture.stack
					local depth = #stack + 1; stack[depth] = 0
					local started = debugprofilestop()
					-- Registered targets are void callbacks. Rethrow failures after
					-- bookkeeping; never treat pcall as a secret-value workaround.
					local ok, failure = pcall(fn, ...)
					local elapsed = math.max(0, debugprofilestop() - started)
					local children = stack[depth]; stack[depth] = nil
					if depth > 1 then stack[depth - 1] = stack[depth - 1] + elapsed end
					entry.calls, entry.total = entry.calls + 1, entry.total + elapsed
					entry.selfTime = entry.selfTime + math.max(0, elapsed - children)
					entry.peak = math.max(entry.peak, elapsed)
					if not ok then error(failure, 0) end
				end
				capture.entries[#capture.entries + 1] = entry; probe.set(entry.wrapper)
			end
		end
		capture.timer = C_Timer.NewTimer(seconds, function() if session == capture then Stop() end end)
		NS.Print("Callback capture started for " .. seconds .. "s. Stay in the city without opening settings; results print automatically.")
	end
	_G.SLASH_BETTERUICDMPERF1 = "/buicdmperf"
	SlashCmdList.BETTERUICDMPERF = function(message)
		message = (message or ""):lower():match("^%s*(.-)%s*$")
		if message == "stop" then Stop(); return end
		local seconds = message == "" and 30 or tonumber(message)
		if not seconds or seconds ~= seconds or seconds < 5 or seconds > 120 or seconds % 1 ~= 0 then
			NS.Print("Usage: /buicdmperf [5-120 seconds], or /buicdmperf stop"); return
		end
		Start(seconds)
	end
end

local _, NS = ...
if SlashCmdList then InstallCallbackAudit(NS) end
local Feature = {}
NS.Features.Performance = Feature
local segments = {
	{ id = "fps", key = "perfShowFPS", name = "FPS" },
	{ id = "home", key = "perfShowHomeMS", name = "Home latency" },
	{ id = "world", key = "perfShowWorldMS", name = "World latency" },
	{ id = "time", key = "perfShowTime", name = "Local time (24-hour)" },
}
local byID = {}; for _, segment in ipairs(segments) do byID[segment.id] = segment end
local function DB() return NS.DB or BetterUIDB or {} end
local function Bounded(value, fallback, low, high)
	value = tonumber(value)
	if not value or value ~= value or value == math.huge or value == -math.huge then return fallback end
	return math.max(low, math.min(high, value))
end
function Feature:GetSegments() return segments end
function Feature:GetOrder()
	local result, seen = {}, {}
	for _, id in ipairs(type(DB().perfSegmentOrder) == "table" and DB().perfSegmentOrder or {}) do
		if byID[id] and not seen[id] then result[#result + 1] = id; seen[id] = true end
	end
	for _, segment in ipairs(segments) do if not seen[segment.id] then result[#result + 1] = segment.id end end
	return result
end
function Feature:GetFontSize(id)
	local sizes = DB().perfFontSizes
	local fallback = Bounded(DB().perfFontSize, 12, 8, 32)
	return math.floor(Bounded(type(sizes) == "table" and sizes[id], fallback, 8, 32) + .5)
end
function Feature:SetFontSize(id, value)
	if InCombatLockdown() or not byID[id] then return end
	local db = DB(); if type(db.perfFontSizes) ~= "table" then db.perfFontSizes = {} end
	db.perfFontSizes[id] = math.floor(Bounded(value, self:GetFontSize(id), 8, 32) + .5)
	self:RefreshSettings()
end
function Feature:MoveSegment(id, delta)
	if InCombatLockdown() then return end
	local order = self:GetOrder()
	for index, key in ipairs(order) do if key == id then
		local destination = index + delta
		if destination < 1 or destination > #order then return end
		order[index], order[destination] = order[destination], order[index]
		DB().perfSegmentOrder = order; self:RefreshSettings(); return
	end end
end
function Feature:HasAnyMetricEnabled(db)
	for _, segment in ipairs(segments) do if db[segment.key] then return true end end
	return false
end
function Feature:ComputeInterval(db) return Bounded(db.perfUpdateInterval, .5, .25, 2) end
function Feature:SavePosition()
	if not self.frame then return end
	local point, _, relativePoint, x, y = self.frame:GetPoint(1)
	local db = DB(); db.perfPoint, db.perfRelPoint, db.perfX, db.perfY = point, relativePoint, x, y
end
function Feature:RestorePosition()
	if not self.frame then return end
	local db = DB(); self.frame:ClearAllPoints()
	if db.perfPoint and db.perfRelPoint and db.perfX and db.perfY then self.frame:SetPoint(db.perfPoint, UIParent, db.perfRelPoint, db.perfX, db.perfY)
	else self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 200) end
end
function Feature:ResetPosition()
	local db = DB(); db.perfPoint, db.perfRelPoint, db.perfX, db.perfY = nil, nil, nil, nil; self:RestorePosition()
end
function Feature:CreateFrame()
	if self.frame then return end
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetClampedToScreen(true); frame:SetMovable(true); frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function() if not InCombatLockdown() then frame:StartMoving() end end)
	frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); if not InCombatLockdown() then self:SavePosition() end end)
	self.labels, self.values, self.segmentMetrics = {}, {}, {}
	for _, segment in ipairs(segments) do
		local text = frame:CreateFontString(nil, "OVERLAY"); text:SetJustifyH("RIGHT"); text:SetJustifyV("MIDDLE"); text:SetWordWrap(false)
		self.labels[segment.id] = text
	end
	self.measure = frame:CreateFontString(nil, "OVERLAY"); self.measure:Hide()
	self.empty = frame:CreateFontString(nil, "OVERLAY"); self.empty:SetPoint("CENTER", frame, "CENTER")
	self.frame = frame
	self:ApplyFont()
	self.empty:SetText("No segments enabled")
	self:RestorePosition()
end
function Feature:ApplyFont()
	local file = TextStatusBarText:GetFont() -- same native face as before
	for id, text in pairs(self.labels) do
		text:SetFont(file, self:GetFontSize(id), "OUTLINE")
		text:SetShadowOffset(0, 0)
		-- Reserve a stable segment box, but let the native renderer draw the
		-- complete string with its original kerning and proportional spacing.
		local measure = self.measure; measure:SetFont(file, self:GetFontSize(id), "OUTLINE")
		local digit, widest = "8", 0
		for character in ("0123456789"):gmatch(".") do
			measure:SetText(character); local width = measure:GetStringWidth()
			if width > widest then digit, widest = character, width end
		end
		local sample = id == "fps" and (digit:rep(5) .. "fps") or id == "time" and (digit:rep(2) .. ":" .. digit:rep(2)) or (digit:rep(6) .. "ms")
		measure:SetText(sample)
		local metric = { width = math.ceil(measure:GetStringWidth()) + 2, height = math.ceil(measure:GetStringHeight()) }
		measure:SetText("H " .. sample); metric.withPrefix = math.ceil(measure:GetStringWidth()) + 2
		measure:SetText("W " .. sample); metric.withPrefix = math.max(metric.withPrefix, math.ceil(measure:GetStringWidth()) + 2)
		self.segmentMetrics[id] = metric
	end
	self.empty:SetFont(file, self:GetFontSize("fps"), "OUTLINE")
end
function Feature:ApplyColor()
	local db, r, g, b = DB(), 1, 1, 1
	if db.perfUseClassColor then
		local _, class = UnitClass("player"); local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
		if color then r, g, b = color.r, color.g, color.b end
	end
	for _, text in pairs(self.labels) do text:SetTextColor(r, g, b) end
	self.empty:SetTextColor(r, g, b)
end
function Feature:FitSegmentText(id)
	local text = self.labels[id]
	local slotWidth = self.slotWidths and self.slotWidths[id]
	if not slotWidth then return end
	local width = text.GetUnboundedStringWidth and text:GetUnboundedStringWidth() or text:GetStringWidth()
	text:SetWidth(math.min(slotWidth, math.ceil(width) + 2))
end
function Feature:LayoutSegments()
	local db, frame = DB(), self.frame
	local gap = Bounded(db.perfSegmentSpacing, 8, 0, 40)
	local inset = Bounded(db.perfPadding, 2, 0, 24)
	local width, height, count = 0, 0, 0
	self.slotWidths = {}
	for _, id in ipairs(self.order) do
		local text, show = self.labels[id], db[byID[id].key] == true
		text:SetShown(show)
		if show then
			local metric = self.segmentMetrics[id]
			local both = (id == "home" or id == "world") and db.perfShowHomeMS and db.perfShowWorldMS
			local w, h = both and metric.withPrefix or metric.width, metric.height
			text:ClearAllPoints()
			self.slotWidths[id] = w
			text:SetHeight(h)
			if db.perfVertical then
				if count > 0 then height = height + gap end
				text:SetPoint("CENTER", frame, "TOPLEFT", inset + w / 2, -inset - height - h / 2)
				height, width = height + h, math.max(width, w)
			else
				if count > 0 then width = width + gap end
				text:SetPoint("CENTER", frame, "LEFT", inset + width + w / 2, 0)
				width, height = width + w, math.max(height, h)
			end
			self:FitSegmentText(id)
			count = count + 1
		end
	end
	self.empty:SetShown(count == 0)
	if count == 0 then width, height = self.empty:GetStringWidth(), self.empty:GetStringHeight() end
	frame:SetSize(math.max(20, width + inset * 2), math.max(12, height + inset * 2))
end
function Feature:UpdateText(forceLayout)
	if not self.frame then return end
	local db = DB()
	local function Set(id, text)
		if self.values[id] ~= text then
			self.values[id] = text; self.labels[id]:SetText(text)
			if not forceLayout then self:FitSegmentText(id) end
		end
	end
	if db.perfShowFPS then Set("fps", math.floor(GetFramerate() + .5) .. "fps") end
	if db.perfShowHomeMS or db.perfShowWorldMS then
		local _, _, home, world = GetNetStats()
		local both = db.perfShowHomeMS and db.perfShowWorldMS
		if db.perfShowHomeMS then Set("home", (both and "H " or "") .. (home or 0) .. "ms") end
		if db.perfShowWorldMS then Set("world", (both and "W " or "") .. (world or 0) .. "ms") end
	end
	if db.perfShowTime then Set("time", date and date("%H:%M") or "--:--") end
	if forceLayout then self:LayoutSegments() end
end
function Feature:StopUpdating()
	if self._ticker then self._ticker:Cancel(); self._ticker = nil end
end
function Feature:ApplyFromDB()
	if not self.frame then return end
	local db = DB()
	if not db.enablePerformanceMonitor then self:StopUpdating(); self.frame:Hide(); return end
	self.order = self:GetOrder(); self:ApplyFont(); self:ApplyColor()
	self.frame:EnableMouse(not NS.AddonEditMode and not db.perfLocked); self.frame:Show(); self:UpdateText(true)
	if not self:HasAnyMetricEnabled(db) then self:StopUpdating(); return end
	local interval = self:ComputeInterval(db)
	if self._ticker and interval ~= self.updateInterval then self:StopUpdating() end
	if not self._ticker then
		self.updateInterval = interval
		self._ticker = C_Timer.NewTicker(interval, function()
			if DB().enablePerformanceMonitor and self:HasAnyMetricEnabled(DB()) then self:UpdateText() end
		end)
	end
end
function Feature:Enable()
	self:CreateFrame(); self:ApplyFromDB()
	if not self._hooked and NS.OnSettingChanged then
		self._hooked = true; NS.OnSettingChanged(function() self:ApplyFromDB() end)
	end
end
function Feature:Disable() self:StopUpdating(); if self.frame then self.frame:Hide() end end
function Feature:RefreshSettings() if DB().enablePerformanceMonitor then self:Enable() else self:Disable() end end
