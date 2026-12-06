local file = assert(io.open((arg[1] or '.') .. '/Modules/CastBars/PlayerCastBar.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local secret = setmetatable({}, { __tostring = function() error('Read secret timer text') end,
	__sub = function() error('Subtracted secret timer value') end })
local text, mode, hooks, edit, rawText = '3.2s', 'cast', 0, false, '3.2s'
local formatted
local label = {
	GetText = function() return text end,
	SetText = function(_, value) text = value; formatted = nil end,
	SetFormattedText = function(_, format, value) assert(format == '%.1f'); formatted = value end,
}
local duration = { GetRemainingDuration = function() return secret end }
local frame = { CastTimeText = label, UpdateCastTimeText = function() text = rawText; formatted = nil end }
local feature = { _enabled = true, _savedState = {}, ApplyStyle = function() end }
local env = setmetatable({
	Feature = feature, PlayerCastingBarFrame = frame,
	IsEditModeActive = function() return edit end, IsStructuralUpdateBlocked = function() return false end,
	ArmStructuralSettle = function() end,
	issecretvalue = function(value) return value == secret end,
	UnitCastingDuration = function(unit) assert(unit == 'player'); if mode == 'cast' then return duration end end,
	UnitChannelDuration = function(unit) assert(unit == 'player'); if mode == 'channel' then return duration end end,
	hooksecurefunc = function(object, method, fn)
		hooks = hooks + 1; local native = object[method]
		object[method] = function(self, ...) native(self, ...); fn(self, ...) end
	end,
}, { __index = _G })
local loader = assert(loadstring(Part('local castTimeHooks =', 'local function ApplyRuntimeCosmetics(')
	.. Part('function Feature:TryAttach()', 'function Feature:Enable()')))
setfenv(loader, env); loader()
feature:TryAttach(); feature:TryAttach(); assert(hooks == 1)
for _, castMode in ipairs({ 'cast', 'channel' }) do
	mode = castMode
	for _, value in ipairs({ '3.2s', '3.2 s', '0.0s' }) do
		rawText = value; frame:UpdateCastTimeText(); assert(not text:find('s', 1, true), 'Native rewrite kept player/resource suffix')
	end
	rawText = secret
	for _ = 1, 20 do frame:UpdateCastTimeText(); assert(formatted == secret, 'Restricted live cast text skipped the native numeric formatter') end
end
feature._enabled = false; rawText = '2.0s'; frame:UpdateCastTimeText(); assert(text == '2.0s')
feature._enabled, edit = true, true; frame:UpdateCastTimeText(); assert(text == '2.0s')
edit, feature._savedState = false, nil; frame:UpdateCastTimeText(); assert(text == '2.0s')
print('PASS player cast suffix: native post-update ordering, restricted live cast/channel text through C formatter, normal/Monk shared path, single hook and disabled/Edit Mode/snapshot guards')
