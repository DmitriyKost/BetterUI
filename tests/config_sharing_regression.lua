local root = (arg[1] or ".") .. "/"
local function Read(name) local f = assert(io.open(root .. name)); local text = f:read("*a"); f:close(); return text end
local objects, callbacks, combat, spec, now = {}, {}, false, 259, 1800000000
local ns = {}
local env = setmetatable({
	InCombatLockdown = function() return combat end, UnitClassBase = function() return "ROGUE" end,
	UnitFullName = function() return "Tester", "Realm" end, GetNormalizedRealmName = function() return "Realm" end,
	GetSpecialization = function() return 1 end, GetSpecializationInfo = function() return spec, "Spec " .. spec end,
	GetServerTime = function() now = now + 1; return now end,
	C_AddOns = { GetAddOnMetadata = function() return "1" end },
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
	CreateFrame = function()
		local frame = { events = {} }; objects[#objects + 1] = frame
		function frame:RegisterEvent(event) self.events[event] = true end
		function frame:UnregisterEvent(event) self.events[event] = nil end
		function frame:SetScript(_, fn) self.event = fn end
		return frame
	end,
}, { __index = _G }); env._G = env
local function Load(path) local fn = assert(loadstring(Read(path))); setfenv(fn, env); fn("BetterUI", ns) end
local function Drain() while #callbacks > 0 do local todo = callbacks; callbacks = {}; for _, fn in ipairs(todo) do fn() end end end
Load("Core/Core.lua"); local core = objects[1]; core.event(core, "ADDON_LOADED", "BetterUI"); Drain()
Load("Core/ConfigSharing.lua"); local sharing, driver, db = ns.ConfigSharing, objects[#objects], ns.DB
db.generalUtilityIconSize, db.generalUtilityPosition = 48, { x = 350, y = 0 }
db.customUtilityLeftSize, db.customUtilityLeftColumns = 52, 1
db.customUtilityGroups = { left = { position = { x = -300, y = -20 }, entries = { { kind = "spell", id = 1966, glow = "brief" } } }, right = { entries = {} } }
db.enableCustomUtility, db.enableUnitFrames, db.staggerBarWidth, db.staggerBarHeight = true, true, 280, 26
db.dungeonPrepSlots = { food = { itemID = 12345, buffSpellID = 456 } }
db.enableTalentReminders, db.talentReminderRules = true, { { expectedName = "Private Build", instanceID = 123 } }
db.talentReminderWidth, db.talentReminderPosition, db.talentReminderLocked = 420, { x = 120, y = 30 }, false
db.personalResourceEnergyBelowSegments = true
db.personalResourceHealthFontSize, db.personalResourcePowerFontSize = 14, 10
db.personalResourceHealthTextAlignment, db.personalResourcePowerTextAlignment = 'LEFT', 'CENTER'
db.whisperAlertPosition = { point = 'BOTTOMLEFT', relativePoint = 'BOTTOMLEFT', x = 100, y = 260 }
local source = assert(sharing:Capture())
assert(source.values.whisperAlertPosition.point == 'BOTTOMLEFT' and source.values.whisperAlertPosition.y == 260,
	'Whisper badge position is not portable')
assert(source.values.personalResourceEnergyBelowSegments == true and source.values.personalResourcePowerFontSize == 10
	and source.values.personalResourceHealthTextAlignment == 'LEFT', 'Shared primary layout/text appearance is missing from profile snapshots')
assert(source.values.enableTalentReminders == nil and source.values.talentReminderRules == nil,
	"Personal talent reminder rules or enable state leaked into a snapshot")
assert(source.values.talentReminderWidth == 420 and source.values.talentReminderPosition.x == 120,
	"Portable reminder appearance was excluded")
assert(source.groups[1].size == 52 and source.groups[1].columns == 1 and source.groups[1].position.x == -300)
assert(source.groups[1].entries == nil and source.values.customUtilityGroups == nil and source.values.dungeonPrepSlots == nil
	and source.values.enableCustomUtility == nil and source.values.enableUnitFrames == nil
	and source.values.staggerBarWidth == nil and source.values.staggerBarHeight == nil,
	"Snapshot contains tracked data, account-wide settings or class-specific visuals")
source.class, source.spec, source.specName = "MONK", 269, "Windwalker"
-- Even a previously saved full snapshot must not copy tracking/content.
source.values.enableCustomUtility, source.values.enableUnitFrames, source.values.enableChiBar = true, false, true
source.values.dungeonPrepSlots, source.values.staggerBarWidth, source.values.staggerBarHeight = {}, 360, 30
db.customUtilityGroups = { left = { enabled = false, entries = { { kind = "spell", id = 5277, glow = "off" } } },
	right = { entries = { { kind = "slot", id = 13, glow = "ready" } } },
	group3 = { entries = { { kind = "item", id = 123, glow = "always" } } } }
db.customUtilityGroupOrder = { "left", "right", "group3" }
db.enableCustomUtility, db.generalUtilityIconSize = false, 24
db.personalResourceEnergyBelowSegments = false
local seed = env.BetterUIDB.characterDefaults
assert(sharing:Apply(source))
assert(db.generalUtilityIconSize == 48 and db.generalUtilityPosition.x == 350)
assert(db.personalResourceEnergyBelowSegments == true and db.personalResourceHealthFontSize == 14
	and db.personalResourcePowerTextAlignment == 'CENTER' and db.enablePersonalResourceBars == false,
	'Appearance copy lost common power layout/text or changed its independent feature-enable state')
assert(db.customUtilityGroups.left.size == 52 and db.customUtilityGroups.left.columns == 1
	and db.customUtilityGroups.left.position.x == -300 and db.customUtilityGroups.left.entries[1].id == 5277
	and db.customUtilityGroups.left.enabled == false)
assert(db.customUtilityGroups.right.entries[1].id == 13 and db.customUtilityGroups.group3.entries[1].id == 123
	and #db.customUtilityGroupOrder == 3, "Profile copy discards destination entries/groups")
assert(not db.enableCustomUtility and not db.enableChiBar and db.enableUnitFrames and db.staggerBarWidth == 280
	and db.staggerBarHeight == 26 and db.dungeonPrepSlots.food.itemID == 12345 and env.BetterUIDB.characterDefaults == seed)
assert(rawget(env.BetterUIDB, "generalUtilityIconSize") == nil, "Character appearance bypasses active facade")
-- Source groups beyond the destination create empty groups, never spell copies.
db.customUtilityGroupOrder = { "left", "right" }; db.customUtilityGroups.group3 = nil
source.groups[3] = { size = 40, spacing = 2, columns = 1 }
assert(sharing:Apply(source) and #db.customUtilityGroupOrder == 3 and #db.customUtilityGroups.group3.entries == 0)
-- Same class/spec is no excuse to copy abilities or enable flags either.
source.class, source.spec = "ROGUE", 259
assert(sharing:Apply(source) and not db.enableCustomUtility and db.customUtilityGroups.left.entries[1].id == 5277)
source.values.generalUtilityPosition = nil; source.unset.generalUtilityPosition = true
assert(sharing:Apply(source) and db.generalUtilityPosition == nil)
source.values.generalUtilityIconSize = -1
assert(not sharing:Apply(source) and db.generalUtilityIconSize == 48, "Malformed appearance partially writes preferences")
source.values.generalUtilityIconSize = 48
spec = 260; core.event(core, "PLAYER_SPECIALIZATION_CHANGED", "player"); Drain()
db.customUtilityGroups = { left = { entries = { { kind = "spell", id = 315508, glow = "off" } } }, right = { entries = {} } }
assert(sharing:Apply(source) and db.customUtilityGroups.left.entries[1].id == 315508)
spec = 259; core.event(core, "PLAYER_SPECIALIZATION_CHANGED", "player"); Drain()
assert(db.customUtilityGroups.left.entries[1].id == 5277, "Copy overwrote an inactive spec's entries")
sharing:SaveSnapshot(); local snapshots = sharing:GetSnapshots(); assert(#snapshots == 2)
snapshots[1].data.values.generalUtilityIconSize = 999
assert(sharing:GetSnapshots()[1].data.values.generalUtilityIconSize ~= 999)
callbacks = {}; for _ = 1, 20 do ns.FireSettingChanged() end; assert(#callbacks == 1); Drain()
combat = true; assert(not sharing:Apply(source) and #sharing:GetSnapshots() == 0)
for _ = 1, 20 do ns.FireSettingChanged() end; assert(#callbacks == 0 and driver.events.PLAYER_REGEN_ENABLED)
driver.event(driver, "PLAYER_LOGOUT")
combat = false; driver.event(driver, "PLAYER_REGEN_ENABLED"); Drain(); assert(not driver.events.PLAYER_REGEN_ENABLED)
-- Cold-load normalization trims old full snapshots and zero-spec placeholders.
local registry = env.BetterUIDB.configSnapshots
local real = sharing:Capture(); real.values.enableChiBar = true; real.values.dungeonPrepSlots = { unsafe = true }
registry.old = real; registry.zero = { name = "Old", realm = "Realm", class = "MONK", spec = 0, specName = "No specialization", time = now, values = {} }
Load("Core/ConfigSharing.lua"); local cleaned = ns.ConfigSharing:GetSnapshots()
assert(not registry.zero and registry.old.values.enableChiBar == nil and registry.old.values.dungeonPrepSlots == nil)
assert(#cleaned >= 2)
local text = Read("Core/ConfigSharing.lua")
assert(not text:find("loadstring", 1, true), "Sharing executes pasted Lua")
local packets, serial = {}, 0
env.C_EncodingUtil = {
	SerializeCBOR = function(packet) serial = serial + 1; local key = "Z" .. serial .. "="; packets[key] = packet; return key end,
	EncodeBase64 = function(bytes) return bytes end,
	DecodeBase64 = function(encoded) assert(packets[encoded], "Malformed native base64"); return encoded end,
	DeserializeCBOR = function(bytes) return packets[bytes] end,
}
local exported = assert(sharing:Export()); assert(exported:sub(1, 6) == "BUIA1:")
local imported = assert(sharing:Decode(" \n" .. exported .. " \n"))
assert(imported.groups[1].size == 52 and not imported.values.enableCustomUtility and imported.groups[1].entries == nil)
packets["Zbad="] = { format = "BetterUIAppearance", version = 1, profile = sharing:Capture() }
packets["Zbad="].profile.values.enableCustomUtility = true
packets["Zbad="].profile.values.dungeonPrepSlots = { food = { itemID = 999 } }
packets["Zbad="].profile.values.staggerBarHeight = 29
packets["Zbad="].profile.values.talentReminderRules = { { expectedName = "Foreign Build", instanceID = 999 } }
packets["Zbad="].profile.values.enableTalentReminders = false
local filtered = assert(sharing:Decode("BUIA1:Zbad="))
assert(filtered.values.talentReminderRules == nil and filtered.values.enableTalentReminders == nil,
	"Import decoder retained private talent reminder choices")
assert(filtered.values.enableCustomUtility == nil and filtered.values.dungeonPrepSlots == nil and filtered.values.staggerBarHeight == nil)
assert(sharing:Apply(filtered) and not db.enableCustomUtility and db.customUtilityGroups.left.entries[1].id == 5277)
assert(db.enableTalentReminders and db.talentReminderRules[1].expectedName == "Private Build",
	"Appearance import replaced destination reminder rules or enable state")
local invalid = packets["Zbad="]
invalid.version = 999; assert(not sharing:Decode("BUIA1:Zbad=")); invalid.version = 1
invalid.profile.values.generalUtilityIconSize = -100
assert(not sharing:Decode("BUIA1:Zbad=") and db.generalUtilityIconSize == 48)
invalid.profile.values.generalUtilityIconSize = 48; invalid.loop = invalid
assert(not sharing:Decode("BUIA1:Zbad=")); invalid.loop = nil
invalid.profile.values.unknown = function() error("Executed imported function") end
assert(not sharing:Decode("BUIA1:Zbad="))
assert(not sharing:Decode("return evil()") and not sharing:Decode("BUIA1:?") and not sharing:Decode(("x"):rep(131073)))
combat = true; assert(not sharing:Export() and not sharing:Decode(exported)); combat = false
print("PASS appearance profiles: allowlisted portable settings only, class/spec tracking isolation, destination entries/enables preserved, normalized snapshots and combat gating")
