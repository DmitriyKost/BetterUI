local root = (arg[1] or '.') .. '/'
local secret, spec, combat = {}, 259, false
local name, map, challenge, nativeComplete = 'Second boss', 1762, true, false
local frames, pending, auras, changes = {}, {}, {}, 0
local function Frame()
	local object = { events = {} }; frames[#frames + 1] = object
	function object:RegisterEvent(event) self.events[event] = true end
	function object:RegisterUnitEvent(event) self.events[event] = true end
	function object:UnregisterAllEvents() self.events = {} end
	function object:SetScript(_, callback) self.event = callback end
	return object
end
local ns = { DB = {}, Features = {} }
local env = setmetatable({
	CreateFrame = Frame, InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return value == secret end,
	UnitClassBase = function() return 'ROGUE' end, GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end,
	UnitName = function() return name end,
	GetInstanceInfo = function() return "King's Rest", 'party', 8, nil, nil, nil, nil, map end,
	C_ChallengeMode = { IsChallengeModeActive = function() return challenge end },
	C_EncounterJournal = { IsEncounterComplete = function() return nativeComplete end },
	C_SpellBook = { IsSpellKnown = function() return true end },
	C_Secrets = { ShouldSpellAuraBeSecret = function() return false end },
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end },
	C_Timer = { After = function(_, fn) pending[#pending + 1] = fn end },
}, { __index = _G })
local loader = assert(loadfile(root .. 'Modules/Reminders/EncounterPoisonReminder.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature, driver = ns.Features.EncounterPoisonReminder, frames[1]
local nativeEnsure = feature.EnsureFrame
assert(#feature:GetRules() == 0 and next(ns.DB) == nil)
-- Keep lifecycle tests real; replace only visual creation/application.
feature.EnsureFrame = function() end
feature.frame = { Hide = function() changes = changes + 1 end, ClearAllPoints = function() end, SetPoint = function() end, SetWidth = function() end, SetSize = function() end, SetShown = function(_, shown) feature.visible = shown end }
feature.header = { EnableMouse = function() end, SetShown = function() end }; feature.buttons = {}
for _, poison in ipairs(feature.Poisons) do feature.buttons[poison.id] = { Hide = function() end, ClearAllPoints = function() end, SetPoint = function() end, SetSize = function() end, Show = function() end } end
local boss = { id = 1234, journalID = 2026, map = 1762, name = 'Second boss', instance = "King's Rest" }
assert(feature:Add(boss, 8679, 'before'))
assert(not feature:Add(boss, 8679, 'before'), 'Duplicate reminder accepted')
assert(feature:GetMissing()[1] == 8679)
auras[8679] = {}; assert(#feature:GetMissing() == 0, 'Present poison still warned')
auras[8679], name = nil, secret; assert(#feature:GetMissing() == 0, 'Secret boss name matched')
feature:Remove(1); assert(feature:Add(boss, 8679, 'after'))
feature:Enable()
local function Event(event, ...)
	driver.event(driver, event, ...); local work = pending; pending = {}; for _, callback in ipairs(work) do callback() end
end
Event('ENCOUNTER_END', 1234, 'boss', 8, 5, 0); assert(#feature:GetMissing() == 0, 'Wipe activated after-defeat reminder')
combat = true; Event('ENCOUNTER_END', 1234, 'boss', 8, 5, 1); assert(feature.pending)
combat = false; Event('PLAYER_REGEN_ENABLED'); assert(feature.visible and feature:GetMissing()[1] == 8679)
spec = 260; feature:Refresh(); assert(not feature.visible and #feature:GetRules() == 0, 'Rule leaked between specializations')
spec, map = 259, 33; feature:Refresh(); assert(not feature.visible, 'Rule leaked into another dungeon')
map = 1762; feature:Refresh(); assert(not feature.visible, 'Old session death survived instance exit')
challenge, nativeComplete = false, true; assert(feature:GetMissing()[1] == 8679)
challenge = true; assert(#feature:GetMissing() == 0, 'Native lockout marked a fresh key completed')
auras[8679] = secret; challenge = false; assert(#feature:GetMissing() == 0, 'Secret aura treated as missing')
combat = true; assert(not feature:Add(boss, 2823, 'before')); feature:Disable(); assert(driver.events.PLAYER_REGEN_ENABLED)
combat = false; Event('PLAYER_REGEN_ENABLED'); assert(next(driver.events) == nil and not feature._enabled)
-- Name-only reminders do not depend on populated journal numeric returns.
ns.Features.TalentReminders = { GetInstances = function() return { { id = 1, name = "King's Rest" } } end,
	GetBosses = function() return { { id = 2026, name = 'Mchimba the Embalmer' } } end }
env.EJ_GetEncounterInfo = function() return 'Mchimba the Embalmer' end
local catalog = feature:GetEncounters()
assert(#catalog == 1 and catalog[1].name == 'Mchimba the Embalmer' and not catalog[1].id and not catalog[1].map,
	'Encounter names were discarded just because optional journal IDs/maps were missing')
local named = feature:NamedEncounter('  Mchimba the Embalmer  ')
assert(named and named.name == 'Mchimba the Embalmer' and not named.id)
assert(not feature:NamedEncounter(secret) and not feature:NamedEncounter('   '))
auras[8679], challenge, nativeComplete = nil, true, false
assert(feature:Add(named, 2823, 'after'))
assert(not feature:Add(feature:NamedEncounter('mchimba the embalmer'), 2823, 'after'), 'Case-only duplicate accepted')
feature:Enable(); Event('CHALLENGE_MODE_RESET')
Event('ENCOUNTER_END', secret, 'Mchimba the Embalmer', 8, 5, 0)
assert(#feature:GetMissing() == 0, 'Name-only after-defeat reminder matched a wipe')
Event('ENCOUNTER_END', secret, 'Mchimba the Embalmer', 8, 5, 1)
assert(feature:GetMissing()[1] == 2823, 'Public exact encounter name failed when numeric identity was restricted')
Event('CHALLENGE_MODE_RESET')
assert(feature:Add(named, 8679, 'before'))
name = 'Mchimba'; assert(#feature:GetMissing() == 0, 'Partial name activated an exact-name reminder')
name = 'MCHIMBA THE EMBALMER'; assert(feature:GetMissing()[1] == 8679)
name = secret; assert(#feature:GetMissing() == 0)
Event('ENCOUNTER_START', secret, 'Mchimba the Embalmer'); assert(#feature:GetMissing() == 0, 'Previously offered reminder replayed after target context changed')
name = 'Mchimba the Embalmer'
Event('CHALLENGE_MODE_RESET'); assert(feature:GetMissing()[1] == 8679)
feature:Dismiss(); assert(#feature:GetMissing() == 0, 'Dismissed reminder returned on ordinary refresh')
Event('PLAYER_ENTERING_WORLD'); assert(#feature:GetMissing() == 0, 'Same-instance loading replayed a dismissed reminder')
Event('CHALLENGE_MODE_RESET'); assert(feature:GetMissing()[1] == 8679)
auras[8679] = {}; assert(#feature:GetMissing() == 0)
auras[8679] = nil; assert(#feature:GetMissing() == 0, 'Applied poison later disappearing replayed the reminder')
feature:Remove(1); feature:Remove(1); feature:Remove(1)
assert(feature:Add({ instanceName = "King's Rest" }, 381637, 'before'))
assert(feature:GetMissing()[1] == 381637, 'Instance-wide reminder requires an encounter')
feature:Dismiss(); assert(#feature:GetMissing() == 0)
map = 33; feature:Refresh(); map = 1762; feature:Refresh()
assert(feature:GetMissing()[1] == 381637, 'New instance visit did not rearm its once-only reminder')
feature:Remove(1)
name = 'Test regular add'
local npcGUID = 'Creature-0-1-2-3-777-ABC'
env.UnitGUID = function() return npcGUID end
assert(feature:Add({ name = 'Test regular add', instanceName = "King's Rest" }, 8679, 'after'))
Event('CHALLENGE_MODE_RESET'); Event('NAME_PLATE_UNIT_ADDED', 'nameplate1')
Event('NAME_PLATE_UNIT_REMOVED', 'nameplate1')
assert(#feature:GetMissing() == 0, 'A disappearing regular add was treated as defeated')
combat = true; Event('UNIT_DIED', secret)
assert(not feature.pending, 'Private death identity was matched to a named add')
Event('UNIT_DIED', npcGUID); assert(feature.pending, 'Named add death was not recorded during combat')
combat = false; Event('PLAYER_REGEN_ENABLED')
assert(feature:GetMissing()[1] == 8679, 'Confirmed regular-add death requires a boss ENCOUNTER_END')
feature:Dismiss(); Event('PLAYER_TARGET_CHANGED'); assert(#feature:GetMissing() == 0)
feature:Remove(1); assert(feature:Add({ instanceName = "King's Rest" }, 381637, 'before'))
feature:Disable()
-- Exercise the actual compact secure-button construction and dismiss control.
local visualObjects = {}
local function Visual(parent)
	local o = { parent = parent, protected = parent and parent.protected or false, scripts = {}, shown = true, attributes = {} }; visualObjects[#visualObjects + 1] = o
	function o:Hide() assert(not combat or not self.protected, 'Combat code hid a secure reminder'); self.shown = false end
	function o:Show() assert(not combat or not self.protected, 'Combat code showed a secure reminder'); self.shown = true end
	function o:SetShown(value) if value then self:Show() else self:Hide() end end
	function o:SetSize(width, height) assert(not combat or not self.protected); self.width, self.height = width, height end
	function o:SetPoint(...) assert(not combat or not self.protected); self.point = { ... } end
	function o:SetAttribute(key, value) assert(not combat); self.attributes[key] = value end
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:RegisterForClicks(...) self.clicks = { ... } end
	for _, method in ipairs({ 'SetFrameStrata', 'SetMovable', 'SetClampedToScreen', 'RegisterForDrag', 'EnableMouse',
		'ClearAllPoints', 'SetTexture', 'SetAllPoints', 'SetText', 'RegisterEvent', 'RegisterUnitEvent', 'UnregisterAllEvents' }) do o[method] = function() end end
	return o
end
env.CreateFrame = function(_, _, parent, template)
	local o = Visual(parent)
	if template == 'SecureHandlerStateTemplate' or template == 'SecureActionButtonTemplate' then o.protected = true end
	return o
end
env.RegisterStateDriver = function(gate, key, condition)
	assert(not combat and key == 'visibility' and condition == '[combat] hide; show'); gate.visibilityDriver = condition
end
env.UnregisterStateDriver = function(gate) assert(not combat); gate.visibilityDriver = nil end
env.UIParent = Visual()
env.C_Spell = { GetSpellTexture = function(id) return id end }
ns.ReminderStyle = { Header = function() end, Icon = Visual, Marker = Visual, Text = Visual }
feature.EnsureFrame, feature.frame = nativeEnsure, nil
feature:Enable()
assert(feature.frame.shown and feature.frame.width == 60 and feature.frame.height == 36 and not feature.header.shown,
	'Locked reminder is not a compact headerless poison icon')
local close
for _, object in ipairs(visualObjects) do if object.parent == feature.frame and object.scripts.OnClick then close = object end end
assert(close and close.width == 18)
close.scripts.OnClick()
assert(not feature.frame.shown, 'Actual dismiss control did not hide/consume the reminder')
assert(feature.buttons[381637].attributes.spell1 == 381637 and feature.buttons[381637].clicks[1] == 'AnyUp')
ns.DB.encounterPoisonLocked = false; feature:Refresh()
assert(feature.header.shown and feature.frame.shown and feature.frame.height == 62, 'Unlock did not expose the movement handle')
ns.DB.encounterPoisonLocked = true
feature:Remove(1)
assert(feature:Add({ name = 'Test regular add', instanceName = "King's Rest" }, 8679, 'after'))
Event('CHALLENGE_MODE_RESET')
assert(not feature.frame.shown and not feature.combatVisual.shown)
ns.DB.encounterPoisonIconSize, ns.DB.encounterPoisonSpacing = 48, 8
combat = true; feature.gate.shown = false -- native secure state-driver transition
Event('PLAYER_REGEN_DISABLED'); Event('UNIT_DIED', npcGUID)
assert(feature.combatVisual.shown and feature.visualIcons[8679].shown and not feature.gate.shown,
	'Chain-pull combat kill did not show a non-secure visual reminder')
assert(feature.combatVisual.height == 48 and feature.combatVisual.width == 74 and feature.visualIcons[8679].width == 48,
	'Encounter poison appearance controls did not reach the combat-safe mirror')
local combatClose
for _, object in ipairs(visualObjects) do if object.parent == feature.combatVisual and object.scripts.OnClick then combatClose = object end end
assert(combatClose); combatClose.scripts.OnClick()
assert(not feature.combatVisual.shown, 'Combat notice cannot be dismissed safely')
combat = false; feature.gate.shown = true; Event('PLAYER_REGEN_ENABLED')
assert(not feature.frame.shown and not feature.combatVisual.shown, 'Combat dismissal replayed after combat ended')
feature:Disable()
local rules = feature:GetRules(true); for index = #rules, 1, -1 do table.remove(rules, index) end
assert(feature:Add({ instanceName = "King's Rest" }, 381637, 'before'))
local editing, previews = true, 0
ns.AddonEditMode = { IsEditing = function(_, id) return editing and id == 'encounterPoisons' end,
	RefreshPreview = function() previews = previews + 1 end }
auras[381637] = {}; feature:Enable(); feature:RefreshForLayout()
assert(previews > 0 and not feature.frame.shown)
auras[381637], editing = nil, false
assert(feature:GetMissing()[1] == 381637, 'Preview consumed a once-per-visit poison reminder')
feature:Disable()
print('PASS encounter poison: independent per-spec exact poison, target/private identity, after-kill not wipe, native non-key completion, resets, secure deferral and disabled cleanup')
