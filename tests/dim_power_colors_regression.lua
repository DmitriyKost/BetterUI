local root = (arg[1] or '.') .. '/'
local f = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = f:read('*a'); f:close()
local function Part(first,last)
	local a=assert(source:find(first,1,true)); return source:sub(a,assert(source:find(last,a+#first,true))-1)
end
local secret = setmetatable({}, { __mul=function() error('Secret RGB multiplication') end, __lt=function() error('Secret comparison') end })
local db, feature, hooks, writes = {}, { _enabled=true }, 0, 0
local env
env=setmetatable({ NS={ DB=db }, BetterUIDB=db, Feature=feature, selectedPowerSources={}, hiddenPowerTargets={}, powerMirrors={}, powerMirrorUnits={},
	issecretvalue=function(v) return v==secret end,
	Scrub=function(v) if v~=secret then return v end end,
	PowerBarColor={ ENERGY={ r=1,g=1,b=0 }, MANA={ r=0,g=.4,b=1 }, [1]={r=1,g=0,b=0} },
	IsEditModeActive=function() return false end,
	hooksecurefunc=function(object,method,fn)
		if type(object)=='string' then object,method,fn=env,object,method end
		hooks=hooks+1; local old=assert(object[method]); object[method]=function(self,...) old(self,...); fn(self,...) end
	end,
}, {__index=_G}); env._G=env
local loader=assert(loadstring(Part('local function ApplyPowerColor(', 'local function AddFlatBackground(')
	..Part('local function RestoreCompactPowerDim(', 'local function StyleCompactFrame(')
	..Part('local function InstallHooks()', 'function Feature:Refresh()')
	..'\nreturn ApplyPowerColor, InstallStatusBarHooks, ApplyCompactPowerDim, RestoreCompactPowerDim, InstallHooks'))
setfenv(loader,env); local apply,installBar,compact,restore,install=loader()
local function Bar()
	local b={ r=.2,g=.3,b=.4,a=.7,shown=true }
	function b:GetStatusBarColor() return self.r,self.g,self.b,self.a end
	function b:SetStatusBarColor(r,g,blue,a) writes=writes+1; self.r,self.g,self.b,self.a=r,g,blue,a end
	function b:SetMinMaxValues() end; function b:SetValue() end
	function b:IsShown() return self.shown end
	function b:SetAlphaFromBoolean() end; function b:SetAlpha() end
	function b:Show() self.shown=true end; function b:Hide() self.shown=false end; function b:SetShown(v) self.shown=v end
	return b
end
local s,t=Bar(),Bar(); s.unit='player'; s.powerToken='ENERGY'
installBar(s,t,'power','player'); local baselineHooks=hooks
assert(t.r==1 and t.g==1 and t.b==0 and t.a==1 and env.powerMirrorUnits[t]=='player')
db.unitFramesDimPowerColors=true
for _,unit in ipairs({'player','pet','target','focus','party1','party4'}) do
	env.powerMirrorUnits[t]=unit; apply(s,t); assert(t.r==.65 and t.g==.65 and t.b==0 and t.a==1)
end
local before=writes
for _=1,10 do s:SetStatusBarColor(.1,.2,.3,.6) end
assert(writes==before+20 and t.r==.65 and s.r==.1 and s.a==.6 and hooks==baselineHooks,
	'Existing color hook changed its frequency, altered native source, added hooks or compounded dimming')
s.overrideInfo={r=.8,g=.6,b=.2,a=.1}; s.powerToken='MANA'; env.powerMirrorUnits[t]='pet'
apply(s,t); assert(t.r==.52 and t.g==.39 and t.b==.13 and t.a==1, 'Override priority or its preexisting alpha rule changed')
s.overrideInfo=nil; apply(s,t); assert(t.r==0 and t.g==.4*.65 and t.b==.65)
s.powerToken=nil; s.powerType=1; apply(s,t); assert(t.r==.65 and t.g==0 and t.b==0)
s.powerType=nil; apply(s,t); assert(t.r==.1*.65 and t.g==.2*.65 and t.b==.3*.65 and t.a==.6, 'Source-native fallback/alpha was not preserved')
for _,unit in ipairs({'targettarget','focustarget','raid1','arena1','boss1','nameplate1'}) do
	env.powerMirrorUnits[t]=unit; apply(s,t); assert(t.r==.1 and t.g==.2 and t.a==.6, 'Dimming escaped intended unit scope')
end
env.powerMirrorUnits[t]='player'; s.r,s.g,s.b,s.a=secret,secret,secret,secret; apply(s,t)
assert(t.r==secret and t.a==secret, 'Restricted source RGBA was multiplied or dropped')
s.overrideInfo={r=secret,g=secret,b=secret}; apply(s,t); assert(t.r==secret and t.a==1)
s.overrideInfo=nil; s.r,s.g,s.b,s.a=.2,.3,.4,.7
env.selectedPowerSources[t]={}; before=writes; apply(s,t); assert(writes==before, 'Inactive power source overwrote selected row')
env.selectedPowerSources[t]=s; apply(s,t); assert(t.r==.2*.65)
db.unitFramesDimPowerColors=false; apply(s,t); assert(t.r==.2 and t.a==.7, 'Disabling did not restore original native color')
feature._enabled=false; before=writes; s:SetStatusBarColor(.9,.8,.7,.5)
assert(writes==before+1 and t.r==.2, 'Disabled styling continued to forward power colors')
feature._enabled=true
-- Real compact-native post-hook: native picks its hue first; only its fill is tinted.
local texture={r=.1,g=.2,b=1,a=.6}
function texture:GetVertexColor() return self.r,self.g,self.b,self.a end
function texture:SetVertexColor(r,g,b,a) writes=writes+1; self.r,self.g,self.b,self.a=r,g,b,a end
local frame={name='CompactPartyFrameMember1',powerBar={ GetStatusBarTexture=function() return texture end }}
function frame:GetName() return self.name end
local state={}; env.compactStates={[frame]=state}
env.CompactUnitFrame_UpdatePowerColor=function(f)
	local c=f.native or {.1,.2,1,.6}; texture.r,texture.g,texture.b,texture.a=unpack(c)
end
before=hooks; install(); assert(hooks==before, 'Default-disabled power dimming added a compact color hook')
db.unitFramesDimPowerColors=true; install(); compact(frame,state)
assert(hooks==before+1 and texture.r==.1*.65 and texture.b==.65 and texture.a==.6)
local colored=writes
for _=1,10 do compact(frame,state); install() end
assert(writes==colored and hooks==before+1, 'Repeated appearance refresh compounded tint or duplicated a hook')
frame.native={1,.5,.2,.8}; env.CompactUnitFrame_UpdatePowerColor(frame)
assert(texture.r==.65 and texture.g==.5*.65 and texture.a==.8, 'Power-type change did not retain new native hue/alpha')
frame.native={.5,.5,.5,.9}; env.CompactUnitFrame_UpdatePowerColor(frame)
assert(texture.r==.5*.65 and texture.a==.9, 'Native disconnected/override power hue or alpha changed')
frame.native={secret,secret,secret,secret}; env.CompactUnitFrame_UpdatePowerColor(frame)
assert(texture.r==secret and texture.a==secret and not state.powerDimApplied)
frame.native={.1,.2,1,.6}; env.CompactUnitFrame_UpdatePowerColor(frame)
db.unitFramesDimPowerColors=false; compact(frame,state); assert(texture.r==.1 and texture.a==.6)
db.unitFramesDimPowerColors=true; compact(frame,state); feature._enabled=false; compact(frame,state)
assert(texture.r==.1 and not state.powerDimApplied, 'Styling disable failed to restore native power fill')
feature._enabled=true; env.IsEditModeActive=function() return true end; compact(frame,state); assert(texture.r==.1)
env.IsEditModeActive=function() return false end
for _,name in ipairs({'CompactRaidGroup1Member1','CompactArenaFrameMember1','CompactPartyFramePet1'}) do
	frame.name=name; compact(frame,state); assert(texture.r==.1 and not state.powerDimApplied)
end
frame.name='CompactPartyFrameMember1'; compact(frame,state)
local old=texture; texture={r=.8,g=.4,b=.2,a=.7,GetVertexColor=old.GetVertexColor,SetVertexColor=old.SetVertexColor}
compact(frame,state)
assert(old.r==.1 and texture.r==.8*.65 and texture.a==.7, 'Texture replacement failed to restore the retired fill')
restore(state); assert(texture.r==.8 and texture.a==.7)
print('PASS Dim Power Colors: default-off scoped 0.65 tint, unchanged override/token/type/native selection, alpha and secret fallback, existing mirror updates, selected-source isolation, compact power hook, no compounding and restoration')
