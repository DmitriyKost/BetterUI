local root = (arg[1] or '.') .. '/'
local function Read(path)
	local file = assert(io.open(root .. path, 'rb'), 'Missing package dependency: ' .. path)
	local content = file:read('*a'); file:close(); return content
end
local toc = Read('BetterUI.toc')
assert(toc:match('## Version: %d+%.%d+%.%d+'), 'Missing semantic addon version')
assert(toc:match('## Interface: %d+'), 'Missing Retail interface marker')
local seen, basenames, loadOrder, count = {}, {}, {}, 0
for line in toc:gmatch('[^\r\n]+') do
	if line:match('%.lua$') then
		assert(not seen[line], 'Duplicate module: ' .. line)
		assert(line:match('^Core/[^/]+%.lua$') or line:match('^Modules/[^/]+/[^/]+%.lua$'), 'Runtime file outside shallow domains: ' .. line)
		local basename = assert(line:match('([^/]+)$'))
		assert(not basenames[basename], 'Duplicate implementation basename: ' .. basename)
		basenames[basename] = true; loadOrder[#loadOrder + 1] = basename
		assert(#Read(line) > 0, 'Empty runtime module: ' .. line)
		count = count + 1; seen[line] = count
	end
end
-- Frozen pre-reorganization sequence: directories must not determine load order.
local originalOrder = [[
Core.lua AddonEditMode.lua SharedMedia.lua BarAppearance.lua EditModeStyle.lua
SquareCooldownIcons.lua ChargeCountText.lua CooldownRowAlignment.lua ConfigSharing.lua
EditModeProfiles.lua ConfigSharingUI.lua Settings.lua TalkingHead.lua Cinematics.lua
PersonalResourceDisplay.lua SquareAuraIcons.lua TargetAuraStyle.lua PersonalResourceBars.lua
StaggerBar.lua MaelstromWeaponBar.lua ClassResourceBars.lua EnergyResourceLayout.lua
BladeFlurryBar.lua BlackOxStatueRemoval.lua ReminderStyle.lua BleedPrediction.lua
BleedCoverageIcons.lua AssassinationEnemyCounter.lua BarAppearanceSettings.lua
RoguePoisonReminder.lua EncounterPoisonReminder.lua EncounterPoisonSettings.lua
DungeonPreparation.lua TalentReminders.lua TalentRemindersUI.lua PlatynatorColors.lua
UnitFrames.lua PartyDefensives.lua PartyOffensives.lua PlayerAuraBlacklist.lua
PlayerAuraTooltip.lua SocialFriends.lua ChatCopy.lua ChatStyle.lua WhisperAlerts.lua
CenterCross.lua SkyridingHUD.lua MouseoverFrames.lua MouseoverFramesUI.lua Performance.lua
PullCountdown.lua SpellHistory.lua MonkResourceCastBar.lua PlayerCastBar.lua BossAbilities.lua
BossUpcoming.lua DamageMeter.lua TotemFrame.lua ActionBarBorderHider.lua
ActionBarMacroTextHider.lua CharSecondaryStatRatings.lua CharacterEquipmentAudit.lua
ActionBarClickThrough.lua StanceBarHider.lua MerchantAssistant.lua MythicPlusTweaks.lua
ObjectiveTracker.lua RollTheBonesSound.lua CooldownManager.lua CustomUtilityPotionAura.lua
TricksOfTheTrade.lua CustomUtility.lua TrackedBuffs.lua EditModePilots.lua EditModeReminders.lua
]]
local originalCount = 0
for basename in originalOrder:gmatch('[%w_]+%.lua') do
	originalCount = originalCount + 1
	assert(loadOrder[originalCount] == basename, 'Original runtime order changed at ' .. originalCount .. ': ' .. basename)
end
assert(count == originalCount, 'A runtime implementation was added or removed during the structural move')
for _, pair in ipairs({
	{ 'Core/Core.lua', 'Modules/Appearance/BarAppearance.lua' }, { 'Modules/Appearance/SquareCooldownIcons.lua', 'Modules/Cooldowns/CooldownManager.lua' },
	{ 'Core/Core.lua', 'Core/SharedMedia.lua' }, { 'Core/SharedMedia.lua', 'Modules/Appearance/BarAppearance.lua' },
	{ 'Core/Core.lua', 'Modules/EditMode/AddonEditMode.lua' }, { 'Modules/EditMode/AddonEditMode.lua', 'Modules/EditMode/EditModePilots.lua' },
	{ 'Modules/Combat/BossAbilities.lua', 'Modules/Combat/BossUpcoming.lua' }, { 'Modules/Combat/BossUpcoming.lua', 'Modules/EditMode/EditModePilots.lua' },
	{ 'Core/ConfigSharing.lua', 'Modules/EditMode/EditModeProfiles.lua' }, { 'Modules/EditMode/EditModeProfiles.lua', 'Modules/EditMode/EditModePilots.lua' },
	{ 'Core/Performance.lua', 'Modules/EditMode/EditModePilots.lua' }, { 'Modules/Combat/SpellHistory.lua', 'Modules/EditMode/EditModePilots.lua' }, { 'Modules/Cooldowns/CooldownManager.lua', 'Modules/EditMode/EditModePilots.lua' },
	{ 'Modules/Resources/TotemFrame.lua', 'Modules/EditMode/EditModePilots.lua' }, { 'Modules/Social/WhisperAlerts.lua', 'Modules/EditMode/EditModePilots.lua' },
	{ 'Modules/EditMode/AddonEditMode.lua', 'Modules/Cooldowns/TrackedBuffs.lua' }, { 'Modules/Appearance/SquareCooldownIcons.lua', 'Modules/Cooldowns/TrackedBuffs.lua' }, { 'Modules/Reminders/ReminderStyle.lua', 'Modules/Cooldowns/TrackedBuffs.lua' },
	{ 'Modules/EditMode/AddonEditMode.lua', 'Modules/EditMode/EditModeReminders.lua' }, { 'Modules/Reminders/ReminderStyle.lua', 'Modules/EditMode/EditModeReminders.lua' },
	{ 'Modules/Reminders/TalentReminders.lua', 'Modules/EditMode/EditModeReminders.lua' }, { 'Modules/Reminders/DungeonPreparation.lua', 'Modules/EditMode/EditModeReminders.lua' }, { 'Modules/Reminders/EncounterPoisonReminder.lua', 'Modules/EditMode/EditModeReminders.lua' },
	{ 'Modules/UnitFrames/PlatynatorColors.lua', 'Modules/UnitFrames/UnitFrames.lua' },
	{ 'Modules/Auras/SquareAuraIcons.lua', 'Modules/Auras/TargetAuraStyle.lua' }, { 'Modules/Reminders/ReminderStyle.lua', 'Modules/Appearance/BarAppearanceSettings.lua' },
	{ 'Modules/CastBars/MonkResourceCastBar.lua', 'Modules/CastBars/PlayerCastBar.lua' }, { 'Modules/ClassFeatures/RollTheBonesSound.lua', 'Modules/Cooldowns/CooldownManager.lua' },
}) do assert(seen[pair[1]] and seen[pair[2]] and seen[pair[1]] < seen[pair[2]], 'Incorrect constructor dependency order') end
assert(not basenames['ManaTeaBar.lua'], 'Retired Mana Tea module remains in package')
assert(not basenames['HealthBar.lua'], 'Retired HP overlay remains in package')
assert(not basenames['BetterBlizzPlatesCompat.lua'], 'Retired BBP cast-color override remains in package')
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
