local _, NS = ...

local Feature = NS.Features.TalkingHead or {}
NS.Features.TalkingHead = Feature

local function ShouldHideTalkingHead()
	local db = _G.BetterUIDB or {}
	local inInstance, instanceType = IsInInstance()
	local isDelve = C_PartyInfo and C_PartyInfo.IsDelveInProgress and C_PartyInfo.IsDelveInProgress()
	if issecretvalue and issecretvalue(isDelve) then isDelve = false end
	if isDelve then return db.hideTalkingHeadInDelves and true or false end
	if inInstance and instanceType == "party" then return db.hideTalkingHeadInDungeons and true or false end
	if inInstance and instanceType == "raid" then return db.hideTalkingHeadInRaids and true or false end
	if inInstance and (instanceType == "arena" or instanceType == "pvp") then
		return db.hideTalkingHeadInPvP and true or false
	end
	if not inInstance or instanceType == "none" then
		return db.hideTalkingHeadInWorld and true or false
	end
	return false
end

local function SuppressCurrentTalkingHead(frame)
	if Feature._enabled and frame and ShouldHideTalkingHead() then frame:CloseImmediately() end
end

local function InstallHook()
	local frame = _G.TalkingHeadFrame
	if Feature._hooked or not frame or type(frame.PlayCurrent) ~= "function" then return end
	Feature._hooked = true
	hooksecurefunc(frame, "PlayCurrent", SuppressCurrentTalkingHead)
end

function Feature:Enable()
	self._enabled = true
	InstallHook()
	local frame = _G.TalkingHeadFrame
	if frame and frame:IsShown() then SuppressCurrentTalkingHead(frame) end
end

function Feature:Disable()
	self._enabled = false
end
