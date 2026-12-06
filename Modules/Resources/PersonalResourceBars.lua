-- Presentation-only styling for native PRD bars. Blizzard retains all values,
-- predictions, visibility, geometry, and unit/vehicle processing. Optional Energy
-- tint affects only the visible primary fill texture, never native power state.
local _, NS = ...
NS.Features = NS.Features or {}
local Feature = {}
NS.Features.PersonalResourceBars = Feature
local SMOOTH_TEXTURE = "Interface\\AddOns\\BetterUI\\Smooth.tga"
local BORDER_SIZE = 2

local states = setmetatable({}, { __mode = "k" })
local frame = CreateFrame("Frame")
local hookedPRDs = setmetatable({}, { __mode = "k" })
local queued, pending, retry = false, false, nil
local requestedComponents
local Apply, UpdateBalanceFormSuppression
local energyCurve, energyGradientEnabled
local energyStates = setmetatable({}, { __mode = "k" })
local energyHooked = setmetatable({}, { __mode = "k" })

local function Public(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function RestoreEnergyTint(state, nativeUpdated)
	if not state or not state.applied then return end
	if not nativeUpdated then state.texture:SetVertexColor(state.nativeR, state.nativeG, state.nativeB, state.nativeA) end
	state.applied = false
end
local function EnergyCurve()
	if energyCurve then return energyCurve end
	local native = PowerBarColor.ENERGY
	energyCurve = C_CurveUtil.CreateColorCurve()
	energyCurve:SetType(Enum.LuaCurveType.Linear)
	energyCurve:AddPoint(0, CreateColor(157 / 255, 41 / 255, 53 / 255))
	energyCurve:AddPoint(.20, CreateColor(191 / 255, 87 / 255, 59 / 255))
	energyCurve:AddPoint(.35, CreateColor(206 / 255, 128 / 255, 60 / 255))
	energyCurve:AddPoint(.50, CreateColor(217 / 255, 161 / 255, 60 / 255))
	energyCurve:AddPoint(.65, CreateColor(228 / 255, 203 / 255, 54 / 255))
	energyCurve:AddPoint(.80, CreateColor(native.r, native.g, native.b))
	energyCurve:AddPoint(1, CreateColor(native.r, native.g, native.b))
	return energyCurve
end
-- Shared by the native fill and the existing bottom-row mirror update paths.
-- No new event listener, polling, synchronization pass or hot-path Lua table.
function NS.ApplyPRDEnergyGradient(bar, nativeUpdated, powerUpdated)
	if not energyGradientEnabled then return end
	local state = energyStates[bar]
	local alpha = Public(bar:GetEffectiveAlpha())
	if Public(UnitPowerType("player")) ~= 3 or Public(bar:IsVisible()) ~= true or alpha == nil or alpha <= 0 then
		RestoreEnergyTint(state, nativeUpdated); return
	end
	local texture = bar:GetStatusBarTexture(); if not texture then return end
	if not state then state = {}; energyStates[bar] = state end
	if state.texture ~= texture then RestoreEnergyTint(state); state.texture = texture end
	if state.applied and not nativeUpdated and not powerUpdated then return end
	if not state.applied or nativeUpdated then state.nativeR, state.nativeG, state.nativeB, state.nativeA = texture:GetVertexColor() end
	-- Curve accessors cannot accept secret inputs from addon-tainted execution.
	-- UnitPowerPercent evaluates the curve internally before returning the color.
	local color = UnitPowerPercent("player", 3, false, EnergyCurve())
	local r, g, b, a = color:GetRGBA()
	local pr, pg, pb, pa = Public(r), Public(g), Public(b), Public(a)
	if state.applied and not nativeUpdated and pr ~= nil and pg ~= nil and pb ~= nil and pa ~= nil
		and pr == state.r and pg == state.g and pb == state.b and pa == state.a then return end
	texture:SetVertexColor(r, g, b, a)
	state.applied, state.r, state.g, state.b, state.a = true, pr, pg, pb, pa
end
-- Initial/reopen synchronization must copy native color, not an already-tinted
-- source texture. Native SetStatusBarColor hooks still forward original arguments.
function NS.GetPRDNativePowerColor(bar)
	local state = energyStates[bar]
	if state and state.applied then return state.nativeR, state.nativeG, state.nativeB, state.nativeA end
	return bar:GetStatusBarColor()
end
local function ConfigureEnergyGradient()
	local db = NS.DB or _G.BetterUIDB or {}
	local requested = Feature._enabled and db.personalResourcePower ~= false and db.personalResourceEnergyGradient == true
	if requested then
		local class = UnitClassBase("player")
		requested = class == "ROGUE" or class == "MONK"
	end
	energyGradientEnabled = requested and true or false
	if not energyGradientEnabled then for _, state in pairs(energyStates) do RestoreEnergyTint(state) end end
end
local function HookEnergyPower(prd)
	if energyGradientEnabled and prd and not energyHooked[prd] and type(prd.UpdatePower) == "function" then
		energyHooked[prd] = true
		hooksecurefunc(prd, "UpdatePower", function()
			if energyGradientEnabled then NS.ApplyPRDEnergyGradient(prd.PowerBar, false, true) end
		end)
	end
end

local labelFonts = {}
local effectHooks = setmetatable({}, { __mode = "k" })
local textVisibility = setmetatable({}, { __mode = "k" })
function NS.StylePersonalResourceLabels(bar, kind)
	local db = _G.BetterUIDB or NS.DB or {}
	local health = kind == "health"
	local prefix = health and "personalResourceHealth" or "personalResourcePower"
	local size = math.max(8, math.min(24, tonumber(db[prefix .. "FontSize"]) or 12))
	local alignment = db[prefix .. "TextAlignment"]
	if alignment ~= "LEFT" and alignment ~= "CENTER" then alignment = "RIGHT" end
	local value, percent = db[prefix .. "ShowValue"] ~= false, db[prefix .. "ShowPercent"] == true
	local base = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	local font = labelFonts[size]
	if not font and base and base.GetFontObjectForAlphabet and CreateFontFamily then
		local definitions = {}
		for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
			local member = base:GetFontObjectForAlphabet(alphabet)
			if member then
				local file = member:GetFont()
				definitions[#definitions + 1] = { alphabet = alphabet, file = file, height = size, flags = "OUTLINE" }
			end
		end
		font = CreateFontFamily("BetterUIResourceText" .. size, definitions)
		labelFonts[size] = font
	end
	for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
		local text = bar[key]
		if text and not (text.IsForbidden and text:IsForbidden()) then
			if font then text:SetFontObject(font) else
				if base then text:SetFontObject(base) end
				text:SetTextHeight(size)
			end
			text:SetShadowOffset(0, 0); text:SetTextColor(1, 1, 1, 1)
			text:SetJustifyH(alignment); text:SetJustifyV("MIDDLE")
			text:ClearAllPoints()
			-- Native left/right labels carry percent/value respectively. Reserve
			-- separate half-width cells when both are selected; never measure or
			-- concatenate their potentially restricted rendered text in Lua.
			if value and percent and key ~= "TextString" then
				if key == "LeftText" then
					text:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, 0)
					text:SetPoint("BOTTOMRIGHT", bar, "BOTTOM", -2, 0)
				else
					text:SetPoint("TOPLEFT", bar, "TOP", 2, 0)
					text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 0)
				end
			else
				text:SetPoint("TOPLEFT", bar, "TOPLEFT", 4, 0)
				text:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -4, 0)
			end
		end
	end
