local INTERRUPTED_RED = { 0.70, 0.18, 0.16, 1 }

local function ApplyInterruptedColor(castBar)
	if not castBar or castBar:IsForbidden() or not castBar.stoppedCast then
		return
	end

	castBar:SetStatusBarColor(unpack(INTERRUPTED_RED))
end

local function HookCastBar(castBar)
	if not castBar or castBar._buiInterruptedColorHooked then
		return
	end

	castBar._buiInterruptedColorHooked = true
	castBar:HookScript("OnUpdate", ApplyInterruptedColor)
	ApplyInterruptedColor(castBar)
end

local function HookNamePlate(namePlate)
	local unitFrame = namePlate and namePlate.UnitFrame
	HookCastBar(unitFrame and unitFrame.castBar)
end

local function ApplyBetterBlizzPlatesCompatibility()
	if not C_AddOns.IsAddOnLoaded("BetterBlizzPlates") or not BetterBlizzPlatesDB then
		return
	end

	BetterBlizzPlatesDB.castBarNoInterruptColor = {
		INTERRUPTED_RED[1],
		INTERRUPTED_RED[2],
		INTERRUPTED_RED[3],
		INTERRUPTED_RED[4],
	}

	for _, namePlate in ipairs(C_NamePlate.GetNamePlates()) do
		HookNamePlate(namePlate)
	end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == "BetterBlizzPlates" then
			ApplyBetterBlizzPlatesCompatibility()
		end
		return
	end

	if event == "PLAYER_LOGIN" then
		ApplyBetterBlizzPlatesCompatibility()
		return
	end

	if C_AddOns.IsAddOnLoaded("BetterBlizzPlates") then
		HookNamePlate(C_NamePlate.GetNamePlateForUnit(arg1))
	end
end)

ApplyBetterBlizzPlatesCompatibility()
