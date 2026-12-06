local _, NS = ...
local Feature = {}
NS.Features.PullCountdown = Feature
local driver = CreateFrame("Frame")
local nativeTimers = setmetatable({}, { __mode = "k" })
local deadline, wake, finish, timelineID, serial = nil, nil, nil, nil, 0
local timerKind
local PULL_ICON_SPELL = 193358 -- Grand Melee: fixed artwork, independent of equipped weapon.
local nativeTracker, subscriptions, settingSubscriptions
local subscriptionHooks = setmetatable({}, { __mode = "k" })
local countdownEvents = { START_PLAYER_COUNTDOWN = true, CANCEL_PLAYER_COUNTDOWN = true }
local soundHandles = {}
local function DB() return NS.DB or BetterUIDB or {} end
local function Editing() return NS.AddonEditMode and NS.AddonEditMode:IsEditing("pullCountdown") end
local function Unlocked() return not NS.AddonEditMode and DB().pullCountdownLocked == false end
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Number(value)
	value = Public(value)
	if type(value) == "number" and value == value and value > -math.huge and value < math.huge then return value end
end
local function MessagingLocked()
	return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and Public(C_ChatInfo.InChatMessagingLockdown()) == true
end
local function PlayKit(key, fallback)
	if not PlaySound then return end
	local played, handle = PlaySound(SOUNDKIT and SOUNDKIT[key] or fallback)
	if played and Number(handle) then
		soundHandles[#soundHandles + 1] = handle
	end
end
function Feature:TickSound(number)
	if not self.tickSounds or number < 1 or number > 5 or self.tickSounds[number] then return end
	self.tickSounds[number] = true; PlayKit("UI_COUNTDOWN_TIMER", 158565)
end
local function RestoreSubscriptions()
	if not subscriptions or not nativeTracker then return end
	settingSubscriptions = true
	for event, wanted in pairs(subscriptions) do if wanted then nativeTracker:RegisterEvent(event) end end
	settingSubscriptions = nil; subscriptions, nativeTracker = nil, nil
end
local function TakeSubscriptions()
	if InCombatLockdown() or MessagingLocked() then RestoreSubscriptions(); return end
	local tracker = _G.TimerTracker
	if not tracker or not tracker.IsEventRegistered then return end
	if subscriptions and tracker ~= nativeTracker then RestoreSubscriptions() end
	if not subscriptions then
		nativeTracker, subscriptions = tracker, {}
		for event in pairs(countdownEvents) do subscriptions[event] = Public(tracker:IsEventRegistered(event)) == true end
	end
	if not subscriptionHooks[tracker] then
		subscriptionHooks[tracker] = true
		hooksecurefunc(tracker, "RegisterEvent", function(_, event)
			event = Public(event)
			if settingSubscriptions or tracker ~= nativeTracker or not subscriptions or not countdownEvents[event] then return end
			subscriptions[event] = true
			if Feature._enabled then settingSubscriptions = true; tracker:UnregisterEvent(event); settingSubscriptions = nil end
		end)
		hooksecurefunc(tracker, "UnregisterEvent", function(_, event)
			event = Public(event)
			if not settingSubscriptions and tracker == nativeTracker and subscriptions and countdownEvents[event] then subscriptions[event] = false end
		end)
	end
	settingSubscriptions = true
	for event in pairs(countdownEvents) do tracker:UnregisterEvent(event) end
	settingSubscriptions = nil
end
local function Maximum()
	local value = Constants and Constants.PartyCountdownConstants and Number(Constants.PartyCountdownConstants.MaxCountdownSeconds)
	return value or 3600
end
local function CancelTimeline()
	local id = timelineID; timelineID = nil
	local api = C_EncounterTimeline
	if not id or not api or not api.GetEventList or not api.CancelScriptEvent then return end
	-- Query the list first: even GetEventInfo requires a still-valid ID.
	local events = api.GetEventList()
	if type(Public(events)) ~= "table" then return end
	for _, candidate in ipairs(events) do if Number(candidate) == id then
		local states = Enum and Enum.EncounterTimelineEventState
		local state = api.GetEventState and Public(api.GetEventState(id))
		if states and (state == states.Finished or state == states.Canceled) then return end
		api.CancelScriptEvent(id); return
	end end
end
local function AddTimeline(remaining)
	if timelineID or DB().pullCountdownTimeline == false or not C_EncounterTimeline or not C_EncounterTimeline.AddScriptEvent then return end
	if C_EncounterTimeline.IsFeatureEnabled and not C_EncounterTimeline.IsFeatureEnabled() then return end
	local icon = C_Spell and Number(C_Spell.GetSpellTexture(PULL_ICON_SPELL))
	if icon then timelineID = Number(C_EncounterTimeline.AddScriptEvent({ spellID = PULL_ICON_SPELL, iconFileID = icon,
		duration = remaining, maxQueueDuration = 0, overrideName = "Pull" })) end
end
local function RestoreNative()
	for timer, state in pairs(nativeTimers) do
		state.muted = false
		if not (timer.IsForbidden and timer:IsForbidden()) then state.setting = true; timer:SetAlpha(state.alpha); state.setting = nil end
	end
end
local function MaskNative(tracker, readable)
	if not tracker or type(Public(tracker.timerList)) ~= "table" then return end
	local countdownType = Enum and Enum.StartTimerType and Enum.StartTimerType.PlayerCountdown
	local challengeType = Enum and Enum.StartTimerType and Enum.StartTimerType.ChallengeModeCountdown
	if not countdownType then return end
	for _, timer in ipairs(tracker.timerList) do
		if timer and not (timer.IsForbidden and timer:IsForbidden()) then
			local kind = Public(timer.type)
			local state = nativeTimers[timer]
			local managed = kind == countdownType or (challengeType and kind == challengeType and DB().pullCountdownMythicPlus ~= false)
			if managed and Feature._enabled and readable and not InCombatLockdown() and (kind == challengeType or not MessagingLocked()) then
				if not state then
					state = { alpha = Number(timer:GetAlpha()) or 1 }; nativeTimers[timer] = state
					hooksecurefunc(timer, "SetAlpha", function(_, value)
						if state.setting or not state.muted or not Feature._enabled then return end
						state.alpha = Number(value) or state.alpha
						state.setting = true; timer:SetAlpha(0); state.setting = nil
					end)
				end
				state.muted, state.setting = true, true; timer:SetAlpha(0); state.setting = nil
			elseif state then
				state.muted, state.setting = false, true; timer:SetAlpha(state.alpha); state.setting = nil
			end
		end
	end
end
function Feature:EnsureFrame()
	if self.frame then return end
	local frame = CreateFrame("Frame", nil, UIParent); frame:Hide(); frame:SetSize(128, 80); frame:SetFrameStrata("HIGH")
	frame:SetClampedToScreen(true); frame:SetMovable(true); frame:RegisterForDrag("LeftButton")
	local text = frame:CreateFontString(nil, "OVERLAY"); text:SetPoint("CENTER")
	text:SetTextColor(1, 1, 1, 1); text:SetShadowOffset(0, 0)
	frame:SetScript("OnDragStart", function() if not InCombatLockdown() and DB().pullCountdownLocked == false then frame:StartMoving() end end)
	frame:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing(); if InCombatLockdown() then return end
		local point, _, relativePoint, x, y = frame:GetPoint(1)
		DB().pullCountdownPosition = { point = point, relativePoint = relativePoint, x = x, y = y }
	end)
	frame:SetScript("OnUpdate", function()
		if not self._enabled or InCombatLockdown() then frame:Hide(); return end
		if Editing() then return end
		if not deadline then if not Unlocked() then frame:Hide() end; return end
		local remaining = deadline - GetTime()
		if remaining <= 0 then self:Complete(); return end
		if timerKind ~= "challenge" and remaining > 5 then frame:Hide(); return end
		local value = math.ceil(remaining)
		if self.lastNumber ~= value then text:SetText(tostring(value)); self.lastNumber = value end
		self:TickSound(value)
	end)
	self.frame, self.text = frame, text
