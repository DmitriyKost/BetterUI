local _, NS = ...
local Feature = {}
NS.Features.DungeonPreparation = Feature
local Style = NS.ReminderStyle

local slots = {
	{ key = "food", label = "Food", icon = 133906 },
	{ key = "flask", label = "Flask", icon = 134829 },
	{ key = "rune", label = "Augment Rune", icon = 134417 },
	{ key = "weapon", label = "Main-hand coating", icon = 135913, targetSlot = 16 },
	{ key = "weaponOffHand", label = "Off-hand coating", icon = 135913, targetSlot = 17 },
}
local frame = CreateFrame("Frame")
local root, buttons, queued
buttons = {}
local QueueRefresh

local function CancelDurationTimer()
	if Feature._durationTimer then Feature._durationTimer:Cancel() end
	Feature._durationTimer, Feature._durationDeadline = nil, nil
end

local function DB() return _G.BetterUIDB or NS.DB or {} end
local function Secret(value)
	if issecretvalue and issecretvalue(value) then return true end
	return type(value) == "table" and issecrettable and issecrettable(value)
end
local function PublicFalse(value) return not Secret(value) and value == false end
local function CanReadAuras()
	return not InCombatLockdown() and C_Secrets and C_Secrets.ShouldAurasBeSecret
		and PublicFalse(C_Secrets.ShouldAurasBeSecret())
end
local function Config(key)
	local saved = DB().dungeonPrepSlots or {}
	local legacy = saved.weapon
	-- Read-only migration view: old off-hand setups remain off-hand. The
	-- first deliberate edit materializes the split without changing profiles
	-- just because settings were opened (including untouched spec seeds).
	if legacy and legacy.targetSlot == 17 then
		if key == "weaponOffHand" then return saved.weaponOffHand or legacy end
		if key == "weapon" then return {} end
	end
	return saved[key] or {}
end
local function WeaponSlot(key) return key == "weapon" and 16 or key == "weaponOffHand" and 17 or nil end
local function ValidID(value)
	return not Secret(value) and type(value) == "number" and value > 0
		and value < 2147483648 and value == math.floor(value)
end

local function RequiredDuration()
	return math.max(0, math.min(120, tonumber(DB().dungeonPrepMinimumMinutes) or 34)) * 60
end

local function Remaining(aura)
	local expiration = aura.expirationTime
	if Secret(expiration) then return nil end
	if expiration == 0 and not Secret(aura.duration) and aura.duration == 0 then return math.huge end
	if type(expiration) ~= "number" or not (expiration > 0 and expiration < math.huge) then return nil end
	return math.max(0, expiration - GetTime())
end

local function Clock(seconds)
	if seconds == math.huge then return "No expiry" end
	seconds = math.max(0, math.floor(seconds))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function Feature:GetSlots() return slots end