end

local function SnapshotTexture(texture)
	local atlas, asset = Public(texture:GetAtlas()), Public(texture:GetTexture())
	if not atlas and not asset then return nil end
	local coords = { texture:GetTexCoord() }
	for _, value in ipairs(coords) do
		if issecretvalue and issecretvalue(value) then coords = nil; break end
	end
	return { atlas = atlas, asset = asset, coords = coords }
end

local function RestoreTexture(texture, snapshot)
	if not snapshot then return end
	if snapshot.atlas then texture:SetAtlas(snapshot.atlas)
	else texture:SetTexture(snapshot.asset) end
	if snapshot.coords then texture:SetTexCoord(unpack(snapshot.coords)) end
end

local function StyleFont(text, state, visible)
	if not text then return end
	if not state.fonts[text] then
		local path, size, flags = text:GetFont()
		local object = text:GetFontObject()
		if object then
			local objectPath, objectSize, objectFlags = object:GetFont()
			if Public(path) ~= Public(objectPath) or Public(size) ~= Public(objectSize)
				or Public(flags) ~= Public(objectFlags) then object = nil end
		end
		local color = { text:GetTextColor() }
		local shadowX, shadowY = text:GetShadowOffset()
		state.fonts[text] = {
			object = object, path = Public(path), size = Public(size), flags = Public(flags),
			color = color, shadowX = shadowX, shadowY = shadowY,
			justifyH = text:GetJustifyH(), justifyV = text:GetJustifyV(), alpha = Public(text:GetAlpha()) or 1,
		}
		local points
		if text.GetNumPoints then
			local count = Public(text:GetNumPoints())
			if type(count) == "number" and count <= 8 then
				points = {}
				for index = 1, count do
					local point = { text:GetPoint(index) }
					for field = 1, 5 do if issecretvalue and issecretvalue(point[field]) then points = nil; break end end
					if not points then break end
					points[#points + 1] = point
				end
			end
		end
		state.fonts[text].points = points
		local saved = state.fonts[text]
		local wasHooked = textVisibility[text] ~= nil
		textVisibility[text] = { state = state, saved = saved }
		if not wasHooked then
			local function EnforceVisibility()
				local binding = textVisibility[text]
				local current = binding.saved
				if not binding.state.active or current.settingAlpha then return end
				current.settingAlpha = true
				text:SetAlpha(current.visible and current.alpha or 0)
				current.settingAlpha = nil
			end
			for _, method in ipairs({ "Show", "SetShown", "SetAlphaFromBoolean", "SetFontObject", "SetTextColor", "SetVertexColor" }) do
				if text[method] then hooksecurefunc(text, method, EnforceVisibility) end
			end
			hooksecurefunc(text, "SetAlpha", function(_, alpha)
				local binding = textVisibility[text]
				local current = binding.saved
				if not binding.state.active or current.settingAlpha then return end
				local readable = Public(alpha)
				if type(readable) == "number" then current.alpha = readable end
				EnforceVisibility()
			end)
		end
	end
	local saved = state.fonts[text]
	saved.visible = visible
	local object = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	if object then text:SetFontObject(object) end
	text:SetTextHeight(saved.size or 10)
	text:SetJustifyH(saved.justifyH)
	text:SetJustifyV(saved.justifyV)
	text:SetShadowOffset(0, 0)
	text:SetTextColor(1, 1, 1, 1)
	saved.settingAlpha = true
	text:SetAlpha(visible and saved.alpha or 0)
	saved.settingAlpha = nil
end

local function TintHealth(bar, state)
	if not state.classColored then return end
	local texture = bar:GetStatusBarTexture()
	if not texture then return end
	if not state.nativeColor then state.nativeColor = { texture:GetVertexColor() } end
	local class = UnitClassBase("player")
	local color
	if C_ClassColor and C_ClassColor.GetClassColor then
		color = C_ClassColor.GetClassColor(class)
	elseif Public(class) and RAID_CLASS_COLORS then
		color = RAID_CLASS_COLORS[class]
	end
	if color then texture:SetVertexColor(color:GetRGB()) end
end

local function SetBarSuppressed(bar, state, suppressed)
	if suppressed then
		if state.nativeAlpha == nil then state.nativeAlpha = Public(bar:GetAlpha()) or 1 end
		state.suppressed = true
		state.settingAlpha = true
		bar:SetAlpha(0)
		state.settingAlpha = false
	elseif state.suppressed then
		state.suppressed = false
		state.settingAlpha = true
		bar:SetAlpha(state.nativeAlpha or 1)
		state.settingAlpha = false
		state.nativeAlpha = nil
	end
end

local function Flatten(bar, state)
	local texture = bar:GetStatusBarTexture()
	if not texture then return end
	if texture ~= state.texture then
		if state.texture then RestoreTexture(state.texture, state.asset) end
		state.texture, state.asset = texture, SnapshotTexture(texture)
		if state.classColored then state.nativeColor = { texture:GetVertexColor() } end
	end
	-- Do not replace an asset we cannot safely restore.
	if state.asset then
		local asset = state.smoothFill and SMOOTH_TEXTURE or "Interface\\Buttons\\WHITE8X8"
		texture:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(asset) or asset)
		texture:SetTexCoord(0, 1, 0, 1)
	end
	TintHealth(bar, state)
	if state.energyPower then NS.ApplyPRDEnergyGradient(bar) end
