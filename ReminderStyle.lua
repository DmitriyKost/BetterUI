local _, NS = ...

-- Presentation only; callers own visibility, layout and secure actions.
local Style = {
	HEADER_HEIGHT = 22,
	HEADER_GAP = 2,
	PREVIEW_ALPHA = 0.4,
	COUNTDOWN_FONT = "GameFontHighlightOutline",
}
NS.ReminderStyle = Style

function Style.Text(parent, font)
	local text = parent:CreateFontString(nil, "OVERLAY", font or "SystemFont_NamePlateCastBar")
	text:SetShadowOffset(0, 0)
	text:SetTextColor(1, 1, 1, 1)
	return text
end

function Style.Header(parent, caption, rightExtension)
	parent:SetHeight(Style.HEADER_HEIGHT)
	local background = parent:CreateTexture(nil, "BACKGROUND")
	background:SetPoint("TOPLEFT")
	background:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", rightExtension or 0, 0)
	background:SetColorTexture(0.10, 0.10, 0.10, 0.65)
	local separator = parent:CreateTexture(nil, "BORDER")
	separator:SetPoint("BOTTOMLEFT")
	separator:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", rightExtension or 0, 0)
	separator:SetHeight(1)
	separator:SetColorTexture(0, 0, 0, 0.5)
	local label = Style.Text(parent)
	label:SetAllPoints(parent)
	label:SetText(caption)
	parent.Background, parent.Separator, parent.Label = background, separator, label
end

function Style.Icon(parent)
	local background = parent:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints(parent)
	background:SetColorTexture(0, 0, 0, 1)
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(parent)
	icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	local border = CreateFrame("Frame", nil, parent)
	border:SetAllPoints(parent)
	border:SetFrameLevel(parent:GetFrameLevel() + 3)
	border:EnableMouse(false)
	local edges = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local edge = border:CreateTexture(nil, "OVERLAY", nil, 7)
		edge:SetColorTexture(0, 0, 0, 1)
		if side == "TOP" or side == "BOTTOM" then
			edge:SetPoint(side .. "LEFT"); edge:SetPoint(side .. "RIGHT"); edge:SetHeight(2)
		else
			edge:SetPoint("TOP" .. side); edge:SetPoint("BOTTOM" .. side); edge:SetWidth(2)
		end
		edges[#edges + 1] = edge
	end
	return icon, border, edges
end

function Style.Marker(parent)
	local marker = Style.Text(parent, "NumberFontNormalSmall")
	marker:SetPoint("BOTTOM", 0, 3)
	marker:SetTextColor(1, 0.75, 0.2, 1)
	return marker
end

function Style.Cooldown(parent)
	local cooldown = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
	cooldown:SetPoint("TOPLEFT", 2, -2)
	cooldown:SetPoint("BOTTOMRIGHT", -2, 2)
	cooldown:SetHideCountdownNumbers(false)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetCountdownFont(Style.COUNTDOWN_FONT)
	return cooldown
end
