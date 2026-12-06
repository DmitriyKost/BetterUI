local root = (arg[1] or ".") .. "/"
local function Read(name) local f = assert(io.open(root .. name)); local text = f:read("*a"); f:close(); return text end
local objects, combat, textWrites, callbacks = {}, false, 0, {}
local function Object(kind, parent)
	local self = { kind = kind, parent = parent, shown = true, text = "", scripts = {}, events = {} }; objects[#objects + 1] = self
	function self:SetScript(event, fn) self.scripts[event] = fn end
	function self:HookScript(event, fn) local old = self.scripts[event]; self.scripts[event] = function(...) if old then old(...) end; fn(...) end end
	function self:RegisterEvent(event) self.events[event] = true end
	function self:UnregisterAllEvents() self.events = {} end
	function self:SetText(text) self.text = text; textWrites = textWrites + 1; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
	function self:SetTexture(texture) self.texture = texture end
	function self:SetTexCoord(...) self.texCoords = { ... } end
	function self:GetText() return self.text end
	function self:SetEnabled(value) self.enabled = value end
	function self:SetChecked(value) self.checked = value end
	function self:GetChecked() return self.checked end
	function self:CreateFontString() return Object("FontString", self) end
	function self:CreateTexture() return Object("Texture", self) end
	function self:ClearAllPoints() self.points = {} end
	function self:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
	function self:SetHeight(value) self.height = value end
	function self:SetFontString(font) self.font = font end
	function self:GetFontString() return self.font end
	function self:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function self:IsShown() return self.shown end
	function self:ClearFocus() self.focus = false end
	function self:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function self:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function self:SetShown(value) if value then self:Show() else self:Hide() end end
	if kind == "CheckButton" then self.Text = Object("FontString", self) end
	return setmetatable(self, { __index = function(_, key) if key:match("^Set") then return function() end end end })
end
local rules, enables, changes, instanceReads, talentReads, menu = {}, 0, 0, 0, 0, {}
local feature = {}
function feature:GetRules() return rules end
function feature:GetInstances()
	instanceReads = instanceReads + 1; local out = {}
	for index = 1, 7 do out[#out + 1] = { id = index + 10, name = "Dungeon " .. string.char(64 + index), kind = "dungeon", icon = 4000 + index, texCoords = { 0.16796875, 0.51171875, 0.03125, 0.71875 } } end
	out[#out + 1] = { id = 22, name = "Raid B", kind = "raid", icon = 4200 }; return out
end
function feature:GetBosses(id) assert(id == 22); return { { id = 500, name = "Boss C", icon = 4300 } } end
function feature:GetTalents() talentReads = talentReads + 1; return { { entryID = 101, spellID = 1001, name = "Talent A", icon = 5001 }, { entryID = 102, spellID = 1002, name = "Talent B", icon = 5002 } } end
function feature:GetBuilds() talentReads = talentReads + 1; return { { id = 10, name = "Build B", icon = 5003 } } end
function feature:AddRule(rule) rules[#rules + 1] = rule; return true end
function feature:RemoveRule(index) table.remove(rules, index) end
function feature:SetRuleEnabled(index, value) rules[index].enabled = value end
function feature:Enable() enables = enables + 1 end
function feature:Disable() enables = enables + 1 end
function feature:Check() return {}, "Checked" end
local shortcutRequests = 0
function feature:ShowTalentShortcut() shortcutRequests = shortcutRequests + 1 end
function feature:Context() return { instanceID = 22 } end
function feature:SetUpcomingBoss(id) self.upcoming = id end
function feature:GetUpcomingBossName() return self.upcoming == 500 and "Boss C" or nil end
function feature:GetRuleIcons() return 134400, 135123, { 0, 1, 0, 1 } end
function feature:ResetDismissals() end
local writes, tooltipSpell = 0
local data = { enableTalentReminders = false, talentReminderLocked = true }
local db = setmetatable({}, { __index = data, __newindex = function(_, key, value) data[key] = value; writes = writes + 1 end })
local ns = { Features = { TalentReminders = feature }, DB = db, FireSettingChanged = function() changes = changes + 1 end }
local env = setmetatable({
	CreateFrame = function(kind, _, parent, template) assert(template ~= "UIPanelButtonTemplate", "Red talent-editor buttons returned"); return Object(kind, parent) end,
	InCombatLockdown = function() return combat end,
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
	GameTooltip = { SetOwner = function(self, owner) self.owner = owner end, SetSpellByID = function(_, id) tooltipSpell = id end,
		SetText = function(self, text) self.title, self.lines = text, {} end, AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
		Show = function() end, IsOwned = function(self, owner) return self.owner == owner end, Hide = function(self) self.owner = nil end },
	MenuUtil = { CreateContextMenu = function(_, build)
		menu = {}; build(nil, { CreateButton = function(_, text, click) menu[#menu + 1] = { text = text, click = click } end })
	end },
}, { __index = _G })
local function Load(path) local loader = assert(loadstring(Read(path))); setfenv(loader, env); loader("BetterUI", ns) end
local function Drain() local work = callbacks; callbacks = {}; for _, fn in ipairs(work) do fn() end end
Load("Modules/Reminders/ReminderStyle.lua"); Load("Modules/Reminders/TalentRemindersUI.lua")
local content, slider = Object("Frame"), {}
content.shown = false
function slider:RefreshResourceValue(value) self.enabled = value end
local refresh = feature:BuildSettings(content, function() changes = changes + 1 end, function() return slider end)
assert(refresh() == 586 and writes == 0 and enables == 0 and instanceReads == 0 and talentReads == 0, "Hidden section construction queries talent/journal data or writes settings")
local function Button(text)
	for _, object in ipairs(objects) do if object.kind == "Button" and object.text == text then return object end end
	error("Missing " .. text)
end
local function Click(text) local button = Button(text); button.scripts.OnClick(button) end
local function Pick(picker, index) local row = picker.rows[index or 1]; assert(row and row.choice); row.scripts.OnClick(row) end
local editor = feature.editor
content:Show()
assert(instanceReads == 1 and talentReads == 1 and #editor.where.filtered == 7 and #editor.what.filtered == 2)
assert(not editor.add.enabled and not Button("Clear").shown)
Click("Talents shortcut"); assert(shortcutRequests == 1 and writes == 0)
editor.where.next.scripts.OnClick(editor.where.next); assert(editor.where.page == 2 and editor.where.rows[1].choice.name == "Dungeon F")
local beforeInstance, beforeTalent = instanceReads, talentReads
editor.where.search:SetText("Dungeon A"); editor.what.search:SetText("Talent A")
assert(#editor.where.filtered == 1 and #editor.what.filtered == 1 and editor.where.page == 1)
assert(instanceReads == beforeInstance and talentReads == beforeTalent, "Typing re-queries the journal/talent APIs instead of filtering cached data")
Pick(editor.where); Pick(editor.what)
assert(editor.where.rows[1].mark.shown and editor.what.rows[1].mark.shown and editor.add.enabled)
assert(editor.where.rows[1].icon.texCoords[1] == 0.16796875, "Picker shows the padded dungeon texture without the native crop")
editor.what.rows[1].scripts.OnEnter(editor.what.rows[1]); assert(tooltipSpell == 1001)
Click("Add reminder"); assert(#rules == 1 and rules[1].instanceID == 11 and rules[1].entryID == 101 and rules[1].contextIcon == 4001)
assert(refresh() == 646)
Click("Position & size"); assert(refresh() == 798, "Optional appearance controls do not expand the section")
Click("Hide position & size"); assert(refresh() == 646, "Appearance controls cannot be collapsed")
editor.where.search:SetText("Dungeon B"); Pick(editor.where)
editor.where.search:SetText("Dungeon A"); assert(editor.where.rows[1].mark.shown, "Search loses encounter selections")
Pick(editor.where); assert(not editor.where.rows[1].mark.shown, "Clicking a selected encounter cannot deselect it")
Click("Raid"); Pick(editor.where)
Click("Add reminder"); assert(#rules == 2 and rules[2].scope == "instances" and #rules[2].instances == 2
	and rules[2].instances[1].instanceID == 12 and rules[2].instances[2].instanceID == 22,
	"One rule cannot contain selected dungeons and raids across searches/tabs")
for _, object in ipairs(objects) do
	if type(object.text) == "table" and object.text.text and object.text.text:find("Dungeon B + 1 more", 1, true) and object.scripts.OnEnter then object.scripts.OnEnter(object) end
end
assert(env.GameTooltip.lines[1] == "Dungeon B" and env.GameTooltip.lines[2] == "Raid B", "Saved multi-instance rule tooltip hides included encounters")
Click("Clear"); assert(not editor.add.enabled and not Button("Clear").shown, "Clear does not remove all encounter selections")
Click("Raid boss"); assert(Button("Raid boss").selected and not Button("Dungeon").selected)
assert(#editor.where.filtered == 1 and editor.where.filtered[1].name == "Raid B")
Pick(editor.where); assert(Button("Back").shown and editor.where.rows[1].choice.name == "Boss C")
assert(editor.where.rows[1].icon.texCoords[1] == 0 and editor.where.rows[1].icon.texCoords[2] == 1, "Picker's reused boss artwork retains dungeon UVs")
editor.where.search:SetText("boss c"); Pick(editor.where)
Click("Saved build"); assert(Button("Saved build").selected and not Button("Talent").selected)
Pick(editor.what); assert(editor.add.enabled)
Click("Add reminder"); assert(#rules == 3 and rules[3].bossID == 500 and rules[3].configID == 10 and rules[3].contextIcon == 4300)
Click("Back"); assert(not Button("Back").shown and editor.where.rows[1].choice.name == "Raid B")
local check
for _, object in ipairs(objects) do if object.kind == "CheckButton" and object.Text.text == "Enable talent reminders" then check = object end end
check.checked = true; check.scripts.OnClick(check); assert(db.enableTalentReminders and enables == 1 and slider.enabled)
local listener
for _, object in ipairs(objects) do if object.events.TRAIT_CONFIG_UPDATED then listener = object end end
assert(listener and listener.events.TRAIT_NODE_CHANGED)
local previousReads = talentReads
for _ = 1, 20 do listener.scripts.OnEvent(listener, "TRAIT_CONFIG_UPDATED") end
assert(#callbacks == 1); Drain(); assert(talentReads == previousReads + 1)
assert(editor.what.rows[1].mark.shown, "Refreshing native choices loses the selected build highlight")
listener.scripts.OnEvent(listener, "TRAIT_CONFIG_UPDATED")
combat = true; local beforeWrites, beforeText = writes, textWrites
Drain(); editor.where.search:SetText("changed in combat"); editor.add.scripts.OnClick(editor.add); check.scripts.OnClick(check)
assert(writes == beforeWrites and talentReads == previousReads + 1 and textWrites == beforeText + 1, "Combat callback performs picker/inspector work")
combat = false; content:Hide(); assert(not next(listener.events) and not editor.where.search.focus and not editor.what.search.focus)
previousReads = talentReads; listener.scripts.OnEvent(listener, "TRAIT_CONFIG_UPDATED"); Drain(); assert(talentReads == previousReads)
content:Show(); feature:ResetEditor(); assert(not editor.add.enabled and editor.where.search:GetText() == "" and editor.what.search:GetText() == "")
Click("Dungeon"); Pick(editor.where); Pick(editor.what); Click("Avoid")
assert(Button("Avoid").active.shown and not Button("Require").active.shown and editor.summary.text:find("Avoid:", 1, true))
local count = #rules; Click("Add reminder"); assert(#rules == count + 1 and rules[#rules].policy == "avoid")
Click("Require"); Click("Add reminder"); assert(rules[#rules].policy == "require" and Button("Require").active.shown)
assert(Read("Core/Settings.lua"):find('"talentReminders", "Talent reminders"', 1, true))
assert(not Read("Modules/Reminders/TalentRemindersUI.lua"):find('"Select instance"', 1, true) and not Read("Modules/Reminders/TalentRemindersUI.lua"):find('"Choose requirement"', 1, true))
assert(not Read("Modules/Reminders/TalentRemindersUI.lua"):find("[^\1-\127]"), "Unsupported non-ASCII UI symbols returned")
for _, object in ipairs(objects) do
	local points = {}
	for _, point in ipairs(object.points or {}) do points[point[1]] = point end
	if points.TOPLEFT then
		assert(not points.RIGHT, "Editor combines a top anchor with the parent's vertical center")
		if points.TOPRIGHT then
			local left, right = points.TOPLEFT, points.TOPRIGHT
			assert(left[#left] == right[#right], "Editor top corners have different vertical offsets")
		end
	end
end
local anchoredRows = 0
for _, object in ipairs(objects) do
	if object.kind == "Button" and (object.choice or object.remove) then
		local points = object.points
		assert(points and #points == 2 and points[1][1] == "TOPLEFT" and points[2][1] == "TOPRIGHT"
			and points[1][2] == points[2][2] and points[1][5] == points[2][5],
			"Editor row combines its top edge with a parent-center anchor")
		assert(object.height == (object.remove and 56 or 32), "Editor row lost its explicit height")
		anchoredRows = anchoredRows + 1
	end
end
assert(anchoredRows >= 5, "Anchor regression did not exercise picker and saved-rule rows")
print("PASS talent reminder editor: live cached filtering without search buttons, inline icon rows, paging, boss drill-down/back, selection persistence, trait coalescing and hidden/combat guards")
