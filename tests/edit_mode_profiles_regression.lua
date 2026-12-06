local root = (arg[1] or '.') .. '/'
local function Copy(v) if type(v) ~= 'table' then return v end; local r = {}; for k,x in pairs(v) do r[k] = Copy(x) end; return r end
local function Client(account, character, name, class, specID, layouts)
	local jobs, frames, events, hooks, combat, applies = {}, {}, {}, {}, false, 0
	local function Frame()
		local f = { events = {} }; frames[#frames + 1] = f
		function f:RegisterEvent(e) self.events[e] = true end
		function f:UnregisterEvent(e) self.events[e] = nil end
		function f:SetScript(_, fn) self.event = fn end
		return f
	end
	local env = setmetatable({ BetterUIDB = account, BetterUICharDB = character,
		CreateFrame = Frame, InCombatLockdown = function() return combat end,
		UnitClassBase = function() return class end, UnitFullName = function() return name, 'Realm' end,
		GetNormalizedRealmName = function() return 'Realm' end, GetServerTime = function() return 12345 end,
		GetSpecialization = function() return specID and 1 end, GetSpecializationInfo = function() return specID, 'Spec' end,
		C_AddOns = { GetAddOnMetadata = function() return '1' end },
		C_Timer = { After = function(_, fn) jobs[#jobs + 1] = fn end },
		C_EditMode = { GetLayouts = function() return layouts end },
		Enum = { EditModePresetLayoutsMeta = { NumValues = 2 }, EditModeLayoutType = { Account = 1, Character = 2 } },
		EventRegistry = {
			RegisterCallback = function(_, event, fn, owner) events[event] = events[event] or {}; events[event][#events[event] + 1] = { fn, owner } end,
			TriggerEvent = function(_, event) for _, c in ipairs(events[event] or {}) do c[1](c[2]) end end,
		},
		hooksecurefunc = function(o, method, fn) local old = o[method]; o[method] = function(...) old(...); fn(...) end end,
	}, { __index = _G }); env._G = env
	local ns = { Features = {} }
	local function Load(name) local f = assert(loadfile(root .. name)); setfenv(f, env); f('BetterUI', ns) end
	Load('Core/Core.lua'); local core = frames[1]; core.event(core, 'ADDON_LOADED', 'BetterUI')
	ns.ApplySettings = function() assert(not combat, 'Applied protected appearance during combat'); applies = applies + 1 end
	Load('Core/ConfigSharing.lua'); Load('Modules/EditMode/EditModeProfiles.lua'); local driver = frames[#frames]
	local c = { ns = ns, env = env, core = core, profile = ns.EditModeProfiles, db = ns.DB }
	function c:Drain() for _ = 1, 20 do if #jobs == 0 then return end; local work = jobs; jobs = {}; for _, fn in ipairs(work) do fn() end end; error('Unbounded layout callbacks') end
	function c:Combat(value) combat = value end
	function c:Event(event, ...) driver.event(driver, event, ...); self:Drain() end
	function c:Spec(value) specID = value; core.event(core, 'PLAYER_SPECIALIZATION_CHANGED', 'player'); self:Drain() end
	function c:Applies() return applies end
	return c
end
local native = { activeLayout = 3, layouts = { { layoutName = 'Shared', layoutType = 1 }, { layoutName = 'Other', layoutType = 1 } } }
local a = Client({}, nil, 'Source', 'ROGUE', 260, native)
a.db.generalUtilityIconSize = 48; a.db.generalUtilityPosition = { x = 100, y = -40 }
a.db.roguePoisonReminderPosition = { point = 'TOP', relativePoint = 'TOP', x = 5, y = -180 }
a.db.perfFontSizes = { fps = 20 }; a.db.perfSegmentOrder = { 'fps', 'world', 'home', 'time' }
a.db.enableCustomUtility = true
a.db.enableRoguePoisonReminder, a.db.enableDungeonPreparation, a.db.enableChiBar = true, true, true
a.db.customUtilityGroups.left = { size = 52, entries = { { kind = 'spell', id = 111 } } }
a.profile:Refresh()
local saved = a.env.BetterUIDB.editModeAppearanceProfiles.profiles['account:Shared'].profile
assert(saved.values.generalUtilityIconSize == 48 and saved.values.roguePoisonReminderPosition.point == 'TOP')
assert(not saved.values.enableCustomUtility and not saved.groups[1].entries and a:Applies() == 0, 'Seeding copied tracking or applied a replacement')
assert(a.env.BetterUIDB.editModeAppearanceProfiles.profiles['account:Shared'].features.classes.ROGUE.enableRoguePoisonReminder
	and not a.env.BetterUIDB.editModeAppearanceProfiles.profiles['account:Shared'].features.classes.ROGUE.enableChiBar)
local account = Copy(a.env.BetterUIDB)
local b = Client(account, nil, 'Destination', 'MONK', 268, native)
b.db.generalUtilityIconSize = 24; b.db.enableCustomUtility = false
b.db.enableSpellHistory = true -- Unselected local features are not disabled.
b.db.customUtilityGroups.left = { enabled = false, entries = { { kind = 'spell', id = 222, glow = 'off' } } }
b.db.dungeonPrepSlots = { food = { itemID = 333 } }; b.db.talentReminderRules = { { expectedName = 'Private' } }
b.profile:Refresh()
assert(b.db.generalUtilityIconSize == 48 and b.db.perfFontSizes.fps == 20 and b.db.customUtilityGroups.left.size == 52)
assert(b.db.enableCustomUtility and b.db.enableDungeonPreparation and b.db.enableSpellHistory and not b.db.enableRoguePoisonReminder
	and not b.db.customUtilityGroups.left.enabled and b.db.customUtilityGroups.left.entries[1].id == 222)
assert(b.db.dungeonPrepSlots.food.itemID == 333 and b.db.talentReminderRules[1].expectedName == 'Private')
assert(b.env.BetterUICharDB.editModeAppearanceBackup['268'].values.generalUtilityIconSize == 24 and b:Applies() == 1)
b.db.generalUtilityIconSize = 56; assert(b.profile:SaveCurrent())
b.ns.Features.CustomUtility = { RefreshSpecialization = function() b.db.customUtilityGroups.left.entries = { { kind = 'spell', id = 444 } } end }
b:Spec(269)
assert(b.db.generalUtilityIconSize == 56 and b.db.customUtilityGroups.left.size == 52 and b.db.customUtilityGroups.left.entries[1].id == 444)
assert(b.env.BetterUICharDB.utilitySpecializations.profiles[268].customUtilityGroups.left.entries[1].id == 222)
b.db.enableChiBar, b.db.enableRoguePoisonReminder = true, true
b.profile:SaveCurrent(true)
local selectedFeatures = account.editModeAppearanceProfiles.profiles['account:Shared'].features
assert(selectedFeatures.classes.MONK.enableChiBar and not selectedFeatures.classes.MONK.enableRoguePoisonReminder
	and selectedFeatures.classes.ROGUE.enableRoguePoisonReminder, 'Saving one class destroyed or contaminated another class enable list')
local c = Client(Copy(account), nil, 'Third', 'ROGUE', 259, native); c.profile:Refresh(); assert(c.db.generalUtilityIconSize == 56)
assert(c.db.enableRoguePoisonReminder and not c.db.enableChiBar, 'Class-compatible feature activation leaked to another class')
native.activeLayout = 4; c.profile:Refresh(); c.db.generalUtilityIconSize = 32; c.profile:SaveCurrent()
native.activeLayout = 3; c.profile:Refresh(); assert(c.db.generalUtilityIconSize == 56)
c:Combat(true); native.activeLayout = 4; local before = c:Applies(); c.profile:Refresh()
assert(c:Applies() == before and c.db.generalUtilityIconSize == 56)
c:Combat(false); c:Event('PLAYER_REGEN_ENABLED'); assert(c.db.generalUtilityIconSize == 32)
native.activeLayout = 3; c.profile:Refresh()
c.env.EditModeManagerFrame = { RenameLayout = function(_, index, name) native.layouts[index - 2].layoutName = name end,
	SelectLayout = function() end, UpdateLayoutInfo = function() end }
c.env.EventRegistry:TriggerEvent('EditMode.Enter'); c:Drain()
c.env.EditModeManagerFrame:SelectLayout(4); c:Drain()
assert(native.activeLayout == 3 and c.db.generalUtilityIconSize == 32, 'Dropdown selection waited for stale C_GetLayouts or re-entering Edit Mode')
c.profile:Refresh(); assert(c.db.generalUtilityIconSize == 32, 'Stale API snapshot reverted the requested native layout')
native.activeLayout = 4; c:Event('EDIT_MODE_LAYOUTS_UPDATED', { activeLayout = 4 })
c.env.EditModeManagerFrame:UpdateLayoutInfo({ activeLayout = 3 }); c:Drain()
assert(c.db.generalUtilityIconSize == 56, 'Native completed-layout callback failed to apply the selected profile')
native.activeLayout = 3; c:Event('EDIT_MODE_LAYOUTS_UPDATED', { activeLayout = 3 })
c.env.EditModeManagerFrame:RenameLayout(3, 'Renamed'); c:Drain()
local registry = c.env.BetterUIDB.editModeAppearanceProfiles.profiles
assert(not registry['account:Shared'] and registry['account:Renamed'].profile.values.generalUtilityIconSize == 56, 'Native rename lost the binding')
local mask = registry['account:Renamed'].features
c.profile:SaveCurrent(); assert(registry['account:Renamed'].features == mask, 'Automatic appearance saving rewrote feature selections')
-- A draft may never be published by logout/notification paths.
c.ns.AddonEditMode = { active = true, dirty = true, Leave = function(self) self.active = false; c.db.generalUtilityIconSize = 56 end,
	Enter = function(self) self.active, self.dirty = true, false end }
c.db.generalUtilityIconSize = 60; assert(not c.profile:SaveCurrent())
assert(registry['account:Renamed'].profile.values.generalUtilityIconSize == 56)
c.ns.AddonEditMode.active = false
-- Identical character-specific layout names remain private to their owner.
local localNative = { activeLayout = 3, layouts = { { layoutName = 'Solo', layoutType = 2 } } }
local d = Client(Copy(account), nil, 'One', 'ROGUE', 260, localNative); d.db.generalUtilityIconSize = 40; d.profile:Refresh()
local e = Client(Copy(d.env.BetterUIDB), nil, 'Two', 'ROGUE', 260, localNative); e.db.generalUtilityIconSize = 28; e.profile:Refresh()
assert(e.db.generalUtilityIconSize == 28 and e:Applies() == 0, 'Character-specific layouts collided')
-- Old copy/import strings remain usable and update the active shared layout.
local appearance = c.ns.ConfigSharing:CaptureLayout(); appearance.values.generalUtilityIconSize = 44
assert(c.ns.ConfigSharing:Apply(appearance) and registry['account:Renamed'].profile.values.generalUtilityIconSize == 44)
local target = { id = 'performance' }
local view = { active = true, advanced = true, advancedEntry = target }
function view:Leave() self.active, self.advanced = false, nil end
function view:Enter() self.active = true end
function view:PauseForAdvanced(entry) assert(entry == target); self.advanced, self.advancedEntry = true, entry end
c.ns.AddonEditMode = view
native.activeLayout = 4; c.profile:Refresh()
assert(view.active and view.advanced and c.db.generalUtilityIconSize == 32, 'Layout switch broke the advanced-settings handoff')
native.activeLayout = 3; c.profile:Refresh(); assert(view.advanced and c.db.generalUtilityIconSize == 44)
view.active = false
local old = c:Applies(); registry['account:Renamed'].profile.values.generalUtilityIconSize = -100
c.profile:Refresh(true); assert(c:Applies() == old and c.db.generalUtilityIconSize == 44, 'Invalid data partially applied')
registry['account:Renamed'].profile.values.generalUtilityIconSize = 44
local apply = c.ns.ApplySettings
c.ns.ApplySettings = function() error('expected renderer failure') end
assert(not pcall(function() c.profile:Refresh(true) end))
c.ns.ApplySettings = apply; c.profile:Refresh(true)
assert(c.db.generalUtilityIconSize == 44 and c.profile:SaveCurrent(), 'Failed apply left the layout bridge permanently locked')
local originalSize = c.env.BetterUICharDB.editModeAppearanceBackup['259'].values.generalUtilityIconSize
assert(c.profile:UseOriginalAppearance() and c.db.generalUtilityIconSize == originalSize
	and registry['account:Renamed'].profile.values.generalUtilityIconSize == originalSize, 'Recovery did not reuse the backed-up look for the current layout')
local preset = { activeLayout = 1, layouts = {} }
local p = Client({}, nil, 'PresetSource', 'ROGUE', 260, preset); p.db.generalUtilityIconSize = 36; p.profile:Refresh()
local q = Client(Copy(p.env.BetterUIDB), nil, 'PresetTarget', 'MONK', 268, preset); q.profile:Refresh()
assert(q.db.generalUtilityIconSize == 36, 'Preset identity incorrectly indexed a custom layout')
-- Appearance-only records cannot reveal prior source enables. Migration is
-- explicit: preserve the legacy record until the source updates its selection.
local oldRecord = q.env.BetterUIDB.editModeAppearanceProfiles.profiles['preset:1']; oldRecord.features = nil
q.profile:SaveCurrent(); assert(not q.env.BetterUIDB.editModeAppearanceProfiles.profiles['preset:1'].features)
q.db.enableCustomUtility = true; q.profile:SaveCurrent(true)
assert(q.env.BetterUIDB.editModeAppearanceProfiles.profiles['preset:1'].features.common.enableCustomUtility)
q.db.enableBossAbilities, q.db.bossAbilitiesSeparateUpcoming = true, true
q.db.bossUpcomingCount, q.db.bossUpcomingPosition = 6, { x = 120, y = -50 }
q.profile:SaveCurrent(true)
local r = Client(Copy(q.env.BetterUIDB), nil, 'UpcomingTarget', 'ROGUE', 260, preset); r.profile:Refresh()
assert(r.db.enableBossAbilities and r.db.bossAbilitiesSeparateUpcoming and r.db.bossUpcomingCount == 6
	and r.db.bossUpcomingPosition.x == 120, 'Upcoming view lost compatible activation or shared geometry')
print('PASS native layout appearance: automatic cross-character/spec reuse, private content isolation, one-time backups, presets offset, combat deferral, rename, draft guard and copy/import compatibility')
