-- Reuse the pilot frame/event harness; extend it with dynamic utility groups.
local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'tests/addon_edit_mode_regression.lua'))
local harness = file:read('*a'); file:close()
local first = assert(harness:find("Load('Modules/EditMode/EditModePilots.lua')", 1, true))
local setup = [[
ns.Features.SkyridingHUD = Feature('skyriding', 'enableSkyridingHUD')
ns.Features.PullCountdown = Feature('pullCountdown', 'enablePullCountdown')
local custom = { _enabled = true, order = { 'left', 'right' }, groups = {} }
ns.Features.CustomUtility = custom
ns.DB.enableCustomUtility = true
ns.DB.customUtilityGroups = { left = { entries = { { id = 11 } } }, right = { entries = {} } }
local function Copy(value)
 if type(value) ~= 'table' then return value end
 local result = {}; for k,v in pairs(value) do result[k] = Copy(v) end; return result
end
function custom:GetGroupKeys() return self.order end
function custom:HasGroup(key) for _, candidate in ipairs(self.order) do if candidate == key then return true end end; return false end
function custom:GetGroupName(key) for index, candidate in ipairs(self.order) do if candidate == key then return 'Group ' .. index end end end
function custom:GetGroupLayout(key)
 local g = ns.DB.customUtilityGroups[key] or {}
 return { enabled = g.enabled ~= false, size = g.size or 40, spacing = g.spacing or 4, columns = g.columns or 2 }
end
function custom:GetEditModeFrame(key) return self.groups[key] and self.groups[key].host end
function custom:Apply()
 for _, key in ipairs(self.order) do self.groups[key] = self.groups[key] or { host = Object(ui) } end
 if ns.SyncCustomUtilityEditMode then ns.SyncCustomUtilityEditMode() end
end
function custom:SetGroupLayout(key, values)
 local g = ns.DB.customUtilityGroups[key]; for k,v in pairs(values) do g[k] = v end
end
function custom:SetGroupPosition(key, x, y) ns.DB.customUtilityGroups[key].position = { x = x, y = y } end
function custom:SaveGroupPosition(key) self:SetGroupPosition(key, 20, 30) end
function custom:ResetPosition(key) ns.DB.customUtilityGroups[key].position = nil end
function custom:ClearEditModePreview() end
function custom:OpenEditor(key)
 self.openedGroup = key
 self.window = self.window or Object(ui)
 self.window:Show(); editor:AdvancedWindowShown(self.window)
end
-- Use actual appearance capture/restore methods, retaining tracking definitions.
local f = assert(io.open(root .. 'Modules/Cooldowns/CustomUtility.lua')); local source = f:read('*a'); f:close()
local a = assert(source:find('function Feature:CaptureGroupAppearance(key)', 1, true))
local b = assert(source:find('function Feature:ClearEditModePreview()', a, true))
local impl = assert(loadstring('local Feature, Copy, DB = ...\n' .. source:sub(a, b - 1)))
impl(custom, Copy, function() return ns.DB end)
]]
local scenarios = [[
ns.DB.enableSkyridingHUD, ns.DB.enablePullCountdown = true, true
editor:Enter()
assert(editor:IsEditing('skyriding') and editor:IsEditing('pullCountdown'))
local left, right = editor.entries['customUtility:left'], editor.entries['customUtility:right']
assert(left and right and left ~= right and left.frame ~= right.frame and editor:IsEditing(left.id))
editor:Select(right); editor:OpenAdvanced(right)
assert(custom.openedGroup == 'right' and editor.advanced and not editor.selectionRoot.shown and nativeGrid.alpha == 0,
 'Group Advanced did not open its manager under shared selection/grid suppression')
ns.DB.customUtilityGroups.right.size = 49
custom.window:Hide(); editor:AdvancedWindowHidden(custom.window)
assert(not editor.advanced and right.panel.shown and editor.selectionRoot.shown and nativeGrid.alpha == .6)
editor:Cancel(); assert(ns.DB.customUtilityGroups.right.size == 49, 'Manager appearance edits were treated as an unapplied draft')
editor:Change(left, left.controls[1], 60)
left.setPosition(100, -80); ns.DB.customUtilityGroups.left.entries[2] = { id = 99 }
editor:Cancel()
assert(ns.DB.customUtilityGroups.left.size == nil and ns.DB.customUtilityGroups.left.position == nil)
assert(ns.DB.customUtilityGroups.left.entries[2].id == 99 and ns.DB.customUtilityGroups.right.size == 49)
custom.order = { 'right', 'left' }; ns.SyncCustomUtilityEditMode()
assert(editor.entries['customUtility:left'] == left and left.label:find('Group 2', 1, true))
custom.order[3] = 'group3'; ns.DB.customUtilityGroups.group3 = { entries = {} }; custom:Apply()
local added = editor.entries['customUtility:group3']; assert(added and added.participating and added.selection)
custom.order[3] = nil; ns.DB.customUtilityGroups.group3 = nil; custom:Apply()
assert(not added.participating and not added.selection.shown and not ns.DB.customUtilityGroups.group3)
editor:Change(left, left.controls[1], 63)
for _, callback in ipairs(callbacks['BetterUI.BeforeSpecProfileChange']) do callback[1](callback[2]) end
assert(not editor.active and ns.DB.customUtilityGroups.left.size == nil, 'Old spec draft was not rolled back before profile activation')
ns.DB.customUtilityGroups = { left = { size = 45, entries = { { id = 222 } } }, right = { entries = {} } }
editor:Enter(); editor:Change(left, left.controls[1], 55); editor:Cancel()
assert(ns.DB.customUtilityGroups.left.size == 45 and ns.DB.customUtilityGroups.left.entries[1].id == 222, 'Profile switch leaked a prior spec snapshot')
editor:Leave()
print('PASS Edit Mode batch: six feature families, stable utility IDs, appearance-only undo, late groups/removal and profile boundaries')
]]
assert(loadstring(harness:sub(1, first - 1) .. setup .. harness:sub(first) .. scenarios))()
