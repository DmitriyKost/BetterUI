local root = (arg[1] or '.') .. '/'
local objects, combat, reloads = {}, false, 0
local function Object(parent, text)
	local object = { parent = parent, text = text, shown = true, scripts = {} }; objects[#objects + 1] = object
	function object:SetPoint() end
	function object:SetWidth() end
	function object:SetHeight() end
	function object:SetSize() end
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
	function object:SetAllPoints() end
	function object:SetMinMaxValues() end
	function object:SetValue(value) self.value = value end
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
local ns = { DB = {}, ReminderStyle = { Button = function(parent, text) return Object(parent, text) end } }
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
}, { __index = _G })
for _, path in ipairs({ 'BarAppearance.lua', 'BarAppearanceSettings.lua' }) do
	local loader = assert(loadfile(root .. path)); setfenv(loader, env); loader('BetterUI', ns)
end
assert(ns.BarAppearance:BuildSettings(content) == 306 and next(ns.DB) == nil and reloads == 0,
	'Constructing settings changed saved defaults or reloaded')
local function Find(text)
	for _, object in ipairs(objects) do if object.text and object.text:find(text, 1, true) == 1 then return object end end
	error('Missing control: ' .. text)
end
local texture, resource = Find('Texture:'), Find('Rogue:')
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
resource.scripts.OnClick(); assert(#Rows() == 14); Rows()[5].scripts.OnClick()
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
Pick(texture, 4); Pick(resource, 5)
choose.scripts.OnClick(); picker.rgb = { .2, .3, .4 }; picker.options.swatchFunc()
combat = true; apply.scripts.OnClick(); assert(reloads == 0 and next(ns.DB) == nil, 'Combat applied settings')
combat = false; apply.scripts.OnClick()
assert(reloads == 1 and ns.DB.barTextureStyle == 'soft' and ns.DB.barResourceColors.MONK_CHI[1] == .2)
content.scripts.OnShow(); Find('Restore defaults').scripts.OnClick()
assert(ns.DB.barTextureStyle == 'soft', 'Restore defaults bypassed staging')
apply.scripts.OnClick()
assert(reloads == 2 and ns.DB.barTextureStyle == 'default' and next(ns.DB.barResourceColors) == nil)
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
print('PASS appearance selectors: addon-owned lists avoid native menu/ScrollBox closure, cached rows, outside-click/Escape/combat cleanup, staged previews, picker ownership/cancel and apply/reset')