end
function Feature:ApplyAppearance()
	if not self.frame then return end
	local font = SystemFont_NamePlateCastBar or GameFontHighlight
	local file = font:GetFont()
	local size = math.floor(math.max(16, math.min(64, Number(tonumber(DB().pullCountdownFontSize)) or 32)) + .5)
	self.text:SetFont(file, size, "OUTLINE")
	self.frame:EnableMouse(Unlocked())
	self.frame:ClearAllPoints()
	local p = DB().pullCountdownPosition
	if type(p) == "table" and p.point and p.relativePoint then self.frame:SetPoint(p.point, UIParent, p.relativePoint, p.x or 0, p.y or 0)
	else self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 100) end
end
function Feature:Clear()
	serial = serial + 1; deadline = nil; self.lastNumber = nil
	timerKind = nil
	self.tickSounds = nil
	if StopSound then for _, handle in ipairs(soundHandles) do StopSound(handle) end end
	wipe(soundHandles)
	if wake then wake:Cancel(); wake = nil end
	if finish then finish:Cancel(); finish = nil end
	CancelTimeline()
	if self.frame then
		if self._enabled and Editing() then self.text:SetText("5"); self.frame:Show() else self.frame:Hide() end
	end
end
function Feature:Complete()
	local wasRunning = deadline ~= nil and timerKind ~= "challenge"
	self:Clear()
	if wasRunning and self._enabled and not InCombatLockdown() then PlayKit("UI_COUNTDOWN_FINISHED", 158566) end
