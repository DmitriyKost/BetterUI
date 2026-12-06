local root=(arg[1] or '.')..'/'
local file=assert(io.open(root..'Modules/Combat/DamageMeter.lua'));local source=file:read('*a');file:close()
local function Part(first,last)
	local a=assert(source:find(first,1,true));return source:sub(a,assert(source:find(last,a+#first,true))-1)
end
local secret=setmetatable({}, {__index=function() error('Private field access') end,__mul=function() error('Private RGB arithmetic') end})
local forbidden={}
local native={r=1,g=0,b=0};local class={r=.8,g=.6,b=.2}
local feature={_enabled=true};local rows,enemyRows,hooks,writes={},{},0,0
local env=setmetatable({Feature=feature,NS={DB={unitFramesDimClassColors=true}},RAID_CLASS_COLORS={ROGUE=class},
	entryStates=rows,enemyEntries=enemyRows,hookedEntries={},entryClassColorHooks={},
	Enum={DamageMeterType={EnemyDamageTaken=5,DamageDone=1}},
	issecretvalue=function(v) return v==secret end,isforbiddentable=function(v) return v==forbidden end,
	hooksecurefunc=function(o,key,fn) hooks=hooks+1;local old=o[key];o[key]=function(self,...) old(self,...);fn(self,...) end end,
	UnitGUID=function() error('Fixed meter color queried a unit identity') end,
	C_CreatureInfo={GetCreatureID=function() error('Fixed color queried a creature ID') end},
	C_NamePlate={GetNamePlates=function() error('Fixed color scanned nameplates') end},
	CreateFrame=function() error('Fixed color allocated a frame') end,
	C_Timer={After=function() error('Fixed color queued a timer') end},
},{__index=_G});env._G=env
local loader=assert(loadstring(Part('local function PublicClassColorValue(','local function StyleEntry(')
	..Part('local function HookEntry(','local function TrackEntry(')
	..'\nreturn ApplyEntryColors, CaptureEnemyRow, RestoreEntryEnemyColor, HookEntry'))
setfenv(loader,env);local apply,capture,restore,hook=loader()
local function Texture(r,g,b,a)
	return {r=r,g=g,b=b,a=a,GetVertexColor=function(t) return t.r,t.g,t.b,t.a end,
		SetVertexColor=function(t,r,g,b,a) writes=writes+1;t.r,t.g,t.b,t.a=r,g,b,a end}
end
local entry={classFilename='',statusBarColor=native,isClassColorDesired=true,isPet=secret,isMob=secret}
entry.StatusBar={fill=Texture(1,0,0,.7)}
function entry.StatusBar:GetStatusBarTexture() return self.fill end
function entry:IsCreature() error('Unsafe native creature predicate') end
function entry:GetDesiredBarColor() error('Addon invoked native color selection') end
function entry:UpdateStatusBarColor() end
function entry:Init() self:UpdateStatusBarColor() end
local state={};rows[entry]=state;hook(entry)
local metadata=setmetatable({damageMeterType=5},{__index=function(_,key) error('Read unrelated row metadata: '..key) end})
entry:Init(metadata)
local function Muted(t) assert(t.r==.585 and t.g==.078 and t.b==.078) end
Muted(entry.StatusBar.fill);assert(entry.StatusBar.fill.a==.7 and entry.statusBarColor==native)
local before=writes;for _=1,20 do entry:UpdateStatusBarColor();apply(entry,state);hook(entry) end
assert(writes==before and hooks==2,'Fixed tint compounded or duplicated hooks')
env.NS.DB.unitFramesDimClassColors=false;apply(entry,state);Muted(entry.StatusBar.fill)
entry:Init({damageMeterType=1});assert(entry.StatusBar.fill.r==1 and entry.StatusBar.fill.a==.7,'Other tab retained enemy tint')
entry:Init(metadata);capture(entry,secret);apply(entry,state);assert(entry.StatusBar.fill.r==1)
capture(entry,forbidden);apply(entry,state);assert(entry.StatusBar.fill.r==1)
capture(entry,{damageMeterType=secret});apply(entry,state);assert(entry.StatusBar.fill.r==1)
entry.GetSpellID=function() error('Read spell identity') end
entry:Init(metadata);assert(entry.StatusBar.fill.r==1,'Spell detail inherited enemy red')
entry.GetSpellID=nil;entry.classFilename=secret;entry:Init(metadata);assert(entry.StatusBar.fill.r==1)
entry.classFilename='';entry:Init(metadata)
local old=entry.StatusBar.fill;entry.StatusBar.fill=Texture(1,0,0,secret);apply(entry,state)
assert(old.r==1 and old.a==.7);Muted(entry.StatusBar.fill);assert(entry.StatusBar.fill.a==secret)
entry.statusBarColor={r=secret,g=secret,b=secret};restore(entry,state)
assert(entry.StatusBar.fill.r==secret and entry.StatusBar.fill.a==secret,'Native opaque RGBA was not restored')
entry.statusBarColor=native;entry.StatusBar.fill=Texture(1,0,0,.6);entry:Init(metadata)
feature._enabled=false;apply(entry,state);assert(entry.StatusBar.fill.r==1 and entry.StatusBar.fill.a==.6)
feature._enabled=true;entry:Init(metadata);Muted(entry.StatusBar.fill)
entry.classFilename='ROGUE';entry.statusBarColor=class;env.NS.DB.unitFramesDimClassColors=true
entry:Init({damageMeterType=1});assert(entry.StatusBar.fill.r==.8*.65 and entry.StatusBar.fill.g==.6*.65)
print('PASS fixed enemy meter color: dimmed red without identity/palette queries, other-tab/detail/class isolation, private metadata/RGBA, no compounding and native restoration')
