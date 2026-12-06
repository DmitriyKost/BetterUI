local root = (arg[1] or '.') .. '/'
local secret, frames, jobs, combat = {}, {}, {}, false
local traversals = 0
local function Object(parent)
	local o = { parent = parent, level = parent and parent.level or 10, points = {}, shown = true, alpha = 1 }
	function o:IsForbidden() return self.forbidden end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(value) self.level = value end
	function o:SetAllPoints(target) self.anchor = target end
	function o:EnableMouse() end
	function o:ClearAllPoints() assert(not self.forbidden); self.points = {} end
	function o:SetPoint(...) assert(not self.forbidden); self.points[#self.points + 1] = { ... } end
	function o:GetNumPoints() return #self.points end
	function o:GetPoint(index) return unpack(self.points[index], 1, 5) end
	function o:SetText(text) self.text = text end
	function o:SetJustifyH() end
	function o:SetTextColor(...) self.color = { ... } end
	function o:GetFont() return self.fontFile or 'font', self.fontSize or 14, self.fontFlags or 'OUTLINE' end
	function o:SetFont(file, size, flags) self.fontFile, self.fontSize, self.fontFlags = file, size, flags end
	function o:GetScale() return self.scale or 1 end
	function o:SetScale(scale) self.scale = scale end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false end
	function o:SetSwipeColor(...) self.swipe = { ... } end
	function o:SetScript(_, callback) self.event = callback end
	function o:RegisterEvent() end
	function o:UnregisterAllEvents() end
	function o:GetCountdownFontString() return self.text end
	return o
end
local function Item(spell, id)
	local item = Object(); item.spell, item.id = spell, id
	function item:GetBaseSpellID() return self.spell end
	function item:GetCooldownID() return self.id end
	function item:SetCooldownID(id) self.id = id end
	item.Icon, item.Cooldown = Object(item), Object(item)
	item.Cooldown.text = Object(item.Cooldown)
	item.Cooldown.text:SetPoint('CENTER', item.Cooldown, 'CENTER', 0, 0)
	item.cooldownSwipeColor = { r = 1, g = .82, b = .15, a = .55 }
	return item
end
local garrote, rupture, other = Item(703, 1), Item(1943, 2), Item(12345, 3)
local items = { garrote, rupture, other }
local viewer = { OnAcquireItemFrame = function() end, itemFramePool = { EnumerateActive = function()
	traversals = traversals + 1
	local index = 0; return function() index = index + 1; return items[index] end
end } }
local ns = { ReminderStyle = { Text = function(layer, font)
	assert(font == 'GameFontHighlightOutline'); local label = Object(layer); layer.label = label; return label
end } }
local env = setmetatable({
	CreateFrame = function(_, _, parent) assert(not combat); local frame = Object(parent); frames[#frames + 1] = frame; return frame end,
	issecretvalue = function(value) return value == secret end,
	InCombatLockdown = function() return combat end,
	EssentialCooldownViewer = viewer,
	C_Timer = { After = function(_, fn) jobs[#jobs + 1] = fn end },
	hooksecurefunc = function(object, method, callback)
		local old = object[method]; object[method] = function(self, ...) old(self, ...); callback(self, ...) end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadfile(root .. 'Modules/ClassFeatures/BleedCoverageIcons.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.BleedCoverageIcons
local function Drain() local work = jobs; jobs = {}; for _, fn in ipairs(work) do fn() end; assert(#jobs == 0) end
local counts = { [703] = { count = 5, estimated = true }, [1943] = { count = 3, estimated = true } }
feature:Update(counts, 5)
assert(garrote.Cooldown.swipe[4] == 0 and rupture.Cooldown.swipe[4] == 0 and not other.Cooldown.swipe,
	'Bleed aura swipes remain gold or styling modified unrelated spells')
local gLabel, rLabel
for _, frame in ipairs(frames) do
	if frame.parent == garrote then gLabel = frame.label elseif frame.parent == rupture then rLabel = frame.label end
end
assert(gLabel.text == '5/5' and gLabel.color[2] == 1 and rLabel.text == '3/5' and rLabel.color[1] == 1,
	'Independent complete/incomplete bleed counts or colors are incorrect')
assert(gLabel.points[1][1] == 'BOTTOM' and gLabel.points[1][2] == garrote.Icon)
assert(gLabel.fontSize * gLabel.scale < 14, 'Coverage label is not smaller than the native duration')
assert(math.abs(gLabel.fontSize - 14 * .85) < .0001 and gLabel.fontFile == 'font' and gLabel.fontFlags == 'OUTLINE',
	'Coverage does not match duration typography at the larger 85 percent size')
assert(garrote.Cooldown.text.points[1][1] == 'TOP' and garrote.Cooldown.text.points[1][2] == garrote.Icon)
local before = traversals
for count = 1, 20 do feature:Update({ [703] = { count = count }, [1943] = { count = count } }, 20) end
assert(traversals == before, 'Coverage-only changes traverse the entire cooldown viewer pool')
assert(gLabel.text == '20/20' and rLabel.text == '20/20' and rLabel.color[2] == 1)
feature:Update(counts, 5)
garrote.Cooldown.text:SetPoint('CENTER', garrote.Cooldown, 'CENTER', 0, 0)
assert(#garrote.Cooldown.text.points == 1 and garrote.Cooldown.text.points[1][1] == 'TOP', 'Native layout reset escaped top alignment')
garrote.Cooldown:SetSwipeColor(0, 0, 0, .7)
assert(garrote.Cooldown.swipe[4] == .7, 'Real cooldown lost its black swipe')
garrote.Cooldown:SetSwipeColor(1, .82, .15, .55)
assert(garrote.Cooldown.swipe[4] == 0)
garrote.spell = secret; combat = true
feature:Update({ [703] = { count = 4, estimated = true }, [1943] = { count = 5, estimated = false } }, 5)
assert(gLabel.text == '4/5' and rLabel.text == '5/5', 'Public cached identity was lost during restricted combat')
garrote.spell = 12345; garrote:SetCooldownID(99)
assert(not gLabel.parent.shown and garrote.Cooldown.text.points[1][1] == 'CENTER' and garrote.Cooldown.swipe[4] == .55,
	'Recycled icon retained bleed labels, moved native text or hidden aura swipe')
Drain()
combat = false; garrote.spell = 703; garrote:SetCooldownID(1); Drain()
assert(gLabel.parent.shown and garrote.Cooldown.text.points[1][1] == 'TOP')
rupture.Cooldown.text.forbidden = true
feature:Update({ [703] = { count = 4 }, [1943] = { count = 4 } }, 5)
feature:Disable()
assert(not gLabel.parent.shown and not rLabel.parent.shown and garrote.Cooldown.text.points[1][1] == 'CENTER',
	'Disabling failed to restore styling or touched a forbidden countdown')
-- A specialization rebuild can acquire the frame before it has its final
-- identity/countdown region. No coverage total needs to change afterward.
local late = Item(12345, 81)
late.Cooldown.text = nil; items = { garrote, late }
feature:Update(counts, 5)
late.spell = 1943; late:SetCooldownID(82); Drain()
local lateLabel
for _, frame in ipairs(frames) do if frame.parent == late then lateLabel = frame.label end end
assert(lateLabel and lateLabel.text == '3/5' and lateLabel.parent.shown,
	'Respec/lazy Rupture frame needs a reload to gain its coverage label')
local timerText = Object(late.Cooldown); timerText:SetPoint('CENTER', late.Cooldown, 'CENTER', 0, 0)
late.Cooldown.text = timerText; late:SetCooldownID(82); Drain()
assert(timerText.points[1][1] == 'TOP', 'Late-created Rupture countdown was never top-aligned')
feature:Disable(); assert(timerText.points[1][1] == 'CENTER' and not lateLabel.parent.shown)
print('PASS bleed CDM presentation: independent predicted counts, green/red labels, top native timer, hidden aura/retained cooldown sweeps, private pooling, native layout repair and restoration')
