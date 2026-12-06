local _, NS = ...
local Feature = {}
NS.Features.WhisperAlerts = Feature
local driver = CreateFrame("Frame")
local sounds = { { "Alarm Clock 3", 12889 }, { "Raid warning", 8959 }, { "Ready check", 8960 } }
local notice, lastSound, previewHandle, dismissTimer, noticeUntil
local function DB() return NS.DB or BetterUIDB or {} end
local function Editing() return NS.AddonEditMode and NS.AddonEditMode:IsEditing("whisperAlerts") end
local function Number(value)
	if issecretvalue and issecretvalue(value) then return end
	if type(value) == "number" and value == value and math.abs(value) <= 20000 then return value end
end
local function HideNotice()
	if dismissTimer then dismissTimer:Cancel(); dismissTimer = nil end
	noticeUntil = nil
	if notice then notice:Hide() end
end
local function ShowNotice()
	if dismissTimer then dismissTimer:Cancel() end
	noticeUntil = GetTime() + 3
	notice:Show()
	local timer
	timer = C_Timer.NewTimer(3, function()
		if dismissTimer ~= timer then return end
		dismissTimer, noticeUntil = nil, nil
		if notice and not Editing() then notice:Hide() end
	end)
	dismissTimer = timer
end
local function Sound()
	local choice = DB().whisperAlertSoundChoice
	if type(choice) ~= "number" or choice ~= choice or choice < 1 or choice > #sounds then choice = 1 end
	return sounds[math.floor(choice)]
end
function Feature:GetSoundLabel() return Sound()[1] end
function Feature:NextSound()
	if InCombatLockdown() then return end
	local current = Sound()
	for index, sound in ipairs(sounds) do if sound == current then DB().whisperAlertSoundChoice = index % #sounds + 1; return end end
end
function Feature:StopPreview()
	if previewHandle and StopSound then StopSound(previewHandle) end
	previewHandle = nil
end
function Feature:Preview()
	if InCombatLockdown() then return end
	self:StopPreview()
	local played, handle = PlaySound(Sound()[2], "Master")
	if played and not (issecretvalue and issecretvalue(handle)) then previewHandle = handle end
end
local function PositionNotice()
	if not notice then return end
	notice:ClearAllPoints()
	local p = DB().whisperAlertPosition
	if type(p) == "table" and p.point and p.relativePoint then notice:SetPoint(p.point, UIParent, p.relativePoint, p.x or 0, p.y or 0); return end
	local chat = _G.ChatFrame1
	if chat and not (chat.IsForbidden and chat:IsForbidden()) then notice:SetPoint("BOTTOMLEFT", chat, "TOPLEFT", 0, 36)
	else notice:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 220) end
end
local function EnsureNotice()
	if notice then return end
	-- Separate from faded chat. Clicking dismisses this badge only; never open
	-- native whisper UI, redirect messages or inspect conversation identities.
	notice = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
	notice:Hide(); notice:SetSize(200, 32); notice:SetFrameStrata("DIALOG")
	notice:SetMovable(true); notice:SetClampedToScreen(true)
	notice:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	notice:SetBackdropColor(.1, .08, .13, 1); notice:SetBackdropBorderColor(.85, .55, 1, 1)
	local text = notice:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER"); text:SetText("NEW WHISPER - dismiss")
	notice:SetScript("OnClick", function() if not Editing() then HideNotice() end end)
	PositionNotice()
	Feature.notice = notice
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("CHAT_MSG_WHISPER"); driver:RegisterEvent("CHAT_MSG_BN_WHISPER")
	if DB().whisperAlertVisual then
		EnsureNotice(); PositionNotice()
		if Editing() then notice:SetFrameStrata("MEDIUM"); notice:Show() else notice:SetFrameStrata("DIALOG") end
	else HideNotice() end
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:Disable()
	if not self._enabled and not previewHandle then return end
	self._enabled = false; driver:UnregisterAllEvents(); lastSound = nil
	HideNotice()
	self:StopPreview()
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end
function Feature:RefreshSettings()
	if DB().enableWhisperAlerts then self:Enable() else self:Disable() end
end
function Feature:GetHoverFrame() return notice end
function Feature:RestorePosition() if not InCombatLockdown() then PositionNotice() end end
function Feature:SavePosition()
	if not notice or InCombatLockdown() then return end
	local point, _, relativePoint, x, y = notice:GetPoint(1)
	if Number(x) and Number(y) and not (issecretvalue and (issecretvalue(point) or issecretvalue(relativePoint))) then
		DB().whisperAlertPosition = { point = point, relativePoint = relativePoint, x = x, y = y }
	end
end
function Feature:ResetPosition() if InCombatLockdown() then return end; DB().whisperAlertPosition = nil; PositionNotice() end
function Feature:ClearEditModePreview()
	if not notice then return end
	PositionNotice()
	notice:SetFrameStrata("DIALOG")
	if self._enabled and DB().whisperAlertVisual and noticeUntil and noticeUntil > GetTime() then notice:Show()
	else notice:Hide() end
end
-- Deliberately ignore all message/sender/identity arguments, including secrets.
driver:SetScript("OnEvent", function(_, event)
	if not Feature._enabled or (event ~= "CHAT_MSG_WHISPER" and event ~= "CHAT_MSG_BN_WHISPER") then return end
	if DB().whisperAlertVisual then EnsureNotice(); ShowNotice() end
	if DB().whisperAlertPlaySound then
		local now = GetTime()
		if not lastSound or now - lastSound >= 2 then PlaySound(Sound()[2], "Master"); lastSound = now end
	end
end)
