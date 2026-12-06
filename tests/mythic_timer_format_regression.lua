local root = (arg[1] or "."):gsub("/$", "") .. "/"
local file = assert(io.open(root .. "Modules/MythicPlus/ObjectiveTracker.lua")); local source = file:read("*a"); file:close()
local start = assert(source:find("local challengeClock =", 1, true))
local finish = assert(source:find("local function StyleChallengeBlock()", start, true))
local feature, ns = { _enabled = true }, { DB = { mythicPlusElapsedTimer = true } }
local secret = {}
local text = { value = "21:26" }
function text:GetText() return self.value end
function text:SetText(value) self.value = value end
local bar = { value = 1286 }
function bar:SetValue(value) self.value = value end
function bar:SetStatusBarColor(...) self.color = { ... } end
local block = { TimeLeft = text, timeLimit = 2040, StatusBar = bar }
local env = setmetatable({ Feature = feature, NS = ns,
	TIMER_COLOR = { 0.75, 0.65, 0.12, 1 }, TIMER_EXPIRED_COLOR = { 0.70, 0.18, 0.16, 1 },
	ShouldStyleModule = function() return feature._enabled end,
	Scrub = function(value) if value ~= secret then return value end end,
	SecondsToClock = function(seconds) return ("%d:%02d"):format(math.floor(seconds / 60), math.floor(seconds % 60)) end,
	ScenarioObjectiveTracker = { ChallengeModeBlock = block },
}, { __index = _G }); env._G = env
local load = assert(loadstring(source:sub(start, finish - 1) .. "\nreturn UpdateChallengeClock")); setfenv(load, env)
local update = load()
update(block, 754); assert(text.value == "12:34 / 34:00" and bar.value == 754)
assert(bar.color[1] == 0.75, "Running key lost normal gold")
ns.DB.mythicPlusElapsedTimer = false; feature:RefreshClockFormat(); assert(text.value == "21:26" and bar.value == 1286)
ns.DB.mythicPlusElapsedTimer = true; feature:RefreshClockFormat(); assert(text.value == "12:34 / 34:00" and bar.value == 754)
text.value = "0:00"; update(block, 2100); assert(text.value == "35:00 / 34:00" and bar.value == 2040, "Overtime fill/text incorrect")
assert(bar.color[1] == 0.70 and bar.color[2] == 0.18 and bar.color[3] == 0.16, "Expired key did not use BetterUI muted red")
feature._enabled = false; feature:RefreshClockFormat(); assert(text.value == "0:00" and bar.value == 0)
feature._enabled = true; block.timeLimit = 1800; text.value = "29:55"; update(block, 5)
assert(text.value == "0:05 / 30:00", "New key reused old time limit")
assert(bar.color[1] == 0.75, "New key retained expired color")
ns.DB.mythicPlusElapsedTimer = false; text.value = "0:00"; update(block, 1800)
assert(bar.color[1] == 0.75 and bar.value == 0 and text.value == "0:00", "Remaining mode did not restore empty native fill at the limit")
ns.DB.mythicPlusElapsedTimer = true
text.value = "30:00"; update(block, 0); assert(bar.value == 0, "Elapsed-mode bar starts filled")
text.value = "15:00"; update(block, 900); assert(bar.value == 900)
text.value = "Native restricted fallback"; update(block, secret); feature:RefreshClockFormat()
assert(text.value == "Native restricted fallback", "Restricted sample reused cached elapsed time")
text.value = secret; update(block, 6); feature:RefreshClockFormat(); assert(text.value == secret)
assert(source:find('hooksecurefunc(block, "UpdateTime", UpdateChallengeClock)', 1, true))
print("PASS key clock/fill: elapsed/limit, empty start, progress, immediate option/disable restoration, overtime, new key and restricted fallback")
