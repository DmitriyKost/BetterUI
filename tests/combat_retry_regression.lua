-- lua tests/combat_retry_regression.lua .
local root = (arg[1] or '.') .. '/'
local function Read(name)
	local f = assert(io.open(root .. name)); local text = f:read('*a'); f:close(); return text
end
local function Section(text, first, last)
	local start = assert(text:find(first, 1, true))
	return text:sub(start, assert(text:find(last, start + #first, true)) - 1)
end
for _, name in ipairs({ 'Modules/Resources/ClassResourceBars.lua', 'Modules/ClassFeatures/StaggerBar.lua', 'Modules/Resources/PersonalResourceBars.lua' }) do
	local source = Read(name)
	assert(source:find('RegisterEvent("PLAYER_REGEN_DISABLED")', 1, true), name .. ': no combat-entry cancellation')
	local timers, combat, ready, attempts = {}, false, false, 0
	local feature = { _enabled = true }
	local driver = {}
	function driver:SetScript(_, fn) self.callback = fn end
	local env = setmetatable({
		Feature = feature, driver = driver, frame = driver, resources = {},
		InCombatLockdown = function() return combat end,
		IsBrewmaster = function() return true end,
		C_Timer = { NewTicker = function(interval, callback)
			assert(not combat, 'Started attachment ticker in combat')
			local timer = { interval = interval, callback = callback }
			function timer:Cancel() self.cancelled = true end
			timers[#timers + 1] = timer; return timer
		end },
	}, { __index = _G })
	local code
	if name == 'Modules/Resources/ClassResourceBars.lua' then
		code = 'local retryTicker, retryTries = nil, 0\nlocal ApplyAllDesiredStates\n'
			.. Section(source, 'local function CancelRetry(', 'local function AnyFeatureEnabled(')
			.. [[
ApplyAllDesiredStates = function()
 driver._pendingApply = false; attempts()
 if Feature._enabled and not ready() then StartRetry() else CancelRetry() end
end
]] .. Section(source, 'driver:SetScript("OnEvent"', 'if NS.OnSettingChanged then')
	elseif name == 'Modules/ClassFeatures/StaggerBar.lua' then
		code = 'local retryTicker, retryTries = nil, 0\n'
			.. Section(source, 'local function CancelRetry(', 'local function CopyFontAndColor(')
			.. Section(source, 'local function StartRetry(', 'function Feature:IsEnabled(')
			.. Section(source, 'driver:SetScript("OnEvent"', 'if NS.OnSettingChanged then')
		env.TryAttach = function() attempts = attempts + 1; return ready end
		env.RestoreFrames = function() end
	else
		code = 'local retry, pending\nlocal Apply\n'
			.. Section(source, 'local function StartRetry(', 'Apply = function()')
			.. [[
Apply = function()
 attempts(); pending = Feature._enabled and not ready()
 if pending then StartRetry() end
end
local QueueApply = Apply
]] .. Section(source, 'frame:SetScript("OnEvent"', 'EventRegistry:RegisterCallback(')
	end
	env.attempts = function() attempts = attempts + 1 end
	env.ready = function() return ready end
	local loader = assert(loadstring(code .. '\nreturn StartRetry'))
	setfenv(loader, env)
	local start = loader()
	local function Latest() return timers[#timers] end
	start()
	local first = Latest()
	assert(first and not first.cancelled)
	combat = true
	driver.callback(driver, 'PLAYER_REGEN_DISABLED')
	assert(first.cancelled, name .. ': combat entry left retry running')
	local count = #timers
	driver.callback(driver, 'PLAYER_REGEN_DISABLED')
	assert(#timers == count, 'Repeated combat event created another ticker')
	combat = false
	driver.callback(driver, 'PLAYER_REGEN_ENABLED')
	assert(#timers == count + 1 and not Latest().cancelled, name .. ': combat exit lost pending retry')
	-- A callback dispatched at the combat boundary must self-cancel too.
	combat = true
	Latest().callback()
	assert(Latest().cancelled, name .. ': callback race did not stop in combat')
	ready, combat = true, false
	driver.callback(driver, 'PLAYER_REGEN_ENABLED')
	assert(#timers == count + 1, name .. ': successful combat-exit setup scheduled another retry')
	ready = false
	start()
	local last = Latest()
	combat = true; driver.callback(driver, 'PLAYER_REGEN_DISABLED')
	feature._enabled = false
	combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED')
	assert(last.cancelled and Latest() == last, name .. ': disabled feature restarted pending retries')
	print('PASS ' .. name .. ': cancel on combat entry, event recovery, callback race, no disabled restart')
end
