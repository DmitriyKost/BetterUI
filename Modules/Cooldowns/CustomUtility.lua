local _, NS = ...
local Feature = {}
NS.Features.CustomUtility = Feature

local MAX_ENTRIES = 16
-- The same shared spell-category IDs used by Blizzard's CDM item data.
-- These are categories, not a maintained list of individual potion ranks.
local consumables = {
	{ id = 4, name = "Combat potions", title = "COOLDOWN_VIEWER_TOOLTIP_POTION_COMBAT_TITLE", icon = "Interface/ICONS/INV_POTION_114", modern = "Interface/ICONS/inv_12_profession_alchemy_lightpotion_yellow" },
	{ id = 30, name = "Health potions", title = "COOLDOWN_VIEWER_TOOLTIP_POTION_HEALTH_TITLE", icon = "Interface/ICONS/INV_POTION_54", modern = "Interface/ICONS/inv_12_profession_alchemy_lightpotion_orange" },
	{ id = 1711, name = "Healthstones", title = "COOLDOWN_VIEWER_TOOLTIP_POTION_HEALTHSTONE_TITLE", icon = "Interface/ICONS/Warlock_ Healthstone" },
	{ id = 2566, name = "Demonic Healthstones", title = "COOLDOWN_VIEWER_TOOLTIP_POTION_DEMONIC_HEALTHSTONE_TITLE", icon = "Interface/ICONS/Warlock_ Bloodstone" },
}
local function Consumable(id)
	for _, definition in ipairs(consumables) do if definition.id == id then return definition end end
