local root=(arg[1] or '.')..'/'
local file=assert(io.open(arg[2] or root..'Modules/CastBars/PlayerCastBar.lua'));local source=file:read('*a');file:close()
local function Part(first,last)
	local a=assert(source:find(first,1,true));return source:sub(a,assert(source:find(last,a+#first,true))-1)
end
local edit,combat,hooks,layoutCalls=false,false,0,0
local function Region()
	local r={shown=true,alpha=1,color={1,1,1,1}}
	function r:SetShown(v) self.shown=v end
	function r:Show() self.shown=true end
	function r:Hide() self.shown=false end
	function r:SetAlpha(v) self.alpha=v end
	function r:GetVertexColor() return unpack(self.color) end
	function r:SetVertexColor(...) self.color={...} end
	function r:SetAtlas(value) self.atlas=value end
	function r:GetAtlas() return self.atlas end
	function r:GetTexCoord() return 0,1,0,1 end
	function r:SetTexCoord() end
	function r:GetHeight() return self.height or 18 end
	function r:SetHeight(value) self.height=value end
	return r
end
local frame={fill=Region(),height=18,color={1,1,1},unit='player',playCastFX=true,barType='standard'}
for _,key in ipairs({'Background','BaseGlow','Border','BorderShield','ChargeFlash','ChargeGlow','ChannelShadow','CraftGlow','DropShadow',
	'EnergyGlow','Flash','Flakes01','Flakes02','Flakes03','Icon','InterruptGlow','Shine','Spark','Sparkles01','Sparkles02','StandardGlow','TextBorder','WispGlow'}) do frame[key]=Region() end
function frame:GetStatusBarTexture() return self.fill end
function frame:GetStatusBarColor() return unpack(self.color) end
function frame:GetHeight() return self.height end
function frame:SetStatusBarTexture(asset) self.fill.atlas=nil;self.fill.asset=asset end
function frame:SetStatusBarColor(...) self.color={...} end
local nativeFinishCalls=0
function frame:PlayFinishAnim()
	nativeFinishCalls=nativeFinishCalls+1
	if not self.playCastFX then return end
	self.finishPlaying=true
	-- StandardFinish's native TargetsVisibleWhilePlaying OnPlay shows its targets.
	for _,key in ipairs({'EnergyGlow','Flakes01','Flakes02','Flakes03','BaseGlow','WispGlow','Sparkles01','Sparkles02','Shine'}) do
		self[key]:Show();self[key]:SetAlpha(1)
	end
end
function frame:UpdateBarFillTexture()
	self.fill:SetAtlas('native-full-'..self.barType);self:SetStatusBarColor(1,1,1)
end
function frame:FinishSpell()
	self:UpdateBarFillTexture(true);self.Flash:SetAtlas('native-complete-flash');self.Flash:SetAlpha(0);self.Flash:Show()
	self.fadePlaying=true;self:PlayFinishAnim();self.casting,self.channeling=nil,nil
end
function frame:HandleCastStop() self:FinishSpell() end
function frame:StopAnims() error('Addon stopped native cast animations') end
function frame:StopFinishAnims() error('Addon entered native finish lifecycle') end
local feature={_enabled=true,_savedState={},ApplyStyle=function() end}
local env=setmetatable({Feature=feature,NS={},PlayerCastingBarFrame=frame,
	IsEditModeActive=function() return edit end,IsStructuralUpdateBlocked=function() return combat or edit end,
	ArmStructuralSettle=function() end,GetDesiredSize=function() return 240,18 end,
	SetCustomRegionsShown=function() end,ApplyTextLayout=function() layoutCalls=layoutCalls+1 end,
	CreateFrame=function() error('Completion repair allocated a frame') end,
	C_Timer={After=function() error('Completion repair queued a timer') end},
	hooksecurefunc=function(object,method,fn)
		hooks=hooks+1;local native=object[method];object[method]=function(self,...) native(self,...);fn(self,...) end
	end,
},{__index=_G})
local load=assert(loadstring(Part('local FLAT_FILL_TEXTURE =','local Feature =')
	..Part('local hiddenRegions =','local function Clamp(')
	..Part('local function SetRegionShown(','local function IsEditModeActive(')
	..Part('local function FitNativeFill(','local castFontFamilies =')
	..Part('local castTimeHooks =','local function AnchorSparkLinkedRegion(')
	..Part('function Feature:TryAttach()','function Feature:Enable()')
	..'\nreturn ApplyRuntimeCosmetics'))
setfenv(load,env);local apply=load()
feature:TryAttach();feature:TryAttach();assert(hooks<=1,'Repeated attach installed duplicate finish observers')
local function Flat(r,g,b)
	assert(frame.fill.atlas==nil and frame.fill.asset=='Interface\\Buttons\\WHITE8X8', 'Native completion full atlas remained visible until next addon update')
	assert(frame.color[1]==r and frame.color[2]==g and frame.color[3]==b,'Native completion white tint escaped after the addon cosmetic pass')
	for _,key in ipairs({'Flash','EnergyGlow','Flakes01','Flakes02','Flakes03','Shine','Sparkles01','Sparkles02','BaseGlow','WispGlow'}) do
		assert(not frame[key].shown,'Native finish animation reexposed '..key)
	end
end
for _,kind in ipairs({'standard','crafting','channel'}) do
	frame.barType=kind;feature._castVisualState=kind=='channel' and 'channel' or 'cast'
	-- Model the reported ordering: the addon updated first, native finish runs
	-- later in the same frame, and no additional OnUpdate tick is allowed here.
	apply(frame);local calls=nativeFinishCalls
	frame:FinishSpell()
	if kind=='channel' then Flat(.12,.62,.28) else Flat(.75,.65,.12) end
	assert(nativeFinishCalls==calls+1 and frame.finishPlaying and frame.fadePlaying and frame.playCastFX==true)
end
combat=true;frame.barType='standard';feature._castVisualState='cast';frame:HandleCastStop();Flat(.75,.65,.12)
assert(feature._lastNativeFillState.atlas=='native-full-standard','Completion repair lost the actual native fill needed for restoration')
frame.playCastFX=false;frame:HandleCastStop();Flat(.75,.65,.12)
-- Resource placement uses this same player frame; do not reclaim its geometry.
frame.height=14;env.GetDesiredSize=function() return 180,14 end
frame:HandleCastStop();Flat(.75,.65,.12)
assert(frame.height==14 and frame.fill.height==14,'Completion cosmetics changed resource-bar geometry')
local prior=layoutCalls
feature._enabled=false;frame:FinishSpell();assert(frame.fill.atlas=='native-full-standard' and frame.Flash.shown and layoutCalls==prior)
feature._enabled=true;edit=true;frame:FinishSpell();assert(frame.Flash.shown and layoutCalls==prior)
edit=false;feature._savedState=nil;frame:FinishSpell();assert(frame.Flash.shown and layoutCalls==prior)
feature._savedState={};frame:FinishSpell();Flat(.75,.65,.12)
assert(hooks==1 and frame.unit=='player' and frame.barType=='standard' and frame.playCastFX==false,
	'Cosmetic finish repair duplicated hooks or mutated native control state')
print('PASS player cast finish: same-stack full-atlas/white/FX repair after native OnUpdate/stop, native animation ownership, channel/craft/combat reuse and disabled/Edit Mode/snapshot guards')
