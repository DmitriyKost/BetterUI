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
	function o:UnregisterEvent(key) self.events[key] = nil end
	function o:UnregisterAllEvents() self.events = {} end
	function o:CreateTexture() return Object(self) end
	function o:CreateMaskTexture() return Object(self) end
	function o:CreateFontString() return Object(self) end
	function o:GetParent() return self.parent end
	function o:RemoveMaskTexture() end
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
	function o:SetSwipeColor(...) self.swipeColor = { ... } end
	function o:GetFrameLevel() return self.level end
	function o:SetFrameLevel(level) self.level = level end
	function o:Raise() self.raised = true end
	function o:EnableMouse(value) self.mouse = value end
	function o:EnableKeyboard(value) self.keyboard = value end
	function o:SetPropagateKeyboardInput(value) assert(not combat); self.propagate = value end
	function o:EnableMouseMotion(value) self.motion = value end
	function o:SetMouseClickEnabled(value) self.click = value end
	function o:RegisterForClicks(...) self.clicks = { ... } end
	function o:Show() local wasShown = self.shown; self.shown = true; if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end end
	function o:Hide() local wasShown = self.shown; self.shown = false; if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetShown(value) self.shown = value end
	function o:IsShown() return self.shown end
	function o:IsVisible() return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible()) end
	function o:IsMouseOver() return self.mouseOver or false end
	function o:GetCenter() return self.x or 0, self.y or 0 end
	function o:GetEffectiveScale() return 1 end
	function o:GetHeight() return self.height or 900 end
	function o:GetWidth() return self.width or 1200 end
	function o:SetScale(scale) self.scale = scale end
	function o:GetText() return self.text or "" end
	function o:ClearFocus() self.focused = false end
	function o:GetVerticalScroll() return self.offset or 0 end
	function o:SetVerticalScroll(offset) self.offset = offset end
	function o:UpdateScrollChildRect() end
	function o:SetScrollChild(child) self.scrollChild = child end
	function o:GetVerticalScrollRange() return math.max(0, (self.scrollChild and self.scrollChild:GetHeight() or 0) - self:GetHeight()) end
	function o:HookScript(name, fn) self.scripts[name] = fn end
	function o:SetValue(value) self.valueWrites = (self.valueWrites or 0) + 1; self.value = value; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end end
	function o:SetChecked(value) self.checked = value end
	function o:GetChecked() return self.checked end
	function o:StartMoving() self.moving = true end
	function o:StopMovingOrSizing() self.moving = false end
	function o:SetCooldown(start, duration) self.start, self.duration, self.durationObject = start, duration, nil end
	function o:SetCooldownFromDurationObject(duration, clearIfZero)
		assert(clearIfZero == nil, 'Used clearIfZero as an unverified fallback/source-selection mechanism')
		self.durationWrites = (self.durationWrites or 0) + 1
		self.durationObject = duration
		if self.notifyOnApply and self.scripts.OnCooldownDone then self.scripts.OnCooldownDone(self) end
	end
	function o:CreateAnimationGroup()
		local animation = Object(self)
		function animation:CreateAnimation() return Object(self) end
		function animation:Play() self.playing = true end
		function animation:Stop() self.playing = false end
		return animation
	end
	function o:SetAttribute(key, value)
		assert(key == "ping-receiver" and type(value) == "boolean", "Display created secure/click action")
		assert(not combat, "Ping receiver attributes changed in combat")
		self.attributes = self.attributes or {}; self.attributes[key] = value
	end
	function o:ClearAttribute(key)
		assert(key == "ping-receiver" and not combat, "Display cleared a secure action or changed ping attributes in combat")
		self.attributes = self.attributes or {}; self.attributes[key] = nil
	end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key:match("^AddMask") or key:match("^RegisterForDrag")
			or key:match("^StartMoving") or key:match("^StopMoving") then return function() end end
	end })
end
local function Duration(ready) return { nativeZero = ready == true, IsActive = function() if ready == secret then return secret end; return not ready end } end
local normal = { [11] = Duration(true), [12] = Duration(false) }
local charges, recharge, counts, itemCooldowns, inventory = {}, {}, { [100] = 3, [200] = 0 }, {}, { [13] = 200 }
local categorySources = {}
local bagScans = 0
local scrollVisibilityPasses = 0
local requested, requests = {}, 0
local ns = { DB = { enableCustomUtility = false, customUtilityLocked = false,
	customUtilityLeftColumns = 2, customUtilityGroups = {} }, Features = {} }
