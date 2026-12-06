local root = (arg[1] or '.') .. '/'
local now, combat, sent, timers, prints, active, added, cancelled = 0, false, {}, {}, {}, { [777] = true }, {}, {}
local sounds, stopped = {}, {}
local messagingLocked = false
local secret = {}
local function Object()
	local o = { scripts = {}, events = {}, alpha = 1, shown = true }
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterEvent(event) self.events[event] = nil end
	function o:UnregisterAllEvents() self.events = {} end
	function o:IsEventRegistered(event) return self.events[event] == true end
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:GetAlpha() return self.alpha end
	function o:SetAlpha(value) self.alpha = value end
	function o:IsForbidden() return false end
	function o:SetFont(file, size, flags) self.font = { file, size, flags } end
	function o:SetText(text) assert(self.font, 'Font not initialized'); self.text = text end
	function o:CreateFontString() self.label = Object(); return self.label end
	function o:GetPoint() return 'CENTER', nil, 'CENTER', 4, 8 end
	for _, method in ipairs({ 'SetSize', 'SetPoint', 'SetFrameStrata', 'SetClampedToScreen', 'SetMovable', 'RegisterForDrag',
		'EnableMouse', 'ClearAllPoints', 'SetTextColor', 'SetShadowOffset', 'StartMoving', 'StopMovingOrSizing' }) do o[method] = function() end end
	return o
