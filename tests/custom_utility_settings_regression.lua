local root = (arg[1] or ".") .. "/"
local f = assert(io.open(root .. "Core/Settings.lua")); local source = f:read("*a"); f:close()
local function Section(first, last)
	local start = assert(source:find(first, 1, true))
	return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local objects = {}
local function Object(kind, parent)
	local o = { kind = kind, parent = parent, scripts = {}, shown = true }; objects[#objects + 1] = o
	function o:SetScript(key, callback) self.scripts[key] = callback end
	function o:HookScript(key, callback)
		local previous = self.scripts[key]
		self.scripts[key] = function(...) if previous then previous(...) end; callback(...) end
	end
	function o:CreateFontString() return Object("FontString", self) end
	function o:SetText(text) self.text = text end
	function o:GetText() return self.text or "" end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:SetEnabled(value) self.enabled = value end
	function o:SetMinMaxValues(low, high) self.minimum, self.maximum = low, high end
	function o:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:GetValue() return self.value end
	function o:HasFocus() return false end
	function o:GetFont() return "font", 12, "" end
	function o:GetStringWidth() return 100 end
	function o:GetStringHeight() return 12 end
	function o:ClearAllPoints() end
	if kind == "Slider" then o.Text, o.Low, o.High = Object("FontString"), Object("FontString"), Object("FontString") end
	if kind == "CheckButton" then o.Text = Object("FontString") end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^Enable") or key:match("^Register") then return function() end end
	end })
end
local values = { enableCustomUtility = false, customUtilityReadyGlowSeconds = 5 }
local writes, refreshes, opens = 0, 0, 0
local db = setmetatable({}, { __index = values, __newindex = function(_, key, value) values[key] = value; writes = writes + 1 end })
local feature = { RefreshSettings = function() refreshes = refreshes + 1 end, OpenEditor = function() opens = opens + 1 end,
	GetScopeText = function() return "Saved per specialization on this character: Windwalker." end }
local ns = { DB = db, Features = { CustomUtility = feature }, ApplySettings = function() error("Broad update") end,
	FireSettingChanged = function() error("Unrelated callbacks") end }
local panel = { _buiChecks = {}, IsShown = function() return true end }
local env = setmetatable({ BetterUIDB = db,
	CreateFrame = function(kind, _, parent) return Object(kind, parent) end,
	CreateCollapsibleSection = function() local section = Object("Frame"); section.Content = Object("Frame"); return section end,
}, { __index = _G }); env._G = env
local helper = Section("local ADDON_NAME, NS = ...", "local function ParseActionBarIDs(")
local body = Section("\tif NS.Features.CustomUtility then", '\n\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "spellHistory"')
local loader = assert(loadstring(helper .. "\nreturn function(panel, root)\n" .. body .. "\nend")); setfenv(loader, env)
loader("BetterUI", ns)(panel, Object("Frame"))
assert(writes == 0 and refreshes == 0 and opens == 0, "Building launcher changes settings or creates editor")
panel._buiRefreshCustomUtility()
assert(writes == 0 and refreshes == 0)
local manage, duration
for _, object in ipairs(objects) do
	if object.kind == "Button" and object.text == "Manage groups and cooldowns" then manage = object end
	if object.kind == "Slider" then assert(not duration, "Duplicate group editor sliders remain"); duration = object end
end
assert(manage and duration.value == 5 and not duration.enabled)
manage.scripts.OnClick(manage); assert(opens == 1, "Disabled feature cannot be configured")
values.enableCustomUtility = true; panel._buiRefreshCustomUtility()
duration:SetValue(4)
assert(values.customUtilityReadyGlowSeconds == 4 and writes == 1 and refreshes == 1)
assert(not body:find("Left group", 1, true) and not body:find("Right group", 1, true)
	and not body:find("pickerRows", 1, true), "Duplicate Left/Right/picker editor is still built")
print("PASS custom utility settings: one manager launcher, no duplicate group editor, read-only refresh, disabled setup and targeted global controls")