end
local definitions = {
	left = { prefix = "customUtilityLeft", title = "LEFT UTILITY", x = -280 },
	right = { prefix = "customUtilityRight", title = "RIGHT UTILITY", x = 280 },
}
local groups, requestedItems, requestedSpells, equipment = {}, {}, {}, {}
local arrangement
local slotNames = { [13] = "Trinket 1", [14] = "Trinket 2" }
local driver = CreateFrame("Frame")
local queued, updating, applying, equipmentDirty = false, false, false, true
local editorQueued, editorNeedsItems
local Refresh, Queue
local events = { "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "BAG_UPDATE_COOLDOWN",
	"BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
	"PLAYER_SPECIALIZATION_CHANGED", "SPELL_DATA_LOAD_RESULT", "ITEM_DATA_LOAD_RESULT",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_LOADED" }
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Number(value) return not Secret(value) and type(value) == "number" and value == value and math.abs(value) < math.huge end
local function DB() return NS.DB or BetterUIDB or {} end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local result = {}; for key, child in pairs(value) do result[key] = Copy(child) end; return result
end
local function Clamp(value, low, high, fallback)
	value = tonumber(value)
	return Number(value) and math.max(low, math.min(high, math.floor(value + 0.5))) or fallback
end

function Feature:GetGroupKeys()
	local order = DB().customUtilityGroupOrder
	if type(order) ~= "table" then return { "left", "right" } end
	local keys, seen = {}, {}
	for _, key in ipairs(order) do
		if type(key) == "string" and not seen[key] and (definitions[key] or key:match("^group%d+$")) then
			keys[#keys + 1] = key; seen[key] = true
			if #keys == 8 then break end
		end
	end
	return #keys > 0 and keys or { "left", "right" }
end
function Feature:GetGroupName(key)
	for index, value in ipairs(self:GetGroupKeys()) do if value == key then return "Group " .. index end end
	return "Group"
end
function Feature:HasGroup(key)
	for _, value in ipairs(self:GetGroupKeys()) do if value == key then return true end end
	return false
end

function Feature:GetGroup(key)
	local saved = DB().customUtilityGroups
	local group = type(saved) == "table" and saved[key]
	return type(group) == "table" and group or { entries = {} }
end

local function SaveGroup(key, group)
	if not Feature:HasGroup(key) then return end
	local saved = Copy(type(DB().customUtilityGroups) == "table" and DB().customUtilityGroups or {})
	saved[key] = group
	DB().customUtilityGroups = saved
end

function Feature:GetGroupLayout(key)
	local group, legacy = self:GetGroup(key), definitions[key]
	local prefix = legacy and legacy.prefix
	local enabled = group.enabled
	if enabled == nil then enabled = not prefix or DB()[prefix .. "Enabled"] ~= false end
	return { enabled = enabled, size = Clamp(group.size or (prefix and DB()[prefix .. "Size"]), 24, 64, 40),
		spacing = Clamp(group.spacing or (prefix and DB()[prefix .. "Spacing"]), 0, 16, 4),
		columns = Clamp(group.columns or (prefix and DB()[prefix .. "Columns"]), 1, 16, 2) }
end
function Feature:SetGroupLayout(key, options, deferRefresh)
	if not self:HasGroup(key) then return end
	local group = Copy(self:GetGroup(key))
	for _, field in ipairs({ "size", "spacing", "columns" }) do
		if options[field] ~= nil then
			local limits = field == "size" and { 24, 64, 40 } or (field == "spacing" and { 0, 16, 4 } or { 1, 16, 2 })
			group[field] = Clamp(options[field], unpack(limits))
		end
	end
	if type(options.enabled) == "boolean" then group.enabled = options.enabled end
	SaveGroup(key, group); if not deferRefresh then self:RefreshSettings() end
end
function Feature:AddGroup()
	local keys = self:GetGroupKeys(); if #keys >= 8 then return nil, "Maximum 8 groups." end
	local data = Copy(DB().customUtilityGroups or {})
	local index = 3; while data["group" .. index] do index = index + 1 end
	local key = "group" .. index; data[key] = { entries = {} }; keys[#keys + 1] = key
	DB().customUtilityGroups, DB().customUtilityGroupOrder = data, keys
	self:RefreshSettings(); return key
end
function Feature:RemoveGroup(key)
	if definitions[key] or not self:HasGroup(key) or #(self:GetGroup(key).entries or {}) > 0 then return false end
	local data = Copy(DB().customUtilityGroups or {}); data[key] = nil
	local keys = {}; for _, value in ipairs(self:GetGroupKeys()) do if value ~= key then keys[#keys + 1] = value end end
	DB().customUtilityGroups, DB().customUtilityGroupOrder = data, keys
	self:RefreshSettings(); return true
end

function Feature:GetEntryInfo(kind, id)
	local name, icon
	if kind == "slot" then
		local itemID = GetInventoryItemID("player", id)
		if Number(itemID) and itemID > 0 then
			name, icon = self:GetEntryInfo("item", itemID)
			return (slotNames[id] or "Equipment slot") .. " — " .. name, icon
		end
		return (slotNames[id] or "Equipment slot") .. " — empty/unavailable", "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
	elseif kind == "category" then
		local entry = Consumable(id)
		local artwork = entry and (DB().customUtilityModernPotionIcons ~= false and entry.modern or entry.icon)
		return entry and (_G[entry.title] or entry.name) or "Unknown CDM category", artwork or 134400
	elseif kind == "item" then
		name = C_Item.GetItemNameByID(id); icon = C_Item.GetItemIconByID(id)
		if (Secret(name) or not name) and not requestedItems[id] and C_Item.RequestLoadItemDataByID then
			requestedItems[id] = true; C_Item.RequestLoadItemDataByID(id)
		end
	else
		local info = C_Spell.GetSpellInfo(id)
		if not Secret(info) and info then name, icon = info.name, info.iconID end
		if (Secret(name) or not name) and not requestedSpells[id] and C_Spell.RequestLoadSpellData then
			requestedSpells[id] = true; C_Spell.RequestLoadSpellData(id)
		end
	end
	if Secret(name) or type(name) ~= "string" then name = (kind == "item" and "Item #" or "Spell #") .. id end
	if Secret(icon) then icon = nil end
	return name, icon or 134400
end

function Feature:AddEntry(key, kind, id)
	if not self:HasGroup(key) or (kind ~= "item" and kind ~= "spell" and kind ~= "category" and kind ~= "slot") or Secret(id) then return false end
	id = tonumber(id)
	if not Number(id) or id < 1 or id > 2147483647 or id ~= math.floor(id) then return false end
	if kind == "category" and not Consumable(id) then return false end
	if kind == "slot" and not slotNames[id] then return false end
	local group = Copy(self:GetGroup(key)); group.entries = group.entries or {}
	if #group.entries >= MAX_ENTRIES then return false end
	group.entries[#group.entries + 1] = { kind = kind, id = id, glow = "off", pulse = false }
	SaveGroup(key, group); self:RefreshSettings()
	return true
end

function Feature:TrackEntrySlot(key, index, slotID)
	if not slotNames[slotID] then return false end
	local group = Copy(self:GetGroup(key)); local entry = group.entries and group.entries[index]
	if not entry or (entry.kind ~= "item" and entry.kind ~= "slot") then return false end
	entry.kind, entry.id = "slot", slotID
	SaveGroup(key, group); self:RefreshSettings(); return true
end

function Feature:GetScopeText()
	if NS.CharacterSettingsPendingRestart then return "Restart WoW to enable specialization-specific storage." end
	local id, name
	if NS.GetCustomUtilitySpecialization then id, name = NS.GetCustomUtilitySpecialization() end
	return "Saved per specialization on this character" .. (id and (": " .. (name or ("Specialization " .. id))) or "") .. "."
end

function Feature:GetConsumables()
	local result = {}
	for _, entry in ipairs(consumables) do
		local name, icon = self:GetEntryInfo("category", entry.id)
		result[#result + 1] = { id = entry.id, name = name, icon = icon }
	end
	return result
end

function Feature:UpdateEntry(key, index, changes)
	local group = Copy(self:GetGroup(key)); local entry = group.entries and group.entries[index]
	if not entry then return end
	if changes.glow == "off" or changes.glow == "ready" or changes.glow == "combatReady" or changes.glow == "always" or changes.glow == "brief" then entry.glow = changes.glow end
	if type(changes.pulse) == "boolean" then entry.pulse = changes.pulse end
	SaveGroup(key, group); self:RefreshSettings()
end
function Feature:RemoveEntry(key, index)
	local group = Copy(self:GetGroup(key))
	if not group.entries or not group.entries[index] then return end
	table.remove(group.entries, index); SaveGroup(key, group); self:RefreshSettings()
end
function Feature:MoveEntry(key, index, direction)
	local group = Copy(self:GetGroup(key)); local entries = group.entries or {}
	local target = index + direction
	if not entries[index] or not entries[target] then return end
	entries[index], entries[target] = entries[target], entries[index]
	SaveGroup(key, group); self:RefreshSettings()
end
function Feature:TransferEntry(from, index, to, target, expected)
	if not self:HasGroup(from) or not self:HasGroup(to) or not Number(index) then return false, "Invalid group or entry." end
	local source = self:GetGroup(from).entries or {}
	if not source[index] or (expected and source[index] ~= expected) then return false, "Setup changed during drag; try again." end
	local destination = self:GetGroup(to).entries or {}
	if from ~= to and #destination >= MAX_ENTRIES then return false, "Destination is full (16 icons); nothing moved." end
	local saved = Copy(type(DB().customUtilityGroups) == "table" and DB().customUtilityGroups or {})
	saved[from] = saved[from] or { entries = {} }; saved[to] = saved[to] or { entries = {} }
	saved[from].entries = saved[from].entries or {}; saved[to].entries = saved[to].entries or {}
	local entry = table.remove(saved[from].entries, index)
	local list = saved[to].entries
	local position = Clamp(target, 1, #list + 1, #list + 1)
	table.insert(list, position, entry)
	DB().customUtilityGroups = saved
	self:RefreshSettings()
	return true, nil, position
end
function Feature:ResetPosition(key)
	local group = Copy(self:GetGroup(key)); group.position = nil
	SaveGroup(key, group); self:RefreshSettings()
end

function Feature:GetBagItems()
	local prep = NS.Features.DungeonPreparation
	local list = prep and prep:GetBagItems(true) or {}
	local seen = {}; for _, item in ipairs(list) do seen[item.id] = true end
	for slot = 1, 19 do
		local id = GetInventoryItemID("player", slot)
		if slotNames[slot] then
			local name, icon = self:GetEntryInfo("slot", slot)
			list[#list + 1] = { kind = "slot", id = slot, name = name, icon = icon, equipped = true }
		elseif not Secret(id) and id and not seen[id] then
			local name, icon = self:GetEntryInfo("item", id)
			list[#list + 1] = { id = id, name = name, icon = icon, count = 1, equipped = true }; seen[id] = true
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

function Feature:GetSpells()
	local result, seen = {}, {}
	if InCombatLockdown() or not C_SpellBook.GetNumSpellBookSkillLines then return result end
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		if info then
			for index = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = C_SpellBook.GetSpellBookItemInfo(index, Enum.SpellBookSpellBank.Player)
				if item and not Secret(item.spellID) and item.spellID and not item.isPassive and not item.isOffSpec
					and item.itemType == Enum.SpellBookItemType.Spell and not seen[item.spellID] then
					local name, icon = self:GetEntryInfo("spell", item.spellID)
					result[#result + 1] = { id = item.spellID, name = name, icon = icon }; seen[item.spellID] = true
				end
			end
		end
	end
	table.sort(result, function(a, b) return a.name < b.name end)
	return result
end

function Feature:AddFromCursor(key)
	local kind, a, b, c = GetCursorInfo()
	if Secret(kind) or Secret(a) or Secret(b) or Secret(c) then return false end
	local id
	if kind == "item" then id = a
	elseif kind == "spell" then
		id = c
		if not id and Number(a) then
			local info = C_SpellBook.GetSpellBookItemInfo(a, type(b) == "number" and b or Enum.SpellBookSpellBank.Player)
			if not Secret(info) and info then id = info.spellID end
		end
	end
	if Secret(id) or not id then return false end
	if self:AddEntry(key, kind, id) then ClearCursor(); return true end
	return false
end

local function StopPulse(slot)
	if slot.pulse then slot.pulse:Stop() end
	slot.glow:SetAlpha(1)
end

local function CancelBrief(slot, reset)
	if slot.flashTimer then slot.flashTimer:Cancel(); slot.flashTimer = nil end
	slot.flashActive = false
	if slot.entry and slot.entry.glow == "brief" then StopPulse(slot) end
	if reset then slot.lastReady, slot.doneSignal = nil, nil end
end

local function StartBrief(slot)
	CancelBrief(slot)
	slot.flashActive = true
	if slot.entry.pulse and slot.pulse then slot.pulse:Play() end
	local timer
	timer = C_Timer.NewTimer(Clamp(DB().customUtilityReadyGlowSeconds, 1, 10, 3), function()
		if slot.flashTimer ~= timer then return end
		slot.flashTimer, slot.flashActive = nil, false
		slot.glowHost:SetAlpha(0)
		StopPulse(slot)
	end)
	slot.flashTimer = timer
end

local function GetPingTarget(slot)
	if not Feature._enabled or not slot.frame:IsVisible() then return end
	local entry = slot.entry
	if not entry or not Number(entry.id) or entry.id < 1 or entry.id > 2147483647 or entry.id ~= math.floor(entry.id) then return end
	if entry.kind == "slot" then
		if not slotNames[entry.id] then return end
		-- Resolve equipment at the gesture, not from a possibly stale layout
		-- or cooldown snapshot. Restricted/empty slots have no ping target.
		local id = GetInventoryItemID("player", entry.id)
		if Number(id) and id > 0 and id <= 2147483647 and id == math.floor(id) then return "itemID", id end
	elseif entry.kind == "category" then
		if Consumable(entry.id) then return "spellCategoryID", entry.id end
	elseif entry.kind == "item" then return "itemID", entry.id
	elseif entry.kind == "spell" then return "spellID", entry.id end
end

local function CreateSlot(host)
	local frame = CreateFrame("Frame", nil, host)
	frame:EnableMouse(false); frame:EnableMouseMotion(true)
	local icon = frame:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(frame)
	local mask = frame:CreateMaskTexture(); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); mask:SetAllPoints(frame); icon:AddMaskTexture(mask)
	local overlay = frame:CreateTexture(nil, "OVERLAY"); overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(frame, icon, mask, overlay, 2) end
	local cooldown = CreateFrame("Cooldown", nil, frame, "CooldownFrameTemplate")
	cooldown:SetAllPoints(frame); cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe")
	cooldown:SetHideCountdownNumbers(false); cooldown:SetCountdownFont("GameFontHighlightOutline")
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, icon) end
	local top = CreateFrame("Frame", nil, frame); top:SetAllPoints(frame); top:SetFrameLevel(cooldown:GetFrameLevel() + 1); top:EnableMouse(false)
	local glowHost = CreateFrame("Frame", nil, top); glowHost:SetAllPoints(frame); glowHost:EnableMouse(false)
	local glow = NS.CooldownIconStyle and NS.CooldownIconStyle:CreateGlow(glowHost, frame)
	if not glow then
		glow = glowHost:CreateTexture(nil, "OVERLAY"); glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow"); glow:SetBlendMode("ADD")
		glow:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 2); glow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
	end
	local countOwner = top
	if NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() then
		countOwner = CreateFrame("Frame", nil, frame)
		countOwner:SetAllPoints(frame); countOwner:EnableMouse(false)
		countOwner:SetFrameLevel(glow:GetFrameLevel() + 1)
	end
	local count = countOwner:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
	count:SetTextColor(0, 1, 1, 1)
	count:SetPoint("BOTTOMRIGHT", -2, 2)
	local slot = { frame = frame, icon = icon, overlay = overlay, cooldown = cooldown, count = count, glowHost = glowHost, glow = glow }
	-- Native ping receiver contract, on our own display frame only. Blizzard's
	-- ping binding queries these methods and handles sending/eligibility.
	-- No normal clicks, spell casts, action-button hooks or ping API calls.
	frame.GetIsPingable = function() return GetPingTarget(slot) ~= nil end
	frame.GetAllowRadialWheel = function() return false end
	frame.GetTargetInfo = function()
		local field, id = GetPingTarget(slot)
		if field then return { [field] = id } end
		return {}
	end
	cooldown:SetScript("OnCooldownDone", function()
		if Feature._enabled and not applying and not updating and slot.entry then slot.doneSignal = true end
		if not updating then Queue() end
	end)
	frame:SetScript("OnEnter", function()
		if not DB().customUtilityShowTooltips then return end
		local entry = slot.entry; if not entry then return end
		GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
		if entry.kind == "category" then
			local name = Feature:GetEntryInfo(entry.kind, entry.id)
			GameTooltip:SetText(name)
			GameTooltip:AddLine("Blizzard CDM shared cooldown across potion/item variants. Inventory quantities are not checked for generic categories.", 1, 1, 1, true)
			GameTooltip:Show()
		elseif entry.kind == "slot" then GameTooltip:SetInventoryItem("player", entry.id)
		elseif entry.kind == "item" then GameTooltip:SetItemByID(entry.id) else GameTooltip:SetSpellByID(entry.id) end
	end)
	frame:SetScript("OnLeave", function() if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end end)
	frame:SetMouseClickEnabled(false)
	return slot
end

local function EnsureGroup(key)
	if groups[key] then return groups[key] end
	local host = CreateFrame("Frame", nil, UIParent); host:SetMovable(true); host:SetClampedToScreen(true)
	local header = CreateFrame("Button", nil, host); header:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 0, 2); header:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 0, 2)
	NS.ReminderStyle.Header(header, Feature:GetGroupName(key):upper())
	header:EnableMouse(true); header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function() if not InCombatLockdown() and not DB().customUtilityLocked then host:StartMoving() end end)
	header:SetScript("OnDragStop", function()
		host:StopMovingOrSizing()
		local x, y = host:GetCenter(); local ux, uy = UIParent:GetCenter()
		if Number(x) and Number(y) and Number(ux) and Number(uy) then
			local group = Copy(Feature:GetGroup(key)); group.position = { x = x - ux, y = y - uy }; SaveGroup(key, group)
		end
	end)
	groups[key] = { host = host, header = header, slots = {} }
	return groups[key]
end

local function Glow(slot, available, predicate, invert, desaturated, unknown)
	local entry = slot.entry
	-- The native texture setter accepts restricted booleans; never negate
	-- a restricted cooldown flag in Lua or query desaturation back.
	if not available then slot.icon:SetDesaturated(true)
	elseif invert then slot.icon:SetDesaturated(desaturated)
	else slot.icon:SetDesaturated(not predicate) end -- item/no-source predicates are public
	local ready
	if not unknown and not Secret(predicate) then if invert then ready = not predicate else ready = predicate end end
	if entry.glow == "brief" then
		if not available or unknown or ready == false then CancelBrief(slot)
		elseif (ready == true and slot.lastReady == false) or (slot.doneSignal and ready == nil and not slot.flashActive) then StartBrief(slot) end
	end
	if available then slot.lastReady = ready else slot.lastReady = nil end
	slot.doneSignal = nil
	local show = available and (entry.glow == "ready" or entry.glow == "combatReady" or entry.glow == "always" or (entry.glow == "brief" and slot.flashActive))
	if entry.glow == "combatReady" and not InCombatLockdown() then show = false end
	if not show then slot.glowHost:SetAlpha(0)
	elseif entry.glow == "always" then slot.glowHost:SetAlpha(1)
	else slot.glowHost:SetAlphaFromBoolean(predicate, invert and 0 or 1, invert and 1 or 0) end
end

local function KnownSpell(spellID)
	local known = C_SpellBook.IsSpellKnownOrInSpellBook(spellID)
	if Secret(known) then return nil end
	if known == true then return true end
	if C_Spell.GetOverrideSpell then
		local override = C_Spell.GetOverrideSpell(spellID)
		if Secret(override) then return nil end
		if Number(override) and override > 0 and override <= 2147483647 and override == math.floor(override) and override ~= spellID then
			local overrideKnown = C_SpellBook.IsSpellKnownOrInSpellBook(override)
			if Secret(overrideKnown) or overrideKnown == nil then return nil end
			if overrideKnown == true then return true end
		end
	end
	return known
end
local function UpdateSlot(slot)
	local entry = slot.entry; if not entry then return end
	-- Reset on reuse too: an item/category must not retain a spell's faint
	-- usable-charge sweep. Active aura overlays own their separate cooldowns.
	slot.cooldown:SetSwipeColor(0, 0, 0, .7)
	if entry.kind == "category" then
		slot.count:SetText(""); slot.icon:SetDesaturated(false)
		if not C_Spell.GetLastCategoryCooldownSource then
			slot.cooldown:SetCooldown(0, 0); Glow(slot, false, false); return
		end
		local spellID = C_Spell.GetLastCategoryCooldownSource(entry.id)
		if not Secret(spellID) and spellID == nil then
			-- Like native CDM, no recorded category source means no active
			-- category cooldown. This is not a stock/usable-item assertion.
			slot.cooldown:SetCooldown(0, 0); Glow(slot, true, true)
		else
			-- This API explicitly accepts restricted spell identifiers. Pass
			-- through to native duration rendering; never inspect/index them.
			local duration = C_Spell.GetSpellCooldownDuration(spellID, true)
			if not Secret(duration) and duration then
				slot.cooldown:SetCooldownFromDurationObject(duration)
				local active = duration:IsActive()
				Glow(slot, true, active, true, active)
			else slot.cooldown:SetCooldown(0, 0); Glow(slot, false, false) end
		end
	elseif entry.kind == "item" or entry.kind == "slot" then
		local isSlot = entry.kind == "slot"
		local itemID = entry.id
		if isSlot then
			itemID = GetInventoryItemID("player", entry.id)
			if not Number(itemID) or itemID <= 0 then itemID = nil end
			if slot.resolvedItemID ~= itemID then CancelBrief(slot, true); slot.resolvedItemID = itemID end
			local _, icon = Feature:GetEntryInfo("slot", entry.id); slot.icon:SetTexture(icon)
		end
		local count
		if isSlot then count = itemID and 1 or 0 else count = C_Item.GetItemCount(itemID) end
		if Number(count) and count == 0 and equipment[itemID] then count = 1 end
		slot.count:SetText(isSlot and "" or (Number(count) and count == 1 and "" or count))
		local owned = Number(count) and count > 0
		slot.icon:SetDesaturated(not owned)
		if isSlot and not owned then slot.cooldown:SetCooldown(0, 0); Glow(slot, false, false); return end
		local start, duration, enabled, isOnGCD
		if isSlot then start, duration, enabled, isOnGCD = GetInventoryItemCooldown("player", entry.id)
		else start, duration, enabled = C_Item.GetItemCooldown(itemID) end
		if Secret(enabled) or (isSlot and Secret(isOnGCD)) then
			-- Preserve native timing output, but never guess readiness from a
			-- restricted enabled/GCD flag or turn its expiry into a ready alert.
			if Number(start) and Number(duration) then slot.cooldown:SetCooldown(start, duration)
			else slot.cooldown:SetCooldown(0, 0) end
			Glow(slot, owned, false, false, nil, true); return
		end
		if Number(start) and Number(duration) then
			local ready = (isSlot and isOnGCD == true) or duration == 0 or start + duration <= GetTime()
			if ready then slot.cooldown:SetCooldown(0, 0) else slot.cooldown:SetCooldown(start, duration) end
			Glow(slot, owned, not Secret(enabled) and (enabled == true or enabled == 1) and ready)
		else slot.cooldown:SetCooldown(0, 0); Glow(slot, owned, false, false, nil, true) end
	else
		local available = KnownSpell(entry.id) == true
		slot.icon:SetDesaturated(not available)
		local spellID = entry.id
		if C_Spell.GetOverrideSpell then
			local override = C_Spell.GetOverrideSpell(spellID)
			if Number(override) and override > 0 and override <= 2147483647 and override == math.floor(override) then spellID = override end
		end
		local tricks = NS.Features.TricksOfTheTrade
		if tricks and tricks.ResolveCooldownSpellID then spellID = tricks:ResolveCooldownSpellID(spellID) end
		local duration = C_Spell.GetSpellCooldownDuration(spellID, true)
		local charges = C_Spell.GetSpellCharges(spellID)
		local recharge = C_Spell.GetSpellChargeDuration(spellID)
		local chargeReady = true
		local hasCharges = false
		local chargeUnknown = false
		local fullyCharged = false
		local normalActive = not Secret(duration) and duration and duration:IsActive()
		if NS.CooldownIconStyle and NS.CooldownIconStyle.GetChargeSwipeAlpha then
			local unavailable
			if not Secret(duration) and duration then unavailable = normalActive end
			slot.cooldown:SetSwipeColor(0, 0, 0, NS.CooldownIconStyle:GetChargeSwipeAlpha(charges, .7, unavailable))
		end
		local display = duration
		slot.count:SetText("")
		if Secret(charges) then chargeReady, chargeUnknown = false, true
		elseif charges then
			local maximum = charges.maxCharges
			fullyCharged = Number(maximum) and maximum > 0 and Number(charges.currentCharges) and charges.currentCharges >= maximum
			-- Only genuine multi-charge availability supersedes an ordinary
			-- cooldown. A one-charge bookkeeping record (e.g. Shiv) must not
			-- make an active cooldown look ready. Unknown maxima stay cautious.
			hasCharges = Number(maximum) and maximum > 1
			-- Some single-use spells expose a one-charge bookkeeping record.
			-- That is not a natural stack/count display. Only multi-charge
			-- spells show a counter (including one remaining out of two).
			if Number(maximum) and maximum > 1 then
				slot.count:SetText(charges.currentCharges)
			end
			-- Restricted charge counts are never interpreted in Lua. Their
			-- native count/recharge still renders, but ready glow is unknown.
			if not Number(maximum) or not Number(charges.currentCharges) then
				chargeReady, chargeUnknown = false, true
			elseif hasCharges or charges.currentCharges == 0 then
				chargeReady = charges.currentCharges > 0
			end
		end
		if not fullyCharged and not Secret(recharge) and recharge then
			local recharging = recharge:IsActive()
			if not Secret(recharging) then
				if recharging == true then display = recharge end
			elseif hasCharges or Secret(duration) or not duration or (not Secret(normalActive) and normalActive == false) then
				-- Private recharge predicates cannot be tested in Lua. Prefer
				-- recharge for genuine multiple charges or when the ordinary
				-- source is unavailable/inactive; otherwise retain normal CD.
				display = recharge
			end
		end
		-- Set the widget once. clearIfZero=false is not a conditional source
		-- selector and must not be used to overlay an empty recharge on Shiv.
		if not Secret(display) and display then slot.cooldown:SetCooldownFromDurationObject(display)
		else slot.cooldown:SetCooldown(0, 0) end
		-- Invert in native code: zero/expired cooldowns are not active. Do not
		-- boolean-test a potentially restricted duration predicate in Lua.
		local visualActive = true
		local unknown = true
		if not Secret(duration) and duration then visualActive = normalActive; unknown = false end
		local active = visualActive
		if hasCharges and chargeReady then active, visualActive, unknown = false, false, false
		elseif not chargeReady then
			active = true
			if not chargeUnknown then visualActive, unknown = true, false
			else unknown = true end
		end
		Glow(slot, available, active, true, visualActive, unknown)
	end
end

Refresh = function()
	if not Feature._enabled then return end
	updating = true
	if equipmentDirty then
		wipe(equipment)
		for index = 1, 19 do local id = GetInventoryItemID("player", index); if not Secret(id) and id then equipment[id] = true end end
		equipmentDirty = false
	end
	for _, group in pairs(groups) do
		if group.host:IsShown() then for _, slot in ipairs(group.slots) do if slot.frame:IsShown() then UpdateSlot(slot) end end end
	end
	updating = false
end
Queue = function()
	if not Feature._enabled or queued then return end
	queued = true
	C_Timer.After(0, function() queued = false; if Feature._enabled then Refresh() end end)
end

function Feature:Apply()
	if InCombatLockdown() then self._pending = true; return end
	self._pending = nil
	if not self._enabled then return end
	updating, applying = true, true
	local alive = {}
	for groupIndex, key in ipairs(self:GetGroupKeys()) do
		alive[key] = true
		local definition, config = definitions[key], self:GetGroup(key)
		local layout = self:GetGroupLayout(key)
		local enabled = layout.enabled
		-- Filter the display, never the saved setup or manager boards. A talent
		-- can return later; unknown/restricted availability is not proof of absence.
		local savedEntries = type(config.entries) == "table" and config.entries or {}
		local entries = {}
		for index = 1, math.min(MAX_ENTRIES, #savedEntries) do
			local entry = savedEntries[index]
			if entry.kind ~= "spell" or KnownSpell(entry.id) ~= false then entries[#entries + 1] = entry end
		end
		local count = #entries
		local editing = NS.AddonEditMode and NS.AddonEditMode:IsEditing("customUtility:" .. key)
		local locked = NS.AddonEditMode or DB().customUtilityLocked
		local preview = editing or not locked
		if enabled and (count > 0 or preview) then
			local group = EnsureGroup(key)
			group.header.Label:SetText(self:GetGroupName(key):upper())
			-- CDM's native icon grids use padding - 4. Match that footprint;
			-- square art has two inset units per side, so zero truly touches.
			local size, gap = layout.size, layout.spacing - 4
			local total = preview and math.max(count, 4) or count
			local columns = math.min(total, layout.columns)
			group.host:SetSize(columns * (size + gap) - gap, math.ceil(total / columns) * (size + gap) - gap)
			group.host:ClearAllPoints()
			local position = config.position
			if type(position) == "table" and Number(position.x) and Number(position.y) then
				group.host:SetPoint("CENTER", UIParent, "CENTER", position.x, position.y)
			elseif EssentialCooldownViewer then
				if key == "left" then group.host:SetPoint("RIGHT", EssentialCooldownViewer, "LEFT", -10, 0)
				elseif key == "right" then group.host:SetPoint("LEFT", EssentialCooldownViewer, "RIGHT", 10, 0)
				else group.host:SetPoint("TOPLEFT", EssentialCooldownViewer, "BOTTOMLEFT", (groupIndex - 3) * 110, -60) end
			else group.host:SetPoint("CENTER", UIParent, "CENTER", definition and definition.x or (groupIndex - 3) * 110, -140) end
			group.header:SetShown(not locked)
			for index = 1, total do
				local slot = group.slots[index] or CreateSlot(group.host); group.slots[index] = slot
				local previous, nextEntry = slot.entry, entries[index]
				if not previous or not nextEntry or previous.kind ~= nextEntry.kind or previous.id ~= nextEntry.id or previous.glow ~= nextEntry.glow then CancelBrief(slot, true) end
				slot.entry = entries[index] and Copy(entries[index]) or nil
				if slot.entry then slot.frame:SetAttribute("ping-receiver", true)
				else slot.frame:ClearAttribute("ping-receiver") end
				slot.frame:EnableMouseMotion(DB().customUtilityShowTooltips == true)
				if not DB().customUtilityShowTooltips and GameTooltip and GameTooltip:IsOwned(slot.frame) then GameTooltip:Hide() end
				slot.frame:ClearAllPoints(); slot.frame:SetPoint("TOPLEFT", group.host, "TOPLEFT", ((index - 1) % columns) * (size + gap), -math.floor((index - 1) / columns) * (size + gap))
				slot.frame:SetSize(size, size); slot.overlay:ClearAllPoints()
				slot.overlay:SetPoint("TOPLEFT", slot.frame, "TOPLEFT", -size / 5, size / 6); slot.overlay:SetPoint("BOTTOMRIGHT", slot.frame, "BOTTOMRIGHT", size / 5, -size / 6)
				local icon
				if slot.entry then local name; name, icon = self:GetEntryInfo(slot.entry.kind, slot.entry.id) end
				slot.icon:SetTexture(icon or 134400); slot.icon:SetDesaturated(false)
				slot.frame:SetAlpha(slot.entry and 1 or 0.35); slot.count:SetText(""); slot.cooldown:SetCooldown(0, 0); slot.glowHost:SetAlpha(0)
				StopPulse(slot)
				if slot.entry and slot.entry.pulse and slot.entry.glow ~= "off" then
					if not slot.pulse then
						local minimum = NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() and 0.2 or 0.45
						slot.pulse = slot.glow:CreateAnimationGroup(); slot.pulse:SetLooping("REPEAT")
						local up = slot.pulse:CreateAnimation("Alpha"); up:SetFromAlpha(minimum); up:SetToAlpha(1); up:SetDuration(0.8); up:SetOrder(1)
						local down = slot.pulse:CreateAnimation("Alpha"); down:SetFromAlpha(1); down:SetToAlpha(minimum); down:SetDuration(0.8); down:SetOrder(2)
					end
					if slot.entry.glow ~= "brief" or slot.flashActive then slot.pulse:Play() end
				end
				slot.frame:Show()
				if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Apply(slot) end
				if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:ApplySlot(slot) end
			end
			for index = total + 1, #group.slots do
				local slot = group.slots[index]; slot.frame:Hide(); StopPulse(slot); CancelBrief(slot, true); slot.entry = nil; slot.cooldown:SetCooldown(0, 0)
				if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Stop(slot) end
				if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:StopSlot(slot) end
			end
			group.host:Show()
		elseif groups[key] then
			groups[key].host:Hide()
			for _, slot in ipairs(groups[key].slots) do
				StopPulse(slot); CancelBrief(slot, true); slot.cooldown:SetCooldown(0, 0)
				if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Stop(slot) end
				if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:StopSlot(slot) end
			end
		end
	end
	for key, group in pairs(groups) do
		if not alive[key] then
			group.host:Hide()
			for _, slot in ipairs(group.slots) do
				StopPulse(slot); CancelBrief(slot, true); slot.cooldown:SetCooldown(0, 0)
				if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Stop(slot) end
				if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:StopSlot(slot) end
			end
		end
	end
	updating, applying = false, false
	Refresh()
	if NS.SyncCustomUtilityEditMode then NS.SyncCustomUtilityEditMode() end
end

function Feature:GetEditModeFrame(key) return groups[key] and groups[key].host end
function Feature:SetGroupPosition(key, x, y)
	if InCombatLockdown() or not self:HasGroup(key) or not Number(x) or not Number(y) then return end
	local group = Copy(self:GetGroup(key)); group.position = { x = x, y = y }; SaveGroup(key, group)
end
function Feature:SaveGroupPosition(key)
	local host = self:GetEditModeFrame(key); if not host or InCombatLockdown() then return end
	local x, y = host:GetCenter(); local px, py = UIParent:GetCenter()
	if Number(x) and Number(y) and Number(px) and Number(py) then self:SetGroupPosition(key, x - px, y - py) end
end
function Feature:CaptureGroupAppearance(key)
	local saved = DB().customUtilityGroups
	local group = type(saved) == "table" and saved[key] or nil
	local result = {}
	for _, field in ipairs({ "size", "spacing", "columns", "position" }) do result[field] = Copy(group and group[field]) end
	return result
end
function Feature:RestoreGroupAppearance(key, values)
	if not self:HasGroup(key) then return end
	local saved = Copy(DB().customUtilityGroups or {}); local group = saved[key] or {}
	for _, field in ipairs({ "size", "spacing", "columns", "position" }) do group[field] = Copy(values[field]) end
	saved[key] = next(group) and group or nil; DB().customUtilityGroups = saved
end
function Feature:ClearEditModePreview()
	for _, group in pairs(groups) do
		group.header:Hide()
		for _, slot in ipairs(group.slots) do if not slot.entry then slot.frame:Hide() end end
	end
end

function Feature:RefreshSettings()
	if DB().enableCustomUtility then self:Enable() else self:Disable() end
	if not InCombatLockdown() then
		if self.settingsRefresh then self.settingsRefresh() end
		if self.editorRefresh then self.editorRefresh() end
	end
end
function Feature:RefreshSpecialization()
	updating, applying = true, true
	for _, group in pairs(groups) do
		group.host:StopMovingOrSizing(); group.host:Hide()
		for _, slot in ipairs(group.slots) do
			CancelBrief(slot, true); StopPulse(slot); slot.entry, slot.resolvedItemID = nil, nil
			if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Stop(slot) end
			if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:StopSlot(slot) end
			slot.cooldown:SetCooldown(0, 0)
			if GameTooltip and GameTooltip:IsOwned(slot.frame) then GameTooltip:Hide() end
		end
	end
	updating, applying = false, false
	if arrangement then arrangement.profileChanged() end
	self:RefreshSettings()
end
function Feature:Enable()
	if not self._enabled then
		for _, event in ipairs(events) do driver:RegisterEvent(event) end
		equipmentDirty = true
	end
	self._enabled = true
	self:Apply()
end
function Feature:Disable()
	if not self._enabled and not self._pending then return end
	self._enabled, self._pending = false, nil
	driver:UnregisterAllEvents()
	for _, group in pairs(groups) do
		group.host:Hide()
		for _, slot in ipairs(group.slots) do
			StopPulse(slot); CancelBrief(slot, true); slot.cooldown:SetCooldown(0, 0)
			if NS.CustomUtilityPotionAura then NS.CustomUtilityPotionAura:Stop(slot) end
			if NS.Features.TricksOfTheTrade then NS.Features.TricksOfTheTrade:StopSlot(slot) end
			if GameTooltip and GameTooltip:IsOwned(slot.frame) then GameTooltip:Hide() end
		end
	end
	if NS.SyncCustomUtilityEditMode then NS.SyncCustomUtilityEditMode() end
end

local function QueueEditorRefresh(items)
	if InCombatLockdown() then return end
	local managerShown = arrangement and arrangement.window:IsShown()
	if not managerShown and not (NS.IsSettingsOpen and NS.IsSettingsOpen()) then return end
	editorNeedsItems = editorNeedsItems or items
	if editorQueued then return end
	editorQueued = true
	C_Timer.After(0, function()
		editorQueued = false
		local reload = editorNeedsItems; editorNeedsItems = nil
		if InCombatLockdown() then return end
		if NS.IsSettingsOpen and NS.IsSettingsOpen() and Feature.settingsRefresh then Feature.settingsRefresh() end
		if arrangement and arrangement.window:IsShown() then
			if reload and Feature.editorReloadItems then Feature.editorReloadItems()
			elseif Feature.editorRefresh then Feature.editorRefresh() end
		end
	end)
end
driver:SetScript("OnEvent", function(_, event, arg1)
	if not Feature._enabled then return end
	if event == "PLAYER_SPECIALIZATION_CHANGED" and NS.RefreshCustomUtilityProfile then return end
	if event == "ADDON_LOADED" and (Secret(arg1) or arg1 ~= "Blizzard_CooldownViewer") then return end
	if event == "ITEM_DATA_LOAD_RESULT" and (Secret(arg1) or not requestedItems[arg1]) then return end
	if event == "SPELL_DATA_LOAD_RESULT" and (Secret(arg1) or not requestedSpells[arg1]) then return end
	if event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then equipmentDirty = true end
	if event == "PLAYER_EQUIPMENT_CHANGED" then QueueEditorRefresh(true) end
	if event == "PLAYER_REGEN_ENABLED" and Feature._pending then Feature:Apply()
	elseif event == "SPELLS_CHANGED" or event == "PLAYER_SPECIALIZATION_CHANGED" or event == "ADDON_LOADED"
		or event == "SPELL_DATA_LOAD_RESULT" or event == "ITEM_DATA_LOAD_RESULT" then
		Feature:Apply()
		QueueEditorRefresh(event == "ITEM_DATA_LOAD_RESULT")
	else Queue() end
end)

-- Runtime handles are addon-owned, useful for focused diagnostics/tests.
if NS.RegisterPerformanceProbe then
	NS.RegisterPerformanceProbe("Custom Utility refresh", function() return Refresh end, function(fn) Refresh = fn end)
	NS.RegisterPerformanceProbe("Custom Utility slots", function() return UpdateSlot end, function(fn) UpdateSlot = fn end)
end
Feature.groups = groups

-- Arrangement is an editor for saved entries, never a native action/spell
-- cursor. The ghost uses native movement while dragged: no Lua OnUpdate.
local function FitEditorWindow(window)
	local scale = math.min(1, math.max(1, UIParent:GetWidth() - 40) / 960)
	window:SetScale(scale)
	window:SetSize(960, math.min(720, math.max(1, UIParent:GetHeight() - 40) / scale))
end
local function ScrollToEditorGroup(state, key)
	if not key then return end
	for index, candidate in ipairs(Feature:GetGroupKeys()) do if candidate == key then
		state.viewport:SetVerticalScroll(math.min(state.viewport:GetVerticalScrollRange(), math.floor((index - 1) / 2) * 236))
		return
	end end
end
function Feature:OpenEditor(groupKey)
	if InCombatLockdown() then
		if NS.Print then NS.Print("Settings are unavailable during combat.") end
		return
	end
	if not self:HasGroup(groupKey) then groupKey = nil end
	if arrangement then
		if groupKey then
			arrangement.selected, arrangement.index = groupKey, nil
			arrangement.inspectorScroll:SetVerticalScroll(0)
		end
		FitEditorWindow(arrangement.window); arrangement.window:Show(); arrangement.window:Raise(); arrangement.refresh()
		ScrollToEditorGroup(arrangement, groupKey)
		arrangement.loadChoices(arrangement.sourceKind or "item"); return arrangement
	end
	local state = { boards = {}, selected = groupKey or self:GetGroupKeys()[1] }
	arrangement = state
	local window = CreateFrame("Frame", "BetterUICustomUtilityArrange", UIParent)
	window:Hide()
	state.window = window
	window:SetFrameStrata("FULLSCREEN_DIALOG"); window:SetFrameLevel(700); FitEditorWindow(window); window:SetPoint("CENTER", UIParent, "CENTER")
	window:SetClampedToScreen(true); window:SetMovable(true); window:EnableMouse(true)
	local bg = window:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(window); bg:SetColorTexture(0.07, 0.07, 0.07, 0.98)
	local title = CreateFrame("Button", nil, window); title:SetPoint("TOPLEFT"); title:SetPoint("TOPRIGHT"); title:SetHeight(30)
	NS.ReminderStyle.Header(title, "CUSTOM UTILITY GROUPS")
	title:RegisterForDrag("LeftButton")
	title:SetScript("OnDragStart", function() window:StartMoving() end)
	title:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local close = CreateFrame("Button", nil, window, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() window:Hide() end)
	local hint = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 16, -36); hint:SetPoint("RIGHT", window, "RIGHT", -160, 0); hint:SetHeight(36); hint:SetJustifyH("LEFT")
	local status = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("BOTTOMLEFT", 16, 10); status:SetPoint("RIGHT", window, "RIGHT", -16, 0); status:SetHeight(36); status:SetJustifyH("LEFT")
	local ghost = CreateFrame("Frame", nil, UIParent); ghost:SetFrameStrata("TOOLTIP"); ghost:SetSize(42, 42)
	state.ghost = ghost
	ghost:SetMovable(true); ghost:EnableMouse(false); ghost:SetAlpha(0.85); ghost:Hide()
	local ghostIcon = ghost:CreateTexture(nil, "OVERLAY"); ghostIcon:SetAllPoints(ghost)
	local ghostMask = ghost:CreateMaskTexture(); ghostMask:SetAtlas("UI-HUD-CoolDownManager-Mask"); ghostMask:SetAllPoints(ghost); ghostIcon:AddMaskTexture(ghostMask)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(ghost, ghostIcon, ghostMask, nil, 2) end
	local release = CreateFrame("Frame")
	state.release = release
	local list = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
	state.viewport = list
	list.scrollBarHideable = true
	list:SetPoint("TOPLEFT", 16, -80); list:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", 580, 54)
	local groupContent = CreateFrame("Frame", nil, list); groupContent:SetSize(564, 1); list:SetScrollChild(groupContent)
	local inspectorScroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
	inspectorScroll.scrollBarHideable = true
	inspectorScroll:SetPoint("TOPRIGHT", -34, -78); inspectorScroll:SetPoint("BOTTOMRIGHT", -34, 54); inspectorScroll:SetWidth(314)
	local inspector = CreateFrame("Frame", nil, inspectorScroll); inspector:SetSize(314, 640); inspectorScroll:SetScrollChild(inspector)
	state.inspectorScroll, state.inspectorContent = inspectorScroll, inspector
	local function Label(parent, text, y)
		local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("TOPLEFT", 0, y); label:SetPoint("RIGHT", parent, "RIGHT"); label:SetJustifyH("LEFT"); label:SetText(text); return label
	end
	local function Button(parent, text, width, x, y, callback)
		local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		button:SetSize(width, 24); button:SetPoint("TOPLEFT", x, y); button:SetText(text); button:SetScript("OnClick", callback); return button
	end
	local heading = Label(inspector, "", 0)
	local shown = CreateFrame("CheckButton", nil, inspector, "UICheckButtonTemplate"); shown:SetPoint("TOPLEFT", 0, -20)
	shown.Text:SetText("Show group")
	shown:SetScript("OnClick", function(self) Feature:SetGroupLayout(state.selected, { enabled = self:GetChecked() and true or false }) end)
	local sliders = {}
	for index, option in ipairs({ { "size", "Icon size", 24, 64 }, { "spacing", "Spacing", 0, 16 }, { "columns", "Columns (1 = vertical)", 1, 16 } }) do
		local field = option[1]
		local slider = CreateFrame("Slider", nil, inspector, "OptionsSliderTemplate")
		slider:SetPoint("TOPLEFT", 12, -70 - (index - 1) * 46); slider:SetWidth(270)
		slider:SetMinMaxValues(option[3], option[4]); slider:SetValueStep(1); slider:SetObeyStepOnDrag(true)
		slider.Low:SetText(option[3]); slider.High:SetText(option[4])
		slider:SetScript("OnValueChanged", function(_, value)
			if state.refreshing then return end
			Feature:SetGroupLayout(state.selected, { [field] = math.floor(value + 0.5) })
		end)
		sliders[index] = { widget = slider, field = field, title = option[2] }
	end
	Button(inspector, "Reset position", 148, 0, -204, function() Feature:ResetPosition(state.selected) end)
	local removeGroup = Button(inspector, "Remove empty group", 158, 156, -204, function()
		if not Feature:RemoveGroup(state.selected) then status:SetText("Only empty added groups can be removed. Hide Group 1/2 with Show group.") end
	end)
	local entryLabel = Label(inspector, "Select an icon to edit its glow.", -240); entryLabel:SetHeight(32)
	local glowModes = { { "off", "Off" }, { "ready", "Ready" }, { "combatReady", "Ready in combat" }, { "brief", "Briefly when ready" }, { "always", "Always" } }
	local function SelectedEntry() return (Feature:GetGroup(state.selected).entries or {})[state.index] end
	local glowButton = Button(inspector, "Glow", 226, 0, -276, function(self)
		local selectedGroup, selectedIndex, expected = state.selected, state.index, SelectedEntry()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			if menu.SetTag then menu:SetTag("MENU_BETTERUI_CUSTOM_UTILITY_GLOW") end
			for _, mode in ipairs(glowModes) do
				local key = mode[1]
				menu:CreateRadio(mode[2], function() local entry = SelectedEntry(); return entry == expected and entry and entry.glow == key end,
					function()
						if SelectedEntry() == expected and expected then Feature:UpdateEntry(selectedGroup, selectedIndex, { glow = key }) end
					end)
			end
		end)
	end)
	local removeEntry = Button(inspector, "Remove", 80, 234, -276, function()
		local index = state.index; state.index = nil; Feature:RemoveEntry(state.selected, index)
	end)
	local pulse = CreateFrame("CheckButton", nil, inspector, "UICheckButtonTemplate"); pulse:SetPoint("TOPLEFT", 0, -304); pulse.Text:SetText("Gentle pulse instead of steady")
	pulse:SetScript("OnClick", function(self) Feature:UpdateEntry(state.selected, state.index, { pulse = self:GetChecked() and true or false }) end)
	local trackSlot = Button(inspector, "Track equipped slot...", 314, 0, -336, function(self)
		local selectedGroup, selectedIndex, expected = state.selected, state.index, SelectedEntry()
		MenuUtil.CreateContextMenu(self, function(_, menu)
			if menu.SetTag then menu:SetTag("MENU_BETTERUI_CUSTOM_UTILITY_EQUIPMENT") end
			menu:CreateTitle("Follow equipment slot, not item ID")
			for _, id in ipairs({ 13, 14 }) do
				local slotID = id
				local name = Feature:GetEntryInfo("slot", slotID)
				menu:CreateRadio(name, function() return expected and expected.kind == "slot" and expected.id == slotID end,
					function() if expected and SelectedEntry() == expected then Feature:TrackEntrySlot(selectedGroup, selectedIndex, slotID) end end)
			end
		end)
	end)
	local addTitle = Label(inspector, "", -374)
	local choices, filtered, choiceRows, sourceKind = {}, {}, {}, "item"
	local search = CreateFrame("EditBox", nil, inspector, "InputBoxTemplate"); search:SetPoint("TOPLEFT", 8, -434); search:SetSize(288, 24); search:SetAutoFocus(false)
	local results = CreateFrame("ScrollFrame", nil, inspector, "UIPanelScrollFrameTemplate")
	results.scrollBarHideable = true
	results:SetPoint("TOPLEFT", 0, -466); results:SetPoint("TOPRIGHT", inspector, "TOPRIGHT", -28, -466); results:SetHeight(162)
	local resultsBody = CreateFrame("Frame", nil, results); resultsBody:SetSize(280, 1); results:SetScrollChild(resultsBody)
	local function RenderChoices()
		local first = math.floor(results:GetVerticalScroll() / 28) + 1
		for rowIndex = 1, 7 do
			local row = choiceRows[rowIndex]
			if not row then
				row = CreateFrame("Button", nil, resultsBody); choiceRows[rowIndex] = row; row:SetHeight(28)
				row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(24, 24); row.icon:SetPoint("LEFT", 0, 0)
				row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); row.label:SetPoint("LEFT", row.icon, "RIGHT", 5, 0); row.label:SetPoint("RIGHT"); row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
				row:SetScript("OnClick", function(self)
					if self.choice and Feature:AddEntry(state.selected, self.choice.kind or sourceKind, self.choice.id) then
						state.index = #Feature:GetGroup(state.selected).entries
						inspectorScroll:SetVerticalScroll(0); state.refresh()
					else status:SetText("Group is full or this selection is unavailable.") end
				end)
				row:SetScript("OnEnter", function(self)
					if not self.choice then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					if self.choice.kind == "slot" then GameTooltip:SetInventoryItem("player", self.choice.id)
					elseif sourceKind == "item" then GameTooltip:SetItemByID(self.choice.id)
					elseif sourceKind == "spell" then GameTooltip:SetSpellByID(self.choice.id)
					else GameTooltip:SetText(self.choice.name); GameTooltip:AddLine("Native CDM shared cooldown; no inventory count.", 1, 1, 1, true); GameTooltip:Show() end
				end)
				row:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
			end
			local index = first + rowIndex - 1; row.choice = filtered[index]
			if row.choice then
				row:ClearAllPoints(); row:SetPoint("TOPLEFT", resultsBody, "TOPLEFT", 0, -(index - 1) * 28); row:SetPoint("RIGHT", resultsBody, "RIGHT")
				row.icon:SetTexture(row.choice.icon or 134400); row.label:SetText(row.choice.name .. (row.choice.equipped and " (equipped)" or (row.choice.count and (" ×" .. row.choice.count) or ""))); row:Show()
			else row:Hide() end
		end
	end
	local function FilterChoices()
		filtered = {}; local query = search:GetText():lower()
		for _, choice in ipairs(choices) do if (choice.name .. " " .. choice.id):lower():find(query, 1, true) then filtered[#filtered + 1] = choice end end
		resultsBody:SetHeight(math.max(1, #filtered * 28)); results:SetVerticalScroll(0); results:UpdateScrollChildRect(); RenderChoices()
	end
	local function LoadChoices(kind)
		sourceKind = kind
		state.sourceKind = kind
		if kind == "item" then choices = Feature:GetBagItems() elseif kind == "spell" then choices = Feature:GetSpells() else choices = Feature:GetConsumables() end
		FilterChoices()
		status:SetText(#choices == 0 and (kind == "spell" and "No spells to browse; leave combat and refresh." or "No matching inventory entries available.") or "Search names or IDs, then click a result to add it to the selected group.")
	end
	local function Browse(kind)
		LoadChoices(kind)
		inspectorScroll:SetVerticalScroll(math.max(0, 640 - inspectorScroll:GetHeight()))
	end
	Button(inspector, "Items", 64, 0, -400, function() Browse("item") end)
	Button(inspector, "Spells", 64, 68, -400, function() Browse("spell") end)
	Button(inspector, "CDM presets", 104, 136, -400, function() Browse("category") end)
	Button(inspector, "Refresh", 70, 244, -400, function() Browse(sourceKind) end)
	search:SetScript("OnTextChanged", FilterChoices); search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	results:HookScript("OnVerticalScroll", RenderChoices)
	state.search, state.choiceRows = search, choiceRows
	state.loadChoices = LoadChoices
	state.controls = { shown = shown, sliders = sliders, glow = glowButton, pulse = pulse, remove = removeEntry, tracking = trackSlot }
	Button(window, "Add group", 124, 818, -36, function()
		local key, reason = Feature:AddGroup()
		if key then state.selected, state.index = key, nil; state.refresh() else status:SetText(reason) end
	end)
	local drag, suppressClick
	local function Cancel()
		drag = nil; release:UnregisterAllEvents(); ghost:StopMovingOrSizing(); ghost:Hide()
	end
	state.profileChanged = function()
		Cancel(); state.selected, state.index = Feature:GetGroupKeys()[1], nil
		search:ClearFocus()
		if InCombatLockdown() then window:Hide()
		elseif window:IsShown() then search:SetText(""); LoadChoices(sourceKind) end
	end
	local function Finish()
		if not drag then return end
		local moving = drag; Cancel()
		suppressClick = true
		C_Timer.After(0, function() suppressClick = false end)
		local overList = list:IsMouseOver()
		if not list:IsVisible() or Secret(overList) or not overList then
			status:SetText("Move canceled; release inside a group to drop."); state.refresh(); return
		end
		for _, key in ipairs(Feature:GetGroupKeys()) do
			for index, button in ipairs(state.boards[key].buttons) do
				local over = button:IsMouseOver()
				if button:IsVisible() and not Secret(over) and over then
					local success, reason, position = Feature:TransferEntry(moving.from, moving.index, key, index, moving.expected)
					if success then state.selected, state.index = key, position end
					status:SetText(success and "Order saved. Live displays update after combat if necessary." or reason)
					state.refresh(); return
				end
			end
			local board = state.boards[key].frame
			local over = board:IsMouseOver()
			if board:IsVisible() and not Secret(over) and over then
				local success, reason, position = Feature:TransferEntry(moving.from, moving.index, key, nil, moving.expected)
				if success then state.selected, state.index = key, position end
				status:SetText(success and "Moved to the end of " .. Feature:GetGroupName(key) .. "." or reason)
				state.refresh(); return
			end
		end
		status:SetText("Move canceled; drop onto an icon or the + slot in either group.")
		state.refresh()
	end
	local function EnsureBoard(key)
		if state.boards[key] then return state.boards[key] end
		local groupKey = key
		local board = CreateFrame("Frame", nil, groupContent); board:SetSize(276, 236); board:EnableMouse(true)
		local function Receive()
			if drag then Finish()
			else
				state.selected = groupKey
				if Feature:AddFromCursor(groupKey) then
					state.index = #Feature:GetGroup(groupKey).entries
					suppressClick = true; C_Timer.After(0, function() suppressClick = false end)
					status:SetText("Added to " .. Feature:GetGroupName(groupKey) .. ".")
				else status:SetText("Drop a bag item or spellbook spell. Unsupported cursors are unchanged.") end
				state.refresh()
			end
		end
		board:SetScript("OnReceiveDrag", Receive)
		local header = CreateFrame("Button", nil, board); header:SetPoint("TOPLEFT"); header:SetSize(274, 22)
		local label = header:CreateFontString(nil, "OVERLAY", "GameFontNormal"); label:SetAllPoints(header); label:SetJustifyH("LEFT")
		header:SetScript("OnClick", function() state.selected, state.index = groupKey, nil; inspectorScroll:SetVerticalScroll(0); state.refresh() end)
		state.boards[key] = { frame = board, label = label, buttons = {} }
		for index = 1, MAX_ENTRIES + 1 do
			local entryIndex = index
			local button = CreateFrame("Button", nil, board)
			button:EnableMouse(true)
			button:SetSize(42, 42); button:SetPoint("TOPLEFT", ((index - 1) % 5) * 54, -24 - math.floor((index - 1) / 5) * 50)
			button.icon = button:CreateTexture(nil, "ARTWORK"); button.icon:SetAllPoints(button)
			local mask = button:CreateMaskTexture(); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); mask:SetAllPoints(button); button.icon:AddMaskTexture(mask)
			if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(button, button.icon, mask, nil, 2) end
			local numberOwner = button
			if NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() then
				numberOwner = CreateFrame("Frame", nil, button)
				numberOwner:SetAllPoints(button); numberOwner:EnableMouse(false)
				numberOwner:SetFrameLevel(button:GetFrameLevel() + 8)
			end
			local number = numberOwner:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline"); number:SetPoint("BOTTOMRIGHT", -2, 2)
			number:SetTextColor(0, 1, 1, 1)
			button.number = number
			button.add = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); button.add:SetAllPoints(button); button.add:SetText("+")
			local selection = CreateFrame("Frame", nil, button)
			selection:SetAllPoints(button)
			selection:SetFrameLevel(button:GetFrameLevel() + (NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected() and 6 or 1))
			selection:EnableMouse(false)
			for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
				local edge = selection:CreateTexture(nil, "OVERLAY"); edge:SetColorTexture(1, 0.82, 0.2, 1)
				if side == "TOP" or side == "BOTTOM" then
					edge:SetHeight(2); edge:SetPoint(side .. "LEFT"); edge:SetPoint(side .. "RIGHT")
				else edge:SetWidth(2); edge:SetPoint("TOP" .. side); edge:SetPoint("BOTTOM" .. side) end
			end
			selection:Hide(); button.selection = selection
			local highlight = button:CreateTexture(nil, "HIGHLIGHT"); highlight:SetAllPoints(button); highlight:SetColorTexture(1, 0.82, 0.2, 0.2)
			button:RegisterForDrag("LeftButton"); button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			button:SetScript("OnDragStart", function()
				local entry = Feature:GetGroup(groupKey).entries and Feature:GetGroup(groupKey).entries[entryIndex]
				if not entry or (GetCursorInfo and GetCursorInfo()) then return end
				drag = { from = groupKey, index = entryIndex, expected = entry }
				release:RegisterEvent("GLOBAL_MOUSE_UP")
				local name, icon = Feature:GetEntryInfo(entry.kind, entry.id)
				local x, y = GetCursorPosition(); local scale = UIParent:GetEffectiveScale()
				ghost:ClearAllPoints(); ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
				ghostIcon:SetTexture(icon); ghost:Show(); ghost:StartMoving()
				button:SetAlpha(0.4); status:SetText("Moving " .. name .. ". Drop onto either group; drop outside to cancel.")
			end)
			button:SetScript("OnDragStop", Finish)
			button:SetScript("OnReceiveDrag", Receive)
			button:SetScript("OnClick", function(self)
				if drag or suppressClick then return end
				state.selected, state.index = groupKey, self.entry and entryIndex or nil
				inspectorScroll:SetVerticalScroll(0); state.refresh()
			end)
			button:SetScript("OnEnter", function(self)
				if drag or not self.entry then return end
				local name = Feature:GetEntryInfo(self.entry.kind, self.entry.id)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(name)
				GameTooltip:AddLine("Drag to arrange or move groups. Click for glow settings and removal.", 1, 1, 1, true); GameTooltip:Show()
			end)
			button:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
			state.boards[key].buttons[index] = button
		end
		return state.boards[key]
	end
	release:SetScript("OnEvent", function(_, _, button) if button == "LeftButton" then Finish() end end)
	state.refresh = function()
		if not window:IsShown() then return end
		local keys = Feature:GetGroupKeys(); local alive = {}
		if not Feature:HasGroup(state.selected) then state.selected, state.index = keys[1], nil end
		title.Label:SetText("CUSTOM UTILITY — " .. Feature:GetScopeText())
		hint:SetText("Select groups/icons to edit on the right. Drag to arrange. Items includes Trinket 1/2 slots that follow equipped gear; bag item choices stay item-specific.")
		groupContent:SetHeight(math.ceil(#keys / 2) * 236)
		for groupIndex, key in ipairs(keys) do
			alive[key] = true
			local entries = Feature:GetGroup(key).entries or {}; local board = EnsureBoard(key)
			board.frame:ClearAllPoints(); board.frame:SetPoint("TOPLEFT", groupContent, "TOPLEFT", ((groupIndex - 1) % 2) * 284, -math.floor((groupIndex - 1) / 2) * 236); board.frame:Show()
			board.label:SetText(Feature:GetGroupName(key) .. " — " .. #entries .. "/16")
			board.label:SetTextColor(1, key == state.selected and 0.82 or 1, key == state.selected and 0.2 or 1)
			for index, button in ipairs(board.buttons) do
				button.entry = entries[index]
				button.selection:SetShown(button.entry ~= nil and key == state.selected and index == state.index)
				if button.entry then
					local name, icon = Feature:GetEntryInfo(button.entry.kind, button.entry.id)
					button.icon:SetTexture(icon); button.icon:SetVertexColor(1, 1, 1, 1)
					button.number:SetText(index); button.add:Hide(); button:SetAlpha(1); button:Show()
				elseif index == #entries + 1 and #entries < MAX_ENTRIES then
					button.icon:SetTexture("Interface\\Buttons\\WHITE8X8"); button.icon:SetVertexColor(0.16, 0.16, 0.16, 1)
					button.number:SetText(""); button.add:Show(); button:SetAlpha(1); button:Show()
				else button:Hide() end
			end
		end
		for key, board in pairs(state.boards) do if not alive[key] then board.frame:Hide() end end
		state.refreshing = true
		local layout = Feature:GetGroupLayout(state.selected)
		heading:SetText(Feature:GetGroupName(state.selected) .. " appearance")
		shown:SetChecked(layout.enabled)
		for _, slider in ipairs(sliders) do slider.widget:SetValue(layout[slider.field]); slider.widget.Text:SetText(slider.title .. ": " .. layout[slider.field]) end
		removeGroup:SetEnabled(not definitions[state.selected] and #(Feature:GetGroup(state.selected).entries or {}) == 0)
		local entry = SelectedEntry()
		if entry then
			local name = Feature:GetEntryInfo(entry.kind, entry.id); entryLabel:SetText(name)
			local modeName = "Off"; for _, mode in ipairs(glowModes) do if mode[1] == entry.glow then modeName = mode[2] end end
			glowButton:SetText("Glow: " .. modeName); pulse:SetChecked(entry.pulse and true or false)
		else entryLabel:SetText("Select an icon to edit glow, or add below."); pulse:SetChecked(false) end
		glowButton:SetEnabled(entry ~= nil); removeEntry:SetEnabled(entry ~= nil); pulse:SetEnabled(entry ~= nil)
		local canTrack = entry and entry.kind == "slot"
		if entry and entry.kind == "item" then
			for _, slotID in ipairs({ 13, 14 }) do
				local itemID = GetInventoryItemID("player", slotID)
				if Number(itemID) and itemID == entry.id then canTrack = true end
			end
		end
		trackSlot:SetShown(canTrack and true or false)
		trackSlot:SetText(entry and entry.kind == "slot" and ("Tracking " .. (slotNames[entry.id] or "slot") .. " — change...") or "Track equipped trinket slot...")
		addTitle:SetText("Add to " .. Feature:GetGroupName(state.selected) .. " — " .. (sourceKind == "item" and "Items" or (sourceKind == "spell" and "Spells" or "CDM presets")))
		state.refreshing = false
	end
	window:SetScript("OnShow", function(self)
		if InCombatLockdown() then self:Hide(); return end
		self:EnableKeyboard(true); self:SetPropagateKeyboardInput(true)
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowShown(self) end
	end)
	window:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		self:SetPropagateKeyboardInput(key ~= "ESCAPE")
		if key == "ESCAPE" then self:Hide() end
	end)
	window:SetScript("OnHide", function(self)
		self:EnableKeyboard(false)
		self:UnregisterEvent("PLAYER_REGEN_DISABLED"); self:StopMovingOrSizing()
		search:ClearFocus(); Cancel()
		if NS.SaveConfigSnapshot then NS.SaveConfigSnapshot() end
		if NS.AddonEditMode then NS.AddonEditMode:AdvancedWindowHidden(self) end
	end)
	window:SetScript("OnEvent", function(self) self:Hide() end)
	self.editorRefresh = state.refresh
	self.editorReloadItems = function()
		if not window:IsShown() then return end
		state.refresh(); if sourceKind == "item" then LoadChoices("item") end
	end
	UISpecialFrames[#UISpecialFrames + 1] = "BetterUICustomUtilityArrange"
	window:Show(); window:Raise(); state.refresh(); LoadChoices("item")
	ScrollToEditorGroup(state, groupKey)
	-- Templates run OnLoad before caller-set hideability is available. Perform
	-- their initial range/visibility pass now, including zero-range panes.
	if ScrollFrame_OnScrollRangeChanged then
		for _, scroll in ipairs({ list, inspectorScroll, results }) do
			ScrollFrame_OnScrollRangeChanged(scroll, 0, scroll:GetVerticalScrollRange())
		end
	end
	return state
end

function Feature:CloseEditor()
	if arrangement then arrangement.window:Hide() end
end
