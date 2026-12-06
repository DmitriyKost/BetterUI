local root = (arg[1] or ".") .. "/"
local objects, combat, spec, max, loaded, scale = {}, false, 263, 10, false, 1
local secret = {}
local callbacks = {}
local function Drain()
	local work = callbacks; callbacks = {}; for _, callback in ipairs(work) do callback() end
end
local function Object(parent)
	local o = { parent = parent, events = {}, shown = true, slots = {}, alpha = 1 }
	objects[#objects + 1] = o
	function o:SetScript(_, fn) self.event = fn end
	function o:RegisterEvent(e) self.events[e] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:CreateTexture() return Object(self) end
	function o:GetFrameLevel() return 4 end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetPoint(...) self.point = { ... } end
	function o:SetAllPoints(target) self.target = target end
	function o:GetEffectiveScale() return scale end
	function o:SetAlpha(a) self.alpha = a end
	function o:GetAlpha() return self.alpha end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(v) self.shown = v end
	function o:SetUnit(unit) assert(type(unit) == 'string', 'Native AuraContainer requires a string unit'); self.unit = unit end
	function o:SetMinMaxValues(low, high)
		self.low, self.high = low, high; self.rangeWrites = (self.rangeWrites or 0) + 1
	end
	function o:SetValue(value, interpolation) self.value, self.interpolation = value, interpolation end
	function o:AddAuraSlot(key, filter, options)
		-- Native slots create their renderer immediately, before SetEnabled.
		local slot = { filter = filter, options = options, enabled = true, button = Object(self) }
		self.slots[key] = slot; options.initializeFrame(slot.button)
	end
	function o:SetAuraSlotEnabled(key, enabled) self.slots[key].enabled = enabled end
	function o:SetEnabled(v)
		self.enabled = v
		for _, slot in pairs(self.slots) do
			if v and not slot.button then slot.button = Object(self); slot.options.initializeFrame(slot.button) end
		end
	end
	function o:SetApplicationBar(bar, options)
		assert(bar.low == options.minApplications and bar.high == options.maxApplications
			and bar.value == options.minApplications and not bar.shown,
			"Point was exported without an empty, hidden fill")
		self.bar, self.barOptions = bar, options
	end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then return function() end end
	end })
end
local requests = 0
local ns = { Features = {}, DB = { segmentedResourceBarWidth = 220, segmentedResourceBarHeight = 16, segmentedResourceBarSpacing = 2 },
	EnsurePersonalResourceDisplay = function() requests = requests + 1; return true end }
