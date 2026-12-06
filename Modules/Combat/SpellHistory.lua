local _, NS = ...

local FEATURE_NAME = "SpellHistory"
local DEFAULT_QUEUE_SIZE = 6
local MIN_QUEUE_SIZE = 3
local MAX_QUEUE_SIZE = 12
local ENTRY_DURATION = 10
local PENDING_CAST_TTL = 30
local DEFAULT_ICON_SIZE = 38
local MIN_ICON_SIZE = 24
local MAX_ICON_SIZE = 64
local ICON_SPACING = 4
local HANDLE_HEIGHT = 18
local PREVIEW_ICON = 134400
local DISPLAY_SPELL_ALIASES = {
	[1272694] = 1249625, -- Zenith Stomp -> Zenith
}
local XUEN_SPELL_ID = 123904
local Feature = {
	entries = {},
	icons = {},
	pendingCasts = {},
}

local function IsSecret(value)
	return issecretvalue and issecretvalue(value)
end

local ROGUE_FINISHERS = {
	[2098] = true, [315341] = true, [196819] = true, [32645] = true,
	[1943] = true, [121411] = true, [319175] = true, [280719] = true,
	[51690] = true, -- Killing Spree is also a damaging finisher.
	[441776] = true, -- Coup de Grace is an action, not its secondary damage strikes.
	[408] = false, [315496] = false, -- Kidney Shot / Slice and Dice: no Supercharger.
}

local function PublicPoints(value)
	if IsSecret(value) or type(value) ~= "number" then return nil end
	if value >= 0 and value < math.huge and value == math.floor(value) then return value end
end

local function PublicAuraPresent(spellID)
	-- This lookup requires a non-secret aura. Unlike indexed enumeration it
	-- does not require global aura access, but the spell-specific preflight
	-- must explicitly permit the query. Never infer absence from secrecy.
	if not C_Secrets or not C_Secrets.ShouldSpellAuraBeSecret or not C_UnitAuras or not C_UnitAuras.GetPlayerAuraBySpellID then return nil end
	local restricted = C_Secrets.ShouldSpellAuraBeSecret(spellID)
	if IsSecret(restricted) or restricted ~= false then return nil end
	local aura = C_UnitAuras.GetPlayerAuraBySpellID(spellID)
	if IsSecret(aura) then return nil end
	return aura ~= nil
end

local function RogueEffectivePoints(spellID, damaging)
	if not UnitPower or not UnitPowerMax then return nil, true, true end
	local points = PublicPoints(UnitPower("player", 4))
	local maximum = PublicPoints(UnitPowerMax("player", 4))
	if not points or not maximum or maximum == 0 then return nil, true, true end
	points = math.min(points, maximum)
	if points < maximum and (spellID == 2098 or spellID == 441776) then
		local index = GetSpecialization and GetSpecialization()
		if IsSecret(index) then return nil, true, true end
		local spec = index and GetSpecializationInfo(index)
		if IsSecret(spec) then return nil, true, true end
		if spec == 260 then
			local fangStrike = PublicAuraPresent(1301405)
			if fangStrike == nil then return nil, true, true end
			if fangStrike then points = maximum end
		end
	end
	if damaging and points > 0 then
		if not GetUnitChargedPowerPoints then return nil, true, true end
		local charged = GetUnitChargedPowerPoints("player")
		if IsSecret(charged) then return nil, true, true end
		local consumed, unknown = false, false
		if charged ~= nil then
			if type(charged) ~= "table" then return nil, true, true end
			for _, value in ipairs(charged) do
				local index = PublicPoints(value)
				if not index or index < 1 or index > maximum then unknown = true
				else consumed = true end -- Supercharger is a charge, not an exact-CP threshold.
			end
		end
		if consumed then
			local forced
			if IsPlayerSpell then forced = IsPlayerSpell(470668)
			elseif C_SpellBook and C_SpellBook.IsSpellKnown then forced = C_SpellBook.IsSpellKnown(470668) end
			if IsSecret(forced) or type(forced) ~= "boolean" then return nil, true, true end
			points = points + 2 + (forced and 1 or 0)
		elseif unknown then return nil, true, true end
	end
	return points, true, false
end

