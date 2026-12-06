local _, NS = ...
local Sound = {}
NS.RollTheBonesSound = Sound
local driver = CreateFrame("Frame")
local handles, signature, previewHandle = {}, nil, nil
local wanted = false
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Volume()
	local value = tonumber(DB().cooldownManagerRTBSoundVolume) or 100
	return math.floor(math.max(0, math.min(100, value)) / 10 + 0.5) * 10
end
local function Path(volume)
	return "Interface\\AddOns\\BetterUI\\Sounds\\rtb-cash-register-" .. volume .. ".ogg"
end
local function Remove()
	if C_UnitAuras and C_UnitAuras.RemoveAuraSound then
		for _, id in ipairs(handles) do C_UnitAuras.RemoveAuraSound(id) end
	end
	handles, signature = {}, nil
end
function Sound:StopPreview()
	if previewHandle and StopSound then StopSound(previewHandle) end
	previewHandle = nil
	driver:UnregisterEvent("PLAYER_REGEN_DISABLED")
end
function Sound:Preview()
	self:StopPreview()
	if InCombatLockdown() or not NS.IsSettingsOpen or not NS.IsSettingsOpen() then return end
	local volume = Volume()
	if volume == 0 or not PlaySoundFile then return end
	local played, handle = PlaySoundFile(Path(volume), "Master")
	if not Secret(played) and played and not Secret(handle) then
		previewHandle = handle
		driver:RegisterEvent("PLAYER_REGEN_DISABLED")
	end
end
function Sound:Refresh(enabled)
	wanted = enabled == true
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
	local db, volume = DB(), Volume()
	local triple = wanted and db.cooldownManagerRTBTripleSound == true and volume > 0
	local jackpot = wanted and db.cooldownManagerRTBJackpotSound == true and volume > 0
	if not triple and not jackpot then Remove(); return end
	local nextSignature = tostring(triple) .. ":" .. tostring(jackpot) .. ":" .. volume
	if signature == nextSignature then return end
	Remove()
	local api, triggers = C_UnitAuras, Enum and Enum.UnitAuraSoundTrigger
	if not api or not api.AddAuraSound or not api.RemoveAuraSound or not triggers then return end
	local complete = true
	for _, outcome in ipairs({ { triple, 1214935 }, { jackpot, 1214937 } }) do
		if outcome[1] then
			local id = api.AddAuraSound(triggers.Added, {
				unitToken = "player", spellID = outcome[2], soundFileName = Path(volume),
				outputChannel = "Master", throttleSeconds = 1,
			})
			if not Secret(id) and type(id) == "number" then handles[#handles + 1] = id else complete = false end
		end
	end
	-- A nil handle means registration was rejected. Clear partial registrations
	-- and allow a later native lifecycle refresh to retry, without polling.
	if complete then signature = nextSignature else Remove() end
end
driver:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_DISABLED" then Sound:StopPreview()
	else Sound:Refresh(wanted) end
end)
