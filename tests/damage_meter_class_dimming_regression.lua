local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/Combat/DamageMeter.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local a = assert(source:find(first, 1, true)); return source:sub(a, assert(source:find(last, a + #first, true)) - 1)
end
local secret = setmetatable({}, { __mul = function() error('Secret color arithmetic') end, __lt = function() error('Secret comparison') end })
local colors = { ROGUE = { r = 1, g = .96, b = .41 }, MAGE = { r = .25, g = .78, b = .92 } }
local db, entries, writes, hooks, ns = {}, {}, 0, 0, { Features = {} }
ns.DB = db
local feature = { _enabled = true }
local env = setmetatable({ NS = ns, Feature = feature, entryStates = entries, RAID_CLASS_COLORS = colors,
	entryClassColorHooks = {}, hookedEntries = {}, enemyEntries = {}, issecretvalue = function(v) return v == secret end,
	hooksecurefunc = function(entry, method, fn)
		hooks = hooks + 1; local old = entry[method]; entry[method] = function(self, ...) old(self, ...); fn(self, ...) end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(Part('local function PublicClassColorValue(', 'local function StyleEntry(')
	.. Part('local function HookEntry(', 'local function TrackEntry(')
	.. Part('function Feature:RefreshClassColors()', 'eventFrame:RegisterEvent(')
	.. '\nreturn ApplyEntryClassDim, RestoreEntryClassDim, HookEntry'))
setfenv(loader, env); local apply, restore, hook = loader()
local function Texture(r,g,b,a)
	local t = { r=r, g=g, b=b, a=a }
	function t:GetVertexColor() return self.r,self.g,self.b,self.a end
	function t:SetVertexColor(r,g,b,a) writes = writes + 1; self.r,self.g,self.b,self.a = r,g,b,a end
	return t
end
local function Entry(class)
	local color = colors[class]; local entry = { classFilename=class, isClassColorDesired=true, statusBarColor=color }
	local bar = { fill=Texture(color.r,color.g,color.b,.8) }; entry.StatusBar = bar
	function bar:GetStatusBarTexture() return self.fill end
	function entry:IsCreature() error('Native spell IsCreature evaluated secret pet/mob flags in addon execution') end
	function entry:UpdateStatusBarColor()
		local chosen = self.nextColor or colors[self.classFilename] or self.statusBarColor
		if chosen ~= self.statusBarColor then
			self.statusBarColor=chosen; self.StatusBar.fill.r,self.StatusBar.fill.g,self.StatusBar.fill.b,self.StatusBar.fill.a = chosen.r,chosen.g,chosen.b,1
		end
	end
	function entry:GetDesiredBarColor() error('Addon entered native color selection') end
	entries[entry] = {}; return entry,entries[entry]
end
local entry,state = Entry('ROGUE'); hook(entry); apply(entry,state)
assert(writes==0 and hooks==1, 'Default class dimming changed native tint or duplicated the shared meter color hook')
db.unitFramesDimClassColors=true; feature:RefreshClassColors()
assert(hooks==1 and entry.StatusBar.fill.r==.65 and entry.StatusBar.fill.g==.96*.65 and entry.StatusBar.fill.a==.8)
local before=writes
for _=1,20 do entry:UpdateStatusBarColor(); apply(entry,state); hook(entry) end
assert(writes==before and hooks==1, 'Native cached-color no-ops compounded tint or added duplicate hooks')
assert(colors.ROGUE.r==1 and entry.statusBarColor==colors.ROGUE, 'Dimming changed global colors or native color-source cache')
entry.classFilename='MAGE'; entry:UpdateStatusBarColor()
assert(entry.StatusBar.fill.r==.25*.65 and entry.statusBarColor==colors.MAGE, 'Pooled class change retained the old color')
colors.SAME_RGB={r=.25,g=.78,b=.92}; entry.classFilename='SAME_RGB'; entry:UpdateStatusBarColor()
assert(entry.StatusBar.fill.r==.25*.65, 'Native color-object change with equal RGB bypassed dimming')
entry.classFilename='MAGE'; entry:UpdateStatusBarColor()
db.unitFramesDimClassColors=false; feature:RefreshClassColors()
assert(entry.StatusBar.fill.r==.25 and entry.StatusBar.fill.a==1, 'Toggle restoration used an old pooled class or altered the latest native alpha')
db.unitFramesDimClassColors=true; feature:RefreshClassColors()
entry.isClassColorDesired=false; entry.nextColor={r=.9,g=.2,b=.1}; entry:UpdateStatusBarColor()
assert(entry.StatusBar.fill.r==.9 and not state.classDimmed, 'Native source/team colors were dimmed')
entry.isClassColorDesired=true; entry.nextColor={r=.25,g=.78,b=.92}; entry.creature=true; entry:UpdateStatusBarColor()
assert(entry.StatusBar.fill.r==.25 and not state.classDimmed, 'Creature color selection was treated as player-class color')
entry.creature=false; entry.nextColor={r=.25,g=.78,b=.92}; entry:UpdateStatusBarColor()
assert(entry.StatusBar.fill.r==.25 and not state.classDimmed, 'Equal-RGB custom selection lost native source priority')
entry.nextColor=colors.MAGE; entry:UpdateStatusBarColor()
entry.classFilename=secret; apply(entry,state); assert(entry.StatusBar.fill.r==.25 and not state.classDimmed)
entry.classFilename='MAGE'; apply(entry,state)
entry.isClassColorDesired=secret; apply(entry,state); assert(entry.StatusBar.fill.r==.25 and not state.classDimmed)
entry.isClassColorDesired=true; apply(entry,state)
entry.isPet,entry.isMob=secret,secret; apply(entry,state)
assert(entry.StatusBar.fill.r==.25*.65 and state.classDimmed, 'Private detail flags blocked tinting an already-selected public native class color')
colors.MAGE.r=secret; apply(entry,state)
assert(entry.StatusBar.fill.r==secret and not state.classDimmed, 'Restricted components were multiplied or failed native rendering fallback')
colors.MAGE.r=.25; entry.StatusBar.fill.r=.25; apply(entry,state)
local old=entry.StatusBar.fill; entry.StatusBar.fill=Texture(.25,.78,.92,.6); apply(entry,state)
assert(old.r==.25 and entry.StatusBar.fill.r==.25*.65 and entry.StatusBar.fill.a==.6, 'Texture replacement retained old tint or changed alpha')
feature._enabled=false; restore(entry,state)
assert(entry.StatusBar.fill.r==.25 and entry.StatusBar.fill.a==.6)
feature._enabled=true; apply(entry,state)
local second,secondState=Entry('ROGUE'); second.classFilename=nil; second.unitClassFilename='ROGUE'
hook(second); apply(second,secondState); assert(second.StatusBar.fill.r==.65, 'Spell/source-detail unitClassFilename fallback was not covered')
entry.nextColor={r=.1,g=.4,b=.7}; entry:UpdateStatusBarColor(); restore(entry,state)
assert(entry.StatusBar.fill.r==.1, 'Restoration overwrote a newer native custom/source color')
print('PASS Damage Meter class dimming: shared 0.65 opt-in, native color-object priority/cache, player/detail rows, pooled changes, secret passthrough, alpha, no compounding and current-native restoration')