end
local objects, count = {}, 100
local ns = { DB = { enablePullCountdown = true, pullCountdownTimeline = true, pullCountdownLocked = true }, Features = {}, Print = function(text) prints[#prints + 1] = text end }
local cvars = {}
local nativeTimer, tracker = Object(), Object()
tracker.timerList = {}
tracker.events.START_PLAYER_COUNTDOWN, tracker.events.CANCEL_PLAYER_COUNTDOWN, tracker.events.START_TIMER = true, true, true
tracker.timerList[1] = nativeTimer
local env = setmetatable({
	CreateFrame = function() local o = Object(); objects[#objects + 1] = o; return o end,
	UIParent = {}, SlashCmdList = {}, Enum = { StartTimerType = { PlayerCountdown = 3, ChallengeModeCountdown = 2 } },
	Constants = { PartyCountdownConstants = { MaxCountdownSeconds = 3600 } },
	SystemFont_NamePlateCastBar = { GetFont = function() return 'native-font', 12 end },
	GetTime = function() return now end, InCombatLockdown = function() return combat end,
	wipe = function(t) for key in pairs(t) do t[key] = nil end end,
	PlaySound = function(kit) sounds[#sounds + 1] = kit; return true, #sounds end,
	PlaySoundFile = function() error('Removed custom pull audio was played') end,
	StopSound = function(handle) stopped[#stopped + 1] = handle end,
	issecretvalue = function(value) return value == secret end,
	C_Spell = { GetSpellTexture = function(id) assert(id == 193358, 'Pull icon still follows Auto Attack/main hand'); return 12345 end },
	C_PartyInfo = { DoCountdown = function(seconds) sent[#sent + 1] = seconds; return true end },
	C_ChatInfo = { InChatMessagingLockdown = function() return messagingLocked end },
	MuteSoundFile = function() error('Globally muted a sound file') end,
	C_CVar = { SetCVar = function(key, value) cvars[key] = value end },
	C_EncounterTimeline = { IsFeatureEnabled = function() return true end,
		AddScriptEvent = function(info) count = count + 1; active[count] = true; added[#added + 1] = info; return count end,
		GetEventList = function() local list = {}; for id in pairs(active) do list[#list + 1] = id end; return list end,
		CancelScriptEvent = function(id) assert(active[id], 'Cancelled expired timeline ID'); active[id] = nil; cancelled[#cancelled + 1] = id end },
	C_Timer = { NewTimer = function(delay, fn)
		local t = { at = now + delay, callback = fn }; timers[#timers + 1] = t
		function t:Cancel() self.cancelled = true end
		return t
	end },
	TimerTracker = tracker,
	TimerTracker_StartTimerOfType = function(_, kind) nativeTimer.type = kind end,
}, { __index = _G }); env._G = env
env.hooksecurefunc = function(object, method, callback)
	if type(object) == 'string' then
		local key, fn, native = object, method, env[object]
		env[key] = function(...) native(...); fn(...) end
	else local native = object[method]; object[method] = function(self, ...) native(self, ...); callback(self, ...) end end
end
local loader = assert(loadfile(root .. 'Modules/Combat/PullCountdown.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature, driver = ns.Features.PullCountdown, objects[1]
local function Event(event, ...) driver.scripts.OnEvent(driver, event, ...) end
local function Advance(time)
	now = time
	local work = {}; for _, timer in ipairs(timers) do work[#work + 1] = timer end
	for _, timer in ipairs(work) do if not timer.cancelled and not timer.fired and timer.at <= now then timer.fired = true; timer.callback() end end
	if feature.frame and feature.frame.shown and feature.frame.scripts.OnUpdate then feature.frame.scripts.OnUpdate(feature.frame) end
end
feature:Disable(); assert(#objects == 1, 'Disabled startup created display or altered timers')
Event('PLAYER_LOGIN'); assert(env.SLASH_BETTERUIPULL2 == '/pull')
feature:Command(''); feature:Command('5'); feature:Command('cancel')
assert(sent[1] == 10 and sent[2] == 5 and sent[3] == 0 and #added == 0, 'Commands bypassed native event/permission transport')
feature:Command('-1'); feature:Command('1.5'); feature:Command('3601'); feature:Command('bad'); assert(#sent == 3)
env.C_PartyInfo.DoCountdown = function() return false end
feature:Command('10'); assert(prints[#prints]:find('declined', 1, true) and #added == 0)
env.C_PartyInfo.DoCountdown = function(seconds) sent[#sent + 1] = seconds; return true end
feature:Enable()
assert(not tracker.events.START_PLAYER_COUNTDOWN and not tracker.events.CANCEL_PLAYER_COUNTDOWN and tracker.events.START_TIMER,
	'Default player-countdown audio still receives events, or PvP/M+ timer handlers were removed')
assert(not tracker.events.START_PLAYER_COUNTDOWN and not tracker.events.CANCEL_PLAYER_COUNTDOWN and tracker.events.START_TIMER,
	'Native pre-five audio still runs, or non-pull timers lost their event')
feature:EnableTimeline(); assert(cvars.combatWarningsEnabled == '1' and cvars.encounterTimelineEnabled == '1')
env.TimerTracker_StartTimerOfType(tracker, 3, 10, 10)
assert(nativeTimer.alpha == 0, 'Original large player countdown was not masked')
Event('START_PLAYER_COUNTDOWN', secret, 10, 10, true, secret) -- sender identity is deliberately ignored
assert(#sounds == 0, 'Removed pull intro still played')
assert(#added == 1 and added[1].duration == 10 and added[1].overrideName == 'Pull' and not feature.frame.shown)
assert(added[1].spellID == 193358 and added[1].iconFileID == 12345)
assert(feature.text.font[2] == 32 and feature.text.font[3] == 'OUTLINE')
ns.DB.pullCountdownFontSize = 24; local timerCount = #timers; feature:RefreshSettings()
assert(#timers == timerCount and #added == 1 and feature.text.font[2] == 24, 'Appearance edit restarted/sent the pull')
Advance(4.9); assert(not feature.frame.shown)
assert(#sounds == 0, 'Countdown audio started before the final five seconds')
Advance(5); assert(feature.frame.shown and feature.text.text == '5')
assert(#sounds == 1 and sounds[1] == 158565)
Advance(5.2); assert(#sounds == 1, 'A countdown number replayed its sound')
Advance(6); assert(feature.text.text == '4')
Advance(7); assert(feature.text.text == '3')
Advance(8); assert(feature.text.text == '2')
Advance(9.1); assert(feature.text.text == '1')
local ticks = 0; for _, kit in ipairs(sounds) do if kit == 158565 then ticks = ticks + 1 end end
assert(ticks == 5, 'Final-five audio did not play exactly once per number')
active[101] = nil -- engine expiry happened before the local finish callback
Advance(10); assert(not feature.frame.shown and #cancelled == 0 and active[777])
assert(sounds[#sounds] == 158566, 'Natural completion lost the native finish cue')
Event('START_PLAYER_COUNTDOWN', 'sender', 20, 20)
local obsoleteWake = timers[#timers - 1]
Event('CANCEL_PLAYER_COUNTDOWN'); assert(not feature.frame.shown and cancelled[#cancelled] == 102 and active[777])
obsoleteWake.callback(); assert(not feature.frame.shown, 'Stale wake revived a canceled countdown')
Event('START_PLAYER_COUNTDOWN', 'sender', 4, 4); assert(feature.frame.shown and feature.text.text == '4')
combat = true; Event('PLAYER_REGEN_DISABLED'); assert(not feature.frame.shown and not active[103])
assert(tracker.events.START_PLAYER_COUNTDOWN and tracker.events.START_TIMER, 'Combat did not restore native presentation ownership')
Event('START_PLAYER_COUNTDOWN', 'sender', 5, 5); assert(not feature.frame.shown and #added == 3)
local requests = #sent; feature:Command('5'); assert(#sent == requests)
combat = false; Event('START_PLAYER_COUNTDOWN', secret, secret, secret); assert(not feature.frame.shown)
env.TimerTracker_StartTimerOfType(tracker, 3, secret, secret); assert(nativeTimer.alpha == 1, 'Unreadable native countdown was hidden with no replacement')
env.TimerTracker_StartTimerOfType(tracker, 3, 10, 10); nativeTimer:SetAlpha(.8); assert(nativeTimer.alpha == 0)
env.TimerTracker_StartTimerOfType(tracker, 1, 20, 20); assert(nativeTimer.alpha == .8, 'Reused PvP/start timer kept pull masking')
feature:Disable(); assert(not feature.frame.shown and not next(driver.events) and nativeTimer.alpha == .8)
assert(tracker.events.START_PLAYER_COUNTDOWN and tracker.events.CANCEL_PLAYER_COUNTDOWN and tracker.events.START_TIMER)
assert(#stopped > 0, 'Canceled/disabled pull playback was not cleaned up')
ns.DB.pullCountdownLocked = false; feature:Enable(); Advance(now)
assert(feature.frame.shown and feature.text.text == '5', 'Placement preview disappeared on its first frame')
ns.DB.pullCountdownLocked = true; feature:RefreshSettings(); assert(not feature.frame.shown, 'Locking left the placement preview onscreen')
messagingLocked = true; Event('ADDON_RESTRICTION_STATE_CHANGED')
assert(tracker.events.START_PLAYER_COUNTDOWN and not feature.frame.shown, 'Restricted chat state did not restore native handling')
local soundCount = #sounds; Event('START_PLAYER_COUNTDOWN', secret, secret, secret)
assert(#sounds == soundCount)
messagingLocked = false; Event('ADDON_RESTRICTION_STATE_CHANGED'); assert(not tracker.events.START_PLAYER_COUNTDOWN)
feature:Disable()
tracker:UnregisterEvent('START_PLAYER_COUNTDOWN'); tracker:UnregisterEvent('CANCEL_PLAYER_COUNTDOWN')
feature:Enable(); feature:Disable()
assert(not tracker.events.START_PLAYER_COUNTDOWN and not tracker.events.CANCEL_PLAYER_COUNTDOWN,
	'Enabled native countdown events that another addon had already removed')
tracker:RegisterEvent('START_PLAYER_COUNTDOWN'); tracker:RegisterEvent('CANCEL_PLAYER_COUNTDOWN')
feature:Enable(); tracker:UnregisterEvent('START_PLAYER_COUNTDOWN'); feature:Disable()
assert(not tracker.events.START_PLAYER_COUNTDOWN and tracker.events.CANCEL_PLAYER_COUNTDOWN,
	'Disable undid another addon taking native countdown ownership')
env.Enum.EncounterTimelineEventState = { Active = 0, Finished = 2, Canceled = 3 }
env.C_EncounterTimeline.GetEventState = function() return 2 end
feature:Enable(); Event('START_PLAYER_COUNTDOWN', 'sender', 5, 5)
local removed = #cancelled; Event('CANCEL_PLAYER_COUNTDOWN')
assert(#cancelled == removed, 'Finished event awaiting native removal was canceled again')
feature:Disable()
-- A separately registered boss mod retains its command.
feature:Enable()
local soundsBefore, timelineBefore = #sounds, #added
local start = now
env.TimerTracker_StartTimerOfType(tracker, 2, 10, 10); Event('START_TIMER', 2, 10, 10)
assert(nativeTimer.alpha == 0 and tracker.events.START_TIMER and feature.text.text == '10' and feature.frame.shown,
	'Mythic+ classic artwork was not replaced without removing its native handler')
Advance(start + 4); assert(feature.text.text == '6')
Event('CANCEL_PLAYER_COUNTDOWN'); Event('START_TIMER', 1, 40, 40)
assert(feature.frame.shown and feature.text.text == '6', 'Unrelated player/PvP timer cancels M+ preparation')
Advance(start + 5); Event('START_TIMER', 2, 10, 10)
assert(feature.text.text == '5', 'Repeated native start restarted the M+ preparation countdown')
Advance(start + 10)
assert(not feature.frame.shown and #sounds == soundsBefore and #added == timelineBefore,
	'M+ preparation duplicated native audio or created a second boss timeline event')
env.TimerTracker_StartTimerOfType(tracker, 2, 10, 10); Event('START_TIMER', 2, 10, 10)
ns.DB.pullCountdownMythicPlus = false; feature:RefreshSettings()
assert(not feature.frame.shown and nativeTimer.alpha == .8, 'Opting out did not restore native M+ artwork')
ns.DB.pullCountdownMythicPlus = true; messagingLocked = true
env.TimerTracker_StartTimerOfType(tracker, 2, 10, 10); Event('START_TIMER', 2, 10, 10)
Event('ADDON_RESTRICTION_STATE_CHANGED')
assert(feature.frame.shown and nativeTimer.alpha == 0, 'Chat lockdown incorrectly blocks local public M+ countdown rendering')
Event('STOP_TIMER_OF_TYPE', 1); assert(feature.frame.shown)
Event('STOP_TIMER_OF_TYPE', 2); assert(not feature.frame.shown)
messagingLocked = false
local editing = true
ns.AddonEditMode = { IsEditing = function(_, id) return editing and id == 'pullCountdown' end }
feature:RefreshSettings(); local previewTimers = #timers
Advance(now + 1)
assert(feature.text.text == '5' and feature.frame.shown and #timers == previewTimers and #sounds == soundsBefore,
	'Edit Mode preview scheduled countdowns or played sounds')
editing = false; feature:RefreshSettings(); assert(not feature.frame.shown)
feature:Disable()
env.SLASH_OTHER1 = '/pull'; env.SLASH_BETTERUIPULL2 = nil; Event('PLAYER_LOGIN')
assert(env.SLASH_BETTERUIPULL2 == nil and env.SLASH_BETTERUIPULL1 == '/buipull')
print('PASS pull countdown: native group transport, command conflicts/validation, final-five white outlined display, full timeline/cancel/expiry, combat/private isolation, native timer reuse, stable refresh and owned cleanup')
