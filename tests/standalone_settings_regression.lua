local root = (arg[1] or ".") .. "/"
local f = assert(io.open(root .. "Settings.lua")); local source = f:read("*a"); f:close()
local first = assert(source:find("local standaloneWindow", 1, true))
local objects, builds, launcher, editorPanel = {}, 0
local function Object(parent)
	local o = { parent = parent, shown = true, scripts = {} }; objects[#objects + 1] = o
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:SetSize(w, h) self.width, self.height = w, h end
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
launch.scripts.OnClick()
local window = env.BetterUIOptionsFrame
assert(window and window.shown and builds == 1 and editorPanel.parent == window and editorPanel.shown)
assert(not env.SettingsPanel.shown and env.UISpecialFrames[1] == "BetterUIOptionsFrame")
assert(window.width == 660 and window.height == 640, "Editor does not fit parent display")
local allocated = #objects
env.SlashCmdList.BETTERUI("")
assert(#objects == allocated and builds == 1 and #env.UISpecialFrames == 1, "Repeated /bui leaks editor/escape entries")
window:Hide()
assert(not editorPanel.shown, "Hidden standalone editor leaves runtime UI refresh callbacks active")
ns.OpenSettings(); assert(window.shown and editorPanel.shown and editorPanel.refreshed)
assert(not source:sub(first):find("UIPanelWindows", 1, true), "Standalone window registered as exclusive UIPanel")
print("PASS standalone settings: lazy single editor, Blizzard launcher, independent parent, display bounds, Escape registration and panel visibility lifecycle")