local function GetComboPointCost(spellID)
	local class = UnitClassBase and UnitClassBase("player")
	if class ~= "ROGUE" and class ~= "DRUID" then return nil, false end
	local canonical = spellID
	if class == "ROGUE" then
		if ROGUE_FINISHERS[canonical] == nil and C_Spell and C_Spell.GetBaseSpell then
			local base = C_Spell.GetBaseSpell(spellID)
			if not IsSecret(base) and base then canonical = base end
		end
		if ROGUE_FINISHERS[canonical] ~= nil then return RogueEffectivePoints(canonical, ROGUE_FINISHERS[canonical]) end
	end
	if not C_Spell or not C_Spell.GetSpellPowerCost then return nil, false end
	local costs = C_Spell.GetSpellPowerCost(spellID)
	if IsSecret(costs) or type(costs) ~= "table" then return nil, false end
	for _, info in ipairs(costs) do
		if not IsSecret(info) and type(info) == "table" then
			local powerType = info.type
			if not IsSecret(powerType) and powerType == 4 then -- Enum.PowerType.ComboPoints
				local aura, hasAura = info.requiredAuraID, info.hasRequiredAura
				local applicable = not IsSecret(hasAura) and hasAura == true
				if not IsSecret(aura) and (aura == nil or aura == 0) then applicable = true end
				if applicable then
					if class == "ROGUE" then return RogueEffectivePoints(canonical, false) end
					local cost = info.cost
					-- Opaque numeric costs may be stored as values and forwarded
					-- directly to FontString:SetFormattedText; never branch on them.
					if IsSecret(cost) then return cost, true end
					if type(cost) == "number" and cost >= 0 and cost < math.huge and cost == math.floor(cost) then return cost, true end
				end
			end
		end
	end
	return nil, false
end

local function GetSpellIcon(spellID)
	if C_Spell and C_Spell.GetSpellInfo then
		local info = C_Spell.GetSpellInfo(spellID)
		if info then
			return info.iconID
		end
	end

	if GetSpellInfo then
		local _, _, icon = GetSpellInfo(spellID)
		return icon
	end

	return nil
end

local function GetIconSize()
	local db = _G.BetterUIDB or NS.DB or {}
	local size = math.floor((tonumber(db.spellHistoryIconSize) or DEFAULT_ICON_SIZE) + 0.5)
	return math.max(MIN_ICON_SIZE, math.min(MAX_ICON_SIZE, size))
end

local function GetQueueSize()
	local db = _G.BetterUIDB or NS.DB or {}
	local size = math.floor((tonumber(db.spellHistoryQueueSize) or DEFAULT_QUEUE_SIZE) + 0.5)
	return math.max(MIN_QUEUE_SIZE, math.min(MAX_QUEUE_SIZE, size))
end

local function CanRecordHere()
	local db = _G.BetterUIDB or NS.DB or {}
	local inInstance, instanceType = IsInInstance()
	if not inInstance or instanceType == "none" then
		return db.spellHistoryRecordWorld and true or false
	end
	if instanceType == "party" then
		return db.spellHistoryRecordDungeons and true or false
	end
	if instanceType == "raid" then
		return db.spellHistoryRecordRaids and true or false
	end
	if instanceType == "arena" then
		return db.spellHistoryRecordArenas and true or false
	end
	if instanceType == "pvp" then
		return db.spellHistoryRecordBattlegrounds and true or false
	end
	return false
end

local function IsXuenSpell(spellID)
	if IsSecret(spellID) or not spellID then
		return false
	end
	if spellID == XUEN_SPELL_ID then
		return true
	end

	if C_Spell and C_Spell.GetBaseSpell then
		local baseSpellID = C_Spell.GetBaseSpell(spellID)
		if not IsSecret(baseSpellID) and baseSpellID == XUEN_SPELL_ID then
			return true
		end
	end

	if C_Spell and C_Spell.GetSpellInfo then
		local spellInfo = C_Spell.GetSpellInfo(spellID)
		local xuenInfo = C_Spell.GetSpellInfo(XUEN_SPELL_ID)
		if IsSecret(spellInfo) or IsSecret(xuenInfo) then
			return false
		end
		local spellName = spellInfo and spellInfo.name
		local xuenName = xuenInfo and xuenInfo.name
		if not IsSecret(spellName) and not IsSecret(xuenName) and spellName and spellName == xuenName then
			return true
		end
	end

	return false
end

function Feature:SavePosition()
	if not self.frame then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	local point, _, relativePoint, x, y = self.frame:GetPoint(1)
	db.spellHistoryPoint = point
	db.spellHistoryRelativePoint = relativePoint
	db.spellHistoryX = x
	db.spellHistoryY = y
	_G.BetterUIDB = db
	NS.DB = db
