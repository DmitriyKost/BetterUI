local _, NS = ...
local Sharing = {}
NS.ConfigSharing = Sharing

-- Only class/spec-independent appearance is eligible. No feature enables,
-- tracked spells/items or consumable selections. Portable presentation may
-- include account-wide widgets, but never renderer-owned global style toggles.
local ranges = {
	segmentedResourceBarWidth = { 100, 400 }, segmentedResourceBarHeight = { 6, 30 }, segmentedResourceBarSpacing = { 0, 16 },
	personalResourceWidth = { 100, 300 }, personalResourceHealthHeight = { 10, 30 }, personalResourcePowerHeight = { 10, 30 },
	personalResourceHealthFontSize = { 8, 24 }, personalResourcePowerFontSize = { 8, 24 },
	generalUtilityIconSize = { 24, 64 }, generalUtilitySpacing = { 0, 16 }, cooldownManagerTrackedBarFontSize = { 8, 18 },
	spellHistoryIconSize = { 24, 64 }, spellHistoryQueueSize = { 3, 12 },
	dungeonPrepIconSize = { 24, 64 }, dungeonPrepSpacing = { 0, 16 }, customUtilityReadyGlowSeconds = { 1, 10 },
	totemFrameFontSize = { 8, 18 },
	talentReminderWidth = { 220, 600 },
	roguePoisonIconSize = { 24, 64 }, roguePoisonSpacing = { 0, 16 },
	encounterPoisonIconSize = { 24, 64 }, encounterPoisonSpacing = { 0, 16 },
	skyridingHUDWidth = { 120, 400 }, skyridingHUDHeight = { 8, 24 }, pullCountdownFontSize = { 16, 64 },
	perfSegmentSpacing = { 0, 40 }, perfPadding = { 0, 24 },
	bladeFlurryBarHeight = { 6, 30 }, bladeFlurryBarFontSize = { 8, 24 },
	envenomBarHeight = { 6, 30 }, envenomBarFontSize = { 8, 24 },
	monkResourceCastBarHeight = { 6, 30 }, monkResourceCastBarFontSize = { 8, 24 },
	playerCastBarWidth = { 150, 500 }, playerCastBarHeight = { 10, 40 }, playerCastBarFontSize = { 8, 24 },
	bossUpcomingCount = { 1, 6 }, bossUpcomingWidth = { 160, 500 }, bossUpcomingHeight = { 14, 36 }, bossUpcomingFontSize = { 8, 24 },
}
local booleans = {
	personalResourceEnergyBelowSegments = true,
	personalResourceEnergyGradient = true,
	personalResourceHealthShowValue = true, personalResourceHealthShowPercent = true,
	personalResourcePowerShowValue = true, personalResourcePowerShowPercent = true,
	generalUtilityLocked = true, spellHistoryLocked = true, dungeonPrepLocked = true,
	customUtilityLocked = true, customUtilityShowTooltips = true, customUtilityModernPotionIcons = true,
	cooldownManagerShowTenths = true, cooldownManagerReduceGlowAnimation = true, cooldownManagerStyleTrackedBars = true,
	totemFrameUnlocked = true, totemFrameStyleIcons = true,
	talentReminderLocked = true,
	perfShowFPS = true, perfShowHomeMS = true, perfShowWorldMS = true, perfShowTime = true,
	perfUseClassColor = true, perfVertical = true, skyridingHUDSecondWind = true,
	cooldownManagerCenterEssentialRows = true, cooldownManagerCenterUtilityRows = true, cooldownManagerCenterBuffRows = true,
}
local anchors = { TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
	BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true }
local textAlignments = { personalResourceHealthTextAlignment = true, personalResourcePowerTextAlignment = true,
	bladeFlurryBarTextAlignment = true, envenomBarTextAlignment = true }
