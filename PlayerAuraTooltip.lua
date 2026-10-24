local _, NS = ...
local Feature = {}
NS.Features.PlayerAuraTooltip = Feature

local function IsSecret(value)
	if issecretvalue and issecretvalue(value) then return true end
	return type(value) == "table" and issecrettable and issecrettable(value)
end

local function IsPublicFalse(value)
	return not IsSecret(value) and value == false
end

local labels = { never = "NeverSecret", contextual = "ContextuallySecret", always = "AlwaysSecret", unknown = "Unknown" }
local methods = {
	SetUnitAura = { indexed = true },
	SetUnitBuff = { indexed = true, filter = "HELPFUL" },
	SetUnitDebuff = { indexed = true, filter = "HARMFUL" },
	SetUnitAuraByAuraInstanceID = {},
	SetUnitBuffByAuraInstanceID = {},
	SetUnitDebuffByAuraInstanceID = {},
}

local function GetTooltipSpellID(tooltip)
	if not tooltip.GetPrimaryTooltipData then return nil end
	local data = tooltip:GetPrimaryTooltipData()
	if IsSecret(data) then return nil, true end
	if type(data) ~= "table" then return nil end
	local kind = data.type
	if IsSecret(kind) then return nil, true end
	local types = Enum and Enum.TooltipDataType
	if not types or (kind ~= types.UnitAura and kind ~= types.Spell) then return nil end
	local id = data.id
	if IsSecret(id) then return nil, true end
	if type(id) == "number" and id > 0 then return id end
end

local function AddDetails(tooltip, method, unit, auraID, filter)
	if not Feature._enabled or IsSecret(unit) or unit ~= "player" then return end
	-- The native tooltip has already queried the aura in Blizzard's execution
	-- context. UnitAura tooltip metadata uses id for the spell, not the instance.
	local spellID, restricted = GetTooltipSpellID(tooltip)
	-- Aura access has a global restriction in addition to slot/instance secrecy.
	-- Require explicit permission for both before making any addon-side query.
	if not spellID and not restricted and not IsSecret(auraID) and type(auraID) == "number" and auraID > 0
		and not IsSecret(filter) and C_Secrets and C_Secrets.ShouldAurasBeSecret
		and IsPublicFalse(C_Secrets.ShouldAurasBeSecret()) and C_UnitAuras then
		local definition = methods[method]
		local aura
		if definition.indexed then
			filter = filter or definition.filter or "HELPFUL"
			if C_Secrets.ShouldUnitAuraIndexBeSecret and C_UnitAuras.GetAuraDataByIndex
				and IsPublicFalse(C_Secrets.ShouldUnitAuraIndexBeSecret(unit, auraID, filter)) then
				aura = C_UnitAuras.GetAuraDataByIndex(unit, auraID, filter)
			end
		elseif C_Secrets.ShouldUnitAuraInstanceBeSecret and C_UnitAuras.GetAuraDataByAuraInstanceID
			and IsPublicFalse(C_Secrets.ShouldUnitAuraInstanceBeSecret(unit, auraID)) then
			aura = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, auraID)
		end
		if not IsSecret(aura) and type(aura) == "table" and not IsSecret(aura.spellId)
			and type(aura.spellId) == "number" and aura.spellId > 0 then spellID = aura.spellId end
	end
	local secrecy = "unknown"
	local blacklist = NS.Features.PlayerAuraBlacklist
	if spellID and blacklist then secrecy = blacklist:GetSecrecyStatus(spellID) end
	tooltip:AddDoubleLine("Spell ID", spellID and tostring(spellID) or "Unavailable (restricted or unknown)", 0.7, 0.7, 0.7, 1, 1, 1)
	tooltip:AddDoubleLine("Aura secrecy", labels[secrecy] or labels.unknown, 0.7, 0.7, 0.7, 1, 1, 1)
	-- SetUnitAura's native processing has finished sizing before this post-hook.
	tooltip:Show()
end

function Feature:Enable()
	self._enabled = true
	if self._hooked or not _G.GameTooltip then return end
	self._hooked = true
	for method in pairs(methods) do
		if type(GameTooltip[method]) == "function" then
			local name = method
			hooksecurefunc(GameTooltip, name, function(tooltip, unit, auraID, filter)
				AddDetails(tooltip, name, unit, auraID, filter)
			end)
		end
	end
end

function Feature:Disable()
	self._enabled = false
end