end
function Feature:StartDisplay(remaining, kind)
	if timerKind == "challenge" and deadline and deadline > GetTime() then return end
	self:Clear()
	remaining = Number(remaining)
	if not self._enabled or InCombatLockdown() or (kind ~= "challenge" and MessagingLocked()) or not remaining or remaining <= 0 or remaining > Maximum() then return end
	self:EnsureFrame(); self:ApplyAppearance()
	deadline = GetTime() + remaining
	timerKind = kind or "pull"
	self.tickSounds = timerKind == "pull" and {} or nil
	MaskNative(_G.TimerTracker, true)
	if timerKind == "pull" then AddTimeline(remaining) end
	local generation = serial
	local function ShowFinalFive()
		if generation ~= serial or not self._enabled or InCombatLockdown() or not deadline or Editing() then return end
		local value = deadline - GetTime()
		if value <= 0 then self:Complete(); return end
		self.lastNumber = math.ceil(value); self.text:SetText(tostring(self.lastNumber)); self.frame:Show()
		self:TickSound(self.lastNumber)
	end
	if Editing() then self.text:SetText("5"); self.frame:Show() end
	if remaining <= 5 or timerKind == "challenge" then ShowFinalFive()
	else wake = C_Timer.NewTimer(remaining - 5, function()
		if generation ~= serial then return end
		wake = nil; ShowFinalFive()
	end) end
	finish = C_Timer.NewTimer(remaining, function() if generation == serial then finish = nil; self:Complete() end end)
end
function Feature:RefreshSettings()
	if DB().enablePullCountdown then self:Enable() else self:Disable() end
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:ResetPosition()
	if InCombatLockdown() then return end
	DB().pullCountdownPosition = nil; self:ApplyAppearance()
end
function Feature:RestorePosition() self:ApplyAppearance() end
function Feature:SavePosition()
	if not self.frame or InCombatLockdown() then return end
	local point, _, relativePoint, x, y = self.frame:GetPoint(1)
	if Number(x) and Number(y) then DB().pullCountdownPosition = { point = point, relativePoint = relativePoint, x = x, y = y } end
end
function Feature:ClearEditModePreview() if self.frame then self.frame:Hide() end end
function Feature:EnableTimeline()
	if InCombatLockdown() then return end
	if C_EncounterTimeline and C_EncounterTimeline.IsFeatureAvailable and not C_EncounterTimeline.IsFeatureAvailable() then
		NS.Print("Blizzard's Boss Timeline is unavailable on this client."); return
	end
	if C_CVar and C_CVar.SetCVar then C_CVar.SetCVar("combatWarningsEnabled", "1"); C_CVar.SetCVar("encounterTimelineEnabled", "1") end