local anchored = { roguePoisonReminderPosition = true, encounterPoisonPosition = true, pullCountdownPosition = true, whisperAlertPosition = true }
local points, positions = {}, { generalUtilityPosition = true, dungeonPrepPosition = true, talentReminderPosition = true, skyridingHUDPosition = true, bossUpcomingPosition = true }
for key in pairs(anchored) do positions[key] = true end
for _, prefix in ipairs({ "spellHistory", "totemFrame" }) do
	points[prefix .. "Point"], points[prefix .. "RelativePoint"] = true, true
	ranges[prefix .. "X"], ranges[prefix .. "Y"] = { -20000, 20000 }, { -20000, 20000 }
end
points.perfPoint, points.perfRelPoint = true, true
ranges.perfX, ranges.perfY = { -20000, 20000 }, { -20000, 20000 }
local segments = { fps = true, home = true, world = true, time = true }
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Number(value) return not Secret(value) and type(value) == "number" and value == value and math.abs(value) < math.huge end
local function Text(value) return not Secret(value) and type(value) == "string" and #value > 0 and #value <= 256 end
local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}; for key, child in pairs(value) do out[key] = Copy(child) end; return out
end
local function Position(value)
	if Secret(value) or type(value) ~= "table" or not Number(value.x) or not Number(value.y)
		or math.abs(value.x) > 20000 or math.abs(value.y) > 20000 then return nil end
	return { x = value.x, y = value.y }
end
local function Keys()
	local keys = {}; for _, set in ipairs({ ranges, booleans, points, positions, textAlignments }) do for key in pairs(set) do keys[key] = true end end
	keys.perfFontSizes, keys.perfSegmentOrder = true, true
	return keys
end
local keys = Keys()
local function Value(key, value)
	if Secret(value) then return nil end
	if ranges[key] then
		if Number(value) and value >= ranges[key][1] and value <= ranges[key][2] then return value end
	elseif booleans[key] then if type(value) == "boolean" then return value end
	elseif points[key] then if type(value) == "string" and anchors[value] then return value end
	elseif positions[key] then
		local out = Position(value); if not out then return end
		if anchored[key] then
			if Secret(value.point) or Secret(value.relativePoint) or type(value.point) ~= "string" or not anchors[value.point] or type(value.relativePoint) ~= "string" or not anchors[value.relativePoint] then return end
			out.point, out.relativePoint = value.point, value.relativePoint
		end
		return out
	elseif key == "perfFontSizes" and type(value) == "table" then
		local out = {}; for id, size in pairs(value) do if Secret(id) or not segments[id] or not Number(size) or size < 8 or size > 32 then return end; out[id] = size end; return out
	elseif key == "perfSegmentOrder" and type(value) == "table" then
		local out, seen, count = {}, {}, 0
		for index, id in pairs(value) do
			if not Number(index) or index < 1 or index > 4 or index % 1 ~= 0 or Secret(id) or not segments[id] or seen[id] then return end
			seen[id], out[index], count = true, id, count + 1
		end
		if count == #out and count > 0 then return out end
	end
	if textAlignments[key] and (value == "LEFT" or value == "CENTER" or value == "RIGHT") then return value end
