local _, NS = ...
local Feature = {}
NS.Features.EnergyResourceLayout = Feature
local driver = CreateFrame("Frame")
local hooked = setmetatable({}, { __mode = "k" })
local queued, mirror, source, nativeAlpha, suppressing
local mirroredText = setmetatable({}, { __mode = "k" })
local textGates = setmetatable({}, { __mode = "k" })
local function Public(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end
function NS.IsPrimaryResourceLayoutRequested()
	local db = NS.DB or BetterUIDB or {}
	return db.personalResourceEnergyBelowSegments == true and db.enablePersonalResourceBars == true
		and db.personalResourcePower ~= false and type(Public(UnitPowerType("player"))) == "number"
end
function NS.IsEnergyLayoutRequested()
	return NS.IsPrimaryResourceLayoutRequested() and Public(UnitPowerType("player")) == 3
end
local function IsResourceMirrorVisible()
	if not Feature._enabled or not NS.IsPrimaryResourceLayoutRequested() then return false end
	local prd = _G.PersonalResourceDisplayFrame
	local bar = prd and prd.PowerBar
	if not bar or (prd.IsForbidden and prd:IsForbidden()) or (bar.IsForbidden and bar:IsForbidden()) then return false end
	local nativeType, currentType = Public(prd.powerType), Public(UnitPowerType("player"))
	if type(nativeType) ~= "number" or nativeType ~= currentType then return false end
	if Public(prd:IsVisible()) ~= true or Public(bar:IsShown()) ~= true then return false end
	local parentAlpha = prd.GetEffectiveAlpha and Public(prd:GetEffectiveAlpha())
	if type(parentAlpha) == "number" and parentAlpha <= 0 then return false end
	local alpha = source == bar and nativeAlpha or Public(bar:GetEffectiveAlpha())
	return type(alpha) == "number" and alpha > 0
end
NS.IsPRDPrimaryVisible = IsResourceMirrorVisible
function NS.IsPRDEnergyVisible()
	return NS.IsEnergyLayoutRequested() and IsResourceMirrorVisible() or false
end
local function RestoreEnergy()
	if mirror then mirror:SetAlpha(0) end
	if source and nativeAlpha ~= nil then
		local alpha = nativeAlpha
		nativeAlpha = nil
		suppressing = true; source:SetAlpha(alpha); suppressing = nil
	end
end
local bound = setmetatable({}, { __mode = "k" })
local visibilityUpdates = setmetatable({}, { __mode = "k" })
local colorR, colorG, colorB, colorA
local function SyncColor(bar)
	local r, g, b, a
	if NS.GetPRDNativePowerColor then r, g, b, a = NS.GetPRDNativePowerColor(bar)
	else r, g, b, a = bar:GetStatusBarColor() end
	local pr, pg, pb, pa = Public(r), Public(g), Public(b), Public(a)
	if pr ~= nil and pg ~= nil and pb ~= nil and pa ~= nil and pr == colorR and pg == colorG and pb == colorB and pa == colorA then return false end
	mirror:SetStatusBarColor(r, g, b, a)
	colorR, colorG, colorB, colorA = pr, pg, pb, pa
	return true
end
local function SyncValues(bar)
	mirror:SetMinMaxValues(bar:GetMinMaxValues()); mirror:SetValue(bar:GetValue())
	local colorChanged = SyncColor(bar)
	for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
		local text = bar[key]
		if text and mirroredText[text] then
			mirroredText[text]:SetText(text:GetText())
			if visibilityUpdates[text] then visibilityUpdates[text]() end
		end
	end
	return colorChanged
end
local function UpdateEnergy()
	local visible = IsResourceMirrorVisible()
	local prd = _G.PersonalResourceDisplayFrame
	local available = Feature._enabled and NS.IsPrimaryResourceLayoutRequested() and prd and prd.PowerBar
		and not (prd.IsForbidden and prd:IsForbidden())
		and not (prd.PowerBar.IsForbidden and prd.PowerBar:IsForbidden())
	-- Prepare owned art/bindings even while a combat-only PRD is hidden, so
	-- its first combat can display immediately without allocating or anchoring.
	if not visible and (InCombatLockdown() or not available) then RestoreEnergy(); return end
	if InCombatLockdown() then
		local bar = _G.PersonalResourceDisplayFrame.PowerBar
		if mirror and source == bar and bound[bar] then
			if nativeAlpha == nil then nativeAlpha = Public(bar:GetAlpha()) or 1 end
			local colorChanged = SyncValues(bar)
			mirror:SetAlpha(1)
			if NS.ApplyPRDEnergyGradient then NS.ApplyPRDEnergyGradient(mirror, colorChanged, true) end
			suppressing = true; bar:SetAlpha(0); suppressing = nil
		end
		return
	end
	local bar = prd.PowerBar
	if not mirror then
		mirror = CreateFrame("StatusBar", nil, prd)
		mirror:EnableMouse(false)
		mirror:SetStatusBarTexture(NS.BarAppearance and NS.BarAppearance:Texture("Interface\\AddOns\\BetterUI\\Smooth.tga") or "Interface\\AddOns\\BetterUI\\Smooth.tga")
		local bg = mirror:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(mirror); bg:SetColorTexture(.12, .12, .12, .9)
		for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
			local edge = mirror:CreateTexture(nil, "OVERLAY")
			edge:SetColorTexture(0, 0, 0, 1)
			if side == "TOP" or side == "BOTTOM" then
				edge:SetHeight(2)
				edge:SetPoint(side .. "LEFT", mirror, side .. "LEFT", -1, side == "TOP" and 1 or -1)
				edge:SetPoint(side .. "RIGHT", mirror, side .. "RIGHT", 1, side == "TOP" and 1 or -1)
			else
				edge:SetWidth(2)
				edge:SetPoint("TOP" .. side, mirror, "TOP" .. side, side == "LEFT" and -1 or 1, 1)
				edge:SetPoint("BOTTOM" .. side, mirror, "BOTTOM" .. side, side == "LEFT" and -1 or 1, -1)
			end
		end
	end
	if source ~= bar then RestoreEnergy(); source = bar end
	if nativeAlpha == nil then nativeAlpha = Public(bar:GetAlpha()) or 1 end
	if not bound[bar] then
		bound[bar] = true
		for _, method in ipairs({ "SetValue", "SetMinMaxValues", "SetStatusBarColor" }) do
			hooksecurefunc(bar, method, function(_, ...)
				if source == bar and nativeAlpha ~= nil then
					mirror[method](mirror, ...)
					if method == "SetStatusBarColor" then
						local r, g, b, a = ...; colorR, colorG, colorB, colorA = Public(r), Public(g), Public(b), Public(a) or 1
					end
					if method ~= "SetMinMaxValues" and NS.ApplyPRDEnergyGradient then NS.ApplyPRDEnergyGradient(mirror, method == "SetStatusBarColor", method == "SetValue") end
				end
			end)
		end
		hooksecurefunc(bar, "SetAlpha", function(_, alpha)
			if source == bar and nativeAlpha ~= nil and not suppressing then
				nativeAlpha = Public(alpha) or nativeAlpha
				suppressing = true; bar:SetAlpha(0); suppressing = nil
			end
		end)
		if bar.SetAlphaFromBoolean then
			hooksecurefunc(bar, "SetAlphaFromBoolean", function()
				if source == bar and nativeAlpha ~= nil and not suppressing then
					local alpha = Public(bar:GetAlpha())
					if type(alpha) == "number" then nativeAlpha = alpha end
					suppressing = true; bar:SetAlpha(0); suppressing = nil
				end
			end)
		end
	end
	local db = NS.DB or BetterUIDB or {}
	local height = Public(bar:GetHeight()) or tonumber(db.personalResourcePowerHeight) or 15
	local points = NS.GetSegmentedResourceDisplay and NS.GetSegmentedResourceDisplay()
	local width = tonumber(db.segmentedResourceBarWidth) or 200
	if not points then width = Public(bar:GetWidth()) or tonumber(db.personalResourceWidth) or width end
	mirror:SetSize(width, height)
	mirror:ClearAllPoints()
	local monkLayout = NS.GetMonkResourceLayout and NS.GetMonkResourceLayout()
	if monkLayout then
		mirror:SetSize(monkLayout.width, monkLayout.powerHeight)
		mirror:SetPoint("BOTTOM", monkLayout.host, "BOTTOM", 0, 0)
	else mirror:SetPoint("TOP", points or prd, "BOTTOM", 0, -4) end
	for _, key in ipairs({ "TextString", "LeftText", "RightText" }) do
		local text = bar[key]
		if text and not (text.IsForbidden and text:IsForbidden()) and not mirroredText[text] then
			local gate = CreateFrame("Frame", nil, mirror)
			gate:SetAllPoints(mirror); gate:EnableMouse(false)
			gate:SetAlpha(0)
			local label = gate:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
			label:SetIgnoreParentAlpha(false)
			textGates[text] = gate
			local point = key == "LeftText" and "LEFT" or key == "RightText" and "RIGHT" or "CENTER"
			label:SetPoint(point, mirror, point, point == "LEFT" and 4 or point == "RIGHT" and -4 or 0, 0)
			label:SetText(text:GetText())
			mirroredText[text] = label
			local function SyncVisibility()
				local settings = NS.DB or BetterUIDB or {}
				local allowed = key == "LeftText" and settings.personalResourcePowerShowPercent == true
					or key == "RightText" and settings.personalResourcePowerShowValue ~= false
				if not allowed then gate:SetAlpha(0)
				else gate:SetAlphaFromBoolean(text:IsShown(), text:GetAlpha(), 0) end
			end
			visibilityUpdates[text] = SyncVisibility
			for _, method in ipairs({ "SetText", "SetFormattedText" }) do
				hooksecurefunc(text, method, function(_, ...)
					if source == bar and nativeAlpha ~= nil then label[method](label, ...); SyncVisibility() end
				end)
			end
			for _, method in ipairs({ "SetAlpha", "SetAlphaFromBoolean", "Show", "Hide", "SetShown" }) do
				hooksecurefunc(text, method, SyncVisibility)
			end
		end
		if text then
			local label = mirroredText[text]
			local gate = textGates[text]
			mirror[key] = label
			if label then
				local allowed = key == "LeftText" and db.personalResourcePowerShowPercent == true
					or key == "RightText" and db.personalResourcePowerShowValue ~= false
				if allowed then gate:SetAlphaFromBoolean(text:IsShown(), text:GetAlpha(), 0)
				else gate:SetAlpha(0) end
			end
		end
	end
	if NS.StylePersonalResourceLabels then NS.StylePersonalResourceLabels(mirror, "power") end
	local colorChanged = SyncValues(bar)
	Feature.energyBar, Feature.powerBar = mirror, mirror
	if not visible then RestoreEnergy(); return end
	mirror:SetAlpha(1); mirror:Show()
	if NS.ApplyPRDEnergyGradient then NS.ApplyPRDEnergyGradient(mirror, colorChanged, true) end
	suppressing = true; bar:SetAlpha(0); suppressing = nil
end
function Feature:RefreshText()
	if self._enabled then UpdateEnergy() end
end
local Queue
local function Refresh()
	if Feature._enabled then
		local prd = _G.PersonalResourceDisplayFrame
		for _, object in pairs({ prd = prd, bar = prd and prd.PowerBar }) do
			if not hooked[object] and not (object.IsForbidden and object:IsForbidden()) then
				hooked[object] = true
				for _, method in ipairs({ "Show", "Hide", "SetShown", "SetAlpha", "SetAlphaFromBoolean", "UpdatePowerBar", "SetupPowerBar", "UpdateShownState" }) do
					if type(object[method]) == "function" then
						hooksecurefunc(object, method, function() if Feature._enabled and not suppressing then Queue() end end)
					end
				end
			end
		end
	end
	if NS.RefreshSegmentedResourceLayout then NS.RefreshSegmentedResourceLayout() end
	UpdateEnergy()
	if NS.RefreshPlayerEnergyLayout then NS.RefreshPlayerEnergyLayout() end
	local flurry = NS.Features.BladeFlurryBar
	if flurry and flurry._enabled then flurry:Refresh() end
end
Queue = function()
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = nil; Refresh() end)
end
NS.QueuePRDEnergyLayout = Queue
function Feature:Enable()
	self._enabled = true
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
		"UPDATE_SHAPESHIFT_FORM", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }) do driver:RegisterEvent(event) end
	driver:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	Queue()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; driver:UnregisterAllEvents(); Queue()
end
driver:SetScript("OnEvent", function(_, event, unit)
	if not Feature._enabled then return end
	if event == "ADDON_LOADED" and unit ~= "Blizzard_PersonalResourceDisplay" then return end
	if event == "UNIT_DISPLAYPOWER" and Public(unit) ~= "player" then return end
	Queue()
end)
