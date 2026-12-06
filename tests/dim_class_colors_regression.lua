local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local a = assert(source:find(first, 1, true)); return source:sub(a, assert(source:find(last, a + #first, true)) - 1)
end
local secret = setmetatable({}, { __mul = function() error('Secret RGB arithmetic') end,
	__lt = function() error('Secret RGB comparison') end, __le = function() error('Secret RGB comparison') end })
local classColor, nativeClass = { r = .8, g = .6, b = .2 }, 'ROGUE'
local npcs, platy, bbp, editing = {}, { .16, .07, .42 }, { .2, .3, .4 }, false
local npcCalls, bbpCalls, writes, hooks = 0, 0, 0, 0
local db, feature = {}, { _enabled = true }
local ns = { DB = db, PlatynatorColors = { GetBaseColor = function() npcCalls = npcCalls + 1; if platy then return unpack(platy) end end } }
local env
env = setmetatable({ NS = ns, Feature = feature, BetterUIDB = db,
	UnitIsPlayer = function(unit) return not npcs[unit] end, UnitClassBase = function() return nativeClass end,
	C_ClassColor = { GetClassColor = function(token) assert(token == nativeClass); return classColor end },
	RAID_CLASS_COLORS = { ROGUE = classColor }, issecretvalue = function(value) return value == secret end,
	GetBetterBlizzBaseColor = function() bbpCalls = bbpCalls + 1; if bbp then return unpack(bbp) end end,
	UnitSelectionColor = function() return .4, .5, .6 end,
	IsEditModeActive = function() return editing end,
	CompactUnitFrame_GetOptionUseClassColors = function(frame) return frame.classColors end,
	hooksecurefunc = function(object, method, fn)
		if type(object) == 'string' then fn, method, object = method, object, env end
		hooks = hooks + 1; local old = object[method]; object[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local load = assert(loadstring(Part('local function GetClassColor(', 'local function GetBetterBlizzBaseColor(')
	.. Part('local function ApplyHealthColor(', 'local function ApplyTextVisibility(')
	.. Part('local function RestoreCompactClassDim(', 'local function StyleCompactFrames(')
	.. Part('local function InstallHooks()', 'function Feature:Refresh()')
	.. '\nreturn ApplyHealthColor, ApplyCompactClassDim, RestoreCompactClassDim, StyleCompactFrame, InstallHooks'))
setfenv(load, env); local apply, compact, restore, style, install = load()
local output = { SetStatusBarColor = function(self, r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a or 1 end }
local function Color(r, g, b, a) assert(output.r == r and output.g == g and output.b == b and output.a == (a or 1)) end
for _, unit in ipairs({ 'player', 'pet', 'target', 'focus', 'party1' }) do apply({ unit = unit }, output); Color(.8,.6,.2) end
db.unitFramesDimClassColors = true
for _, unit in ipairs({ 'player', 'target', 'focus', 'targettarget', 'focustarget', 'party1', 'party4' }) do apply({ unit = unit }, output); Color(.52,.39,.13) end
env.PetFrameHealthBar = { unit = 'pet' }; npcs.pet = true
apply(env.PetFrameHealthBar, output); Color(.52,.39,.13)
assert(npcCalls == 0 and bbpCalls == 0 and classColor.r == .8 and env.RAID_CLASS_COLORS.ROGUE.g == .6, 'Class resolution order or global tables were changed')
for _, unit in ipairs({ 'raid1', 'arena1', 'boss1' }) do apply({ unit = unit }, output); Color(.8,.6,.2) end
for _, unit in ipairs({ 'target', 'focus', 'targettarget', 'focustarget', 'party1' }) do npcs[unit] = true; apply({ unit = unit }, output); Color(unpack(platy)) end
assert(bbpCalls == 0, 'NPC inheritance priority changed')
platy = nil; apply({ unit = 'focus' }, output); Color(unpack(bbp))
bbp = nil
for _, unit in ipairs({ 'target', 'focus', 'targettarget', 'focustarget', 'party1' }) do apply({ unit = unit }, output); Color(.4*.65,.5*.65,.6*.65) end
db.unitFramesDimClassColors=false; apply({unit='focus'},output); Color(.4,.5,.6)
db.unitFramesDimClassColors=true
env.UnitSelectionColor=function() return secret,secret,secret,secret end
apply({unit='focus'},output); Color(secret,secret,secret,secret)
env.UnitSelectionColor=function() return .4,.5,.6 end
npcs = {}; classColor = { r = secret, g = secret, b = secret }; nativeClass = secret
apply({ unit = 'target' }, output); Color(secret,secret,secret)
db.unitFramesDimClassColors = false; apply({ unit = 'target' }, output); Color(secret,secret,secret)
classColor, nativeClass = { r = .8, g = .6, b = .2 }, 'ROGUE'
local function Texture()
	local t = { r = .8, g = .6, b = .2, a = .7 }
	function t:GetVertexColor() return self.r, self.g, self.b, self.a end
	function t:SetVertexColor(r,g,b,a) writes = writes + 1; self.r,self.g,self.b,self.a = r,g,b,a end
	function t:SetTexture() end; function t:SetTexCoord() end
	return t
end
local texture, powerTexture = Texture(), Texture()
local frame = { unit = 'party1', displayedUnit = 'party1', classColors = true, optionTable = {}, nameToken = 'CompactPartyFrameMember1' }
function frame:GetName() return self.nameToken end
frame.healthBar = { GetStatusBarTexture = function() return texture end,
	SetStatusBarColor = function(_, r,g,b) texture.r,texture.g,texture.b = r,g,b end }
frame.powerBar = { GetStatusBarTexture = function() return powerTexture end }
local state = { edges = {}, background = { Show = function() end }, powerBackground = { Show = function() end } }
local states = { [frame] = state }; env.compactStates = states
for _, name in ipairs({ 'UpdatePartyPlayerFrameVisibility', 'HideNativeRegion', 'StyleCompactAbsorbs', 'UpdateCompactPartyText', 'LayoutCompactBorder', 'StyleUnitFrameCastBar' }) do env[name] = function() end end
env.IsSupportedCompactFrame = function() return true end; env.InCombatLockdown = function() return false end
env.CompactUnitFrame_UpdateHealthColor = function(frame)
	if env.skipNativeHealthSetter then return end
	local r,g,b = frame.nativeR or .8, frame.nativeG or .6, frame.nativeB or .2
	-- Like native code, an unchanged color need not call SetStatusBarColor.
	if r ~= texture.r or g ~= texture.g or b ~= texture.b then frame.healthBar:SetStatusBarColor(r,g,b) end
end
install(); style(frame); assert(hooks == 0 and texture.r == .8, 'Default-disabled party dimming added hooks or changed color')
db.unitFramesDimClassColors = true; style(frame)
install()
assert(hooks == 1 and texture.r == .52 and texture.a == .7 and powerTexture.r == .8)
local before = writes; style(frame); compact(frame,state)
assert(hooks == 1 and writes == before and texture.r == .52, 'Repeated styling compounded dimming or duplicated native-color hook')
env.CompactUnitFrame_UpdateHealthColor(frame); assert(texture.r == .52 and texture.g == .39 and texture.a == .7)
frame.nativeR,frame.nativeG,frame.nativeB = .800000011920929, .600000023841858, .200000002980232
env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r == frame.nativeR * .65 and texture.g == frame.nativeG * .65, 'Native float-rounded class colors were not recognized')
frame.nativeR,frame.nativeG,frame.nativeB = .5,.5,.5; env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r == .5*.65 and texture.g == .5*.65 and state.dimApplied, 'Native disconnected/threat gray did not retain its hue under dimming')
frame.nativeR,frame.nativeG,frame.nativeB = .8,.6,.2
frame.optionTable.healthBarColorOverride = classColor; env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r == .52, 'An explicit native color override was not dimmed after native selection')
frame.optionTable.healthBarColorOverride = nil; frame.classColors = false; env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r == .52, 'Native reaction/custom mode was not dimmed')
frame.classColors = true; texture.r,texture.g,texture.b = secret,secret,secret; compact(frame,state,true)
assert(texture.r == secret and not state.dimApplied, 'Restricted native RGB did not remain native')
env.CompactUnitFrame_UpdateHealthColor(frame)
db.unitFramesDimClassColors = false; style(frame); assert(texture.r == .8 and texture.a == .7 and not state.dimApplied)
db.unitFramesDimClassColors = true; style(frame); feature._enabled = false; compact(frame,state)
assert(texture.r == .8 and texture.a == .7, 'Disable failed to restore native fill/alpha')
feature._enabled = true
for _, name in ipairs({ 'CompactRaidGroup1Member1', 'CompactRaidFrame1' }) do
	frame.nameToken = name; compact(frame,state); assert(texture.r == .52 and state.dimApplied, 'Raid native health tint is outside dimming scope')
end
for _, name in ipairs({ 'CompactArenaFrameMember1', 'CompactPartyFramePet1' }) do
	frame.nameToken = name; compact(frame,state); assert(texture.r == .8 and not state.dimApplied)
end
frame.nameToken = 'CompactPartyFrameMember1'; compact(frame,state); editing = true; compact(frame,state)
assert(texture.r == .8 and not state.dimApplied, 'Edit Mode retained native-party tint')
editing = false; compact(frame,state); local old = texture; texture = Texture(); compact(frame,state)
assert(old.r == .8 and texture.r == .52, 'Replaced native fill retained a dim tint')
restore(state); assert(texture.r == .8 and texture.a == .7)
classColor = { r = 1, g = 1, b = 1 }; frame.nativeR,frame.nativeG,frame.nativeB = 1,1,1
env.CompactUnitFrame_UpdateHealthColor(frame); assert(texture.r == .65 and state.dimApplied)
frame.nativeR,frame.nativeG,frame.nativeB = .65,.65,.65
frame.optionTable.healthBarColorOverride = { r = .65, g = .65, b = .65 }
env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r == .65*.65 and state.dimApplied, 'Native no-setter transition to custom gray retained stale Priest dim state')
db.unitFramesDimClassColors = false; style(frame); assert(texture.r == .65, 'Disabling dimming overwrote native custom gray')
db.unitFramesDimClassColors=true; npcs.party1=true; frame.classColors=false
frame.nativeR,frame.nativeG,frame.nativeB=.4,.5,.6
env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r==.4*.65 and texture.g==.5*.65 and texture.a==.7, 'Native compact-party NPC fallback was not dimmed independently of class mode')
local npcWrites=writes; style(frame); assert(writes==npcWrites, 'NPC fallback styling compounded native dimming')
db.unitFramesDimClassColors=false; style(frame); assert(texture.r==.4 and texture.a==.7, 'Native NPC fallback did not restore')
db.unitFramesDimClassColors=true; style(frame)
local noOpWrites=writes
env.skipNativeHealthSetter=true
for _=1,20 do env.CompactUnitFrame_UpdateHealthColor(frame) end
assert(writes==noOpWrites and texture.r==.4*.65 and state.dimR==.4, 'Native no-setter updates compounded the current fill tint')
-- Native texture getters round to float; treat our own tint as already applied.
texture.r,texture.g,texture.b=.260000005,.324999988,.390000015
env.CompactUnitFrame_UpdateHealthColor(frame)
assert(writes==noOpWrites and state.dimR==.4, 'Float rounding made the no-setter path compound tint')
db.unitFramesDimClassColors=false; style(frame); assert(texture.r==.4 and texture.a==.7)
env.skipNativeHealthSetter=false
db.unitFramesDimClassColors=true; frame.unit=secret; frame.classColors=secret
frame.optionTable=secret; frame.nativeR,frame.nativeG,frame.nativeB=.2,.4,.6
env.CompactUnitFrame_GetOptionUseClassColors=function() error('Addon entered native class-color option logic') end
env.CompactUnitFrame_UpdateHealthColor(frame)
assert(texture.r==.2*.65 and texture.g==.4*.65 and texture.a==.7, 'Private unit/class-mode metadata blocked a readable finished native color')
print('PASS native health dimming: legacy class/pet/ToT, inherited NPC untouched, party/raid native class/custom/reaction hues, private metadata/RGB isolation, no-setter float stability and restoration')
