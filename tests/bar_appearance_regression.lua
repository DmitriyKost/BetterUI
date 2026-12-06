local root = (arg[1] or '.') .. '/'
local ns = { DB = {} }
local loader = assert(loadfile(root .. 'Modules/Appearance/BarAppearance.lua')); loader('BetterUI', ns)
local appearance = ns.BarAppearance
assert(appearance:IconCrop() == .08, 'Default crop no longer preserves existing artwork')
for _, case in ipairs({ { 0, 0 }, { 12, .12 }, { -1, 0 }, { 30, .12 }, { 2.6, .03 },
	{ 'bad', .08 }, { math.huge, .08 }, { 0 / 0, .08 } }) do
	assert(appearance:IconCrop(case[1]) == case[2], 'Invalid crop boundary/default normalization')
end
ns.DB.iconArtworkCrop = 0; assert(appearance:IconCrop() == 0, 'Zero crop overwritten by fallback')
ns.DB.iconArtworkCrop = nil
local default, smooth = 'Interface\\Buttons\\WHITE8X8', 'Interface\\AddOns\\BetterUI\\Smooth.tga'
assert(appearance:Texture(default) == default and appearance:Texture(smooth) == smooth,
	'Default changed the existing mix of flat and smooth feature fills')
for _, choice in ipairs(appearance.Textures) do
	ns.DB.barTextureStyle = choice.key
	local asset = appearance:Texture(default)
	if choice.key == 'default' or choice.key == 'flat' then assert(asset == default)
	else
		local path = asset:match('BetterUI\\(.+)$')
		local file = assert(io.open(root .. assert(path), 'rb')); local bytes = file:read('*a'); file:close()
		assert(#bytes == 32786 and bytes:byte(3) == 2 and bytes:byte(17) == 32, 'Invalid generated texture')
		for offset = 19, #bytes, 4 do
			local b, g, r, a = bytes:byte(offset, offset + 3)
			assert(r == g and g == b and a == 255, 'Fill texture introduced a tint or alpha holes')
		end
	end
end
ns.DB.barTextureStyle = 'unrecognized'
assert(appearance:Texture(smooth) == smooth, 'Malformed texture choice did not retain the existing default')
local original = { .82, .06, .08, .7 }
assert(appearance:Color('ROGUE_COMBO_POINTS', original) == original)
ns.DB.barResourceColors = { ROGUE_COMBO_POINTS = { .1, .2, .3 }, ROGUE_CHARGED_POINTS = { .4, .5, .6 },
	MONK_CHI = { .7, .8, .9 }, unknown = { 1, 0, 0 }, DRUID_COMBO_POINTS = { 2, -1, .5 } }
local color = appearance:Color('ROGUE_COMBO_POINTS', original)
assert(color[1] == .1 and color[4] == .7 and appearance:Color('ROGUE_COMBO_POINTS', original) == color,
	'Custom colors lost alpha or allocate a new color on every update')
assert(appearance:Color('ROGUE_CHARGED_POINTS', original)[1] == .4
	and appearance:Color('MONK_CHI', original)[1] == .7
	and appearance:Color('DRUID_COMBO_POINTS', original) == original,
	'Class/charged colors leaked across resource kinds or accepted invalid RGB')
local copy = appearance:CopyColors(ns.DB.barResourceColors)
assert(copy.unknown == nil and copy.DRUID_COMBO_POINTS == nil and copy.ROGUE_COMBO_POINTS ~= ns.DB.barResourceColors.ROGUE_COMBO_POINTS)
copy.ROGUE_COMBO_POINTS[1] = .9
assert(ns.DB.barResourceColors.ROGUE_COMBO_POINTS[1] == .1, 'Editing staged colors mutated saved/runtime colors')
for _, path in ipairs({ 'Modules/UnitFrames/UnitFrames.lua', 'Modules/Resources/PersonalResourceBars.lua', 'Modules/Resources/EnergyResourceLayout.lua', 'Modules/Resources/ClassResourceBars.lua',
	'Modules/ClassFeatures/StaggerBar.lua', 'Modules/ClassFeatures/MaelstromWeaponBar.lua', 'Modules/ClassFeatures/BladeFlurryBar.lua', 'Modules/CastBars/PlayerCastBar.lua', 'Modules/Cooldowns/CooldownManager.lua',
	'Modules/Combat/BossAbilities.lua', 'Modules/Combat/DamageMeter.lua', 'Modules/MythicPlus/ObjectiveTracker.lua' }) do
	local file = assert(io.open(root .. path)); local source = file:read('*a'); file:close()
	assert(source:find('NS.BarAppearance:Texture(', 1, true), path .. ' omitted shared texture resolution')
end
print('PASS bar appearance: unchanged defaults, fixed asset allowlist, opaque grayscale textures, independent validated class/charged colors, stable cached identities and fill integrations')
