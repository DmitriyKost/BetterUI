local _, NS = ...
local Feature = {}
NS.Features.CenterCross = Feature

local frame, horizontal, vertical
local enabled, rangeSpell, elapsed = false, nil, 0
local WHITE, RED = CreateColor(1, 1, 1, 1), CreateColor(179 / 255, 46 / 255, 41 / 255, 1)
-- Targeted melee attacks, not ranged interrupts or AoE radius checks. The first
-- known candidate supplies the spec's effective spell range and target hitbox.
local meleeSpells = {
	[259] = { 1329, 1766 }, [260] = { 193315, 1766 }, [261] = { 53, 200758, 1766 },
	[268] = { 100780, 116705 }, [269] = { 100780, 116705 },
	[71] = { 12294, 1464, 6552 }, [72] = { 23881, 1464, 6552 }, [73] = { 23922, 6552 },
	[66] = { 35395, 96231 }, [70] = { 35395, 96231 },
	[250] = { 49998 }, [251] = { 49998 }, [252] = { 49998 },
	[103] = { 5221 }, [104] = { 33917, 6807 }, [263] = { 17364, 60103 },
	[255] = { 186270, 259387 }, [577] = { 162794, 201427 }, [581] = { 228477 },
}
local function Public(value)
	if not (issecretvalue and issecretvalue(value)) then return value end
end
local function Color(inRange)
	-- nil is an invalid check, not out of range. Secret booleans go only to
	-- the native selector; no arithmetic or Lua branching on their value.
	if not (issecretvalue and issecretvalue(inRange)) and type(inRange) ~= "boolean" then inRange = true end
	horizontal:SetVertexColorFromBoolean(inRange, WHITE, RED)
	vertical:SetVertexColorFromBoolean(inRange, WHITE, RED)
end
local function SelectRangeSpell()
	rangeSpell = nil
	local index = GetSpecialization and Public(GetSpecialization())
	local spec = index and GetSpecializationInfo and Public(GetSpecializationInfo(index))
	if not C_Spell or not C_Spell.IsSpellInRange or not C_SpellBook then return end
	local known = C_SpellBook.IsSpellKnownOrInSpellBook or C_SpellBook.IsSpellKnown
	if not known then return end
	for _, spellID in ipairs(meleeSpells[spec] or {}) do
		if Public(known(spellID)) == true then
			local override = C_Spell.GetOverrideSpell and Public(C_Spell.GetOverrideSpell(spellID))
			rangeSpell = type(override) == "number" and override > 0 and override or spellID
			return
		end
	end
end
local function HostileTarget()
	return Public(UnitExists("target")) == true and Public(UnitCanAttack("player", "target")) == true
		and Public(UnitIsDeadOrGhost("target")) ~= true
end
local function UpdateRange()
	local inRange
	if rangeSpell and HostileTarget() then inRange = C_Spell.IsSpellInRange(rangeSpell, "target") end
	Color(inRange)
end
local function Tick(_, delta)
	elapsed = elapsed + delta
	if elapsed < .1 then return end
	elapsed = 0
	UpdateRange()
end
local function Refresh(combat)
	frame:SetShown(enabled and combat)
	frame:SetScript("OnUpdate", nil)
	Color(nil)
	if enabled and combat and rangeSpell and HostileTarget() then
		elapsed = 0; UpdateRange(); frame:SetScript("OnUpdate", Tick)
	end
end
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
		frame:SetScript("OnEvent", function(_, event, unit)
			if event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then Layout(); return end
			if event == "PLAYER_SPECIALIZATION_CHANGED" and Public(unit) ~= "player" then return end
			if event == "SPELLS_CHANGED" or event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_ENTERING_WORLD" then SelectRangeSpell() end
			Refresh(event == "PLAYER_REGEN_DISABLED" or (event ~= "PLAYER_REGEN_ENABLED" and InCombatLockdown()))
		end)
	end
	enabled = true
	for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
		"PLAYER_TARGET_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD" }) do frame:RegisterEvent(event) end
	frame:RegisterUnitEvent("UNIT_FLAGS", "target")
	Layout()
	SelectRangeSpell()
	Refresh(InCombatLockdown())
end

function Feature:Disable()
	if not frame then return end
	enabled = false; rangeSpell = nil
	frame:UnregisterAllEvents()
	frame:SetScript("OnUpdate", nil)
	frame:Hide()
end