end

function Feature:RestorePosition()
	if not self.frame then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	self.frame:ClearAllPoints()
	if db.spellHistoryPoint and db.spellHistoryRelativePoint and db.spellHistoryX and db.spellHistoryY then
		self.frame:SetPoint(
			db.spellHistoryPoint,
			UIParent,
			db.spellHistoryRelativePoint,
			db.spellHistoryX,
			db.spellHistoryY
		)
	else
		self.frame:SetPoint("CENTER", UIParent, "CENTER", 320, 0)
	end
end

function Feature:ResetPosition()
	local db = _G.BetterUIDB or NS.DB or {}
	db.spellHistoryPoint = nil
	db.spellHistoryRelativePoint = nil
	db.spellHistoryX = nil
	db.spellHistoryY = nil
	_G.BetterUIDB = db
	NS.DB = db
	self:RestorePosition()
end

function Feature:CreateFrame()
	if self.frame then
		return
	end

	local iconSize = GetIconSize()
	local queueSize = GetQueueSize()
	local frameWidth = (queueSize * iconSize) + ((queueSize - 1) * ICON_SPACING)
	local frame = CreateFrame("Frame", nil, UIParent)
	frame:SetSize(frameWidth, iconSize)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)

	local handle = CreateFrame("Frame", nil, frame)
	handle:SetPoint("BOTTOMLEFT", frame, "TOPLEFT")
	handle:SetSize(frameWidth, HANDLE_HEIGHT)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	handle:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
		self:SavePosition()
	end)

	local handleText = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	handleText:SetPoint("TOPLEFT", handle, "TOPLEFT", 2, -2)
	handleText:SetText("SPELL HISTORY")
	handleText:SetTextColor(1, 0.82, 0)
	frame.handle = handle

	for i = 1, MAX_QUEUE_SIZE do
		local slot = CreateFrame("Frame", nil, frame)
		slot:SetSize(iconSize, iconSize)

		local background = slot:CreateTexture(nil, "BACKGROUND")
		background:SetAllPoints()
		background:SetColorTexture(0.02, 0.02, 0.02, 0.78)

		local icon = slot:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", slot, "TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -1, 1)
		local crop = NS.BarAppearance and NS.BarAppearance:IconCrop() or .08
		icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)

		local function Label(point, offset)
			local text = slot:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			text:SetPoint(point, slot, point, 0, offset)
			text:SetJustifyH("CENTER"); text:SetTextColor(1, 1, 1)
			local fontPath, fontSize = text:GetFont()
			if fontPath and fontSize then text:SetFont(fontPath, fontSize, "OUTLINE") end
			text:SetShadowOffset(0, 0); text:Hide()
			return text
		end
		local timeText = Label("TOP", -2)
		local comboText = Label("BOTTOM", 2)

		slot.icon = icon
		slot.timeText = timeText
		slot.comboText = comboText
		slot:Hide()
		self.icons[i] = slot
	end

	self.frame = frame
	self.iconSize = iconSize
	self.queueSize = queueSize
	self:RestorePosition()
end

function Feature:ApplyLayout()
	if not self.frame then
		return
	end

	local iconSize = GetIconSize()
	local queueSize = GetQueueSize()
	local frameWidth = (queueSize * iconSize) + ((queueSize - 1) * ICON_SPACING)
	local point, relativeTo, relativePoint, x, y = self.frame:GetPoint(1)
	self.iconSize = iconSize
	self.queueSize = queueSize
	self.frame:SetSize(frameWidth, iconSize)
	self.frame.handle:SetWidth(frameWidth)
	for i = 1, MAX_QUEUE_SIZE do
		self.icons[i]:SetSize(iconSize, iconSize)
	end
	if point then
		self.frame:ClearAllPoints()
		self.frame:SetPoint(point, relativeTo or UIParent, relativePoint, x, y)
	end
	self:Refresh()
end

function Feature:ApplyLock()
	if not self.frame then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	local locked = NS.AddonEditMode or (db.spellHistoryLocked and true or false)
	self.frame.handle:EnableMouse(not locked)
	self.frame.handle:SetShown(not locked)
	self:Refresh()
end

