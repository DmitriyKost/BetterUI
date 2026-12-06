local root = (arg[1] or '.') .. '/'
local objects, callbacks, subscriptions = {}, {}, {}
local combat, editing, available = false, false, true
local secret = setmetatable({ secret = true }, { __tostring = function() error('Inspected secret spell data') end,
	__lt = function() error('Compared secret data') end, __add = function() error('Secret arithmetic') end })
local function Object(parent)
	local o = { parent = parent, shown = false, alpha = .8, scripts = {}, events = {}, x = 100, y = 100 }
	objects[#objects + 1] = o
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(value) self.shown = value end
	function o:IsShown() return self.shown end
	function o:IsForbidden() return false end
	function o:SetScript(key, value) self.scripts[key] = value end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetAlpha(alpha) self.alpha = alpha end
	function o:GetAlpha() return self.alpha end
	function o:GetVertexColor() return unpack(self.vertex or { .5, .5, .5, 1 }) end
	function o:SetVertexColor(...) self.vertex = { ... } end
	function o:SetPoint(...) self.point = { ... } end
	function o:ClearAllPoints() self.point = nil end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetWidth(w) self.width = w end
	function o:SetHeight(h) self.height = h end
	function o:GetCenter() return self.x, self.y end
	function o:GetEffectiveScale() return self.effectiveScale or self.parent and self.parent:GetEffectiveScale() or .75 end
	function o:SetClampedToScreen() end
	function o:SetMovable() end
	function o:SetAllPoints() end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetStatusBarColor(...) self.color = { ... } end
	function o:SetStatusBarTexture(texture) self.texture = texture end
	function o:SetTexture(texture) self.texture = texture end
	function o:SetFontObject(font) self.font, self.horizontal = font, 'CENTER' end
	function o:SetShadowOffset() end
	function o:SetJustifyH(value) self.horizontal = value end
	function o:SetJustifyV(value) self.vertical = value end
	function o:SetWordWrap(value) self.wrap = value end
	function o:SetFillStyle(value) self.fillStyle = value end
	function o:SetText(text) assert(self.font, 'Text before font setup'); self.text = text end
	function o:SetFormattedText(format, value) assert(format == '%.1f' or format == '%.0fs'); self.formatted = value; self.format = format end
	function o:SetMinMaxValues(a, b) self.range, self.timer = { a, b }, nil end
	function o:SetValue(value) self.value = value end
	function o:SetTimerDuration(timer) self.timer = timer end
	function o:CreateTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	return o
end
local ui = Object()
local native = Object(); native.shown = true; native.TrackDivider = Object()
function native.TrackDivider:AnimateHide() if not self:IsShown() then return end; self:Hide() end
local flipped = true
function native:ShouldFlipHorizontally() return flipped end
function native:GetViewType() return 1 end
local frames, timeline, ordered = {}, {}, {}
function native:EnumerateEventFrames()
	local i = 0; return function() i = i + 1; return frames[i] end
end
local api = {
	IsFeatureEnabled = function() return available end,
	GetSortedEventList = function(_, _, terminal, hidden) assert(terminal and hidden); return ordered end,
	GetEventTrack = function(id) assert(timeline[id], 'Queried removed event'); return timeline[id].track end,
	GetEventInfo = function(id) return timeline[id].info end,
	GetEventTimer = function(id) return timeline[id].timer end,
	GetEventTimeRemaining = function() error('Queried raw time instead of native timer') end,
}
local ns = { Features = {}, DB = { enableBossAbilities = true, bossAbilitiesSeparateUpcoming = true },
	AddonEditMode = { IsEditing = function(_, id) assert(id == 'bossUpcoming'); return editing end, RefreshEntries = function() end } }
ns.Features.BossAbilities = { GetBarColor = function() return .7, .18, .16 end }
local env = setmetatable({ UIParent = ui, C_EncounterTimeline = api, EncounterTimeline = { TimerView = native },
	Enum = { EncounterTimelineTrack = { Short = 1, Long = 2, Queued = 0 }, StatusBarInterpolation = { Immediate = 0 }, StatusBarTimerDirection = { RemainingTime = 1 }, StatusBarFillStyle = { Standard = 0, Reverse = 1 } },
	PixelUtil = { GetPixelToUIUnitFactor = function() return 1 end },
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	SystemFont_NamePlateCastBar = {}, C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
	CreateFrame = function(_, _, parent) return Object(parent) end,
	EventRegistry = { RegisterCallback = function(_, name, fn, owner) subscriptions[name] = { fn, owner } end,
		UnregisterCallback = function(_, name) subscriptions[name] = nil end },
	hooksecurefunc = function(region, method, fn)
		local original = region[method]; region[method] = function(self, ...) original(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local borderFile = assert(io.open(root .. 'Modules/Combat/BossAbilities.lua')); local borderSource = borderFile:read('*a'); borderFile:close()
local first = assert(borderSource:find('local function GetPixelSize', 1, true))
local last = assert(borderSource:find('local function EnsureCustomRegions', first, true))
local borders = assert(loadstring('local Feature, BORDER_PIXELS = ..., 2\n' .. borderSource:sub(first, last - 1)))
setfenv(borders, env); borders(ns.Features.BossAbilities)
local function Drain()
	local queue = callbacks; callbacks = {}; for _, fn in ipairs(queue) do fn() end
end
local function Notify(event, ...)
	local driver = objects[4]
	driver.scripts.OnEvent(driver, event, ...); Drain()
end
local function Add(id, track)
	local timer = { GetRemainingDuration = function() return secret end }
	timeline[id] = { track = track, timer = timer, info = { spellName = secret, iconFileID = secret } }
	ordered[#ordered + 1] = id
	local frame = Object(native); frame.id = id; function frame:GetEventID() return self.id end
	frame.SetPoint = function() error('Reanchored a native event') end
	frames[#frames + 1] = frame; return frame
end
local loader = assert(loadfile(root .. 'Modules/Combat/BossUpcoming.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.BossUpcoming
local before = #objects; feature:Disable()
assert(#objects == before and not next(subscriptions), 'Disabled startup creates displays/hooks')
local short = Add(1, 1)
local long1, long2, long3, long4 = Add(2, 2), Add(3, 2), Add(4, 2), Add(5, 2)
feature:Enable()
local host = feature:GetHoverFrame()
assert(host and host.shown and short.alpha == 0 and long1.alpha == 0 and long2.alpha == 0 and long3.alpha == .8 and long4.alpha == .8,
	'Original list is not remaining Long-only, or duplicates a selected event')
native.TrackDivider:Show(); native.TrackDivider:SetAlpha(1) -- native animation commits final alpha
assert(not native.TrackDivider:IsShown(), 'Animated native divider remains shown during the split')
native.TrackDivider:SetShown(true)
assert(not native.TrackDivider:IsShown(), 'Native SetShown bypassed divider suppression')
local bars = {}; for _, obj in ipairs(objects) do if obj.parent == host then bars[#bars + 1] = obj end end
assert(#bars == 6 and bars[1].timer == timeline[1].timer and bars[3].timer == timeline[3].timer)
assert(bars[1].point[1] == 'BOTTOMLEFT' and bars[1].point[3] == 'BOTTOMLEFT' and bars[2].point[5] > bars[1].point[5],
	'Nearest cast is not bottom-anchored with later casts above it')
assert(bars[1].name.wrap == false and bars[1].name.horizontal == 'RIGHT' and bars[1].name.vertical == 'MIDDLE'
	and bars[1].time.point[1] == 'LEFT' and bars[1].icon.point[1] == 'LEFT' and bars[1].fillStyle == 1,
	'Labels wrap or independent rows ignore native flipped layout')
assert(math.abs(bars[1].edges[1].height * bars[1]:GetEffectiveScale() - 2) < .0001,
	'Independent borders differ from the native skin physical thickness')
host.effectiveScale = 1.5; feature:Refresh()
assert(math.abs(bars[1].edges[1].height * bars[1]:GetEffectiveScale() - 2) < .0001, 'Border thickness changed with scale')
flipped = false; feature:Refresh()
assert(bars[1].name.horizontal == 'LEFT' and bars[1].time.point[1] == 'RIGHT' and bars[1].icon.point[1] == 'RIGHT' and bars[1].fillStyle == 0)
host.scripts.OnUpdate(); assert(bars[1].time.formatted == secret and bars[1].name.text == secret and bars[1].icon.texture == secret)
long1:SetAlpha(.6); assert(long1.alpha == 0, 'Native animation revealed a relocated Long timer')
-- Crossing 15s does not eject a nearest event. Completion promotes the next one.
timeline[2].track = 1; Notify('ENCOUNTER_TIMELINE_EVENT_TRACK_CHANGED', 2)
assert(long1.alpha == 0 and bars[1].timer == timeline[1].timer and bars[3].timer == timeline[3].timer)
timeline[1], ordered = nil, { 2, 3, 4, 5 }
objects[4].scripts.OnEvent(objects[4], 'ENCOUNTER_TIMELINE_EVENT_REMOVED', 1)
assert(bars[1].timer == timeline[2].timer and bars[3].timer == timeline[4].timer and long4.alpha == .8)
assert(short.alpha == 0, 'A detached/finishing upcoming warning flashed back into the native view')
Drain()
ns.DB.bossUpcomingCount = 6; feature:RefreshSettings()
assert(bars[4].shown and not bars[5].shown and long4.alpha == 0, 'Expanded cap did not take nearest available events')
ns.DB.bossUpcomingCount = 1; feature:RefreshSettings()
assert(bars[1].shown and not bars[2].shown and long2.alpha == .8, 'One-row limit did not restore unselected Long entries')
ns.DB.bossUpcomingCount = 2; feature:RefreshSettings()
assert(bars[1].shown and bars[2].shown and not bars[3].shown)
-- Release precedes native pool Hide/Reset; acquisition decides the new mask.
local release = subscriptions['EncounterTimeline.OnEventFrameReleased']; release[1](release[2], native, long2)
assert(long2.alpha == 0, 'Release prematurely cleared a selected Long event mask')
release[1](release[2], native, short)
assert(short.alpha == 0, 'Release callback revealed a relocated warning before the native pool hid it')
short:SetAlpha(.7); assert(short.alpha == 0, 'Pool reset revealed a masked warning')
short.id = 5
local acquired = subscriptions['EncounterTimeline.OnEventFrameAcquired']; acquired[1](acquired[2], native, short, 5)
assert(short.alpha == .7, 'Acquisition did not synchronously remove the old mask for a remaining Long event')
long2.id, timeline[3], ordered = 5, nil, { 2, 4, 5 }; Drain()
assert(long2.alpha == .8, 'A reused frame retained its old Long mask')
local freshShort = Add(6, 1)
acquired[1](acquired[2], native, freshShort, 6)
assert(freshShort.alpha == 0, 'Acquisition waited a tick before masking a native short-track warning')
editing = true; feature:Refresh()
assert(host.shown and not host.scripts.OnUpdate and bars[1].name.text == 'Upcoming ability 1' and long3.alpha == .8)
assert(not native.TrackDivider:IsShown(), 'Edit Mode restored the obsolete separator')
local previewAllocations = #objects; feature:Refresh(); assert(#objects == previewAllocations)
editing, combat = false, true; feature:Refresh()
assert(host.shown and long3.alpha == 0, 'Precreated split failed in combat')
available = false; Notify('ENCOUNTER_TIMELINE_STATE_UPDATED')
assert(not host.shown and not host.scripts.OnUpdate and long3.alpha == 0,
	'Timeline shutdown revealed retiring native warnings')
available, combat = true, false; feature:Refresh()
local driver = objects[4]
driver.scripts.OnEvent(driver, 'ENCOUNTER_TIMELINE_EVENT_ADDED') -- pending refresh before shutdown
driver.scripts.OnEvent(driver, 'ENCOUNTER_TIMELINE_VIEW_DEACTIVATED', 1)
assert(not host.shown and freshShort.alpha == 0, 'Deactivation revealed native warnings during deferred cleanup')
Drain(); feature:Refresh()
assert(not host.shown, 'Queued/stale native data revived the upcoming view after deactivation')
driver.scripts.OnEvent(driver, 'ENCOUNTER_TIMELINE_VIEW_ACTIVATED', 1); Drain()
assert(host.shown and freshShort.alpha == 0, 'Reactivation failed to resume the split')
driver.scripts.OnEvent(driver, 'ENCOUNTER_TIMELINE_VIEW_DEACTIVATED', 2); Drain()
assert(host.shown, 'Deactivating a different timeline view stopped the Bars split')
local oldTimeline, oldOrdered = timeline, ordered
timeline, ordered = {}, {}; Notify('ENCOUNTER_TIMELINE_EVENT_REMOVED', 2)
assert(not host.shown and long3.alpha == 0 and freshShort.alpha == 0,
	'Empty live event list exposed native outro frames at boss kill')
native.TrackDivider:SetAlpha(1)
native.TrackDivider:Show()
assert(not native.TrackDivider:IsShown(), 'Empty-list cleanup restored the obsolete divider')
timeline, ordered = oldTimeline, oldOrdered
-- Complete/missing timer data must not blank the native list.
for _, data in pairs(timeline) do data.timer = nil end
feature:Refresh(); assert(not host.shown and long3.alpha == .8)
native.TrackDivider:SetVertexColor(.2, .3, .4, .6)
assert(not native.TrackDivider:IsShown(), 'Native color update revealed the separator')
feature:Disable(); assert(not next(subscriptions) and not host.scripts.OnUpdate)
local r, g, b, a = native.TrackDivider:GetVertexColor()
assert(r == .2 and g == .3 and b == .4 and a == .6 and native.TrackDivider:IsShown(),
	'Disable changed native separator color or failed to restore requested visibility')
long3:SetAlpha(.45); assert(long3.alpha == .45, 'Disabled hook continues overriding native alpha')
feature:Enable(); Notify('ENCOUNTER_TIMELINE_EVENT_ADDED'); feature:Disable(); Drain()
assert(not host.shown, 'Queued work revived disabled feature')
feature:Enable(); native.TrackDivider:Show(); native.TrackDivider:AnimateHide()
feature:Disable()
assert(not native.TrackDivider:IsShown(), 'Native hide intent was lost when AnimateHide returned early on the suppressed line')
-- Load the real adapter helpers and just the optional upcoming registration.
local file = assert(io.open(root .. 'Modules/EditMode/EditModePilots.lua')); local pilots = file:read('*a'); file:close()
local a, b = assert(pilots:find('local function DB()', 1, true)), assert(pilots:find('local performance =', 1, true))
local c, d = assert(pilots:find('local upcoming = NS.Features.BossUpcoming', 1, true)), assert(pilots:find('if totemFeature then', 1, true))
local editor = { entries = {}, Register = function(self, entry) self.entries[entry.id] = entry end }
local register = assert(loadstring('local NS, editor = ...\n' .. pilots:sub(a, b - 1) .. pilots:sub(c, d - 1)))
setfenv(register, env); register(ns, editor)
local entry = editor.entries.bossUpcoming
assert(entry.enabled() and #entry.controls == 4 and entry.controls[1].min == 1 and entry.controls[1].max == 6)
entry.controls[1].set(3); entry.setPosition(200, -100); entry.restorePosition()
assert(ns.DB.bossUpcomingCount == 3 and host.point[4] == 200 and host.point[5] == -100)
ns.DB.enableBossAbilities = false; assert(not entry.enabled())
print('PASS upcoming boss split: nearest 1-6, Long-only queue, native opaque sinks, shared styling, outro/pool ownership, synchronous acquire, deactivation cancellation and animation-safe divider restoration')