local potionLayers, potionApplications = {}, 0
ns.CustomUtilityPotionAura = {
	Apply = function(_, slot) potionLayers[slot] = slot.entry ~= nil; potionApplications = potionApplications + 1 end,
	Stop = function(_, slot) potionLayers[slot] = nil end,
}
ns.Features.DungeonPreparation = { GetBagItems = function() bagScans = bagScans + 1; return { { id = 100, name = "Potion", icon = 1000, count = 3 } } end }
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
	ScrollFrame_OnScrollRangeChanged = function(scroll, _, range)
		assert(scroll.scrollBarHideable == true, "Editor scrollbar not configured as hideable")
		scrollVisibilityPasses = scrollVisibilityPasses + 1
		scroll.barShown = range > 0
	end,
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
	C_PingSecure = setmetatable({}, { __index = function() return function() error("Display sent a protected ping directly") end end }),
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
local squareMode = arg[2] == "square"
if squareMode then
	ns.DB.squareCooldownIcons, ns.DB.squareCooldownIconBorders = true, true
end
Load("Modules/Appearance/SquareCooldownIcons.lua")
Load("Modules/Reminders/ReminderStyle.lua"); Load("Modules/Cooldowns/CustomUtility.lua")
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
if squareMode then
	for _, slot in ipairs({ potion, spell }) do
		assert(slot.count:GetParent():GetFrameLevel() > slot.glow:GetFrameLevel(),
			'Custom Utility counts render beneath the square border/halo')
		local point = slot.count.points[1]
		assert(point[1] == 'BOTTOMRIGHT' and point[2] == -2 and point[3] == 2,
			'Counter layering changed its corner inset')
		assert(slot.cooldown.target == slot.icon, 'Custom Utility cooldown still covers the full, uninset frame')
	end
end
local function AssertPing(slot, field, id)
	assert(slot.frame:GetAllowRadialWheel() == false, "Spell/item icon enables the world radial wheel")
	assert(slot.frame:GetIsPingable() == (field ~= nil), "Wrong native ping eligibility")
	local info = slot.frame:GetTargetInfo()
	if field then
		assert(info[field] == id, "Ping identifies the wrong entry")
		local count = 0; for _ in pairs(info) do count = count + 1 end
		assert(count == 1, "Ping includes stale or unnecessary target metadata")
		info[field] = -1
		assert(slot.frame:GetTargetInfo()[field] == id, "Native ping caller can mutate our entry metadata")
	else assert(next(info) == nil, "Invalid or hidden entry still exports a ping target") end
	assert(not slot.frame.mouse and slot.frame.click == false and not slot.frame.scripts.OnClick,
		"Ping support intercepted ordinary icon clicks")
end
assert(potion.frame.attributes["ping-receiver"] and spell.frame.attributes["ping-receiver"])
AssertPing(potion, "itemID", 100); AssertPing(spell, "spellID", 11)
AssertPing(right.slots[4]); assert(right.slots[4].frame.attributes["ping-receiver"] == nil, "Placeholder intercepts world pings")
local pingEntry = spell.entry
spell.entry = { kind = "spell", id = secret }; AssertPing(spell)
spell.entry = { kind = "category", id = 123456 }; AssertPing(spell)
spell.entry = pingEntry
assert(potion.icon.texture == 1100 and potion.count.text == 3 and potion.glowHost.alpha == 1)
assert(spell.icon.texture == 2011 and spell.glowHost.alpha == 0)
assert(not potion.frame.mouse and not potion.frame.motion and potion.frame.click == false and not potion.frame.scripts.OnClick)
ns.DB.customUtilityShowTooltips = true; feature:RefreshSettings()
potion.frame.scripts.OnEnter()
assert(potion.frame.motion and env.GameTooltip.owner == potion.frame and env.GameTooltip.itemID == 100)
ns.DB.customUtilityShowTooltips = false; feature:RefreshSettings()
assert(not potion.frame.motion and not env.GameTooltip.owner)
AssertPing(potion, "itemID", 100); AssertPing(spell, "spellID", 11)
assert(left.host.width == 80 and left.host.height == 80 and right.slots[4].frame.alpha == 0.35)
local leftConfig = feature:GetGroup('left')
local previousSpacing = leftConfig.spacing
for _, gap in ipairs({ 0, 1, 2, 4, 8 }) do
	leftConfig.spacing = gap; feature:RefreshSettings()
	local second = left.slots[2].frame.points[1]
	assert(second[4] == 40 + gap - 4, 'Custom Utility pitch does not match native CDM negative padding')
	-- Both native rounded masks and the Custom Utility square crop reserve
	-- two units on each edge. The resulting visible gap must equal the slider.
	assert(second[4] - 40 + 4 == gap, 'Zero spacing retained an implicit artwork gap')