end

local function RestoreBar(bar, state)
	RestoreEnergyTint(energyStates[bar])
	SetBarSuppressed(bar, state, false)
	state.active = false
	state.chrome:Hide()
	if state.texture then RestoreTexture(state.texture, state.asset) end
	if state.texture and state.nativeColor then state.texture:SetVertexColor(unpack(state.nativeColor)) end
	for region, alpha in pairs(state.backgrounds) do region:SetAlpha(alpha) end
	for region, alpha in pairs(state.effects or {}) do region:SetAlpha(alpha) end
	for text, saved in pairs(state.fonts) do
		if saved.object then text:SetFontObject(saved.object)
		elseif saved.path and saved.size then text:SetFont(saved.path, saved.size, saved.flags) end
		if saved.size then text:SetTextHeight(saved.size) end
		text:SetJustifyH(saved.justifyH)
		text:SetJustifyV(saved.justifyV)
		text:SetShadowOffset(saved.shadowX, saved.shadowY)
		text:SetTextColor(unpack(saved.color))
		text:SetAlpha(saved.alpha)
		if saved.points then
			text:ClearAllPoints()
			for _, point in ipairs(saved.points) do text:SetPoint(unpack(point, 1, 5)) end
		end
	end
	state.texture, state.asset = nil, nil
	state.nativeColor, state.classColored = nil, false
	state.backgrounds, state.fonts = {}, {}
	state.effects = {}
