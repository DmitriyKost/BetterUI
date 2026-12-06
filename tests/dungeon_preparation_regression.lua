-- lua tests/dungeon_preparation_regression.lua .
local rootPath = (arg[1] or '.') .. '/'
local file = assert(io.open(rootPath .. 'Modules/Reminders/DungeonPreparation.lua')); local source = file:read('*a'); file:close()
local combat, restricted, auraSecret, secret = false, false, false, {}
local dungeon, keyRunning, buffActive, itemCount, enchantID = true, false, false, 2, nil
local instanceType = 'party'
local eatingActive, clock, useSpellID, eatingAuraID = false, 10, 400, 400
local activeBySpell = {}
local enchantMS = 3600000
local timers = {}
local objects, callbacks, drivers, auraQueries = {}, {}, {}, 0
local ns = { Features = {} }
local db = { remindersAllDifficulties = true, enableDungeonPreparation = true, dungeonPrepLocked = true, dungeonPrepOnEntry = true,
	dungeonPrepOnReadyCheck = true, dungeonPrepSlots = {
		food = { itemID = 100, buffSpellID = 200 }, flask = { itemID = 101, buffSpellID = 201 },
		rune = { itemID = 102, buffSpellID = 202 }, weapon = { itemID = 103, targetSlot = 16, enchantID = 55 },
	} }
