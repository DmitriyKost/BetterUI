-- Enables only the Blizzard Personal Resource Display settings required by an
-- active BetterUI replacement. The active Edit Mode layout remains the source
-- of truth so its controls accurately reflect the resulting configuration.

local _, NS = ...

local PRD_CVAR = "nameplateShowSelf"
local eventFrame = CreateFrame("Frame")
local refreshQueued = false
local featureNames = { "StaggerBar", "ManaTeaBar", "MaelstromWeaponBar", "ChiBar", "ComboPointBar", "ClassResourceBar", "PersonalResourceBars" }
local editModeSizeBaseline

local function IsEditing()
	local manager = _G.EditModeManagerFrame
	return manager and manager.IsEditModeActive and manager:IsEditModeActive()
end

local function IsPublic(value)
	return not issecretvalue or not issecretvalue(value)
end

local function EnablePersonalResourceDisplayCVar()
	if not C_CVar or not C_CVar.GetCVarBool or not C_CVar.SetCVar then return false end
	local enabled = C_CVar.GetCVarBool(PRD_CVAR)
	if not IsPublic(enabled) then return false end
	if enabled then return true end
	local success = C_CVar.SetCVar(PRD_CVAR, "1")
	return IsPublic(success) and success == true
end

local function GetRequiredSettings(requirements)
	local settingEnum = Enum and Enum.EditModePersonalResourceDisplaySetting
	if not settingEnum then return nil end
	local required = {}
	if requirements.health then required[settingEnum.HideHealth] = 0 end
	if requirements.power then required[settingEnum.HidePower] = 0 end
	if requirements.altPower then required[settingEnum.HideAltPower] = 0 end
	if requirements.classInfo then required[settingEnum.HideClassInfo] = 0 end
	return required
end

local function ReadActiveLayout()
	if not C_EditMode or not C_EditMode.GetLayouts or not C_EditMode.SaveLayouts
		or not Enum or not Enum.EditModeSystem then return nil end
	local layouts = C_EditMode.GetLayouts()
	if not IsPublic(layouts) or type(layouts) ~= "table" or type(layouts.layouts) ~= "table" then return nil end
	local activeLayout = layouts.activeLayout
	if not IsPublic(activeLayout) or type(activeLayout) ~= "number" then return nil end
	local presetCount = Enum.EditModePresetLayoutsMeta and Enum.EditModePresetLayoutsMeta.NumValues
	if type(presetCount) ~= "number" then return nil end
	-- GetLayouts contains custom layouts only; activeLayout includes presets.
	-- Native presets already show every component and are not writable layouts.
	if activeLayout <= presetCount then return layouts, nil, false end
	local layout = layouts.layouts[activeLayout - presetCount]
	if type(layout) ~= "table" or type(layout.systems) ~= "table" then return nil end
	for _, systemInfo in ipairs(layout.systems) do
		if IsPublic(systemInfo.system) and systemInfo.system == Enum.EditModeSystem.PersonalResourceDisplay then
			return layouts, systemInfo.settings, true
		end
	end
end