local env = setmetatable({ CreateFrame = function(_, _, parent) return Object(parent) end,
	UnitClassBase = function() return "SHAMAN" end, GetSpecialization = function() return 2 end,
	GetSpecializationInfo = function() return spec end, InCombatLockdown = function() return combat end,
	issecretvalue = function(v) return v == secret end, PersonalResourceDisplayFrame = Object(),
	C_AddOns = { IsAddOnLoaded = function() return loaded, loaded end, LoadAddOn = function() loaded = true end },
	C_Spell = { GetSpellMaxCumulativeAuraApplications = function(id) assert(id == 344179); return max end },
	Enum = { StatusBarInterpolation = { Immediate = 0 } },
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
}, { __index = _G })
env.PersonalResourceDisplayFrame.ClassFrameContainer = Object(env.PersonalResourceDisplayFrame)
env.hooksecurefunc = function() error("Aura rendering must not depend on hooks on exported frame proxies") end
local file = assert(io.open(root .. "Modules/ClassFeatures/MaelstromWeaponBar.lua")); local source = file:read("*a"); file:close()
local load = assert(loadstring(source)); setfenv(load, env); load("BetterUI", ns)
local feature, driver = ns.Features.MaelstromWeaponBar, objects[#objects]
feature:Disable(); assert(not feature.host)
spec = 264; feature:Enable(); assert(not feature.host, "Restoration startup created a Maelstrom bar")
spec = 263
feature:RequestPrerequisites(); feature:Enable()
local host, container = feature.host, feature.container
assert(host.width == 220 and host.height == 16 and host.parent == env.PersonalResourceDisplayFrame)
local native = env.PersonalResourceDisplayFrame.ClassFrameContainer
assert(native.alpha == 1 and requests == 1)
local count = 0; for _ in pairs(container.slots) do count = count + 1 end
assert(count == 10)
local points = {}
for index = 1, 10 do
	local slot = assert(container.slots["maelstrom-point-" .. index])
	assert(slot.options.candidateFilters.includeSpellIDs[344179] and slot.filter == "HELPFUL" and container.unit == "player")
	assert(slot.button.barOptions.minApplications == index - 0.5 and slot.button.barOptions.maxApplications == index)
	assert(slot.button.barOptions.interpolation == env.Enum.StatusBarInterpolation.Immediate)
	slot.button.bar.GetValue = function() error("Read restricted source value") end
	local segment = slot.button.bar.target.parent
	points[index] = segment
	local left = math.floor(-1 + (index - 1) * (20.4 + 2) + 0.5)
	local right = math.floor(-1 + (index - 1) * (20.4 + 2) + 20.4 + 0.5)
	assert(segment.width == right - left and segment.height == 18)
	assert(segment.point[4] == left and segment.point[5] == 1,
		"Segment outer bounds differ from the shared Chi/Combo Point geometry")
	if index == 10 then assert(math.abs(segment.point[4] + segment.width - 221) < 0.000001) end
end
native:SetAlpha(0.7); assert(native.alpha == 0.7, "Maelstrom bar modified unrelated native class-resource visibility")
local allocations = #objects
ns.DB.segmentedResourceBarWidth = 260; feature:Enable(); assert(host.width == 260 and #objects == allocations)
scale = 0.711111; driver.event(driver, "UI_SCALE_CHANGED")
local function WholePixel(value) return math.abs(value - math.floor(value + 0.5)) < 0.00001 end
for index = 1, 10 do
	local segment = points[index]
	local inner = segment.inner
	if index == 1 then assert(segment.point[4] == -1)
	else assert(WholePixel(segment.point[4] * scale)) end
	if index == 10 then assert(math.abs(segment.point[4] + segment.width - 261) < 0.00001)
	else assert(WholePixel((segment.point[4] + segment.width) * scale)) end
	assert(math.abs(inner.point[4]) == 2 and math.abs(inner.point[5]) == 2,
		"Maelstrom borders differ from the shared two-UI-unit resource style")
end
assert(#objects == allocations, "Scale change recreated aura renderer regions")
scale = 1
max = 5; feature:Refresh(); assert(not points[6].shown and not container.slots["maelstrom-point-6"].enabled)
combat = true; spec = 262; feature:Refresh(); assert(host.alpha == 0)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED"); assert(not host.shown and not container.enabled and native.alpha == 0.7)
spec = 263; driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player"); Drain(); assert(host.shown and container.enabled)
max = secret; feature:Refresh(); assert(host.alpha == 0)
max = 10; driver.event(driver, "SPELLS_CHANGED"); assert(host.alpha == 1 and #objects == allocations)
assert(driver.events.ACTIVE_PLAYER_SPECIALIZATION_CHANGED, "Missing player-only specialization lifecycle event")
-- Synchronous notification can precede the getter's change: keep hidden until
-- both notifications settle, then confirm Restoration, not the outgoing spec.
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "player")
driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
assert(host.alpha == 0 and #callbacks == 1)
spec = 264; Drain()
assert(not host.shown and not container.enabled and container.unit == 'player', "Enhancement display remained active in Restoration")
driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"); spec = 263; Drain()
assert(host.shown and host.alpha == 1 and container.enabled)
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", secret); spec = 264; Drain()
assert(not host.shown and not container.enabled, "Restricted unit payload lost a local specialization transition")
spec = 263; driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"); Drain()
driver.event(driver, "PLAYER_SPECIALIZATION_CHANGED", "party1"); assert(#callbacks == 0)
driver.event(driver, "ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
feature:Disable(); Drain(); assert(not host.shown and not container.enabled, "Queued spec callback revived a disabled bar")
feature:Enable()
combat = true; feature:Disable(); assert(host.alpha == 0)
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED"); assert(not host.shown and not next(driver.events))
assert(native.alpha == 0.7)
assert(not source:find("GetPlayerAura") and not source:find("NewTicker") and not source:find('"OnUpdate"'))
print("PASS Maelstrom Weapon: native stack rendering, shared dimensions, talent cap, reuse, Enhancement gate, combat/spec/disable recovery")
