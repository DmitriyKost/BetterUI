local root = (arg[1] or '.') .. '/'
local objects, played, stopped, timers = {}, {}, {}, {}
local now, combat = 0, false
local private = setmetatable({}, { __tostring = function() error('Private whisper formatted') end,
	__index = function() error('Private whisper inspected') end })
local function Object(parent)
	local o = { parent = parent, shown = true, scripts = {}, events = {} }; objects[#objects + 1] = o
	function o:SetScript(event, fn) assert(event ~= 'OnUpdate'); self.scripts[event] = fn end
	function o:HookScript(event, fn) self.scripts[event] = fn end
	function o:IsVisible() return self.shown end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:Hide() self.shown = false end
	function o:Show() self.shown = true end
	function o:CreateFontString() local text = Object(self); self.textRegion = text; return text end
	function o:SetText(text) self.text = text end
	function o:ClearAllPoints() self.point = nil end
	function o:SetPoint(...) self.point = { ... } end
	function o:GetPoint() return unpack(self.point or {}, 1, 5) end
	return setmetatable(o, { __index = function(_, method)
		if method:match('^Set') then return function() end end
	end })
end
local ns = { Features = {}, DB = { enableWhisperAlerts = false, whisperAlertPlaySound = true, whisperAlertVisual = true, whisperAlertSoundChoice = 1 } }
local env = setmetatable({
	CreateFrame = function(_, _, parent) return Object(parent) end,
	UIParent = Object(), GetTime = function() return now end,
	InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == private end,
	PlaySound = function(id, channel) assert(channel == 'Master'); played[#played + 1] = id; return true, #played end,
	StopSound = function(handle) stopped[#stopped + 1] = handle end,
	C_Timer = { NewTimer = function(delay, callback)
		assert(delay == 3)
		local timer = { callback = callback, Cancel = function(self) self.cancelled = true end }
		timers[#timers + 1] = timer; return timer
	end },
}, { __index = _G }); env._G = env
local fn = assert(loadfile(root .. 'Modules/Social/WhisperAlerts.lua')); setfenv(fn, env); fn('BetterUI', ns)
local feature, driver = ns.Features.WhisperAlerts, objects[#objects]
feature:Disable(); assert(next(driver.events) == nil and not feature.notice)
ns.DB.enableWhisperAlerts = true; feature:RefreshSettings()
assert(driver.events.CHAT_MSG_WHISPER and driver.events.CHAT_MSG_BN_WHISPER and not feature.notice.shown)
local allocated = #objects
combat = true; driver.scripts.OnEvent(driver, 'CHAT_MSG_WHISPER', private, private, private)
assert(feature.notice.shown and feature.notice.parent == env.UIParent and played[1] == 12889)
assert(feature.notice.textRegion.text == 'NEW WHISPER - dismiss')
for _ = 1, 20 do driver.scripts.OnEvent(driver, 'CHAT_MSG_BN_WHISPER', private, private) end
assert(#played == 1 and #objects == allocated, 'Whisper burst spammed sounds or allocated new badges')
assert(timers[1].cancelled, 'New whispers did not replace the old expiry timer')
timers[1].callback(); assert(feature.notice.shown, 'Cancelled earlier whisper timer hid the latest notice')
timers[#timers].callback(); assert(not feature.notice.shown, 'Badge did not expire after three seconds')
feature.notice.scripts.OnClick(); assert(not feature.notice.shown)
now = 2; driver.scripts.OnEvent(driver, 'CHAT_MSG_BN_WHISPER', private)
assert(feature.notice.shown and #played == 2)
feature:NextSound(); feature:Preview(); assert(#played == 2, 'Combat preview/configuration allowed')
combat = false; feature:NextSound(); assert(feature:GetSoundLabel() == 'Raid warning')
feature:Preview(); assert(played[3] == 8959); feature:StopPreview(); assert(stopped[1] == 3)
ns.DB.whisperAlertPlaySound = false; ns.DB.whisperAlertVisual = false; feature:RefreshSettings()
assert(not feature.notice.shown)
assert(timers[#timers].cancelled, 'Disabling the badge left its expiry timer active')
now = 5; driver.scripts.OnEvent(driver, 'CHAT_MSG_WHISPER', private)
assert(not feature.notice.shown and #played == 3)
feature:Disable(); assert(next(driver.events) == nil)
driver.scripts.OnEvent(driver, 'CHAT_MSG_WHISPER', private); assert(#played == 3)
combat = false
local editing = true
ns.AddonEditMode = { IsEditing = function(_, id) return editing and id == 'whisperAlerts' end, RefreshEntries = function() end }
ns.DB.enableWhisperAlerts, ns.DB.whisperAlertVisual = true, true
local timerCount = #timers
feature:RefreshSettings(); assert(feature.notice.shown and #timers == timerCount, 'Edit Mode preview started a fake whisper expiry')
feature.notice.scripts.OnClick(); assert(feature.notice.shown, 'Clicking preview dismissed the placement badge')
ns.DB.whisperAlertPosition = { point = 'CENTER', relativePoint = 'CENTER', x = 25, y = 70 }
feature:RestorePosition(); assert(feature.notice.point[4] == 25 and feature.notice.point[5] == 70)
feature:SavePosition(); assert(ns.DB.whisperAlertPosition.x == 25)
driver.scripts.OnEvent(driver, 'CHAT_MSG_WHISPER', private)
now = now + 3; timers[#timers].callback(); assert(feature.notice.shown, 'Live whisper expiry hid an active placement preview')
editing = false; feature:ClearEditModePreview(); assert(not feature.notice.shown)
editing = true; feature:RefreshSettings(); driver.scripts.OnEvent(driver, 'CHAT_MSG_WHISPER', private)
now = now + 1; editing = false; feature:ClearEditModePreview()
assert(feature.notice.shown, 'Leaving Edit Mode discarded a still-active real whisper')
now = now + 2; timers[#timers].callback(); assert(not feature.notice.shown)
feature:ResetPosition(); assert(ns.DB.whisperAlertPosition == nil and feature.notice.point[1] == 'BOTTOMLEFT')
feature:Disable(); ns.AddonEditMode = nil
-- Execute the actual settings section, including closed/combat late callbacks.
local file = assert(io.open(root .. 'Core/Settings.lua')); local settings = file:read('*a'); file:close()
local first = assert(settings:find('\tif NS.Features.WhisperAlerts then', 1, true))
local last = assert(settings:find('\n\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "continuousResources"', first, true))
local content = Object()
env.NS = ns
env.CreateCollapsibleSection = function() return { Content = content, SetContentHeight = function() end } end
env.CreateCheckbox = function(_, _, _, key, _, _, callback)
	local check = Object(); check.key, check.callback = key, callback; return check
end
env.SetCheckboxEnabled = function(check, enabled) check.enabled = enabled end
local build = assert(loadstring('return function(panel, root)\n' .. settings:sub(first, last - 1) .. '\nend'))
setfenv(build, env)
local panel = { _buiChecks = {} }; ns.DB.enableWhisperAlerts = false
local before = #played; build()(panel, Object())
assert(not feature._enabled and #played == before and #panel._buiChecks == 3, 'Settings construction enabled or previewed alerts')
local preview
for _, o in ipairs(objects) do if o.text == 'Preview' then preview = o end end
assert(preview)
preview.scripts.OnClick(); assert(#played == before + 1)
content.shown = false; content.scripts.OnHide()
before = #played; preview.scripts.OnClick(); assert(#played == before, 'Hidden settings played a stale preview')
content.shown = true; combat = true; preview.scripts.OnClick(); assert(#played == before, 'Combat settings preview allowed')
print('PASS whisper alerts: opt-in normal/BN events, no payload/identity access, independent badge and sound, burst throttling, combat-safe notification, OOC preview and disable cleanup')
