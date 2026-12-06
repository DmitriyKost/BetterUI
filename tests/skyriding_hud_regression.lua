local root = (arg[1] or '.') .. '/'
local objects, combat, canGlide, now, forward = {}, false, false, 100, 70
local override, learned = 361584, false
local secret = setmetatable({}, { __tostring = function() error('Secret formatted') end })
local charges = { [372608] = { currentCharges = 2, maxCharges = 6, cooldownStartTime = 90, cooldownDuration = 20 },
	[425782] = { currentCharges = 3, maxCharges = 3 } }
local durations, queries = {}, 0
local function Object(parent, kind)
	local o = { parent = parent, kind = kind, shown = true, alpha = 1, level = parent and parent.level + 1 or 1, scripts = {}, events = {} }
	objects[#objects + 1] = o
	local function Check(self) assert(not self.exported, 'Accessed renderer-owned stack text') end
	function o:SetScript(event, callback) self.scripts[event] = callback end
	function o:GetScript(event) return self.scripts[event] end
	function o:StartMoving() self.moving = true end
	function o:StopMovingOrSizing() self.moving = false end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetAllPoints(anchor) Check(self); self.anchor = anchor end
	function o:SetPoint(...) Check(self); self.point = { ... } end
	function o:SetText(text) Check(self); self.text = text end
	function o:SetTexture(texture) Check(self); self.texture = texture end
	function o:SetValue(value) Check(self); self.value = value end
	function o:SetSize(w, h) Check(self); self.width, self.height = w, h end
	function o:SetAlpha(alpha) Check(self); self.alpha = alpha end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(value) self.shown = value end
	function o:IsVisible() return self.shown end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(value) self.level = value end
	function o:GetCenter() return 200, 200 end
	function o:CreateTexture() return Object(self, 'texture') end
	function o:CreateMaskTexture() return Object(self, 'mask') end
	function o:CreateFontString() return Object(self, 'text') end
	function o:SetCooldownFromDurationObject(duration) assert(duration ~= secret); self.duration = duration end
	function o:Clear() self.duration = nil end
	function o:SetEnabled(value) assert(not combat, 'Native aura container changed in combat'); self.enabled = value end
	function o:SetUnit(unit) assert(unit == 'player'); self.unit = unit end
	function o:AddAuraSlot(_, _, options)
		assert(options.candidateFilters.includeSpellIDs[418590]); self.auraButton = Object(self)
		options.initializeFrame(self.auraButton)
	end
	function o:SetApplicationCount(text) self.count = text; text.exported = true end
	return setmetatable(o, { __index = function(_, method)
		if method:match('^Set') or method == 'EnableMouse' or method == 'RegisterForDrag' or method == 'ClearAllPoints'
			or method == 'AddMaskTexture' or method == 'StopMovingOrSizing' then return function(self, ...) Check(self); self[method .. 'Args'] = { ... } end end
	end })
end
local ns = { Features = {}, DB = { enableSkyridingHUD = false, skyridingHUDLocked = true, skyridingHUDSecondWind = true },
	ReminderStyle = { Header = function() end }, BarAppearance = {
		Texture = function() return 'TestSmooth.tga' end,
		Color = function(_, key) assert(key == 'SKYRIDING_VIGOR'); return { .2, .4, .8 } end,
	} }
local env = setmetatable({
	CreateFrame = function(kind, _, parent) assert(not combat, 'Allocated a HUD in combat'); return Object(parent, kind) end,
	UIParent = Object(), InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	GetTime = function() return now end,
	C_PlayerInfo = { GetGlidingInfo = function() return false, canGlide, forward end },
	C_Spell = {
		GetSpellCharges = function(id) queries = queries + 1; return charges[id] end,
		GetOverrideSpell = function(id) assert(id == 361584); return override end,
		GetSpellTexture = function(id) return id end,
		GetSpellCooldownDuration = function(id, ignore) assert(ignore); durations[id] = durations[id] or {}; return durations[id] end,
		GetSpellChargeDuration = function(id) durations[id] = durations[id] or { GetElapsedPercent = function() return .5 end }; return durations[id] end,
		IsSpellUsable = function(id) return id ~= 418592 end,
	}, C_SpellBook = { IsSpellKnown = function(id) assert(id == 418592); return learned end },
	C_AddOns = { IsAddOnLoaded = function() return true, true end },
	C_StringUtil = { CreateNumericRuleFormatter = function() return { AddBreakpoint = function() end } end },
	Enum = { PowerType = { AlternateMount = 25 } },
	UnitPower = function() return secret end, UnitPowerMax = function() return secret end,
	C_UnitAuras = setmetatable({}, { __index = function() error('HUD queried player auras') end }),
}, { __index = _G }); env._G = env
local loader = assert(loadfile(root .. 'Modules/QualityOfLife/SkyridingHUD.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature, driver = ns.Features.SkyridingHUD, objects[#objects]
feature:Disable(); assert(next(driver.events) == nil and not feature.host)
feature:Enable(); local host = feature.host
assert(host and not host.shown and not driver.scripts.OnUpdate, 'On-foot HUD retained recurring updates')
local allocated, queryCount = #objects, queries
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); assert(queries == queryCount, 'Hidden HUD queried unrelated combat cooldowns')
canGlide = true; driver.scripts.OnEvent(driver, 'PLAYER_CAN_GLIDE_CHANGED')
assert(host.shown and driver.scripts.OnUpdate and #objects == allocated, 'Mount activation required new frames')
local bars = {}; local speed, major, second, container
for _, object in ipairs(objects) do
	if object.kind == 'StatusBar' then bars[#bars + 1] = object end
	if object.text == '1000%' then speed = object end
	if object.texture == 361584 then major = object end
	if object.texture == 425782 then second = object end
	if object.kind == 'AuraContainer' then container = object end
end
assert(speed and major and second and #bars == 12)
for _, object in ipairs(objects) do
	if object.kind == 'Cooldown' then
		local color = object.SetSwipeColorArgs
		assert(type(color) == 'table' and color[1] == 0 and color[2] == 0 and color[3] == 0 and color[4] == .7,
			'Skyriding cooldown uses an untinted white swipe')
	end
end
for _, object in ipairs(objects) do assert(not (object.text and object.text:find('Vigor', 1, true)), 'Redundant Vigor readout remains') end
assert(bars[1].SetStatusBarTextureArgs[1] == 'TestSmooth.tga' and bars[1].SetStatusBarColorArgs[3] == .8,
	'Vigor omitted shared texture/resource-color settings')
assert(major.parent.point[1] == 'TOPLEFT' and major.parent.point[4] == 0 and major.parent.point[5] == -18,
	'Ability icons are not left-aligned below the segments')
assert(second.parent.point[1] == 'TOPRIGHT' and second.parent.point[2] == host and second.parent.point[4] == 0,
	'Second Wind is not right-aligned with the segment row')
assert(speed.point[1] == 'CENTER' and speed.point[2] == host and speed.point[4] == 0 and speed.point[5] == -34,
	'Speed is not centered between the lower-row icons')
assert(bars[1].value == 1 and bars[2].value == 1 and bars[3].value == .5 and bars[4].value == 0)
durations[372608].GetElapsedPercent = function() return secret end
driver.scripts.OnUpdate(driver, .2)
assert(bars[3].value == secret, 'Native private/modulated recharge progress was inspected or discarded')
durations[372608].GetElapsedPercent = function() return .5 end
assert(container and not container.enabled and container.auraButton.count.exported)
override = 418592; driver.scripts.OnEvent(driver, 'TRAIT_CONFIG_UPDATED')
assert(major.texture == 418592 and container.enabled and container.parent.alpha == 1)
override = 361584; learned = true; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED')
assert(major.texture == 361584, 'Inactive Lightning Rush overrode authoritative current Whirling Surge selection')
override = nil; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED'); assert(major.texture == 418592)
container.auraButton.count.text = secret -- Simulated native stack update.
combat = true; charges[372608].currentCharges = secret; forward = secret
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); driver.scripts.OnUpdate(driver, .2)
assert(speed.text == 'Speed ?' and #objects == allocated)
canGlide = false; driver.scripts.OnUpdate(driver, .2)
assert(not host.shown and not driver.scripts.OnUpdate)
feature:Disable(); assert(driver.events.PLAYER_REGEN_ENABLED)
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(next(driver.events) == nil and not container.enabled, 'Deferred native aura cleanup failed')
ns.DB.skyridingHUDLocked = false; feature:Enable()
assert(host.shown and driver.scripts.OnUpdate, 'Unlocked on-foot preview missing')
local dragHeader
for _, object in ipairs(objects) do
	if object.parent == host and object.scripts.OnDragStart then dragHeader = object end
end
assert(dragHeader, 'Unlocked header has no drag handler')
dragHeader.scripts.OnDragStart(); assert(host.moving, 'Header does not move the HUD')
dragHeader.scripts.OnDragStop(); assert(not host.moving and ns.DB.skyridingHUDPosition.x == 0, 'Header drag did not save its position')
combat = true; dragHeader.scripts.OnDragStart(); assert(not host.moving, 'Header allowed combat dragging'); combat = false
ns.DB.skyridingHUDSecondWind = false; feature:Enable(); assert(not second.parent.shown)
assert(speed.point[1] == 'CENTER' and speed.point[2] == host and speed.point[4] == 0,
	'Hiding Second Wind moves speed away from the center')
feature:ResetPosition(); feature:Disable(); assert(not host.shown and not driver.scripts.OnUpdate)
local editing = true
ns.AddonEditMode = { IsEditing = function(_, id) return editing and id == 'skyriding' end }
ns.DB.enableSkyridingHUD, ns.DB.skyridingHUDSecondWind = true, true
feature:RefreshSettings()
assert(host.shown and not driver.scripts.OnUpdate and speed.text == '830%' and not dragHeader.shown,
	'Edit Mode preview is not static, or retained the legacy drag header')
combat = true; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_DISABLED') -- No secure aura reconfiguration from preview.
combat = false; editing = false; feature:ClearEditModePreview(); feature:RefreshSettings()
assert(not host.shown and not driver.scripts.OnUpdate and ns.DB.skyridingHUDLocked == false,
	'Preview leaked on foot or changed legacy preference')
feature:Disable()
local file = assert(io.open(root .. 'Core/Settings.lua')); local source = file:read('*a'); file:close()
local first = assert(source:find('\tif NS.Features.SkyridingHUD then', 1, true))
local last = assert(source:find('\n\tif NS.ConfigSharing then', first, true))
local content, sliders = Object(), {}
env.NS = ns
env.CreateCollapsibleSection = function() return { Content = content, SetContentHeight = function() end } end
env.CreateCheckbox = function(_, _, _, key, _, _, callback)
	local cb = Object(); cb.key, cb.callback = key, callback; return cb
end
env.ResourceNote = function(_, _, y, height) return y - height end
env.CreateResourceSlider = function(_, key, _, _, _, _, _, callback)
	local slider = { callback = callback, RefreshResourceValue = function(self, enabled) self.enabled = enabled end }
	sliders[key] = slider; return slider
end
env.SetCheckboxEnabled = function() end
local build = assert(loadstring('return function(panel, root)\n' .. source:sub(first, last - 1) .. '\nend'))
setfenv(build, env)
local panel = { _buiChecks = {} }; ns.DB.enableSkyridingHUD = false
build()(panel, Object())
assert(not feature._enabled and #panel._buiChecks == 3 and not sliders.skyridingHUDWidth.enabled,
	'Opening settings enabled the HUD or activated child controls')
ns.DB.enableSkyridingHUD = true; panel._buiChecks[1].callback()
assert(feature._enabled and sliders.skyridingHUDWidth.enabled)
combat = true; ns.DB.enableSkyridingHUD = false; panel._buiChecks[1].callback()
assert(feature._enabled, 'Late combat settings callback modified the feature')
combat = false; panel._buiChecks[1].callback(); assert(not feature._enabled)
print('PASS Skyriding HUD: grounded Skyriding/steady/dismount gates, Vigor/recharge and speed, surge override/selection, Second Wind, native static count ownership, restricted data, combat preallocation and cleanup')
