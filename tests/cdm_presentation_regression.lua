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
	function obj:SetHeight(height) self.height = height end
	function obj:GetHeight() return self.height or 0 end
	function obj:SetShown(shown) self.shown = shown end
	function obj:SetTexture(texture) self.texture = texture end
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
	function obj:SetDrawSwipe(value) self.drawSwipe = value end
	function obj:SetIcon(icon) self.icon = icon end
	function obj:SetDurationText(text, options) self.durationText, self.durationOptions = text, options; text.forbidden = true end
	return obj
end
local settings = Read('Core/Settings.lua')
for _, class in ipairs({ 'ROGUE', 'MONK', 'PRIEST', 'SHAMAN' }) do
	local activeSpec = class == 'ROGUE' and 260 or class == 'MONK' and 269 or 1
	local db = { enableCooldownManager = true, cooldownManagerStyleTrackedBars = true,
		cooldownManagerTrackedBarFontSize = 13, cooldownManagerPowerInfusion = true,
		cooldownManagerWindwalkerHitCombo = false, cooldownManagerWindwalkerHotJS = true }
	local changes, scans = 0, 0
	local previews, previewStops, soundRefreshes = 0, 0, 0
	local reloads = 0
	local styledGuides = 0
	local reads, listChanged, combat, panelShown, registered = 0, nil, false, true, false
	local ns = { DB = db, Features = { CooldownManager = {
		GetTrackedBarBuffs = function() reads = reads + 1; return { { spellID = 123, name = 'Test Buff', icon = 456 } } end,
		GetTrackedBarColor = function() return 0.32, 0.32, 0.32, 'default' end,
	} }, ApplySettings = function() scans = scans + 1 end,
		FireSettingChanged = function() changes = changes + 1 end }
	ns.RollTheBonesSound = { Preview = function() previews = previews + 1 end,
		StopPreview = function() previewStops = previewStops + 1 end }
	ns.CooldownIconStyle = { StyleOwned = function(_, host, icon, mask, trim, inset, buffStyle)
		assert(host.width == 36 and mask and trim and inset == 2 and buffStyle)
		styledGuides = styledGuides + 1
	end }
	local section
	local env = setmetatable({ BetterUIDB = db,
		CreateFrame = function(kind, _, parent)
			local obj = Object(parent)
			if kind == 'CheckButton' then obj.Text = Object(obj)
			elseif kind == 'Slider' then obj.Text, obj.Low, obj.High = Object(obj), Object(obj), Object(obj) end
			return obj
		end,
		UnitClassBase = function() return class end,
		GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return activeSpec end,
		EventRegistry = {
			RegisterCallback = function(_, _, callback) listChanged = callback; registered = true end,
			UnregisterCallback = function() registered = false end,
		},
		InCombatLockdown = function() return combat end,
		ReloadUI = function() reloads = reloads + 1 end,
		C_Spell = { GetSpellTexture = function(id) return id end },
		CreateCollapsibleSection = function()
			section = Object(); section.Content = Object(section)
			function section:SetContentHeight(height) self.height = height end
			return section
		end,
	}, { __index = _G }); env._G = env
	local loader = assert(loadstring(Section(settings, 'local ADDON_NAME, NS = ...', 'local function ParseActionBarIDs(')
		.. '\n' .. Section(settings, 'local function ActiveSettingsSpec()', 'local SECTION_SPECS')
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
	assert((panel._buiCooldownManagerRollTheBones ~= nil) == (class == 'ROGUE'))
	assert((panel._buiOpportunityGlow ~= nil) == (class == 'ROGUE'))
	assert(#panel._buiBuffCDMPreview == 3 and panel._buiBuffCDMPreview[1].Artwork.texture,
		'Buff CDM preview still contains a text placeholder instead of icon samples')
	assert(styledGuides == ((class == 'ROGUE' or class == 'MONK') and 5 or 4), 'Preview skips shared CDM styling')
	if class == 'ROGUE' then
		assert(not panel._buiAncientArtsGlow.shown and panel._buiCooldownManagerRollTheBones.shown)
		activeSpec = 261; panel._buiRefreshCooldownSpec()
		assert(panel._buiAncientArtsGlow.shown and not panel._buiCooldownManagerRollTheBones.shown and not panel._buiRTBVolume.shown,
			'Subtlety displays Outlaw controls or hides Ancient Arts')
		activeSpec = 259; panel._buiRefreshCooldownSpec()
		assert(not panel._buiAncientArtsGlow.shown and not panel._buiOpportunityGlow.shown)
		activeSpec = 260; panel._buiRefreshCooldownSpec()
	elseif class == 'MONK' then
		activeSpec = 268; panel._buiRefreshCooldownSpec()
		assert(not panel._buiCooldownManagerHitCombo.shown and not panel._buiCooldownManagerWindwalker.shown)
		activeSpec = 269; panel._buiRefreshCooldownSpec()
		assert(panel._buiCooldownManagerHitCombo.shown and panel._buiCooldownManagerWindwalker.shown)
	end
	assert(#panel._buiCenteredCooldownRows == 3, 'Missing per-viewer centering controls')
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
	for _, check in ipairs(panel._buiCenteredCooldownRows) do assert(not check.enabled) end
	assert(panel._buiSquareCooldownIcons, 'Missing shared square-style control')
	-- Appearance is shared with Custom Utility even when CDM enhancements are
	-- disabled. The callback saves before reloading and performs no live apply.
	local oldScans, oldChanges = scans, changes
	panel._buiSquareCooldownIcons:SetChecked(true)
	panel._buiSquareCooldownIcons.scripts.OnClick(panel._buiSquareCooldownIcons)
	assert(db.squareCooldownIcons and reloads == 1 and scans == oldScans and changes == oldChanges)
	panel._buiRefreshCooldownManagerEnabledState()
	assert(panel._buiSquareCooldownIconBorders.enabled)
	panel._buiSquareCooldownIconBorders:SetChecked(true)
	panel._buiSquareCooldownIconBorders.scripts.OnClick(panel._buiSquareCooldownIconBorders)
	assert(db.squareCooldownIconBorders == true and reloads == 2)
	panel._buiSquareCooldownIcons:SetChecked(false)
	panel._buiSquareCooldownIcons.scripts.OnClick(panel._buiSquareCooldownIcons)
	assert(db.squareCooldownIcons == false and reloads == 3)
	panel._buiRefreshCooldownManagerEnabledState()
	assert(not panel._buiSquareCooldownIconBorders.enabled and db.squareCooldownIconBorders == true)
	if class == 'ROGUE' then assert(not panel._buiCooldownManagerRollTheBones.enabled and not panel._buiOpportunityGlow.enabled) end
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
	if class == 'ROGUE' then
		assert(not panel._buiRTBVolume.enabled and #panel._buiRTBSoundChecks == 2)
		db.enableCooldownManager, db.cooldownManagerOutlawRollTheBones = true, true
		panel._buiRefreshCooldownManagerEnabledState()
		assert(panel._buiRTBVolume.enabled and panel._buiRTBSoundChecks[1].enabled and panel._buiRTBSoundChecks[2].enabled)
		ns.Features.CooldownManager._enabled = true
		ns.Features.CooldownManager.Enable = function() soundRefreshes = soundRefreshes + 1 end
		panel._buiRTBVolume:SetValue(40)
		assert(db.cooldownManagerRTBSoundVolume == 40 and soundRefreshes == 1 and scans == 0)
		panel._buiRTBPreview.scripts.OnClick()
		assert(previews == 1)
		panel._buiRTBPreview.parent.scripts.OnHide(panel._buiRTBPreview.parent)
		assert(previewStops == 1)
	else assert(not panel._buiRTBVolume and not panel._buiRTBPreview) end
	print('PASS ' .. class .. ' CDM controls: relevant groups, guarded slider, independent dependencies, stable color-list layout')
end

-- Run the actual aura-tracker builders against public native geometry/font
-- samples. Initializers are invoked exactly once, not revisited after setup.
local cdm = Read('Modules/Cooldowns/CooldownManager.lua')
local viewer = Object()
local item = Object(viewer); item:SetSize(40, 40); item:SetScale(2)
item.Cooldown = Object(item); item.Cooldown.textRegion = Object(item.Cooldown)
item.Cooldown.textRegion:SetScale(3)
viewer.itemFramePool = { EnumerateActive = function()
	local used = false; return function() if not used then used = true; return item end end
end }
local containers, trackerCombat = {}, false
local env = setmetatable({
	NS = {},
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
	CDM_SWIPE_TEXTURE = 'Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe',
	POWER_INFUSION_DEFAULT_SIZE = 40, POWER_INFUSION_GAP = 4, POWER_INFUSION_AURA_ID = 10060,
}, { __index = _G }); env._G = env
local loader = assert(loadstring('local hitComboTracker, powerInfusionTracker, hitComboApplicationFormatter\n'
	.. Section(cdm, 'local function GetHitComboApplicationFormatter(', 'local function CreateBloodlustTracker(')
	.. '\nreturn AttachPowerInfusionTracker, AttachHitComboTracker, DetachAuraTracker, function() return powerInfusionTracker, hitComboTracker end'))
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
print('PASS CDM optional trackers: native-scaled gaps, PI countdown metrics at initialization, whitelist filters, reattach reuse, detach')

-- Exercise real managed-icon constructors with the square helper's recharge
-- behavior. Timer-only HotJS layers MUST undo its generic swipe enablement.
env.NS.CooldownIconStyle = {
	StyleOwned = function(_, parent, icon, mask, trim, inset)
		icon.squareInset = inset; icon.squareParent = parent
		if trim then trim:Hide() end
	end,
	StyleCooldown = function(_, cooldown, anchor, native, initializing, textOffset)
		cooldown.squareAnchor = anchor
		cooldown.textLayerOffset = textOffset
		cooldown:SetDrawSwipe(true)
	end,
}
local art = assert(loadstring(Section(cdm, 'local function AddCooldownManagerIconArt(', 'local function ConfigureTrackerFont(')
	.. '\nreturn AddCooldownManagerIconArt'))
setfenv(art, env); env.AddCooldownManagerIconArt = art()
local hitButton = Object(Object())
-- Use the actual Hit Combo initializer with the actual shared art helper.
local hitInit = assert(loadstring(Section(cdm, 'local function InitializeHitComboButton(', 'local function InitializePowerInfusionButton(')
	.. '\nreturn InitializeHitComboButton'))
env.GetHitComboApplicationFormatter = function() return nil end
setfenv(hitInit, env); hitInit()(hitButton)
assert(hitButton.icon.squareInset == 2, 'Hit Combo has a wider/taller art footprint than native Buff CDM')
assert(hitButton.applicationText.parent.level > hitButton.level + 4, 'Hit Combo counts are below square borders')
env.PositionCountdownText = function(cooldown, offset) cooldown.textOffset = offset end
env.DECIMAL_THRESHOLD = 10
local hotInit = assert(loadstring(Section(cdm, 'local function InitializeAuraTimerButton(', 'local function AddAuraSlot(')
	.. '\nreturn InitializeAuraTimerButton'))
setfenv(hotInit, env); local InitializeHotJS = hotInit()
for _, managed in ipairs({ false, true }) do
	local button = Object(Object())
	InitializeHotJS(button, 'native-countdown', 0, managed, managed and 3 or 1)
	local cooldown = button.durationCooldown
	assert(cooldown.drawSwipe == managed, 'Timer-only HotJS layers stacked extra dark swipes')
	assert(cooldown.squareAnchor == button.icon, 'HotJS swipe extends over its square icon/border')
	assert(cooldown.reverse and cooldown.swipeColor[4] == .7, 'HotJS swipe differs from native buff swipe')
	assert(cooldown.textLayerOffset == (managed and 10 or 0), 'Regular countdown was raised above the opaque Unity layer')
	if managed then assert(button.icon.squareInset == 2, 'Unity artwork differs from the native buff inset') end
end
print('PASS HotJS/Hit Combo: native-size square footprint, foreground count, single managed swipe, text-only layers never shade, and icon-bounded cooldown geometry')
