local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "RoguePoisonReminder.lua")); local source = file:read("*a"); file:close()
local first = assert(source:find("local function WarningThreshold()", 1, true))
local last = assert(source:find("\nend", first, true)) + 4
local warningsFirst = assert(source:find("function Feature:GetWarnings()", 1, true))
local warningsLast = assert(source:find("function Feature:DisplayWarnings(", warningsFirst, true))
local inside, kind, remaining = true, "party", 34 * 60
local db, secret = {}, {}
local feature = { GetRecommendedPoisons = function() return { { spellID = 1, category = "lethal" }, { spellID = 2, category = "nonlethal" } } end,
	SetSlotOrder = function(self) self.slotBySpellID = {} end }
local env = setmetatable({
	Feature = feature, NS = { DB = db },
	POISONS = { { spellID = 1, category = "lethal" }, { spellID = 2, category = "nonlethal" } },
	GetPoisonAura = function() return remaining and { remaining = remaining } end,
	GetRemainingDuration = function(aura) if aura.remaining ~= secret then return aura.remaining end end,
	IsInInstance = function() return inside, kind end,
	issecretvalue = function(value) return value == secret end,
}, { __index = _G })
local chunk = assert(loadstring("local WARNING_THRESHOLD = 300\n" .. source:sub(first, last) .. "\n" .. source:sub(warningsFirst, warningsLast - 1)))
setfenv(chunk, env); chunk()
assert(#feature:GetWarnings() == 0, "Exactly 34 minutes should pass")
remaining = 34 * 60 - 1; assert(#feature:GetWarnings() == 2, "Dungeon poisons below 34 minutes didn't warn")
remaining = 35 * 60; assert(#feature:GetWarnings() == 0)
db.dungeonPrepMinimumMinutes = 40; assert(#feature:GetWarnings() == 2, "Configured preparation duration was ignored")
db.dungeonPrepMinimumMinutes = nil; inside, kind = false, "none"
remaining = 10 * 60; assert(#feature:GetWarnings() == 0)
remaining = 299; assert(#feature:GetWarnings() == 2)
remaining = 300; assert(#feature:GetWarnings() == 0)
inside = true
for _, mode in ipairs({ "raid", "arena", "pvp", "scenario" }) do kind = mode; remaining = 1000; assert(#feature:GetWarnings() == 0) end
inside, kind = secret, secret; assert(#feature:GetWarnings() == 0, "Restricted instance data was compared")
inside, kind, remaining = true, "party", secret; assert(feature:GetWarnings() == nil, "Restricted aura handling regressed")
remaining = false; assert(#feature:GetWarnings() == 2, "Missing poisons stopped warning")
assert(source:find('EventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")', 1, true))
print("PASS poison durations: dungeon 34-minute/configured threshold, exact boundaries, five minutes elsewhere, missing/restricted auras and instance refresh event")
