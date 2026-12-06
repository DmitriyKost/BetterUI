-- lua tests/utility_style_regression.lua .
local root = (arg[1] or '.') .. '/'
local f = assert(io.open(root .. 'Modules/Cooldowns/CooldownManager.lua'))
local source = f:read('*a'); f:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function Object(parent)
	local obj = { parent = parent, shown = false, level = 10 }
	setmetatable(obj, { __index = function(_, key)
		if key:match('^Set') or key:match('^Clear') or key:match('^Hook') then return function() end end
	end })
	function obj:GetFrameLevel() return self.level end
	function obj:SetFrameLevel(level) self.level = level end
	function obj:CreateTexture() return Object(self) end
	function obj:CreateFontString() return Object(self) end
	function obj:SetFontObject(font) self.font = font end
	function obj:SetTextHeight() error('Utility text must not stretch rendered glyphs') end
	function obj:SetCountdownFont(font) self.countdownFont = font end
	function obj:SetAllPoints(parent) self.allPoints = parent end
	function obj:SetAtlas(atlas) self.atlas = atlas end
	function obj:SetPoint(...) self.point = { ... } end
	function obj:SetSwipeTexture(texture) self.swipeTexture = texture end
	function obj:SetSwipeColor(...) self.swipeColor = { ... } end
	function obj:SetCooldown(...) self.cooldown = { ... } end
	function obj:SetText(text) self.text = text end
	function obj:SetTexture(texture) self.texture = texture end
	function obj:SetDesaturated(value) self.desaturated = value end
	function obj:Show() self.shown = true end
	function obj:Hide() self.shown = false end
	function obj:GetCountdownFontString() return self.textRegion end
	return obj
end
local countdownFont, chargeFont = { GetFont = function() return 'font', 12, 'OUTLINE' end },
	{ GetFont = function() return 'font', 10, '' end }
local now, auras, visible, active = 1000, {}, false, false
local scheduled, charges, tickerStarts = {}, nil, 0
local env = setmetatable({
	NS = {},
	GeneralUtility = { _enabled = true },
	BloodlustTrackerEnabled = function() return true end,
	BattleResTrackerEnabled = function() return true end,
	GetUtilityIconSize = function() return 40 end,
	GetSpellTexture = function(id) return id end,
	IsSecret = function(value) return type(value) == 'table' and value.secret == true end,
	GetTime = function() return now end,
	GetBattleResContext = function() return visible, active end,
	EnsureBattleResTicker = function() tickerStarts = tickerStarts + 1 end,
	StopBattleResTicker = function() end,
	UpdateUtilityPreviews = function() end,
	ConfigureTrackerFont = function() end,
	ConfigureTrackerCooldown = function() end,
	AddCooldownManagerIconArt = function(_, _, overlay) assert(not overlay, 'Buff-icon trim leaked into utility art') end,
	CreateFrame = function(kind, _, parent)
		local obj = Object(parent)
		if kind == 'Cooldown' then obj.textRegion = Object(obj) end
		return obj
	end,
	GameFontHighlightOutline = countdownFont, NumberFontNormalSmall = chargeFont,
	C_Timer = { After = function(delay, fn) scheduled[#scheduled + 1] = { delay = delay, fn = fn } end },
	C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return auras[id] end },
	C_Spell = { GetSpellCharges = function() return charges end },
	BLOODLUST_DEFAULT_SIZE = 40, BLOODLUST_READY_SPELL_ID = 2825, BLOODLUST_BUFF_DURATION = 40,
	BLOODLUST_LOCKOUT_AURA_IDS = { 57723 }, BLOODLUST_BUFF_AURA_IDS = { [2825] = true },
	BATTLE_RES_DEFAULT_SIZE = 40, BATTLE_RES_SPELL_ID = 20484, CDM_SWIPE_TEXTURE = 'native-swipe',
}, { __index = _G }); env._G = env
local code = 'local bloodlustTracker, battleResTracker\n'
	.. Section('local function AddUtilityIconArt(', 'local function GetUtilityIconSize(')
	.. Section('local function CreateBloodlustTracker(', 'local function CreateBattleResTracker(')
	.. Section('local function CreateBattleResTracker(', 'local RefreshBattleResTracker')
	.. Section('RefreshBattleResTracker = function()', 'local function RefreshGeneralUtility(')
	.. '\nreturn AttachBloodlustTracker, AttachBattleResTracker, StyleUtilityIcon, function() return bloodlustTracker, battleResTracker end'
local loader = assert(loadstring(code)); setfenv(loader, env)
local lust, bres, style, states = loader()
local anchor = Object()
lust(anchor)
local bl = states()
assert(bl.host.shown and not bl.icon.desaturated and bl.cooldown.cooldown[2] == 0, 'Ready Bloodlust state changed')
assert(bl.utilityOverlay.atlas == 'UI-HUD-CoolDownManager-IconOverlay')
assert(bl.cooldown.allPoints == bl.host and bl.cooldown.swipeTexture == 'native-swipe')
assert(bl.cooldown.countdownFont == 'GameFontHighlightOutline', 'Utility countdown bypasses native font selection')
auras[2825] = { icon = 999, duration = 40, expirationTime = 1030, timeMod = 1 }
lust(anchor)
assert(bl.icon.texture == 999 and not bl.icon.desaturated and bl.cooldown.swipeColor[1] == 1
	and bl.cooldown.cooldown[2] == 40, 'Active Bloodlust buff/gold swipe changed')
auras[2825] = nil
auras[57723] = { icon = 888, duration = 600, expirationTime = 1590 }
lust(anchor)
assert(not bl.icon.desaturated and bl.cooldown.cooldown[1] == 990 and bl.cooldown.cooldown[2] == 40,
	'Drum fallback lost its active 40-second window')
assert(#scheduled == 1, 'Drum fallback timer was lost or duplicated')
now = 1031
scheduled[1].fn()
assert(bl.icon.desaturated and bl.cooldown.cooldown[2] == 600 and bl.cooldown.swipeColor[1] == 0,
	'Bloodlust lockout did not retain gray icon/dark swipe')
auras[57723] = nil
lust(anchor)
assert(not bl.icon.desaturated and bl.cooldown.cooldown[2] == 0)
bres(anchor)
local _, cr = states()
assert(not cr.host.shown and tickerStarts == 0, 'Combat resurrection became visible outside eligible content')
visible, active = true, true
charges = { currentCharges = 1, maxCharges = 2, cooldownStartTime = 1000, cooldownDuration = 600, chargeModRate = 1 }
bres(anchor)
assert(cr.host.shown and cr.count.text == 1 and not cr.icon.desaturated and cr.cooldown.cooldown[2] == 600)
assert(cr.count.font == countdownFont and cr.count.parent.level > cr.cooldown.level,
	'CR charge text font/layer does not match utility template')
charges.currentCharges = 0
bres(anchor)
assert(cr.icon.desaturated and cr.count.text == 0)
visible = false
bres(anchor)
assert(not cr.host.shown, 'CR remained visible after leaving group content')
style(bl, 30)
assert(bl.cooldown.countdownFont == 'GameFontHighlightOutline' and bl.utilityOverlay.point[4] == 6 and bl.utilityOverlay.point[5] == -5)
print('PASS General Utility: native template art/fonts, icon-sized swipes, charge layering, Bloodlust buff/drums/lockout/ready states, CR group visibility and charges')
