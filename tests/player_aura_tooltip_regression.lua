-- lua tests/player_aura_tooltip_regression.lua .
local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/Auras/PlayerAuraTooltip.lua')); local source = file:read('*a'); file:close()
local secret = {}
local globalSecret, slotSecret, spellID = false, false, 57723
local queries, secrecyCalls, hooks = 0, 0, 0
local tooltip = { lines = {} }
function tooltip:AddDoubleLine(left, right) self.lines[#self.lines + 1] = { left, right } end
function tooltip:GetPrimaryTooltipData() return self.data end
function tooltip:Show() self.layoutLines = #self.lines end
local names = { 'SetUnitAura', 'SetUnitBuff', 'SetUnitDebuff', 'SetUnitAuraByAuraInstanceID',
	'SetUnitBuffByAuraInstanceID', 'SetUnitDebuffByAuraInstanceID' }
for _, name in ipairs(names) do tooltip[name] = function(self) self.lines = {} end end
local indexedFilter
local function Query() queries = queries + 1; return { spellId = spellID } end
local ns = { Features = { PlayerAuraBlacklist = { GetSecrecyStatus = function(_, id)
	assert(id == 57723); secrecyCalls = secrecyCalls + 1; return 'never'
end } } }
local env = setmetatable({ GameTooltip = tooltip, issecretvalue = function(value) return value == secret end,
	issecrettable = function(value) return value.secretTable == true end,
	Enum = { TooltipDataType = { UnitAura = 7, Spell = 1, Item = 0 } },
	C_Secrets = { ShouldAurasBeSecret = function() return globalSecret end,
		ShouldUnitAuraIndexBeSecret = function(_, _, filter) indexedFilter = filter; return slotSecret end,
		ShouldUnitAuraInstanceBeSecret = function() return slotSecret end },
	C_UnitAuras = { GetAuraDataByIndex = Query, GetAuraDataByAuraInstanceID = Query },
	hooksecurefunc = function(object, method, fn)
		hooks = hooks + 1
		local native = object[method]
		object[method] = function(self, ...) native(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(source)); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.PlayerAuraTooltip
feature:Enable(); feature:Enable(); assert(hooks == 6, 'Repeated enable stacked tooltip hooks')
tooltip:SetUnitDebuff('player', 1)
assert(indexedFilter == 'HARMFUL' and queries == 1)
assert(tooltip.lines[1][2] == '57723' and tooltip.lines[2][2] == 'NeverSecret')
assert(tooltip.layoutLines == 2, 'Appended tooltip lines were not included in layout')
tooltip:SetUnitBuff('player', 1); assert(indexedFilter == 'HELPFUL')
tooltip:SetUnitAuraByAuraInstanceID('player', 100)
assert(tooltip.lines[1][2] == '57723')
local before = queries
for _, restricted in ipairs({ true, secret }) do
	globalSecret = restricted
	tooltip:SetUnitAura('player', 1)
	assert(queries == before and tooltip.lines[2][2] == 'Unknown', 'Global lockdown still queried aura data')
end
globalSecret = false
for _, restricted in ipairs({ true, secret }) do
	slotSecret = restricted
	tooltip:SetUnitDebuffByAuraInstanceID('player', 100)
	assert(queries == before and tooltip.lines[2][2] == 'Unknown', 'Restricted instance still queried aura data')
end
slotSecret = false
tooltip:SetUnitAura('player', secret)
tooltip:SetUnitAura('player', 1, secret)
tooltip:SetUnitAura(secret, 1)
tooltip:SetUnitAura('target', 1)
assert(queries == before and #tooltip.lines == 0, 'Secret arguments or other units were processed')
local classifications = secrecyCalls
spellID = secret
tooltip:SetUnitAura('player', 1)
assert(secrecyCalls == classifications and tooltip.lines[2][2] == 'Unknown', 'Secret spell ID was classified/formatted')
spellID = 57723
-- Native metadata can be public while new addon-side aura queries are blocked.
globalSecret = true
tooltip.data = { type = 7, id = 57723 }
before = queries
tooltip:SetUnitAuraByAuraInstanceID('player', 100)
assert(tooltip.lines[1][2] == '57723' and tooltip.lines[2][2] == 'NeverSecret',
	'Public native aura tooltip ID was discarded during global lockdown')
assert(queries == before and tooltip.layoutLines == 2, 'Native metadata required another query or missed resizing')
tooltip:SetUnitAuraByAuraInstanceID('player', 100)
assert(#tooltip.lines == 2, 'Repeated native tooltip rebuild duplicated detail rows')
tooltip:SetUnitAura('target', 1)
assert(#tooltip.lines == 0, 'Public metadata leaked details onto another unit tooltip')
globalSecret = false
for _, data in ipairs({ { type = 7, id = secret }, { secretTable = true }, { type = secret, id = 57723 } }) do
	tooltip.data = data
	tooltip:SetUnitAuraByAuraInstanceID('player', 100)
	assert(queries == before and tooltip.lines[2][2] == 'Unknown', 'Secret tooltip metadata was queried around')
end
tooltip.data = nil
env.C_Secrets.ShouldAurasBeSecret = nil
before = queries
tooltip:SetUnitAura('player', 1)
assert(queries == before, 'Missing restriction predicate allowed aura access')
feature:Disable()
tooltip:SetUnitAura('player', 1)
assert(#tooltip.lines == 0 and queries == before, 'Disabled tooltip option still modified native tooltips')
print('PASS aura tooltip: independent lifecycle, ID/base secrecy, indexed/instance paths, global/slot secrecy gates, secret arguments, disable, no duplicate lines')
