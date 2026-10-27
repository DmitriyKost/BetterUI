local root = (arg[1] or ".") .. "/"
local function Read(path) local f = assert(io.open(path)); local text = f:read("*a"); f:close(); return text end
local objects, callbacks, timers, combat, now = {}, {}, {}, false, 100
local secret = setmetatable({ secret = true }, { __add = function() error("Secret arithmetic") end,
	__lt = function() error("Secret comparison") end, __tostring = function() error("Secret formatting") end })
local function Object(parent)
	local o = { parent = parent, shown = true, scripts = {}, events = {}, points = {}, alpha = 1, level = 1 }
	objects[#objects + 1] = o
	function o:SetScript(key, callback) self.scripts[key] = callback end
	function o:RegisterEvent(key) self.events[key] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:CreateTexture() return Object(self) end
	function o:CreateMaskTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:SetPoint(...) self.points[#self.points + 1] = { ... } end
	function o:ClearAllPoints() self.points = {} end
	function o:SetAllPoints(target) self.target = target end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:SetHeight(h) self.height = h end
	function o:SetWidth(w) self.width = w end
	function o:SetTexture(texture) self.texture = texture end
	function o:SetAtlas(atlas) self.atlas = atlas end
	function o:SetText(value) self.text = value end
	function o:SetAlpha(alpha) self.alpha = alpha end
	function o:SetAlphaFromBoolean(value, whenTrue, whenFalse)
		self.alpha = value == secret and secret or (value and (whenTrue or 1) or (whenFalse or 0))
	end
	function o:SetDesaturated(value) self.desaturated = value end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(level) self.level = level end
	function o:EnableMouse(value) self.mouse = value end
	function o:EnableMouseMotion(value) self.motion = value end
	function o:SetMouseClickEnabled(value) self.click = value end
	function o:RegisterForClicks(...) self.clicks = { ... } end
	function o:Show() self.shown = true end
	function o:Hide() local wasShown = self.shown; self.shown = false; if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(value) self.shown = value end
	function o:IsShown() return self.shown end
	function o:IsVisible() return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) end
	function o:IsMouseOver() return self.mouseOver or false end
	function o:GetCenter() return self.x or 0, self.y or 0 end
	function o:GetEffectiveScale() return 1 end
	function o:GetHeight() return self.height or 900 end
	function o:GetText() return self.text or "" end
	function o:ClearFocus() self.focused = false end
	function o:GetVerticalScroll() return self.offset or 0 end
	function o:SetVerticalScroll(offset) self.offset = offset end
	function o:UpdateScrollChildRect() end
	function o:HookScript(name, fn) self.scripts[name] = fn end
	function o:SetValue(value) self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:StartMoving() self.moving = true end
	function o:StopMovingOrSizing() self.moving = false end
	function o:SetCooldown(start, duration) self.start, self.duration, self.durationObject = start, duration, nil end
	function o:SetCooldownFromDurationObject(duration) self.durationObject = duration end
	function o:CreateAnimationGroup()
		local animation = Object(self)
		function animation:CreateAnimation() return Object(self) end
		function animation:Play() self.playing = true end
		function animation:Stop() self.playing = false end
		return animation
	end
	function o:SetAttribute() error("Display created secure/click action") end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^AddMask") or key:match("^RegisterForDrag")
			or key:match("^StartMoving") or key:match("^StopMoving") then return function() end end
	end })
end
local function Duration(ready) return { IsActive = function() if ready == secret then return secret end; return not ready end } end
local normal = { [11] = Duration(true), [12] = Duration(false) }
local charges, recharge, counts, itemCooldowns, inventory = {}, {}, { [100] = 3, [200] = 0 }, {}, { [13] = 200 }
local categorySources = {}
local requested, requests = {}, 0
local ns = { DB = { enableCustomUtility = false, customUtilityLocked = false,
	customUtilityLeftColumns = 2, customUtilityGroups = {} }, Features = {} }
