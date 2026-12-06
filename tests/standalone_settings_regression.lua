local root = (arg[1] or ".") .. "/"
local f = assert(io.open(root .. "Core/Settings.lua")); local source = f:read("*a"); f:close()
local first = assert(source:find("local standaloneWindow", 1, true))
local objects, builds, launcher, editorPanel = {}, 0
local combat, jobs, closeEvents = false, {}, 0
local function Object(parent)
	local o = { parent = parent, shown = true, scripts = {}, events = {} }; objects[#objects + 1] = o
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterEvent(event) self.events[event] = nil end
	function o:SetScript(key, fn) self.scripts[key] = fn end
	function o:EnableKeyboard(value) self.keyboard = value end
	function o:SetPropagateKeyboardInput(value) assert(not combat); self.propagate = value end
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
	function o:Raise() self.raised = true end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^Register") or key:match("^Enable") then return function() end end
	end })
end
local ns = { Features = { ChatStyle = { PrintDiagnostics = function() end, ToggleFontProbe = function() end } } }
local env = setmetatable({
	ADDON_NAME = "BetterUI", NS = ns, UISpecialFrames = {}, SlashCmdList = {},
	InCombatLockdown = function() return combat end,
	C_Timer = { After = function(_, callback) jobs[#jobs + 1] = callback end },
	EventRegistry = { TriggerEvent = function(_, event) assert(event == 'BetterUI.SettingsClosed'); closeEvents = closeEvents + 1 end },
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
		panel._buiFocusSection = function(key) panel.focused = key; panel.focusCalls = (panel.focusCalls or 0) + 1 end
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
assert(closeEvents == 1, 'Settings close did not notify the suspended Edit Mode session')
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
ns.OpenSettingsSection('spellHistory')
assert(editorPanel.focused == 'spellHistory' and window.raised and #jobs == 1)
local nativeEditing, closedBeforeEscape = true, closeEvents
window.scripts.OnKeyDown(window, 'A')
assert(window.shown and window.propagate, 'Settings swallowed ordinary key bindings')
window.scripts.OnKeyDown(window, 'ESCAPE')
if window.propagate then nativeEditing = false end -- native Escape binding
assert(not window.shown and not window.keyboard and not window.propagate and nativeEditing
	and closeEvents == closedBeforeEscape + 1,
	'Escape did not close settings and notify the editor before native Exit Edit Mode')
ns.OpenSettingsSection('spellHistory')
assert(window.keyboard and window.propagate, 'Reopening retained the previous Escape key suppression')
local focused = editorPanel.focusCalls; window:Hide(); ns.OpenSettings()
jobs[1](); assert(editorPanel.focusCalls == focused, 'Late focus request overrode a different reopen')
jobs = {}; combat = true; local count = #objects; ns.OpenSettingsSection('performance')
assert(#objects == count and #jobs == 0, 'Combat section open allocated UI or queued focus')
combat = false
local a = assert(source:find('panel._buiFocusSection = function(key)', 1, true))
local b = assert(source:find('panel._buiRefreshSectionLayout = function()', a, true))
local install = assert(loadstring('return function(panel, ActiveSettingsSpec, SECTION_SPACING)\n' .. source:sub(a, b - 1) .. '\nend'))
setfenv(install, env)
local p, header, section = Object(), Object(), Object()
header.height, section.height, section.key, section._buiSpacingBefore = 18, 24, 'spellHistory', 4
function section:SetCollapsed(value, persist) self.collapsed, self.persisted, self.height = value, persist, 200 end
p._buiSections, p._buiLayoutEntries = { section }, { header, section }
p._buiRefreshSectionLayout = function() end
p._buiScrollFrame = { UpdateScrollChildRect = function() end, GetVerticalScrollRange = function() return 500 end,
	SetVerticalScroll = function(self, value) self.offset = value end }
install()(p, function() return 260 end, 8); p._buiFocusSection('spellHistory')
assert(section.collapsed == false and section.persisted and p._buiScrollFrame.offset == 74,
	'Advanced jump did not expand the target or account for category/header spacing')
local layoutStart = assert(source:find('local SETTINGS_GROUPS =', 1, true))
local layoutEnd = assert(source:find('local function CreateCollapsibleSection', layoutStart, true))
local layoutLoader = assert(loadstring(source:sub(layoutStart, layoutEnd - 1) .. '\nreturn BuildSettingsLayout, SETTINGS_GROUPS'))
setfenv(layoutLoader, env)
local buildLayout, groups = layoutLoader()
local registered = {}
for _, group in ipairs(groups) do for _, key in ipairs(group.sections) do registered[key] = true end end
for key in source:gmatch('CreateCollapsibleSection%(panel, root, "([^"]+)"') do
 assert(registered[key], 'Settings section is missing from layout order: ' .. key)
end
local layoutPanel = { _buiSections = { { key = 'customUtility' }, { key = 'trackedBuffs' }, { key = 'dungeonPreparation' } } }
buildLayout(layoutPanel, Object())
local positions = {}
for index, entry in ipairs(layoutPanel._buiLayoutEntries) do if entry.key then positions[entry.key] = index end end
assert(positions.trackedBuffs == positions.customUtility + 1 and positions.dungeonPreparation == positions.trackedBuffs + 1,
 'Tracked Buffs is not participating in ordered settings layout between Custom Utility and Dungeon Preparation')
print("PASS standalone settings: lazy single editor, Blizzard launcher, independent parent, display bounds, Escape registration and panel visibility lifecycle")
