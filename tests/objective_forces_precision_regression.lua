-- Execute the production parser/formatter, not a duplicate parsing algorithm.
-- lua tests/objective_forces_precision_regression.lua Modules/MythicPlus/ObjectiveTracker.lua
local file = assert(io.open(arg[1] or "Modules/MythicPlus/ObjectiveTracker.lua", "r"))
local source = file:read("*a")
file:close()
local first = assert(source:find("local function GetExactWeightedProgress(", 1, true))
local last = assert(source:find("local function RestoreProgressBar(", first, true))
local indices, states, criteria = {}, {}, {}
local secret = {}
local queries = 0
local env = setmetatable({
	progressCriteriaIndices = indices,
	Scrub = function(value) if value ~= secret then return value end end,
	issecretvalue = function(value) return value == secret end,
	C_ScenarioInfo = { GetCriteriaInfo = function(index)
		queries = queries + 1
		return criteria[index]
	end },
	GetProgressState = function(bar)
		states[bar] = states[bar] or {}
		return states[bar]
	end,
}, { __index = _G })
env._G = env
local loader = assert(loadstring(source:sub(first, last - 1)
	.. "\nreturn GetExactWeightedProgress, FormatProgressLabel"))
setfenv(loader, env)
local exact, format = loader()
local function Bar(index)
	local label = { text = "native" }
	function label:GetText() return self.text end
	function label:SetFormattedText(pattern, value)
		self.text = string.format(pattern, value)
	end
	local bar = { Bar = { Label = label } }
	indices[bar] = index
	return bar
end
local bar = Bar(4)
local function Case(text, total, native, expected, expectedText)
	criteria[4] = { isWeightedProgress = true, quantity = native,
		totalQuantity = total, quantityString = text }
	local result = exact(bar, native)
	assert(result and math.abs(result - expected) < 0.0000001,
		"Incorrect weighted progress for " .. tostring(text))
	format(bar, native)
	assert(bar.Bar.Label.text == expectedText, "Incorrect force label for " .. tostring(text))
end

-- Actual user sample: the suffix does not make 5 a percentage. It is 5 points.
Case("5%", 729, 0, 5 / 729 * 100, "0.69%")
Case("500%", 729, 68, 500 / 729 * 100, "68.59%")
Case("500", 729, 68, 500 / 729 * 100, "68.59%")
Case("500 / 729", 729, 68, 500 / 729 * 100, "68.59%")
Case("47.83%", 100, 47, 47.83, "47.83%")
Case("47,83 %", 100, 47, 47.83, "47.83%")
Case(" 5 % ", 729, 0, 5 / 729 * 100, "0.69%")
Case("5\194\160%", 729, 0, 5 / 729 * 100, "0.69%")
Case("500 / 1234", 1234, 40, 500 / 1234 * 100, "40.52%")
-- The current raw count is authoritative, even if the rounded field lags.
Case("500%", 729, 0, 500 / 729 * 100, "68.59%")
Case("729%", 729, 100, 100, "100.00%")
Case("0%", 729, 0, 0, "0.00%")

local function Invalid(info, native)
	criteria[4] = info
	assert(exact(bar, native) == nil, "Invalid/restricted forces were treated as exact")
	format(bar, native)
	assert(bar.Bar.Label.text == "37%", "Invalid data did not preserve native progress")
end
Invalid(nil, 37)
Invalid(secret, 37)
Invalid(37, 37)
Invalid({ isWeightedProgress = false, totalQuantity = 729, quantityString = "5%" }, 37)
Invalid({ isWeightedProgress = secret, totalQuantity = 729, quantityString = "5%" }, 37)
for _, total in ipairs({ 0, -1, math.huge, 0 / 0, secret }) do
	Invalid({ isWeightedProgress = true, totalQuantity = total, quantityString = "5%" }, 37)
end
for _, text in ipairs({ "-5%", "5000%", "5%%", "wrong 5%", "5% extra", "5/0", secret }) do
	Invalid({ isWeightedProgress = true, totalQuantity = 729, quantityString = text }, 37)
