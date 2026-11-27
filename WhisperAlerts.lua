local _, NS = ...
local Feature = {}
NS.Features.WhisperAlerts = Feature
local driver = CreateFrame("Frame")
local sounds = { { "Alarm Clock 3", 12889 }, { "Raid warning", 8959 }, { "Ready check", 8960 } }
local notice, lastSound, previewHandle, dismissTimer
local function HideNotice()
	if dismissTimer then dismissTimer:Cancel(); dismissTimer = nil end
	if notice then notice:Hide() end
end
local function ShowNotice()
	if dismissTimer then dismissTimer:Cancel() end
	notice:Show()
	local timer
	timer = C_Timer.NewTimer(3, function()
		if dismissTimer ~= timer then return end
		dismissTimer = nil; if notice then notice:Hide() end
	end)
	dismissTimer = timer
end
local function DB() return NS.DB or BetterUIDB or {} end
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
local function EnsureNotice()
	if notice then return end
	-- Separate from faded chat. Clicking dismisses this badge only; never open
	-- native whisper UI, redirect messages or inspect conversation identities.
	notice = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
	notice:Hide(); notice:SetSize(200, 32); notice:SetFrameStrata("DIALOG")
	notice:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	notice:SetBackdropColor(.1, .08, .13, 1); notice:SetBackdropBorderColor(.85, .55, 1, 1)
	local text = notice:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER"); text:SetText("NEW WHISPER - dismiss")
	notice:SetScript("OnClick", HideNotice)
	local chat = _G.ChatFrame1
	if chat and not (chat.IsForbidden and chat:IsForbidden()) then notice:SetPoint("BOTTOMLEFT", chat, "TOPLEFT", 0, 36)
	else notice:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 220) end
	Feature.notice = notice
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("CHAT_MSG_WHISPER"); driver:RegisterEvent("CHAT_MSG_BN_WHISPER")
	if DB().whisperAlertVisual then EnsureNotice() else HideNotice() end
end
function Feature:Disable()
	if not self._enabled and not previewHandle then return end
	self._enabled = false; driver:UnregisterAllEvents(); lastSound = nil
	HideNotice()
	self:StopPreview()
end
function Feature:RefreshSettings()
	if DB().enableWhisperAlerts then self:Enable() else self:Disable() end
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