function Feature:GetConfiguration(key) return Config(key) end
function Feature:SetConfiguration(key, values)
	local valid
	for _, slot in ipairs(slots) do if slot.key == key then valid = true end end
	if not valid then return false end
	local db = DB()
	db.dungeonPrepSlots = db.dungeonPrepSlots or {}
	local old = Config(key)
	local saved = {}
	for _, field in ipairs({ "itemID", "buffSpellID", "eatingSpellID", "enchantID", "targetSlot" }) do
		local value = values[field]
		if value == nil then value = old[field] end
		if value ~= nil and value ~= 0 and not ValidID(value) then return false end
		if field == "targetSlot" and value ~= nil and value ~= 16 and value ~= 17 then return false end
		if field == "targetSlot" and WeaponSlot(key) and value ~= nil and value ~= WeaponSlot(key) then return false end
		saved[field] = value
	end
	local accepted = values.acceptedBuffSpellIDs
	if accepted == nil then accepted = old.acceptedBuffSpellIDs end
	if accepted ~= nil then
		if Secret(accepted) or type(accepted) ~= "table" then return false end
		saved.acceptedBuffSpellIDs = {}
		local seen = {}
		for _, id in ipairs(accepted) do
			if not ValidID(id) then return false end
			if not seen[id] then saved.acceptedBuffSpellIDs[#saved.acceptedBuffSpellIDs + 1] = id; seen[id] = true end
		end
	end
	local legacy = db.dungeonPrepSlots.weapon
	if legacy and legacy.targetSlot == 17 then
		if not db.dungeonPrepSlots.weaponOffHand then
			local copy = {}
			for field, value in pairs(legacy) do
				if type(value) == "table" then local list = {}; for index, id in ipairs(value) do list[index] = id end; value = list end
				copy[field] = value
			end
			db.dungeonPrepSlots.weaponOffHand = copy
		end
		db.dungeonPrepSlots.weapon = nil
	end
	if WeaponSlot(key) then saved.targetSlot = WeaponSlot(key) end
	db.dungeonPrepSlots[key] = saved
	self:RefreshSettings()
	return true
end

function Feature:GetAcceptedBuffs(key)
	local config, ids, seen = Config(key), {}, {}
	if ValidID(config.buffSpellID) then ids[1] = config.buffSpellID; seen[config.buffSpellID] = true end
	if key == "food" or key == "flask" then
		for _, id in ipairs(config.acceptedBuffSpellIDs or {}) do
			if ValidID(id) and not seen[id] then ids[#ids + 1] = id; seen[id] = true end
		end
	end
	return ids
end

function Feature:SetAcceptedBuffs(key, ids)
	if key ~= "food" and key ~= "flask" then return false end
	if Secret(ids) or type(ids) ~= "table" then return false end
	return self:SetConfiguration(key, { buffSpellID = ids[1] or 0, acceptedBuffSpellIDs = ids })
end

local BAG_SUBCLASSES = { food = { [5] = true }, flask = { [3] = true },
	rune = { [0] = true, [8] = true, [9] = true }, weapon = { [6] = true } }

local function MatchesBagSlot(key, classID, subclassID)
	if WeaponSlot(key) then key = "weapon" end
	if Secret(classID) or classID == nil then return true end
	local consumable = Enum and Enum.ItemClass and Enum.ItemClass.Consumable or 0
	local enhancement = Enum and Enum.ItemClass and Enum.ItemClass.ItemEnhancement or 8
	if key == "weapon" and classID == enhancement then return true end
	if classID ~= consumable then return false end
	if not key or Secret(subclassID) or subclassID == nil then return true end
	return BAG_SUBCLASSES[key] and BAG_SUBCLASSES[key][subclassID] == true
end

function Feature:GetBagItems(allItems, key)
	if not C_Container or not C_Container.GetContainerNumSlots or not C_Container.GetContainerItemID then
		return nil, "Bag data is unavailable. You can drag a bag item onto its selector instead."
	end
	local items, seen = {}, {}
	local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
	for bag = 0, lastBag do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local id = C_Container.GetContainerItemID(bag, slot)
			if ValidID(id) and not seen[id] then
				seen[id] = true
				local classID, subclassID
				if C_Item.GetItemInfoInstant then
					local _, _, _, _, _, itemClass, itemSubclass = C_Item.GetItemInfoInstant(id)
					classID, subclassID = itemClass, itemSubclass
				end
				if allItems or (key and Config(key).itemID == id) or MatchesBagSlot(key, classID, subclassID) then
					local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
					if Secret(name) or type(name) ~= "string" then name = "Item " .. id end
					local count = C_Item.GetItemCount(id, false, false)
					if Secret(count) or type(count) ~= "number" then count = nil end
					local icon = C_Item.GetItemIconByID(id)
					items[#items + 1] = { id = id, name = name, count = count, icon = not Secret(icon) and icon or nil }
				end
			end
		end
	end
	table.sort(items, function(a, b) if a.name == b.name then return a.id < b.id end; return a.name < b.name end)
	return items
end

function Feature:GetActiveBuffs()
	if not CanReadAuras() or not C_Secrets.ShouldUnitAuraIndexBeSecret
		or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
		return nil, "Buff selection is unavailable during combat or aura restrictions. Try again in a safe area."
	end
	local result, seen = {}, {}
	for index = 1, 255 do
		if PublicFalse(C_Secrets.ShouldUnitAuraIndexBeSecret("player", index, "HELPFUL")) then
			local aura = C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
			if not Secret(aura) and aura == nil then break end
			if not Secret(aura) and ValidID(aura.spellId) and not Secret(aura.name)
				and type(aura.name) == "string" and not seen[aura.spellId] then
				seen[aura.spellId] = true
				result[#result + 1] = { id = aura.spellId, name = aura.name, icon = not Secret(aura.icon) and aura.icon or nil }
			end
		end
	end
	table.sort(result, function(a, b) return a.name < b.name end)
	return result
end

function Feature:GetWeaponEnchant(targetSlot)
	if InCombatLockdown() or not GetWeaponEnchantInfo then return nil end
	local main, mainMS, _, mainID, off, offMS, _, offID = GetWeaponEnchantInfo()
	local present, id, milliseconds = main, mainID, mainMS
	if targetSlot == 17 then present, id, milliseconds = off, offID, offMS end
	if Secret(present) or Secret(id) then return nil end
	if present == false or present == nil then return false end
	if present ~= true then return nil end
	local remaining
	if not Secret(milliseconds) and type(milliseconds) == "number" and milliseconds >= 0 and milliseconds < math.huge then remaining = milliseconds / 1000 end
	return true, id, remaining
end

local function State(key)
	local config = Config(key)
	if not ValidID(config.itemID) then return "unconfigured" end
	if WeaponSlot(key) then
		if GetInventoryItemID then
			local itemID = GetInventoryItemID("player", WeaponSlot(key))
			if Secret(itemID) then return "unknown" end
			if itemID == nil or itemID == 0 then return "inactive" end
			if not C_Item or not C_Item.GetItemInfoInstant then return "unknown" end
			local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
			if Secret(classID) or type(classID) ~= "number" then return "unknown" end
			if classID ~= (Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2) then return "inactive" end
		end
		local present, id, remaining = Feature:GetWeaponEnchant(WeaponSlot(key))
		if present == nil then return "unknown" end
		if not present then return "missing" end
		if ValidID(config.enchantID) then
			if not ValidID(id) then return "unknown" end
			if id ~= config.enchantID then return "missing" end
		end
		if RequiredDuration() == 0 then return "ready", remaining end
		if remaining == nil then return "unknown" end
		return remaining >= RequiredDuration() and "ready" or "expiring", remaining
	end
	local accepted = Feature:GetAcceptedBuffs(key)
	if #accepted == 0 then return "setup" end
	if not CanReadAuras() or not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then return "unknown" end
	local unknown, best = false, nil
	for _, id in ipairs(accepted) do
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
		if Secret(aura) then unknown = true
		elseif type(aura) == "table" then
			if RequiredDuration() == 0 then return "ready", Remaining(aura) end
			local remaining = Remaining(aura)
			if remaining == nil then unknown = true else best = math.max(best or 0, remaining) end
		elseif aura ~= nil then unknown = true end
	end
	if best and best >= RequiredDuration() then return "ready", best end
	if unknown then return "unknown" end
	if best then return "expiring", best end
	return "missing"
end

local function TimedEatingAura(aura)
	if Secret(aura) or type(aura) ~= "table" then return nil end
	local duration, expiration = aura.duration, aura.expirationTime
	if Secret(duration) or Secret(expiration) or type(duration) ~= "number" or type(expiration) ~= "number"
		or not (duration > 0 and duration < math.huge) or not (expiration > GetTime() and expiration < math.huge) then return nil end
	local icon = not Secret(aura.icon) and aura.icon or nil
	return expiration - duration, duration, icon
end

-- Generic recovery effects, not a catalogue of individual foods. Resolve names
-- through the client so same-name variants work in every locale.
local GENERIC_FOOD_SPELLS = { 433, 1232065 }
local foodAuraNames = {}
local function EatingAura()
	local config = Config("food")
	if not (Feature._active or (not NS.AddonEditMode and DB().dungeonPrepLocked == false)) or not ValidID(config.itemID) or not CanReadAuras()
		or not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then return nil end
	local accepted = {}
	for _, buffID in ipairs(Feature:GetAcceptedBuffs("food")) do accepted[buffID] = true end
	local id = config.eatingSpellID
	if not ValidID(id) and C_Item and C_Item.GetItemSpell then
		local _, useSpellID = C_Item.GetItemSpell(config.itemID)
		id = useSpellID
	end
	if ValidID(id) and not accepted[id] then
		local start, duration, icon = TimedEatingAura(C_UnitAuras.GetPlayerAuraBySpellID(id))
		if start then return start, duration, icon end
	end
	for _, genericID in ipairs(GENERIC_FOOD_SPELLS) do
		if genericID ~= id and not accepted[genericID] then
			local start, duration, icon = TimedEatingAura(C_UnitAuras.GetPlayerAuraBySpellID(genericID))
			if start then return start, duration, icon end
		end
		if C_Spell and C_Spell.GetSpellName then
			local name = C_Spell.GetSpellName(genericID)
			if not Secret(name) and type(name) == "string" then foodAuraNames[name] = true end
		end
	end
	if not next(foodAuraNames) or not C_UnitAuras.GetAuraDataByIndex or not C_Secrets.ShouldUnitAuraIndexBeSecret then return nil end
	for index = 1, 255 do
		if PublicFalse(C_Secrets.ShouldUnitAuraIndexBeSecret("player", index, "HELPFUL")) then
			local aura = C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
			if not Secret(aura) then
				if aura == nil then break end
				if type(aura) == "table" and not Secret(aura.name) and type(aura.name) == "string"
					and foodAuraNames[aura.name] and ValidID(aura.spellId) and not accepted[aura.spellId] then
					local start, duration, icon = TimedEatingAura(aura)
					if start then return start, duration, icon end
				end
			end
		end
	end
end
local function RestorePosition()
	local position = DB().dungeonPrepPosition or { x = 0, y = -240 }
	root:ClearAllPoints()
	root:SetPoint("CENTER", UIParent, "CENTER", position.x or 0, position.y or -240)
end
local function EnsureRoot()
	if root then return end
	root = CreateFrame("Frame", "BetterUIDungeonPreparation", UIParent, "SecureHandlerStateTemplate")
	root:SetMovable(true)
	root:SetClampedToScreen(true)
	root:SetFrameStrata("MEDIUM")
	local handle = CreateFrame("Button", nil, root)
	handle:SetPoint("BOTTOMLEFT", root, "TOPLEFT", 0, Style.HEADER_GAP)
	handle:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", -24, Style.HEADER_GAP)
	Style.Header(handle, "PREPARATION", 24)
	handle:EnableMouse(not NS.AddonEditMode)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		if not NS.AddonEditMode and not InCombatLockdown() and DB().dungeonPrepLocked == false then Feature._dragging = true; root:StartMoving() end
	end)
	handle:SetScript("OnDragStop", function()
		if InCombatLockdown() then Feature._pendingDrag = true; return end
		if not Feature._dragging then return end
		root:StopMovingOrSizing()
		Feature._dragging = false
		local x, y = root:GetCenter(); local px, py = UIParent:GetCenter()
		DB().dungeonPrepPosition = { x = x - px, y = y - py }
		RestorePosition()
	end)
	local close = Style.CloseButton(root, function()
		Feature._active = false; Feature:RefreshSettings()
	end)
	close:SetPoint("BOTTOMRIGHT", root, "TOPRIGHT", 0, Style.HEADER_GAP)
	root.Header, root.Close = handle, close
	for index, slot in ipairs(slots) do
		local button = CreateFrame("Button", nil, root, "SecureActionButtonTemplate")
		button:RegisterForClicks("AnyUp", "AnyDown")
		local icon, border, edges = Style.Icon(button)
		button.BorderFrame, button.BorderEdges = border, edges
		local marker = Style.Marker(button)
		button.Icon, button.Marker = icon, marker
		local cooldown = Style.Cooldown(button)
		button.DurationCooldown = cooldown
		if slot.targetSlot then
			local hand = Style.Text(button)
			hand:SetPoint("TOP", button, "BOTTOM", 0, -2)
			hand:SetText(slot.targetSlot == 16 and "MH" or "OH")
			button.HandLabel = hand
		end
		if slot.key == "food" then
			local eating = Style.Text(button); eating:SetPoint("TOP", button, "BOTTOM", 0, -2); eating:SetText("Eating")
			button.EatingLabel = eating
		end
		button:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			local config = Config(slot.key)
			if ValidID(config.itemID) then GameTooltip:SetItemByID(config.itemID) else GameTooltip:SetText(slot.label) end
			local state, remaining = State(slot.key)
			GameTooltip:AddLine(slot.label .. ": " .. (self.isEating and "Eating (remaining effect duration)" or ({ missing = "Buff missing", ready = "Ready", unknown = "Cannot verify under current restrictions",
				expiring = "Buff/coating is too short for preparation", setup = "Choose the matching buff in settings", unconfigured = "Choose an item in settings", inactive = "No applicable weapon equipped" })[state]), 1, 1, 1, true)
			if remaining then GameTooltip:AddDoubleLine("Buff/coating remaining", Clock(remaining), 0.8, 0.8, 0.8, 1, 1, 1) end
			if RequiredDuration() > 0 then GameTooltip:AddDoubleLine("Required duration", Clock(RequiredDuration()), 0.8, 0.8, 0.8, 1, 1, 1) end
			if slot.targetSlot then GameTooltip:AddLine("Checks this hand's temporary coating only; permanent enchants are not included.", 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
		button:SetScript("OnLeave", function() GameTooltip:Hide() end)
		buttons[index] = button
	end
	RestorePosition()
	-- Secure visibility handles combat without addon Show/Hide on item buttons.
	RegisterStateDriver(root, "visibility", "[combat] hide; show")
	Feature._driver = true
end

local function Refresh()
	if InCombatLockdown() then Feature._pending = true; return end
	if NS.AddonEditMode and NS.AddonEditMode:IsEditing("dungeonPreparation") then
		if root then root:Hide() end
		NS.AddonEditMode:RefreshPreview("dungeonPreparation"); return
	end
	if root and Feature._pendingDrag then root:StopMovingOrSizing(); Feature._pendingDrag, Feature._dragging = nil, false; RestorePosition() end
	if not Feature._enabled then
		CancelDurationTimer()
		if root then UnregisterStateDriver(root, "visibility"); Feature._driver = false; root:Hide() end
		frame:UnregisterAllEvents()
		return
	end
	if not NS.ReminderStyle.AllowsDifficulty() then
		CancelDurationTimer(); Feature._checkResult = "Reminders are limited to Mythic dungeons. Enable other difficulties in Dungeon Preparation settings."
		if root then
			if Feature._driver then UnregisterStateDriver(root, "visibility"); Feature._driver = false end
			root:Hide()
		end
		return
	end
	EnsureRoot()
	if Feature._pendingPosition then Feature._pendingPosition = nil; RestorePosition() end
	if not Feature._driver then RegisterStateDriver(root, "visibility", "[combat] hide; show"); Feature._driver = true end
	local db = DB()
	local preview = not NS.AddonEditMode and db.dungeonPrepLocked == false
	local size = math.max(24, math.min(64, tonumber(db.dungeonPrepIconSize) or 36))
	local spacing = math.max(0, math.min(16, tonumber(db.dungeonPrepSpacing) or 6))
	root:SetSize(#slots * size + (#slots - 1) * spacing, size)
	local any = false
	local eatingStart, eatingDuration, eatingIcon = EatingAura()
	local totals = { configured = 0, ready = 0, missing = 0, expiring = 0, unknown = 0, setup = 0 }
	local nextDeadline
	for index, slot in ipairs(slots) do
		local config, button = Config(slot.key), buttons[index]
		local state, remaining = State(slot.key)
		if Feature._active and RequiredDuration() > 0 and state == "ready" and remaining and remaining < math.huge then
			local deadline = GetTime() + remaining - RequiredDuration() + 0.05
			nextDeadline = math.min(nextDeadline or math.huge, deadline)
		end
		if state ~= "unconfigured" and state ~= "inactive" then
			totals.configured = totals.configured + 1
			totals[state] = totals[state] + 1
		end
		local eating = slot.key == "food" and eatingStart ~= nil
		button.isEating = eating
		local visible = preview or (Feature._active and state ~= "unconfigured" and state ~= "inactive" and (state ~= "ready" or eating))
		button:ClearAllPoints(); button:SetPoint("LEFT", root, "LEFT", (index - 1) * (size + spacing), 0); button:SetSize(size, size)
		button:SetAttribute("type1", ValidID(config.itemID) and "item" or nil)
		button:SetAttribute("item1", ValidID(config.itemID) and ("item:" .. config.itemID) or nil)
		button:SetAttribute("target-slot1", slot.targetSlot)
		button.Icon:SetTexture(eating and eatingIcon or (ValidID(config.itemID) and C_Item.GetItemIconByID(config.itemID) or slot.icon))
		button:SetAlpha(preview and not eating and (not Feature._active or state == "ready" or state == "unconfigured" or state == "inactive") and Style.PREVIEW_ALPHA or 1)
		local count = ValidID(config.itemID) and C_Item.GetItemCount(config.itemID, false, false) or 0
		local unavailable = Secret(count) or type(count) ~= "number"
		button.Marker:SetText("")
		if state == "unknown" or state == "setup" then button.Marker:SetText("?")
		elseif state == "missing" or state == "expiring" then button.Marker:SetText(not unavailable and count == 0 and "0" or "!") end
		button.Marker:SetTextColor(1, state == "expiring" and 0.5 or 0.75, 0.2, 1)
		local cooldown = button.DurationCooldown
		if eating then
			button.Marker:SetText("")
			cooldown:SetDrawSwipe(true)
			cooldown:SetCooldown(eatingStart, eatingDuration)
			cooldown:Show()
		elseif state == "expiring" and remaining > 0 then
			-- The warning displays the actual accepted buff/coating remainder,
			-- not the preparation requirement or the chosen item's cooldown.
			button.Marker:SetText("")
			cooldown:SetDrawSwipe(false)
			cooldown:SetCooldown(GetTime(), remaining)
			cooldown:Show()
		else cooldown:SetCooldown(0, 0); cooldown:Hide() end
		if button.EatingLabel then button.EatingLabel:SetShown(eating) end
		button:SetShown(visible)
		any = any or visible
	end
	root.Header:SetShown(any); root.Close:SetShown(any)
	if totals.configured == 0 then
		Feature._checkResult = "No items configured. Select the item for each slot and click Save item; selecting a buff alone does not activate a reminder."
	elseif totals.ready == totals.configured then
		Feature._checkResult = ("All %d configured checks are satisfied. %s"):format(totals.configured,
			eatingStart and "The remaining Eating duration is still shown." or "No reminder icons are needed. Use Edit Mode to preview placement.")
	else
		Feature._checkResult = ("%d ready; %d missing; %d too short; %d cannot verify; %d need a matching buff selected. Slots without a saved item are ignored."):format(
			totals.ready, totals.missing, totals.expiring, totals.unknown, totals.setup)
	end
	if not nextDeadline then CancelDurationTimer()
	elseif not Feature._durationDeadline or math.abs(Feature._durationDeadline - nextDeadline) > 0.01 then
		CancelDurationTimer()
		Feature._durationDeadline = nextDeadline
		local timer
		timer = C_Timer.NewTimer(math.max(0.05, nextDeadline - GetTime()), function()
			if Feature._durationTimer ~= timer then return end
			Feature._durationTimer, Feature._durationDeadline = nil, nil
			if Feature._enabled and Feature._active then QueueRefresh() end
		end)
		Feature._durationTimer = timer
	end
	Feature._pending = nil
end
QueueRefresh = function()
	if InCombatLockdown() then Feature._pending = true; return end
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = false; Refresh() end)
end

function Feature:RefreshSettings()
	if not DB().enableDungeonPreparation then self:Disable(); return end
	if not self._enabled then self:Enable(); return end
	QueueRefresh()
end
function Feature:ResetPosition()
	DB().dungeonPrepPosition = nil
	if root and not InCombatLockdown() then RestorePosition() end
	self._pendingPosition = InCombatLockdown() or nil
	if self._enabled then QueueRefresh() end
end
function Feature:CheckNow()
	if NS.AddonEditMode and NS.AddonEditMode:IsEditing("dungeonPreparation") then return "Close Edit Mode to run a gameplay preparation check." end
	if not self._enabled then return "Enable preparation reminders before checking." end
	self._active = true
	if InCombatLockdown() then self._pending = true; return "Check deferred until combat ends. The reminder row is hidden during combat." end
	Refresh()
	return self._checkResult
end
local function EnterDungeon()
	local inside, kind = IsInInstance()
	local _, _, _, _, _, _, _, instanceID = GetInstanceInfo()
	local dungeon = inside and kind == "party" and instanceID or nil
	local context = inside and (kind .. ":" .. tostring(instanceID)) or "world"
	if context ~= Feature._context then
		Feature._context = context
		Feature._dungeon = dungeon
		Feature._active = false
		if dungeon and DB().dungeonPrepOnEntry ~= false
			and not (C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive and C_ChallengeMode.IsChallengeModeActive()) then
			Feature._active = true
		end
	end
	QueueRefresh()
end
function Feature:Enable()
	self._enabled = true
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "READY_CHECK", "CHALLENGE_MODE_START",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED", "WEAPON_ENCHANT_CHANGED",
		"PLAYER_EQUIPMENT_CHANGED", "ITEM_DATA_LOAD_RESULT", "ADDON_RESTRICTION_STATE_CHANGED" }) do frame:RegisterEvent(event) end
	frame:RegisterUnitEvent("UNIT_AURA", "player")
	EnterDungeon()
end
function Feature:Disable()
	if not self._enabled and not self._pending then return end
	self._enabled, self._active, self._dungeon, self._context = false, false, nil, nil
	CancelDurationTimer()
	frame:UnregisterAllEvents()
	if InCombatLockdown() then self._pending = true; frame:RegisterEvent("PLAYER_REGEN_ENABLED") else Refresh() end
	if NS.AddonEditMode and NS.AddonEditMode.RefreshEntries then NS.AddonEditMode:RefreshEntries() end
end

function Feature:RefreshSpecialization()
	CancelDurationTimer()
	self._active, self._context, self._dungeon = false, nil, nil
	self._pendingPosition = true
	if self._dragging then self._pendingDrag = true end
	if not DB().enableDungeonPreparation then self:Disable(); return end
	if self._enabled then EnterDungeon() else self:Enable() end
end
function Feature:RefreshForLayout() Refresh() end
function Feature:RestorePosition() if root and not InCombatLockdown() then RestorePosition() end end
frame:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_REGEN_ENABLED" then
		if Feature._pendingPosition then Feature._pendingPosition = nil; if root then RestorePosition() end end
		QueueRefresh(); return
	end
	if not Feature._enabled then return end
	if event == "PLAYER_REGEN_DISABLED" then
		Feature._pending = true
		CancelDurationTimer()
		if Feature._dragging then Feature._pendingDrag = true end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then EnterDungeon(); return end
	if event == "READY_CHECK" then
		if DB().dungeonPrepOnReadyCheck ~= false then Feature:CheckNow() end
	elseif event == "CHALLENGE_MODE_START" then Feature._active = false; QueueRefresh()
	elseif Feature._active or (not NS.AddonEditMode and DB().dungeonPrepLocked == false) then QueueRefresh() end
end)
