local root = (arg[1] or '.') .. '/'
local objects, combat, reloads = {}, false, 0
local spellScans, bagScans, spellQueries, itemRequests = 0, 0, 0, 0
local cachedItem, cursor, cleared = false, nil, 0
local function Object(parent, text)
	local object = { parent = parent, text = text, shown = true, scripts = {} }; objects[#objects + 1] = object
	function object:SetPoint(...) self.point = { ... } end
	function object:SetWidth() end
	function object:SetHeight() end
	function object:SetSize(width, height) self.width, self.height = width, height end
	function object:SetFrameStrata() end
	function object:SetClampedToScreen() end
	function object:EnableMouse() end
	function object:EnableKeyboard(value) self.keyboard = value end
	function object:SetPropagateKeyboardInput(value) self.propagate = value end
	function object:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
	function object:UnregisterAllEvents() self.events = {} end
	function object:GetEffectiveScale() return 1 end
	function object:SetScale() end
	function object:ClearAllPoints() end
	function object:IsShown() return self.shown end
	function object:IsMouseOver() return self.mouseOver == true end
	function object:Show() local old = self.shown; self.shown = true; if not old and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function object:Hide() local old = self.shown; self.shown = false; if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function object:SetJustifyH() end
	function object:SetAllPoints(target) self.allPoints = target end
	function object:SetMinMaxValues() end
	function object:SetValueStep(value) self.step = value end
	function object:SetObeyStepOnDrag(value) self.obeyStep = value end
	function object:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function object:SetTexture(value) self.texture = value end
	function object:SetTexCoord(...) self.coords = { ... } end
	function object:CreateMaskTexture() return Object(self) end
	function object:SetAtlas(value) self.atlas = value end
	function object:AddMaskTexture(value) self.mask = value end
	function object:SetAutoFocus(value) self.autoFocus = value end
	function object:SetMaxLetters() end
	function object:ClearFocus() self.focused = false end
	function object:GetText() return self.text or '' end
	function object:SetText(value) self.text = value end
	function object:SetColorTexture(...) self.color = { ... } end
	function object:SetStatusBarColor(...) self.color = { ... } end
	function object:SetStatusBarTexture(value) self.asset = value end
	function object:CreateTexture() return Object(self) end
	function object:CreateFontString() return Object(self) end
	function object:SetScript(event, fn) self.scripts[event] = fn end
	function object:HookScript(event, fn) self.scripts[event] = fn end
	function object:IsVisible() return self.shown end
	return object
end
local ns = { DB = {}, Features = { CustomUtility = {
	GetSpells = function() spellScans = spellScans + 1; return { { id = 703, name = 'Garrote', icon = 7003 }, { id = 1943, name = 'Rupture', icon = 19430 } } end,
	GetBagItems = function() bagScans = bagScans + 1; return { { id = 123, name = 'Health Potion', icon = 1230 } } end,
} }, ReminderStyle = { Button = function(parent, text) return Object(parent, text) end } }
local content = Object()
local uiParent, popup = Object(), nil
local picker = { rgb = { .2, .3, .4 } }
function picker:Hide() self.shown = false end
function picker:GetColorRGB() return unpack(self.rgb) end
function picker:GetExtraInfo() return self.options and self.options.extraInfo end
function picker:SetupColorPickerAndShow(options) self.options = options; self.shown = true end
local env = setmetatable({
	CreateFrame = function(_, _, parent)
		local frame = Object(parent); if parent == uiParent then popup = frame end; return frame
	end,
	UIParent = uiParent,
	ColorPickerFrame = picker, InCombatLockdown = function() return combat end,
	UnitClassBase = function() return 'ROGUE' end, ReloadUI = function() reloads = reloads + 1 end,
	MenuUtil = { CreateContextMenu = function() error('Appearance selector reentered the native menu ScrollBox lifecycle') end },
	C_Spell = { GetSpellInfo = function(value)
		spellQueries = spellQueries + 1
		if value == 703 or value == 'Garrote' then return { name = 'Garrote', spellID = 703, iconID = 7003 } end
	end },
	C_Item = { GetItemIconByID = function(id) assert(id == 123); if cachedItem then return 1230 end end,
		GetItemNameByID = function() return 'Health Potion' end,
		RequestLoadItemDataByID = function() itemRequests = itemRequests + 1 end },
	GetCursorInfo = function() if cursor then return unpack(cursor) end end,
	ClearCursor = function() cleared = cleared + 1 end,
}, { __index = _G })
for _, path in ipairs({ 'Modules/Appearance/BarAppearance.lua', 'Modules/Appearance/BarAppearanceSettings.lua' }) do
	local loader = assert(loadfile(root .. path)); setfenv(loader, env); loader('BetterUI', ns)
end
assert(ns.BarAppearance:BuildSettings(content) == 778 and next(ns.DB) == nil and reloads == 0,
	'Constructing settings changed saved defaults or reloaded')
local function Find(text)
	for _, object in ipairs(objects) do if object.text and object.text:find(text, 1, true) == 1 then return object end end
	error('Missing control: ' .. text)
end
local texture, resource = Find('Texture:'), Find('Rogue:')
assert(spellScans == 0 and bagScans == 0, 'Opening appearance settings eagerly scans spellbook/bags')
local searchEdit
for _, object in ipairs(objects) do if object.scripts.OnTextChanged then searchEdit = object end end
local function Search(query) searchEdit:SetText(query); searchEdit.scripts.OnTextChanged() end
Search('garr'); assert(spellScans == 1 and bagScans == 1 and Find('Garrote [spell:703]'))
Search('gar'); assert(spellScans == 1 and bagScans == 1, 'Typing rescanned bags and spellbook')
Find('Garrote [spell:703]').scripts.OnClick()
local previewCount, background = 0, false
for _, object in ipairs(objects) do
	if object.texture == 7003 then previewCount = previewCount + 1 end
	if object.color and object.color[1] == .28 and object.color[2] == .28 then background = true end
end
assert(previewCount >= 4 and background and next(ns.DB) == nil, 'Preview selection failed to update all styles or still has a black background')
local actionMask, actionTrim
for _, object in ipairs(objects) do
	if object.atlas == 'UI-HUD-ActionBar-IconFrame-Mask' then actionMask = object end
	if object.atlas == 'UI-HUD-ActionBar-IconFrame' then actionTrim = object end
end
assert(actionMask and actionMask.point and actionMask.point[1] == 'CENTER'
	and not actionMask.allPoints and math.abs(actionMask.width - 64 * 40 / 45) < .001,
	'Padded action mask is squeezed to the icon, creating a wide art-to-border gap')
assert(actionTrim.point[1] == 'TOPLEFT' and math.abs(actionTrim.width - 46 * 40 / 45) < .001
	and actionTrim.height == 40, 'Native action trim proportions were not preserved')
Search('item:123'); assert(searchEdit.events.ITEM_DATA_LOAD_RESULT and itemRequests == 1)
searchEdit.scripts.OnEvent(searchEdit, 'ITEM_DATA_LOAD_RESULT', 123, false)
assert(itemRequests == 1 and next(searchEdit.events) == nil, 'Failed item load caused retry recursion')
Search('item:123'); cachedItem = true
searchEdit.scripts.OnEvent(searchEdit, 'ITEM_DATA_LOAD_RESULT', 123, true)
assert(Find('Health Potion [item:123]'))
cursor = { 'spell', 1, 0, 703 }; searchEdit.scripts.OnReceiveDrag(); assert(cleared == 1)
local previousQueries = spellQueries
Search('999999999999999999999'); assert(spellQueries == previousQueries, 'Invalid ID reached spell API')
combat = true; Search('Rupture'); assert(spellQueries == previousQueries, 'Combat search accessed game APIs'); combat = false
Search('Garrote')
local cropSlider, cropPreview
for _, object in ipairs(objects) do
	if object.scripts.OnValueChanged then cropSlider = object end
	if object.texture == 7003 and object.coords then cropPreview = object end
end
assert(cropSlider.value == 8 and cropSlider.step == 1 and cropSlider.obeyStep and cropPreview.coords[1] == 0)
cropSlider:SetValue(0)
assert(next(ns.DB) == nil and cropPreview.coords[1] == 0 and cropPreview.coords[2] == 1,
	'Crop preview writes settings early or refuses zero zoom')
local function Rows()
	local rows = {}
	for _, object in ipairs(objects) do
		if object.parent == popup and object.scripts.OnClick and object.shown then rows[#rows + 1] = object end
	end
	return rows
end
local function Pick(button, index)
	button.scripts.OnClick(); local rows = Rows(); assert(rows[index]); rows[index].scripts.OnClick()
	assert(not popup.shown and next(popup.events) == nil and not popup.keyboard, 'Selection did not close/clean up its own list')
end
texture.scripts.OnClick(); assert(#Rows() == 5 and Rows()[1].text:find('|cffffd100', 1, true))
assert(popup.events.GLOBAL_MOUSE_DOWN and popup.events.PLAYER_REGEN_DISABLED, 'First open missed outside-click/combat registration')
Rows()[5].scripts.OnClick(); assert(texture.text:find('Dim', 1, true) and next(ns.DB) == nil)
local function PickChi()
	resource.scripts.OnClick(); assert(#Rows() == 16)
	for _, row in ipairs(Rows()) do if row.text:find('Monk: Chi', 1, true) then row.scripts.OnClick(); return end end
	error('Chi color choice is missing')
end
PickChi()
local choose, apply = Find('Color...'), Find('Apply & reload')
choose.scripts.OnClick(); picker.options.swatchFunc()
assert(Find('Custom #') and next(ns.DB) == nil, 'Preview saved or changed live resource colors')
picker.options.cancelFunc(); assert(Find('Default #'))
choose.scripts.OnClick(); picker.options.swatchFunc()
local stale = picker.options.swatchFunc
content.shown = false; content.scripts.OnHide(); picker.rgb = { .9, .9, .9 }; stale()
assert(not picker.shown and next(ns.DB) == nil, 'Hidden settings retained picker or accepted late writes')
content.shown = true; content.scripts.OnShow()
assert(texture.text:find('Default', 1, true), 'Reopening retained unapplied draft changes')
assert(cropSlider.value == 8, 'Reopening kept an unapplied crop draft')
cropSlider:SetValue(2)
Pick(texture, 4); PickChi()
choose.scripts.OnClick(); picker.rgb = { .2, .3, .4 }; picker.options.swatchFunc()
combat = true; apply.scripts.OnClick(); assert(reloads == 0 and next(ns.DB) == nil, 'Combat applied settings')
combat = false; apply.scripts.OnClick()
assert(reloads == 1 and ns.DB.barTextureStyle == 'soft' and ns.DB.barResourceColors.MONK_CHI[1] == .2)
assert(ns.DB.iconArtworkCrop == 2, 'Apply omitted staged icon crop')
content.scripts.OnShow(); Find('Restore defaults').scripts.OnClick()
assert(ns.DB.barTextureStyle == 'soft', 'Restore defaults bypassed staging')
apply.scripts.OnClick()
assert(reloads == 2 and ns.DB.barTextureStyle == 'default' and next(ns.DB.barResourceColors) == nil)
assert(ns.DB.iconArtworkCrop == 8, 'Restore defaults did not restore the original crop')
combat = true; cropSlider:SetValue(0); assert(cropPreview.coords[1] == 0 and ns.DB.iconArtworkCrop == 8)
combat = false
choose.scripts.OnClick()
picker:SetupColorPickerAndShow({ extraInfo = {} }) -- Another settings section takes ownership.
content.scripts.OnHide()
assert(picker.shown, 'Closing appearance settings hid an unrelated color picker')
texture.scripts.OnClick(); assert(popup.shown and #Rows() == 5)
popup.scripts.OnEvent(popup, 'GLOBAL_MOUSE_DOWN'); assert(not popup.shown, 'Outside click retained the list')
resource.scripts.OnClick(); popup.scripts.OnKeyDown(popup, 'ESCAPE')
assert(not popup.shown and not popup.keyboard, 'Escape did not close the list')
resource.scripts.OnClick(); popup.scripts.OnEvent(popup, 'PLAYER_REGEN_DISABLED')
assert(not popup.shown and next(popup.events) == nil)
resource.scripts.OnClick(); content.scripts.OnHide(); assert(not popup.shown)
combat = true; local count = #objects; resource.scripts.OnClick()
assert(not popup.shown and #objects == count, 'Combat created or opened a selector')
combat = false; content.shown = false; content.scripts.OnHide()
local queriesBeforeHide = spellQueries
Search('Rupture'); searchEdit.scripts.OnEvent(searchEdit, 'ITEM_DATA_LOAD_RESULT', 123, true)
assert(spellQueries == queriesBeforeHide and not searchEdit.focused and next(searchEdit.events) == nil,
	'Hidden preview retained item events/focus or queried APIs from late callbacks')
-- New construction with square options uses the actual shared styling entry
-- points, while the action-bar comparison stays native/uncropped.
ns.DB.squareCooldownIcons, ns.DB.squareAuraIcons, ns.DB.iconArtworkCrop = true, true, 2
local ownedCalls, auraCalls = 0, 0
ns.CooldownIconStyle = { StyleOwned = function(_, _, _, _, trim, inset, initializing)
	assert(inset == 2 and initializing == true); trim:Hide(); ownedCalls = ownedCalls + 1
end }
ns.AuraIconStyle = { Style = function(_, _, _, owned) assert(owned == true); auraCalls = auraCalls + 1 end }
local boundary = #objects
ns.BarAppearance:BuildSettings(Object())
local cropped, native = 0, 0
for index = boundary + 1, #objects do
	local object = objects[index]
	if object.texture == 'Interface\\Icons\\Ability_Rogue_Garrote' then
		if object.coords[1] == .02 then cropped = cropped + 1 elseif object.coords[1] == 0 then native = native + 1 end
	end
end
assert(ownedCalls == 2 and auraCalls == 1 and cropped == 3 and native == 1,
	'Gallery does not preserve the three styled crops plus native action-bar comparison')
print('PASS appearance selectors: addon-owned lists avoid native menu/ScrollBox closure, cached rows, outside-click/Escape/combat cleanup, staged previews, picker ownership/cancel and apply/reset')