ns.Features.DungeonPreparation = { GetBagItems = function() return { { id = 100, name = "Potion", icon = 1000, count = 3 } } end }
local env = setmetatable({
	CreateFrame = function(kind, _, parent, template)
		assert(not template or not template:find("Secure")); local frame = Object(parent); frame.kind = kind
		if kind == "Slider" then frame.Text, frame.Low, frame.High = Object(frame), Object(frame), Object(frame) end
		if kind == "CheckButton" then frame.Text = Object(frame) end
		return frame
	end,
	UIParent = Object(), EssentialCooldownViewer = {}, C_Timer = {
		After = function(_, callback) callbacks[#callbacks + 1] = callback end,
		NewTimer = function(delay, callback)
			local timer = { delay = delay, callback = callback, Cancel = function(self) self.cancelled = true end }
			timers[#timers + 1] = timer; return timer
		end,
	},
	UISpecialFrames = {},
	GetCursorPosition = function() return 200, 300 end,
	GetCursorInfo = function() return nil end,
	GameTooltip = { IsOwned = function(self, owner) return self.owner == owner end,
		SetOwner = function(self, owner) self.owner = owner end, Hide = function(self) self.owner = nil end,
		SetInventoryItem = function(self, unit, slot) assert(unit == "player"); self.slotID = slot end,
		SetItemByID = function(self, id) self.itemID = id end },
	InCombatLockdown = function() return combat end, GetTime = function() return now end,
	issecretvalue = function(value) return value == secret end,
	GetInventoryItemID = function(_, slot) return inventory[slot] end,
	GetInventoryItemCooldown = function(unit, slot) assert(unit == "player"); return unpack(itemCooldowns[inventory[slot]] or { 0, 0, true }) end,
	wipe = function(t) for key in pairs(t) do t[key] = nil end end,
	hooksecurefunc = function() error("Display hooked Blizzard frame/animation") end,
	Enum = { SpellBookSpellBank = { Player = 0 }, SpellBookItemType = { Spell = 1 } },
	C_Item = {
		GetItemNameByID = function(id) return id == 999 and nil or ("Item " .. id) end,
		GetItemIconByID = function(id) return id + 1000 end,
		GetItemCount = function(id) assert(id >= 100, "Category queried as individual item"); return counts[id] or 0 end,
		GetItemCooldown = function(id) return unpack(itemCooldowns[id] or { 0, 0, true }) end,
		RequestLoadItemDataByID = function(id) requested[id] = true; requests = requests + 1 end,
	},
	C_Spell = {
		GetSpellInfo = function(id) return { name = "Spell " .. id, iconID = id + 2000 } end,
		GetSpellCooldownDuration = function(_, ignoreGCD) assert(ignoreGCD == true); return normal[_] end,
		GetSpellCharges = function(id) return charges[id] end,
		GetSpellChargeDuration = function(id) return recharge[id] end,
		GetLastCategoryCooldownSource = function(id) return categorySources[id] end,
	},
	C_SpellBook = {
		IsSpellKnownOrInSpellBook = function(id) return id ~= 15 end,
		GetNumSpellBookSkillLines = function() return 1 end,
		GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 3 } end,
		GetSpellBookItemInfo = function(index) return { spellID = index + 10, itemType = 1, isPassive = index == 2, isOffSpec = index == 3 } end,
	},
}, { __index = _G }); env._G = env
local function Load(name) local chunk = assert(loadfile(root .. name)); setfenv(chunk, env); chunk("BetterUI", ns) end
Load("ReminderStyle.lua"); Load("CustomUtility.lua")
local feature = ns.Features.CustomUtility
local driver = objects[#objects]
local function Drain() local jobs = callbacks; callbacks = {}; for _, job in ipairs(jobs) do job() end end
local initial = #objects
assert(feature:AddEntry("left", "item", 100))
assert(feature:AddEntry("left", "spell", 11))
assert(not feature:AddEntry("left", "macro", 1) and not feature:AddEntry("left", "item", secret))
assert(not feature:AddEntry("left", "spell", "bad") and not feature:AddEntry("left", "item", 1e30))
assert(#objects == initial and not next(driver.events), "Disabled setup started runtime work")
feature:UpdateEntry("left", 1, { glow = "ready" })
feature:UpdateEntry("left", 2, { glow = "combatReady" })
ns.DB.enableCustomUtility = true; feature:RefreshSettings()
local left, right = feature.groups.left, feature.groups.right
local potion, spell = left.slots[1], left.slots[2]
assert(potion.icon.texture == 1100 and potion.count.text == 3 and potion.glowHost.alpha == 1)
assert(spell.icon.texture == 2011 and spell.glowHost.alpha == 0)
assert(not potion.frame.mouse and not potion.frame.motion and potion.frame.click == false and not potion.frame.scripts.OnClick)
ns.DB.customUtilityShowTooltips = true; feature:RefreshSettings()
potion.frame.scripts.OnEnter()
assert(potion.frame.motion and env.GameTooltip.owner == potion.frame and env.GameTooltip.itemID == 100)
ns.DB.customUtilityShowTooltips = false; feature:RefreshSettings()
assert(not potion.frame.motion and not env.GameTooltip.owner)
assert(left.host.width == 84 and left.host.height == 84 and right.slots[4].frame.alpha == 0.35)
assert(potion.cooldown.scripts.OnCooldownDone and driver.events.SPELL_UPDATE_COOLDOWN)
assert(left.host.points[1][2] == env.EssentialCooldownViewer and left.host.points[1][1] == "RIGHT")
local allocated = #objects
for _ = 1, 20 do driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN", secret) end
assert(#callbacks == 1, "Cooldown bursts did not coalesce")
combat = true; itemCooldowns[100] = { 90, 30, true }; Drain()
assert(potion.glowHost.alpha == 0 and potion.cooldown.duration == 30 and spell.glowHost.alpha == 1)
assert(potion.icon.desaturated and not spell.icon.desaturated, "Cooldown desaturation does not match ready/usable-charge state")
normal[11] = Duration(secret)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(spell.glowHost.alpha == secret, "Secret readiness was interpreted instead of passed directly to native alpha")
assert(spell.icon.desaturated == secret, "Secret cooldown state was not forwarded to native desaturation")
now = 121; potion.cooldown.scripts.OnCooldownDone(); Drain()
assert(potion.glowHost.alpha == 1, "Expired item cooldown did not restore ready glow without an event")
counts[100] = 0; driver.scripts.OnEvent(driver, "BAG_UPDATE_DELAYED"); Drain()
assert(potion.glowHost.alpha == 0 and potion.icon.desaturated and potion.count.text == 0)
counts[100] = 3; itemCooldowns[100] = { 0, 0, false }
driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain()
assert(potion.glowHost.alpha == 0, "Combat-locked consumable falsely glows ready")
itemCooldowns[100] = { secret, secret, true }
driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain()
assert(potion.glowHost.alpha == 0 and potion.cooldown.duration == 0)
charges[11] = { currentCharges = secret }; recharge[11] = Duration(false)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_CHARGES"); Drain()
assert(spell.count.text == secret and spell.cooldown.durationObject == recharge[11] and spell.glowHost.alpha == 0)
charges[11].currentCharges = 1; normal[11] = Duration(false)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_CHARGES"); Drain()
assert(spell.glowHost.alpha == 1, "Usable charge did not glow while the next charge recharges")
assert(#objects == allocated, "Cooldown refreshes allocate frames/animations")
local before = potion.entry
feature:UpdateEntry("left", 1, { glow = "always", pulse = true })
assert(feature._pending and potion.entry == before and not potion.pulse, "Combat edit mutated live layout/config snapshot")
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED")
assert(potion.entry ~= before and potion.entry.glow == "always" and potion.pulse.playing)
assert(potion.glowHost.alpha == 1, "Always glow incorrectly depends on readable cooldown data")
local pulse = potion.pulse
feature:RefreshSettings(); assert(potion.pulse == pulse, "Settings refresh leaked animation groups")
ns.DB.customUtilityLocked = true; ns.DB.customUtilityLeftColumns = 1; feature:RefreshSettings()
assert(left.host.width == 40 and left.host.height == 84 and not left.header.shown and not right.host.shown)
assert(not left.slots[3].frame.shown)
left.host.x, left.host.y = 50, -80
left.header.scripts.OnDragStop()
assert(feature:GetGroup("left").position.x == 50)
feature:RefreshSettings(); assert(left.host.points[1][1] == "CENTER" and left.host.points[1][4] == 50)
feature:ResetPosition("left"); assert(left.host.points[1][1] == "RIGHT")
feature:MoveEntry("left", 1, 1)
assert(feature:GetGroup("left").entries[2].id == 100)
feature:RemoveEntry("left", 1)
assert(#feature:GetGroup("left").entries == 1 and left.slots[1].entry.id == 100 and not left.slots[2].frame.shown)
local bag = feature:GetBagItems()
local picked = {}; for _, item in ipairs(bag) do picked[item.id] = item end
assert(#bag == 3 and picked[100] and picked[13].kind == "slot" and picked[13].equipped and picked[14].kind == "slot")
ns.DB.customUtilityRightEnabled = true
assert(feature:AddEntry("right", "item", 200))
feature:UpdateEntry("right", 1, { glow = "ready" })
local trinket = right.slots[1]
assert(trinket.entry.id == 200 and not trinket.icon.desaturated and trinket.glowHost.alpha == 1,
	"Equipped item with no bag copy is unavailable")
assert(feature:TrackEntrySlot("right", 1, 13) and trinket.entry.kind == "slot" and trinket.entry.glow == "ready")
assert(trinket.icon.texture == 1200 and trinket.count.text == "" and trinket.glowHost.alpha == 1)
ns.DB.customUtilityShowTooltips = true; feature:RefreshSettings(); trinket.frame.scripts.OnEnter()
assert(env.GameTooltip.slotID == 13)
ns.DB.customUtilityShowTooltips = false; feature:RefreshSettings()
itemCooldowns[200] = { now - 5, 60, true }
driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.cooldown.duration == 60 and trinket.icon.desaturated and trinket.glowHost.alpha == 0)
feature:UpdateEntry("right", 1, { glow = "brief" })
local beforeSwapTimers = #timers
combat = true
inventory[13] = 201; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.entry.kind == "slot" and trinket.entry.id == 13 and trinket.icon.texture == 1201
	and trinket.cooldown.duration == 0 and not trinket.icon.desaturated and trinket.glowHost.alpha == 0
	and #timers == beforeSwapTimers, "Trinket swap kept old artwork/cooldown or manufactured a ready-transition glow")
inventory[13] = secret; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.icon.desaturated and trinket.glowHost.alpha == 0 and trinket.cooldown.duration == 0,
	"Restricted equipped identity was queried as an item or shown ready")
inventory[13] = nil; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.icon.desaturated and trinket.glowHost.alpha == 0)
inventory[13], itemCooldowns[200] = 200, nil
driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.icon.texture == 1200 and not trinket.icon.desaturated)
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
for index = 2, 16 do assert(feature:AddEntry("right", "spell", 11)) end
assert(not feature:AddEntry("right", "item", 100) and #feature:GetGroup("right").entries == 16,
	"Group entry limit was not enforced")
assert(#feature:GetConsumables() == 4 and not feature:AddEntry("left", "category", 123456))
assert(feature:AddEntry("left", "category", 30))
feature:UpdateEntry("left", 2, { glow = "ready" })
local generic = left.slots[2]
assert(generic.icon.texture == "Interface/ICONS/inv_12_profession_alchemy_lightpotion_orange" and generic.count.text == "" and generic.glowHost.alpha == 1,
	"Generic native category does not show ready/no-count presentation")
local _, combatIcon = feature:GetEntryInfo("category", 4)
assert(combatIcon == "Interface/ICONS/inv_12_profession_alchemy_lightpotion_yellow", "Combat potion is not Light's Potential artwork")
categorySources[30] = 12
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(generic.cooldown.durationObject == normal[12] and generic.glowHost.alpha == 0)
categorySources[30] = 11; normal[11] = Duration(true)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(generic.glowHost.alpha == 1, "Different potion spell in the same category did not share tracking")
categorySources[30] = secret; normal[secret] = Duration(secret)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(generic.cooldown.durationObject == normal[secret] and generic.glowHost.alpha == secret,
	"Restricted native category source was interpreted rather than forwarded to duration API")
assert(generic.icon.desaturated == secret)
ns.DB.customUtilityModernPotionIcons = false; feature:RefreshSettings()
assert(generic.icon.texture == "Interface/ICONS/INV_POTION_54", "Native potion artwork opt-out failed")
categorySources[30] = 12; feature:UpdateEntry("left", 2, { glow = "brief" })
local beforeBrief = #timers
categorySources[30] = nil
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(generic.glowHost.alpha == 1 and #timers == beforeBrief + 1 and timers[#timers].delay == 3)
local brief = timers[#timers]
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(#timers == beforeBrief + 1, "Every ready refresh restarts brief glow")
brief.callback(); assert(generic.glowHost.alpha == 0)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(generic.glowHost.alpha == 0, "Brief glow reappeared without a cooldown transition")
categorySources[30] = 12; driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
categorySources[30] = secret; generic.cooldown.scripts.OnCooldownDone(); Drain()
local restrictedBrief = timers[#timers]
assert(restrictedBrief ~= brief and generic.glowHost.alpha == secret, "Native completion did not arm a secret-safe brief glow")
feature:UpdateEntry("left", 2, { glow = "off" })
assert(restrictedBrief.cancelled and generic.glowHost.alpha == 0)
restrictedBrief.callback(); assert(generic.glowHost.alpha == 0, "Canceled brief timer changed rebound slot")
categorySources[30] = nil; feature:UpdateEntry("left", 2, { glow = "brief", pulse = true })
assert(not generic.flashTimer and generic.glowHost.alpha == 0 and not generic.pulse.playing,
	"Already-ready setup flashes or runs an idle brief animation")
ns.DB.customUtilityReadyGlowSeconds = 5
categorySources[30] = 12; driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
categorySources[30] = nil; driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
local finalBrief = generic.flashTimer
assert(finalBrief.delay == 5 and generic.pulse.playing)
local spells = feature:GetSpells(); assert(#spells == 1 and spells[1].id == 11)
combat = true; assert(#feature:GetSpells() == 0)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN")
ns.DB.enableCustomUtility = false; feature:RefreshSettings(); Drain()
assert(not left.host.shown and not next(driver.events) and not pulse.playing, "Disabled feature retained work")
assert(finalBrief.cancelled and not generic.pulse.playing, "Disabling retained brief glow timer/animation")
local afterDisable = #objects
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN")
assert(#callbacks == 0 and #objects == afterDisable)
combat = false
local editor = feature:OpenEditor()
editor.viewport.mouseOver = true
local allocatedEditor = #objects
assert(#editor.boards.left.buttons == 17 and #editor.boards.right.buttons == 17)
assert(editor.boards.left.buttons[1].entry.id == feature:GetGroup("left").entries[1].id)
local sourceButton, targetButton = editor.boards.left.buttons[1], editor.boards.right.buttons[1]
local savedBeforeFull = ns.DB.customUtilityGroups
sourceButton.scripts.OnDragStart(); assert(editor.ghost.shown and editor.ghost.moving)
targetButton.mouseOver = true; sourceButton.scripts.OnDragStop(); targetButton.mouseOver = false; Drain()
assert(ns.DB.customUtilityGroups == savedBeforeFull and not editor.ghost.shown, "Full destination lost or duplicated entries")
feature:RemoveEntry("right", 16)
local movedID = feature:GetGroup("left").entries[1].id
sourceButton.scripts.OnDragStart()
targetButton.mouseOver = true; sourceButton.scripts.OnDragStop(); targetButton.mouseOver = false
sourceButton.scripts.OnClick(sourceButton)
assert(not editor.index, "Drag release selected an icon unexpectedly")
Drain()
assert(feature:GetGroup("right").entries[1].id == movedID and #feature:GetGroup("left").entries == 1
	and #feature:GetGroup("right").entries == 16, "Cross-group transfer did not preserve entries/order")
local oldSecond = feature:GetGroup("right").entries[2].id
local expected = feature:GetGroup("right").entries[1]
assert(feature:TransferEntry("right", 1, "right", 3, expected))
assert(feature:GetGroup("right").entries[3].id == movedID and feature:GetGroup("right").entries[1].id == oldSecond,
	"Within-group drag swaps instead of shifting into desired position")
local stale = feature:GetGroup("right").entries[1]
feature:UpdateEntry("right", 1, { glow = "always" })
assert(not feature:TransferEntry("right", 1, "left", 1, stale), "Stale drag silently moved a different/newly configured entry")
sourceButton = editor.boards.right.buttons[1]
local beforeCancel = ns.DB.customUtilityGroups
sourceButton.scripts.OnDragStart(); sourceButton.scripts.OnDragStop(); Drain()
assert(ns.DB.customUtilityGroups == beforeCancel and not editor.ghost.shown and not editor.ghost.moving, "Outside drop changed setup or retained ghost")
sourceButton.scripts.OnDragStart(); editor.window:Hide()
assert(not editor.ghost.shown and not editor.ghost.moving and ns.DB.customUtilityGroups == beforeCancel, "Closing editor did not cancel drag")
assert(feature:OpenEditor() == editor and #objects == allocatedEditor,
	"Arrangement editor leaked frames on reuse")
editor.boards.right.buttons[2].scripts.OnClick(editor.boards.right.buttons[2])
assert(editor.selected == "right" and editor.index == 2)
local newGroup = assert(feature:AddGroup())
assert(feature:GetGroupName(newGroup) == "Group 3" and editor.boards[newGroup])
assert(feature:AddEntry(newGroup, "spell", 11))
assert(not feature:RemoveGroup(newGroup), "Removing nonempty group discarded entries")
feature:SetGroupLayout(newGroup, { size = 48, columns = 1, spacing = 0 })
assert(feature:GetGroupLayout(newGroup).size == 48 and feature:GetGroupLayout(newGroup).spacing == 0)
sourceButton = editor.boards[newGroup].buttons[1]
sourceButton.scripts.OnDragStart()
assert(editor.release.events.GLOBAL_MOUSE_UP)
editor.boards.left.buttons[1].mouseOver = true
editor.release.scripts.OnEvent(editor.release, "GLOBAL_MOUSE_UP", "LeftButton")
editor.boards.left.buttons[1].mouseOver = false; Drain()
assert(#feature:GetGroup(newGroup).entries == 0 and not next(editor.release.events) and not editor.ghost.shown,
	"Global release did not complete transfer/clear drag listener")
assert(feature:RemoveGroup(newGroup) and not editor.boards[newGroup].frame.shown)
editor.selected, editor.index = "left", nil; editor.refresh()
local beforeAdd = #feature:GetGroup("left").entries
editor.loadChoices("category")
editor.search:SetText("health"); editor.search.scripts.OnTextChanged(editor.search)
assert(editor.choiceRows[1].choice.id == 30 and #editor.choiceRows == 6)
editor.choiceRows[1].scripts.OnClick(editor.choiceRows[1])
assert(#feature:GetGroup("left").entries == beforeAdd + 1 and editor.index == beforeAdd + 1,
	"Integrated search does not add/select in the chosen group")
editor.controls.sliders[1].widget:SetValue(47)
assert(feature:GetGroupLayout("left").size == 47, "Manager appearance control did not save group size")
editor.controls.shown:SetChecked(false); editor.controls.shown.scripts.OnClick(editor.controls.shown)
assert(feature:GetGroupLayout("left").enabled == false)
local cursorCleared = 0
env.GetCursorInfo = function() return "item", 100 end
env.ClearCursor = function() cursorCleared = cursorCleared + 1 end
editor.boards.left.frame.scripts.OnReceiveDrag(); Drain()
assert(cursorCleared == 1 and feature:GetGroup("left").entries[#feature:GetGroup("left").entries].id == 100)
env.GetCursorInfo = function() return "macro", 1 end
assert(not feature:AddFromCursor("left") and cursorCleared == 1, "Unsupported cursor was consumed")
env.GetCursorInfo = function() return nil end
ns.DB.enableCustomUtility = true; feature:RefreshSettings()
local liveGroup = assert(feature:AddGroup())
assert(feature:AddEntry(liveGroup, "item", 100) and feature.groups[liveGroup].host.shown)
feature:SetGroupLayout(liveGroup, { enabled = false }); assert(not feature.groups[liveGroup].host.shown)
feature:SetGroupLayout(liveGroup, { enabled = true }); assert(feature.groups[liveGroup].host.shown)
feature:RemoveEntry(liveGroup, 1); assert(feature:RemoveGroup(liveGroup))
assert(not feature.groups[liveGroup].host.shown, "Removed dynamic group left a live display")
ns.DB.enableCustomUtility = false; feature:RefreshSettings()
ns.DB.customUtilityGroups = { left = { entries = { { kind = "category", id = 30, glow = "brief", pulse = true } } }, right = { entries = {} } }
ns.DB.customUtilityGroupOrder = { "left", "right" }; ns.DB.enableCustomUtility = true
categorySources[30] = 12; feature:RefreshSettings()
categorySources[30] = nil; driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
local oldProfileTimer = assert(feature.groups.left.slots[1].flashTimer)
editor.boards.left.buttons[1].scripts.OnDragStart(); assert(editor.ghost.shown)
ns.GetCustomUtilitySpecialization = function() return 269, "Windwalker" end
ns.DB.customUtilityGroups = { left = { position = { x = 120, y = -180 }, entries = { { kind = "slot", id = 14, glow = "ready", pulse = false } } }, right = { entries = {} } }
inventory[14] = 300
combat = true; feature:RefreshSpecialization()
assert(oldProfileTimer.cancelled and not editor.ghost.shown and not next(editor.release.events)
	and not left.host.shown and feature._pending and left.slots[1].entry == nil,
	"Spec switch retained old timer/drag/runtime during deferred setup")
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED")
assert(left.host.shown and left.host.points[1][4] == 120 and left.slots[1].entry.kind == "slot"
	and left.slots[1].entry.id == 14 and left.slots[1].icon.texture == 1300 and left.slots[1].glowHost.alpha == 1,
	"New specialization did not restore its position and equipment-slot tracking")
oldProfileTimer.callback(); assert(left.slots[1].glowHost.alpha == 1)
assert(editor.boards.left.buttons[1].entry.id == 14 and editor.index == nil)
ns.DB.enableCustomUtility = false; feature:RefreshSpecialization()
assert(not feature._enabled and not next(driver.events) and not left.host.shown)
editor.loadChoices("item"); editor.search:SetText("Trinket 1"); editor.search.scripts.OnTextChanged(editor.search)
assert(editor.choiceRows[1].choice.kind == "slot" and editor.choiceRows[1].choice.id == 13)
editor.choiceRows[1].scripts.OnClick(editor.choiceRows[1])
assert(feature:GetGroup("left").entries[editor.index].kind == "slot" and feature:GetGroup("left").entries[editor.index].id == 13,
	"Selecting equipped trinket in manager saved the current item instead of its slot")
assert(not env.MouseIsOver, "Regression fixture incorrectly supplies removed WoW global")
assert(#env.UISpecialFrames == 1 and not feature._enabled and not next(driver.events), "Disabled arrangement setup started runtime work")
assert(not Read(root .. "CustomUtility.lua"):find('"OnUpdate"', 1, true)
	and not Read(root .. "CustomUtility.lua"):find("NewTicker", 1, true))
print("PASS custom utility: items/spells/categories/equipment slots, combat gear swaps, secret guards, glow lifecycles, group/drag editor, spec cleanup/deferred recovery and picker tracking")
