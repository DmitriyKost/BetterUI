local root = (arg[1] or ".") .. "/"
local f = assert(io.open(root .. "Settings.lua")); local source = f:read("*a"); f:close()
local first = assert(source:find("local standaloneWindow", 1, true))
local objects, builds, launcher, editorPanel = {}, 0
local combat = false
local function Object(parent)
	local o = { parent = parent, shown = true, scripts = {}, events = {} }; objects[#objects + 1] = o
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterEvent(event) self.events[event] = nil end
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetScale(value) self.scale = value end
	function o:GetWidth() return self.width or 700 end
	function o:GetHeight() return self.height or 700 end
	function o:IsShown() return self.shown end
	function o:Show() local previous = self.shown; self.shown = true; if not previous and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function o:Hide() local previous = self.shown; self.shown = false; if previous and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:CreateTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:SetText(text) self.text = text end
	function o:StartMoving() self.moving = true end
	function o:StopMovingOrSizing() self.moving = false end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^Register") or key:match("^Enable") then return function() end end
	end })
end
local ns = { Features = { ChatStyle = { PrintDiagnostics = function() end, ToggleFontProbe = function() end } } }
local env = setmetatable({
	ADDON_NAME = "BetterUI", NS = ns, UISpecialFrames = {}, SlashCmdList = {},
	InCombatLockdown = function() return combat end,
	UIParent = Object(), SettingsPanel = Object(),
	Settings = {
		RegisterCanvasLayoutCategory = function(panel, name)
			assert(name == "BetterUI"); launcher = panel; return { GetID = function() return 42 end }
		end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() error("Reopened exclusive Blizzard options") end,
	},
	BuildPanelUI = function(panel)
		builds = builds + 1; editorPanel = panel
		panel:SetScript("OnShow", function(self) self.refreshed = true end)
	end,
	hooksecurefunc = function() error("Hooked native UIPanel lifecycle") end,
	HideUIPanel = function() error("Used native UIPanel layout system") end,
	ShowUIPanel = function() error("Used native UIPanel layout system") end,
}, { __index = _G }); env._G = env
env.CreateFrame = function(_, name, parent)
	local frame = Object(parent)
	if name then env[name] = frame end
	return frame
end
local loader = assert(loadstring(source:sub(first))); setfenv(loader, env); loader()
local eventFrame = objects[#objects]
eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "BetterUI")
assert(launcher and ns.SettingsCategoryID == 42 and builds == 0, "Blizzard category still builds full editor")
local launch
for _, object in ipairs(objects) do if object.text == "Open BetterUI settings" then launch = object end end
assert(launch and launch.scripts.OnClick)
combat = true
local beforeCombatAttempt = #objects
launch.scripts.OnClick(); ns.OpenSettings()
assert(builds == 0 and #objects == beforeCombatAttempt, "Combat open constructed settings controls")
combat = false
launch.scripts.OnClick()
local window = env.BetterUIOptionsFrame
assert(window and window.shown and builds == 1 and editorPanel.parent == window and editorPanel.shown)
assert(not env.SettingsPanel.shown and env.UISpecialFrames[1] == "BetterUIOptionsFrame")
assert(window.width == 760 and window.scale == 660 / 760 and math.abs(window.height * window.scale - 640) < 0.001,
	"Editor clips fixed-width controls or does not fit parent display")
local allocated = #objects
env.SlashCmdList.BETTERUI("")
assert(#objects == allocated and builds == 1 and #env.UISpecialFrames == 1, "Repeated /bui leaks editor/escape entries")
window:Hide()
assert(not editorPanel.shown, "Hidden standalone editor leaves runtime UI refresh callbacks active")
ns.OpenSettings(); assert(window.shown and editorPanel.shown and editorPanel.refreshed)
combat = true; window.scripts.OnEvent(window, "PLAYER_REGEN_DISABLED")
assert(not window.shown and not editorPanel.shown and not next(window.events), "Combat entry retained settings or its combat listener")
local afterCombatClose = #objects
ns.OpenSettings(); env.SlashCmdList.BETTERUI("")
assert(not window.shown and #objects == afterCombatClose and builds == 1, "Combat reopened cached editor")
combat = false
assert(not window.shown, "Combat exit automatically reopened settings")
ns.OpenSettings(); assert(window.shown and editorPanel.shown and builds == 1)
window:Hide(); env.UIParent:SetSize(500, 450)
ns.OpenSettings()
assert(window.width == 760 and window.scale == 460 / 760
	and window.width * window.scale <= 460 and window.height * window.scale <= 390,
	"Reopening after UI-scale/resolution shrink leaves controls off-screen")
assert(builds == 1 and #objects == afterCombatClose, "Display refitting rebuilt the settings UI")
window:Hide(); env.UIParent:SetSize(1920, 1080); ns.OpenSettings()
assert(window.width == 760 and window.height == 760 and window.scale == 1,
	"Returning to a larger screen retains the old reduced size/scale")
assert(not source:sub(first):find("UIPanelWindows", 1, true), "Standalone window registered as exclusive UIPanel")
print("PASS standalone settings: lazy single editor, Blizzard launcher, independent parent, display bounds, Escape registration and panel visibility lifecycle")
