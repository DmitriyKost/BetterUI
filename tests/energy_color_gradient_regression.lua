local root = (arg[1] or '.') .. '/'
local objects, jobs, settings, counters = {}, {}, {}, { curves = 0, queries = 0, evaluations = 0, writes = 0, hooks = 0, sync = 0 }
local class, power, percent, combat = 'ROGUE', 3, .5, false
local secretValues = setmetatable({}, { __mode = 'k' })
local secretMeta = { __lt = function() error('Secret comparison') end, __le = function() error('Secret comparison') end,
	__add = function() error('Secret arithmetic') end, __sub = function() error('Secret arithmetic') end,
	__mul = function() error('Secret arithmetic') end, __div = function() error('Secret arithmetic') end }
local function Secret(v) local s = setmetatable({}, secretMeta); secretValues[s] = v; return s end
local function IsSecret(v) return type(v) == 'table' and getmetatable(v) == secretMeta end
local function Native(v) return IsSecret(v) and secretValues[v] or v end
local function Object(parent)
	local o = { parent = parent, shown = true, alpha = 1, width = 200, height = 15, r = 1, g = .8, b = 0, a = 1, events = {} }
	objects[#objects + 1] = o
	function o:IsForbidden() return false end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:IsShown() return self.shown end
	function o:GetEffectiveAlpha() return self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
	function o:GetAlpha() return self.alpha end
	function o:SetAlpha(v) self.alpha = v end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(v) self.shown = v end
	function o:GetWidth() return self.width end
	function o:GetHeight() return self.height end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetWidth(v) self.width = v end
	function o:SetHeight(v) self.height = v end
	function o:GetEffectiveScale() return 1 end
	function o:SetPoint() end
	function o:ClearAllPoints() end
	function o:SetAllPoints() end
	function o:EnableMouse() end
	function o:CreateTexture() return Object(self) end
	function o:SetColorTexture() end
	function o:GetAtlas() return self.atlas end
	function o:GetTexture() return self.asset end
	function o:SetAtlas(v) self.atlas, self.asset = v, nil end
	function o:SetTexture(v) self.atlas, self.asset = nil, v end
	function o:SetTexCoord() end
	function o:GetTexCoord() return 0, 1, 0, 1 end
	function o:GetVertexColor() return self.r, self.g, self.b, self.a end
	function o:SetVertexColor(r, g, b, a) counters.writes = counters.writes + 1; self.r, self.g, self.b, self.a = r, g, b, a end
	function o:GetRegions() end
	function o:GetStatusBarTexture() return self.fill end
	function o:SetStatusBarTexture(v) if not self.fill then self.fill = Object(self) end; self.fill:SetTexture(v) end
	function o:SetStatusBarColor(r, g, b, a)
		counters.sync = counters.sync + 1
		self.fill.r, self.fill.g, self.fill.b, self.fill.a = r, g, b, a or 1
	end
	function o:GetStatusBarColor() return self.fill:GetVertexColor() end
	function o:SetValue(v) self.value = v end
	function o:GetValue() return self.value or 50 end
	function o:SetMinMaxValues(a, b) self.minimum, self.maximum = a, b end
	function o:GetMinMaxValues() return self.minimum or 0, self.maximum or 100 end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:RegisterUnitEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetScript(_, fn) self.callback = fn end
	return o
end
local db = { enablePersonalResourceBars = true, personalResourceHealth = false, personalResourceAltPower = false }
local ns = { DB = db, Features = {}, OnSettingChanged = function(fn) settings[#settings + 1] = fn end }
local ui = Object(); local prd = Object(ui); prd.powerType = 3; prd.PowerBar = Object(prd); prd.PowerBar:SetStatusBarTexture('Native')
local function Color(r, g, b, a) return { r = r, g = g, b = b, a = a or 1 } end
local curve
local env = setmetatable({ BetterUIDB = db, UIParent = ui, PersonalResourceDisplayFrame = prd,
	InCombatLockdown = function() return combat end, UnitClassBase = function() return class end,
	UnitPowerType = function() return power end, issecretvalue = IsSecret,
	Enum = { LuaCurveType = { Linear = 1 } }, PowerBarColor = { ENERGY = Color(1, .8, 0) }, CreateColor = Color,
	CreateFrame = function(_, _, parent) return Object(parent) end,
	PixelUtil = { GetPixelToUIUnitFactor = function() return 1 end },
	EventRegistry = { RegisterCallback = function() end },
	C_Timer = { After = function(_, fn) jobs[#jobs + 1] = fn end, NewTicker = function() error('Gradient added polling') end },
	hooksecurefunc = function(object, method, fn)
		counters.hooks = counters.hooks + 1
		local old = assert(object[method], method); object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
	UnitPowerPercent = function(unit, kind, unmodified, suppliedCurve)
		assert(unit == 'player' and kind == 3 and unmodified == false and suppliedCurve == curve,
			'Gradient must be evaluated inside the native UnitPowerPercent query')
		counters.queries = counters.queries + 1
		local r, g, b, a = suppliedCurve:NativeEvaluate(percent)
		return { GetRGBA = function() return r, g, b, a end }
	end,
	C_CurveUtil = { CreateColorCurve = function()
		counters.curves = counters.curves + 1; curve = { points = {} }
		function curve:SetType(kind) assert(kind == 1) end
		function curve:AddPoint(x, color) self.points[#self.points + 1] = { x, color } end
		function curve:EvaluateUnpacked(input)
			assert(not IsSecret(input), 'Secret curve argument from addon-tainted execution')
			return self:NativeEvaluate(input)
		end
		function curve:NativeEvaluate(input)
			counters.evaluations = counters.evaluations + 1
			local x = Native(input); local a, b = self.points[1], self.points[#self.points]
			for n = 2, #self.points do if x <= self.points[n][1] then a, b = self.points[n - 1], self.points[n]; break end end
			local t = math.max(0, math.min(1, (x - a[1]) / (b[1] - a[1])))
			local r, g, blue = a[2].r + (b[2].r-a[2].r)*t, a[2].g + (b[2].g-a[2].g)*t, a[2].b + (b[2].b-a[2].b)*t
			if IsSecret(input) then return Secret(r), Secret(g), Secret(blue), Secret(1) end
			return r, g, blue, 1
		end
		return curve
	end },
}, { __index = _G }); env._G = env
function prd:UpdatePower() self.PowerBar:SetValue(50) end
local function Load(name) local fn = assert(loadfile(root .. name)); setfenv(fn, env); fn('BetterUI', ns) end
local function Drain() for _ = 1, 15 do if #jobs == 0 then return end; local pending = jobs; jobs = {}; for _, fn in ipairs(pending) do fn() end end; error('Unexpected synchronization loop') end
local function Reset() for key in pairs(counters) do counters[key] = 0 end end
Load('Modules/Resources/PersonalResourceBars.lua'); local feature = ns.Features.PersonalResourceBars
feature:Enable(); Drain(); local allocated = #objects
Reset(); for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 0 and counters.evaluations == 0 and counters.writes == 0 and counters.curves == 0 and #jobs == 0,
	'Default-disabled Energy introduced recurring work')
db.personalResourceEnergyGradient = true; feature:RefreshEnergyGradient()
assert(counters.curves == 1 and counters.hooks == 1 and #objects == allocated and #jobs == 0, 'Opt-in rebuilt UI, queued work or added more than the one native-power observer')
local function Matches(bar, r, g, b)
	local t = bar.fill; assert(math.abs(Native(t.r)-r) < 1e-9 and math.abs(Native(t.g)-g) < 1e-9 and math.abs(Native(t.b)-b) < 1e-9)
end
for _, point in ipairs({ { 0, 157,41,53 }, { .2,191,87,59 }, { .35,206,128,60 }, { .5,217,161,60 }, { .65,228,203,54 } }) do
	percent = point[1]; prd:UpdatePower(); Matches(prd.PowerBar, point[2]/255, point[3]/255, point[4]/255)
end
percent = .275; prd:UpdatePower(); Matches(prd.PowerBar, (191+206)/510, (87+128)/510, (59+60)/510)
assert(#curve.points == 7 and curve.points[6][1] == .8 and curve.points[7][1] == 1)
percent = .8; prd:UpdatePower(); Matches(prd.PowerBar, 1,.8,0)
Reset(); percent = .9; prd:UpdatePower(); percent = 1; prd:UpdatePower()
assert(counters.evaluations == 2 and counters.writes == 0, 'Native-color plateau caused redundant writes')
Reset(); for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 100 and counters.evaluations == 100 and counters.writes == 0 and #jobs == 0)
prd:Hide(); prd:UpdatePower(); Reset(); for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 0 and counters.evaluations == 0 and counters.writes == 0, 'Hidden PRD evaluates the gradient')
prd:Show(); percent = Secret(.35); Reset(); combat = true
for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 100 and counters.evaluations == 100 and counters.writes == 100 and #objects == allocated and #jobs == 0)
Matches(prd.PowerBar, 206/255,128/255,60/255)
power = 0; prd.PowerBar:SetStatusBarColor(0,0,1); prd:UpdatePower(); Matches(prd.PowerBar, 0,0,1)
Reset(); prd:UpdatePower(); assert(counters.queries == 0)
power = 3; prd.PowerBar:SetStatusBarColor(1,.8,0); prd:UpdatePower()
db.personalResourceEnergyGradient = false; feature:RefreshEnergyGradient(); Matches(prd.PowerBar, 1,.8,0)
Reset(); for _ = 1, 100 do prd:UpdatePower() end; assert(counters.queries == 0 and counters.writes == 0)
combat = false; db.personalResourceEnergyGradient = true; feature:RefreshEnergyGradient(); assert(counters.curves == 0)
local originalTexture = prd.PowerBar.fill
prd.PowerBar.fill = Object(prd.PowerBar); prd.PowerBar:SetStatusBarTexture('NativeReplacement')
Matches(prd.PowerBar, 206/255,128/255,60/255)
assert(originalTexture.r == 1 and originalTexture.g == .8 and originalTexture.b == 0, 'Replaced texture retained gradient tint')
prd.PowerBar:SetStatusBarColor(.9,.7,.1)
db.personalResourceEnergyGradient = false; feature:RefreshEnergyGradient(); Matches(prd.PowerBar,.9,.7,.1)
prd.PowerBar:SetStatusBarColor(1,.8,0); db.personalResourceEnergyGradient = true; feature:RefreshEnergyGradient()
-- Use the actual repositioned-bar synchronization, not a fake second consumer.
db.personalResourceEnergyBelowSegments = true; Load('Modules/Resources/EnergyResourceLayout.lua')
local layout = ns.Features.EnergyResourceLayout; layout:Enable(); Drain()
local mirror = assert(layout.powerBar); Matches(mirror, 206/255,128/255,60/255)
assert(prd.PowerBar.alpha == 0 and mirror.alpha == 1)
allocated = #objects; prd:UpdatePower(); Reset(); local beforeJobs = #jobs
for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 100 and counters.evaluations == 100 and counters.writes == 100 and counters.sync == 0
	and #objects == allocated and #jobs == beforeJobs, 'Repositioned Energy duplicated gradient/synchronization work')
db.personalResourceEnergyGradient = false; feature:RefreshEnergyGradient()
Matches(mirror, 1,.8,0); Matches(prd.PowerBar, 1,.8,0)
Reset(); for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 0 and counters.evaluations == 0 and counters.writes == 0 and counters.sync == 0)
db.personalResourceEnergyGradient = true; feature:RefreshEnergyGradient(); prd:Hide(); Drain(); Reset()
for _ = 1, 100 do prd:UpdatePower() end
assert(counters.queries == 0 and counters.evaluations == 0, 'Hidden repositioned bar evaluates the gradient')
prd:Show(); Drain(); Matches(mirror, 206/255,128/255,60/255)
power, prd.powerType = 0, 0; prd.PowerBar:SetStatusBarColor(0,0,1); prd:UpdatePower(); Matches(mirror, 0,0,1)
class = 'MONK'; feature:RefreshEnergyGradient(); power, prd.powerType = 3, 3
prd.PowerBar:SetStatusBarColor(1,.8,0); prd:UpdatePower(); Matches(mirror, 206/255,128/255,60/255)
class = 'DRUID'; feature:RefreshEnergyGradient(); Matches(mirror, 1,.8,0); Reset(); prd:UpdatePower(); assert(counters.queries == 0)
class = 'MONK'; feature:RefreshEnergyGradient(); feature:Disable(); Drain(); Matches(mirror,1,.8,0)
Reset(); prd:UpdatePower(); assert(counters.queries == 0)
print('PASS Energy gradient: exact linear palette/native plateau, lazy single curve, opt-in/no frames/timers, visible-only secret sinks, native/spec/disable restoration and real mirror integration')
print('COUNTS per 100 updates: disabled/hidden 0 evaluations; visible secret Energy 100 native curve queries + 100 texture writes, 0 extra sync/timers/frames; repeated public colors 0 writes')