end
local function GroupLayouts(groups, order, values)
	if type(groups) ~= "table" or type(order) ~= "table" or #order < 1 or #order > 8 then return nil end
	local out, seen = {}, {}
	for _, key in ipairs(order) do
		if not (Text(key) or (Number(key) and key >= 1 and key <= 8 and key == math.floor(key))) or seen[key] or type(groups[key]) ~= "table" then return nil end
		seen[key] = true
		local source, layout = groups[key], {}
		local side = key == "left" and "Left" or (key == "right" and "Right")
		for _, definition in ipairs({ { "size", "Size", 24, 64, 40 }, { "spacing", "Spacing", 0, 16, 4 }, { "columns", "Columns", 1, 16, 2 } }) do
			local number = source[definition[1]]
			if number == nil then number = side and values["customUtility" .. side .. definition[2]] or definition[5] end
			if number == nil then number = definition[5] end
			if not Number(number) or number < definition[3] or number > definition[4] then return nil end
			layout[definition[1]] = number
		end
		if source.position ~= nil then layout.position = Position(source.position); if not layout.position then return nil end end
		out[#out + 1] = layout
	end
	return out
end
local function Normalize(data)
	if type(data) ~= "table" or not Text(data.name) or not Text(data.realm) or not Text(data.class)
		or not Number(data.spec) or data.spec < 1 or data.spec ~= math.floor(data.spec)
		or not Text(data.specName) or not Number(data.time) or type(data.values) ~= "table" then return nil end
	local out = { name = data.name, realm = data.realm, class = data.class, spec = data.spec,
		specName = data.specName, time = data.time, values = {}, unset = {}, version = 2 }
	for key in pairs(keys) do
		if data.values[key] ~= nil then
			local value = Value(key, data.values[key]); if value == nil then return nil end
			out.values[key] = value
		elseif type(data.unset) == "table" and data.unset[key] == true then out.unset[key] = true end
	end
	local groups, order = data.groups, data.order
	if groups then
		if type(groups) ~= "table" or #groups < 1 or #groups > 8 then return nil end
		order = {}; local count = 0
		for key in pairs(groups) do if not Number(key) or key < 1 or key > #groups or key ~= math.floor(key) then return nil end; count = count + 1 end
		if count ~= #groups then return nil end
		for index = 1, #groups do order[index] = index end
	end
	if not groups then groups, order = data.values.customUtilityGroups, data.values.customUtilityGroupOrder end
	if groups then out.groups = GroupLayouts(groups, order, data.values); if not out.groups then return nil end end
	return out
end
local identity
local function Metadata()
	if not identity then
		local name, realm = UnitFullName("player")
		if Secret(name) or Secret(realm) then return nil end
		if not realm or realm == "" then realm = GetNormalizedRealmName() end
		local class = UnitClassBase("player")
		if not Text(name) or not Text(realm) or not Text(class) then return nil end
		identity = { name = name, realm = realm, class = class }
	end
	local out = Copy(identity)
	local id, name
	if NS.GetCustomUtilitySpecialization then id, name = NS.GetCustomUtilitySpecialization() end
	out.spec = Number(id) and id or 0
	out.specName, out.time = Text(name) and name or ("Specialization " .. out.spec), GetServerTime()
	return out
end
local function Ready()
	if InCombatLockdown() then return nil, "Profile copying is unavailable during combat." end
	if NS.CharacterSettingsPendingRestart or not NS.DB then return nil, "Restart WoW to initialize character settings." end
	return true
end
function Sharing:GetTarget() if Ready() then return Metadata() end end
function Sharing:Capture()
	if not NS.DB or NS.CharacterSettingsPendingRestart then return nil end
	local data = Metadata(); if not data or data.spec < 1 then return nil end
	data.values, data.unset = {}, {}
	for key in pairs(keys) do
		local value = NS.DB[key]
		if value == nil then data.unset[key] = true else
			local valid = Value(key, value); if valid == nil then return nil end
			data.values[key] = valid
		end
	end
	data.values.customUtilityGroups, data.values.customUtilityGroupOrder = NS.DB.customUtilityGroups, NS.DB.customUtilityGroupOrder
	for _, side in ipairs({ "Left", "Right" }) do
		for _, suffix in ipairs({ "Size", "Spacing", "Columns" }) do
			local key = "customUtility" .. side .. suffix; data.values[key] = NS.DB[key]
		end
	end
	return Normalize(data)
end
-- Same allowlist/normalization, without needing a selected specialization or
-- player identity. Layout profiles contain presentation, not character records.
function Sharing:CaptureLayout()
	if not NS.DB or NS.CharacterSettingsPendingRestart then return end
	local data = { name = "Layout", realm = "Account", class = "ANY", spec = 1, specName = "Appearance", time = 0, values = {}, unset = {} }
	for key in pairs(keys) do
		local value = NS.DB[key]
		if value == nil then data.unset[key] = true else
			local valid = Value(key, value); if valid == nil then return end; data.values[key] = valid
		end
	end
	data.values.customUtilityGroups, data.values.customUtilityGroupOrder = NS.DB.customUtilityGroups, NS.DB.customUtilityGroupOrder
	for _, side in ipairs({ "Left", "Right" }) do for _, suffix in ipairs({ "Size", "Spacing", "Columns" }) do
		local key = "customUtility" .. side .. suffix; data.values[key] = NS.DB[key]
	end end
	return Normalize(data)
end
local normalizedRegistry
local function Registry()
	local account = BetterUIDB or NS.DB
	local saved = account and rawget(account, "configSnapshots")
	if type(saved) ~= "table" then saved = {}; if account then rawset(account, "configSnapshots", saved) end end
	if not normalizedRegistry then
		-- Retain only appearance in previously saved source snapshots. Neither
		-- zero-spec login placeholders nor tracked data belong in this library.
		for key, data in pairs(saved) do saved[key] = Normalize(data) end
		normalizedRegistry = true
	end
	return saved
end
function Sharing:SaveSnapshot(allowCombat)
	if InCombatLockdown() and not allowCombat then return end
	local data = self:Capture(); if not data then return end
	local registry = Registry(); local key = data.realm .. ":" .. data.name .. ":" .. data.spec
	local count = 0; for _ in pairs(registry) do count = count + 1 end
	if not registry[key] and count >= 512 then return end
	registry[key] = data
end
NS.SaveConfigSnapshot = function() Sharing:SaveSnapshot() end
function Sharing:GetSnapshots()
	local out = {}; if not Ready() then return out end
	for key, data in pairs(Registry()) do if type(key) == "string" then out[#out + 1] = { key = key, data = Copy(data) } end end
	table.sort(out, function(a, b)
		local an, bn = a.data.name .. a.data.realm, b.data.name .. b.data.realm
		if an == bn then return a.data.specName < b.data.specName end
		return an < bn
	end)
	return out
end
function Sharing:Plan(source)
	local ready, message = Ready(); if not ready then return nil, message end
	local data = Normalize(source); if not data then return nil, "This saved appearance profile is invalid." end
	local plan = {}
	for key in pairs(keys) do
		if data.values[key] ~= nil or data.unset[key] then plan[#plan + 1] = { key = key, value = Copy(data.values[key]) } end
	end
	if data.groups then
		local groups, order = Copy(NS.DB.customUtilityGroups or {}), Copy(NS.DB.customUtilityGroupOrder or { "left", "right" })
		for index, layout in ipairs(data.groups) do
			local key = order[index]
			if not key then local n = 3; while groups["group" .. n] do n = n + 1 end; key = "group" .. n; order[#order + 1] = key end
			local group = groups[key] or { entries = {} }
			for _, field in ipairs({ "size", "spacing", "columns", "position" }) do group[field] = Copy(layout[field]) end
			groups[key] = group
		end
		plan[#plan + 1] = { key = "customUtilityGroups", value = groups }
		plan[#plan + 1] = { key = "customUtilityGroupOrder", value = order }
	end
	plan.summary = "Copies bar/icon sizes, spacing, fonts and saved positions to this character/spec. Abilities, items, buff lists and enable switches stay unchanged."
	return plan
end
function Sharing:Apply(source)
	local plan, message = self:Plan(source); if not plan then return nil, message end
	if #plan == 0 then return nil, "No portable appearance settings found." end
	if NS.AddonEditMode and NS.AddonEditMode.active and not NS.AddonEditMode.advanced then NS.AddonEditMode:Save(); NS.AddonEditMode:Leave() end
	for _, change in ipairs(plan) do NS.DB[change.key] = Copy(change.value) end
	if NS.EditModeProfiles then NS.EditModeProfiles:SaveCurrent() end
	self:SaveSnapshot(); return true
end
local STRING_PREFIX, MAX_STRING = "BUIA1:", 131072
local function PlainData(value, seen, budget, depth)
	if Secret(value) then return false end
	budget.count = budget.count + 1
	if budget.count > 10000 or depth > 12 then return false end
	local kind = type(value)
	if kind == "number" then return Number(value) and math.abs(value) <= 1e12 end
	if kind == "string" then return #value <= 4096 end
	if kind == "boolean" then return true end
	if kind ~= "table" or seen[value] or getmetatable(value) then return false end
	seen[value] = true
	for key, child in pairs(value) do
		if (type(key) ~= "string" and type(key) ~= "number") or not PlainData(key, seen, budget, depth + 1)
			or not PlainData(child, seen, budget, depth + 1) then return false end
	end
	seen[value] = nil; return true
end
local function CodecAvailable()
	return C_EncodingUtil and C_EncodingUtil.SerializeCBOR and C_EncodingUtil.DeserializeCBOR
		and C_EncodingUtil.EncodeBase64 and C_EncodingUtil.DecodeBase64
end
function Sharing:Export()
	local ready, message = Ready(); if not ready then return nil, message end
	if not CodecAvailable() then return nil, "Blizzard's configuration encoding APIs are unavailable." end
	local profile = self:Capture(); if not profile then return nil, "Current appearance cannot be exported yet. Select a specialization and try again." end
	local ok, text = pcall(function()
		return STRING_PREFIX .. C_EncodingUtil.EncodeBase64(C_EncodingUtil.SerializeCBOR({ format = "BetterUIAppearance", version = 1, profile = profile }))
	end)
	if not ok or type(text) ~= "string" or #text > MAX_STRING then return nil, "Appearance profile could not be encoded or is too large." end
	return text
end
function Sharing:Decode(text)
	local ready, message = Ready(); if not ready then return nil, message end
	if not CodecAvailable() then return nil, "Blizzard's configuration encoding APIs are unavailable." end
	if type(text) ~= "string" or #text > MAX_STRING then return nil, "The pasted text is empty or too large." end
	text = text:gsub("%s", "")
	if text:sub(1, #STRING_PREFIX) ~= STRING_PREFIX or not text:sub(#STRING_PREFIX + 1):match("^[A-Za-z0-9+/=]+$") then
		return nil, "Paste an appearance export starting with BUIA1:."
	end
	local ok, packet = pcall(function()
		local bytes = C_EncodingUtil.DecodeBase64(text:sub(#STRING_PREFIX + 1))
		if type(bytes) ~= "string" or #bytes > MAX_STRING then error("Invalid encoded data") end
		return C_EncodingUtil.DeserializeCBOR(bytes)
	end)
	if not ok then return nil, "Could not decode the string. Copy the complete BUIA1: export from the source character." end
	if not PlainData(packet, {}, { count = 0 }, 0) or type(packet) ~= "table" then return nil, "The export contains invalid or overly complex profile data." end
	if packet.format ~= "BetterUIAppearance" or packet.version ~= 1 then return nil, "Unsupported profile format/version. Re-export using the current BetterUI version." end
	local data = Normalize(packet.profile)
	if not data then return nil, "The pasted appearance settings are invalid." end
	return data
end
local driver, queued = CreateFrame("Frame")
local function QueueSnapshot()
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = false; if not InCombatLockdown() then Sharing:SaveSnapshot() else driver:RegisterEvent("PLAYER_REGEN_ENABLED") end end)
end
driver:RegisterEvent("PLAYER_LOGIN"); driver:RegisterEvent("PLAYER_LOGOUT")
driver:SetScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGOUT" then Sharing:SaveSnapshot(true) else driver:UnregisterEvent("PLAYER_REGEN_ENABLED"); QueueSnapshot() end
end)
NS.OnSettingChanged(QueueSnapshot)
