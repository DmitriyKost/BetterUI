local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/Combat/DamageMeter.lua')); local source = file:read('*a'); file:close()
local start = assert(source:find('local function SetScrollBarMargin(', 1, true))
local stop = assert(source:find('local function StyleSourceWindow(', start, true))
local feature, hooks, secret = { _enabled = false }, 0, {}
local function Bar(shown)
	local bar = { shown = shown }
	function bar:IsForbidden() return self.forbidden end
	function bar:IsShown() return self.shown end
	function bar:Show() self.shown = true end
	function bar:Hide() self.shown = false end
	function bar:SetShown(value) if value then self:Show() else self:Hide() end end
	return bar
end
local env = setmetatable({ Feature = feature,
	InCombatLockdown = function() return false end,
	issecretvalue = function(value) return value == secret end,
	hooksecurefunc = function(object, method, fn)
		hooks = hooks + 1
		local old = object[method]
		object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G })
local load = assert(loadstring('local scrollBarStates = setmetatable({}, { __mode = "k" })\n'
	.. source:sub(start, stop - 1) .. '\nreturn HideWindowScrollBar, RestoreScrollBars'))
setfenv(load, env); local Hide, Restore = load()
local bar, detail = Bar(true), Bar(false)
local function Box(margin, gutter, extent)
	local box = { extent = extent, point = { 'BOTTOMRIGHT', {}, 'BOTTOMRIGHT', margin - gutter, 6 } }
	function box:GetNumPoints() return 1 end
	function box:GetPoint() return unpack(self.point) end
	function box:SetPoint(...) self.point = { ... } end
	function box:HasScrollableExtent() return self.extent end
	function box:EnableMouseWheel() error('Disabled mouse-wheel scrolling') end
	return box
end
local sessionBox, detailBox = Box(-1, 15, true), Box(-22, 20, false)
local session = { GetScrollBar = function() return bar end, ScrollBox = sessionBox, MinimizeContainer = {} }
local spellDetail = { ScrollBar = detail, ScrollBox = detailBox }
Hide(session); assert(bar.shown and hooks == 0, 'Disabled skin installed hooks or hid the native scrollbar')
feature._enabled = true
Hide(session); Hide(spellDetail)
assert(not bar.shown and not detail.shown and hooks == 8)
assert(sessionBox.point[4] == -1 and detailBox.point[4] == -22, 'Hidden scrollbar gutter was not reclaimed')
local anchor = sessionBox.point[2]
sessionBox:SetPoint('BOTTOMRIGHT', anchor, 'BOTTOMRIGHT', -16, 6)
detailBox:SetPoint('BOTTOMRIGHT', detailBox.point[2], 'BOTTOMRIGHT', -42, 17)
assert(sessionBox.point[4] == -1 and sessionBox.point[2] == anchor and sessionBox.point[5] == 6
	and detailBox.point[4] == -22 and detailBox.point[5] == 17,
	'Native scrollable layout restored the gutter or changed non-horizontal anchors')
bar:Show(); assert(not bar.shown, 'Native Show exposed the scrollbar')
bar:SetShown(true); assert(not bar.shown, 'Native data/extent refresh exposed the scrollbar')
detail:Show(); assert(not detail.shown)
detail:Hide() -- Latest native intent is hidden; restore must retain that.
for _ = 1, 20 do Hide(session) end
assert(hooks == 8 and not bar.shown, 'Refresh duplicated permanent hooks or forgot native visibility')
feature._enabled = false; Restore()
assert(bar.shown and not detail.shown, 'Disabling skin failed to restore latest native scrollbar visibility')
assert(sessionBox.point[4] == -16 and detailBox.point[4] == -22, 'Native scrollbar viewport anchors did not restore')
bar:Hide(); bar:Show(); assert(bar.shown, 'Disabled hooks continued suppressing native visibility')
feature._enabled = true; Hide(session); Restore(); assert(bar.shown, 'Re-enabling captured its own hidden state')
Hide(session); sessionBox.extent = false; Restore()
assert(not bar.shown and sessionBox.point[4] == -1, 'Empty list restored stale scrollable state after native early return')
local forbidden = Bar(true); forbidden.forbidden = true
Hide({ ScrollBar = forbidden }); Hide({ ScrollBar = secret }); Hide({})
assert(forbidden.shown and hooks == 8, 'Forbidden/restricted/missing scrollbar was accessed')
assert(source:find('HideWindowScrollBar(sourceWindow)', 1, true) and source:find('HideWindowScrollBar(window)', 1, true),
	'Session or detail-window styling omitted scrollbar suppression')
print('PASS Damage Meter scrollbars: main/detail gutters reclaimed, native layout reassertions, unchanged wheel/vertical anchors, current extent and native visibility/width restoration')
