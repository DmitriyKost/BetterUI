-- Non-secure, presentation-only proxies: gameplay buttons and reminder state
-- are never used to manufacture an editing preview.
local _, NS = ...
local editor, style = NS.AddonEditMode, NS.ReminderStyle
local function DB() return NS.DB or BetterUIDB or {} end
local function Number(value, fallback, minimum, maximum)
	value = tonumber(value)
	if not value or value ~= value then value = fallback end
	return math.max(minimum, math.min(maximum, value))
end
local function Control(label, key, minimum, maximum, fallback)
	return { kind = "slider", label = label, min = minimum, max = maximum,
		get = function() return Number(DB()[key], fallback, minimum, maximum) end,
		set = function(value) DB()[key] = value end }
end
local function Rogue() return select(2, UnitClass("player")) == "ROGUE" end
local function Position(frame, config)
	local p = DB()[config.position]
	frame:ClearAllPoints()
	if type(p) == "table" then
		frame:SetPoint(p.point or "CENTER", UIParent, p.relativePoint or "CENTER", p.x or 0, p.y or 0)
	else frame:SetPoint(config.point or "CENTER", UIParent, config.point or "CENTER", config.x or 0, config.y) end
end
local function Icon(parent, texture, caption)
	local frame = CreateFrame("Frame", nil, parent); frame:EnableMouse(false)
	local artwork = style.Icon(frame); artwork:SetTexture(texture)
	if caption then
		local label = style.Text(frame, "GameFontHighlightSmall"); label:SetPoint("TOP", frame, "BOTTOM", 0, -2); label:SetText(caption)
	end
	return frame