end

local function StyleBar(bar, kind, suppressed)
	if not bar or (bar.IsForbidden and bar:IsForbidden()) then return end
	local state = states[bar]
	if not state then
		local chrome = CreateFrame("Frame", nil, bar)
		chrome:SetAllPoints(bar)
		local background = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		background:SetAllPoints(bar)
		background:SetColorTexture(0.12, 0.12, 0.12, 0.9)
		local edges = {}
		for i = 1, 4 do
			edges[i] = chrome:CreateTexture(nil, "OVERLAY")
			edges[i]:SetColorTexture(0, 0, 0, 1)
		end
		state = { chrome = chrome, background = background, edges = edges, backgrounds = {}, fonts = {} }
		states[bar] = state
		hooksecurefunc(bar, "SetStatusBarTexture", function()
			if not state.active then return end
			local texture = bar:GetStatusBarTexture()
			if texture then
				if state.classColored and texture ~= state.texture then
					state.nativeColor = { texture:GetVertexColor() }
				end
				state.texture, state.asset = texture, SnapshotTexture(texture)
			end
			Flatten(bar, state)
		end)
		hooksecurefunc(bar, "SetStatusBarColor", function()
			if not state.active then return end
			if state.classColored then
				local texture = bar:GetStatusBarTexture()
				if texture then state.nativeColor = { texture:GetVertexColor() } end
				TintHealth(bar, state)
			elseif state.energyPower and energyGradientEnabled then NS.ApplyPRDEnergyGradient(bar, true) end
		end)
		hooksecurefunc(bar, "SetAlpha", function(_, alpha)
			if not state.active or not state.suppressed or state.settingAlpha then return end
			local nativeAlpha = Public(alpha)
			if nativeAlpha ~= nil then state.nativeAlpha = nativeAlpha end
			state.settingAlpha = true
			bar:SetAlpha(0)
			state.settingAlpha = false
		end)
	end
	state.active = true
	state.effects = state.effects or {}
	local effect = bar.FullPowerFrame
	if effect and not (effect.IsForbidden and effect:IsForbidden()) then
		if state.effects[effect] == nil then state.effects[effect] = Public(effect:GetAlpha()) or 1 end
		if not effectHooks[effect] then
			effectHooks[effect] = true
			hooksecurefunc(effect, "SetAlpha", function(_, alpha)
				if not state.active or state.settingEffect then return end
				local readable = Public(alpha)
				if type(readable) == "number" then state.effects[effect] = readable end
				state.settingEffect = true; effect:SetAlpha(0); state.settingEffect = nil
			end)
		end
		state.settingEffect = true; effect:SetAlpha(0); state.settingEffect = nil
	end
	state.classColored = kind == "health"
	state.energyPower = kind == "power"
	state.smoothFill = kind == "health" or kind == "power"
	SetBarSuppressed(bar, state, suppressed == true)
	-- Only the stock anonymous background is suppressed. Prediction/absorb
	-- textures keep their native artwork, anchoring, and update paths.
	for _, region in ipairs({ bar:GetRegions() }) do
		if region.GetAtlas and Public(region:GetAtlas()) == "UI-HUD-CoolDownManager-Bar-BG" then
			if state.backgrounds[region] == nil then state.backgrounds[region] = region:GetAlpha() end
			region:SetAlpha(0)
		end
	end
	Flatten(bar, state)
	local edges = state.edges
	for _, edge in ipairs(edges) do edge:ClearAllPoints() end
	edges[1]:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	edges[1]:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
	edges[1]:SetHeight(BORDER_SIZE)
	edges[2]:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
	edges[2]:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	edges[2]:SetHeight(BORDER_SIZE)
	edges[3]:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
	edges[3]:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", -1, -1)
	edges[3]:SetWidth(BORDER_SIZE)
	edges[4]:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 1, 1)
	edges[4]:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
	edges[4]:SetWidth(BORDER_SIZE)
	local db = _G.BetterUIDB or NS.DB or {}
	local valueVisible, percentVisible
	if kind == "health" then
		valueVisible = db.personalResourceHealthShowValue ~= false
		percentVisible = db.personalResourceHealthShowPercent == true
	else
		valueVisible = db.personalResourcePowerShowValue ~= false
		percentVisible = db.personalResourcePowerShowPercent == true
	end
	-- PRD requests native numeric+percentage output into RightText/LeftText.
	-- TextString is the alternate single-label path and can retain an initial
	-- percentage (notably at full power on login). Never render both paths.
	StyleFont(bar.TextString, state, false)
	StyleFont(bar.RightText, state, valueVisible)
	StyleFont(bar.LeftText, state, percentVisible)
	NS.StylePersonalResourceLabels(bar, kind)
	state.background:Show()
	state.chrome:Show()
