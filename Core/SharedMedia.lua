local ADDON_NAME = ...
local driver = CreateFrame("Frame")

local function Register()
	if not LibStub or type(LibStub.GetLibrary) ~= "function" then return false end
	local media = LibStub:GetLibrary("LibSharedMedia-3.0", true)
	if not media then return false end
	media:Register("statusbar", "BetterUI Smooth", "Interface\\AddOns\\" .. ADDON_NAME .. "\\Smooth.tga")
	driver:UnregisterEvent("ADDON_LOADED")
	return true
end

driver:SetScript("OnEvent", Register)
if not Register() then driver:RegisterEvent("ADDON_LOADED") end
