local root = (arg[1] or '.') .. '/'
local small, large, secret = {}, {}, {}
local frames, hooks = {}, 0
local function Text()
	local text = { font = small, point = 'BOTTOMRIGHT', value = secret, scale = 1 }
	function text:GetScale() assert(not self.forbidden); return self.scale end
	function text:SetScale(value) assert(not self.forbidden); self.scale = value end
	text.color = { .8, .7, .6, 1 }
	function text:GetTextColor() return unpack(self.color) end
	function text:SetTextColor(...) assert(not self.forbidden); self.color = { ... } end
	function text:IsForbidden() return self.forbidden end
	function text:GetFontObject() assert(not self.forbidden); return self.font end
	function text:SetFontObject(font) assert(not self.forbidden); self.font = font end
	return text
end
local function Item() return { ChargeCount = { Current = Text() } } end
local a, b = Item(), Item()
local function Viewer(item)
	return { OnAcquireItemFrame = function() end, itemFramePool = { EnumerateActive = function()
		local done; return function() if not done then done = true; return item end end
	end } }
end
local env = setmetatable({
	GameFontHighlightOutline = large,
	EssentialCooldownViewer = Viewer(a), UtilityCooldownViewer = Viewer(b),
	issecretvalue = function(value) return value == secret end,
	CreateFrame = function()
		local frame = { events = {} }; frames[#frames + 1] = frame
		function frame:RegisterEvent(event) self.events[event] = true end
		function frame:UnregisterAllEvents() self.events = {} end
		function frame:SetScript(_, fn) self.event = fn end
		return frame
	end,
	hooksecurefunc = function(object, method, callback)
		hooks = hooks + 1
		local old = object[method]; object[method] = function(self, ...) old(self, ...); callback(self, ...) end
	end,
}, { __index = _G }); env._G = env
local ns = { Features = {} }
local loader = assert(loadfile(root .. 'Modules/Cooldowns/ChargeCountText.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.ChargeCountText
feature:Disable(); assert(hooks == 0 and a.ChargeCount.Current.font == small)
feature:Enable()
assert(a.ChargeCount.Current.font == large and b.ChargeCount.Current.font == large)
assert(a.ChargeCount.Current.scale == 7 / 6 and b.ChargeCount.Current.scale == 7 / 6,
	'Changing between two 12pt font objects did not actually enlarge CDM charges')
assert(a.ChargeCount.Current.color[1] == 0 and a.ChargeCount.Current.color[2] == 1 and a.ChargeCount.Current.color[3] == 1)
assert(a.ChargeCount.Current.point == 'BOTTOMRIGHT' and a.ChargeCount.Current.value == secret,
	'Charge typography changed anchors or read/replaced private charge values')
local acquired = Item(); env.EssentialCooldownViewer:OnAcquireItemFrame(acquired)
assert(acquired.ChargeCount.Current.font == large, 'Late native pooled item missed larger font')
b.ChargeCount.Current.forbidden = true
feature:Enable(); assert(hooks == 2, 'Repeat enable installed duplicate acquisition hooks')
assert(a.ChargeCount.Current.scale == 7 / 6, 'Repeated style compounded the charge scale')
feature:Disable()
assert(a.ChargeCount.Current.font == small and acquired.ChargeCount.Current.font == small)
assert(a.ChargeCount.Current.scale == 1 and acquired.ChargeCount.Current.scale == 1, 'Original text scale was not restored')
assert(a.ChargeCount.Current.color[1] == .8 and acquired.ChargeCount.Current.color[3] == .6, 'Original charge color was not restored')
local disabled = Item(); env.UtilityCooldownViewer:OnAcquireItemFrame(disabled)
assert(disabled.ChargeCount.Current.font == small and not next(frames[1].events))
print('PASS charge typography: Essential/Utility native and acquired counts, same Second Wind font, secret-value isolation, forbidden text, original-font restoration and disabled hooks')
