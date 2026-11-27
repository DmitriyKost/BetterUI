-- Shared fill choices; native masks, values and semantic colors stay separate.
local _, NS = ...
local Appearance = {}
NS.BarAppearance = Appearance
function Appearance:IconCrop(percent)
	if percent == nil then percent = (NS.DB or BetterUIDB or {}).iconArtworkCrop end
	if (issecretvalue and issecretvalue(percent)) or type(percent) ~= "number" or percent ~= percent
		or percent == math.huge or percent == -math.huge then percent = 8 end
	return math.floor(math.max(0, math.min(12, percent)) + .5) / 100
end
local assets = {
	flat = "Interface\\Buttons\\WHITE8X8",
	smooth = "Interface\\AddOns\\BetterUI\\Smooth.tga",
	soft = "Interface\\AddOns\\BetterUI\\Soft.tga",
	dim = "Interface\\AddOns\\BetterUI\\Dim.tga",
}
Appearance.Textures = {
	{ key = "default", name = "Default (current feature styles)" },
	{ key = "flat", name = "Flat" }, { key = "smooth", name = "Smooth" },
	{ key = "soft", name = "Soft (subtle shading)" }, { key = "dim", name = "Dim (darker shading)" },
}
Appearance.Colors = {
	{ key = "ROGUE_COMBO_POINTS", name = "Rogue: Combo Points", color = { .82, .06, .08 } },
	{ key = "ROGUE_CHARGED_POINTS", name = "Rogue: Supercharged points", color = { .08, .42, .9 } },
	{ key = "ROGUE_BLADE_FLURRY", name = "Rogue: Blade Flurry", color = { .90, .38, .08 } },
	{ key = "ROGUE_ENVENOM", name = "Rogue: Envenom", color = { .22, .65, .12 } },
	{ key = "DRUID_COMBO_POINTS", name = "Druid: Combo Points", color = { .82, .06, .08 } },
	{ key = "MONK_CHI", name = "Monk: Chi", color = { .07, .58, .62 } },
	{ key = "MONK_STAGGER_GREEN", name = "Monk: Light Stagger", color = { .22, .55, .22 } },
	{ key = "MONK_STAGGER_YELLOW", name = "Monk: Moderate Stagger", color = { .75, .65, .12 } },
	{ key = "MONK_STAGGER_RED", name = "Monk: Heavy Stagger", color = { .70, .18, .16 } },
	{ key = "PALADIN_HOLY_POWER", name = "Paladin: Holy Power", color = { .85, .65, .12 } },
	{ key = "MAGE_ARCANE_CHARGES", name = "Mage: Arcane Charges", color = { .35, .55, .95 } },
	{ key = "WARLOCK_SOUL_SHARDS", name = "Warlock: Soul Shards", color = { .55, .28, .8 } },
	{ key = "DEATHKNIGHT_RUNES", name = "Death Knight: Runes", color = { .25, .65, .85 } },
	{ key = "EVOKER_ESSENCE", name = "Evoker: Essence", color = { .2, .7, .55 } },
	{ key = "SHAMAN_MAELSTROM_WEAPON", name = "Shaman: Maelstrom Weapon", color = { .12, .60, .85 } },
	{ key = "SKYRIDING_VIGOR", name = "Skyriding: Vigor", color = { .75, .65, .12 } },
}
local colorKeys = {}
for _, definition in ipairs(Appearance.Colors) do colorKeys[definition.key] = true end
local function ValidColor(color)
	if type(color) ~= "table" then return false end
	for index = 1, 3 do
		local value = color[index]
		if type(value) ~= "number" or value ~= value or value < 0 or value > 1 then return false end
	end
	return true
end
function Appearance:Texture(default, choice)
	choice = choice or (NS.DB or BetterUIDB or {}).barTextureStyle
	return assets[choice] or default
end
function Appearance:CopyColors(source)
	local result = {}
	if type(source) == "table" then
		for key, color in pairs(source) do
			if colorKeys[key] and ValidColor(color) then result[key] = { color[1], color[2], color[3] } end
		end
	end
	return result
end
local cachedColors = {}
function Appearance:Color(key, fallback)
	local colors = (NS.DB or BetterUIDB or {}).barResourceColors
	local color = type(colors) == "table" and colors[key]
	if not colorKeys[key] or not ValidColor(color) then return fallback end
	local cached = cachedColors[key]
	if not cached or cached[1] ~= color[1] or cached[2] ~= color[2] or cached[3] ~= color[3] then
		cached = { color[1], color[2], color[3], fallback and fallback[4] or 1 }
		cachedColors[key] = cached
	end
	return cached
end