end
leftConfig.spacing = previousSpacing; feature:RefreshSettings()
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
AssertPing(spell, "spellID", 11) -- Identity is public even when cooldown data is restricted.
now = 121; potion.cooldown.scripts.OnCooldownDone(); Drain()
assert(potion.glowHost.alpha == 1, "Expired item cooldown did not restore ready glow without an event")
counts[100] = 0; driver.scripts.OnEvent(driver, "BAG_UPDATE_DELAYED"); Drain()
assert(potion.glowHost.alpha == 0 and potion.icon.desaturated and potion.count.text == 0)
AssertPing(potion, "itemID", 100) -- Native ping validation handles item availability.
counts[100] = 3; itemCooldowns[100] = { 0, 0, false }
driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain()
assert(potion.glowHost.alpha == 0, "Combat-locked consumable falsely glows ready")
itemCooldowns[100] = { secret, secret, true }
driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain()
assert(potion.glowHost.alpha == 0 and potion.cooldown.duration == 0)
normal[99999] = Duration(true)
env.C_Spell.GetOverrideSpell = function(id) return id == 11 and 99999 or id end
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(spell.cooldown.durationObject == normal[99999], 'Spell cooldown used inactive base ID instead of its current override')
env.C_Spell.GetOverrideSpell = function() return secret end
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN"); Drain()
assert(spell.cooldown.durationObject == normal[11], 'Private override was inspected or replaced a usable base query')
env.C_Spell.GetOverrideSpell = nil
charges[11] = { currentCharges = secret, maxCharges = 2 }; recharge[11] = Duration(false)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_CHARGES"); Drain()
assert(spell.count.text == secret and spell.cooldown.durationObject == recharge[11] and spell.glowHost.alpha == 0)
charges[11].currentCharges = 1; normal[11] = Duration(false)
driver.scripts.OnEvent(driver, "SPELL_UPDATE_CHARGES"); Drain()
assert(spell.glowHost.alpha == 1, "Usable charge did not glow while the next charge recharges")
assert(spell.count.text == 1, 'One remaining charge out of two was incorrectly hidden')
assert(spell.cooldown.swipeColor[4] == .5 and not spell.icon.desaturated,
	'Usable charge still has a dark recharge swipe or gray icon')
charges[11].maxCharges = 1
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.count.text == '', 'Single-use bookkeeping charge leaked as a stack label')
recharge[11] = Duration(true)
local priorWrites = spell.cooldown.durationWrites
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
assert(spell.cooldown.durationObject == normal[11] and spell.icon.desaturated == true and spell.glowHost.alpha == 0,
	'Single-charge bookkeeping hid a real cooldown behind an empty recharge and marked the spell ready')
assert(spell.cooldown.durationWrites == priorWrites + 1, 'Cooldown/recharge sources were layered onto the widget rather than selected')
charges[11].currentCharges = 0
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.cooldown.durationObject == normal[11], 'Inactive recharge overwrote the active cooldown for a spent single charge')
recharge[11] = Duration(secret)
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.cooldown.durationObject == normal[11], 'Private one-charge recharge displaced an active ordinary cooldown')
normal[11] = Duration(true)
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.cooldown.durationObject == recharge[11], 'Private recharge was discarded when it was the only active source')
charges[11].currentCharges = 0; recharge[11] = Duration(false); normal[11] = Duration(true)
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.cooldown.durationObject == recharge[11] and spell.icon.desaturated == true and spell.glowHost.alpha == 0,
	'One-charge spell with active recharge but no ordinary cooldown lost its cooldown display')
