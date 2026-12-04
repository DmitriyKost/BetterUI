local root = (arg[1] or '.') .. '/'
local function Read(path)
	local file = assert(io.open(root .. path, 'rb'), 'Missing package dependency: ' .. path)
	local content = file:read('*a'); file:close(); return content
end
local toc = Read('BetterUI.toc')
assert(toc:match('## Version: %d+%.%d+%.%d+'), 'Missing semantic addon version')
assert(toc:match('## Interface: %d+'), 'Missing Retail interface marker')
local seen, count = {}, 0
for line in toc:gmatch('[^\r\n]+') do
	if line:match('%.lua$') then
		assert(not seen[line], 'Duplicate module: ' .. line)
		assert(#Read(line) > 0, 'Empty runtime module: ' .. line)
		count = count + 1; seen[line] = count
	end
end
for _, pair in ipairs({
	{ 'Core.lua', 'BarAppearance.lua' }, { 'SquareCooldownIcons.lua', 'CooldownManager.lua' },
	{ 'Core.lua', 'SharedMedia.lua' }, { 'SharedMedia.lua', 'BarAppearance.lua' },
	{ 'Core.lua', 'AddonEditMode.lua' }, { 'AddonEditMode.lua', 'EditModePilots.lua' },
	{ 'BossAbilities.lua', 'BossUpcoming.lua' }, { 'BossUpcoming.lua', 'EditModePilots.lua' },
	{ 'ConfigSharing.lua', 'EditModeProfiles.lua' }, { 'EditModeProfiles.lua', 'EditModePilots.lua' },
	{ 'Performance.lua', 'EditModePilots.lua' }, { 'SpellHistory.lua', 'EditModePilots.lua' }, { 'CooldownManager.lua', 'EditModePilots.lua' },
	{ 'TotemFrame.lua', 'EditModePilots.lua' }, { 'WhisperAlerts.lua', 'EditModePilots.lua' },
	{ 'AddonEditMode.lua', 'TrackedBuffs.lua' }, { 'SquareCooldownIcons.lua', 'TrackedBuffs.lua' }, { 'ReminderStyle.lua', 'TrackedBuffs.lua' },
	{ 'AddonEditMode.lua', 'EditModeReminders.lua' }, { 'ReminderStyle.lua', 'EditModeReminders.lua' },
	{ 'TalentReminders.lua', 'EditModeReminders.lua' }, { 'DungeonPreparation.lua', 'EditModeReminders.lua' }, { 'EncounterPoisonReminder.lua', 'EditModeReminders.lua' },
	{ 'PlatynatorColors.lua', 'UnitFrames.lua' },
	{ 'SquareAuraIcons.lua', 'TargetAuraStyle.lua' }, { 'ReminderStyle.lua', 'BarAppearanceSettings.lua' },
	{ 'MonkResourceCastBar.lua', 'PlayerCastBar.lua' }, { 'RollTheBonesSound.lua', 'CooldownManager.lua' },
}) do assert(seen[pair[1]] and seen[pair[2]] and seen[pair[1]] < seen[pair[2]], 'Incorrect constructor dependency order') end
assert(not seen['ManaTeaBar.lua'], 'Retired Mana Tea module remains in package')
assert(not seen['HealthBar.lua'], 'Retired HP overlay remains in package')
assert(not seen['BetterBlizzPlatesCompat.lua'], 'Retired BBP cast-color override remains in package')
for _, path in ipairs({ 'Smooth.tga', 'Soft.tga', 'Dim.tga' }) do
	local content = Read(path)
	assert(#content == 18 + 256 * 32 * 4 and content:byte(3) == 2 and content:byte(17) == 32,
		'Invalid generated TGA: ' .. path)
end
for volume = 10, 100, 10 do
	assert(Read('Sounds/rtb-cash-register-' .. volume .. '.ogg'):sub(1, 4) == 'OggS', 'Missing/invalid RTB volume asset')
end
assert(Read('Sounds/README.md'):find('CC0 1.0', 1, true) and #Read('ASSETS.md') > 0 and #Read('LICENSE') > 0)
print('PASS release manifest: ' .. count .. ' runtime modules, load order, three generated textures, ten RTB levels and license documentation')
