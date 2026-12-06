local root = (arg[1] or '.') .. '/'
local objects, combat, spec, range, queries = {}, false, 260, true, 0
local target, hostile, dead = true, true, false
local secretTrue, secretFalse = {}, {}
local function Object()
	local o = { scripts = {}, events = {} }; objects[#objects + 1] = o
	function o:SetPoint(...) self.point = { ... } end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetFrameStrata() end
	function o:SetFrameLevel() end
	function o:EnableMouse(value) self.mouse = value end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetVertexColorFromBoolean(predicate, yes, no)
		if predicate == secretTrue then predicate = true elseif predicate == secretFalse then predicate = false end
		self.tint = predicate and yes or no -- Native renderer boundary only.
	end
	function o:CreateTexture() return Object() end
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:RegisterEvent(key) self.events[key] = true end
	function o:RegisterUnitEvent(key, unit) assert(unit == 'target'); self.events[key] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetShown(value) self.shown = value end
	function o:Hide() self.shown = false end
	return o
end
local ns = { Features = {} }
local env = setmetatable({
	UIParent = { GetEffectiveScale = function() return .6 end },
	PixelUtil = { GetPixelToUIUnitFactor = function() return .3 end },
	CreateFrame = function() return Object() end,
	CreateColor = function(...) return { ... } end,
	issecretvalue = function(value) return value == secretTrue or value == secretFalse end,
	GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec end,
	InCombatLockdown = function() return combat end,
	UnitExists = function() return target end, UnitCanAttack = function() return hostile end,
	UnitIsDeadOrGhost = function() return dead end,
	C_SpellBook = { IsSpellKnownOrInSpellBook = function(id) return id == 193315 or id == 100780 end },
	C_Spell = {
		GetOverrideSpell = function(id) return id end,
		IsSpellInRange = function(id, unit)
			assert(id == 193315 or id == 100780); assert(unit == 'target')
			queries = queries + 1; return range
		end,
		EnableSpellRangeCheck = function() error('Changed shared native range registration') end,
	},
}, { __index = _G })
local loader = assert(loadfile(root .. 'Modules/Combat/CenterCross.lua')); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.CenterCross
feature:Disable(); assert(#objects == 0, 'Disabled startup allocated the cross')
feature:Enable()
local frame, horizontal, vertical = unpack(objects)
assert(#objects == 3 and frame.mouse == false and frame.width == 8 and horizontal.height == 1 and vertical.width == 1)
assert(not frame.shown and not frame.scripts.OnUpdate and queries == 0, 'Out-of-combat cross is visible or polling')
-- Combat event may precede the lockdown flag becoming true.
frame.scripts.OnEvent(frame, 'PLAYER_REGEN_DISABLED')
assert(frame.shown and frame.scripts.OnUpdate and horizontal.tint[1] == 1)
combat = true
local before = queries
for _ = 1, 9 do frame.scripts.OnUpdate(frame, .01) end
assert(queries == before, 'Range work runs every rendered frame')
frame.scripts.OnUpdate(frame, .02); assert(queries == before + 1)
range = false; frame.scripts.OnUpdate(frame, .1)
assert(horizontal.tint[1] == 179 / 255 and vertical.tint[2] == 46 / 255, 'Public false was lost or palette differs')
range = nil; frame.scripts.OnUpdate(frame, .1); assert(horizontal.tint[1] == 1, 'Invalid range is not white')
range = secretFalse; frame.scripts.OnUpdate(frame, .1); assert(horizontal.tint[1] == 179 / 255)
range = secretTrue; frame.scripts.OnUpdate(frame, .1); assert(horizontal.tint[1] == 1)
target = false; frame.scripts.OnEvent(frame, 'PLAYER_TARGET_CHANGED')
assert(frame.shown and not frame.scripts.OnUpdate and horizontal.tint[1] == 1)
target, hostile = true, false; frame.scripts.OnEvent(frame, 'PLAYER_TARGET_CHANGED')
assert(not frame.scripts.OnUpdate)
hostile, dead = true, true; frame.scripts.OnEvent(frame, 'UNIT_FLAGS', 'target'); assert(not frame.scripts.OnUpdate)
dead, spec = false, 270; frame.scripts.OnEvent(frame, 'PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(frame.shown and not frame.scripts.OnUpdate, 'Mistweaver uses melee feedback')
spec, range = 269, false; frame.scripts.OnEvent(frame, 'PLAYER_SPECIALIZATION_CHANGED', 'player')
assert(frame.scripts.OnUpdate and horizontal.tint[1] == 179 / 255)
frame.scripts.OnEvent(frame, 'PLAYER_REGEN_ENABLED')
assert(not frame.shown and not frame.scripts.OnUpdate, 'Combat exit failed while lockdown flag lagged')
combat = false; feature:Enable(); assert(#objects == 3)
feature:Disable(); assert(not frame.shown and not next(frame.events) and not frame.scripts.OnUpdate)
print('PASS center cross: lazy/reused click-through geometry, combat-only visibility, bounded targeted melee checks, secret/native colors, nil/target/spec isolation and disable cleanup')