charges[11].currentCharges = 1; normal[11] = Duration(false)
charges[11].maxCharges = secret
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
assert(spell.count.text == '', 'Unknown maximum charge count was interpreted')
assert(spell.glowHost.alpha == 0, 'Unknown maximum charge count produced a definite ready glow')
local previousGlow = spell.entry.glow
spell.entry.glow, spell.cooldown.notifyOnApply = 'brief', true
charges[11].maxCharges = 1; normal[11] = Duration(secret)
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_COOLDOWN'); Drain()
assert(not spell.flashActive, 'Applying cooldown sources generated a false native-completion ready flash')
spell.entry.glow, spell.cooldown.notifyOnApply = previousGlow, nil
normal[11] = Duration(false)
charges[11].maxCharges = 2
driver.scripts.OnEvent(driver, 'SPELL_UPDATE_CHARGES'); Drain()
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
assert(left.host.width == 40 and left.host.height == 80 and not left.header.shown and not right.host.shown)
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
AssertPing(left.slots[1], "itemID", 100); AssertPing(left.slots[2])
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
AssertPing(trinket, "itemID", 200)
ns.DB.customUtilityShowTooltips = true; feature:RefreshSettings(); trinket.frame.scripts.OnEnter()
assert(env.GameTooltip.slotID == 13)
ns.DB.customUtilityShowTooltips = false; feature:RefreshSettings()
itemCooldowns[200] = { now - 5, 60, true }
driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.cooldown.duration == 60 and trinket.icon.desaturated and trinket.glowHost.alpha == 0)
feature:UpdateEntry("right", 1, { glow = "brief" })
local beforeSwapTimers = #timers
combat = true
inventory[13] = 201; AssertPing(trinket, "itemID", 201) -- Before any equipment event/refresh.
inventory[13] = 201; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.entry.kind == "slot" and trinket.entry.id == 13 and trinket.icon.texture == 1201
	and trinket.cooldown.duration == 0 and not trinket.icon.desaturated and trinket.glowHost.alpha == 0
	and #timers == beforeSwapTimers, "Trinket swap kept old artwork/cooldown or manufactured a ready-transition glow")
inventory[13] = secret; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
AssertPing(trinket)
assert(trinket.icon.desaturated and trinket.glowHost.alpha == 0 and trinket.cooldown.duration == 0,
	"Restricted equipped identity was queried as an item or shown ready")
inventory[13] = nil; driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
AssertPing(trinket)
assert(trinket.icon.desaturated and trinket.glowHost.alpha == 0)
inventory[13], itemCooldowns[200] = 200, nil
driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13); Drain()
assert(trinket.icon.texture == 1200 and not trinket.icon.desaturated)
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
local function CooldownEvent() driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain() end
local beforeGCD = #timers
itemCooldowns[200] = { now, 1.5, true, true }; CooldownEvent()
assert(not trinket.icon.desaturated and trinket.cooldown.duration == 0 and trinket.lastReady == true,
	"GCD-only trinket cooldown was treated as a real cooldown")
