-- Read the user's saved base palette, never rendered nameplates or private APIs.
local _, NS = ...
local Colors = {}
NS.PlatynatorColors = Colors

local function Public(value)
	if not (issecretvalue and issecretvalue(value)) then return value end
end
local function Table(value) if type(Public(value)) == "table" then return value end end
local function Number(value)
	value = Public(value)
	if type(value) == "number" and value == value and value > -math.huge and value < math.huge then return value end
end
local function RGB(value)
	value = Table(value)
	if not value then return end
	local r, g, b = Number(value.r), Number(value.g), Number(value.b)
	if r and g and b and r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1 then return r, g, b end
end
local function MainDesign(profile, unit)
	local designs = Table(profile.designs)
	if not designs then return Table(profile.design_all) end
	local assignments = Table(profile.design_assignments)
	if assignments then
		-- Use the base design, not special target/range/combat/size overrides.
		for index = #assignments, 1, -1 do
			local entry = Table(assignments[index])
			local criteria = entry and Table(entry.criteria)
			if criteria and (#criteria == 0 or #criteria == 1 and (criteria[1] == "can-attack" or criteria[1] == "cannot-attack")) then
				local matches = #criteria == 0
				if not matches and UnitCanAttack then
					local canAttack = Public(UnitCanAttack("player", unit))
					matches = canAttack == true and criteria[1] == "can-attack" or canAttack == false and criteria[1] == "cannot-attack"
				end
				if matches then
					local style = Public(entry.style)
					return type(style) == "string" and Table(designs[style]) or nil
				end
			end
		end
		return
	end
	local style = Public(profile.style)
	return type(style) == "string" and Table(designs[style]) or nil
end
local function HealthRules(unit)
	if not C_AddOns or not C_AddOns.IsAddOnLoaded("Platynator") then return end
	local config = Table(_G.PLATYNATOR_CONFIG)
	local profiles = config and Table(config.Profiles)
	if not profiles then return end
	local name = Public(_G.PLATYNATOR_CURRENT_PROFILE)
	local profile = type(name) == "string" and Table(profiles[name]) or nil
	profile = profile or Table(profiles.DEFAULT)
	if not profile then return end
	local design = MainDesign(profile, unit)
	local bars = design and Table(design.bars)
	if not bars then return end
	for _, bar in ipairs(bars) do
		bar = Table(bar)
		if bar and Public(bar.kind) == "health" then return Table(bar.autoColors) end
	end
end
local function Reaction(unit)
	if UnitSelectionType then
		local selection = Number(UnitSelectionType(unit))
		if not selection then return end
		if selection == 2 then return "neutral" elseif selection == 1 then return "unfriendly" end
	else
		local reaction = UnitReaction and Number(UnitReaction(unit, "player"))
		if not reaction then return end
		if reaction == 4 then return "neutral" elseif reaction == 3 then return "unfriendly" end
	end
	local friendly = Public(UnitIsFriend("player", unit))
	if friendly == true then return "friendly" elseif friendly == false then return "hostile" end
end
local function Category(unit, rule, instanceType)
	local classification = Public(UnitClassification(unit))
	local enabled = Table(rule.enabled)
	if type(classification) ~= "string" or not enabled then return end
	if classification == "worldboss" then return enabled.boss and "boss" or nil end
	if classification == "normal" or classification == "trivial" or classification == "minus" then
		if Public(rule.applyCasterAlways) ~= true then return "trivial" end
	elseif classification == "elite" then
		local level = UnitEffectiveLevel and Number(UnitEffectiveLevel(unit))
		local last = Table(_G.PLATYNATOR_LAST_INSTANCE)
		local current = last and ((instanceType == "party" and last.inDungeon == true) or (instanceType == "raid" and last.inRaid == true))
		local baseline = current and Number(last.level) or nil
		baseline = baseline or (UnitEffectiveLevel and Number(UnitEffectiveLevel("player")))
		if not level or not baseline then return end
		local boss = level == -1
		if instanceType == "raid" and UnitIsBossMob then boss = boss or Public(UnitIsBossMob(unit)) == true end
		if enabled.boss and (boss or instanceType ~= "raid" and level == baseline + 2) then return "boss" end
		if enabled.miniboss and (instanceType == "raid" and level >= baseline + 2 or instanceType ~= "raid" and level == baseline + 1) then return "miniboss" end
	else
		return
	end
	local mana = UnitHasPowerType and Enum and Enum.PowerType and Public(UnitHasPowerType(unit, Enum.PowerType.Mana))
	if mana == true then return "caster" elseif mana == false then return classification == "elite" and "melee" or "trivial" end
end

function Colors:GetBaseColor(unit)
	unit = Public(unit)
	if type(unit) ~= "string" then return end
	local rules = HealthRules(unit)
	if not rules or Public(UnitIsPlayer(unit)) ~= false then return end
	if UnitTreatAsPlayerForDisplay and Public(UnitTreatAsPlayerForDisplay(unit)) ~= false then return end
	local reaction = Reaction(unit)
	if not reaction then return end
	local instanceType
	if IsInInstance then local _, kind = IsInInstance(); instanceType = Public(kind) end
	for _, rule in ipairs(rules) do
		rule = Table(rule)
		local palette = rule and Table(rule.colors)
		local kind = rule and Public(rule.kind)
		local color
		if palette then
			if kind == "fixed" then
				color = palette.fixed
			elseif kind == "tapped" then
				local controlled = UnitPlayerControlled and Public(UnitPlayerControlled(unit))
				if controlled == false and UnitIsTapDenied and Public(UnitIsTapDenied(unit)) == true then color = palette.tapped end
			elseif kind == "eliteType" and reaction ~= "friendly" and reaction ~= "neutral" then
				if Public(rule.instancesOnly) ~= true or instanceType == "party" or instanceType == "raid" then
					local category = Category(unit, rule, instanceType)
					local enabled = Table(rule.enabled)
					if category and enabled and Public(enabled[category]) == true then color = palette[category] end
				end
			elseif kind == "rarity" then
				local classification = Public(UnitClassification(unit))
				if classification == "rare" then color = palette.rare elseif classification == "rareelite" then color = palette.rareElite end
			elseif kind == "inCombat" and UnitAffectingCombat and Public(UnitAffectingCombat(unit)) == true then
				color = palette.inCombat
			elseif kind == "reaction" then
				color = palette[reaction]
			end
		end
		-- Threat, quest, range, target emphasis and aura overrides are deliberately
		-- excluded: this is base-palette inheritance, not a second nameplate engine.
		if Public(color) ~= nil then return RGB(color) end
	end
end
