local root = (arg[1] or ".") .. "/"
local function Read(name) local f = assert(io.open(root .. name)); local text = f:read("*a"); f:close(); return text end
local objects, combat, saves, reloads, copies = {}, false, 0, 0, 0
local function Object(kind, parent)
	local self = { kind = kind, parent = parent, shown = true, scripts = {}, events = {}, text = "" }; objects[#objects + 1] = self
	function self:SetScript(key, fn) self.scripts[key] = fn end
	function self:RegisterEvent(event) self.events[event] = true end
	function self:UnregisterEvent(event) self.events[event] = nil end
	function self:SetSize(w, h) self.width, self.height = w, h end
	function self:SetScale(value) self.scale = value end
	function self:GetWidth() return self.width or 1920 end
	function self:GetHeight() return self.height or 1080 end
	function self:IsShown() return self.shown end
	function self:CreateTexture() return Object("Texture", self) end
	function self:CreateFontString() return Object("FontString", self) end
	function self:SetText(value) self.text = value end
	function self:GetText() return self.text end
	function self:GetFont() return "native", 14 end
	function self:GetNumLines() return math.max(1, math.ceil(#self.text / 60)) end
	function self:SetFocus() self.focused = true end
	function self:ClearFocus() self.focused = false end
	function self:SetHeight(value) self.height = value end
	function self:HighlightText() self.selected = true end
	function self:UpdateScrollChildRect() end
	function self:Raise() self.raised = true end
	function self:SetFontString(value) self.label = value end
	function self:GetFontString() return self.label end
	function self:SetEnabled(value) self.enabled = value end
	function self:StartMoving() self.moving = true end
	function self:StopMovingOrSizing() self.moving = false end
	function self:Show() local old = self.shown; self.shown = true; if not old and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function self:Hide() local old = self.shown; self.shown = false; if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function self:SetShown(value) if value then self:Show() else self:Hide() end end
	return setmetatable(self, { __index = function(_, key)
		if key:match("^Set") or key:match("^Enable") or key:match("^Register") then return function() end end
	end })
end
local target = { name = "Tester", realm = "Realm", class = "ROGUE", spec = 259, specName = "Assassination" }
local data = { name = "Other", realm = "Realm", class = "MONK", spec = 269, specName = "Windwalker", time = 1800000000 }
local sources = { { key = "current", data = target }, { key = "other", data = data } }
local sharing = {}
function sharing:SaveSnapshot() saves = saves + 1 end
function sharing:GetTarget() return target end
function sharing:GetSnapshots() return sources end
function sharing:Plan(source) assert(source == data); return { { key = "some-setting" }, summary = "Abilities stay unchanged." } end
function sharing:Apply(source) assert(not combat and source == data); copies = copies + 1; return true end
function sharing:Export() return "BUIA1:sample" end
function sharing:Decode(text) if text == "BUIA1:sample" then return data end; return nil, "Invalid appearance" end
local env = setmetatable({
	InCombatLockdown = function() return combat end,
	CreateFrame = function(kind, _, parent, template)
		assert(template ~= "UIPanelButtonTemplate", "Profile copying still has oversized native red buttons")
		return Object(kind, parent)
	end,
	UIParent = Object("Frame"), UISpecialFrames = {}, ReloadUI = function() reloads = reloads + 1 end,
}, { __index = _G })
local settingsShown = true
local ns = { ConfigSharing = sharing, Print = function() end, CloseSettings = function() settingsShown = false end }
local fn = assert(loadstring(Read("Core/ConfigSharingUI.lua"))); setfenv(fn, env); fn("BetterUI", ns)
local initial = #objects
combat = true; assert(not sharing:OpenWindow() and #objects == initial and saves == 0)
combat = false; local state = sharing:OpenWindow()
assert(not settingsShown, "Profile window stacks over the main settings window")
assert(state.window.shown and state.window.events.PLAYER_REGEN_DISABLED and not state.apply.enabled)
assert(state.rows[1].source.key == "other" and not state.rows[2].shown, "Current destination not excluded")
state.rows[1].scripts.OnClick(state.rows[1])
assert(state.data == data and state.rows[1].mark.shown and state.apply.enabled)
state.apply.scripts.OnClick(state.apply); assert(copies == 1 and reloads == 1)
sources = { { key = "current", data = target } }
for index = 1, 8 do sources[#sources + 1] = { key = "alt" .. index, data = data } end
local function Click(text)
	for _, object in ipairs(objects) do if object.kind == "Button" and object.text == text then object.scripts.OnClick(object); return end end
	error("Missing button " .. text)
end
state.refresh(); assert(not state.data and not state.apply.enabled and state.rows[6].source.key == "alt6")
Click("Next"); assert(state.page == 2 and state.rows[1].source.key == "alt7" and not state.rows[3].shown)
Click("Previous"); assert(state.page == 1)
state.rows[1].scripts.OnClick(state.rows[1]); state.window:StartMoving(); combat = true
state.window.scripts.OnEvent(state.window, "PLAYER_REGEN_DISABLED")
assert(not state.window.shown and not state.window.moving and not next(state.window.events))
local allocated, before = #objects, saves
assert(not sharing:OpenWindow() and #objects == allocated and saves == before)
state.apply.scripts.OnClick(state.apply); assert(copies == 1 and reloads == 1)
combat = false; assert(not state.window.shown)
env.UIParent:SetSize(500, 430); assert(sharing:OpenWindow() == state and #objects == allocated)
assert(state.window.width * state.window.scale <= 460 and state.window.height * state.window.scale <= 390)
sources = {}; state.refresh(); assert(not state.rows[1].shown and not state.apply.enabled)
assert(#env.UISpecialFrames == 1)
combat = true; local beforeTransfer = #objects
Click("Import / Export strings"); assert(not state.transfer and #objects == beforeTransfer)
combat = false; Click("Import / Export strings")
local transfer = state.transfer
assert(transfer.frame.shown and transfer.frame.parent == state.window and not state.copyPage.shown and not transfer.apply.enabled)
assert(#env.UISpecialFrames == 1 and not next(transfer.frame.events), "Import page created another top-level window or event driver")
Click("Export current"); assert(transfer.edit.text == "BUIA1:sample" and transfer.edit.focused and transfer.edit.selected)
Click("Read import"); assert(transfer.data == data and transfer.apply.enabled and not transfer.edit.focused)
transfer.edit.scripts.OnTextChanged(transfer.edit)
assert(transfer.data == data and transfer.apply.enabled,
	"An unchanged-text notification after Read import invalidates a successfully decoded profile")
transfer.edit.text = "\nBUIA1:sample \n"; transfer.edit.scripts.OnTextChanged(transfer.edit)
assert(transfer.data == data and transfer.apply.enabled, "Whitespace-only text formatting discards a valid import")
Click("Import & reload"); assert(copies == 2 and reloads == 2)
transfer.edit.text = "bad"; transfer.edit.scripts.OnTextChanged(transfer.edit)
assert(not transfer.data and not transfer.apply.enabled, "Edited import retained previous actionable profile")
Click("Read import"); assert(transfer.status.text == "Invalid appearance")
transfer.refresh(); transfer.edit.scripts.OnTextChanged(transfer.edit)
assert(transfer.status.text == "Invalid appearance", "Refresh hides the actual import failure")
transfer.edit:SetFocus(); Click("Back to profiles")
assert(state.copyPage.shown and not transfer.frame.shown and not transfer.edit.focused)
local allocatedTransfer = #objects
Click("Import / Export strings"); assert(state.transfer == transfer and #objects == allocatedTransfer)
transfer.edit:SetFocus(); combat = true; state.window.scripts.OnEvent(state.window, "PLAYER_REGEN_DISABLED")
assert(not state.window.shown and not transfer.edit.focused and not next(state.window.events))
assert(not sharing:OpenWindow() and #objects == allocatedTransfer)
combat = false; assert(sharing:OpenWindow() == state and #objects == allocatedTransfer and #env.UISpecialFrames == 1)
assert(state.window.width * state.window.scale <= 460 and state.window.height * state.window.scale <= 390)
sharing:CloseWindow(); assert(not state.window.shown)
assert(not Read("Core/ConfigSharingUI.lua"):find("BetterUIAppearanceTransfer", 1, true), "Separate transfer window remains")
assert(Read("Core/Settings.lua"):find('"Copy appearance from another profile"', 1, true))
print("PASS profile copy UI: one window, inline copy/strings pages, main-settings handoff, cached navigation/focus, import invalidation and combat closure")
