-- Run from the repository with Lua 5.1.
local file = assert(io.open('Modules/UnitFrames/UnitFrames.lua'))
local source = file:read('*a'); file:close()
local function section(first, following)
	local start = assert(source:find(first, 1, true))
	local finish = assert(source:find(following, start + #first, true))
	return source:sub(start, finish - 1)
end
local env = setmetatable({}, { __index = _G }); env._G = env
local parent, parentHolder = {}, {}
local root = { width = 120, height = 49, scale = 1.3, points = { { 'TOPRIGHT', parent, 'BOTTOMRIGHT', 12, 10 } } }
parent.totFrame = root
env.TargetFrame, env.FocusFrame = parent, {}
local combat = false
env.Feature = { _enabled = true }
env.legacyStates = { [parent] = { holder = parentHolder } }
env.InCombatLockdown = function() return combat end
env.Scrub = function(value) return value end
env.hooksecurefunc = function(object, method, callback)
	local original = object[method]
	object[method] = function(...) original(...); callback(...) end
end
function root:GetParent() return parent end
function root:GetNumPoints() return #self.points end
function root:GetPoint(i) return unpack(self.points[i]) end
function root:GetWidth() return self.width end
function root:GetHeight() return self.height end
function root:GetScale() return self.scale end
function root:SetScale(scale) self.scale = scale end
function root:SetSize(width, height) self.width, self.height = width, height end
function root:ClearAllPoints() self.points = {} end
function root:SetPoint(...) self.points[#self.points + 1] = { ... } end
local state = {}
local loader = assert(loadstring(section('local function LayoutSecondaryNameFrame(', 'local function StyleLegacyFrame(') .. '\nreturn LayoutSecondaryNameFrame'))
setfenv(loader, env); local layout = loader()
layout(root, state, { width = 86, height = 20 })
assert(root.scale == 1 and root.width == 86 and root.height == 20, 'Native click bounds do not match the nameplate')
assert(root.points[1][1] == 'LEFT' and root.points[1][2] == parentHolder and root.points[1][3] == 'RIGHT', 'Nameplate is not on right side')
assert(state.nativeSmallGeometry.width == 120 and state.nativeSmallGeometry.scale == 1.3, 'Native geometry was not captured')
root:SetPoint('TOPRIGHT', parent, 'BOTTOMRIGHT', 12, 10)
assert(#root.points == 1 and root.points[1][2] == parentHolder, 'Native anchor reclaimed side position')
combat = true
root:SetPoint('TOPRIGHT', parent, 'BOTTOMRIGHT', 12, 10)
assert(env.Feature._pendingApply, 'Protected side placement not deferred in combat')
combat = false
env.PetFrameHealthBar, env.PetFrameManaBar = {}, {}
root.HealthBar, root.ManaBar, root.Name = {}, {}, {}
local specLoader = assert(loadstring(section('local function GetSmallSpec(', 'local function GetPartySpec(') .. '\nreturn GetSmallSpec'))
setfenv(specLoader, env); local getSpec = specLoader()
local spec = getSpec(root, false)
assert(spec.nameOnly and spec.height == 20 and #spec.texts == 1 and spec.texts[1][1] == root.Name, 'Secondary frame still requests resource/dead/health text')
local hooks = {}
env.hooksecurefunc = function(_, method, callback) hooks[method] = callback end
env.powerMirrors = {}
env.ApplyHealthColor = function() end
local hookLoader = assert(loadstring(section('local function InstallStatusBarHooks(', 'local function AddFlatBackground(') .. '\nreturn InstallStatusBarHooks'))
setfenv(hookLoader, env)
hookLoader()({}, {}, 'health', 'targettarget', true)
assert(hooks.SetStatusBarColor and not hooks.SetValue and not hooks.SetMinMaxValues and not hooks.Hide, 'Name-only frame still mirrors health amount/visibility')
state.root, state.holder = root, { Hide = function() end }
env.legacyStates = { [root] = state }
env.RestoreNativeRegions, env.RestoreCompactFrames, env.RestoreCastBars = function() end, function() end, function() end
env.StopInterruptTracking = function() end
local disableLoader = assert(loadstring(section('function Feature:Disable()', 'EventRegistry:RegisterCallback("EditMode.Exit"')))
setfenv(disableLoader, env); disableLoader(); env.Feature:Disable()
assert(root.width == 120 and root.height == 49 and root.scale == 1.3, 'Native unit-button dimensions/scale not restored')
assert(root.points[1][1] == 'TOPRIGHT' and root.points[1][2] == parent and root.points[1][4] == 12, 'Native small-frame anchor not restored')
print('PASS: name-only spec, static-color-only hook, right-side native click bounds, reanchor guard and combat deferral')
