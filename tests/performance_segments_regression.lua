local root = (arg[1] or '.') .. '/'
local timers, fpsReads, netReads, combat, sizeWrites = {}, 0, 0, false, 0
local fps, clock, homeMS, worldMS = 100, '23:07', 22, 33
local function Object()
	local o = { shown = true, scripts = {}, text = '' }
	function o:CreateFontString() return Object() end
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:SetFont(file, size, flags) self.font = { file, size, flags } end
	function o:SetWidth(value) self.width = value end
	function o:SetHeight(value) self.height = value end
	function o:SetJustifyH(value) self.justifyH = value end
	function o:SetText(text) assert(self.font, 'FontString:SetText(): Font not set'); self.text = text end
	function o:SetPoint(...) self.point = { ... } end
	function o:GetPoint() return unpack(self.point) end
	function o:SetSize(w, h) self.width, self.height = w, h; sizeWrites = sizeWrites + 1 end
	function o:GetStringWidth()
		local width = 0
		for character in self.text:gmatch('.') do width = width + (character == '1' and .25 or character == '8' and .6 or character == 'W' and .9 or .5) * self.font[2] end
		return width
	end
	function o:GetStringHeight() return self.font[2] end
	function o:SetShown(value) self.shown = value end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetTextColor(...) self.color = { ... } end
	for _, name in ipairs({ 'SetClampedToScreen', 'SetMovable', 'RegisterForDrag', 'SetWordWrap', 'SetJustifyV', 'EnableMouse',
		'ClearAllPoints', 'SetShadowOffset', 'SetAlpha', 'StartMoving', 'StopMovingOrSizing' }) do o[name] = function() end end
	function o:EnableMouse(value) self.mouse = value end
	return o
end
local db = { enablePerformanceMonitor = true, perfShowFPS = true, perfShowHomeMS = true, perfShowWorldMS = true, perfShowTime = true,
	perfFontSize = 18, perfUpdateInterval = .75, perfFontSizes = {}, perfPadding = 5, perfSegmentSpacing = 6,
	perfSegmentOrder = { 'world', 'fps', 'world', 'bad' } }
