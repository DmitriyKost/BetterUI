local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/MythicPlus/MythicPlusTweaks.lua")); local source = file:read("*a"); file:close()
local start = assert(source:find("function Portals:UpdateStats(", 1, true))
local finish = assert(source:find("function Portals:GetOwnedKeystoneInfo(", start, true))
local sentinel, scoreText, scoreColor, queried = {}, nil, nil, 0
local env = setmetatable({
	_ = sentinel, Portals = {},
	C_MythicPlus = {
		GetSeasonBestForMap = function(id) assert(id == 42); return { level = 10, dungeonScore = 100, durationSec = 1200 } end,
		GetSeasonBestAffixScoreInfoForMap = function() queried = queried + 1; return { "affixes" }, 250 end,
	},
	FormatDuration = function() return "20:00" end,
}, { __index = _G, __newindex = function(_, key) error("Unexpected global write: " .. tostring(key)) end })
function env.Portals:CreateStatsLines() return true end
function env.Portals:HideStatsLines() end
function env.Portals:GetMapScoreColor(score) scoreColor = score; return { r = 1, g = 1, b = 1 } end
local fn = assert(loadstring(source:sub(start, finish - 1))); setfenv(fn, env); fn()
local time = { SetText = function() end, SetTextColor = function() end, Show = function() end }
local score = { SetText = function(_, text) scoreText = text end, SetTextColor = function() end, Show = function() end }
local icon = { mapID = 42, BetterUIStatsTime = time, BetterUIStatsScore = score }
env.Portals:UpdateStats(icon, true)
assert(env._ == sentinel, "Dungeon-stat refresh overwrote the shared global underscore")
assert(queried == 1 and scoreText == "250" and scoreColor == 250, "Localizing API returns changed the displayed score")
env.C_MythicPlus.GetSeasonBestAffixScoreInfoForMap = nil
env.Portals:UpdateStats(icon, true)
assert(env._ == sentinel and queried == 1 and scoreText == "100" and scoreColor == 100)
env.Portals:UpdateStats(icon, false); assert(queried == 1 and env._ == sentinel)
print("PASS dungeon stats: no global underscore writes, correct multi-return score, optional-API fallback and disabled path")
