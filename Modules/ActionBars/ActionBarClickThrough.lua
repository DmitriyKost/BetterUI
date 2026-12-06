-- Make action buttons on specific bars clickthrough.
-- User enters IDs like: 1,7,8
-- 1 = main action bar
-- 2..8 = Edit Mode action bars by systemIndex

local ADDON_NAME, NS = ...

NS.Features = NS.Features or {}
NS.Features.ActionBarClickThrough = NS.Features.ActionBarClickThrough or {}

local Feature = NS.Features.ActionBarClickThrough

-- Read-only diagnostics for native action/visibility taint. Do not invoke
-- button updates or try to repair secure state from addon execution.
function NS.PrintActionBarDiagnostics()
	if type(issecurevariable) ~= "function" then NS.Print("Action diagnostics unavailable."); return end
	local grabber = _G.BugGrabber
	if grabber and grabber.GetDB and grabber.GetSessionId then
		local session, matches = grabber:GetSessionId(), 0
		for _, record in ipairs(grabber:GetDB() or {}) do
			if record.session == session and type(record.message) == "string"
				and record.message:find("MultiBarBottomRightButton1:SetShown()", 1, true) then matches = matches + 1 end
		end
		NS.Print("BugGrabber session " .. tostring(session) .. ": matching action-bar error records=" .. matches)
	end
	local count = 0
	local function Check(owner, key, label)
		local secure, source
		if owner then secure, source = issecurevariable(owner, key) else secure, source = issecurevariable(key) end
		if secure == false then
			count = count + 1
			NS.Print(label .. "." .. key .. " tainted by " .. tostring(source or "unknown"))
		end
	end
	for _, key in ipairs({ "ActionButton_UpdateCooldown", "ActionButton_ApplyCooldown", "ActionBarActionButtonMixin", "ActionBarMixin" }) do
		Check(nil, key, "global")
	end
	for _, name in ipairs({ "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7" }) do
		local bar = _G[name]
		if bar then
			for _, key in ipairs({ "actionButtons", "numButtonsShowable", "shownButtonContainers", "UpdateShownButtons" }) do Check(bar, key, name) end
		end
		local prefix = name == "MainMenuBar" and "ActionButton" or name .. "Button"
		for index = 1, 12 do
			local label = prefix .. index
			local button = _G[label]
			if button then
				for _, key in ipairs({ "action", "bar", "index", "CalculateAction", "UpdateAction", "OnActionBarSlotChanged", "Update", "OnEvent" }) do
					Check(button, key, label)
				end
			end
		end
	end
	NS.Print("Action diagnostics: " .. count .. " tainted fields/functions; combat=" .. tostring(InCombatLockdown()))
end

Feature._saved = Feature._saved or {}
Feature._pendingApply = false

local function ParseIDs(str)
	local out = {}

	if not str or str == "" then
		return out
	end

	for n in tostring(str):gmatch("%d+") do
		local id = tonumber(n)
		if id and id >= 1 and id <= 12 then
			out[id] = true
		end
	end

	return out
end

local function MarkPending()
	Feature._pendingApply = true
end

local function SafeEnableMouse(btn, enabled)
	if not btn or not btn.EnableMouse then
		return false
	end

	if InCombatLockdown() then
		MarkPending()
		return false
	end

	btn:EnableMouse(enabled and true or false)
	return true
end

local function SaveAndSetMouseEnabled(btn, enabled, saved)
	if not btn or not btn.EnableMouse then
		return
	end

	if saved[btn] == nil then
		saved[btn] = btn:IsMouseEnabled() and true or false
	end

	SafeEnableMouse(btn, enabled)
end

local function RestoreAll(saved)
	if InCombatLockdown() then
		MarkPending()
		return
	end

	for btn, wasEnabled in pairs(saved) do
		if btn and btn.EnableMouse then
			SafeEnableMouse(btn, wasEnabled and true or false)
		end
		saved[btn] = nil
	end
end

local function ApplyToButton(btn, saved)
	if not btn then
		return
	end

	SaveAndSetMouseEnabled(btn, false, saved)
end

local function ApplyToMainBar(saved)
	for i = 1, 12 do
		ApplyToButton(_G["ActionButton" .. i], saved)
	end

	for i = 1, 12 do
		ApplyToButton(_G["MainMenuBarActionButton" .. i], saved)
	end
end

local function EnumerateCandidateBars()
	local names = {
		"MainMenuBar",
		"MultiBarBottomLeft",
		"MultiBarBottomRight",
		"MultiBarLeft",
		"MultiBarRight",
		"MultiBar5",
		"MultiBar6",
		"MultiBar7",
		"MultiBar8",
	}

	local out = {}

	for i = 1, #names do
		local f = _G[names[i]]
		if f then
			out[#out + 1] = f
		end
	end

	return out
end

local function FindBarsBySystemIndex(targetIndex)
	local bars = EnumerateCandidateBars()
	local out = {}

	for i = 1, #bars do
		local b = bars[i]
		if b.systemIndex == targetIndex then
			out[#out + 1] = b
		end
	end

	return out
end

local function ApplyToBar(bar, saved)
	if not bar then
		return
	end

	if type(bar.actionButtons) == "table" and #bar.actionButtons > 0 then
		for i = 1, #bar.actionButtons do
			ApplyToButton(bar.actionButtons[i], saved)
		end
		return
	end

	local n = bar.GetName and bar:GetName()
	if n then
		for i = 1, 12 do
			ApplyToButton(_G[n .. "Button" .. i], saved)
		end
	end

	if bar.commandNamePrefix then
		local idx = bar.commandNamePrefix:match("MULTIACTIONBAR(%d+)")
		if idx then
			for i = 1, 12 do
				ApplyToButton(_G["MultiActionBar" .. idx .. "Button" .. i], saved)
			end
		end
	end
end

function Feature:Apply()
	if InCombatLockdown() then
		self._pendingApply = true
		return
	end

	self._pendingApply = false

	local db = _G.BetterUIDB or NS.DB or {}
	local ids = ParseIDs(db.clickThroughActionBars)

	RestoreAll(self._saved)

	if not next(ids) then
		return
	end

	if ids[1] then
		ApplyToMainBar(self._saved)
	end

	for id in pairs(ids) do
		if id ~= 1 then
			local bars = FindBarsBySystemIndex(id)
			for i = 1, #bars do
				ApplyToBar(bars[i], self._saved)
			end
		end
	end
end

function Feature:Enable()
	self:Apply()
end

function Feature:Disable()
	RestoreAll(self._saved)
end

local applyScheduled = false

local function ScheduleApply(delay)
	if applyScheduled then
		return
	end

	applyScheduled = true

	C_Timer.After(delay or 0.3, function()
		applyScheduled = false

		if Feature and Feature.Apply then
			Feature:Apply()
		end
	end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
f:RegisterEvent("UI_SCALE_CHANGED")
f:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
f:RegisterEvent("UPDATE_BINDINGS")
f:RegisterEvent("PLAYER_REGEN_ENABLED")

f:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		if Feature._pendingApply then
			Feature._pendingApply = false
			ScheduleApply(0.1)
		end
		return
	end

	if InCombatLockdown() then
		Feature._pendingApply = true
		return
	end

	ScheduleApply(0.3)
end)

if NS.OnSettingChanged then
	NS.OnSettingChanged(function()
		if InCombatLockdown() then
			Feature._pendingApply = true
			return
		end

		Feature:Apply()
	end)
end