itemCooldowns[200] = nil; CooldownEvent()
assert(#timers == beforeGCD and not trinket.flashActive, "GCD completion manufactured a ready glow")
itemCooldowns[200] = { now - 5, 4, true, false }; CooldownEvent()
assert(#timers == beforeGCD, "Already expired real cooldown manufactured a transition")
itemCooldowns[200] = { now, 10, true, false }; CooldownEvent()
assert(trinket.icon.desaturated and trinket.lastReady == false and trinket.cooldown.duration == 10)
itemCooldowns[200] = nil; CooldownEvent()
assert(#timers == beforeGCD + 1 and trinket.flashActive, "Real trinket cooldown completion lost ready notification")
timers[#timers].callback()
itemCooldowns[200] = { now, 1.5, true, secret }; CooldownEvent()
assert(trinket.lastReady == nil and not trinket.flashActive and trinket.glowHost.alpha == 0,
	"Restricted GCD flag was compared or used to guess readiness")
itemCooldowns[200] = nil; CooldownEvent()
assert(#timers == beforeGCD + 1, "Recovery from unknown GCD state manufactured a ready notification")
itemCooldowns[200] = { 0, 0, secret, false }; CooldownEvent()
assert(trinket.lastReady == nil and not trinket.flashActive, "Restricted enabled flag was treated as an actual cooldown")
itemCooldowns[200] = nil; CooldownEvent()
assert(#timers == beforeGCD + 1, "Recovery from restricted enabled flag manufactured ready notification")
for index = 2, 16 do assert(feature:AddEntry("right", "spell", 11)) end
assert(not feature:AddEntry("right", "item", 100) and #feature:GetGroup("right").entries == 16,
	"Group entry limit was not enforced")
assert(#feature:GetConsumables() == 4 and not feature:AddEntry("left", "category", 123456))
assert(feature:AddEntry("left", "category", 30))
feature:UpdateEntry("left", 2, { glow = "ready" })
local generic = left.slots[2]
AssertPing(generic, "spellCategoryID", 30)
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
AssertPing(generic, "spellCategoryID", 30)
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
AssertPing(potion); AssertPing(generic); AssertPing(trinket)
assert(finalBrief.cancelled and not generic.pulse.playing, "Disabling retained brief glow timer/animation")
local afterDisable = #objects
driver.scripts.OnEvent(driver, "SPELL_UPDATE_COOLDOWN")
assert(#callbacks == 0 and #objects == afterDisable)
combat = true
local beforeBlockedOpen = #objects
assert(feature:OpenEditor() == nil and #objects == beforeBlockedOpen, "Combat open allocated manager UI")
combat = false
local editor = feature:OpenEditor('right')
assert(editor.selected == 'right' and editor.index == nil, 'Initial manager open ignored requested group')
editor.viewport.mouseOver = true
assert(scrollVisibilityPasses == 3 and not editor.viewport.barShown,
	"Zero-range group scrollbar was not explicitly hidden after template OnLoad")
local paneRight = editor.viewport.points[2][4]
local inspectorLeft = 960 - 34 - 314
assert(paneRight + 6 + 16 < inspectorLeft, "Group scrollbar/arrows overlap inspector controls")
assert(editor.boards.right.frame.points[1][4] + editor.boards.right.frame.width <= editor.viewport.scrollChild.width,
	"Narrower group pane clips the second board")
editor.viewport.height = 180
env.ScrollFrame_OnScrollRangeChanged(editor.viewport, 0, editor.viewport:GetVerticalScrollRange())
assert(editor.viewport.barShown, "Needed group scrollbar was removed instead of made conditional")
editor.viewport.height = 900
env.ScrollFrame_OnScrollRangeChanged(editor.viewport, 0, editor.viewport:GetVerticalScrollRange())
assert(not editor.viewport.barShown)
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
assert(editor.selected == "right" and editor.index == 1 and targetButton.selection.shown,
	"Successful cross-group drop did not follow moved entry or the release click overwrote selection")
Drain()
assert(feature:GetGroup("right").entries[1].id == movedID and #feature:GetGroup("left").entries == 1
	and #feature:GetGroup("right").entries == 16, "Cross-group transfer did not preserve entries/order")
local oldSecond = feature:GetGroup("right").entries[2].id
local expected = feature:GetGroup("right").entries[1]
assert(feature:TransferEntry("right", 1, "right", 3, expected))
assert(feature:GetGroup("right").entries[3].id == movedID and feature:GetGroup("right").entries[1].id == oldSecond,
	"Within-group drag swaps instead of shifting into desired position")
local movedButton, destinationButton = editor.boards.right.buttons[3], editor.boards.left.buttons[1]
movedButton.scripts.OnClick(movedButton)
local selectedBeforeDrag = movedButton.entry
movedButton.scripts.OnDragStart(); destinationButton.mouseOver = true
movedButton.scripts.OnDragStop(); destinationButton.mouseOver = false; Drain()
assert(editor.selected == "left" and editor.index == 1 and destinationButton.selection.shown
	and feature:GetGroup("left").entries[1].id == selectedBeforeDrag.id,
	"Dragging the selected icon kept the highlight/inspector on the old group")
local reorderSource, reorderTarget = editor.boards.left.buttons[1], editor.boards.left.buttons[2]
reorderSource.scripts.OnDragStart(); reorderTarget.mouseOver = true
reorderSource.scripts.OnDragStop(); reorderTarget.mouseOver = false; Drain()
assert(editor.selected == "left" and editor.index == 2 and reorderTarget.selection.shown
	and not reorderSource.selection.shown and feature:GetGroup("left").entries[2].id == selectedBeforeDrag.id,
	"Within-group reorder leaves inspector/highlight on a different ability")
-- Dropping on the board (not an icon) appends and selects the final index.
local appendSource, appendBoard = editor.boards.left.buttons[2], editor.boards.right.frame
appendSource.scripts.OnDragStart(); appendBoard.mouseOver = true
appendSource.scripts.OnDragStop(); appendBoard.mouseOver = false; Drain()
assert(editor.selected == "right" and editor.index == #feature:GetGroup("right").entries
	and editor.boards.right.buttons[editor.index].selection.shown
	and feature:GetGroup("right").entries[editor.index].id == selectedBeforeDrag.id,
	"Board append did not select the moved entry's actual destination index")
local stale = feature:GetGroup("right").entries[1]
feature:UpdateEntry("right", 1, { glow = "always" })
assert(not feature:TransferEntry("right", 1, "left", 1, stale), "Stale drag silently moved a different/newly configured entry")
sourceButton = editor.boards.right.buttons[1]
local beforeCancel = ns.DB.customUtilityGroups
sourceButton.scripts.OnDragStart(); sourceButton.scripts.OnDragStop(); Drain()
assert(ns.DB.customUtilityGroups == beforeCancel and not editor.ghost.shown and not editor.ghost.moving, "Outside drop changed setup or retained ghost")
sourceButton.scripts.OnDragStart(); editor.window:Hide()
assert(not editor.ghost.shown and not editor.ghost.moving and ns.DB.customUtilityGroups == beforeCancel, "Closing editor did not cancel drag")
assert(feature:OpenEditor('left') == editor and #objects == allocatedEditor and editor.selected == 'left' and editor.index == nil,
	"Arrangement editor leaked frames on reuse")
editor.boards.right.buttons[2].scripts.OnClick(editor.boards.right.buttons[2])
assert(editor.selected == "right" and editor.index == 2)
assert(editor.boards.right.buttons[2].selection.shown and editor.boards.right.buttons[2].selection.mouse == false,
	"Selected icon lacks a persistent noninteractive border")
for key, board in pairs(editor.boards) do
	for index, button in ipairs(board.buttons) do
		assert(button.selection.shown == (key == "right" and index == 2), "Selection border leaked to another icon")
	end
end
editor.boards.left.label.parent.scripts.OnClick()
assert(not editor.boards.right.buttons[2].selection.shown and editor.index == nil,
	"Group selection retained stale ability highlight")
editor.boards.right.buttons[2].scripts.OnClick(editor.boards.right.buttons[2])
local newGroup = assert(feature:AddGroup())
assert(feature:GetGroupName(newGroup) == "Group 3" and editor.boards[newGroup])
editor.viewport.height = 180
feature:OpenEditor(newGroup)
assert(editor.selected == newGroup and editor.index == nil and editor.viewport.offset > 0,
	'Manager did not select/scroll to a requested group outside the current viewport')
editor.viewport.height = 900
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
assert(editor.choiceRows[1].choice.id == 30 and #editor.choiceRows == 7)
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
AssertPing(feature.groups[liveGroup].slots[1])
feature:SetGroupLayout(liveGroup, { enabled = true }); assert(feature.groups[liveGroup].host.shown)
feature:RemoveEntry(liveGroup, 1); assert(feature:RemoveGroup(liveGroup))
assert(not feature.groups[liveGroup].host.shown, "Removed dynamic group left a live display")
ns.DB.enableCustomUtility = false; feature:RefreshSettings()
assert(potionApplications > 0, 'Custom Utility never bound its native potion layer')
for _, enabled in pairs(potionLayers) do assert(not enabled, 'Disable left a native potion subscription active') end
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
AssertPing(left.slots[1])
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED")
assert(left.host.shown and left.host.points[1][4] == 120 and left.slots[1].entry.kind == "slot"
	and left.slots[1].entry.id == 14 and left.slots[1].icon.texture == 1300 and left.slots[1].glowHost.alpha == 1,
	"New specialization did not restore its position and equipment-slot tracking")
AssertPing(left.slots[1], "itemID", 300)
oldProfileTimer.callback(); assert(left.slots[1].glowHost.alpha == 1)
assert(not editor.window.shown, "Spec switch in combat retained settings window")
feature:OpenEditor()
assert(editor.boards.left.buttons[1].entry.id == 14 and editor.index == nil)
for _, board in pairs(editor.boards) do
	for _, button in ipairs(board.buttons) do assert(not button.selection.shown, "Spec switch retained old selected-icon highlight") end
end
ns.DB.enableCustomUtility = false; feature:RefreshSpecialization()
assert(not feature._enabled and not next(driver.events) and not left.host.shown)
editor.loadChoices("item"); editor.search:SetText("Trinket 1"); editor.search.scripts.OnTextChanged(editor.search)
assert(editor.choiceRows[1].choice.kind == "slot" and editor.choiceRows[1].choice.id == 13)
editor.choiceRows[1].scripts.OnClick(editor.choiceRows[1])
assert(feature:GetGroup("left").entries[editor.index].kind == "slot" and feature:GetGroup("left").entries[editor.index].id == 13,
	"Selecting equipped trinket in manager saved the current item instead of its slot")
assert(not env.MouseIsOver, "Regression fixture incorrectly supplies removed WoW global")
assert(#env.UISpecialFrames == 1 and not feature._enabled and not next(driver.events), "Disabled arrangement setup started runtime work")
assert(not Read(root .. "Modules/Cooldowns/CustomUtility.lua"):find('"OnUpdate"', 1, true)
	and not Read(root .. "Modules/Cooldowns/CustomUtility.lua"):find("NewTicker", 1, true))
-- Small UI dimensions must not collapse the add/search area. Keep its logical
-- geometry usable under an independently scrolling inspector and fit the outer
-- window to both screen dimensions when reopening the cached editor.
env.UIParent.width, env.UIParent.height = 800, 600
assert(feature:OpenEditor() == editor)
assert(editor.window.width * editor.window.scale <= 760.001 and editor.window.height * editor.window.scale <= 560.001)
assert(editor.inspectorContent.parent == editor.inspectorScroll and editor.inspectorContent.height == 640)
local resultScroll = editor.choiceRows[1].parent.parent
assert(resultScroll.height == 162 and #editor.choiceRows == 7, "Search list collapsed or cannot fill a fractional scroll viewport")
editor.inspectorScroll.height = 200
for _, object in ipairs(objects) do
	if object.kind == "Button" and object.text == "Items" then object.scripts.OnClick(object) end
end
assert(editor.inspectorScroll.offset == 440, "Browsing does not bring search results into view on short screens")
editor.boards.left.buttons[1].scripts.OnClick(editor.boards.left.buttons[1])
assert(editor.inspectorScroll.offset == 0, "Selecting icon leaves its controls scrolled out of view")
env.UIParent.width, env.UIParent.height = 1200, 900
feature:OpenEditor(); assert(editor.window.scale == 1 and editor.window.height == 720, "Cached editor did not refit after UI size change")
ns.DB.enableCustomUtility = true; feature:RefreshSettings()
local beforeBurst, writesBefore = bagScans, editor.controls.sliders[1].widget.valueWrites
for i = 1, 20 do driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13) end
for i = 1, 20 do driver.scripts.OnEvent(driver, "SPELLS_CHANGED") end
assert(bagScans == beforeBurst, "Automatic editor picker refresh ran synchronously")
Drain()
assert(bagScans == beforeBurst + 1 and editor.controls.sliders[1].widget.valueWrites == writesBefore + 1,
	"Editor event burst was not coalesced to one picker/control pass")
driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13) -- queue an update before combat starts
editor.boards.left.buttons[1].scripts.OnDragStart()
assert(editor.ghost.shown and editor.window.events.PLAYER_REGEN_DISABLED)
combat = true; editor.window.scripts.OnEvent(editor.window, "PLAYER_REGEN_DISABLED")
assert(not editor.window.shown and not editor.ghost.shown and not next(editor.release.events) and not next(editor.window.events),
	"Combat entry retained editor, drag or settings listeners")
beforeBurst, writesBefore = bagScans, editor.controls.sliders[1].widget.valueWrites
assert(feature:OpenEditor() == nil)
for i = 1, 20 do driver.scripts.OnEvent(driver, "PLAYER_EQUIPMENT_CHANGED", 13) end
for i = 1, 20 do driver.scripts.OnEvent(driver, "SPELLS_CHANGED") end
Drain()
assert(bagScans == beforeBurst and editor.controls.sliders[1].widget.valueWrites == writesBefore,
	"Combat/late callback scanned picker or rebuilt controls")
itemCooldowns[300] = { now, 30, true, false }
driver.scripts.OnEvent(driver, "BAG_UPDATE_COOLDOWN"); Drain()
assert(left.slots[1].cooldown.duration == 30 and left.slots[1].icon.desaturated, "Closing settings in combat stopped live cooldown tracking")
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
assert(not editor.window.shown and bagScans == beforeBurst, "Combat exit auto-opened or refreshed hidden editor")
feature:OpenEditor()
assert(editor.window.shown and bagScans == beforeBurst + 1, "Manual reopen did not load fresh inventory once")
editor.window:Hide(); assert(not next(editor.window.events))
local opened, closed = 0, 0
ns.AddonEditMode = {
 IsEditing = function() return false end,
 AdvancedWindowShown = function(_, window) assert(window == editor.window); opened = opened + 1 end,
 AdvancedWindowHidden = function(_, window) assert(window == editor.window); closed = closed + 1 end,
}
feature:OpenEditor('right')
assert(opened == 1 and editor.selected == 'right' and editor.index == nil and editor.window.keyboard)
editor.window.scripts.OnKeyDown(editor.window, 'A'); assert(editor.window.propagate and editor.window.shown)
editor.window.scripts.OnKeyDown(editor.window, 'ESCAPE')
assert(not editor.window.shown and not editor.window.propagate and not editor.window.keyboard and closed == 1,
 'Manager Escape did not consume the key and release its shared Edit Mode handoff')
feature:OpenEditor('left'); assert(opened == 2 and editor.window.propagate)
combat = true; editor.window.scripts.OnEvent(editor.window, 'PLAYER_REGEN_DISABLED')
assert(not editor.window.shown and closed == 2 and not editor.window.keyboard)
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(not editor.window.shown and opened == 2, 'Combat recovery reopened the manager')
local editMode = true
ns.AddonEditMode = { IsEditing = function(_, id) return editMode and id:match('^customUtility:') end }
local appearance = feature:CaptureGroupAppearance('left')
local effectiveSize, entryID = feature:GetGroupLayout('left').size, feature:GetGroup('left').entries[1].id
feature:SetGroupLayout('left', { size = 60, spacing = 9, columns = 4 })
feature:GetGroup('left').entries[1].glow = 'off' -- Content edits must not be rolled back with appearance.
feature:RestoreGroupAppearance('left', appearance); feature:Apply()
assert(feature:GetGroupLayout('left').size == effectiveSize and feature:GetGroup('left').entries[1].id == entryID
	and feature:GetGroup('left').entries[1].glow == 'off', 'Appearance rollback changed utility tracking contents')
local emptyKey = assert(feature:AddGroup()); local empty = feature.groups[emptyKey]
assert(empty and empty.host.shown and #empty.slots >= 4 and not empty.header.shown, 'Empty group lacks its Edit Mode selection preview')
editMode = false; feature:Apply()
assert(not empty.host.shown, 'Empty Edit Mode group remains visible during gameplay')
ns.AddonEditMode = nil
local talentKnown = false
env.C_SpellBook.IsSpellKnownOrInSpellBook = function(id)
 if id == 15 then return talentKnown end
 if id == 16 then return secret end
 if id == 17 then return nil end
 if id == 18 then return false end
 return true
end
env.C_Spell.GetOverrideSpell = function(id) return id == 18 and 19 or id end
local savedSpells = { { kind = 'spell', id = 11 }, { kind = 'spell', id = 15, glow = 'always', pulse = true },
 { kind = 'spell', id = 12 }, { kind = 'spell', id = 16 }, { kind = 'spell', id = 17 }, { kind = 'spell', id = 18 } }
ns.DB.customUtilityGroups.left = { entries = savedSpells, columns = 2 }
feature:Apply()
assert(left.slots[1].entry.id == 11 and left.slots[2].entry.id == 12 and left.slots[3].entry.id == 16
 and left.slots[4].entry.id == 17 and left.slots[5].entry.id == 18 and (not left.slots[6] or not left.slots[6].frame.shown),
 'Unavailable talent did not compact out, or unknown/overridden spells were incorrectly hidden')
assert(ns.DB.customUtilityGroups.left.entries == savedSpells and #savedSpells == 6 and savedSpells[2].id == 15,
 'Display filtering changed the saved group')
talentKnown = true; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED')
assert(left.slots[2].entry.id == 15 and left.slots[6].entry.id == 18 and left.slots[6].frame.shown,
 'Learning a talent did not restore its configured display order')
talentKnown = false; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED')
assert(left.slots[2].entry.id == 12 and (not left.slots[2].pulse or not left.slots[2].pulse.playing)
 and not left.slots[6].frame.shown, 'Talent removal retained its old slot/pulse')
ns.DB.customUtilityGroups.left = { entries = { savedSpells[2] } }; feature:Apply()
assert(not left.host.shown, 'Group containing only an unavailable talent remained visible')
talentKnown = true; driver.scripts.OnEvent(driver, 'SPELLS_CHANGED')
assert(left.host.shown and left.slots[1].entry.id == 15, 'All-hidden group did not return after learning its talent')
ns.DB.enableCustomUtility = false; feature:RefreshSettings()
print("PASS custom utility: items/spells/categories/equipment slots, combat gear swaps, secret guards, glow lifecycles, group/drag editor, spec cleanup/deferred recovery and picker tracking")
