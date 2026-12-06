-- Relocate the native player cast bar; never duplicate its cast/event engine.
local _, NS = ...
local nativePoints, appliedPoints, loading, positioning, hooked
local layout = {}
local resourceHooks = setmetatable({}, { __mode = "k" })
local common, commonDirty = nil, true
local refreshQueued
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Clamp(value, low, high, fallback)
	return math.max(low, math.min(high, tonumber(value) or fallback))
end
function NS.IsMonkResourceCastBarEnabled()
	return DB().monkResourceCastBar == true and UnitClassBase("player") == "MONK"
end
function NS.IsMonkResourceLayoutSelected()
	local db = DB()
	return UnitClassBase("player") == "MONK" and (db.monkResourceCastBar == true
		or (db.personalResourceEnergyBelowSegments == true and db.enablePersonalResourceBars == true and db.personalResourcePower ~= false))
end
local function RefreshResources()
	commonDirty = true
	if refreshQueued then return end
	refreshQueued = true
	C_Timer.After(0, function()
		refreshQueued = nil
		if NS.QueuePRDEnergyLayout then NS.QueuePRDEnergyLayout() end
		local stagger = NS.Features.StaggerBar
		if stagger and stagger._enabled then stagger:Enable() end
		local feature = NS.Features.PlayerCastBar
		if feature and feature._enabled and NS.IsMonkResourceCastBarEnabled() then feature:RefreshSettings() end
	end)
end
NS.RefreshMonkResourceLayout = RefreshResources
local function BrewmasterHeightOffset(prd)
	local spec = GetSpecialization and GetSpecialization()
	if Secret(spec) or not spec or not GetSpecializationInfo then return 0 end
	local id = GetSpecializationInfo(spec)
	if Secret(id) or id ~= 268 then return 0 end
	local alternate = prd.AlternatePowerBar
	if not alternate or (alternate.IsForbidden and alternate:IsForbidden()) then return 0 end
	local shown = alternate:IsShown()
	if Secret(shown) or shown ~= true then return 0 end
	local height = alternate:GetHeight()
	local padding = prd.GetBarPadding and prd:GetBarPadding() or 4
	if Secret(height) or Secret(padding) or type(height) ~= "number" or type(padding) ~= "number"
		or height < 0 or height > 100 or padding < 0 or padding > 100 then return 0 end
	local point = prd.GetPoint and prd:GetPoint(1)
	if Secret(point) or type(point) ~= "string" then return 0 end
	-- UpdateFrameHeight counts Brewmaster's AlternatePowerBar even when the
	-- Stagger skin makes it transparent. Removing that extra height from our
	-- visual baseline changes bottom by H (TOP anchor), H/2 (CENTER), or zero
	-- (BOTTOM). Do not alter WW's accepted baseline or native frame geometry.
	local weight = point:find("BOTTOM", 1, true) and 0 or (point:find("TOP", 1, true) and 1 or .5)
	local offset = (height + padding) * weight
	local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
	local scale = prd.GetEffectiveScale and prd:GetEffectiveScale() or 1
	if not Secret(pixel) and not Secret(scale) and type(pixel) == "number" and type(scale) == "number"
		and pixel > 0 and scale > 0 then offset = offset - 2 * pixel / scale end
	return offset
end
function NS.GetMonkResourceLayout()
	local prd = PersonalResourceDisplayFrame
	if not NS.IsMonkResourceLayoutSelected() or not prd then return nil end
	if InCombatLockdown() then return common end
	local db = DB()
	local width = Clamp(db.segmentedResourceBarWidth, 100, 400, 200)
	local resourceHeight = Clamp(db.segmentedResourceBarHeight, 6, 30, 14)
	local powerHeight = Clamp(db.personalResourcePowerHeight, 10, 30, 15)
	local brewOffset = BrewmasterHeightOffset(prd)
	if not common then
		local host = CreateFrame("Frame", nil, prd); host:EnableMouse(false)
		common = { host = host }
	end
	if commonDirty or common.width ~= width or common.resourceHeight ~= resourceHeight or common.powerHeight ~= powerHeight
		or common.brewOffset ~= brewOffset then
		commonDirty = nil
		common.width, common.resourceHeight, common.powerHeight = width, resourceHeight, powerHeight
		common.brewOffset = brewOffset
		common.host:SetSize(width, powerHeight + 4 + resourceHeight)
		common.host:ClearAllPoints()
		-- Same baseline as Rogue: the upper resource row's BOTTOM is PRD's
		-- BOTTOM. Energy follows four units beneath it. Copying PRD's own Edit
		-- Mode point (often CENTER/TOP) does not preserve that bottom edge and
		-- leaves a height-dependent gap to viewers anchored below the PRD.
		common.host:SetPoint("TOP", prd, "BOTTOM", 0, resourceHeight + brewOffset)
	end
	return common
