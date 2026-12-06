local root = (arg[1] or '.') .. '/'
local function Read(name) local f = assert(io.open(root .. name)); local text = f:read('*a'); f:close(); return text end
local kind, difficulty, combat = 'party', 23, false
local secret = {}
local ns = { DB = {}, Features = {} }
local hidden, cancelled, unregistered = 0, 0, 0
local visual = { Hide = function() hidden = hidden + 1 end, StopMovingOrSizing = function() end }
local env = setmetatable({ InCombatLockdown = function() return combat end,
	GetInstanceInfo = function() return 'Instance', kind, difficulty end,
	issecretvalue = function(value) return value == secret end,
	CancelDurationTimer = function() cancelled = cancelled + 1 end,
	UnregisterStateDriver = function() unregistered = unregistered + 1 end,
	ActiveKey = function() return false end,
	EnsureRoot = function() error('ALLOWED_GAMEPLAY') end,
}, { __index = _G }); env._G = env
local style = assert(loadfile(root .. 'Modules/Reminders/ReminderStyle.lua')); setfenv(style, env); style('BetterUI', ns)
local function Guard(name, first, last, method)
	local source = Read(name); local a = assert(source:find(first, 1, true)); local b = assert(source:find(last, a + #first, true))
	local feature = { _enabled = true, _driver = true,
		Context = function() error('ALLOWED_GAMEPLAY') end,
		ResetDismissals = function() assert(ns.ReminderStyle.AllowsDifficulty(), 'Reset a dismissal outside an allowed context') end }
	local chunk = assert(loadstring('local NS, Feature, root = ...\n' .. source:sub(a, b - 1) .. '\nreturn ' .. method))
	setfenv(chunk, env); return chunk(ns, feature, visual), feature
end
local prep, prepFeature = Guard('Modules/Reminders/DungeonPreparation.lua', 'local function Refresh()', 'QueueRefresh = function()', 'Refresh')
local talents, talentFeature = Guard('Modules/Reminders/TalentReminders.lua', 'function Feature:Check(force)', 'local function Queue()', 'Feature.Check')
local function Exercise(allowed)
	assert(ns.ReminderStyle.AllowsDifficulty() == allowed)
	for _, entry in ipairs({ { prep, prepFeature }, { talents, talentFeature } }) do
		local ok, result = pcall(entry[1], entry[2], true)
		if allowed then assert(not ok and tostring(result):find('ALLOWED_GAMEPLAY', 1, true), result)
		else assert(ok, result) end
	end
end
for _, case in ipairs({ { 'none', 0 }, { 'party', 1 }, { 'party', 2 }, { 'party', 24 }, { 'raid', 14 }, { 'raid', 16 }, { 'pvp', 0 }, { 'party', secret }, { secret, 23 } }) do
	kind, difficulty = case[1], case[2]; Exercise(false)
end
kind, difficulty = 'party', 23; Exercise(true)
kind, difficulty = 'party', 8; Exercise(true)
ns.DB.remindersAllDifficulties = false; kind, difficulty = 'party', 2; Exercise(false)
ns.DB.remindersAllDifficulties = true
for _, case in ipairs({ { 'none', 0 }, { 'party', 1 }, { 'party', 2 }, { 'raid', 16 } }) do kind, difficulty = case[1], case[2]; Exercise(true) end
assert(hidden > 0 and cancelled > 0 and unregistered == 1, 'Blocked preparation retained visibility driver/timer')
assert(not Read('Modules/Reminders/RoguePoisonReminder.lua'):find('AllowsDifficulty', 1, true)
	and not Read('Modules/Reminders/EncounterPoisonReminder.lua'):find('AllowsDifficulty', 1, true), 'Shared difficulty scope accidentally restricted poison mechanics')
print('PASS reminder difficulty: Mythic/M+ only by default, normal/heroic/raid/world/secret suppression, explicit opt-in, real pre-query guards, timer/driver cleanup and poison exemption')
