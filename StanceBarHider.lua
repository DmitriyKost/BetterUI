local _, NS = ...
local Feature = {}
NS.Features.StanceBarHider = Feature
local driver = CreateFrame("Frame")
local hiddenParent, bar, originalParent, pending
local function Refresh()
	if InCombatLockdown() then pending = true; return end
	pending = nil
	if Feature._enabled then
		local candidate = _G.StanceBar
		if not candidate or (candidate.IsForbidden and candidate:IsForbidden()) then return end
		if bar == candidate and bar:GetParent() == hiddenParent then return end
		if bar and bar:GetParent() == hiddenParent then bar:SetParent(originalParent) end
		local parent = candidate:GetParent()
		if issecretvalue and issecretvalue(parent) then return end
		if not hiddenParent then
			hiddenParent = CreateFrame("Frame", nil, UIParent)
			hiddenParent:Hide() -- Hide before adopting any secure descendants.
		end
		bar, originalParent = candidate, parent
		-- Native Show/Update cannot reveal descendants of a hidden parent.
		-- No action/attribute writes, visibility drivers or button hooks.
		bar:SetParent(hiddenParent)
	elseif bar then
		if bar:GetParent() == hiddenParent then bar:SetParent(originalParent) end
		bar, originalParent = nil, nil
	end
	if not Feature._enabled then driver:UnregisterAllEvents() end
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("ADDON_LOADED"); driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	driver:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
	if EventRegistry and not self._editCallbacks then
		self._editCallbacks = true
		for _, event in ipairs({ "EditMode.Enter", "EditMode.Exit", "EditMode.SavedLayouts" }) do
			EventRegistry:RegisterCallback(event, Refresh, self)
		end
	end
	Refresh()
end
function Feature:Disable()
	if not self._enabled and not pending then return end
	self._enabled = false
	if self._editCallbacks then
		for _, event in ipairs({ "EditMode.Enter", "EditMode.Exit", "EditMode.SavedLayouts" }) do
			EventRegistry:UnregisterCallback(event, self)
		end
		self._editCallbacks = nil
	end
	Refresh()
end
driver:SetScript("OnEvent", function() if Feature._enabled or pending then Refresh() end end)
