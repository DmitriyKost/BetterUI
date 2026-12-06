local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/UnitFrames/UnitFrames.lua")); local source = file:read("*a"); file:close()
local start = assert(source:find("local readyCheckIconStates", 1, true))
local finish = assert(source:find("local function StyleLegacyFrame", start, true))
local restricted = {}
local env = setmetatable({ Scrub = function(v) if v ~= restricted then return v end end,
	hooksecurefunc = function(object, method, callback)
		local original = object[method]
		object[method] = function(self, ...) original(self, ...); callback(self, ...) end
	end,
	issecretvalue = function(v) return v == restricted end }, { __index = _G })
local load = assert(loadstring(source:sub(start, finish - 1) .. "\nreturn LayoutPlayerReadyCheck, RestorePlayerReadyCheck"))
setfenv(load, env); local layout, restore = load()
local portrait, health, parent = {}, {}, {}
local function Frame()
	local frame = { level = 6, points = { { "CENTER", portrait, "CENTER", 0, 0 } }, parent = parent,
		shown = false, alpha = 0.6, texture = "waiting" }
	function frame:IsForbidden() return self.forbidden end
	function frame:GetFrameLevel() return self.level end
	function frame:SetFrameLevel(level) self.level = level end
	function frame:GetNumPoints() return #self.points end
	function frame:GetPoint(i) return unpack(self.points[i], 1, 5) end
	function frame:ClearAllPoints() self.points = {} end
	function frame:SetPoint(...) self.points[#self.points + 1] = { ... } end
	return frame
end
local frame = Frame()
frame.Texture = { atlas = "UI-LFG-PendingMark" }
function frame.Texture:GetAtlas() return self.atlas end
function frame.Texture:SetAtlas(atlas, useSize) self.atlas, self.useSize = atlas, useSize end
local state = { healthBar = health, textFrame = { GetFrameLevel = function() return 20 end } }
layout(state, frame)
assert(frame.points[1][2] == health and frame.points[1][1] == "CENTER" and frame.level == 21)
assert(frame.Texture.atlas == "UI-LFG-PendingMark-Raid")
for _, atlas in ipairs({ "UI-LFG-ReadyMark", "UI-LFG-DeclineMark", "UI-LFG-PendingMark" }) do
	frame.Texture:SetAtlas(atlas, true)
	assert(frame.Texture.atlas == atlas .. "-Raid", "Native state change restored shadowed artwork")
end
for _, status in ipairs({ "waiting", "ready", "notready" }) do
	frame.texture, frame.shown = status, true
	layout(state, frame)
	assert(frame.texture == status and frame.shown and frame.alpha == 0.6 and frame.parent == parent,
		"Positioning replaced Blizzard's ready-check state or animation")
end
restore(state)
assert(frame.points[1][2] == portrait and frame.level == 6 and state.readyCheckLayout == nil)
assert(frame.Texture.atlas == "UI-LFG-PendingMark", "Disabling did not restore the current native artwork")
frame.Texture:SetAtlas("UI-LFG-DeclineMark", true)
assert(frame.Texture.atlas == "UI-LFG-DeclineMark", "Disabled hook still removes native shadows")
layout(state, frame); local replacement = Frame(); layout(state, replacement)
assert(frame.points[1][2] == portrait and replacement.points[1][2] == health)
restore(state)
local secretFrame = Frame(); secretFrame.points[1][4] = restricted; layout(state, secretFrame)
assert(not state.readyCheckLayout and secretFrame.points[1][2] == portrait)
local forbidden = Frame(); forbidden.forbidden = true; layout(state, forbidden); assert(not state.readyCheckLayout)
assert(source:find("readyCheck = contextual and contextual.ReadyCheck", 1, true))
assert(source:find("if spec.readyCheck then LayoutPlayerReadyCheck(state, spec.readyCheck) end", 1, true))
print("PASS player ready check: centered health-bar anchor, above text, native states/animation preserved, reuse and restoration")
