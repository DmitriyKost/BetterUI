local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/Reminders/RoguePoisonReminder.lua")); local source = file:read("*a"); file:close()
local first = assert(source:find("local function WarningThreshold()", 1, true))
local last = assert(source:find("\nend", first, true)) + 4
local warningsFirst = assert(source:find("function Feature:GetWarnings()", 1, true))
local warningsLast = assert(source:find("function Feature:DisplayWarnings(", warningsFirst, true))
local inside, kind, remaining = true, "party", 34 * 60
local keyActive, encounterActive = false, false
local db, secret = {}, {}
local feature = { GetRecommendedPoisons = function() return { { spellID = 1, category = "lethal" }, { spellID = 2, category = "nonlethal" } } end,
	SetSlotOrder = function(self) self.slotBySpellID = {} end }
local env = setmetatable({
	Feature = feature, NS = { DB = db },
	GetDB = function() return db end, IsSpellKnown = function() return false end,
	POISONS = { { spellID = 1, category = "lethal" }, { spellID = 2, category = "nonlethal" } },
	GetPoisonAura = function() return remaining and { remaining = remaining } end,
	GetRemainingDuration = function(aura) if aura.remaining ~= secret then return aura.remaining end end,
	IsInInstance = function() return inside, kind end,
	C_ChallengeMode = { IsChallengeModeActive = function() return keyActive end },
	IsEncounterInProgress = function() return encounterActive end,
	issecretvalue = function(value) return value == secret end,
}, { __index = _G })
local chunk = assert(loadstring("local WARNING_THRESHOLD = 300\n" .. source:sub(first, last) .. "\n" .. source:sub(warningsFirst, warningsLast - 1)))
setfenv(chunk, env); chunk()
assert(#feature:GetWarnings() == 0, "Exactly 34 minutes should pass")
remaining = 34 * 60 - 1; assert(#feature:GetWarnings() == 2, "Dungeon poisons below 34 minutes didn't warn")
remaining = 35 * 60; assert(#feature:GetWarnings() == 0)
db.dungeonPrepMinimumMinutes = 40; assert(#feature:GetWarnings() == 2, "Configured preparation duration was ignored")
remaining, keyActive = 20 * 60, true
assert(#feature:GetWarnings() == 0, "Active M+ still uses the preparation threshold")
remaining = 299; assert(#feature:GetWarnings() == 2, "Active M+ lost the five-minute warning")
remaining = 300; assert(#feature:GetWarnings() == 0, "Exactly five minutes should pass in an active key")
keyActive, encounterActive, remaining = false, true, 20 * 60
assert(#feature:GetWarnings() == 0, "Running encounter still uses the preparation threshold")
encounterActive, keyActive = false, secret
assert(#feature:GetWarnings() == 0, "Restricted key state should not enable preparation warnings")
keyActive = false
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
local driver = { events = {}, RegisterEvent = function(self, event) self.events[event] = true end,
	RegisterUnitEvent = function() end, SetScript = function(self, _, callback) self.callback = callback end }
env.CreateFrame = function() return driver end
env.IsRogue = function() return true end
feature._enabled = true
feature.Refresh = function(self) self.lastWarnings = self:GetWarnings() end
local eventStart = assert(source:find("local EventFrame = CreateFrame", 1, true))
local events = assert(loadstring(source:sub(eventStart)))
setfenv(events, env); events()
remaining, inside, kind, keyActive = 1000, true, "party", false
db.dungeonPrepMinimumMinutes = nil
driver.callback(driver, "CHALLENGE_MODE_START")
assert(feature.challengeModeStarted and #feature.lastWarnings == 0, "Start event didn't switch threshold before getter updated")
driver.callback(driver, "PLAYER_REGEN_ENABLED")
assert(#feature.lastWarnings == 0, "Between-pull refresh restored preparation warnings")
driver.callback(driver, "CHALLENGE_MODE_RESET")
assert(not feature.challengeModeStarted and #feature.lastWarnings == 2, "Key reset didn't restore preparation threshold")
keyActive = true; driver.callback(driver, "PLAYER_ENTERING_WORLD")
assert(#feature.lastWarnings == 0, "Reload/re-entry during a key restored preparation warnings")
keyActive = false; driver.callback(driver, "PLAYER_ENTERING_WORLD")
assert(#feature.lastWarnings == 2)
assert(driver.events.ENCOUNTER_START and driver.events.ENCOUNTER_END)
print("PASS poison durations: preparation thresholds, active-key/encounter five-minute boundaries, start-event latch, between pulls, reset/re-entry and restricted aura handling")