end
function Feature:Enable()
	local remaining = deadline and deadline - GetTime()
	self._enabled = true; self:EnsureFrame(); self:ApplyAppearance()
	TakeSubscriptions()
	if not self.hooked and type(TimerTracker_StartTimerOfType) == "function" then
		self.hooked = true; hooksecurefunc("TimerTracker_StartTimerOfType", function(tracker, _, remaining)
			if self._enabled then MaskNative(tracker, Number(remaining) ~= nil) end
		end)
	end
	for _, event in ipairs({ "START_PLAYER_COUNTDOWN", "CANCEL_PLAYER_COUNTDOWN", "START_TIMER", "STOP_TIMER_OF_TYPE", "CHALLENGE_MODE_RESET", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED", "PLAYER_ENTERING_WORLD" }) do driver:RegisterEvent(event) end
	if timerKind == "challenge" and DB().pullCountdownMythicPlus == false then self:Clear(); RestoreNative(); remaining = nil end
	if remaining and remaining > 0 then
		if timerKind == "pull" then if DB().pullCountdownTimeline == false then CancelTimeline() else AddTimeline(remaining) end end
		if Editing() then self.text:SetText("5"); self.frame:Show()
		elseif (remaining <= 5 or timerKind == "challenge") and not InCombatLockdown() then self.lastNumber = math.ceil(remaining); self.text:SetText(tostring(self.lastNumber)); self.frame:Show() end
	elseif not InCombatLockdown() and (Editing() or Unlocked()) then self.text:SetText("5"); self.frame:Show()
	else self.frame:Hide() end
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; self:Clear(); driver:UnregisterAllEvents(); RestoreNative(); RestoreSubscriptions()
end
function Feature:Command(message)
	local arg = (message or ""):lower():match("^%s*(.-)%s*$")
	local seconds = arg == "" and 10 or arg == "cancel" and 0 or tonumber(arg)
	if not seconds or seconds ~= math.floor(seconds) or seconds < 0 or seconds > Maximum() then
		NS.Print("Use /buipull [seconds], /buipull 0 or /buipull cancel."); return
	end
	if not C_PartyInfo or not C_PartyInfo.DoCountdown then NS.Print("Native group countdowns are unavailable."); return end
	if InCombatLockdown() then NS.Print("Start pull countdowns outside combat."); return end
	if C_PartyInfo.DoCountdown(seconds) == false then NS.Print("Blizzard declined the countdown. Check your group permissions and current state.") end
end
driver:SetScript("OnEvent", function(_, event, arg1, remaining)
	if event == "PLAYER_LOGIN" then
		driver:UnregisterEvent("PLAYER_LOGIN")
		-- Prefer an existing boss mod's /pull. Our explicit command always works.
		local occupied = false
		for key, value in pairs(_G) do
			local command = Public(value)
			if type(key) == "string" and key:match("^SLASH_") and type(command) == "string" and command:lower() == "/pull" then occupied = true; break end
		end
		if not occupied then
			_G.SLASH_BETTERUIPULL2 = "/pull"
			SlashCmdList.BETTERUIPULL = function(message) Feature:Command(message) end
		end
		return
	end
	if not Feature._enabled then return end
	if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
		TakeSubscriptions()
		if InCombatLockdown() or (timerKind ~= "challenge" and MessagingLocked()) then Feature:Clear() end
		return
	end
	local challenge = Enum and Enum.StartTimerType and Enum.StartTimerType.ChallengeModeCountdown
	if event == "START_TIMER" then
		if challenge and Public(arg1) == challenge and DB().pullCountdownMythicPlus ~= false then
			local seconds = Number(remaining)
			if seconds and seconds > 0 and seconds <= 60 then Feature:StartDisplay(seconds, "challenge") end
		end
		return
	elseif event == "STOP_TIMER_OF_TYPE" then
		if challenge and Public(arg1) == challenge and timerKind == "challenge" then Feature:Clear() end
		return
	elseif event == "CHALLENGE_MODE_RESET" then
		if timerKind == "challenge" then Feature:Clear() end
		return
	elseif event == "CANCEL_PLAYER_COUNTDOWN" then
		if timerKind ~= "challenge" then Feature:Clear() end
		return
	end
	if event == "START_PLAYER_COUNTDOWN" then Feature:StartDisplay(remaining) else Feature:Clear() end
end)
driver:RegisterEvent("PLAYER_LOGIN")
_G.SLASH_BETTERUIPULL1 = "/buipull"
SlashCmdList.BETTERUIPULL = function(message) Feature:Command(message) end
