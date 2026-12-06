local file = assert(io.open((arg[1] or '.') .. '/Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local secret = setmetatable({}, { __tostring = function() error('Formatted secret in Lua') end,
	__sub = function() error('Subtracted secret cast timestamps') end, __lt = function() error('Compared secret cast duration') end })
local mode, reads, combat = 'cast', 0, false
local duration = { GetRemainingDuration = function() return secret end }
local function Object(parent)
	local o = { parent = parent, points = {}, shown = true, scripts = {}, level = 10 }
	function o:GetParent() return self.parent end
	function o:IsForbidden() return false end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(level) self.level = level end
	function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function o:ClearAllPoints() self.points = {} end
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:Show() local hidden = not self.shown; self.shown = true; if hidden and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function o:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(value) if value then self:Show() else self:Hide() end end
	function o:SetText(text) self.text, self.formattedValue = text, nil end
	function o:SetFormattedText(format, value) assert(format == '%.1f'); self.formattedValue = value end
	function o:CreateFontString() return Object(self) end
	function o:CreateTexture() return Object(self) end
	function o:GetStatusBarTexture() return self.fill end
	function o:GetStatusBarColor() return 1, 1, 1, 1 end
	function o:GetHeight() return 10 end
	function o:GetWidth() return 150 end
	function o:GetScale() return 1 end
	function o:GetAtlas() return 'native-atlas' end
	function o:GetTexture() return 'native-texture' end
	for _, method in ipairs({ 'SetAllPoints', 'SetColorTexture', 'SetTextColor', 'SetHeight', 'SetWidth', 'SetSize', 'SetScale', 'SetJustifyH', 'SetJustifyV', 'EnableMouse',
		'SetStatusBarTexture', 'SetStatusBarColor', 'UpdateBarFillTexture', 'HandleCastStart', 'PlayInterruptAnims', 'UpdateInterruptibleState',
		'HandleCastStop', 'HandleCastDelayed', 'HandleChannelUpdateDelayed', 'FinishSpell', 'SetUnit' }) do o[method] = function() end end
	return o
end
local target, focus, other = Object(), Object(), Object()
local states, feature = {}, { _enabled = true }
local env = setmetatable({
	TargetFrame = target, FocusFrame = focus, Feature = feature, castBarStates = states,
	BACKGROUND_COLOR = { .1, .1, .1, 1 }, CAST_BAR_SCALE = 1, NATIVE_UNIT_CAST_WIDTH = 150, NATIVE_UNIT_CAST_HEIGHT = 10,
	TARGET_FOCUS_CAST_HEIGHT = 18, TARGET_FOCUS_ICON_SIZE = 24,
	issecretvalue = function(value) return value == secret end,
	Scrub = function(value) if value ~= secret then return value end end,
	InCombatLockdown = function() return combat end,
	CreateFrame = function(_, _, parent) assert(not combat); return Object(parent) end,
	UnitCastingDuration = function(unit) assert(unit == 'target' or unit == 'focus'); reads = reads + 1; if mode == 'private' then return secret elseif mode == 'cast' then return duration end end,
	UnitChannelDuration = function(unit) assert(unit == 'target' or unit == 'focus'); reads = reads + 1; if mode == 'channel' then return duration end end,
	UnitCastingInfo = function() return nil, nil, nil, nil, nil, nil, nil, false end,
	UnitChannelInfo = function() return nil, nil, nil, nil, nil, nil, false end,
	SetBetterUIFont = function(text) text.fontApplied = true end,
	GetPixelSize = function() return 1 end,
	CastInterruptibilityFlag = function(value) return value end,
	hooksecurefunc = function(object, method, callback)
		local original = assert(object[method]); object[method] = function(self, ...) original(self, ...); callback(self, ...) end
	end,
}, { __index = _G }); env._G = env
for _, name in ipairs({ 'AlignTargetCastBar', 'CaptureCastBarFill', 'ApplyCastBarFill', 'SyncCastBarIcon', 'SyncCastBarText', 'HideNativeRegion', 'LayoutCastBarBorder' }) do env[name] = function() end end
local loader = assert(loadstring(Part('local function ClearAttachedCastDuration(', 'local function StyleLegacyFrames()')
	.. Part('local function RestoreCastBars()', 'local function RefreshLegacyHealthColor(')
	.. '\nreturn StyleUnitFrameCastBar, RestoreCastBars'))
setfenv(loader, env); local style, restore = loader()
local function Bar(parent)
	local bar = Object(parent); bar.Text, bar.fill = Object(bar), Object(bar)
	style(bar); return bar, states[bar]
end
local bar, state = Bar(target)
local focusBar, focusState = Bar(focus)
assert(state.durationUnit == 'target' and focusState.durationUnit == 'focus')
assert(state.timer.formattedValue == secret and focusState.timer.formattedValue == secret and state.timer.fontApplied,
	'Restricted remaining duration did not reach the native text sink')
assert(bar.CastTimeText == nil and focusBar.CastTimeText == nil, 'Added native CastTimeText fields that activate unsafe Blizzard math')
assert(state.text.points[2][4] == -52 and state.timer.points[1][4] == -4, 'Spell name and right timer overlap')
local previous = reads; combat = true
for _ = 1, 20 do state.timerLayer.scripts.OnUpdate() end
assert(reads == previous and state.timer.formattedValue == secret, 'Countdown repeats unit queries or fails restricted combat values')
mode = 'channel'; bar:HandleCastStart('UNIT_SPELLCAST_CHANNEL_START')
assert(state.duration == duration and state.timer.formattedValue == secret)
bar:HandleChannelUpdateDelayed(); assert(state.duration == duration)
mode = 'none'; bar:SetUnit('target'); assert(state.duration == nil and state.timer.text == '', 'Target change left stale countdown')
mode = 'cast'; bar:HandleCastStart('UNIT_SPELLCAST_START'); bar:PlayInterruptAnims()
assert(state.duration == nil and state.timer.text == '', 'Interrupted cast retained its countdown')
bar:HandleCastStart('UNIT_SPELLCAST_START'); bar:FinishSpell(); assert(state.duration == nil)
mode = 'private'; bar:HandleCastStart('UNIT_SPELLCAST_START')
assert(state.duration == nil and state.timer.text == '', 'Private duration object was indexed instead of safely omitted')
env.UnitCastingDuration, env.UnitChannelDuration = nil, nil
bar:HandleCastStart('UNIT_SPELLCAST_START'); assert(state.duration == nil)
combat = false
local otherBar, otherState = Bar(other); assert(not otherState.timer, 'Added timers to unrelated Boss/Pet/Arena bars')
feature._enabled = false; restore()
assert(not state.timerLayer.shown and not focusState.timerLayer.shown and state.duration == nil)
bar:HandleCastStart('UNIT_SPELLCAST_START'); state.timerLayer.scripts.OnUpdate()
assert(state.duration == nil, 'Disabled hooks revived cast timers')
print('PASS Target/Focus cast duration: native opaque formatting, cached cast/channel objects, no secret arithmetic/native CastTimeText, name inset, combat updates, target changes, interruption and disable restoration')