end
Invalid({ isWeightedProgress = true, totalQuantity = secret, quantityString = "5%" }, 37)
Invalid({ isWeightedProgress = true, quantityString = "5%" }, 37)

-- Read a fresh server snapshot each time: no guessed baseline, kill cache,
-- or dependency on seeing the key start (reload/rejoin/reset all work).
Case("300%", 608, 49, 300 / 608 * 100, "49.34%")
Case("0%", 608, 0, 0, "0.00%")
local other = Bar(5)
criteria[5] = { isWeightedProgress = true, totalQuantity = 500, quantityString = "123%" }
format(other, 24)
assert(other.Bar.Label.text == "24.60%", "Pooled progress bar used another criterion")
indices[bar] = 5
format(bar, 24)
assert(bar.Bar.Label.text == "24.60%", "Rebound progress bar retained a stale count/total")

-- Never query an API with a restricted criterion or format a secret fallback.
indices[bar] = secret
local before = queries
local oldText = bar.Bar.Label.text
format(bar, secret)
assert(queries == before and bar.Bar.Label.text == oldText,
	"Restricted index/value was queried or formatted")
indices[bar] = nil
format(bar, 37)
assert(queries == before and bar.Bar.Label.text == "37%", "Unbound pool entry queried a criterion")
criteria[5].quantityString = secret
oldText = other.Bar.Label.text
format(other, secret)
assert(other.Bar.Label.text == oldText, "Secret criteria/fallback changed native text")

-- Exercise the production native-method post-hook, including two updates whose
-- rounded native percentage is identical but raw force counts differ.
local owner = {}
local hooked, active, callbacks = {}, {}, {}
local feature = { _enabled = true }
local challengeActive = true
env.Feature, env.ScenarioObjectiveTracker = feature, owner
env.progressStates, env.hookedProgressBars, env.activeProgressBars = states, hooked, active
env.IsAccessible = function() return true end
env.ShouldStyleModule = function() return true end
env.IsChallengeActive = function() return challengeActive end
env.StyleProgressBar = function(frame) env.GetProgressState(frame).styled = true end
env.RestoreProgressBar = function() error("Unexpected restoration of an active bar") end
env.FormatProgressLabel = format
local installed = 0
env.hooksecurefunc = function(frame, method, callback)
	callbacks[frame] = callbacks[frame] or {}
	assert(not callbacks[frame][method], "Duplicate progress hook installed")
	callbacks[frame][method] = callback
	installed = installed + 1
end
first = assert(source:find("local function TrackProgressBar(", 1, true))
last = assert(source:find("local function IsObjectiveComplete(", first, true))
loader = assert(loadstring(source:sub(first, last - 1) .. "\nreturn TrackProgressBar"))
setfenv(loader, env)
local track = loader()
local live = Bar(4)
function live:SetValue(value)
	self.percentage = value
	self.Bar.Label:SetFormattedText("%.0f%%", value)
	if callbacks[self] then callbacks[self].SetValue(self, value) end
end
criteria[4] = { isWeightedProgress = true, totalQuantity = 729, quantityString = "0%" }
live.percentage = 0
track(live, owner)
assert(live.Bar.Label.text == "0.00%")
criteria[4].quantityString = "5%"
live:SetValue(0)
assert(live.Bar.Label.text == "0.69%", "Unchanged rounded progress lost a raw count update")
track(live, owner)
assert(installed == 1, "Reacquired pool entry installed duplicate hooks")
feature._enabled = false
live:SetValue(0)
assert(live.Bar.Label.text == "0%", "Disabled Mythic+ feature still replaced the native label")
feature._enabled, challengeActive = true, false
live:SetValue(0)
assert(live.Bar.Label.text == "0%", "Decimal forces applied outside an active challenge")
challengeActive = true
live:SetValue(0)
assert(live.Bar.Label.text == "0.69%", "Reactivated challenge did not restore exact forces")

print("PASS objective forces: real 5/729 sample, raw counters, bounded/secret fallback, fresh snapshots, pooled rebinding, same-rounded-value hooks, feature lifecycle")
