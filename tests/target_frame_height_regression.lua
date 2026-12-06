local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/UnitFrames/UnitFrames.lua')); local source = file:read('*a'); file:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local function Frame(unit)
	return { unit = unit, TargetFrameContainer = {}, TargetFrameContent = {
		TargetFrameContentMain = { HealthBarsContainer = { HealthBar = {} }, ManaBar = {} },
		TargetFrameContentContextual = {},
	} }
end
local target, focus, boss = Frame('target'), Frame('focus'), Frame('boss1')
local scale, pixel = 1, .5
local env = setmetatable({ TargetFrame = target, FocusFrame = focus,
	PixelUtil = { GetPixelToUIUnitFactor = function() return pixel end },
}, { __index = _G }); env._G = env
local chunk = assert(loadstring(Section('local function GetPixelSize(', 'local function HideNativeRegion(')
	.. Section('local function GetTargetSpec(', 'local function GetPlayerSpec(')
	.. Section('local function LayoutLegacyHolder(', 'local function CreateLegacyState(')
	.. '\nreturn GetTargetSpec, LayoutLegacyHolder'))
setfenv(chunk, env); local Spec, Layout = chunk()
local holder = {}
function holder:GetEffectiveScale() return scale end
function holder:GetParent() return target end
function holder:ClearAllPoints() end
function holder:SetSize(width, height) self.width, self.height = width, height end
function holder:SetPoint(...) self.point = { ... } end
for _, value in ipairs({ .64, 1, 1.3, 2 }) do
	scale = value
	for _ = 1, 3 do
		local spec = Spec(target)
		assert(spec.powerHeight == 13, 'Target power row did not restore its height of 13')
		Layout(holder, spec)
		assert(holder.height == 44, 'Target alignment changed full frame height')
		assert(holder.point[5] == 0,
			'Target has a special vertical offset instead of the same centering as Player')
		assert(holder.width == 186)
	end
	for _, other in ipairs({ focus, boss }) do
		local spec = Spec(other)
		assert(spec.powerHeight == 13, 'Target power-row setting affected Focus/Boss')
		Layout(holder, spec)
		assert(holder.height == 44 and holder.point[5] == 0, 'Target height correction affected Focus/Boss skins')
	end
end
-- Latest live report: Player=664.8/585.6, Target=665.8/586.6. Both heights
-- are 79.2px; the one-pixel experimental offset is now the entire mismatch.
-- Remove the offset instead of inferring a permanent native anchor mismatch
-- from the earlier snapshot (the native anchor can change in Edit Mode).
pixel, scale = 768 / 2160, .64
Layout(holder, Spec(target))
local nativeCenterPx = (665.8 + 586.6) / 2 - 1
local centerPx = nativeCenterPx + holder.point[5] * scale / pixel
local halfHeightPx = holder.height * scale / pixel / 2
assert(math.abs(centerPx + halfHeightPx - 664.8) < 1e-8
	and math.abs(centerPx - halfHeightPx - 585.6) < 1e-8,
	'Correcting Target did not align both edges from the measured live coordinates')
print('PASS Target geometry: matching 44/13 dimensions and native centering, no experimental height/position corrections, measured top/bottom alignment and repeatable layouts')
