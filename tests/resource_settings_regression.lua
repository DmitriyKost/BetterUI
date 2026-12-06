-- Exercise the actual resource UI builders and shared slider/checkbox callbacks.
-- lua tests/resource_settings_regression.lua Core/Settings.lua
local file = assert(io.open(arg[1] or 'Core/Settings.lua'))
local source = file:read('*a'); file:close()
local helpersEnd = assert(source:find('local function ParseActionBarIDs(', 1, true))
local sectionsStart = assert(source:find('\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "continuousResources"', 1, true))
local sectionsEnd = assert(source:find('\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "characterWindow"', sectionsStart, true))
local function Copy(value)
	if type(value) ~= 'table' then return value end
	local copy = {}; for key, child in pairs(value) do copy[key] = Copy(child) end
	return copy
end
local function Equal(left, right)
	if type(left) ~= type(right) then return false end
	if type(left) ~= 'table' then return left == right end
	for key, value in pairs(left) do if not Equal(value, right[key]) then return false end end
	for key in pairs(right) do if left[key] == nil then return false end end
	return true
end
local options = {
	MONK = 'enableChiBar', ROGUE = 'enableComboPointBar', DRUID = 'enableComboPointBar',
	PALADIN = 'enableClassResourceBar', MAGE = 'enableClassResourceBar', WARLOCK = 'enableClassResourceBar',
	DEATHKNIGHT = 'enableClassResourceBar', EVOKER = 'enableClassResourceBar',
	SHAMAN = 'enableMaelstromWeaponBar',
}
for _, class in ipairs({ 'MONK', 'ROGUE', 'DRUID', 'PALADIN', 'MAGE', 'WARLOCK', 'DEATHKNIGHT', 'EVOKER',
	'WARRIOR', 'HUNTER', 'SHAMAN', 'PRIEST', 'DEMONHUNTER' }) do
	local objects, sections = {}, {}
	local writes, applies, dimensions, requests, editOpens = 0, 0, 0, 0, 0
	local combat = false
	local radios
	local bladeEnables, bladeDisables, bladeRequests = 0, 0, 0
	local gradientRefreshes = 0
	local envenomEnables, envenomDisables, envenomRequests = 0, 0, 0
	local current = { width = 206, healthHeight = 14, powerHeight = 18, customLayout = true }
	local db = {
		enablePersonalResourceBars = false, personalResourceHealth = true, personalResourcePower = true,
		personalResourceAltPower = true, personalResourceHealthShowValue = true, personalResourceHealthShowPercent = false,
		personalResourcePowerShowValue = true, personalResourcePowerShowPercent = false,
		enableChiBar = true, enableComboPointBar = false, enableClassResourceBar = false,
		segmentedResourceBarWidth = 237, segmentedResourceBarHeight = 17, segmentedResourceBarSpacing = 0,
		enableStaggerBar = false, staggerBarWidth = 188, staggerBarHeight = 16, staggerBarFontSize = 11,
		enableStatueKill = true, enableRoguePoisonReminder = false, roguePoisonUsePvPSuggestions = true,
		enableBladeFlurryBar = false, bladeFlurryBarHeight = 10,
		roguePoisonReminderLocked = false, unrelatedAccountSetting = { nested = 'preserve me' },
	}
	local original = Copy(db)
	local function Object(kind, parent, template)
		local object = { kind = kind, parent = parent, template = template, scripts = {}, enabled = true }
		setmetatable(object, { __index = function(_, key)
			if key:match('^[A-Z]') then return function() end end
		end })
		objects[#objects + 1] = object
		function object:CreateFontString() return Object('FontString', self) end
		function object:SetText(text) self.text = text end
		function object:GetText() return self.text or '' end
		function object:IsVisible() return self.visible ~= false end
		function object:SetEnabled(enabled)
			assert(type(enabled) == 'boolean', 'Non-boolean enabled state')
			self.enabled = enabled
		end
		function object:SetChecked(checked) self.checked = checked end
		function object:GetChecked() return self.checked end
		function object:SetScript(event, callback) self.scripts[event] = callback end
		function object:HookScript(event, callback)
			local prior = self.scripts[event]
			self.scripts[event] = function(self, ...)
				if prior then prior(self, ...) end
				callback(self, ...)
			end
		end
		function object:SetMinMaxValues(low, high) self.low, self.high, self.value = low, high, low end
		function object:SetValue(value)
			value = math.max(self.low, math.min(self.high, value))
			if value == self.value then return end
			self.value = value
			if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
		end
		function object:GetValue() return self.value end
		function object:HasFocus() return self.focused == true end
		function object:ClearFocus()
			local focused = self.focused
			self.focused = false
			if focused and self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
		end
		if kind == 'Slider' then
			object.Text, object.Low, object.High = Object('FontString'), Object('FontString'), Object('FontString')
		elseif kind == 'CheckButton' then object.Text = Object('FontString') end
		return object
	end
	local ns = {
		DB = db, Features = { PersonalResourceBars = {
			RequestBlizzardComponents = function() requests = requests + 1 end,
			RefreshEnergyGradient = function() gradientRefreshes = gradientRefreshes + 1 end,
		}, BladeFlurryBar = {
			Enable = function() bladeEnables = bladeEnables + 1 end,
			Disable = function() bladeDisables = bladeDisables + 1 end,
			RequestPrerequisites = function() bladeRequests = bladeRequests + 1 end,
		}, EnvenomBar = {
			Enable = function() envenomEnables = envenomEnables + 1 end,
			Disable = function() envenomDisables = envenomDisables + 1 end,
			RequestPrerequisites = function() envenomRequests = envenomRequests + 1 end,
		} },
		ApplySettings = function() applies = applies + 1 end,
		FireSettingChanged = function() writes = writes + 1 end,
		GetPersonalResourceDimensions = function() return current end,
		ApplyPersonalResourceDimensions = function() dimensions = dimensions + 1 end,
		Print = function() end,
	}
	local env = setmetatable({
		BetterUIDB = db, CreateFrame = function(kind, _, parent, template) return Object(kind, parent, template) end,
		UnitClassBase = function() return class end,
		InCombatLockdown = function() return combat end,
		UnitPower = function() error('Settings queried live resources') end,
		EditModeManagerFrame = {},
		ShowUIPanel = function() editOpens = editOpens + 1 end,
		MenuUtil = { CreateContextMenu = function(owner, buildMenu)
			radios = {}
			buildMenu(owner, { CreateRadio = function(_, label, selected, callback)
				radios[#radios + 1] = { label = label, selected = selected, callback = callback }
			end })
		end },
		CreateCollapsibleSection = function(_, _, key, title)
			assert(not sections[key], 'Duplicate section key')
			local section = Object('Section')
			section.Content, section.title = Object('Frame'), title
			function section:SetContentHeight(value) self.height = value end
			sections[key] = section
			return section
		end,
	}, { __index = _G })
	env._G = env
	local loader = assert(loadstring(source:sub(1, helpersEnd - 1)
		.. '\nreturn function(panel, root)\n' .. source:sub(sectionsStart, sectionsEnd - 1) .. '\nend'))
	setfenv(loader, env)
	local build = loader('BetterUI', ns)
	local panel = { _buiChecks = {} }
	build(panel, Object('Frame'))
	assert(Equal(db, original) and writes == 0 and applies == 0 and dimensions == 0 and requests == 0,
		class .. ': constructing settings wrote saved values or refreshed resources')
	local checks, sliders = {}, {}
	for _, check in ipairs(panel._buiChecks) do
		assert(not checks[check._key], 'Duplicate setting control ' .. check._key)
		checks[check._key] = check
	end
	for _, object in ipairs(objects) do
		if object.kind == 'Slider' then sliders[object._key] = object end
	end
	for _, key in ipairs({ 'enableChiBar', 'enableComboPointBar', 'enableClassResourceBar', 'enableMaelstromWeaponBar' }) do
		assert((checks[key] ~= nil) == (key == options[class]), class .. ': irrelevant resource checkbox shown')
	end
	assert((sections.brewmaster ~= nil) == (class == 'MONK'), 'Brewmaster controls shown for another class')
	assert((sections.rogue ~= nil) == (class == 'ROGUE'), 'Poison controls shown for another class')
	assert((sections.bladeFlurry ~= nil) == (class == 'ROGUE'), 'Blade Flurry controls shown for another class')
	assert((sections.envenom ~= nil) == (class == 'ROGUE'), 'Envenom controls shown for another class')
	assert((sections.assassinationCounter ~= nil) == (class == 'ROGUE'), 'Enemy counter controls shown for another class')
	assert((checks.enableEnvenomBar ~= nil) == (class == 'ROGUE'), 'Envenom opt-in missing or exposed to another class')
	assert((sections.segmentedResources ~= nil) == (options[class] ~= nil))
	assert(checks.personalResourceEnergyBelowSegments ~= nil, class .. ': shared primary layout control is missing')
	assert((checks.personalResourceEnergyGradient ~= nil) == (class == 'ROGUE' or class == 'MONK'), 'Energy gradient exposed to an unrelated class')
	if checks.personalResourceEnergyGradient then assert(not checks.personalResourceEnergyGradient.enabled and not checks.personalResourceEnergyGradient:GetChecked()) end
	assert(not checks.personalResourceHealth.enabled and not checks.personalResourceHealthShowValue.enabled,
		'Inactive native styling left dependent controls enabled')
	assert(not sliders.personalResourceHealthFontSize.enabled and not sliders.personalResourcePowerFontSize.enabled,
		'Disabled personal styling left text-size controls enabled')
	if options[class] then
		assert(sliders.segmentedResourceBarWidth.enabled == (db[options[class]] == true),
			class .. ': unrelated class toggles enabled segmented size controls')
	end
	local function Click(check, value)
		assert(check.enabled, 'User clicked a disabled control')
		check:SetChecked(value)
		check.scripts.OnClick(check)
	end
	if class == 'ROGUE' then
		assert(not sliders.bladeFlurryBarHeight.enabled)
		assert(not sliders.bladeFlurryBarFontSize.enabled)
		Click(checks.enableBladeFlurryBar, true)
		assert(bladeRequests == 1 and bladeEnables == 1 and sliders.bladeFlurryBarHeight.enabled)
		sliders.bladeFlurryBarHeight:SetValue(16)
		assert(db.bladeFlurryBarHeight == 16 and bladeEnables == 2)
		sliders.bladeFlurryBarFontSize:SetValue(9)
		assert(db.bladeFlurryBarFontSize == 9 and bladeEnables == 3)
		local alignment
		for _, object in ipairs(objects) do
			if object.parent == sections.bladeFlurry.Content and object.text == 'Text alignment: right' then alignment = object end
		end
		assert(alignment and alignment.enabled)
		alignment.scripts.OnClick(alignment)
		assert(#radios == 3 and radios[3].selected())
		radios[2].callback()
		assert(db.bladeFlurryBarTextAlignment == 'CENTER' and alignment.text == 'Text alignment: center')
		local before = bladeEnables
		combat = true; radios[1].callback(); combat = false
		assert(db.bladeFlurryBarTextAlignment == 'CENTER' and bladeEnables == before)
		sections.bladeFlurry.Content.visible = false; radios[1].callback()
		assert(db.bladeFlurryBarTextAlignment == 'CENTER')
		sections.bladeFlurry.Content.visible = true
		Click(checks.enableBladeFlurryBar, false)
		assert(not sliders.envenomBarHeight.enabled and not sliders.envenomBarFontSize.enabled)
		Click(checks.enableEnvenomBar, true)
		assert(envenomRequests == 1 and envenomEnables == 1 and sliders.envenomBarHeight.enabled)
		sliders.envenomBarHeight:SetValue(7); sliders.envenomBarFontSize:SetValue(8)
		assert(db.envenomBarHeight == 7 and db.envenomBarFontSize == 8 and envenomEnables == 3)
		assert(db.bladeFlurryBarHeight == 16 and db.bladeFlurryBarFontSize == 9,
			'Envenom sliders overwrote independent Blade Flurry choices')
		for _, object in ipairs(objects) do
			if object.parent == sections.envenom.Content and object.text == 'Text alignment: right' then alignment = object end
		end
		alignment.scripts.OnClick(alignment); radios[2].callback()
		assert(db.envenomBarTextAlignment == 'CENTER' and alignment.text == 'Text alignment: center')
		local beforeEnvenom = envenomEnables
		combat = true; radios[1].callback(); combat = false
		sections.envenom.Content.visible = false; radios[1].callback(); sections.envenom.Content.visible = true
		assert(db.envenomBarTextAlignment == 'CENTER' and envenomEnables == beforeEnvenom)
		Click(checks.enableEnvenomBar, false)
		assert(envenomDisables == 1 and not sliders.envenomBarHeight.enabled)
		assert(bladeDisables == 1 and not sliders.bladeFlurryBarHeight.enabled and db.bladeFlurryBarHeight == 16)
		assert(not sliders.bladeFlurryBarFontSize.enabled and db.bladeFlurryBarFontSize == 9)
	end
	Click(checks.enablePersonalResourceBars, true)
	assert(requests == 1 and dimensions == 0, 'Explicit styling toggle lost or duplicated visibility request')
	assert(checks.personalResourceHealth.enabled and sliders.personalResourceWidth.enabled)
	if checks.personalResourceEnergyGradient then
		assert(checks.personalResourceEnergyGradient.enabled)
		local beforeApplies, beforeWrites, beforeRequests = applies, writes, requests
		Click(checks.personalResourceEnergyGradient, true)
		assert(db.personalResourceEnergyGradient and gradientRefreshes == 1 and applies == beforeApplies
			and writes == beforeWrites and requests == beforeRequests, 'Gradient toggle invoked global settings/layout synchronization')
		Click(checks.personalResourceEnergyGradient, false)
		assert(db.personalResourceEnergyGradient == false and gradientRefreshes == 2)
		db.personalResourcePower = false; panel._buiRefreshPRDSizes(); assert(not checks.personalResourceEnergyGradient.enabled)
		db.personalResourcePower = true; panel._buiRefreshPRDSizes()
	end
	assert(sliders.personalResourceWidth.value == 206 and db.personalResourceWidth == nil,
		'Native width display forced a saved override or lost 1-unit precision')
	local before = writes
	panel._buiRefreshPRDSizes()
	if panel._buiRefreshStaggerEnabledState then panel._buiRefreshStaggerEnabledState() end
	if panel._buiRefreshSegmentedEnabledState then panel._buiRefreshSegmentedEnabledState() end
	assert(writes == before and dimensions == 0 and requests == 1, 'Refreshing settings has runtime side effects')
	sliders.personalResourceWidth:SetValue(207)
	assert(db.personalResourceWidth == 207 and dimensions == 1, 'Width drag did not apply exact character override')
	local box = sliders.personalResourceWidth._valueBox
	box.focused, box.text = true, '206'
	box.scripts.OnEnterPressed(box)
	assert(db.personalResourceWidth == 206 and dimensions == 2, 'Numeric width entry did not persist 206')
	Click(checks.personalResourceHealth, false)
	assert(not checks.personalResourceHealthShowValue.enabled and checks.personalResourcePowerShowValue.enabled,
		'Health dependency incorrectly changed resource-text controls')
	current.customLayout = false
	panel._buiRefreshPRDSizes()
	assert(not sliders.personalResourceWidth.enabled, 'Preset layout exposed unsupported size editing')
	local explained = false
	for _, object in ipairs(objects) do
		if type(object.text) == 'string' and object.text:find('preset', 1, true) then explained = true end
	end
	assert(explained, 'Preset lock has no visible explanation')
	if options[class] then
		Click(checks[options[class]], true)
		assert(sliders.segmentedResourceBarWidth.enabled, 'Applicable resource did not enable shared appearance')
		sliders.segmentedResourceBarWidth:SetValue(241)
		assert(db.segmentedResourceBarWidth == 241 and db.unrelatedAccountSetting.nested == 'preserve me')
	end
	if class == 'MONK' then
		Click(checks.enableStaggerBar, true)
		assert(sliders.staggerBarHeight.enabled and not checks.personalResourceAltPower.enabled,
			'Enhanced Stagger and native secondary styling controls conflict')
	elseif class == 'PRIEST' then
		db.enableStaggerBar = true -- Imported, inapplicable legacy preference.
		panel._buiRefreshPRDSizes()
		assert(checks.personalResourceAltPower.enabled, 'Monk preference disabled Priest secondary styling')
	end
	print('PASS ' .. class .. ' resource settings: relevant controls, side-effect-free refresh, parent dependencies, exact sizes, preserved preferences')
end
