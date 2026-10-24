local _, NS = ...

local Feature = NS.Features.Cinematics or {}
NS.Features.Cinematics = Feature

local eventFrame = CreateFrame("Frame")

local function ShouldSkipCinematic()
	local inInstance, instanceType = IsInInstance()
	if not inInstance then return false end
	local db = _G.BetterUIDB or {}
	if instanceType == "party" then return db.skipDungeonCinematics and true or false end
	if instanceType == "raid" then return db.skipRaidCinematics and true or false end
	return false
end

local function FinishMovie(frame)
	if Feature._enabled and frame and ShouldSkipCinematic() then frame:FinishMovie() end
end

local function InstallMovieHook()
	local frame = _G.MovieFrame
	if Feature._movieHooked or not frame or type(frame.PlayMovie) ~= "function" then return end
	Feature._movieHooked = true
	hooksecurefunc(frame, "PlayMovie", FinishMovie)
end

local function IsPublicTrue(value)
	return not (issecretvalue and issecretvalue(value)) and value == true
end

local function StopCurrentCinematic(canBeCancelled)
	if not Feature._enabled or not ShouldSkipCinematic() then return end
	if _G.MovieFrame and MovieFrame:IsShown() then
		MovieFrame:FinishMovie()
	elseif IsInCinematicScene and IsPublicTrue(IsInCinematicScene()) then
		-- Scenes use the same UI/event as cinematics but report false for
		-- canBeCancelled. Follow Blizzard's scene branch, never VehicleExit.
		if CanCancelScene and CancelScene and IsPublicTrue(CanCancelScene()) then CancelScene() end
	elseif InCinematic and IsPublicTrue(InCinematic()) and
		(IsPublicTrue(canBeCancelled) or (canBeCancelled == nil and _G.CinematicFrame
			and IsPublicTrue(CinematicFrame.isRealCinematic))) then
		StopCinematic()
	end
end

eventFrame:SetScript("OnEvent", function(_, event, canBeCancelled)
	if event ~= "CINEMATIC_START" or not Feature._enabled or not ShouldSkipCinematic() then return end
	if issecretvalue and issecretvalue(canBeCancelled) then return end
	if type(canBeCancelled) ~= "boolean" then return end
	C_Timer.After(0, function()
		StopCurrentCinematic(canBeCancelled)
	end)
end)

function Feature:Enable()
	self._enabled = true
	InstallMovieHook()
	eventFrame:RegisterEvent("CINEMATIC_START")
	StopCurrentCinematic()
end

function Feature:Disable()
	self._enabled = false
	eventFrame:UnregisterEvent("CINEMATIC_START")
end
