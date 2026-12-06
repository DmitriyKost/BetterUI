-- lua tests/legacy_icon_styling_regression.lua .
local root = (arg[1] or '.') .. '/'
local combat, class = false, 'ROGUE'
local pending, listeners, frames = {}, {}, {}
local function Object(kind, parent)
	local o = { kind = kind, parent = parent, scripts = {}, shown = true, alpha = 1, color = { 1, 0.82, 0, 1 },
		width = 37, height = 37, fontSize = 10, points = {} }
	setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Get') or key:match('^Register') or key:match('^Enable')
			or key:match('^Add') or key:match('^Start') or key:match('^Stop') then return function() end end
	end })
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:SetSize(w, h) assert(not combat or self.combatCosmetic, 'Combat geometry mutation'); self.width, self.height = w, h end
	function o:SetHeight(h) self.height = h end
	function o:SetWidth(w) self.width = w end
	function o:SetPoint(...) assert(not combat or self.combatCosmetic); self.points[#self.points + 1] = { ... } end
	function o:ClearAllPoints() assert(not combat or self.combatCosmetic); self.points = {} end
	function o:GetNumPoints() error('Restricted native point getter used') end
	function o:SetAllPoints(target) self.allPoints = target or self.parent end
	function o:SetTexture(asset) self.asset, self.atlas = asset, nil end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetAtlas(atlas) self.atlas = atlas end
	function o:SetTexCoord(...) self.coords = { ... } end
	function o:SetAlpha(alpha) self.alpha = alpha end
	function o:EnableMouse(value) self.mouse = value end
	function o:SetFrameStrata(value) self.strata = value end
	function o:GetAlpha() return self.alpha end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetShown(shown) self.shown = shown end
	function o:IsShown() return self.shown end
	function o:CreateTexture() return Object('Texture', self) end
	function o:CreateMaskTexture() return Object('Mask', self) end
	function o:CreateFontString(_, _, font) local text = Object('FontString', self); text.font = font; return text end
	function o:GetFrameLevel() return self.level or 1 end
	function o:SetFrameLevel(level) self.level = level end
	function o:SetFontObject(font) self.font = font end
	function o:GetFontObject() return self.font end
	function o:GetFont() return 'test-font', self.fontSize, '' end
	function o:SetTextHeight(size) self.fontSize = size end
	function o:SetText(text) self.text = text end
	function o:SetTextColor(...) self.color = { ... } end
	function o:SetVertexColor(...) self.color = { ... } end
	function o:GetTextColor() return unpack(self.color) end
	function o:GetShadowOffset() return 1, -1 end
	function o:SetShadowOffset(x, y) self.shadowX, self.shadowY = x, y end
	function o:SetAttribute(key, value) self.attributes = self.attributes or {}; self.attributes[key] = value end
	function o:RegisterForClicks(...) self.clicks = { ... } end
	function o:IsForbidden() return false end
	function o:IsProtected() return self.protected == true end
	function o:IsMouseMotionEnabled() return self.motion ~= false end
	function o:SetMouseMotionEnabled(value) self.motion = value end
	function o:GetCenter() return 500, 500 end
	function o:Update() end
	return o
end
local db = { roguePoisonReminderLocked = false, roguePoisonIconSize = 36, roguePoisonSpacing = 6 }
local ns = { Features = {}, DB = db, OnSettingChanged = function(fn) listeners[#listeners + 1] = fn end }
local font, originalFont = {}, {}
local env = setmetatable({
	BetterUIDB = db, UIParent = Object('Frame'), PlayerFrame = Object('Frame'),
	SystemFont_NamePlateCastBar = font, GameFontNormalSmall = originalFont,
	UnitClass = function() return 'Rogue', class end,
	InCombatLockdown = function() return combat end,
	GetTime = function() return 100 end,
	CreateFrame = function(kind, _, parent)
		local o = Object(kind, parent); frames[#frames + 1] = o; return o
	end,
	hooksecurefunc = function(object, key, callback)
		local native = object[key]
		object[key] = function(self, ...) local result = native(self, ...); callback(self, ...); return result end
	end,
	C_Timer = {
		After = function(_, fn) pending[#pending + 1] = fn end,
		NewTicker = function(interval, fn)
			assert(interval == 10, 'Unexpected repeating appearance work')
			return { Cancel = function(self) self.cancelled = true end }
		end,
	},
	C_Spell = { GetSpellTexture = function(id) return id end },
	C_Texture = { GetAtlasInfo = function() return { file = 'circle', leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end },
	CooldownFrame_Set = function() end,
	EventRegistry = { RegisterCallback = function() end },
}, { __index = _G })
env._G = env
local function Load(name)
	local f = assert(io.open(root .. name)); local source = f:read('*a'); f:close()
	local loader = assert(loadstring(source)); setfenv(loader, env); loader('BetterUI', ns)
end
local function Drain() while #pending > 0 do table.remove(pending, 1)() end end
local function Fire(event)
	for _, frame in ipairs(frames) do if frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event) end end
	Drain()
end
Load('Modules/Reminders/ReminderStyle.lua')
assert(#frames == 0 and #listeners == 0 and #pending == 0, 'Loading shared styling started runtime work')
Load('Modules/Reminders/RoguePoisonReminder.lua')
local poison = ns.Features.RoguePoisonReminder
local warnings = {}
poison.GetSetupSignature = function() return 'same-setup' end
poison.GetWarnings = function() return warnings end
poison:Enable()
assert(poison.frame.shown and poison.frame.Preview[1].shown, 'Unlocked reminder has no placement preview')
local button = poison.frame.Buttons[315584]
assert(button.attributes.type1 == 'spell' and button.attributes.spell1 == 315584)
assert(button.clicks[1] == 'AnyUp' and button.clicks[2] == 'AnyDown', 'Secure click phases lost')
warnings = { { spellID = 315584, missing = true } }
poison:Refresh()
assert(button.shown and button.Marker.shown and not poison.frame.Preview[1].shown)
assert(button.BorderEdges[1].color[1] == 0 and button.BorderEdges[1].color[2] == 0, 'Warning recolored black border')
assert(poison.frame.DragHandle.Background.color[1] == 0.10 and poison.frame.DragHandle.Background.color[4] == 0.65
	and poison.frame.DragHandle.height == 22, 'Poison header does not match shared charcoal treatment')
assert(button.BorderFrame:GetFrameLevel() > button:GetFrameLevel() and button.Icon.coords[1] == 0.06
	and button.Icon.allPoints == button, 'Poison icon is not using the shared overlaid border/crop')
assert(button.Marker.font == 'NumberFontNormalSmall' and button.Remaining.font == 'GameFontHighlightOutline'
	and poison.frame.DragHandle.Label.font == 'SystemFont_NamePlateCastBar', 'Poison reminder does not use shared native fonts')
assert(poison.frame.Preview[2].alpha == 0.4 and poison.frame.Preview[2].BorderFrame,
	'Poison previews do not share reminder art and opacity')
combat = true
db.roguePoisonIconSize, db.roguePoisonSpacing, db.roguePoisonReminderLocked = 48, 8, true
for _, callback in ipairs(listeners) do callback() end
assert(button.width == 36, 'Appearance changed secure geometry during combat')
poison:ResetPosition()
combat = false
Fire('PLAYER_REGEN_ENABLED')
assert(button.width == 48 and poison.frame.width == 4 * 48 + 3 * 8)
assert(not poison.frame.Preview[2].shown and not poison.frame.DragHandle.shown)
assert(not db.roguePoisonReminderPosition)
warnings = { { spellID = 315584, remaining = 120 } }
poison:Refresh()
assert(button.Remaining.text == '2m' and button.Remaining.color[1] == 1 and not button.Marker.shown)
poison:Disable()
assert(not poison.frame.shown and not poison.ticker, 'Disabled reminder left preview/ticker active')

local function TotemButton()
	local b = Object('Button')
	b.Icon, b.Border, b.Duration = Object('Frame', b), Object('Texture', b), Object('FontString', b)
	b.Icon.Texture, b.Icon.TextureMask, b.Icon.Cooldown = Object('Texture', b.Icon), Object('Mask', b.Icon), Object('Cooldown', b.Icon)
	for _, child in ipairs({ b.Icon, b.Icon.Texture, b.Duration }) do child.combatCosmetic = true end
	b.Icon:SetSize(22, 22)
	b.Duration.font = originalFont
	b.slot, b.nativeClick = 2, function() end
	return b
end
local first, second = TotemButton(), TotemButton()
local tooltip = { owner = first, shown = true }
function tooltip:IsOwned(owner) return self.owner == owner end
function tooltip:Hide() self.shown = false end
env.GameTooltip = tooltip
local active = { first }
local totem = Object('Frame')
totem.totemPool = { EnumerateActive = function()
	local i = 0; return function() i = i + 1; return active[i] end
end }
env.TotemFrame = totem
Load('Modules/Resources/TotemFrame.lua')
local feature = ns.Features.TotemFrame
db.totemFrameStyleIcons, db.totemFrameFontSize = true, 12
feature:Enable()
local function AssertInset(icon)
	local points = icon.Texture.points
	assert(#points == 2 and points[1][1] == 'TOPLEFT' and points[1][2] == icon
		and points[1][4] == 2 and points[1][5] == -2
		and points[2][1] == 'BOTTOMRIGHT' and points[2][2] == icon
		and points[2][4] == -2 and points[2][5] == 2,
		'Totem artwork reaches beyond the inner edge of the square border')
end
AssertInset(first.Icon)
for _, sample in ipairs(feature.mover.Previews) do AssertInset(sample.Icon) end
assert(first.Icon.width == 30 and first.Border.alpha == 0 and first.Duration.font == font)
assert(first.motion == false and not tooltip.shown and first.nativeClick, 'Totem tooltip remained enabled or clicks were removed')
assert(first.slot == 2 and first.nativeClick and first.scripts.OnUpdate == nil, 'Skin replaced native tracking/click behavior')
first.Duration:SetVertexColor(1, 0.82, 0)
assert(first.Duration.color[2] == 1, 'Native duration update revived yellow text')
combat = true
active = { second }
totem:Update(); Drain()
assert(second.Icon.width == 30, 'New unprotected Totem remained circular in combat')
assert(second.motion == false, 'New pooled totem retained hover tooltip')
AssertInset(second.Icon)
-- Replacing the pooled texture with another totem's art retains the same
-- interior geometry; high-contrast Surging Totem does not need special UVs.
second.Icon.Texture:SetTexture('surging-totem'); totem:Update(); Drain(); AssertInset(second.Icon)
local protected = TotemButton()
protected.protected = true
active = { second, protected }
totem:Update(); Drain()
assert(protected.Icon.width == 22, 'Protected Totem geometry changed during combat')
combat = false
Fire('PLAYER_REGEN_ENABLED')
assert(second.Icon.width == 30, 'New pooled icon not styled after combat')
assert(protected.Icon.width == 30, 'Protected Totem did not catch up after combat')
db.totemFrameStyleIcons = false
for _, callback in ipairs(listeners) do callback() end
Drain()
assert(first.Icon.width == 22 and second.Icon.width == 22, 'Style toggle missed a released pool button')
assert(first.motion == false and second.motion == false, 'Circular style reenabled totem tooltips while feature is active')
assert(first.Border.alpha == 1 and first.Duration.font == originalFont and first.Duration.color[2] == 0.82)
assert(#first.Icon.Texture.points == 0 and #second.Icon.Texture.points == 0, 'Native circular opt-out retained square inset anchors')
db.totemFrameStyleIcons = true
for _, callback in ipairs(listeners) do callback() end
Drain()
assert(second.Icon.width == 30)
AssertInset(second.Icon)
feature:ResetPosition()
assert(db.totemFrameX == nil and db.totemFrameY == nil)
combat = true
feature:Disable()
assert(second.Icon.width == 30, 'Combat disable attempted structural restoration')
combat = false
Fire('PLAYER_REGEN_ENABLED')
assert(second.Icon.width == 22 and second.Border.alpha == 1 and not feature.mover.shown)
assert(first.motion == true and second.motion == true and protected.motion == true, 'Disable failed to restore native hover behavior')
local editing = true
ns.AddonEditMode = { IsEditing = function(_, id) return editing and id == 'totemFrame' end, RefreshEntries = function() end }
feature.mover = nil -- Simulate creating the shared-editor preview, not the legacy mover.
env.CooldownFrame_Set = function() error('Edit Mode created ticking fake Totem cooldowns') end
totem.alpha = .6; db.totemFrameUnlocked = true; feature:Enable()
assert(feature.mover.shown and not feature.mover.mouse and feature.mover.strata == 'MEDIUM' and totem.alpha == 0)
feature.mover.GetCenter = function() return 540, 480 end
feature:SavePosition(); assert(db.totemFrameX == 40 and db.totemFrameY == -20 and totem.points[1][4] == 40)
combat = true; editing = false; feature:ClearEditModePreview()
assert(not feature.mover.shown and totem.alpha == .6, 'Combat cleanup left native Totems transparent')
combat = false; feature:Apply(); assert(not feature.mover.shown, 'Legacy unlock flag reintroduced the old mover')
feature:Disable()
print('PASS legacy icons: secure poison clicks, combat appearance deferral, stable previews, native Totem tracking, pooled restoration and circular opt-out')