local ns = { DB = db, Features = {}, OnSettingChanged = function() end }
local env = setmetatable({
	CreateFrame = Object, UIParent = {}, TextStatusBarText = { GetFont = function() return 'native-font', 12, '' end },
	GetFramerate = function() fpsReads = fpsReads + 1; return fps end,
	GetNetStats = function() netReads = netReads + 1; return 0, 0, homeMS, worldMS end,
	date = function(format) assert(format == '%H:%M'); return clock end,
	UnitClass = function() return 'Rogue', 'ROGUE' end, RAID_CLASS_COLORS = { ROGUE = { r = 1, g = .8, b = .1 } },
	InCombatLockdown = function() return combat end,
	C_Timer = { NewTicker = function(interval, callback)
		local timer = { interval = interval, callback = callback }; timers[#timers + 1] = timer
		function timer:Cancel() self.cancelled = true end
		return timer
	end },
}, { __index = _G })
local loader = assert(loadfile(root .. 'Core/Performance.lua')); setfenv(loader, env); loader('BetterUI', ns)
local perf = ns.Features.Performance
perf:Disable(); assert(not perf.frame and #timers == 0)
perf:Enable()
assert(table.concat(perf.order, ',') == 'world,fps,home,time', 'Bad order/duplicates were not normalized')
assert(perf.labels.fps.text == '100fps' and perf.labels.home.text == 'H 22ms' and perf.labels.world.text == 'W 33ms' and perf.labels.time.text == '23:07')
assert(fpsReads == 1 and netReads == 1, 'Initial render duplicated sampling')
assert(perf.labels.fps.font[1] == 'native-font' and perf.labels.fps.font[2] == 18 and next(db.perfFontSizes) == nil,
	'Existing font face/legacy size were changed or migrated destructively')
local prior = sizeWrites; timers[1].callback(); assert(sizeWrites == prior, 'Unchanged samples relaid out the monitor')
local width, height, points = perf.frame.width, perf.frame.height, {}
for id, label in pairs(perf.labels) do
	if label.shown then points[id] = { label.point[4], label.point[5], perf.slotWidths[id] } end
	assert(label.justifyH == 'RIGHT', 'Segment lost native right-aligned text')
end
assert(perf.cells == nil, 'Per-character rendering was not removed')
for _, sample in ipairs({ { 99, 9, 9999, '11:11' }, { 100, 111, 88, '08:08' }, { 8, 99999, 1, '23:59' } }) do
	fps, homeMS, worldMS, clock = unpack(sample); timers[1].callback()
	assert(perf.frame.width == width and perf.frame.height == height and sizeWrites == prior,
		'Digit-count/glyph-width change moved the monitor or resized its segments')
	for id, point in pairs(points) do
		local label = perf.labels[id]
		assert(label.point[4] == point[1] and label.point[5] == point[2] and perf.slotWidths[id] == point[3], 'Metric update moved/resized a fixed segment')
		assert(label.point[1] == 'CENTER' and label.width <= perf.slotWidths[id], 'Text block is not centered inside its segment')
	end
end
fps, homeMS, worldMS, clock = 100, 22, 33, '23:07'; timers[1].callback()
perf:SetFontSize('fps', 24); assert(perf.labels.fps.font[2] == 24 and perf.labels.home.font[2] == 18 and #timers == 1)
perf:MoveSegment('time', -1); assert(perf.order[3] == 'time' and db.perfSegmentOrder[3] == 'time')
local first, second = perf.labels.world, perf.labels.fps
assert(first.point[4] == 5 + perf.segmentMetrics.world.withPrefix / 2
	and second.point[4] == 5 + perf.segmentMetrics.world.withPrefix + 6 + perf.segmentMetrics.fps.width / 2)
db.perfShowWorldMS = false; perf:RefreshSettings(); assert(perf.labels.home.text == '22ms' and not perf.labels.world.shown)
db.perfShowHomeMS, db.perfShowWorldMS = false, true; perf:RefreshSettings(); assert(perf.labels.world.text == '33ms')
db.perfVertical, db.perfPadding, db.perfSegmentSpacing = true, 0, 0; perf:RefreshSettings()
assert(perf.labels.world.point[1] == 'CENTER' and perf.labels.world.point[4] == perf.segmentMetrics.world.width / 2
	and perf.labels.world.point[5] == -perf.segmentMetrics.world.height / 2)
assert(perf.labels.fps.point[5] == -perf.segmentMetrics.world.height - perf.segmentMetrics.fps.height / 2,
	'Vertical layout ignored individual size/zero gap')
db.perfShowFPS, db.perfShowWorldMS = false, false; perf:RefreshSettings()
local fr, nr = fpsReads, netReads
clock = '00:00'; timers[1].callback()
assert(perf.labels.time.text == '00:00' and fpsReads == fr and netReads == nr, 'Clock-only monitoring polled disabled metrics')
combat = true; perf:SetFontSize('time', 30); perf:MoveSegment('time', 1)
assert(db.perfFontSizes.time == nil, 'Combat editor calls changed appearance')
combat = false; db.perfShowTime = false; perf:RefreshSettings()
assert(not perf._ticker and timers[1].cancelled, 'No-metric state kept sampling')
ns.AddonEditMode = {}; db.perfLocked = false; perf:RefreshSettings()
assert(not perf.frame.mouse and db.perfLocked == false, 'Gameplay drag input remains active after adopting Edit Mode')
db.enablePerformanceMonitor = false; perf:RefreshSettings(); assert(not perf.frame.shown)
print('PASS performance segments: native right-aligned whole strings, fixed segment bounds across digit changes, 24h clock, compact FPS/HW labels, order/sizes, native face, zero spacing/padding and selective sampling/cleanup')