end
function NS.PrepareMonkResourceCastBar()
	if not NS.IsMonkResourceCastBarEnabled() then return true end
	for _, name in ipairs({ "ChiBar", "StaggerBar" }) do
		local resource = NS.Features[name]
		if resource and not resourceHooks[resource] then
			resourceHooks[resource] = true
			for _, method in ipairs({ "Enable", "Disable" }) do
				if resource[method] then
					hooksecurefunc(resource, method, function()
						if NS.IsMonkResourceCastBarEnabled() then
							local feature = NS.Features.PlayerCastBar
							if feature and feature._enabled then feature:RefreshSettings() end
						end
					end)
				end
			end
		end
	end
	if loading then return false end
	if PersonalResourceDisplayFrame then return true end
	if InCombatLockdown() then return false end
	loading = true
	if C_AddOns and C_AddOns.LoadAddOn then C_AddOns.LoadAddOn("Blizzard_PersonalResourceDisplay") end
	loading = nil
	return PersonalResourceDisplayFrame ~= nil
end
function NS.GetMonkResourceCastBarLayout()
	if not NS.IsMonkResourceCastBarEnabled() or not PersonalResourceDisplayFrame then return nil end
	local db = DB()
	local shared = NS.GetMonkResourceLayout()
	local anchor = shared and shared.host
	layout.width = Clamp(db.segmentedResourceBarWidth, 100, 400, 200)
	layout.height = Clamp(db.monkResourceCastBarHeight, 6, 30, 10)
	layout.anchor = anchor or PersonalResourceDisplayFrame
	layout.relativePoint = anchor and "TOP" or "BOTTOM"
	layout.offset = anchor and 4 or Clamp(db.segmentedResourceBarHeight, 6, 30, 14) + 4
	local spec = GetSpecialization and GetSpecialization()
	local id = not Secret(spec) and spec and GetSpecializationInfo and GetSpecializationInfo(spec)
	if not Secret(id) and id == 270 then
		-- Mistweaver has no Chi/Stagger row. Reuse the same Mana position,
		-- anchoring the cast immediately above its top rather than the empty
		-- upper slot. No native bar or shared resource geometry is changed.
		local mirrored = db.personalResourceEnergyBelowSegments == true
			and db.enablePersonalResourceBars == true and db.personalResourcePower ~= false
		if mirrored and shared then
			layout.anchor, layout.relativePoint, layout.offset = shared.host, "BOTTOM", shared.powerHeight + 4
		elseif PersonalResourceDisplayFrame.PowerBar then
			layout.anchor, layout.relativePoint, layout.offset = PersonalResourceDisplayFrame.PowerBar, "TOP", 4
		end
	end
	return layout
end
if NS.OnSettingChanged then NS.OnSettingChanged(function()
	if NS.IsMonkResourceLayoutSelected() then RefreshResources() end
end) end
local function Points(frame)
	local count = frame:GetNumPoints()
	if Secret(count) or type(count) ~= "number" or count < 1 or count > 16 then return nil end
	local points = {}
	for index = 1, count do
		local point = { frame:GetPoint(index) }
		for field = 1, 5 do if Secret(point[field]) then return nil end end
		points[index] = point
	end
	return points
end
local function Same(a, b)
	if not a or not b or #a ~= #b then return false end
	for index, point in ipairs(a) do
		for field = 1, 5 do if point[field] ~= b[index][field] then return false end end
	end
	return true
end
function NS.RestoreMonkResourceCastBarPosition(frame)
	if not nativePoints then return end
	if InCombatLockdown() then return end
	positioning = true
	frame:ClearAllPoints()
	for _, point in ipairs(nativePoints) do frame:SetPoint(unpack(point)) end
	positioning = nil
	nativePoints, appliedPoints = nil, nil
end
function NS.ApplyMonkResourceCastBarPosition(frame)
	if InCombatLockdown() then return end
	local layout = NS.GetMonkResourceCastBarLayout()
	if not layout then NS.RestoreMonkResourceCastBarPosition(frame); return end
	local current = Points(frame)
	if not current then return end
	-- Retain new native anchors (e.g. a changed Edit Mode layout), never our
	-- own prior resource anchor, as the restoration snapshot.
	if not nativePoints or not Same(current, appliedPoints) then nativePoints = current end
	positioning = true
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM", layout.anchor, layout.relativePoint, 0, layout.offset)
	appliedPoints = Points(frame)
	positioning = nil
	if not hooked then
		hooked = true
		hooksecurefunc(frame, "SetPoint", function()
			if positioning or not NS.IsMonkResourceCastBarEnabled() then return end
			local feature = NS.Features.PlayerCastBar
			if feature and feature._enabled then feature:RefreshSettings() end
		end)
	end
end
