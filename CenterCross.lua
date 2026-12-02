local _, NS = ...
local Feature = {}
NS.Features.CenterCross = Feature

local frame, horizontal, vertical
local function Layout()
	local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor
		and PixelUtil.GetPixelToUIUnitFactor() / UIParent:GetEffectiveScale() or 1
	frame:SetSize(16 * pixel, 16 * pixel)
	horizontal:SetSize(16 * pixel, 2 * pixel)
	vertical:SetSize(2 * pixel, 16 * pixel)
end

function Feature:Enable()
	if not frame then
		frame = CreateFrame("Frame", "BetterUICenterCross", UIParent)
		frame:SetPoint("CENTER", UIParent, "CENTER")
		frame:SetFrameStrata("MEDIUM")
		frame:SetFrameLevel(1)
		frame:EnableMouse(false)
		horizontal = frame:CreateTexture(nil, "ARTWORK")
		vertical = frame:CreateTexture(nil, "ARTWORK")
		for _, texture in ipairs({ horizontal, vertical }) do
			texture:SetPoint("CENTER", frame, "CENTER")
			texture:SetColorTexture(1, 1, 1, 1)
		end
		frame:SetScript("OnEvent", Layout)
	end
	frame:RegisterEvent("UI_SCALE_CHANGED")
	frame:RegisterEvent("DISPLAY_SIZE_CHANGED")
	Layout()
	frame:Show()
end

function Feature:Disable()
	if not frame then return end
	frame:UnregisterAllEvents()
	frame:Hide()
end