function Feature:Refresh()
	if not self.frame then
		return
	end

	local db = _G.BetterUIDB or NS.DB or {}
	local locked = NS.AddonEditMode or (db.spellHistoryLocked and true or false)
	local editing = NS.AddonEditMode and NS.AddonEditMode:IsEditing("spellHistory")
	local iconSize = self.iconSize or DEFAULT_ICON_SIZE
	local queueSize = self.queueSize or DEFAULT_QUEUE_SIZE

	for i = 1, MAX_QUEUE_SIZE do
		local slot = self.icons[i]
		local entry = self.entries[i]
		slot:ClearAllPoints()
		slot:SetPoint("TOPLEFT", self.frame, "TOPLEFT", (i - 1) * (iconSize + ICON_SPACING), 0)
		if i <= queueSize and entry then
			slot.icon:SetTexture(entry.icon)
			slot.icon:SetAlpha(1)

			local previousEntry = i < queueSize and self.entries[i + 1]
			if previousEntry then
				local elapsed = math.max(0, entry.createdAt - previousEntry.createdAt)
				slot.timeText:SetText(("%.1f"):format(elapsed))
				slot.timeText:Show()
			else
				slot.timeText:Hide()
			end
			if entry.comboPointsUnknown then
				slot.comboText:SetText(""); slot.comboText:Hide()
			elseif entry.hasComboPointCost == true then
				-- Native formatting accepts secret numeric inputs. Do not read
				-- back, stringify, compare or calculate with the rendered count.
				slot.comboText:SetFormattedText("%d", entry.comboPointsSpent)
				slot.comboText:Show()
			else
				slot.comboText:SetText(""); slot.comboText:Hide()
			end

			slot:Show()
		elseif i <= queueSize and (editing or not locked) then
			slot.icon:SetTexture(PREVIEW_ICON)
			slot.icon:SetAlpha(0.35)
			slot.timeText:Hide()
			slot.comboText:SetText(""); slot.comboText:Hide()
			slot:Show()
		else
			slot.timeText:Hide()
			slot.comboText:SetText(""); slot.comboText:Hide()
			slot:Hide()
		end
	end

	local count = #self.entries
	self.frame:SetShown(self._enabled and (editing or not locked or (CanRecordHere() and count > 0)))
end

function Feature:StopExpirationTimer()
	if self._expirationTimer then
		self._expirationTimer:Cancel()
		self._expirationTimer = nil
	end
end

function Feature:RemoveExpiredEntries()
	local now = GetTime()
	local changed = false
	for i = #self.entries, 1, -1 do
		if self.entries[i].expiresAt <= now then
			table.remove(self.entries, i)
			changed = true
		end
	end

	if changed then
		self:Refresh()
	end
	self:ScheduleExpiration()
end

function Feature:ScheduleExpiration()
	self:StopExpirationTimer()
	if not self._enabled or #self.entries == 0 then
		return
	end

	local nextExpiration = self.entries[1].expiresAt
	for i = 2, #self.entries do
		nextExpiration = math.min(nextExpiration, self.entries[i].expiresAt)
	end
	self._expirationTimer = C_Timer.NewTimer(math.max(0.05, nextExpiration - GetTime()), function()
		self._expirationTimer = nil
		if not self._enabled then
			return
		end
		self:RemoveExpiredEntries()
	end)
end

function Feature:Clear()
	for i = #self.entries, 1, -1 do
		self.entries[i] = nil
	end
	for castGUID in pairs(self.pendingCasts) do
		self.pendingCasts[castGUID] = nil
	end
	self:StopExpirationTimer()
	self:Refresh()
end

function Feature:PrunePendingCasts(now)
	now = now or GetTime()
	for castGUID, pending in pairs(self.pendingCasts) do
		if now - pending.createdAt > PENDING_CAST_TTL then
			self.pendingCasts[castGUID] = nil
		end
	end
end

function Feature:TrackPendingCast(castGUID, spellID)
	if not self._enabled or IsSecret(castGUID) or IsSecret(spellID) then
		return
	end
	if not CanRecordHere() or not castGUID or not spellID then
		return
	end

	local now = GetTime()
	self:PrunePendingCasts(now)
	if self.pendingCasts[castGUID] then return end
	if (spellID == 2098 or spellID == 196819) and C_Spell and C_Spell.GetOverrideSpell then
		local override = C_Spell.GetOverrideSpell(spellID)
		if not IsSecret(override) and override == 441776 then spellID = override end
	end
	local comboPoints, hasComboPointCost, comboPointsUnknown = GetComboPointCost(spellID)
	self.pendingCasts[castGUID] = {
		spellID = spellID,
		createdAt = now,
		comboPointsSpent = comboPoints,
		hasComboPointCost = hasComboPointCost,
		comboPointsUnknown = comboPointsUnknown,
	}
