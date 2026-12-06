local sourcePath = assert(arg[1], "Pass Modules/UnitFrames/UnitFrames.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

local first = assert(source:find("local function CaptureTexture", 1, true))
local last = assert(source:find("local function StyleCompactAbsorbs", first, true))
local chunk = source:sub(first, last - 1)
	.. "\nreturn CaptureTexture, RestoreTexture, StyleCompactAbsorbTexture"

local secret = {}
local env = setmetatable({
	NS = {},
	CAST_FILL_TEXTURE = "flat",
	Scrub = function(value)
		if value == secret then return nil end
		return value
	end,
}, { __index = _G })
local loader = assert(loadstring(chunk))
setfenv(loader, env)
local capture, restore, styleAbsorb = loader()

local texture = { atlas = secret, asset = secret, coords = { secret, secret, secret, secret } }
function texture:GetAtlas() return self.atlas end
function texture:GetTexture() return self.asset end
function texture:GetTexCoord() return unpack(self.coords) end
function texture:GetVertexColor() return secret, secret, secret, secret end
function texture:SetTexture(asset) assert(asset ~= secret); self.asset = asset end
function texture:SetAtlas(atlas) assert(atlas ~= secret); self.atlas = atlas end
function texture:SetTexCoord(...) self.coords = { ... } end
function texture:SetVertexColor(...) self.color = { ... } end

local snapshot = capture(texture)
assert(snapshot.atlas == nil, "Restricted atlas was retained: " .. type(snapshot.atlas))
assert(snapshot.texture == nil, "Restricted texture was retained: " .. type(snapshot.texture))
assert(snapshot.texCoords == nil, "Restricted texture coordinates were retained: " .. type(snapshot.texCoords))

local state = { absorbTextures = {} }
styleAbsorb(texture, { 0.65, 0.85, 1, 0.65 }, state, "raidframe-shield-fill")
assert(state.absorbTextures[texture].atlas == "raidframe-shield-fill", "Known native absorb atlas was not recorded")
restore(texture, state.absorbTextures[texture])
texture:SetVertexColor(unpack(state.absorbTextures[texture].color))
assert(texture.atlas == "raidframe-shield-fill", "Absorb restoration did not use the public native atlas")
assert(texture.color[1] == 1 and texture.color[4] == 1, "Secret native color did not use the safe white fallback")

assert(not source:find('saved.atlas == "raidframe', 1, true), "Restricted saved atlas is still compared")
assert(source:find("local function CreateHealAbsorbMirror", 1, true), "Legacy heal absorbs have no mirror")
assert(source:find("bar:SetReverseFill(true)", 1, true), "Heal absorb mirror does not fill backward from current health")
assert(source:find("if root == _G.PlayerFrame then CreateHealAbsorbMirror(state, spec) end", 1, true),
	"Heal absorb mirror is not restricted to the requested Player frame")
print("PASS unit frame textures: secret assets scrubbed and compact absorbs restored from public atlases")
