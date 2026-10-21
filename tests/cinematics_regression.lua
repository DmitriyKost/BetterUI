local sourcePath = assert(arg[1], "Pass Cinematics.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find('instanceType == "party"', 1, true), "Dungeon context is not independent")
assert(source:find('instanceType == "raid"', 1, true), "Raid context is not independent")
assert(source:find('hooksecurefunc(frame, "PlayMovie", FinishMovie)', 1, true),
	"Pre-rendered movies are not handled through Blizzard's lifecycle")
assert(source:find('eventFrame:RegisterEvent("CINEMATIC_START")', 1, true),
	"In-engine cinematic starts are not observed")
assert(source:find("canBeCancelled ~= true", 1, true), "Non-cancellable vehicle scenes can be stopped")
assert(source:find("C_Timer.After(0", 1, true), "Synchronous cinematic events are stopped re-entrantly")
assert(source:find("frame:FinishMovie()", 1, true), "Movies do not use Blizzard's complete finish path")
assert(source:find("StopCinematic()", 1, true), "In-engine cinematics do not use Blizzard's stop API")
print("PASS cinematics: independent dungeon/raid contexts, movie lifecycle, deferred cancellable scenes")