end
local function Register(config)
	local feature, proxy, icons, header = NS.Features[config.feature], nil, {}, nil
	local entry
	local function Ensure()
		if proxy then return end
		proxy = CreateFrame("Frame", nil, UIParent)
		proxy:SetFrameStrata("MEDIUM"); proxy:SetMovable(true); proxy:SetClampedToScreen(true); proxy:EnableMouse(false)
		if config.talent then
			header = CreateFrame("Frame", nil, proxy); header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); style.Header(header, "TALENTS")
			local card = CreateFrame("Frame", nil, proxy); card:SetPoint("TOPLEFT", 0, -24); card:SetPoint("TOPRIGHT", 0, -24); card:SetHeight(42)
			local context = card:CreateTexture(nil, "ARTWORK"); context:SetSize(36, 36); context:SetPoint("LEFT"); context:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
			local talent = card:CreateTexture(nil, "ARTWORK"); talent:SetSize(28, 28); talent:SetPoint("LEFT", context, "RIGHT", 6, 0); talent:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
			local title = style.Text(card); title:SetPoint("TOPLEFT", 78, -3); title:SetPoint("TOPRIGHT", -6, -3); title:SetJustifyH("LEFT"); title:SetText("Talent preview")
			local detail = style.Text(card); detail:SetPoint("TOPLEFT", 78, -23); detail:SetText("Example dungeon"); detail:SetTextColor(.78, .78, .78, 1)
		else
			if config.header then
				header = CreateFrame("Frame", nil, proxy); header:SetPoint("BOTTOMLEFT", proxy, "TOPLEFT", 0, style.HEADER_GAP)
				header:SetPoint("BOTTOMRIGHT", proxy, "TOPRIGHT", 0, style.HEADER_GAP); style.Header(header, config.header)
			end
			for _, item in ipairs(config.icons()) do icons[#icons + 1] = Icon(proxy, item.icon, item.caption) end
		end
		proxy:Hide()
	end
	local function Render()
		if InCombatLockdown() then return end
		Ensure()
		if config.talent then proxy:SetSize(Number(DB().talentReminderWidth, 340, 220, 600), 66)
		else
			local size = Number(DB()[config.size], 36, 24, 64)
			local gap = Number(DB()[config.spacing], 6, 0, 16)
			proxy:SetSize(#icons * size + (#icons - 1) * gap + (config.extraWidth or 0) + (config.trailingGap and gap or 0), size)
			for index, icon in ipairs(icons) do
				icon:SetSize(size, size); icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", (index - 1) * (size + gap), 0)
			end
		end
		Position(proxy, config); proxy:SetAlpha(style.PREVIEW_ALPHA); proxy:Show()
	end
	entry = { id = config.id, label = config.label, keys = { config.position }, controls = config.controls,
		specScoped = config.specScoped, selectionInsets = config.insets,
		enabled = function() return DB()[config.enable] == true and feature._enabled == true and (not config.rogue or Rogue()) end,
		preview = Render,
		getFrame = function() return proxy end,
		refresh = function()
			if not editor:IsEditing(config.id) then
				if proxy then proxy:Hide() end
				feature:RestorePosition()
			end
			feature:RefreshForLayout()
		end,
		clearPreview = function()
			if proxy then proxy:Hide() end
			if config.combatNotice and InCombatLockdown() then feature:RefreshForLayout() end
		end,
		restorePosition = function()
			if proxy then Position(proxy, config) end
			if not editor:IsEditing(config.id) then feature:RestorePosition() end
		end,
		setPosition = function(x, y)
			DB()[config.position] = config.point and { point = "CENTER", relativePoint = "CENTER", x = x, y = y } or { x = x, y = y }
		end,
		resetPosition = function() DB()[config.position] = nil; if proxy then Position(proxy, config) end end,
		savePosition = function()
			local point, _, relativePoint, x, y = proxy:GetPoint(1)
			DB()[config.position] = { point = point, relativePoint = relativePoint, x = x, y = y }
		end,
		openAdvanced = function() NS.OpenSettingsSection(config.section) end }
	-- Center-based reminders store center offsets, not arbitrary edge anchors.
	if not config.point then entry.savePosition = function()
		local x, y = proxy:GetCenter(); local px, py = UIParent:GetCenter()
		DB()[config.position] = { x = x - px, y = y - py }
	end end
	for _, key in ipairs(config.appearance or {}) do entry.keys[#entry.keys + 1] = key end
	editor:Register(entry)
end
local function Poisons()
	local result = {}
	for _, id in ipairs({ 315584, 2823, 3408, 5761 }) do result[#result + 1] = { icon = C_Spell.GetSpellTexture(id) or 134400 } end
	return result
end
Register({ id = "roguePoisons", label = "BetterUI Rogue Poisons", feature = "RoguePoisonReminder", enable = "enableRoguePoisonReminder", rogue = true,
	position = "roguePoisonReminderPosition", point = "TOP", y = -180, size = "roguePoisonIconSize", spacing = "roguePoisonSpacing", icons = Poisons, section = "rogue",
	appearance = { "roguePoisonIconSize", "roguePoisonSpacing" }, controls = { Control("Icon size", "roguePoisonIconSize", 24, 64, 36), Control("Icon spacing", "roguePoisonSpacing", 0, 16, 6) } })
Register({ id = "dungeonPreparation", label = "BetterUI Dungeon Preparation", feature = "DungeonPreparation", enable = "enableDungeonPreparation", specScoped = true,
	position = "dungeonPrepPosition", y = -240, size = "dungeonPrepIconSize", spacing = "dungeonPrepSpacing", header = "PREPARATION", section = "dungeonPreparation",
	insets = { top = style.HEADER_HEIGHT + style.HEADER_GAP, bottom = 14 },
	icons = function() local result = {}; for _, slot in ipairs(NS.Features.DungeonPreparation:GetSlots()) do result[#result + 1] = { icon = slot.icon, caption = slot.targetSlot and (slot.targetSlot == 16 and "MH" or "OH") } end; return result end,
	appearance = { "dungeonPrepIconSize", "dungeonPrepSpacing" }, controls = { Control("Icon size", "dungeonPrepIconSize", 24, 64, 36), Control("Icon spacing", "dungeonPrepSpacing", 0, 16, 6) } })
Register({ id = "talentReminders", label = "BetterUI Talent Reminders", feature = "TalentReminders", enable = "enableTalentReminders", specScoped = true,
	position = "talentReminderPosition", y = 180, talent = true, section = "talentReminders", appearance = { "talentReminderWidth" },
	controls = { Control("Reminder width", "talentReminderWidth", 220, 600, 340) } })
Register({ id = "encounterPoisons", label = "BetterUI Encounter Poisons", feature = "EncounterPoisonReminder", enable = "enableEncounterPoisonReminder", rogue = true, combatNotice = true,
	position = "encounterPoisonPosition", point = "TOP", y = -260, size = "encounterPoisonIconSize", spacing = "encounterPoisonSpacing", extraWidth = 18, trailingGap = true, section = "encounterPoisons", icons = function() local all = Poisons(); return { all[1], all[2] } end,
	appearance = { "encounterPoisonIconSize", "encounterPoisonSpacing" }, controls = { Control("Icon size", "encounterPoisonIconSize", 24, 64, 36), Control("Icon spacing", "encounterPoisonSpacing", 0, 16, 6) } })
