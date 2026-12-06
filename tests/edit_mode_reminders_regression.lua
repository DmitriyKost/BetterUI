local root = (arg[1] or '.') .. '/'
local function Read(name) local f = assert(io.open(root .. name)); local s = f:read('*a'); f:close(); return s end
local scenarios = [[
-- Use real refresh/check guard bodies with gameplay dependencies deliberately
-- absent: a preview must return before aura queries, rule checks or callbacks.
local function Section(name, first, last)
 local text = Read(name); local a = assert(text:find(first, 1, true)); local b = assert(text:find(last, a + #first, true))
 return text:sub(a, b - 1)
end
env.UnitClass = function() return 'Rogue', 'ROGUE' end
env.C_Spell = { GetSpellTexture = function(id) return id end }
local create = env.CreateFrame
env.CreateFrame = function(kind, name, parent, template)
 assert(template ~= 'SecureActionButtonTemplate' and template ~= 'SecureHandlerStateTemplate', 'Preview created secure widgets')
 return create(kind, name, parent, template)
end
Load('Modules/Reminders/ReminderStyle.lua')
local function Reminder(id, name, source, first, last, method)
 local f = { _enabled = true, frame = Object(ui), untouched = { dismissed = true }, queries = 0 }
 ns.Features[name] = f
 local body = 'local Feature, NS, root, Editing = ...\n' .. Section(source, first, last)
  .. '\nreturn ' .. (method == 'LocalRefresh' and 'Refresh' or 'Feature.' .. method)
 local install = assert(loadstring(body)); setfenv(install, env)
 local actual = install(f, ns, f.frame, function() return editor:IsEditing(id) end)
 function f:RestorePosition() end
 function f:RefreshForLayout()
  if editor:IsEditing(id) then actual(self, true) else self.queries = self.queries + 1 end
 end
 return f
end
local rogue = Reminder('roguePoisons', 'RoguePoisonReminder', 'Modules/Reminders/RoguePoisonReminder.lua', 'function Feature:Refresh()', 'function Feature:Enable()', 'Refresh')
local prep = Reminder('dungeonPreparation', 'DungeonPreparation', 'Modules/Reminders/DungeonPreparation.lua', 'local function Refresh()', 'QueueRefresh = function()', 'LocalRefresh')
local talents = Reminder('talentReminders', 'TalentReminders', 'Modules/Reminders/TalentReminders.lua', 'function Feature:Check(force)', 'local function Queue()', 'Check')
local encounter = Reminder('encounterPoisons', 'EncounterPoisonReminder', 'Modules/Reminders/EncounterPoisonReminder.lua', 'function Feature:Refresh()', 'function Feature:Enable()', 'Refresh')
function prep:GetSlots() return { { icon = 1 }, { icon = 2 }, { icon = 3 }, { icon = 4, targetSlot = 16 }, { icon = 5, targetSlot = 17 } } end
ns.DB.enablePerformanceMonitor, ns.DB.enableGeneralUtility, ns.DB.enableSpellHistory = false, false, false
ns.DB.enableRoguePoisonReminder, ns.DB.enableDungeonPreparation, ns.DB.enableTalentReminders, ns.DB.enableEncounterPoisonReminder = true, true, true, true
Load('Modules/EditMode/EditModeReminders.lua')
editor:Enter()
for _, id in ipairs({ 'roguePoisons', 'dungeonPreparation', 'talentReminders', 'encounterPoisons' }) do
 local e = editor.entries[id]; assert(editor:IsEditing(id) and e.frame and e.frame.shown)
 editor:Select(e); assert(e.selection and e.panel.Advanced)
end
for _, f in ipairs({ rogue, prep, talents, encounter }) do
 assert(not f.frame.shown and f.queries == 0 and f.untouched.dismissed, 'Preview evaluated or consumed a gameplay reminder')
end
local e = editor.entries.dungeonPreparation
assert(e.selectionInsets.top == 24 and e.selectionInsets.bottom == 14 and e.frame.height == 36,
 'Preparation envelope must include its header/hand labels without changing the saved body anchor')
editor:Change(e, e.controls[1], 54); assert(e.frame.height == 54)
editor:Cancel(); assert(e.frame.height == 36 and ns.DB.dungeonPrepIconSize == nil)
local poisonEntry = editor.entries.roguePoisons
editor:Select(poisonEntry); poisonEntry.selection.scripts.OnDragStart()
poisonEntry.frame:SetPoint('CENTER', ui, 'CENTER', 20, 40); poisonEntry.selection.scripts.OnDragStop()
assert(ns.DB.roguePoisonReminderPosition.x == 20 and not rogue.frame.moving, 'Dragging a proxy moved/queried the secure live row')
editor:Cancel(); assert(ns.DB.roguePoisonReminderPosition == nil)
local width = editor.entries.talentReminders
editor:Change(width, width.controls[1], 480); assert(width.frame.width == 480)
for _, callback in ipairs(callbacks['BetterUI.BeforeSpecProfileChange']) do callback[1](callback[2]) end
assert(not editor.active and ns.DB.talentReminderWidth == nil, 'Reminder draft escaped its specialization boundary')
editor:Enter()
for _, id in ipairs({ 'roguePoisons', 'dungeonPreparation', 'talentReminders', 'encounterPoisons' }) do editor:Select(editor.entries[id]) end
editor:Leave(); local warmed = #objects
for _ = 1, 5 do editor:Enter(); for _, id in ipairs({ 'roguePoisons', 'dungeonPreparation', 'talentReminders', 'encounterPoisons' }) do editor:Select(editor.entries[id]) end; editor:Leave() end
assert(#objects == warmed, 'Reminder previews or windows grow on reopen')
print('PASS reminder Edit Mode: four non-secure proxy families, actual runtime query guards, appearance rollback, anchor envelopes, per-spec boundary and cached reopen')
]]
local helper = 'local function Read(name) local f=assert(io.open(root .. name)); local s=f:read("*a"); f:close(); return s end\n'
assert(loadstring(Read('tests/addon_edit_mode_regression.lua') .. helper .. scenarios))()