local function Object(kind, parent, template)
	local o = { kind = kind, parent = parent, template = template, shown = true, alpha = 1, attributes = {}, scripts = {}, events = {} }
	objects[#objects + 1] = o
	local function Safe() assert(not combat, 'Protected presentation was changed during combat') end
	setmetatable(o, { __index = function(_, key)
		if key:match('^Set') or key:match('^Register') or key:match('^Enable') then return function() Safe() end end
	end })
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events[event] = true end
	function o:RegisterUnitEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:CreateTexture() return Object('Texture', self) end
	function o:CreateFontString(_, _, font) local text = Object('FontString', self); text.font = font; return text end
	function o:SetText(text) assert(type(text) ~= 'boolean'); self.text = text end
	function o:SetSize(w, h) Safe(); self.width, self.height = w, h end
	function o:SetAlpha(alpha) Safe(); self.alpha = alpha end
	function o:SetShown(shown) Safe(); self.shown = not not shown end
	function o:Hide() Safe(); self.shown = false end
	function o:Show() Safe(); self.shown = true end
	function o:SetCooldown(start, duration) Safe(); self.start, self.duration = start, duration end
	function o:SetCountdownFont(font) self.font = font end
	function o:GetFrameLevel() return self.level or (self.parent and self.parent:GetFrameLevel() + 1) or 1 end
	function o:SetFrameLevel(level) Safe(); self.level = level end
	function o:SetColorTexture(...) self.color = { ... } end
	function o:SetTexture(texture) self.texture = texture end
	function o:SetDrawBling(value) self.bling = value end
	function o:SetDrawSwipe(value) self.swipe = value end
	function o:SetAttribute(key, value) Safe(); self.attributes[key] = value end
	function o:RegisterForClicks(...) self.clicks = { ... } end
	function o:ClearAllPoints() Safe() end
	function o:SetPoint(...) Safe(); self.point = { ... } end
	function o:GetCenter() return 0, 0 end
	function o:StartMoving() Safe() end
	function o:StopMovingOrSizing() Safe() end
	return o
end
local ui = Object('UIParent')
local env = setmetatable({ BetterUIDB = db, UIParent = ui,
	CreateFrame = function(kind, _, parent, template)
		assert(not combat or not (template and template:find('Secure')), 'Secure frame created in combat')
		return Object(kind, parent, template)
	end,
	InCombatLockdown = function() return combat end,
	GetTime = function() return clock end,
	issecretvalue = function(value) return value == secret end,
	issecrettable = function(value) return value.secretTable == true end,
	IsInInstance = function() return dungeon, dungeon and instanceType or 'none' end,
	GetInstanceInfo = function() return '', '', 0, '', 0, 0, false, dungeon and 999 or 0 end,
	C_ChallengeMode = { IsChallengeModeActive = function() return keyRunning end },
	C_Secrets = { ShouldAurasBeSecret = function() return restricted end,
		ShouldUnitAuraIndexBeSecret = function() return auraSecret end },
	C_UnitAuras = {
		GetPlayerAuraBySpellID = function(id)
			auraQueries = auraQueries + 1
			assert(not combat and restricted == false, 'Restricted player aura was queried')
			if activeBySpell[id] ~= nil then return activeBySpell[id] end
			if id == eatingAuraID then return eatingActive and { spellId = id, duration = 30, expirationTime = 40, icon = 501 } or nil end
			if id == 433 or id == 1232065 or id == 1233767 or id == 400 or id == 401 then return nil end
			return buffActive and { spellId = id, duration = 3600, expirationTime = 3610 } or nil
		end,
		GetAuraDataByIndex = function(_, index)
			auraQueries = auraQueries + 1
			assert(restricted == false and auraSecret == false and not combat)
			if index == 1 then return { spellId = 200, name = 'Well Fed' } end
			if index == 2 and eatingActive then return { spellId = eatingAuraID, name = 'Localized Food & Drink', duration = 30, expirationTime = 40, icon = 501 } end
		end,
	},
	C_Item = { GetItemCount = function() return itemCount end, GetItemIconByID = function(id) return id end,
		GetItemSpell = function() return 'Use food', useSpellID end,
		GetItemNameByID = function(id) return 'Item ' .. id end,
		GetItemInfoInstant = function(id) return id, '', '', '', id, id == 9000 and 8 or 0,
			({ [100] = 5, [101] = 3, [102] = 8, [103] = 6, [9000] = 1 })[id] end },
	NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5,
	C_Container = {
		GetContainerNumSlots = function(bag) return bag == 0 and 3 or bag == 1 and 2 or bag == 5 and 1 or 0 end,
		GetContainerItemID = function(bag, slot)
			if bag == 0 then return ({ 100, 101, 100 })[slot] end
			if bag == 1 then return ({ 103, 9000 })[slot] end
			if bag == 5 then return 102 end
		end,
	},
	C_Spell = { GetSpellName = function(id) return id == 433 and 'Localized Food' or 'Localized Food & Drink' end },
	GetWeaponEnchantInfo = function() return enchantID ~= nil, enchantMS, 0, enchantID, false, 0, 0, 0 end,
	RegisterStateDriver = function(frame, _, condition) assert(not combat); drivers[frame] = condition; frame.shown = true end,
	UnregisterStateDriver = function(frame) assert(not combat); drivers[frame] = nil end,
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end,
		NewTimer = function(delay, callback)
			local timer = { delay = delay, callback = callback }
			function timer:Cancel() self.cancelled = true end
			timers[#timers + 1] = timer
			return timer
		end },
}, { __index = _G }); env._G = env
local style = assert(loadfile(rootPath .. 'Modules/Reminders/ReminderStyle.lua')); setfenv(style, env); style('BetterUI', ns)
local loader = assert(loadstring(source)); setfenv(loader, env); loader('BetterUI', ns)
local feature = ns.Features.DungeonPreparation
local eventFrame = objects[#objects]
local function Drain()
	for _ = 1, 10 do
		if #callbacks == 0 then return end
		local pending = callbacks; callbacks = {}
		for _, fn in ipairs(pending) do fn() end
	end
	error('Unbounded scheduled refresh')
end
local function Event(event) assert(eventFrame.events[event], 'Event listener missing: ' .. event); eventFrame.scripts.OnEvent(eventFrame, event); Drain() end
local function Buttons()
	local result = {}
	for _, o in ipairs(objects) do if o.template == 'SecureActionButtonTemplate' then result[#result + 1] = o end end
	return result
end
assert(feature:GetAcceptedBuffs('food')[1] == 200 and db.dungeonPrepSlots.food.acceptedBuffSpellIDs == nil,
	'Existing single selection was lost or migrated during a read')
assert(#feature:GetBagItems(false) == 4 and #feature:GetBagItems(true) == 5,
	'Bag picker did not deduplicate consumables, include reagent bag, or offer all-item fallback')
for key, expected in pairs({ food = 100, flask = 101, rune = 102 }) do
	local items = assert(feature:GetBagItems(false, key))
	assert(#items == 1 and items[1].id == expected and items[1].icon == expected,
		'Item subclass filter/icon incorrect for ' .. key)
end
assert(#feature:GetBagItems(false, 'weapon') == 2, 'Coatings/enhancement classes were not both included')
assert(#feature:GetBagItems(true, 'food') == 5, 'All-items fallback still hides other categories')
db.dungeonPrepSlots.food.itemID = 101
assert(#feature:GetBagItems(false, 'food') == 2, 'Slot filter hid the currently selected out-of-category item')
db.dungeonPrepSlots.food.itemID = 100
local previousMetadata = env.C_Item.GetItemInfoInstant
env.C_Item.GetItemInfoInstant = function() return nil end
assert(#feature:GetBagItems(false, 'food') == 5, 'Missing item metadata made selections inaccessible')
env.C_Item.GetItemInfoInstant = previousMetadata
feature:Enable(); Drain()
local buttons = Buttons(); assert(#buttons == 5)
for i = 1, 4 do
	local button = buttons[i]
	assert(button.shown and button.clicks[1] == 'AnyUp' and button.clicks[2] == 'AnyDown')
	assert(button.attributes.type1 == 'item' and button.attributes.item1 == 'item:' .. (99 + i))
end
assert(not buttons[5].shown and buttons[5].attributes.type1 == nil, 'Unconfigured off-hand generated a reminder')
assert(buttons[4].attributes['target-slot1'] == 16, 'Coating is not targeted to the chosen hand')
local hud = buttons[1].parent
assert(drivers[hud] == '[combat] hide; show', 'Combat visibility is not secured')
assert(hud.Header.Background.color[1] == 0.1 and hud.Header.Background.color[4] == 0.65,
	'Preparation header does not match tracker/meter charcoal')
for _, button in ipairs(buttons) do
	assert(button.BorderFrame:GetFrameLevel() > button:GetFrameLevel() and #button.BorderEdges == 4)
	for _, edge in ipairs(button.BorderEdges) do assert(edge.color[1] == 0 and edge.color[4] == 1, 'Icon corner is not covered by an opaque border') end
end
for _, button in ipairs(buttons) do assert(button.DurationCooldown.bling == false, 'Reminder cooldown can flash white completion pixels') end
local alternatives = { 200, 3001 }
assert(feature:SetAcceptedBuffs('food', alternatives)); alternatives[2] = 8888
assert(feature:SetAcceptedBuffs('flask', { 201, 3002 })); Drain()
activeBySpell[3001], activeBySpell[3002] = { spellId = 3001, duration = 3600, expirationTime = 3610 }, { spellId = 3002, duration = 3600, expirationTime = 3610 }
Event('UNIT_AURA')
assert(not buttons[1].shown and not buttons[2].shown and buttons[3].shown,
	'Alternative accepted food/flask buffs did not hide only their reminders')
assert(buttons[1].attributes.item1 == 'item:100' and buttons[2].attributes.item1 == 'item:101',
	'Accepting an alternative changed the chosen clickable consumable')
activeBySpell[200] = secret; Event('UNIT_AURA')
assert(not buttons[1].shown, 'Restricted first choice masked a readable accepted alternative')
activeBySpell[3001] = nil; Event('UNIT_AURA')
assert(buttons[1].Marker.text == '?', 'Secret acceptable buff was incorrectly called missing')
activeBySpell = {}
assert(feature:SetAcceptedBuffs('food', { 200 }) and feature:SetAcceptedBuffs('flask', { 201 })); Drain()
activeBySpell[200] = { spellId = 200, duration = 3600, expirationTime = clock + 2039 }
Event('UNIT_AURA')
assert(buttons[1].shown and buttons[1].Marker.text == '' and feature:CheckNow():find('1 too short', 1, true),
	'Buff below 34 minutes was not warned')
assert(buttons[1].DurationCooldown.shown and buttons[1].DurationCooldown.start == clock
	and buttons[1].DurationCooldown.duration == 2039 and not buttons[1].DurationCooldown.swipe,
	'Food warning did not show actual buff remainder instead of its requirement')
activeBySpell[201] = { spellId = 201, duration = 3600, expirationTime = clock + 1800 }
activeBySpell[202] = { spellId = 202, duration = 3600, expirationTime = clock + 1200 }
Event('UNIT_AURA')
assert(buttons[2].DurationCooldown.shown and buttons[2].DurationCooldown.duration == 1800
	and buttons[3].DurationCooldown.shown and buttons[3].DurationCooldown.duration == 1200,
	'Flask/rune warnings did not display their own remaining duration')
activeBySpell[201], activeBySpell[202] = nil, nil
Event('UNIT_AURA')
assert(not buttons[2].DurationCooldown.shown and not buttons[3].DurationCooldown.shown
	and buttons[2].Marker.text == '!' and buttons[3].Marker.text == '!', 'Missing effects retained stale duration text')
activeBySpell[200].expirationTime = clock + 2040
Event('UNIT_AURA')
assert(not buttons[1].shown and feature._durationTimer, 'Exactly 34 minutes did not satisfy readiness')
local thresholdTimer = feature._durationTimer
local timerAllocations = #timers
Event('BAG_UPDATE_DELAYED')
assert(feature._durationTimer == thresholdTimer and #timers == timerAllocations,
	'Unrelated refresh replaced an unchanged duration threshold timer')
clock = clock + thresholdTimer.delay
thresholdTimer.callback(); Drain()
assert(buttons[1].shown and not feature._durationTimer, 'Threshold crossing required another aura event')
clock = 10
feature:SetAcceptedBuffs('food', { 200, 3001 })
activeBySpell[200].expirationTime = 110
activeBySpell[3001] = { spellId = 3001, duration = 3600, expirationTime = 3610 }
Drain()
assert(not buttons[1].shown and math.abs(feature._durationDeadline - (3610 - 2040 + 0.05)) < 0.01,
	'Threshold check used a short alternative instead of longest accepted buff')
activeBySpell[3001].expirationTime = clock + 1500
Event('UNIT_AURA')
assert(buttons[1].DurationCooldown.duration == 1500, 'Warning used shorter accepted buff instead of longest remainder')
activeBySpell[3001].expirationTime = 3610
Event('UNIT_AURA')
assert(not buttons[1].DurationCooldown.shown, 'Long enough alternative left stale warning text')
local longestTimer = feature._durationTimer
thresholdTimer.callback()
assert(feature._durationTimer == longestTimer and #callbacks == 0, 'Stale duration callback disturbed the current timer')
activeBySpell[200], activeBySpell[3001] = { spellId = 200, duration = 0, expirationTime = 0 }, nil
Event('UNIT_AURA')
assert(not buttons[1].shown and not feature._durationTimer, 'Permanent buff incorrectly warned or scheduled a threshold timer')
assert(longestTimer.cancelled, 'Permanent alternative did not cancel the unnecessary threshold wakeup')
activeBySpell[200] = { spellId = 200, duration = 3600, expirationTime = secret }
Event('UNIT_AURA')
assert(buttons[1].Marker.text == '?', 'Restricted remaining duration was treated as ready/missing')
assert(not buttons[1].DurationCooldown.shown, 'Restricted duration retained stale countdown')
db.dungeonPrepMinimumMinutes = 0
Event('UNIT_AURA')
assert(not buttons[1].shown, 'Missing-only mode still requires a readable duration')
db.dungeonPrepMinimumMinutes = 34
activeBySpell = {}
feature:SetAcceptedBuffs('food', { 200 }); Drain()
enchantID, enchantMS = 55, 60000
Event('WEAPON_ENCHANT_CHANGED')
assert(buttons[4].shown and feature:CheckNow():find('1 too short', 1, true), 'Short coating did not warn')
assert(buttons[4].DurationCooldown.shown and buttons[4].DurationCooldown.duration == 60 and buttons[4].Marker.text == '',
	'Coating warning did not convert remaining milliseconds to a displayed seconds countdown')
enchantMS, enchantID = 3600000, nil
Event('WEAPON_ENCHANT_CHANGED')
assert(buttons[1].Marker.font == 'NumberFontNormalSmall'
	and buttons[1].DurationCooldown.font == 'GameFontHighlightOutline', 'HUD/countdown are not using fixed native font objects')
assert(not source:find('SetTextHeight', 1, true), 'Preparation fonts still use manual glyph stretching')
eatingActive = true; Event('UNIT_AURA')
assert(buttons[1].shown and buttons[1].EatingLabel.shown and buttons[1].Marker.text == ''
	and buttons[1].DurationCooldown.start == 10 and buttons[1].DurationCooldown.duration == 30
	and buttons[1].DurationCooldown.swipe, 'Eating effect did not get priority in the native countdown')
assert(buttons[1].Icon.texture == 501, 'Eating aura did not replace the food reminder artwork')
activeBySpell[200] = { spellId = 200, duration = 3600, expirationTime = clock + 300 }
Event('UNIT_AURA')
assert(buttons[1].DurationCooldown.duration == 30 and buttons[1].EatingLabel.shown,
	'Short existing food buff displaced the Eating timer')
eatingActive = false; Event('UNIT_AURA')
assert(buttons[1].DurationCooldown.duration == 300 and not buttons[1].DurationCooldown.swipe
	and not buttons[1].EatingLabel.shown and buttons[1].Icon.texture == 100,
	'Ending Eating did not restore the short-buff warning and chosen food artwork')
eatingActive, activeBySpell[200] = true, nil
Event('UNIT_AURA')
-- Hearty Impossibly Royal Roast uses Hearty Refreshment but grants generic
-- Food & Drink: the use spell itself is not the timed eating aura.
useSpellID, eatingAuraID = 1233767, 1232065
Event('UNIT_AURA')
assert(buttons[1].isEating and buttons[1].DurationCooldown.duration == 30, 'Generic Food & Drink requires per-food setup')
eatingAuraID = 900001
Event('UNIT_AURA')
assert(buttons[1].isEating, 'Same-name localized Eating variant was missed')
useSpellID, eatingAuraID = 400, 400
buffActive, enchantID = true, 55; Event('UNIT_AURA')
assert(buttons[1].shown and buttons[1].isEating, 'Final Well Fed buff prematurely hid remaining Eating duration')
assert(feature:SetConfiguration('food', { eatingSpellID = 401 })); Drain()
eatingAuraID = 401; Event('UNIT_AURA')
assert(db.dungeonPrepSlots.food.eatingSpellID == 401 and buttons[1].isEating, 'Explicit Eating selection is not preserved')
clock = 41; Event('UNIT_AURA')
assert(not buttons[1].EatingLabel.shown and not buttons[1].shown, 'Expired Eating countdown remained visible')
clock, eatingActive, buffActive = 10, false, false
Event('UNIT_AURA')
assert(buttons[1].shown and buttons[1].Marker.text == '!', 'Interrupted meal did not return to missing-food reminder')
buffActive, enchantID = true, 55
Event('UNIT_AURA')
for _, button in ipairs(buttons) do assert(not button.shown, 'Present buff/coating still warns missing') end
assert(feature:CheckNow():find('All 4 configured checks are satisfied', 1, true), 'All-ready check provides no explanation for absent icons')
buffActive, enchantID = false, 44
Event('WEAPON_ENCHANT_CHANGED'); assert(buttons[4].shown)
itemCount = 0; Event('BAG_UPDATE_DELAYED'); assert(buttons[1].Marker.text == '0')
restricted = true
local before = auraQueries
Event('ADDON_RESTRICTION_STATE_CHANGED')
assert(auraQueries == before and buttons[1].Marker.text == '?', 'Restricted aura was treated as missing')
combat = true; hud.shown = false -- native state driver, not addon code
Event('PLAYER_REGEN_DISABLED')
assert(not feature._durationTimer, 'Combat entry did not cancel threshold wakeup')
assert(feature:CheckNow():find('deferred until combat ends', 1, true), 'Combat check returned no deferred status')
feature:SetConfiguration('food', { itemID = 999 }); Drain()
assert(buttons[1].attributes.item1 == 'item:100' and auraQueries == before, 'Combat config edit changed an action')
for _ = 1, 20 do eventFrame.scripts.OnEvent(eventFrame, 'UNIT_AURA') end
assert(#callbacks == 0, 'Combat aura events scheduled unnecessary preparation wakeups')
feature:Disable(); Drain()
combat = false; Event('PLAYER_REGEN_ENABLED')
assert(not hud.shown and not next(eventFrame.events), 'Disabled pending setup reappeared after combat')
restricted, itemCount = false, 2
feature:Enable(); Drain()
assert(drivers[hud] and buttons[1].attributes.item1 == 'item:999', 'Reenable failed to restore secure driver/config')
assert(#Buttons() == 5, 'Reenable allocated duplicate secure buttons')
dungeon = false; Event('PLAYER_ENTERING_WORLD')
assert(not buttons[1].shown, 'Leaving dungeon did not clear reminders')
Event('READY_CHECK'); assert(buttons[1].shown, 'Ready check outside dungeon did not activate configured reminders')
dungeon, instanceType = true, 'raid'; Event('PLAYER_ENTERING_WORLD')
assert(not buttons[1].shown, 'Raid entry incorrectly acted as dungeon entry')
Event('READY_CHECK'); assert(buttons[1].shown, 'Raid ready check failed')
dungeon = false; Event('PLAYER_ENTERING_WORLD')
assert(not buttons[1].shown, 'Leaving a raid did not clear its ready-check window')
Event('READY_CHECK')
Event('CHALLENGE_MODE_START'); assert(not buttons[1].shown, 'Starting key did not end preparation')
db.dungeonPrepOnReadyCheck = false
Event('READY_CHECK'); assert(not buttons[1].shown, 'Disabled ready-check trigger still activated reminders')
db.dungeonPrepLocked = false; feature:RefreshSettings(); Drain()
assert(buttons[1].shown and buttons[1].alpha == 0.4, 'Unlocked preview is not stable/dim')
assert(not feature._durationTimer, 'Idle unlocked preview scheduled a preparation-duration timer')
eatingActive = true; Event('UNIT_AURA')
assert(buttons[1].isEating and buttons[1].alpha == 1, 'Food used from unlocked preview did not show an undimmed Eating timer')
eatingActive = false; Event('UNIT_AURA')
local buffs = assert(feature:GetActiveBuffs()); assert(buffs[1].id == 200)
restricted = true; before = auraQueries
assert(feature:GetActiveBuffs() == nil and auraQueries == before, 'Buff picker accessed restricted auras')
restricted, buffActive, enchantID, db.dungeonPrepLocked = false, true, 55, true
feature:CheckNow()
local dismissedTimer = assert(feature._durationTimer)
hud.Close.scripts.OnClick(); Drain()
assert(dismissedTimer.cancelled and not feature._durationTimer, 'Dismissing a check retained its duration timer')
dismissedTimer.callback()
assert(#callbacks == 0, 'Cancelled duration timer revived dismissed work')
feature:CheckNow()
local keyTimer = assert(feature._durationTimer)
Event('CHALLENGE_MODE_START')
assert(keyTimer.cancelled and not feature._durationTimer, 'Key start retained its preparation-duration timer')
feature:CheckNow()
local combatTimer = assert(feature._durationTimer)
combat = true; Event('PLAYER_REGEN_DISABLED')
assert(combatTimer.cancelled and not feature._durationTimer, 'Combat entry retained an active duration wakeup')
combatTimer.callback()
assert(#callbacks == 0, 'Cancelled duration timer scheduled a combat callback')
combat = false; Event('PLAYER_REGEN_ENABLED')
local recoveredTimer = assert(feature._durationTimer)
assert(recoveredTimer ~= combatTimer, 'Combat exit did not recalculate the duration deadline')
db.enableDungeonPreparation = false
feature:Disable(); Drain()
assert(recoveredTimer.cancelled and not feature._durationTimer, 'Disabling retained a duration wakeup')
local allocations = #objects
assert(feature:SetConfiguration('rune', { itemID = 444, buffSpellID = 555 }))
Drain(); assert(#objects == allocations and not next(eventFrame.events), 'Disabled setup enabled runtime work')
assert(not feature:SetConfiguration('food', { itemID = -1 }) and db.dungeonPrepSlots.food.itemID == 999)
assert(not feature:SetConfiguration('weapon', { targetSlot = 18 }))
assert(feature:CheckNow():find('Enable preparation', 1, true), 'Disabled check provides no feedback')
db.enableDungeonPreparation, db.dungeonPrepSlots, db.dungeonPrepLocked = true, { food = { buffSpellID = 200 } }, true
feature:Enable(); Drain()
assert(feature:CheckNow():find('No items configured', 1, true), 'Buff-only setup gives no instruction to save an item')
assert(not buttons[1].shown, 'Buff-only slot displayed an unusable item action')
restricted = false
db.dungeonPrepSlots = { food = { itemID = 500, buffSpellID = 600 } }
db.dungeonPrepPosition = { x = 55, y = -111 }
feature:RefreshSpecialization(); Drain()
assert(buttons[1].attributes.item1 == 'item:500' and hud.point[4] == 55 and hud.point[5] == -111,
	'Specialization refresh did not replace item bindings and position')
activeBySpell[600] = { spellId = 600, duration = 3600, expirationTime = clock + 3600 }
feature:CheckNow()
local previousSpecTimer = assert(feature._durationTimer)
combat = true; Event('PLAYER_REGEN_DISABLED')
db.dungeonPrepSlots = { food = { itemID = 777, buffSpellID = 888 } }
db.dungeonPrepPosition = { x = 66, y = -222 }
feature:RefreshSpecialization(); Drain()
assert(previousSpecTimer.cancelled and not feature._durationTimer and buttons[1].attributes.item1 == 'item:500'
	and hud.point[4] == 55, 'Spec change mutated protected actions/position during combat')
combat = false; Event('PLAYER_REGEN_ENABLED')
assert(buttons[1].attributes.item1 == 'item:777' and hud.point[4] == 66 and hud.point[5] == -222,
	'Deferred specialization setup was not applied after combat')
db.enableDungeonPreparation = false
feature:RefreshSpecialization(); Drain()
assert(not hud.shown and not next(eventFrame.events), 'Disabled specialization kept the previous spec reminders running')
-- Independent weapon checks: a satisfied hand must never mask the other.
local equipped = { [16] = 5001, [17] = 5002 }
local mainEnchant, offEnchant, mainMS, offMS = 55, 66, 3600000, 3600000
env.GetInventoryItemID = function(unit, hand) assert(unit == 'player'); return equipped[hand] end
env.C_Item.GetItemInfoInstant = function(id)
	if id == 5001 or id == 5002 then return id, '', '', '', id, 2, 1 end
	if id == 5003 then return id, '', '', '', id, 4, 6 end -- Shield.
	return previousMetadata(id)
end
env.GetWeaponEnchantInfo = function()
	return mainEnchant ~= nil, mainMS, 0, mainEnchant, offEnchant ~= nil, offMS, 0, offEnchant
end
db.enableDungeonPreparation, db.dungeonPrepLocked = true, true
db.dungeonPrepSlots = { weapon = { itemID = 103, enchantID = 55 }, weaponOffHand = { itemID = 104, enchantID = 66 } }
keyRunning, dungeon, instanceType = false, true, 'party'
feature:Enable(); Drain(); feature:CheckNow()
assert(not buttons[4].shown and not buttons[5].shown)
assert(buttons[4].attributes['target-slot1'] == 16 and buttons[5].attributes['target-slot1'] == 17)
assert(buttons[4].attributes.item1 == 'item:103' and buttons[5].attributes.item1 == 'item:104')
assert(buttons[4].HandLabel.text == 'MH' and buttons[5].HandLabel.text == 'OH')
for _, index in ipairs({ 4, 5 }) do
	local point = buttons[index].HandLabel.point
	assert(point[1] == 'TOP' and point[2] == buttons[index] and point[3] == 'BOTTOM' and point[5] == -2,
		'Hand label shares the warning marker area inside the coating icon')
end
offEnchant = nil; Event('WEAPON_ENCHANT_CHANGED')
assert(not buttons[4].shown and buttons[5].shown, 'Ready MH masked missing OH')
offEnchant, mainEnchant = 66, nil; Event('WEAPON_ENCHANT_CHANGED')
assert(buttons[4].shown and not buttons[5].shown, 'Ready OH masked missing MH')
mainEnchant, mainMS, offMS = 55, 2040000, 2039000; Event('WEAPON_ENCHANT_CHANGED')
assert(not buttons[4].shown and buttons[5].shown and buttons[5].DurationCooldown.duration == 2039,
	'Independent exact duration boundaries failed')
mainMS, offMS = 2050000, 2060000; Event('WEAPON_ENCHANT_CHANGED')
assert(math.abs(feature._durationTimer.delay - 10.05) < 0.001, 'Two hands did not share the earliest one-shot threshold timer')
offEnchant = 99; Event('WEAPON_ENCHANT_CHANGED')
assert(buttons[5].shown and buttons[5].Marker.text == '!', 'Wrong OH coating was accepted')
equipped[17] = nil; Event('PLAYER_EQUIPMENT_CHANGED'); assert(not buttons[5].shown, 'Empty OH produced a coating warning')
equipped[17] = 5003; Event('PLAYER_EQUIPMENT_CHANGED'); assert(not buttons[5].shown, 'Shield produced a coating warning')
equipped[17], offEnchant = 5002, secret; Event('WEAPON_ENCHANT_CHANGED')
assert(buttons[5].Marker.text == '?' and not buttons[4].shown, 'Restricted OH state contaminated the MH check')
offEnchant = 66
assert(#feature:GetBagItems(false, 'weaponOffHand') == 2, 'OH picker lost coating/enhancement filtering')
-- Old single-hand configurations are interpreted without writes, and survive
-- the first MH edit even when their old selector was set to off hand.
local legacy = { itemID = 104, enchantID = 66, targetSlot = 17 }
db.dungeonPrepSlots = { weapon = legacy }
assert(feature:GetConfiguration('weapon').itemID == nil and feature:GetConfiguration('weaponOffHand').itemID == 104)
assert(db.dungeonPrepSlots.weapon == legacy and db.dungeonPrepSlots.weaponOffHand == nil, 'Read-only configuration access migrated saved settings')
assert(not feature:SetConfiguration('weapon', { targetSlot = 17 }), 'MH slot can be redirected to OH')
assert(db.dungeonPrepSlots.weapon == legacy and db.dungeonPrepSlots.weaponOffHand == nil, 'Rejected edit mutated the legacy setup')
assert(feature:SetConfiguration('weapon', { itemID = 103, enchantID = 55 })); Drain()
assert(db.dungeonPrepSlots.weaponOffHand.itemID == 104 and db.dungeonPrepSlots.weaponOffHand.enchantID == 66)
assert(db.dungeonPrepSlots.weapon.targetSlot == 16 and db.dungeonPrepSlots.weaponOffHand.targetSlot == 17)
assert(db.dungeonPrepSlots.weaponOffHand ~= legacy and legacy.itemID == 104 and legacy.targetSlot == 17)
combat = true; Event('PLAYER_REGEN_DISABLED')
assert(feature:SetConfiguration('weaponOffHand', { itemID = 888 })); Drain()
assert(buttons[5].attributes.item1 == 'item:104', 'OH edit rewrote a protected action during combat')
combat = false; Event('PLAYER_REGEN_ENABLED')
assert(buttons[5].attributes.item1 == 'item:888' and buttons[5].attributes['target-slot1'] == 17)
assert(buttons[4].attributes.item1 == 'item:103' and buttons[4].attributes['target-slot1'] == 16)
assert(#Buttons() == 5, 'Hand migration allocated new secure buttons')
assert(not source:find('NewTicker', 1, true) and not source:find('"OnUpdate"', 1, true), 'Preparation introduced polling')
local previewCalls, beforePreviewQueries, activeBeforePreview = 0, auraQueries, feature._active
ns.AddonEditMode = { IsEditing = function(_, id) return id == 'dungeonPreparation' end,
	RefreshPreview = function() previewCalls = previewCalls + 1 end }
for _, button in ipairs(buttons) do button.SetAttribute = function() error('Layout preview rewrote a secure consumable action') end end
feature:RefreshForLayout()
assert(previewCalls == 1 and auraQueries == beforePreviewQueries and not hud.shown and feature._active == activeBeforePreview)
assert(feature:CheckNow():find('Close Edit Mode', 1, true) and feature._active == activeBeforePreview)
print('PASS dungeon preparation: independent MH/OH items/matches/durations, legacy hand preservation, empty/shield/restricted hands, secure targets/combat deferral, one-shot timing and preparation lifecycle')
