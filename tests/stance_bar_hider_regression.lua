local root = (arg[1] or '.') .. '/'
local combat, parentWrites, objects = false, 0, {}
local function Frame(parent)
	local frame = { parent = parent, shown = true, events = {} }; objects[#objects + 1] = frame
	function frame:GetParent() return self.parent end
	function frame:SetParent(value) assert(not combat, 'Reparented secure stance bar in combat'); parentWrites = parentWrites + 1; self.parent = value end
	function frame:Show() self.shown = true end
	function frame:Hide() self.shown = false end
	function frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function frame:RegisterEvent(event) self.events[event] = true end
	function frame:UnregisterAllEvents() self.events = {} end
	function frame:SetScript(_, fn) self.callback = fn end
	function frame:SetAttribute() error('Changed secure stance attributes') end
	return frame
end
local parent = Frame()
local bar = Frame(parent)
local ns = { Features = {} }
local editCallbacks = {}
local env = setmetatable({ UIParent = parent, StanceBar = bar,
	EventRegistry = {
		RegisterCallback = function(_, event, fn) editCallbacks[event] = fn end,
		UnregisterCallback = function(_, event) editCallbacks[event] = nil end,
	},
	InCombatLockdown = function() return combat end,
	CreateFrame = function(_, _, owner) assert(not combat); return Frame(owner) end,
	hooksecurefunc = function() error('Installed stance/action-button hooks') end,
	RegisterStateDriver = function() error('Replaced native visibility driver') end,
}, { __index = _G }); env._G = env
local loader = assert(loadfile(root .. 'Modules/ActionBars/StanceBarHider.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature, driver = ns.Features.StanceBarHider, objects[#objects]
feature:Disable(); assert(parentWrites == 0 and next(driver.events) == nil)
feature:Enable(); local count = #objects
assert(not bar:IsVisible() and bar.parent ~= parent and parentWrites == 1)
bar:Show(); assert(not bar:IsVisible(), 'Native Update/Show exposed the disabled stance bar')
feature:Enable(); assert(parentWrites == 1 and #objects == count)
bar:SetParent(parent); editCallbacks['EditMode.Exit']()
assert(not bar:IsVisible(), 'Native Edit Mode reparenting exposed the disabled bar')
local before = parentWrites
combat = true; feature:Disable(); assert(not bar:IsVisible() and parentWrites == before and next(editCallbacks) == nil)
combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED')
assert(bar.parent == parent and bar:IsVisible() and next(driver.events) == nil)
combat = true; feature:Enable(); assert(bar.parent == parent)
combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); assert(not bar:IsVisible())
local foreignParent = Frame(); bar:SetParent(foreignParent)
feature:Disable(); assert(bar.parent == foreignParent, 'Disable overwrote another owner parent')
env.StanceBar = nil; feature:Enable(); assert(next(driver.events))
env.StanceBar = bar; driver.callback(driver, 'ADDON_LOADED'); assert(not bar:IsVisible())
feature:Disable(); assert(bar.parent == foreignParent)
print('PASS stance bar: disabled no-op, hidden-parent visibility/click coverage, native Show persistence, combat deferral, late attachment and original/foreign parent restoration without button hooks/drivers')
