local sourcePath = assert(arg[1], "Pass Modules/QualityOfLife/TalkingHead.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find('instanceType == "party"', 1, true), "Dungeon suppression is not independent")
assert(source:find('instanceType == "raid"', 1, true), "Raid suppression is not independent")
assert(source:find('C_PartyInfo.IsDelveInProgress()', 1, true), "Delves are not identified through their native API")
assert(source:find('instanceType == "arena" or instanceType == "pvp"', 1, true),
	"Arena and battleground suppression is incomplete")
assert(source:find('not inInstance or instanceType == "none"', 1, true),
	"World suppression does not use the outdoor context")
assert(source:find('hooksecurefunc(frame, "PlayCurrent", SuppressCurrentTalkingHead)', 1, true),
	"Talking Head playback is not observed at its native lifecycle point")
assert(source:find("frame:CloseImmediately()", 1, true),
	"Suppression does not use Blizzard's complete dismissal path")
assert(not source:find("UnregisterEvent", 1, true), "Talking Head events are unregistered")
assert(not source:find("SetScript", 1, true), "Talking Head scripts are replaced")
print("PASS talking head: world/dungeon/raid/delve/PvP contexts, native dismissal, one lifecycle hook")
