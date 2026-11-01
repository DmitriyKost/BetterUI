-- lua tests/cdm_presentation_regression.lua .
local root = (arg[1] or '.') .. '/'
local function Read(name)
	local f = assert(io.open(root .. name)); local text = f:read('*a'); f:close(); return text
end
local function Section(source, first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function Object(parent)
	local obj = { parent = parent, scripts = {}, shown = true, alpha = 1, level = 10 }
	setmetatable(obj, { __index = function(_, key)
		if key:match('^Set') or key:match('^Enable') or key:match('^AddMask') then return function() end end
	end })
	function obj:SetScript(event, fn) self.scripts[event] = fn end
	function obj:HookScript(event, fn)
		local old = self.scripts[event]
		self.scripts[event] = function(self, ...) if old then old(self, ...) end; fn(self, ...) end
	end
	function obj:SetPoint(...) self.point = { ... } end
	function obj:ClearAllPoints() self.point = nil end
	function obj:SetSize(w, h) self.width, self.height = w, h end
	function obj:GetSize() return self.width, self.height end
	function obj:SetScale(scale) self.scale = scale end
	function obj:GetScale() return self.scale or 1 end
	function obj:GetEffectiveScale() return self.scale or 1 end
	function obj:SetText(text) self.text = text end
	function obj:SetAlpha(alpha) self.alpha = alpha end
	function obj:SetEnabled(enabled) self.enabled = enabled end
	function obj:SetChecked(checked) self.checked = checked end
	function obj:GetChecked() return self.checked end
	function obj:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function obj:Show() self.shown = true end
	function obj:Hide() self.shown = false end
	function obj:SetMinMaxValues(low, high) self.low, self.high, self.value = low, high, low end
	function obj:SetValue(value)
		if value == self.value then return end
		self.value = value
		if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
	end
	function obj:GetValue() return self.value end
	function obj:HasFocus() return false end
	function obj:CreateFontString() return Object(self) end
	function obj:CreateTexture() return Object(self) end
	function obj:CreateMaskTexture() return Object(self) end
	function obj:GetParent() return self.parent end
	function obj:GetFrameLevel() return self.level end
	function obj:SetFrameLevel(level) self.level = level end
	function obj:SetFont(file, size, flags)
		assert(not self.forbidden, 'Restyled renderer-owned forbidden text')
		self.font = { file, size, flags }
	end
	function obj:SetFontObject(font)
		assert(not self.forbidden, 'Changed font on renderer-owned forbidden text')
		self.fontObject = font
	end
	function obj:GetFont() return 'native-font', 14, 'OUTLINE' end
	function obj:GetCountdownFontString() return self.textRegion end
	function obj:SetApplicationCount(text, options) self.applicationText, self.applicationOptions = text, options end
	function obj:SetDurationCooldown(cd) self.durationCooldown = cd end
	function obj:SetHideCountdownNumbers(hidden) self.hideCountdownNumbers = hidden end
	function obj:SetReverse(reverse) self.reverse = reverse end
	function obj:SetSwipeTexture(texture) self.swipeTexture = texture end
	function obj:SetSwipeColor(...) self.swipeColor = { ... } end
	function obj:SetDurationText(text, options) self.durationText, self.durationOptions = text, options; text.forbidden = true end
	return obj
end
local settings = Read('Settings.lua')
for _, class in ipairs({ 'ROGUE', 'MONK', 'PRIEST', 'SHAMAN' }) do
	local db = { enableCooldownManager = true, cooldownManagerStyleTrackedBars = true,
		cooldownManagerTrackedBarFontSize = 13, cooldownManagerPowerInfusion = true,
		cooldownManagerWindwalkerHitCombo = false, cooldownManagerWindwalkerHotJS = true }
	local changes, scans = 0, 0
	local reads, listChanged, combat, panelShown, registered = 0, nil, false, true, false
	local ns = { DB = db, Features = { CooldownManager = {
		GetTrackedBarBuffs = function() reads = reads + 1; return { { spellID = 123, name = 'Test Buff', icon = 456 } } end,
		GetTrackedBarColor = function() return 0.32, 0.32, 0.32, 'default' end,
	} }, ApplySettings = function() scans = scans + 1 end,
		FireSettingChanged = function() changes = changes + 1 end }
	local section
	local env = setmetatable({ BetterUIDB = db,
		CreateFrame = function(kind, _, parent)
			local obj = Object(parent)
			if kind == 'CheckButton' then obj.Text = Object(obj)
			elseif kind == 'Slider' then obj.Text, obj.Low, obj.High = Object(obj), Object(obj), Object(obj) end
			return obj
		end,
		UnitClassBase = function() return class end,
		EventRegistry = {
			RegisterCallback = function(_, _, callback) listChanged = callback; registered = true end,
			UnregisterCallback = function() registered = false end,
		},
		InCombatLockdown = function() return combat end,
		C_Spell = { GetSpellTexture = function(id) return id end },
		CreateCollapsibleSection = function()
			section = Object(); section.Content = Object(section)
			function section:SetContentHeight(height) self.height = height end
			return section
		end,
	}, { __index = _G }); env._G = env
	local loader = assert(loadstring(Section(settings, 'local ADDON_NAME, NS = ...', 'local function ParseActionBarIDs(')
		.. '\nreturn function(panel, root)\n' .. Section(settings,
		'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "cooldownManager"',
		'\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "generalUtility"') .. '\nend'))
	setfenv(loader, env)
	local panel = { _buiChecks = {}, IsShown = function() return panelShown end }
	loader('BetterUI', ns)(panel, Object())
	assert(changes == 0 and scans == 0 and db.cooldownManagerTrackedBarFontSize == 13,
		'Constructing CDM controls wrote settings or scanned native frames')
	assert((panel._buiCooldownManagerWindwalker ~= nil) == (class == 'MONK'))
	assert((panel._buiCooldownManagerHitCombo ~= nil) == (class == 'MONK'))
	assert((panel._buiCooldownManagerEarthShield ~= nil) == (class == 'SHAMAN'))
	local height = section.height
	panel._buiRefreshCooldownManagerEnabledState()
	assert(section.height == height and changes == 0 and scans == 0, 'CDM control refresh has side effects')
	panel._buiCooldownManagerTrackedBarFontSize:SetValue(11)
	assert(db.cooldownManagerTrackedBarFontSize == 11 and changes == 1 and scans == 0)
	db.cooldownManagerStyleTrackedBars = false
	panel._buiRefreshCooldownManagerEnabledState()
	assert(not panel._buiCooldownManagerTrackedBarFontSize.enabled)
	assert(panel._buiCooldownManagerPowerInfusion.enabled, 'Bar styling incorrectly disabled aura trackers')
	assert(not panel._buiTrackedBarColorRows[1].Swatch.enabled)
	db.enableCooldownManager = false
	panel._buiRefreshCooldownManagerEnabledState()
	assert(not panel._buiCooldownManagerTenths.enabled and not panel._buiCooldownManagerPowerInfusion.enabled)
	if class == 'SHAMAN' then assert(not panel._buiCooldownManagerEarthShield.enabled) end
	local before = reads
	panelShown = false
	section.Content.scripts.OnHide(section.Content)
	assert(not registered, 'Closed settings kept its CDM list-change listener')
	for i = 1, 20 do listChanged() end
	assert(reads == before, 'Closed settings rebuilt the CDM color list')
	panelShown, combat = true, true
	for i = 1, 20 do listChanged() end
	panel._buiRefreshTrackedBarColors()
	assert(reads == before, 'Combat callback/direct refresh rebuilt CDM controls')
	combat = false; section.Content:Hide()
	for i = 1, 20 do listChanged() end
	assert(reads == before, 'Collapsed CDM section rebuilt hidden colors')
	section.Content:Show(); section.Content.scripts.OnShow(section.Content)
	assert(reads == before + 1 and registered, 'Revealing CDM section failed to refresh/register')
	print('PASS ' .. class .. ' CDM controls: relevant groups, guarded slider, independent dependencies, stable color-list layout')
end

-- Run the actual aura-tracker builders against public native geometry/font
-- samples. Initializers are invoked exactly once, not revisited after setup.
local cdm = Read('CooldownManager.lua')
local viewer = Object()
local item = Object(viewer); item:SetSize(40, 40); item:SetScale(2)
item.Cooldown = Object(item); item.Cooldown.textRegion = Object(item.Cooldown)
item.Cooldown.textRegion:SetScale(3)
viewer.itemFramePool = { EnumerateActive = function()
	local used = false; return function() if not used then used = true; return item end end
end }
local containers, trackerCombat = {}, false
local env = setmetatable({
	CreateFrame = function(kind, _, parent)
		local obj = Object(parent)
		if kind == 'Cooldown' then obj.textRegion = Object(obj) end
		if kind == 'AuraContainer' then
			containers[#containers + 1] = obj
			function obj:AddAuraSlot(_, _, options)
				self.filters = options.candidateFilters
				self.button = Object(self)
				options.initializeFrame(self.button)
			end
			function obj:SetUnit(unit) self.unit = unit end
		end
		return obj
	end,
	InCombatLockdown = function() return trackerCombat end,
	LoadAuraContainer = function() return true end,
	IsSecret = function() return false end,
	GetSpellTexture = function(id) return id end,
	AddCooldownManagerIconArt = function() end,
	ConfigureTrackerCooldown = function() end,
	EnsureCountdownFonts = function() end,
	CreateFont = function() return Object() end,
	Enum = { SecondsFormatterAbbreviation = { OneLetter = 2 }, SecondsFormatterIntervalWhitespace = { StripIgnoreLocale = 2 },
		SecondsFormatterInterval = { Seconds = 0, Days = 3 }, SecondsFormatterRounding = { Truncate = 1 } },
	C_StringUtil = { CreateNumericRuleFormatter = function()
		local formatter = { breakpoints = {} }
		function formatter:AddBreakpoint(rule) self.breakpoints[#self.breakpoints + 1] = rule end
		function formatter:Format(value)
			local selected
			for _, rule in ipairs(self.breakpoints) do if value >= rule.threshold then selected = rule end end
			return selected and string.format(selected.format, value) or ""
		end
		return formatter
	end, CreateSecondsFormatter = function()
		local formatter = {}
		for _, name in ipairs({ 'SetDefaultAbbreviation', 'SetStripIntervalWhitespace', 'SetDesiredUnitCount', 'SetMinInterval', 'SetMaxInterval', 'SetRounding' }) do
			formatter[name] = function(self, value) self[name .. 'Value'] = value end
		end
		return formatter
	end },
	HIT_COMBO_DEFAULT_SIZE = 40, HIT_COMBO_GAP = 4, HIT_COMBO_AURA_ID = 196741,
	EARTH_SHIELD_SPELL_ID = 974, EARTH_SHIELD_SELF_AURA_ID = 383648,
	CDM_SWIPE_TEXTURE = 'Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe',
	POWER_INFUSION_DEFAULT_SIZE = 40, POWER_INFUSION_GAP = 4, POWER_INFUSION_AURA_ID = 10060,
}, { __index = _G }); env._G = env
local loader = assert(loadstring('local hitComboTracker, earthShieldTracker, powerInfusionTracker, hitComboApplicationFormatter, earthShieldApplicationFormatter, earthShieldDurationFormatter\n'
	.. Section(cdm, 'local function GetHitComboApplicationFormatter(', 'local function CreateBloodlustTracker(')
	.. '\nreturn AttachPowerInfusionTracker, AttachHitComboTracker, DetachAuraTracker, function() return powerInfusionTracker, hitComboTracker, earthShieldTracker end'))
setfenv(loader, env)
local attachPI, attachHit, detach, states = loader()
attachPI(viewer); attachHit(viewer)
local pi, hit = states()
assert(pi.container.button.durationCooldown.textRegion.font[2] == 21,
	'PI initializer failed to inherit native countdown rendered-size ratio')
assert(pi.host.scale == 2 and hit.host.scale == 2 and pi.host.width == 40)
assert(pi.host.point[4] * pi.host.scale == -4 and hit.host.point[4] * hit.host.scale == 4,
	'Optional tracker gaps scaled differently on opposite sides')
assert(pi.container.filters.includeSpellIDs[10060] and hit.container.filters.includeSpellIDs[196741])
local count = #containers
attachPI(viewer); attachHit(viewer)
assert(#containers == count, 'Reattach allocated duplicate aura containers')
detach(pi); detach(hit)
assert(not pi.host.shown and not hit.host.shown and not pi.enabled and not hit.enabled)
trackerCombat = true
local beforeEarth = #containers; attachHit(viewer, true)
local _, _, notCreated = states(); assert(not notCreated and #containers == beforeEarth, 'Earth Shield created its native aura container in combat')
trackerCombat = false; attachHit(viewer, true)
local _, _, earth = states()
assert(earth ~= hit and earth.container.filters.includeSpellIDs[974] and earth.container.filters.includeSpellIDs[383648]
	and not earth.container.filters.includeSpellIDs[196741], 'Earth Shield reused the Hit Combo container or wrong aura filter')
assert(earth.container.unit == 'player', 'Earth Shield tracks a target other than the player')
local charges = assert(earth.container.button.applicationOptions.formatter)
assert(charges:Format(0) == '' and charges:Format(1) == '1' and charges:Format(9) == '9',
	'Earth Shield must hide absent charges but retain positive charge counts')
assert(hit.container.button.applicationOptions.formatter:Format(0) == '0', 'Earth Shield zero-charge policy changed Hit Combo')
assert(earth.host.point[4] * earth.host.scale == 4 and earth.host.width == 40)
assert(earth.container.button.durationText and earth.container.button.applicationText and earth.container.button.durationCooldown,
	'Earth Shield must bind the native swipe, independent duration text and charges')
assert(earth.container.button.durationCooldown.hideCountdownNumbers,
	'Earth Shield shows a duplicate countdown underneath the charges')
assert(earth.container.button.durationCooldown.reverse == true,
	'Earth Shield shades the wrong sector compared with the native Buff CDM reverse=true template')
assert(earth.container.button.durationCooldown.swipeTexture == env.CDM_SWIPE_TEXTURE
	and earth.container.button.durationCooldown.swipeColor[4] == 0.7,
	'Earth Shield shading differs from the native buff swipe texture and opacity')
assert(earth.container.button.applicationText.parent.level > earth.container.button.durationCooldown.level,
	'Earth Shield swipe shades the charge text')
assert(earth.container.button.durationText.fontObject == earth.countdownFont
	and earth.countdownFont.font[1] == 'native-font' and earth.countdownFont.font[2] == 21,
	'Earth Shield duration does not match the native buff countdown font and effective size')
assert(earth.container.button.applicationText.parent.level < earth.container.button.durationText.parent.level,
	'Earth Shield stacks render above duration instead of matching native buff icons')
local durationOptions = earth.container.button.durationOptions
assert(durationOptions and durationOptions.textColor == nil, 'Earth Shield still applies a duration visibility threshold')
local durationFormatter = durationOptions.textFormatter
assert(durationFormatter.SetStripIntervalWhitespaceValue == env.Enum.SecondsFormatterIntervalWhitespace.StripIgnoreLocale
	and durationFormatter.SetDefaultAbbreviationValue == env.Enum.SecondsFormatterAbbreviation.OneLetter
	and durationFormatter.SetDesiredUnitCountValue == 1,
	'Earth Shield native formatter retains spaces or expands the time suffix')
local earthContainers = #containers; attachHit(viewer, true); assert(#containers == earthContainers)
function item.Cooldown.textRegion:GetFont() return 'updated-native-font', 16, 'OUTLINE' end
attachHit(viewer, true)
assert(earth.container.button.durationText.forbidden and earth.countdownFont.font[1] == 'updated-native-font'
	and earth.countdownFont.font[2] == 24,
	'Earth Shield retained stale font metrics after native viewer styling changed')
detach(earth); assert(not earth.host.shown and not earth.container.enabled)
local class, learned, enabled = 'SHAMAN', true, true
env.UnitClassBase = function() return class end
env.GetDB = function() return { cooldownManagerShamanEarthShield = enabled } end
env.IsSpellKnown = function(id) return learned and id == 974 end
local gateLoader = assert(loadstring(Section(cdm, 'local function EarthShieldTrackerEnabled()', 'local function PowerInfusionTrackerEnabled()') .. '\nreturn EarthShieldTrackerEnabled'))
setfenv(gateLoader, env); local earthEnabled = gateLoader()
assert(earthEnabled()); class = 'MONK'; assert(not earthEnabled())
class, learned = 'SHAMAN', false; assert(not earthEnabled())
learned, enabled = true, false; assert(not earthEnabled())
print('PASS CDM optional trackers: native-scaled gaps, PI countdown metrics at initialization, whitelist filters, reattach reuse, detach')
