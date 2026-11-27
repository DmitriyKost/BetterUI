local _, NS = ...
local Feature = {}
NS.Features.CooldownRowAlignment = Feature
local driver = CreateFrame("Frame")
local saved = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })
local hookedItems = setmetatable({}, { __mode = "k" })
local pending, queued, applying
local viewers = {
	{ "EssentialCooldownViewer", "cooldownManagerCenterEssentialRows" },
	{ "UtilityCooldownViewer", "cooldownManagerCenterUtilityRows" },
	{ "BuffIconCooldownViewer", "cooldownManagerCenterBuffRows" },
}
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Number(value)
	return not Secret(value) and type(value) == "number" and value == value and math.abs(value) < 100000
end
local function Accessible(frame)
	return not Secret(frame) and frame and not (frame.IsForbidden and frame:IsForbidden())
end
local function CanMove(frame)
	if not Accessible(frame) then return false end
	if not InCombatLockdown() then return true end
	if not frame.IsProtected then return false end
	local protected = frame:IsProtected()
	return not Secret(protected) and protected == false
end
local function Point(item)
	if not Accessible(item) or not item.GetNumPoints then return nil end
	local count = item:GetNumPoints()
	if not Number(count) or count ~= 1 then return nil end
	local point = { item:GetPoint(1) }
	for index = 1, 5 do if Secret(point[index]) then return nil end end
	if type(point[1]) ~= "string" or type(point[3]) ~= "string"
		or not Accessible(point[2]) or not Number(point[4]) or not Number(point[5]) then return nil end
	return point
end
local function Same(a, b)
	if not a or not b then return false end
	for index = 1, 5 do if a[index] ~= b[index] then return false end end
	return true
end
local function SetPoint(item, point)
	item:ClearAllPoints(); item:SetPoint(unpack(point))
end
local function ObserveAnchors(item)
	if hookedItems[item] then return end
	hookedItems[item] = true
	local function NativeWrite()
		-- A fresh native point may equal our previous centered point after
		-- pool reuse. Coordinate equality alone cannot identify its owner.
		-- Invalidate only our external snapshot; never write during the hook.
		if Feature._enabled and not applying then saved[item] = nil end
	end
	for _, method in ipairs({ "ClearAllPoints", "SetPoint" }) do
		if item[method] then hooksecurefunc(item, method, NativeWrite) end
	end
end
local function Restore(viewer)
	for item, state in pairs(saved) do
		if not viewer or state.viewer == viewer then
			-- A later native layout or pool reset owns the new anchor. Restore
			-- only a position still matching our last applied result.
			if CanMove(item) then
				if Same(Point(item), state.applied) then SetPoint(item, state.base) end
				saved[item] = nil
			else pending = true end
		end
	end
end
local function Apply(viewer, key)
	if not Accessible(viewer) then return end
	local db = NS.DB or BetterUIDB or {}
	if not Feature._enabled or not db[key] then Restore(viewer); return end
	if not viewer.IsHorizontal or not viewer.GetItemFrames or not viewer.GetStride then return end
	local horizontal = viewer:IsHorizontal()
	if Secret(horizontal) then return end
	if not horizontal then Restore(viewer); return end
	local stride = viewer:GetStride()
	if not Number(stride) or stride < 1 or stride ~= math.floor(stride) then return end
	local items = viewer:GetItemFrames()
	if Secret(items) or type(items) ~= "table" or #items > 128 then return end
	if #items <= stride then Restore(viewer); return end
	local rows, present, widest = {}, {}, 0
	local relative, relativePoint
	for index, item in ipairs(items) do
		-- CDM icons are normally unprotected and can follow native relayouts
		-- in combat. Preflight the whole grid before making any corrections.
		if not CanMove(item) then pending = true; return end
		ObserveAnchors(item)
		local point = Point(item)
		if not point then return end
		local state = saved[item]
		local base = state and state.viewer == viewer and Same(point, state.applied) and state.base or point
		if not relative then relative, relativePoint = base[2], base[3]
		elseif relative ~= base[2] or relativePoint ~= base[3] then return end
		local width = item:GetWidth()
		if not Number(width) or width <= 0 then return end
		-- Use the actual native anchors, including negative padding and the
		-- current Left/Right growth policy. No assumed fixed icon width/scale.
		local left
		if base[1]:find("LEFT", 1, true) then left = base[4]
		elseif base[1]:find("RIGHT", 1, true) then left = base[4] - width
		else return end
		local rowIndex = math.floor((index - 1) / stride) + 1
		local row = rows[rowIndex]
		if not row then row = { entries = {}, left = left, right = left + width }; rows[rowIndex] = row end
		row.left, row.right = math.min(row.left, left), math.max(row.right, left + width)
		row.entries[#row.entries + 1] = { item = item, base = base }
		present[item] = true
	end
	local center
	for _, row in ipairs(rows) do
		local width = row.right - row.left
		if width > widest then widest, center = width, (row.left + row.right) / 2 end
	end
	-- Planning above is atomic: unreadable geometry causes no partial writes.
	for _, row in ipairs(rows) do
		local delta = center - (row.left + row.right) / 2
		for _, entry in ipairs(row.entries) do
			local point = { unpack(entry.base) }; point[4] = point[4] + delta
			if not Same(Point(entry.item), point) then SetPoint(entry.item, point) end
			saved[entry.item] = { viewer = viewer, base = entry.base, applied = Point(entry.item) }
		end
	end
	for item, state in pairs(saved) do
		if state.viewer == viewer and not present[item] then
			if CanMove(item) then
				if Same(Point(item), state.applied) then SetPoint(item, state.base) end
				saved[item] = nil
			else pending = true end
		end
	end
end
local Queue
local function Refresh()
	pending = nil
	if not Feature._enabled then
		Restore()
		if not pending then driver:UnregisterAllEvents() end
		return
	end
	applying = true
	for _, definition in ipairs(viewers) do
		local viewer = _G[definition[1]]
		if Accessible(viewer) then
			local container = viewer.GetItemContainerFrame and viewer:GetItemContainerFrame()
			if Accessible(container) and container.Layout and not hooked[container] then
				hooked[container] = true
				hooksecurefunc(container, "Layout", function()
					if Feature._enabled and not applying then
						-- Correct anchors in the same native layout pass, before a
						-- left/right-aligned frame can be rendered. No forced layout.
						applying = true
						Apply(viewer, definition[2])
						applying = nil
					end
				end)
			end
			Apply(viewer, definition[2])
		end
	end
	applying = nil
end
Queue = function()
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = nil; Refresh() end)
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("ADDON_LOADED"); driver:RegisterEvent("PLAYER_ENTERING_WORLD"); driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	Queue()
end
if NS.RegisterPerformanceProbe then
	NS.RegisterPerformanceProbe("CDM row alignment", function() return Apply end, function(fn) Apply = fn end)
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false
	if InCombatLockdown() then
		pending = true; driver:UnregisterAllEvents(); driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	else Refresh() end
end
driver:SetScript("OnEvent", function(_, event, addon)
	if event == "ADDON_LOADED" and addon ~= "Blizzard_CooldownViewer" then return end
	if Feature._enabled or pending then Queue() end
end)
