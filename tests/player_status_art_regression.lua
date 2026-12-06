local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/UnitFrames/UnitFrames.lua")); local source = file:read("*a"); file:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start, true)) - 1)
end
local hidden, original = {}, {}
local function Region()
	local region = { parent = original, alpha = 1 }
	function region:GetParent() return self.parent end
	function region:SetParent(parent) self.parent = parent end
	function region:SetAlpha(value) self.alpha = value end
	return region
end
local status, flash, role, hit = Region(), Region(), Region(), Region()
local frame = {
	PlayerFrameContainer = { FrameFlash = flash },
	PlayerFrameContent = {
		PlayerFrameContentMain = { StatusTexture = status, HitIndicator = hit,
			HealthBarsContainer = { HealthBar = {} }, ManaBarArea = { ManaBar = {} } },
		PlayerFrameContentContextual = { RoleIcon = role },
	},
}
local env = setmetatable({ PlayerFrame = frame, hiddenParent = hidden,
	reparentedRegions = {}, hiddenRegions = {}, hooksecurefunc = function() error("Animated status art installs an alpha hook") end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(Section("local function GetPlayerSpec()", "local elementalPRDHooks")
	.. Section("local function ReparentNativeRegion(", "local function SetBetterUIFont(")
	.. Section("local function RestoreNativeRegions(", "local function ReparentNativeRegion(")
	.. "\nreturn GetPlayerSpec, ReparentNativeRegion, RestoreNativeRegions"))
setfenv(loader, env)
local getSpec, reparent, restore = loader()
local spec = assert(getSpec())
local function Contains(regions, target) for _, region in pairs(regions) do if region == target then return true end end end
assert(not Contains(spec.art, status) and not Contains(spec.art, flash), "Animated textures still use SetAlpha suppression hooks")
assert(Contains(spec.reparentRegions, status) and Contains(spec.reparentRegions, flash))
local nativeAlpha = status.SetAlpha
for _, region in ipairs(spec.reparentRegions) do reparent(region) end
assert(status.parent == hidden and flash.parent == hidden and role.parent == hidden and hit.parent == hidden)
for frameIndex = 1, 20 do status:SetAlpha(frameIndex / 20); flash:SetAlpha(1) end
assert(status.SetAlpha == nativeAlpha and status.parent == hidden, "Native animation reexposed artwork or replaced the method")
-- Reapplying must retain the true original parent for disable restoration.
reparent(status); restore()
assert(status.parent == original and flash.parent == original and role.parent == original and hit.parent == original)
assert(status.SetAlpha == nativeAlpha and not next(env.reparentedRegions))
print("PASS player animated art: native status alpha method unhooked, status/flash hidden by parenting, animation/reapply and native-parent restoration")
