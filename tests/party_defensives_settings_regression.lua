local root = (arg[1] or ".") .. "/"
local function Read(path) local file = assert(io.open(path)); local text = file:read("*a"); file:close(); return text end
local objects, values, writes = {}, { enablePartyDefensives = false, partyDefensiveDisabledSpells = {}, enablePartyOffensives = false }, 0
local combat = false
local function Object(kind, parent)
	local object = { kind = kind, parent = parent, scripts = {}, shown = true }; objects[#objects + 1] = object
	function object:SetScript(name, fn) self.scripts[name] = fn end
	function object:HookScript(name, fn)
		local old = self.scripts[name]; self.scripts[name] = function(...) if old then old(...) end; fn(...) end
	end
	function object:CreateFontString() return Object("FontString", self) end
	function object:CreateTexture() return Object("Texture", self) end
	function object:SetText(text) self.text = text end
	function object:GetText() return self.text or "" end
	function object:SetChecked(value) self.checked = value end
	function object:GetChecked() return self.checked end
	function object:SetEnabled(value) self.enabled = value end
	function object:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function object:GetValue() return self.value end
	function object:SetTexture(value) self.texture = value end
	function object:GetFont() return "font", 12, "" end
	function object:GetStringWidth() return 100 end
	function object:GetStringHeight() return 12 end
	function object:HasFocus() return false end
	function object:Show() self.shown = true end
	function object:Hide() self.shown = false end
	function object:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function object:SetShown(value) self.shown = value end
	function object:RegisterEvent() error("Disabled settings starts runtime") end
	function object:UnregisterAllEvents() end
	if kind == "Slider" then object.Text, object.Low, object.High = Object("FontString"), Object("FontString"), Object("FontString") end
	if kind == "CheckButton" then object.Text = Object("FontString") end
	return setmetatable(object, { __index = function(_, key)
		if key:match("^Set") or key:match("^Enable") or key:match("^Register") or key:match("^Clear") then return function() end end
	end })
end
local menu = {}
local ns = { Features = {}, DB = setmetatable({}, { __index = values, __newindex = function(_, key, value) values[key] = value; writes = writes + 1 end }),
	ApplySettings = function() error("Broad settings refresh") end }
local env = setmetatable({
	CreateFrame = function(kind, _, parent) return Object(kind, parent) end,
	CreateCollapsibleSection = function(_, _, key)
		local content = Object("Frame"); content.sectionKey = key
		return { Content = content, SetContentHeight = function() end }
	end,
	InCombatLockdown = function() return combat end,
	C_Spell = { GetSpellInfo = function(input)
		local id = tonumber(input); return id and { spellID = id, name = "Spell " .. id, iconID = id + 1000 }
	end },
	MenuUtil = { CreateContextMenu = function(_, callback)
		menu = {}; callback(nil, { CreateRadio = function(_, name, selected, choose) menu[#menu + 1] = { name = name, selected = selected, choose = choose } end })
	end },
}, { __index = _G }); env._G = env
local style = assert(loadfile(root .. "Modules/Reminders/ReminderStyle.lua")); setfenv(style, env); style("BetterUI", ns)
local module = assert(loadfile(root .. "Modules/UnitFrames/PartyDefensives.lua")); setfenv(module, env); module("BetterUI", ns)
local offensive = assert(loadfile(root .. "Modules/UnitFrames/PartyOffensives.lua")); setfenv(offensive, env); offensive("BetterUI", ns)
local source = Read(root .. "Core/Settings.lua")
local helper = source:sub(1, assert(source:find("local function ParseActionBarIDs(", 1, true)) - 1)
local first = assert(source:find("\tlocal function BuildPartyAuraSection(", 1, true))
local body = source:sub(first, assert(source:find("\n\tif NS.Features.CustomUtility then", first, true)) - 1)
local panel = { _buiChecks = {} }
local loader = assert(loadstring(helper .. "\nreturn function(panel,root)\n" .. body .. "\nend")); setfenv(loader, env)
loader("BetterUI", ns)(panel, Object("Frame"))
assert(writes == 0 and #panel._buiChecks == 3, "Panel initialization writes preferences or omitted independent display/replacement controls")
local function Button(text, offense)
	for _, object in ipairs(objects) do if object.kind == "Button" and object.text == text
		and object.parent and object.parent.sectionKey == (offense and "partyOffensives" or "partyDefensives") then return object end end
	error("Missing button " .. text)
end
Button("Fill order: row first").scripts.OnClick(Button("Fill order: row first"))
menu[2].choose()
assert(values.partyDefensiveFillOrder == "column" and Button("Fill order: column first"), "Fill order selection did not persist/update label")
local placement = Button("Placement: inside frame")
assert(placement.enabled == false, "Placement dependency not enforced")
placement.scripts.OnClick(placement); menu[3].choose()
assert(values.partyDefensivePlacement == "outside" and Button("Placement: right of frame"), "Outside placement not saved")
Button("Rogue").scripts.OnClick(Button("Rogue")); assert(#menu == 14)
local before = writes; menu[13].choose(); assert(writes == before, "Switching class writes preferences")
Button("Select none").scripts.OnClick(); assert(not ns.Features.PartyDefensives:IsSelected(871) and ns.Features.PartyDefensives:IsSelected(31224))
Button("Warrior").scripts.OnClick(Button("Warrior")); menu[10].choose()
Button("Select none").scripts.OnClick(); assert(not ns.Features.PartyDefensives:IsSelected(31224)
	and not ns.Features.PartyDefensives:IsSelected(1966) and not ns.Features.PartyDefensives:IsSelected(5277))
Button("Select all").scripts.OnClick(); assert(ns.Features.PartyDefensives:IsSelected(1966))
before = writes; panel._buiRefreshPartyDefensives(); assert(writes == before, "UI refresh writes saved configuration")
before = writes; panel._buiRefreshPartyOffensives(); assert(writes == before)
local offPlacement = Button("Placement: left of frame", true)
assert(not offPlacement.enabled and Button("Fill order: column first", true), "Offensive layout defaults/dependencies are wrong")
local alignment = Button("Alignment: right", true)
assert(not alignment.enabled, "Alignment control ignores the feature dependency")
alignment.scripts.OnClick(alignment); assert(#menu == 2 and menu[1].selected())
menu[2].choose(); assert(values.partyOffensiveAlignment == "left" and Button("Alignment: left", true)
	and values.partyDefensiveAlignment == nil, "Offensive alignment preference was not saved independently")
before = writes; panel._buiRefreshPartyOffensives(); assert(writes == before)
offPlacement.scripts.OnClick(offPlacement); assert(#menu == 3 and menu[1].name == "Outside frame (left edge)")
menu[3].choose(); assert(values.partyOffensivePlacement == "outside" and values.partyDefensivePlacement == "outside")
Button("Rogue", true).scripts.OnClick(Button("Rogue", true)); assert(#menu == 14)
local defSpells = values.partyDefensiveDisabledSpells
Button("Select none", true).scripts.OnClick()
assert(not ns.Features.PartyOffensives:IsSelected(13750) and values.partyDefensiveDisabledSpells == defSpells)
assert(values.partyDefensiveDisabledSpells[13750] == nil)
Button("Rogue", true).scripts.OnClick(Button("Rogue", true)); local chooseMage = menu[6].choose
before = writes; combat = true; chooseMage(); Button("Select all", true).scripts.OnClick()
assert(writes == before, "Queued combat editor action changed selections")
combat = false; offPlacement.parent.shown = false; chooseMage(); Button("Select all", true).scripts.OnClick()
assert(writes == before, "Hidden offensive editor action changed selections")
print("PASS party defensive settings: account-wide read-only construction/refresh, 13-class selector, independent class toggles, disabled list editing and module-only callbacks")