end

local function GetDruidResourceState(prd)
	if not prd or not prd.AlternatePowerBar or UnitClassBase("player") ~= "DRUID" then return false end
	local spec = GetSpecialization()
	local specID = spec and GetSpecializationInfo(spec)
	if not specID then return false end
	local lunarPower = Enum and Enum.PowerType and Enum.PowerType.LunarPower
	local primaryPower = Public(prd.powerType)
	return true, specID, lunarPower, primaryPower
end

local function ShouldSuppressDruidPower(prd)
	-- Native UnitPowerType/PowerBar follows Cat Energy, Bear Rage and Balance
	-- Astral Power. Do not suppress the current primary resource by spec/form.
	return false
end

local function ShouldSuppressDruidAlternate(prd)
	local isDruid = GetDruidResourceState(prd)
	return isDruid == true
end

UpdateBalanceFormSuppression = function()
	if not Feature._enabled then return end
	local db = _G.BetterUIDB or NS.DB or {}
	local prd = _G.PersonalResourceDisplayFrame
	local function Update(bar, enabled)
		local state = bar and states[bar]
		if state and state.active and enabled then
			local suppressed = bar == prd.PowerBar and ShouldSuppressDruidPower(prd)
				or bar == prd.AlternatePowerBar and ShouldSuppressDruidAlternate(prd)
			SetBarSuppressed(bar, state, suppressed)
		end
	end
	Update(prd and prd.PowerBar, db.personalResourcePower ~= false)
	Update(prd and prd.AlternatePowerBar, db.personalResourceAltPower ~= false)
end

local function QueueApply()
	if not Feature._enabled or queued then return end
	queued = true
	C_Timer.After(0, function()
		queued = false
		if Feature._enabled then
			UpdateBalanceFormSuppression()
			Apply()
		end
	end)
end

local function StartRetry()
	if retry then return end
	local tries = 0
	retry = C_Timer.NewTicker(0.25, function()
		if InCombatLockdown() then
			if retry then retry:Cancel(); retry = nil end
			pending = true
			return
		end
		tries = tries + 1
		if not InCombatLockdown() and Feature._enabled then Apply() end
		if not Feature._enabled or not pending or tries >= 40 then
			if retry then retry:Cancel(); retry = nil end
		end
	end)
end

