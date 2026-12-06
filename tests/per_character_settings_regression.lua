-- lua tests/per_character_settings_regression.lua
local root = (arg[1] or '.') .. '/'
local manifest = assert(io.open(root .. 'BetterUI.toc'))
local toc = manifest:read('*a'); manifest:close()
assert(toc:find('## SavedVariablesPerCharacter: BetterUICharDB', 1, true), 'Character storage is not registered')
assert(toc:find('## X-BetterUI-Character-Settings: 1', 1, true), 'Manifest storage version and migration guard differ')
local function Copy(value)
	if type(value) ~= 'table' then return value end
	local result = {}
	for key, item in pairs(value) do result[key] = Copy(item) end
	return result
end
local function Login(account, character, registered, specialization, beforeProfile)
	local pending = {}
	local frame = {}
	function frame:RegisterEvent() end
	function frame:SetScript(_, callback) self.callback = callback end
	local env = setmetatable({
		BetterUIDB = account,
		BetterUICharDB = character,
		UnitClassBase = function() return 'SHAMAN' end,
		GetSpecialization = function() return specialization and specialization.id and 1 or nil end,
		GetSpecializationInfo = function() return specialization.id, specialization.name end,
		CreateFrame = function() return frame end,
		EventRegistry = { TriggerEvent = function(_, event) if beforeProfile then beforeProfile(event, account) end end },
		C_Timer = { After = function(_, callback) pending[#pending + 1] = callback end },
		C_AddOns = { GetAddOnMetadata = function(_, field)
			assert(field == 'X-BetterUI-Character-Settings')
			if registered == false then return nil end
			return '1'
		end },
	}, { __index = _G })
	env._G = env
	local ns = { Features = {} }
	local loader = assert(loadfile(root .. 'Core/Core.lua')); setfenv(loader, env)
	loader('BetterUI', ns)
	frame.callback(frame, 'ADDON_LOADED', 'BetterUI')
	assert(ns.DB == account and env.BetterUIDB == account, 'Runtime DB interface changed')
	local function Dispatch(event, unit, burst)
		for _ = 1, burst or 1 do frame.callback(frame, event, unit) end
		for _ = 1, 10 do
			if #pending == 0 then return end
			local callbacks = pending; pending = {}
			for _, callback in ipairs(callbacks) do callback() end
		end
		error('Unbounded profile refresh')
	end
	return env.BetterUIDB, env.BetterUICharDB, ns, Dispatch
end
local legacy = {
	enableUnitFrames = true, unitFramesHidePlayerName = true,
	enablePlayerCastBar = true, playerCastBarWidth = 260,
	playerCastBarFontSize = 18, monkResourceCastBarFontSize = 11,
	enableCooldownManager = true, enableChiBar = false, enableSpellHistory = true,
	enableRoguePoisonReminder = true, enableStatueKill = true,
	enableTotemFrame = true, totemFrameX = 123,
	personalResourceHealth = false, classResourceBarWidth = 240,
	cooldownManagerTrackedBarColorOverrides = { ['123'] = { mode = 'custom', r = 0.2, g = 0.3, b = 0.4 } },
	generalUtilityPosition = { x = 12, y = -34 },
	playerAuraBuffBlacklist = '456',
	enableDungeonPreparation = true,
	enableCustomUtility = true, customUtilityLeftColumns = 1,
	customUtilityGroups = { left = { entries = { { kind = 'item', id = 100, glow = 'ready' } }, position = { x = 10, y = 20 } } },
	dungeonPrepMinimumMinutes = 38,
	dungeonPrepSlots = { food = { itemID = 100, buffSpellID = 200 } },
}
local account, first = Login(legacy)
assert(account.playerCastBarFontSize == 18 and rawget(first, 'playerCastBarFontSize') == nil
	and first.monkResourceCastBarFontSize == 11 and rawget(account, 'monkResourceCastBarFontSize') == nil,
	'Normal/resource cast font sizes were routed to the wrong settings scopes')
local retiredAccount = { enableManaTeaBar = true, manaTeaBarWidth = 240,
	characterDefaults = { enableManaTeaBar = true, manaTeaBarFontSize = 18 } }
local retiredCharacter = { enableManaTeaBar = true, manaTeaBarHeight = 20, manaTeaBarOffsetY = 4 }
for _, settings in ipairs({ retiredAccount, retiredAccount.characterDefaults, retiredCharacter }) do
	settings.enableHealthBar = true
	settings.enableAssassinationWeaponReminder = true
	settings.assassinationWeaponReminderLocked = false
	settings.assassinationWeaponReminderPosition = { x = 20, y = 30 }
end
local cleanedAccount, cleanedCharacter = Login(retiredAccount, retiredCharacter)
for _, settings in ipairs({ cleanedAccount, cleanedAccount.characterDefaults, cleanedCharacter }) do
	assert(rawget(settings, 'enableHealthBar') == nil, 'Retired HP overlay setting survived cleanup')
	assert(rawget(settings, 'enableAssassinationWeaponReminder') == nil
		and rawget(settings, 'assassinationWeaponReminderLocked') == nil
		and rawget(settings, 'assassinationWeaponReminderPosition') == nil,
		'Removed seasonal weapon preferences survived in account/character/migration seed')
end
assert(rawget(cleanedAccount, 'enableManaTeaBar') == nil and rawget(cleanedAccount, 'manaTeaBarWidth') == nil
	and cleanedCharacter.enableManaTeaBar == nil and cleanedCharacter.manaTeaBarHeight == nil
	and cleanedAccount.characterDefaults.enableManaTeaBar == nil and cleanedAccount.characterDefaults.manaTeaBarFontSize == nil,
	'Removed Mana Tea settings survived in account, character or migration defaults')
assert(first.enableCustomUtility and first.customUtilityLeftColumns == 1 and rawget(account, 'customUtilityGroups') == nil)
account.customUtilityGroups.left.entries[1].id = 555
account.customUtilityGroups.left.position.x = 90
assert(account.characterDefaults.customUtilityGroups.left.entries[1].id == 100, 'Custom entries alias frozen character defaults')
assert(first.enableCooldownManager and first.enableChiBar == false and first.personalResourceHealth == false,
	'Existing class-dependent choices were not migrated')
assert(account.enableUnitFrames and account.unitFramesHidePlayerName and account.playerAuraBuffBlacklist == '456',
	'General settings were lost')
assert(first.enableTotemFrame and first.totemFrameX == 123 and rawget(account, 'totemFrameX') == nil)
assert(account.enablePlayerCastBar and rawget(account, 'playerCastBarWidth') == 260,
	'General cast-bar sizing was made character-specific')
assert(rawget(account, 'enableCooldownManager') == nil and rawget(account, 'personalResourceHealth') == nil,
	'Active class-dependent settings remain account-wide')
assert(first.classResourceBarWidth == 240 and first.segmentedResourceBarWidth == 240)
assert(account.characterDefaults.generalUtilityPosition ~= first.generalUtilityPosition,
	'Character positions alias the migration seed')
account.enableCooldownManager = false
account.personalResourceHealth = true
account.generalUtilityPosition.x = 88
account.cooldownManagerTrackedBarColorOverrides['123'].r = 0.9
account.unitFramesHidePlayerName = false
assert(first.enableCooldownManager == false and first.personalResourceHealth == true,
	'Runtime writes did not reach the character table')
assert(account.characterDefaults.enableCooldownManager == true
	and account.characterDefaults.generalUtilityPosition.x == 12
	and account.characterDefaults.cooldownManagerTrackedBarColorOverrides['123'].r == 0.2,
	'Runtime writes contaminated the frozen migration seed')
assert(rawget(account, 'unitFramesHidePlayerName') == false, 'General changes were redirected to character storage')
account.dungeonPrepSlots.food.itemID = 333
account.dungeonPrepMinimumMinutes = 0
assert(first.enableDungeonPreparation and first.dungeonPrepSlots.food.itemID == 333
	and account.characterDefaults.dungeonPrepSlots.food.itemID == 100, 'Preparation setup is not character-isolated')
assert(first.dungeonPrepMinimumMinutes == 0 and rawget(account, 'dungeonPrepMinimumMinutes') == nil
	and account.characterDefaults.dungeonPrepMinimumMinutes == 38, 'Duration edits escaped character scope or changed its migration seed')

account.enableTrackedBuffs = true
account.personalResourceEnergyGradient = true
account.trackedBuffsGroups = { { key = 'group1', alignment = 'right', fixed = false, opacity = 65,
	entries = { { spellID = 123, glow = 'stacks', stacks = 6 } } } }
assert(first.enableTrackedBuffs and first.trackedBuffsGroups[1].entries[1].stacks == 6
	and rawget(account, 'trackedBuffsGroups') == nil, 'Tracked buff rules escaped character storage')
local savedAccount, savedFirst = Copy(account), Copy(first)
local secondAccount, second = Login(Copy(savedAccount))
assert(second.enableTrackedBuffs == false and second.trackedBuffsGroups == nil, 'Tracked buff definitions leaked to another character')
assert(second.personalResourceEnergyGradient == false, 'Energy gradient opt-in leaked to a different character')
assert(second.customUtilityGroups.left.entries[1].id == 100 and second.customUtilityGroups.left.position.x == 10,
	'Custom utility entries or positions leaked across characters')
assert(second.enableCooldownManager and second.personalResourceHealth == false and second.generalUtilityPosition.x == 12,
	'Another character inherited the last character edits instead of the original account configuration')
secondAccount.generalUtilityPosition.y = -99
assert(savedFirst.generalUtilityPosition.y == -34, 'Character positions are shared')
assert(secondAccount.unitFramesHidePlayerName == false, 'General settings stopped being shared')
assert(second.enableDungeonPreparation and second.dungeonPrepSlots.food.itemID == 100,
	'Another character inherited mutable preparation items')
assert(second.dungeonPrepMinimumMinutes == 38, 'Duration target was inherited from another character instead of the legacy seed')
local reloadedAccount, reloadedFirst = Login(Copy(savedAccount), Copy(savedFirst))
assert(reloadedFirst.enableTrackedBuffs and reloadedFirst.trackedBuffsGroups[1].entries[1].stacks == 6,
	'Reload lost tracked buff rules')
assert(reloadedFirst.personalResourceEnergyGradient == true, 'Energy gradient opt-in did not survive character reload')
assert(reloadedFirst.trackedBuffsGroups[1].alignment == 'right' and reloadedFirst.trackedBuffsGroups[1].fixed == false
	and reloadedFirst.trackedBuffsGroups[1].opacity == 65, 'Reload lost tracked-buff alignment, explicit compact mode or opacity')
assert(reloadedFirst.customUtilityGroups.left.entries[1].id == 555 and reloadedFirst.customUtilityGroups.left.position.x == 90)
assert(not reloadedFirst.enableCooldownManager and reloadedFirst.generalUtilityPosition.x == 88,
	'Existing character values were overwritten on reload')
assert(reloadedAccount.personalResourceHealth == true)
assert(reloadedFirst.dungeonPrepMinimumMinutes == 0, 'Reload replaced explicit presence-only mode with the default duration')
local partial = { enableCooldownManager = false }
local _, existing = Login(Copy(savedAccount), partial)
assert(existing == partial and existing.enableCooldownManager == false, 'Explicit per-character false was overwritten')

local freshAccount, fresh = Login({})
assert(fresh.enableCustomUtility == false and #fresh.customUtilityGroups.left.entries == 0,
	'Custom utility is not opt-in with empty independent groups')
assert(fresh.enableCooldownManager == false and fresh.enableChiBar == false
	and fresh.enablePersonalResourceBars == false, 'Fresh installs are no longer opt-in')
assert(freshAccount.enableUnitFrames == false)
assert(fresh.dungeonPrepMinimumMinutes == 34, 'Fresh character did not receive the 34-minute preparation target')
assert(rawget(freshAccount, 'cooldownManagerTrackedBarColorOverrides') == nil)
local cachedAccount, unsaved = Login({ enableCooldownManager = true }, nil, false)
assert(unsaved == nil and rawget(cachedAccount, 'enableCooldownManager') == true,
	'Cached TOC moved character settings before the client could persist them')
assert(rawget(cachedAccount, 'characterDefaults') == nil)

local spec = { id = 268, name = 'Brewmaster' }
local scoped, saved, ns, dispatch = Login({ enableUnitFrames = true, enableCooldownManager = true,
	enableDungeonPreparation = true, dungeonPrepMinimumMinutes = 34, dungeonPrepLocked = false,
	dungeonPrepPosition = { x = 10, y = -200 }, dungeonPrepSlots = { food = { itemID = 100, buffSpellID = 200,
		acceptedBuffSpellIDs = { 200, 201 } } } }, nil, true, spec)
local runtimeRefreshes, editorRefreshes = 0, 0
ns.Features.DungeonPreparation = { Enable = function() end, Disable = function() end,
	RefreshSpecialization = function() runtimeRefreshes = runtimeRefreshes + 1 end }
ns.RefreshDungeonPreparationSettings = function(changed) assert(changed); editorRefreshes = editorRefreshes + 1 end
dispatch('PLAYER_LOGIN')
assert(scoped.enableDungeonPreparation and scoped.dungeonPrepSlots.food.itemID == 100)
assert(saved.dungeonPrepSlots == nil and saved.enableDungeonPreparation == nil,
	'Legacy character preparation keys shadow specialization profiles')
scoped.dungeonPrepSlots.food.itemID = 333
scoped.dungeonPrepMinimumMinutes, scoped.dungeonPrepLocked = 0, true
scoped.dungeonPrepPosition.x = 55
scoped.enableCooldownManager = false
local brew = scoped.dungeonPrepSlots
spec.id, spec.name = 269, 'Windwalker'
dispatch('PLAYER_SPECIALIZATION_CHANGED', 'player', 3)
assert(runtimeRefreshes == 1 and editorRefreshes == 1, 'Specialization refresh did not coalesce or dispatch only preparation')
assert(scoped.dungeonPrepSlots.food.itemID == 100 and scoped.dungeonPrepMinimumMinutes == 34
	and scoped.dungeonPrepLocked == false and scoped.dungeonPrepPosition.x == 10,
	'Unvisited specialization inherited the latest edits instead of the frozen legacy setup')
assert(scoped.enableCooldownManager == false and scoped.enableUnitFrames,
	'Preparation specialization switching affected unrelated features')
scoped.dungeonPrepSlots.food.acceptedBuffSpellIDs[1] = 202
assert(brew.food.acceptedBuffSpellIDs[1] == 200 and saved.preparationSpecializations.defaults.dungeonPrepSlots.food.acceptedBuffSpellIDs[1] == 200,
	'Nested acceptable lists are shared across specializations or the seed')
scoped.enableDungeonPreparation = false
dispatch('PLAYER_SPECIALIZATION_CHANGED', 'party1')
assert(runtimeRefreshes == 1, 'Other units trigger preparation profile updates')
spec.id, spec.name = 268, 'Brewmaster'
dispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(scoped.enableDungeonPreparation and scoped.dungeonPrepMinimumMinutes == 0 and scoped.dungeonPrepLocked
	and scoped.dungeonPrepSlots.food.itemID == 333 and scoped.dungeonPrepPosition.x == 55, 'Returning to a spec lost its saved configuration')
dispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(runtimeRefreshes == 2 and editorRefreshes == 2, 'Unchanged specialization triggered an unnecessary refresh')
local reload = Login(Copy(scoped), Copy(saved), true, spec)
assert(reload.dungeonPrepMinimumMinutes == 0 and reload.dungeonPrepSlots.food.itemID == 333,
	'Reload replaced the selected specialization profile')
spec.id, spec.name = 270, 'Mistweaver'
dispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(scoped.enableDungeonPreparation and scoped.dungeonPrepSlots.food.itemID == 100 and scoped.dungeonPrepMinimumMinutes == 34,
	'Third specialization did not inherit the original preserved setup')
spec.id = nil
dispatch('PLAYER_ENTERING_WORLD')
assert(scoped.dungeonPrepSlots.food.itemID == 100 and runtimeRefreshes == 3, 'Transient spec API loss reset the active profile')
local restored = Login(Copy(scoped), Copy(saved), true, spec)
assert(restored.dungeonPrepSlots.food.itemID == 100, 'Login before spec data discarded the last valid profile')
local starterSpec = {}
local starter, _, _, starterDispatch = Login({ dungeonPrepSlots = { flask = { itemID = 999 } } }, nil, true, starterSpec)
starter.dungeonPrepMinimumMinutes = 39
starterSpec.id, starterSpec.name = 264, 'Restoration'
starterDispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(starter.dungeonPrepMinimumMinutes == 39 and starter.dungeonPrepSlots.flask.itemID == 999,
	'Choosing the first spec lost the pre-specialization setup')
local utilitySpec = { id = 268, name = 'Brewmaster' }
local utility, utilitySaved, utilityNS, utilityDispatch = Login({
	enableCustomUtility = true, enableCooldownManager = true, enableUnitFrames = true,
	customUtilityShowTooltips = false, customUtilityReadyGlowSeconds = 3,
	customUtilityGroupOrder = { 'left', 'right', 'group3' },
	customUtilityGroups = { left = { position = { x = 50, y = -90 }, entries = { { kind = 'slot', id = 13, glow = 'brief', pulse = true } } },
		right = { entries = {} }, group3 = { size = 47, spacing = 0, entries = {} } },
}, nil, true, utilitySpec)
local utilityRefreshes = 0
utilityNS.Features.CustomUtility = { Enable = function() end, Disable = function() end,
	RefreshSpecialization = function()
		utilityRefreshes = utilityRefreshes + 1
		assert(utilityNS.GetCustomUtilitySpecialization() == utilitySpec.id, 'Runtime refreshed before profile activation')
	end }
utilityDispatch('PLAYER_LOGIN')
assert(utility.enableCustomUtility and utility.customUtilityGroups.left.entries[1].id == 13)
assert(utilitySaved.customUtilityGroups == nil and utilitySaved.enableCustomUtility == nil
	and utilitySaved.customUtilityReadyGlowSeconds == nil, 'Flat character keys shadow utility spec profiles')
local utilityBrew = utility.customUtilityGroups
utility.customUtilityGroups.left.entries[1].id = 14
utility.customUtilityGroups.left.position.x = 99
utility.customUtilityReadyGlowSeconds = 5
utility.enableCooldownManager = false
utilitySpec.id, utilitySpec.name = 269, 'Windwalker'
utilityDispatch('PLAYER_SPECIALIZATION_CHANGED', 'player', 3)
assert(utilityRefreshes == 1 and utility.customUtilityGroups.left.entries[1].id == 13
	and utility.customUtilityGroups.left.position.x == 50 and utility.customUtilityReadyGlowSeconds == 3,
	'New utility spec inherited edits instead of the frozen original setup')
assert(utility.customUtilityGroups.group3.size == 47 and utility.customUtilityGroups.group3.spacing == 0
	and not utility.customUtilityShowTooltips and #utility.customUtilityGroupOrder == 3)
utility.customUtilityGroups.left.entries[1].glow = 'off'
utility.customUtilityGroupOrder[3] = nil
utility.enableCustomUtility = false
assert(utilityBrew.left.entries[1].glow == 'brief'
	and utilitySaved.utilitySpecializations.defaults.customUtilityGroups.left.entries[1].id == 13,
	'Utility nested data or seed aliases across specs')
utilityDispatch('PLAYER_SPECIALIZATION_CHANGED', 'party1'); assert(utilityRefreshes == 1)
utilitySpec.id, utilitySpec.name = 268, 'Brewmaster'
utilityDispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(utility.enableCustomUtility and utility.customUtilityGroups.left.entries[1].id == 14
	and utility.customUtilityGroups.left.position.x == 99 and utility.customUtilityReadyGlowSeconds == 5
	and #utility.customUtilityGroupOrder == 3 and not utility.enableCooldownManager and utility.enableUnitFrames,
	'Returning to utility spec lost choices or changed unrelated module scopes')
utilityDispatch('PLAYER_SPECIALIZATION_CHANGED', 'player'); assert(utilityRefreshes == 2)
local utilityReload = Login(Copy(utility), Copy(utilitySaved), true, utilitySpec)
assert(utilityReload.customUtilityGroups.left.entries[1].id == 14 and utilityReload.customUtilityReadyGlowSeconds == 5)
utilitySpec.id = nil; utilityDispatch('PLAYER_ENTERING_WORLD')
assert(utilityRefreshes == 2 and utility.customUtilityGroups.left.entries[1].id == 14)
local utilityGap = Login(Copy(utility), Copy(utilitySaved), true, utilitySpec)
assert(utilityGap.customUtilityGroups.left.entries[1].id == 14, 'Spec API gap discarded last utility profile')
print('PASS per-character settings: frozen legacy migration, isolated nested tables, routed runtime reads/writes, shared general settings, reload persistence, explicit false, and fresh opt-in defaults')
print('PASS preparation specializations: frozen character seed, independent items/buffs/enable/appearance/position/threshold, coalesced targeted switch, reload, API gaps and first spec')
print('PASS custom utility specializations: independent groups/slots/glows/position/appearance/options, frozen seed, targeted coalescing, unchanged other scopes, reload and API gaps')
local nextSpec, notified = { id = 260, name = 'Outlaw' }, false
local active, owner, context, dispatch = Login({ enableCustomUtility = true,
	customUtilityGroups = { left = { size = 40, entries = { { id = 123 } } } } }, nil, true, nextSpec,
	function(event, db)
		if event == 'BetterUI.SpecProfilesChanged' then assert(notified and db.customUtilityGroups.left.size == 40); return end
		assert(event == 'BetterUI.BeforeSpecProfileChange' and db.customUtilityGroups.left.size == 60,
			'Editor notification did not run against the old active profile')
		db.customUtilityGroups.left.size = 40; notified = true
	end)
active.customUtilityGroups.left.size = 60 -- unapplied old-spec draft
context.SaveConfigSnapshot = function() assert(notified and active.customUtilityGroups.left.size == 40) end
nextSpec.id, nextSpec.name = 259, 'Assassination'; dispatch('PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(notified and owner.utilitySpecializations.profiles[260].customUtilityGroups.left.size == 40
	and active.customUtilityGroups.left.size == 40, 'Draft rollback happened after copying/switching specialization data')