local function UpdateActiveLayout(requirements, rawSettings)
	local layouts, settings, custom = ReadActiveLayout()
	if not layouts then return false end
	if not custom then return true end -- Immutable native presets retain native sizes.
	if type(settings) ~= "table" then return false end
	local required = GetRequiredSettings(requirements or {})
	if not required then return false end
	for setting, value in pairs(rawSettings or {}) do required[setting] = value end
	local settingEnum = Enum.EditModePersonalResourceDisplaySetting
	local visibilityEnum = Enum.PersonalResourceDisplayVisibleSetting
	local changed = false
	local seen = {}
	for _, settingInfo in ipairs(settings) do
		local setting, value = settingInfo.setting, settingInfo.value
		if IsPublic(setting) and IsPublic(value) then
			seen[setting] = true
			local wanted = required[setting]
			if wanted ~= nil and value ~= wanted then
				settingInfo.value = wanted
				changed = true
			elseif requirements and setting == settingEnum.VisibleSetting and visibilityEnum
				and value == visibilityEnum.Hidden then
				settingInfo.value = visibilityEnum.Always
				changed = true
			end
		end
	end
	for setting, value in pairs(rawSettings or {}) do
		if not seen[setting] then
			settings[#settings + 1] = { setting = setting, value = value }
			changed = true
		end
	end
	if changed then C_EditMode.SaveLayouts(layouts) end
	return true
end

function NS.EnsurePersonalResourceDisplay(requirements)
	if InCombatLockdown() or IsEditing() then return false end
	requirements = requirements or {}
	local cvarReady = EnablePersonalResourceDisplayCVar()
	local layoutReady = UpdateActiveLayout(requirements)
	return cvarReady and layoutReady
end

local sizeSpecs = {
	{ key = "personalResourceWidth", field = "width", setting = "BarWidth", minimum = 100, maximum = 300, step = 20, fallback = 200 },
	{ key = "personalResourceHealthHeight", field = "healthHeight", setting = "HealthBarHeight", minimum = 10, maximum = 30, step = 1, fallback = 15 },
	{ key = "personalResourcePowerHeight", field = "powerHeight", setting = "PowerBarHeight", minimum = 10, maximum = 30, step = 1, fallback = 15 },
}

local function ApplyLiveDimensions(db)
	local frame = _G.PersonalResourceDisplayFrame
	if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
	local width = tonumber(db.personalResourceWidth)
	local healthHeight = tonumber(db.personalResourceHealthHeight)
	local powerHeight = tonumber(db.personalResourcePowerHeight)
	if width then width = math.max(100, math.min(300, width)) end
	if healthHeight then healthHeight = math.max(10, math.min(30, healthHeight)) end
	if powerHeight then powerHeight = math.max(10, math.min(30, powerHeight)) end
	if width and frame.SetBarWidth then frame:SetBarWidth(width / 2) end
	if healthHeight and frame.SetHealthBarHeight then frame:SetHealthBarHeight(healthHeight) end
	if powerHeight and frame.SetPowerBarHeight then frame:SetPowerBarHeight(powerHeight) end
end

function NS.GetPersonalResourceDimensions()
	local _, settings, custom = ReadActiveLayout()
	local current = { customLayout = custom == true }
	local frame = _G.PersonalResourceDisplayFrame
	local settingEnum = Enum and Enum.EditModePersonalResourceDisplaySetting
	for _, spec in ipairs(sizeSpecs) do
		local value, setting = nil, settingEnum and settingEnum[spec.setting]
		if setting and frame and frame.GetSettingValue and (not frame.IsInitialized or frame:IsInitialized())
			and (not frame.HasSetting or frame:HasSetting(setting)) then
			value = frame:GetSettingValue(setting, true)
			if not IsPublic(value) or type(value) ~= "number" then value = nil end
		end
		if value == nil and setting then
			for _, info in ipairs(settings or {}) do
				if IsPublic(info.setting) and info.setting == setting and IsPublic(info.value) then value = info.value; break end
			end
		end
		current[spec.field] = type(value) == "number" and (spec.minimum + spec.step * value) or spec.fallback
	end
	return current
end

function NS.ApplyPersonalResourceDimensions()
	local db = _G.BetterUIDB or NS.DB or {}
	local rawSettings = {}
	local settingEnum = Enum and Enum.EditModePersonalResourceDisplaySetting
	if not settingEnum then return false end
	local layouts, _, custom = ReadActiveLayout()
	if not layouts then return false end
	if not custom then return true end
	for _, spec in ipairs(sizeSpecs) do
		local value = tonumber(db[spec.key])
		if value and settingEnum[spec.setting] then
			value = math.max(spec.minimum, math.min(spec.maximum, value))
			rawSettings[settingEnum[spec.setting]] = (value - spec.minimum) / spec.step
		end
	end
	if not next(rawSettings) then return true end
	if InCombatLockdown() or IsEditing() then return false end
	-- Size-only changes must never reveal health/power or alter visibility.
	if not UpdateActiveLayout(nil, rawSettings) then return false end
	ApplyLiveDimensions(db)
	return true
end

local function CaptureUserSizes()
	local feature = NS.Features and NS.Features.PersonalResourceBars
	if not IsEditing() or not feature or not feature:IsEnabled() then return end
	local current = NS.GetPersonalResourceDimensions()
	if not current.customLayout then return end
	local db = _G.BetterUIDB or NS.DB or {}
	for _, spec in ipairs(sizeSpecs) do
		if db[spec.key] ~= nil and editModeSizeBaseline
			and current[spec.field] ~= editModeSizeBaseline[spec.field] then
			db[spec.key] = current[spec.field]
		end
	end
	editModeSizeBaseline = current
end

local function QueueRefresh()
	local features = NS.Features or {}
	local active = false
	for _, name in ipairs(featureNames) do
		if features[name] and features[name]:IsEnabled() then active = true; break end
	end
	if not active or refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0, function()
		refreshQueued = false
		if InCombatLockdown() or IsEditing() then return end
		for _, name in ipairs(featureNames) do
			local feature = features[name]
			if feature and feature:IsEnabled() then feature:Enable() end
		end
	end)
end

eventFrame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", QueueRefresh)
EventRegistry:RegisterCallback("EditMode.Enter", function()
	editModeSizeBaseline = NS.GetPersonalResourceDimensions()
end, eventFrame)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	editModeSizeBaseline = nil
	QueueRefresh()
end, eventFrame)
EventRegistry:RegisterCallback("EditMode.SavedLayouts", CaptureUserSizes, eventFrame)