Apply = function()
	ConfigureEnergyGradient()
	if InCombatLockdown() then pending = true; return end
	pending = false
	local prd = _G.PersonalResourceDisplayFrame
	if not prd and Feature._enabled and C_AddOns and C_AddOns.LoadAddOn then
		C_AddOns.LoadAddOn("Blizzard_PersonalResourceDisplay")
		prd = _G.PersonalResourceDisplayFrame
	end
	local db = _G.BetterUIDB or NS.DB or {}
	local required = Feature._enabled and {
		health = db.personalResourceHealth ~= false,
		power = db.personalResourcePower ~= false,
		altPower = db.personalResourceAltPower ~= false,
	}
	-- Only an explicit checkbox action may reveal native components. Styling
	-- on login, layout changes, or spec changes must respect Edit Mode visibility.
	if Feature._enabled and requestedComponents then
		requestedComponents.health = requestedComponents.health and required.health or nil
		requestedComponents.power = requestedComponents.power and required.power or nil
		requestedComponents.altPower = requestedComponents.altPower and required.altPower or nil
		local requested = requestedComponents
		if not (requested.health or requested.power or requested.altPower) then
			requestedComponents = nil
		elseif not NS.EnsurePersonalResourceDisplay(requestedComponents) then
			pending = true
			StartRetry()
			return
		end
		requestedComponents = nil
	end
	if Feature._enabled and NS.ApplyPersonalResourceDimensions and not NS.ApplyPersonalResourceDimensions() then
		pending = true
		StartRetry()
		return
	end
	local wanted = {}
	if Feature._enabled and prd then
		HookEnergyPower(prd)
		if required.health and prd.HealthBarsContainer then wanted[prd.HealthBarsContainer.healthBar] = "health" end
		if required.power and prd.PowerBar then wanted[prd.PowerBar] = "power" end
		local stagger = NS.Features.StaggerBar
		if required.altPower and prd.AlternatePowerBar and not (stagger and stagger:IsEnabled()
			and UnitClassBase("player") == "MONK") then wanted[prd.AlternatePowerBar] = "alternate" end
		if not hookedPRDs[prd] then
			hookedPRDs[prd] = true
			for _, method in ipairs({ "SetupHealthBar", "SetupPowerBar", "SetupAlternatePowerBar", "UpdateSystem", "UpdatePowerBar", "UpdateAlternatePowerBar" }) do
				if type(prd[method]) == "function" then hooksecurefunc(prd, method, QueueApply) end
			end
		end
	end
	for bar, state in pairs(states) do
		if state.active and not wanted[bar] then RestoreBar(bar, state); state.background:Hide() end
	end
	for bar, kind in pairs(wanted) do
		local suppressed = bar == prd.PowerBar and ShouldSuppressDruidPower(prd)
			or bar == prd.AlternatePowerBar and ShouldSuppressDruidAlternate(prd)
		StyleBar(bar, kind, suppressed)
	end
	if Feature._enabled and not prd then
		pending = true
		StartRetry()
	end
end

function Feature:IsEnabled() return self._enabled == true end
function Feature:RefreshEnergyGradient()
	ConfigureEnergyGradient()
	if energyGradientEnabled then
		local prd = _G.PersonalResourceDisplayFrame
		HookEnergyPower(prd)
		if prd and prd.PowerBar then NS.ApplyPRDEnergyGradient(prd.PowerBar) end
		local layout = NS.Features.EnergyResourceLayout
		if layout and layout.powerBar then NS.ApplyPRDEnergyGradient(layout.powerBar) end
	end
end
function Feature:RequestBlizzardComponents(key)
	if not self._enabled then return end
	local db = _G.BetterUIDB or NS.DB or {}
	local requested = requestedComponents or {}
	if key == "enablePersonalResourceBars" then
		requested.health = db.personalResourceHealth ~= false
		requested.power = db.personalResourcePower ~= false
		requested.altPower = db.personalResourceAltPower ~= false
	elseif key == "personalResourceHealth" then requested.health = true
	elseif key == "personalResourcePower" then requested.power = true
	elseif key == "personalResourceAltPower" then requested.altPower = true
	else return end
	if not (requested.health or requested.power or requested.altPower) then return end
	requestedComponents = requested
	Apply()
end
function Feature:Enable()
	self._enabled = true
	Apply()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false
	requestedComponents = nil
	if retry then retry:Cancel(); retry = nil end
	Apply()
end

frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
frame:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
frame:RegisterEvent("UI_SCALE_CHANGED")
frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
frame:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_DISABLED" then
		if retry then retry:Cancel(); retry = nil; pending = true end
		return
	end
	if event == "UNIT_DISPLAYPOWER" and unit ~= "player" then return end
	if pending and event == "PLAYER_REGEN_ENABLED" then Apply() else QueueApply() end
end)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	if pending then Apply() else QueueApply() end
end, frame)
if NS.OnSettingChanged then NS.OnSettingChanged(QueueApply) end
