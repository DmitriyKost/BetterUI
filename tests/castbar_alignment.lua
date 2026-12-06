-- Run from the repository with Lua 5.1. Mocks do not validate WoW taint/rendering.
local file = assert(io.open('Modules/UnitFrames/UnitFrames.lua'))
local source = file:read('*a'); file:close()
local function section(first, following)
	local start = assert(source:find(first, 1, true))
	local finish = assert(source:find(following, start + #first, true))
	return source:sub(start, finish - 1)
end
local function close(a, b) assert(math.abs(a - b) < 0.000001, ('%s ~= %s'):format(a, b)) end
for _, scales in ipairs({ { 1, 1 }, { 0.7, 0.84 }, { 1.4, 1.12 } }) do
	local rootScale, barScale = unpack(scales)
	local root, holder = {}, {}
	function root:GetEffectiveScale() return rootScale end
	local secret = { secret = true }
	local bar = { width = 150, points = { { 'TOPLEFT', root, 'BOTTOMLEFT', 43, -46 } }, writes = 0 }
	function bar:GetParent() return root end
	function bar:GetPoint() return secret, secret, secret, secret, secret end
	function bar:GetEffectiveScale() return barScale end
	function bar:IsProtected() return self.protected or false end
	function bar:IsAnchoringRestricted() return self.restricted or false end
	function bar:ClearAllPoints() self.points = {}; self.writes = self.writes + 1 end
	function bar:SetWidth(width) self.width = width; self.writes = self.writes + 1 end
	function bar:SetHeight(height) self.height = height end
	local icon = { Hide = function() end, GetWidth = function() error('Icon width is restricted') end }
	function icon:SetSize(width, height) self.width, self.height = width, height end
	local hidden = { Hide = function() end }
	local state = { active = true, nativeWidth = 150, nativeHeight = 10, icon = icon, background = hidden, text = hidden, edges = {} }
	local combat = false
	local env = setmetatable({
		Feature = { _enabled = true }, legacyStates = { [root] = { holder = holder, width = 186 } },
		castBarStates = { [bar] = state }, TARGET_FOCUS_ICON_SIZE = 24,
		TARGET_FOCUS_CAST_HEIGHT = 18, TARGET_FOCUS_CAST_GAP = 8,
	}, { __index = _G })
	env._G = env; env.TargetFrame, env.FocusFrame = root, {}
	env.InCombatLockdown = function() return combat end
	env.issecretvalue = function(value) return type(value) == 'table' and value.secret end
	env.Scrub = function(value) if env.issecretvalue(value) then return nil end; return value end
	local loader = assert(loadstring(section('local function PublicAnchor(', 'local function StyleUnitFrameCastBar(')
		.. section('local function RestoreCastBars()', 'local function RefreshLegacyHealthColor(')
		.. '\nreturn AlignTargetCastBar, RestoreCastBars, PublicAnchor'))
	setfenv(loader, env); local align, restore, publicAnchor = loader()
	function bar:SetPoint(...)
		self.points[#self.points + 1] = { ... }; self.writes = self.writes + 1
		assert(self.writes < 100, 'Anchor recursion')
		if state.active and not state.settingAlignment then align(self, state, publicAnchor(...)) end
	end
	local function check()
		local point = bar.points[1]
		assert(point[2] == holder and point[3] == 'BOTTOMLEFT', 'Cast does not sit below the reskinned frame')
		close((bar.width + 28) * barScale, 186 * rootScale)
		close((point[4] - 28) * barScale, 0)
		close((point[5] + 3) * barScale, -8 * rootScale)
	end
	align(bar, state); check()
	-- Native aura/ToT repositioning must not reclaim the row.
	bar:ClearAllPoints(); bar:SetPoint('TOPLEFT', root, 'BOTTOMLEFT', 43, -46); check()
	combat, bar.protected = true, true
	local writes = bar.writes; align(bar, state)
	assert(bar.writes == writes and env.Feature._pendingApply, 'Protected combat movement')
	combat, bar.protected, bar.restricted = false, false, true
	writes = bar.writes; align(bar, state); assert(bar.writes == writes, 'Restricted anchoring changed')
	bar.restricted = false
	local styleStart = assert(source:find('local function StyleUnitFrameCastBar(', 1, true))
	local sizeStart = assert(source:find('\tlocal pixel = GetPixelSize(bar)', styleStart, true))
	local sizeEnd = assert(source:find('\tstate.settingSize = false', sizeStart, true))
	env.bar, env.state = bar, state; env.GetPixelSize = function() return 0.5 end
	local sizing = assert(loadstring(source:sub(sizeStart, sizeEnd - 1))); setfenv(sizing, env); sizing()
	assert(bar.height == 18 and icon.width == 24, 'Bar/icon sizes are coupled')
	state.active = false; restore()
	assert(bar.width == 150 and bar.points[1][4] == 43 and bar.points[1][5] == -46, 'Native geometry not restored')
end
print('PASS: fixed under-frame cast row, icon-inclusive scaled width, native reanchor, secret getters, combat guard and restore')
