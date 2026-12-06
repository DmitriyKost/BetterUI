local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local a = assert(source:find(first, 1, true)); return source:sub(a, assert(source:find(last, a + #first, true)) - 1)
end
local numbers, booleans = {}, {}
local secretMeta = { __add = function() error('Secret addition') end, __sub = function() error('Secret subtraction') end,
	__div = function() error('Secret division') end, __mul = function() error('Secret multiplication') end,
	__lt = function() error('Secret comparison') end, __le = function() error('Secret comparison') end,
	__tostring = function() error('Secret formatting') end }
local function Number(value) local s = setmetatable({}, secretMeta); numbers[s] = value; return s end
local function Boolean(value) local s = setmetatable({}, secretMeta); booleans[s] = value; return s end
local function Secret(value) return type(value) == 'table' and getmetatable(value) == secretMeta end
local function Native(value) if numbers[value] ~= nil then return numbers[value] elseif booleans[value] ~= nil then return booleans[value] end; return value end
local objects, callbacks, combat, queries = {}, {}, false, 0
local function Object(parent)
	local o = { parent = parent, shown = true, width = 300, scripts = {}, level = 5, events = {} }; objects[#objects + 1] = o
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:SetPoint(...) self.point = { ... } end
	function o:ClearAllPoints() self.point = nil end
	function o:SetAllPoints(region) self.allPoints = region end
	function o:SetSize(w, h) assert(not Secret(w) and not Secret(h)); self.width, self.height = w, h end
	function o:GetWidth() return self.allPoints and self.allPoints:GetWidth() or self.width end
	function o:SetFrameLevel(v) self.level = v end
	function o:GetFrameLevel() return self.level end
	function o:SetMinMaxValues(a, b) self.min, self.max = a, b end
	function o:SetValue(value, interpolation) self.value, self.interpolation = value, interpolation end
	function o:SetSnapToPixelGrid(value) self.snap = value end
	function o:SetTexelSnappingBias(value) self.bias = value end
	function o:SetReverseFill(value) self.reverse = value end
	function o:SetAlpha(value) self.alpha = Native(value) end
	function o:SetTexture(value, ...) self.texture, self.wrap = value, { ... } end
	function o:AddMaskTexture(mask) self.mask = mask end
	function o:CreateTexture() return Object(self) end
	o.CreateMaskTexture = o.CreateTexture
	function o:SetStatusBarTexture(value) if not self.fill then self.fill = Object(self) end; self.texture = value end
	function o:GetStatusBarTexture() return self.fill end
	function o:SetVertexColorFromBoolean(flag, yes, no) self.color = Native(flag) and yes or no end
	function o:SetStatusBarColor() end
	function o:SetColorTexture() end
	function o:EnableMouse() end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:IsShown() return self.shown end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:RegisterUnitEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	return o
end
local ready, mode = Boolean(false), 'cast'
local castStart, castEnd, deadline = Number(100), Number(110), Number(107)
local expired = Boolean(false)
local duration = { GetTotalDuration = function() error('Projection sampled a moving duration instead of absolute endpoints') end,
	GetElapsedDuration = function() error('Projection sampled a moving clock instead of the fixed ready timestamp') end,
	GetStartTime = function() return castStart end, GetEndTime = function() return castEnd end,
	GetRemainingDuration = function() return Number(6) end }
local known, class = { [1766] = true }, 'ROGUE'
local feature, states, ns = { _enabled = true }, {}, { DB = { unitFramesInterruptTick = true } }
local env = setmetatable({ Feature = feature, NS = ns, castBarStates = states, CAST_FILL_TEXTURE = 'white', TARGET_FOCUS_CAST_HEIGHT = 18,
	CreateFrame = function(_, _, parent) assert(not combat, 'Allocated interrupt renderer in combat'); return Object(parent) end,
	CreateColor = function(...) return { ... } end, GetPixelSize = function() return 1 end,
	UnitClassBase = function() return class end, UnitCanAttack = function(_, unit) return unit ~= 'friendly' end,
	Scrub = function(value) if not Secret(value) then return value end end, issecretvalue = Secret,
	IsEditModeActive = function() return false end, Enum = { SpellBookSpellBank = { Pet = 2 }, StatusBarInterpolation = { Immediate = 0 } },
	C_SpellBook = { IsSpellKnown = function(id) return known[id] or false end },
	C_Spell = { GetSpellCooldownDuration = function(_, ignoreGCD)
		assert(ignoreGCD); queries = queries + 1
		local snapshot = deadline
		return { IsZero = function() return ready end, HasExpired = function() return expired end,
			GetEndTime = function() return snapshot end,
			GetRemainingDuration = function() error('Projection sampled a moving cooldown instead of its deadline') end }
	end },
	C_CurveUtil = { EvaluateColorFromBoolean = function(flag, yes, no) return Native(flag) and yes or no end,
		EvaluateColorValueFromBoolean = function(flag, yes, no) return Number(Native(flag) and Native(yes) or Native(no)) end },
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
	UnitCastingDuration = function() if mode == 'cast' then return duration end end,
	UnitChannelDuration = function() if mode == 'channel' then return duration end end,
	UnitEmpoweredChannelDuration = function() if mode == 'empower' then return duration end end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(Part('local CAST_COLORS =', 'local Feature =')
	.. Part('local INTERRUPT_SPELLS =', 'local function CastInterruptibilityFlag')
	.. Part('local function CreateInterruptTick(', 'local function StyleUnitFrameCastBar(')
	.. '\nreturn CreateInterruptTick, UpdateInterruptTick, RefreshAttachedCastDuration, ClearAttachedCastDuration, QueueInterruptColors'))
setfenv(loader, env)
local create, update, refresh, clear, queue = loader()
local function Bar(unit)
	local bar = Object(); bar.unit = unit; bar:SetStatusBarTexture('white')
	local state = { active = true, durationUnit = unit, castKind = 'cast', nonInterruptible = Boolean(false),
		timer = { SetText = function() end, SetFormattedText = function(_, format, value) assert(format == '%.1f' and Secret(value)) end } }
	states[bar] = state; create(bar, state); refresh(state); update(bar, state); return bar, state
end
local target, t = Bar('target'); local focus, f = Bar('focus')
assert(queries == 1 and t.interruptLayer.alpha == 1 and f.interruptLayer.alpha == 1)
assert(t.interruptTicks[1].bar.min == castStart and t.interruptTicks[1].bar.max == castEnd and t.interruptTicks[1].bar.value == deadline,
	'Native status bar did not receive opaque cast endpoints and interrupt deadline directly')
assert(t.interruptTicks[1].bar.allPoints == t.interruptLayer and t.interruptTicks[1].tick.point[3] == 'RIGHT')
assert(t.interruptTicks[1].bar.fill.snap == false and t.interruptTicks[1].bar.fill.bias == 0
	and t.interruptTicks[1].tick.snap == false and t.interruptTicks[1].bar.interpolation == 0,
	'Deadline marker uses snapping/interpolation')
assert(t.interruptTicks[1].tick.mask.allPoints == t.interruptLayer and t.interruptTicks[1].tick.mask.wrap[1] == 'CLAMPTOBLACKADDITIVE',
	'Cooldown marker lacks clipping to the cast bounds')
local function NativeTickPosition(state)
	local r = state.interruptTicks[1]
	local start, ending, value = Native(r.bar.min), Native(r.bar.max), Native(r.bar.value)
	local fraction = math.max(0, math.min(1, (value - start) / (ending - start)))
	return r.bar:GetWidth() * (r.bar.reverse and 1 - fraction or fraction)
end
assert(math.abs(NativeTickPosition(t) - 210) < .001)
local allocations, reads = #objects, queries
combat = true
for _ = 1, 20 do update(target, t); update(focus, f) end
assert(#objects == allocations and queries == reads and math.abs(NativeTickPosition(t) - 210) < .001,
	'Active marker jiggles, allocates in combat or repeats shared spell cooldown queries')
target.width = 450; update(target, t)
assert(math.abs(NativeTickPosition(t) - 315) < .001 and #objects == allocations,
	'Marker width does not follow live bar bounds without cached-width drift')
target.width = 300
deadline = Number(108); queue(false); local changed = callbacks; callbacks = {}; for _, fn in ipairs(changed) do fn() end
assert(math.abs(NativeTickPosition(t) - 240) < .001, 'A genuine cooldown deadline change did not move the marker')
deadline = Number(120); queue(false); local jobs = callbacks; callbacks = {}; for _, fn in ipairs(jobs) do fn() end
update(target, t); assert(NativeTickPosition(t) == 300, 'Long cooldown did not clamp the tick to the masked outer edge')
deadline = Number(107); queue(false); jobs = callbacks; callbacks = {}; for _, fn in ipairs(jobs) do fn() end
mode, f.castKind = 'channel', 'channel'; refresh(f); update(focus, f)
assert(f.durationChannel and f.interruptTicks[1].bar.reverse
	and f.interruptTicks[1].tick.point[3] == 'LEFT' and math.abs(NativeTickPosition(f) - 90) < .001,
	'Channel cooldown-ready tick did not reverse with the draining cast')
castEnd = Number(112); refresh(f); update(focus, f)
assert(math.abs(NativeTickPosition(f) - 125) < .001, 'Channel duration update retained stale endpoint range')
castEnd = Number(110)
local function Drain() local pending = callbacks; callbacks = {}; for _, fn in ipairs(pending) do fn() end end
local readsBeforeExpiry = queries
expired = Boolean(true)
update(target, t, .11); update(focus, f, .11)
assert(t.interruptLayer.alpha == 0 and f.interruptLayer.alpha == 0
	and target.fill.color[1] == .75 and focus.fill.color[2] == .62 and queries == readsBeforeExpiry,
	'Expired nonzero cooldown window became a spark/red bar without a cooldown event')
expired = Boolean(false)
ready = Boolean(true); queue(false); Drain()
assert(t.interruptLayer.alpha == 0 and f.interruptLayer.alpha == 0, 'Ready interrupt retained cooldown ticks')
ready = Boolean(false); queue(false); Drain(); t.nonInterruptible = Boolean(true); update(target, t)
assert(t.interruptLayer.alpha == 0, 'Uninterruptible secret flag did not suppress its tick')
t.nonInterruptible = Boolean(false); ns.DB.unitFramesInterruptTick = false; update(target, t)
assert(not t.interruptLayer.shown, 'Disabling the setting retained the marker')
ns.DB.unitFramesInterruptTick = true; t.durationUnit = 'friendly'; update(target, t); assert(not t.interruptLayer.shown)
t.durationUnit = 'target'; mode = 'empower'; t.castEvent = 'UNIT_SPELLCAST_EMPOWER_START'; refresh(t); update(target, t)
assert(not t.durationChannel and not t.interruptTicks[1].bar.reverse, 'Empowered cast used channel direction')
clear(t); update(target, t); assert(not t.interruptLayer.shown and t.duration == nil)
mode = 'cast'; t.castEvent = nil; refresh(t); t.castKind = 'interrupted'; update(target, t); assert(not t.interruptLayer.shown)
t.castKind = 'cast'; class, known = 'DRUID', { [106839] = true, [78675] = true }; queue(true); Drain()
assert(t.interruptTicks[1].tick.shown and t.interruptTicks[2].tick.shown and not t.interruptTicks[3].tick.shown,
	'Multiple learned interrupts did not get independent native markers')
known = {}; queue(true); Drain(); assert(not t.interruptLayer.shown, 'No learned interrupt left stale markers')
feature._enabled = false; refresh(f); update(focus, f)
assert(not f.interruptLayer.shown, 'Disabled unit-frame styling retained interrupt markers')
print('PASS Target/Focus interrupt ticks: native opaque geometry, clipping, stationary ready point, reverse channels/empower, shared snapshots, secret gates, multiple interrupts and lifecycle cleanup')