end

function Feature:ResolvePendingCast(castGUID, spellID, succeeded)
	if IsSecret(castGUID) or not castGUID then
		return
	end

	local pending = self.pendingCasts[castGUID]
	self.pendingCasts[castGUID] = nil
	if not succeeded or not self._enabled then
		return
	end

	if pending then
		local displayedSpell = pending.spellID
		if not IsSecret(spellID) and spellID == 441776 and pending.hasComboPointCost then displayedSpell = spellID end
		self:RecordCast(castGUID, displayedSpell, pending.comboPointsSpent, pending.hasComboPointCost, pending.comboPointsUnknown)
		return
	end

	-- Xuen has historically needed a SUCCEEDED-only fallback on some clients.
	if not IsSecret(spellID) and IsXuenSpell(spellID) then
		self:RecordCast(castGUID, XUEN_SPELL_ID)
	end
end

function Feature:RecordCast(castGUID, spellID, comboPointsSpent, hasComboPointCost, comboPointsUnknown)
	if not self._enabled or IsSecret(castGUID) or IsSecret(spellID) then
		return
	end
	if not CanRecordHere() then
		return
	end
	if not castGUID or not spellID then
		return
	end
	for i = 1, #self.entries do
		if self.entries[i].castGUID == castGUID then
			return
		end
	end

	if IsXuenSpell(spellID) then
		spellID = XUEN_SPELL_ID
	else
		spellID = DISPLAY_SPELL_ALIASES[spellID] or spellID
	end
	local now = GetTime()
	local newest = self.entries[1]
	if spellID == XUEN_SPELL_ID and newest and newest.spellID == spellID and now - newest.createdAt < 1 then
		return
	end
	local icon = GetSpellIcon(spellID)
	if IsSecret(icon) then
		return
	end
	icon = icon or 134400
	if spellID == 441776 and hasComboPointCost and not comboPointsUnknown and not IsSecret(comboPointsSpent)
		and type(comboPointsSpent) == "number" then
		-- Coup's talent makes the finisher function as five additional CP.
		-- Apply after resolving a Dispatch/Eviscerate replacement as well.
		comboPointsSpent = comboPointsSpent + 5
	end

	table.insert(self.entries, 1, {
		castGUID = castGUID,
		spellID = spellID,
		icon = icon,
		createdAt = now,
		expiresAt = now + ENTRY_DURATION,
		comboPointsSpent = comboPointsSpent,
		hasComboPointCost = hasComboPointCost == true,
		comboPointsUnknown = comboPointsUnknown == true,
	})

	self:Refresh()
	self:ScheduleExpiration()
end

function Feature:Enable()
	if self._enabled then
		return
	end

	self._enabled = true
	self:CreateFrame()
	self:ApplyLayout()
	self:ApplyLock()

	if not self._settingsHooked then
		self._settingsHooked = true
		NS.OnSettingChanged(function()
			if self._enabled then
				self:RefreshSettings()
			end
		end)
	end
end

function Feature:RefreshSettings()
	local db = _G.BetterUIDB or NS.DB or {}
	if not db.enableSpellHistory then self:Disable(); return end
	if not self._enabled then self:Enable(); return end
	if not CanRecordHere() and not (NS.AddonEditMode and NS.AddonEditMode:IsEditing("spellHistory")) then self:Clear() end
	self:ApplyLayout()
	self:ApplyLock()
end

function Feature:Disable()
	if not self._enabled then
		return
	end

	self._enabled = false
	self:Clear()
	if self.frame then
		self.frame:Hide()
	end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED_QUIET", "player")
eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_ENTERING_WORLD" then
		if Feature._enabled then
			Feature:Clear()
		end
		return
	end

	if event == "UNIT_SPELLCAST_SENT" then
		local _, _, castGUID, spellID = ...
		Feature:TrackPendingCast(castGUID, spellID)
		return
	end

	local _, castGUID, spellID = ...
	Feature:ResolvePendingCast(castGUID, spellID, event == "UNIT_SPELLCAST_SUCCEEDED")
end)

NS.Features[FEATURE_NAME] = Feature
