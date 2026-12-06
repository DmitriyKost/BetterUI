local sourcePath = assert(arg[1], "Pass Modules/QualityOfLife/Cinematics.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

assert(source:find('instanceType == "party"', 1, true), "Dungeon context is not independent")
assert(source:find('instanceType == "raid"', 1, true), "Raid context is not independent")
assert(source:find('hooksecurefunc(frame, "PlayMovie", FinishMovie)', 1, true),
	"Pre-rendered movies are not handled through Blizzard's lifecycle")
assert(source:find('eventFrame:RegisterEvent("CINEMATIC_START")', 1, true),
	"In-engine cinematic starts are not observed")
assert(not source:find("VehicleExit(", 1, true), "Cinematic skipping can eject the player from a vehicle")
assert(source:find("C_Timer.After(0", 1, true), "Synchronous cinematic events are stopped re-entrantly")
assert(source:find("frame:FinishMovie()", 1, true), "Movies do not use Blizzard's complete finish path")
assert(source:find("StopCinematic()", 1, true), "In-engine cinematics do not use Blizzard's stop API")
local enabledDungeon, instance, scene, cancellable, cinematic = true, 'party', false, false, false
local stops, cancels, movies, queue = 0, 0, 0, {}
local secret = {}
local eventFrame = {}
function eventFrame:RegisterEvent() end
function eventFrame:UnregisterEvent() end
function eventFrame:SetScript(_, fn) self.callback = fn end
local ns = { Features = {} }
local env = setmetatable({
	CreateFrame = function() return eventFrame end,
	IsInInstance = function() return true, instance end,
	InCinematic = function() return cinematic end,
	IsInCinematicScene = function() return scene end,
	CanCancelScene = function() return cancellable end,
	CancelScene = function() cancels = cancels + 1 end,
	StopCinematic = function() stops = stops + 1 end,
	issecretvalue = function(value) return value == secret end,
	C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end },
	hooksecurefunc = function() end,
	BetterUIDB = { skipDungeonCinematics = enabledDungeon, skipRaidCinematics = false },
}, { __index = _G }); env._G = env
local function Drain()
	local pending = queue; queue = {}
	for _, fn in ipairs(pending) do fn() end
end
local loader = assert(loadstring(source)); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.Cinematics
feature:Enable()
scene, cancellable = true, true
eventFrame.callback(eventFrame, 'CINEMATIC_START', false)
assert(cancels == 0, 'Scene cancelled re-entrantly')
Drain()
assert(cancels == 1 and stops == 0, 'Cancellable scene with false cinematic flag was ignored')
cancellable = false
eventFrame.callback(eventFrame, 'CINEMATIC_START', false); Drain()
assert(cancels == 1 and stops == 0, 'Unskippable scene was cancelled')
scene, cinematic = false, true
eventFrame.callback(eventFrame, 'CINEMATIC_START', false); Drain()
assert(stops == 0, 'Vehicle camera was treated as a regular cinematic')
eventFrame.callback(eventFrame, 'CINEMATIC_START', true); Drain()
assert(stops == 1, 'Regular cinematic no longer skips')
scene, cancellable = true, true
eventFrame.callback(eventFrame, 'CINEMATIC_START', false)
feature:Disable(); Drain()
assert(cancels == 1, 'Disabled feature cancelled a pending scene')
feature:Enable()
assert(cancels == 2, 'Enabling during a cancellable scene did not skip it')
instance = 'raid'
eventFrame.callback(eventFrame, 'CINEMATIC_START', false); Drain()
assert(cancels == 2, 'Dungeon preference leaked to raids')
instance = 'party'
eventFrame.callback(eventFrame, 'CINEMATIC_START', secret); Drain()
assert(cancels == 2, 'Restricted event flag was processed')
env.MovieFrame = { IsShown = function() return true end, FinishMovie = function() movies = movies + 1 end }
feature:Enable()
assert(movies == 1, 'Movie finish behavior changed')
print("PASS cinematics: deferred regular cinematics and cancellable scenes, vehicle exclusion, context/disable guards, restricted flag and movie finish")
