local rootPath = (arg[1] or ".") .. "/"
local function Read(name) local f = assert(io.open(rootPath .. name)); local text = f:read("*a"); f:close(); return text end
local objects, callbacks, combat, spec = {}, {}, false, 270
local map, kind, target, focus, tier = 33, "party", nil, nil, 2
local secret, staged, nodesRead = {}, {}, 0
local visibility = {}
local lastSelected
local activeKey = false
local configNames = { [1] = "Active talents", [2] = "Dungeon Build", [3] = "Raid Build", [4] = "Other Spec Build" }
local configs = { [1] = { [10] = { 101, 1 }, [20] = { 201, 0 } }, [2] = { [10] = { 101, 1 }, [20] = { 201, 1 } },
	[3] = { [10] = { 101, 1 }, [20] = { 201, 0 } }, [4] = { [10] = { 101, 1 }, [20] = { 202, 1 } } }
local ns = {}
local function Object(_, _, _, template)
	local o = { events = {}, shown = true, text = "", template = template }; objects[#objects + 1] = o
	function o:RegisterEvent(event) self.events[event] = true end
	function o:UnregisterAllEvents() self.events = {} end
	function o:SetScript(event, fn) self[event] = fn end
	function o:SetText(text) self.text = text end
	function o:SetFontString(font) self.font = font end
	function o:GetFontString() return self.font end
	function o:SetTexture(texture) self.texture = texture end
	function o:SetTexCoord(...) self.texCoords = { ... } end
	function o:SetHeight(value) self.height = value end
	function o:SetSize(width, height) self.width, self.height = width, height end
	function o:SetWidth(value) self.width = value end
	function o:SetShown(value) if value then self:Show() else self:Hide() end end
	function o:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
	function o:ClearAllPoints() self.points = {} end
	function o:GetStringHeight() return self.stringHeight or 14 end
	function o:CreateTexture(_, layer) local texture = Object(); texture.parent, texture.layer = self, layer; return texture end
	function o:CreateFontString() return Object() end
	function o:Hide() self.shown = false end
	function o:Show() self.shown = true end
	function o:GetCenter() return 100, 100 end
	return setmetatable(o, { __index = function(_, name)
		if name:match("^Set") or name:match("^Enable") or name:match("^Register") or name == "ClearAllPoints" or name == "StopMovingOrSizing" then return function() end end
	end })
end
local shortcuts = {}
local env = setmetatable({
	InCombatLockdown = function() return combat end, issecretvalue = function(value) return value == secret end,
	UnitClassBase = function() return "MONK" end, GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return spec, "Spec " .. spec end,
	C_AddOns = { GetAddOnMetadata = function() return "1" end },
	C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end }, CreateFrame = Object,
	GetInstanceInfo = function() return "Instance", kind, 16, "Mythic", 20, 0, false, map end,
	UnitName = function(unit) return unit == "target" and target or (unit == "focus" and focus) end,
	UnitIsPlayer = function() return false end,
	C_EncounterJournal = { GetInstanceForGameMap = function(id) return id == 33 and 1000 or (id == 34 and 1001 or (id == 44 and 2000)) end },
	EJ_GetCurrentTier = function() return tier end, EJ_GetNumTiers = function() return 2 end, EJ_SelectTier = function(id) assert(not combat); tier = id end,
	EJ_GetInstanceByIndex = function(index, raid) if index == 1 then return raid and 2000 or 1000, raid and "Test Raid" or "Test Dungeon" end end,
	EJ_GetEncounterInfoByIndex = function(index, id) if index == 1 and id == 2000 then return "Raid Boss", "desc", 500 end end,
	EJ_GetCreatureInfo = function(index, id) if index == 1 and id == 500 then return 88, "Boss Creature" end end,
	EJ_GetInstanceInfo = function(id) return "Instance", "Description", nil, id == 1001 and 4101 or (id == 2000 and 4102 or 4100) end,
	C_ClassTalents = { GetActiveConfigID = function() return 1 end, GetConfigIDsBySpecID = function() return spec == 270 and { 2, 3 } or { 4 } end,
		GetLastSelectedSavedConfigID = function() return lastSelected end },
	C_ChallengeMode = { IsChallengeModeActive = function() return activeKey end },
	C_Traits = {
		GetConfigInfo = function(id) assert(not combat); if configs[id] then return { name = configNames[id], treeIDs = { 100 } } end end,
		ConfigHasStagedChanges = function(id) if staged[id] == nil then return false end; return staged[id] end,
		GenerateImportString = function() error("Name-only reminders must never export or compare talent allocations") end,
		GetTreeNodes = function() return { 10, 20, 30 } end,
		GetNodeInfo = function(id, nodeID)
			nodesRead = nodesRead + 1; assert(not combat)
			local selected = configs[id][nodeID] or { 301, 1 }
			return { activeEntry = { entryID = selected[1], rank = selected[2] }, activeRank = 0, entryIDs = nodeID == 10 and { 101 } or (nodeID == 20 and { 201, 202 } or { 301 }), subTreeActive = nodeID ~= 30, isVisible = visibility[id] }
		end,
		GetEntryInfo = function(_, id) return { definitionID = id } end,
		GetDefinitionInfo = function(id) return { spellID = id + 1000 } end,
	},
	C_Spell = { GetSpellName = function(id) return "Talent " .. id end, GetSpellTexture = function(id) return id + 5000 end },
	PlayerSpellsUtil = { OpenToClassTalentsTab = function() error("Reminder opened native Talents UI") end },
	securecallfunction = function() error("Reminder invoked a native UI wrapper") end,
	GetBindingKey = function(action) assert(action == "TOGGLETALENTS"); return "N" end,
	GetBindingText = function(key) return key end,
	UIParent = Object(),
}, { __index = _G }); env._G = env
local function Load(path) local fn = assert(loadstring(Read(path))); setfenv(fn, env); fn("BetterUI", ns) end
local function Drain() while #callbacks > 0 do local work = callbacks; callbacks = {}; for _, fn in ipairs(work) do fn() end end end
Load("Core/Core.lua"); local core = objects[#objects]; core.OnEvent(core, "ADDON_LOADED", "BetterUI"); Drain()
ns.Print = function(message) shortcuts[#shortcuts + 1] = message end
Load("Modules/Reminders/ReminderStyle.lua")
ns.DB.remindersAllDifficulties = true -- exercise the existing dungeon/raid rule matrix with the shared opt-in
Load("Modules/Reminders/TalentReminders.lua"); local feature, driver = ns.Features.TalentReminders, objects[#objects]
feature:Disable(); assert(not next(driver.events) and not feature.frame)
assert(#feature:GetInstances() == 2 and tier == 2, "Journal enumeration didn't restore selected tier")
assert(#feature:GetTalents() == 4 and #feature:GetBuilds() == 2)
assert(feature:AddRule({ scope = "dungeon", instanceID = 1000, name = "Test Dungeon", requirement = "talent", entryID = 201, spellID = 1201, expectedName = "Required Talent" }))
assert(not feature.frame and #feature:GetRules() == 1, "Configuring disabled reminder shows UI")
ns.DB.enableTalentReminders = true; feature:Enable(); Drain()
assert(feature.frame.shown and #feature.lastMessages == 1 and feature.lastMessages[1]:find("Required Talent", 1, true))
assert(feature.cards[1].context.texture == 4100 and feature.cards[1].talent.texture == 6201,
	"Warning card is missing its actual encounter/talent artwork")
assert(feature.cards[1].context.texCoords[1] == 0.16796875 and feature.cards[1].context.texCoords[2] == 0.51171875
	and feature.cards[1].context.texCoords[3] == 0.03125 and feature.cards[1].context.texCoords[4] == 0.71875,
	"Dungeon art lacks Blizzard's native portrait crop and displays padded/squashed texture")
assert(feature.header.shown and feature.header.Background.shown and feature.cards[1].height == 42 and feature.frame.height == 66,
	"Single locked warning lost its compact shared reminder header")
assert(feature.cards[1].context.width == 36 and feature.cards[1].context.height == 36
	and feature.cards[1].context.points[1][1] == "LEFT" and feature.cards[1].talent.width == 28,
	"Encounter artwork is not a larger square")
assert(feature.cards[1].talent.points[1][2] == feature.cards[1].context and feature.cards[1].talent.points[1][3] == "RIGHT"
	and feature.cards[1].talent.points[1][5] == 0, "Talent icon is not vertically centered against encounter icon")
assert(feature.dismissButton.template == "UIPanelCloseButton" and feature.dismissButton.width == 22,
	"Reminder header doesn't share Preparation's native close button")
assert(not feature.cards[1].close and not feature.DismissRule, "Individual reminder dismissal remains")
for _, object in ipairs(objects) do if object.parent == feature.cards[1] then assert(object.layer ~= "HIGHLIGHT", "Hovering paints a reminder background") end end
feature.cards[1].OnClick(); assert(#shortcuts == 1 and shortcuts[1]:find("with N", 1, true), "Reminder click did not report the native Talents shortcut")
assert(feature:AddRule({ scope = "dungeon", instanceID = 1000, name = "Test Dungeon", requirement = "talent", entryID = 202, spellID = 1202, expectedName = "Second Talent" }))
assert(#feature.lastMessages == 2)
for _, card in ipairs(feature.cards) do
	assert(#card.points == 2 and card.points[1][1] == "TOPLEFT" and card.points[2][1] == "TOPRIGHT",
		"Reminder row has conflicting root-center and top-edge anchors")
end
local allocations = #objects
feature.dismissButton.OnClick(); assert(not feature.frame.shown and #feature.lastMessages == 0)
driver.OnEvent(driver, "READY_CHECK"); Drain(); assert(#feature.lastMessages == 0 and not feature.frame.shown, "Ordinary refresh revived dismissed warnings")
feature:Check(true); assert(feature.frame.shown and #feature.lastMessages == 2 and #objects == allocations, "Check now does not reset dismissal/reuse cards")
feature.dismissButton.OnClick(); assert(not feature.frame.shown)
combat = true; driver.OnEvent(driver, "PLAYER_REGEN_DISABLED")
combat = false; driver.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
assert(not feature.frame.shown, "Combat exit revived dismissed warnings in the same context")
driver.OnEvent(driver, "TRAIT_CONFIG_UPDATED"); Drain(); assert(feature.frame.shown and #feature.lastMessages == 2, "Talent changes don't reset contextual dismissals")
feature:RemoveRule(2)
feature.dismissButton.OnClick(); map, kind = 0, "none"; feature:Check(); map, kind = 33, "party"; feature:Check()
assert(feature.frame.shown and #feature.lastMessages == 1, "A new instance context retained stale dismissals")
local reads = nodesRead
for _ = 1, 20 do driver.OnEvent(driver, "PLAYER_TARGET_CHANGED") end
assert(#callbacks == 1); Drain(); assert(nodesRead == reads, "Repeated target events rescan the talent tree")
configs[1][20] = { 201, 1 }; driver.OnEvent(driver, "TRAIT_CONFIG_UPDATED"); Drain()
assert(not feature.frame.shown and #feature.lastMessages == 0)
-- Choice replacement matters; retired/foreign entries cannot be configured.
configs[1][20] = { 202, 1 }; driver.OnEvent(driver, "TRAIT_NODE_CHANGED"); Drain(); assert(feature.frame.shown)
staged[1] = true; driver.OnEvent(driver, "TRAIT_CONFIG_UPDATED"); Drain()
assert(feature.lastMessages[1]:find("pending", 1, true), "Individual talent rules stopped checking committed talent data")
staged[1] = false; driver.OnEvent(driver, "TRAIT_CONFIG_UPDATED"); Drain()
assert(not feature:AddRule({ scope = "dungeon", instanceID = 1000, name = "Bad", requirement = "talent", entryID = 9999, spellID = 9999 }))
-- Build rules match ONLY the selected saved name, never the allocation. The
-- separate talent rule above continues to verify selected entries/ranks.
feature:RemoveRule(1)
visibility[2] = false
assert(feature:AddRule({ scope = "dungeon", instanceID = 1000, name = "Dungeon", requirement = "build", configID = 2, expectedName = "Dungeon Build" }))
assert(feature.frame.shown, "No selected loadout was silently treated as a matching name")
lastSelected = 2; driver.OnEvent(driver, "SELECTED_LOADOUT_CHANGED"); Drain(); assert(not feature.frame.shown)
local readsBeforeBuild = nodesRead
configs[1][20] = { 202, 1 }; driver.OnEvent(driver, "TRAIT_CONFIG_UPDATED"); Drain()
assert(not feature.frame.shown and nodesRead == readsBeforeBuild, "Changing build contents caused a name-only reminder or rescanned its tree")
staged[1] = true; feature:Check(true); assert(not feature.frame.shown, "Pending point changes invalidate a matching loadout name")
staged[1] = secret; feature:Check(); assert(not feature.frame.shown)
staged[1] = false
lastSelected = 3; configNames[3] = "Dungeon Build"; configs[2] = nil
driver.OnEvent(driver, "SELECTED_LOADOUT_CHANGED"); Drain()
assert(not feature.frame.shown, "Different config ID with the same name doesn't match")
configNames[3] = "Raid Build"; feature:Check(true); assert(feature.frame.shown)
lastSelected = secret; feature:Check(); assert(feature.lastMessages[1]:find("name unavailable", 1, true))
lastSelected = 2; driver.OnEvent(driver, "TRAIT_CONFIG_LIST_UPDATED"); Drain(); assert(feature.lastMessages[1]:find("name unavailable", 1, true))
configs[2] = { [10] = { 101, 1 }, [20] = { 201, 1 } }
configs[1][20] = { 201, 1 }
-- Instance baseline and per-boss build; specific boss overrides raid default.
map, kind = 44, "raid"
assert(feature:AddRule({ scope = "raid", instanceID = 2000, name = "Raid", requirement = "build", configID = 3, expectedName = "Raid Build" }))
assert(feature:AddRule({ scope = "boss", instanceID = 2000, bossID = 500, name = "Raid Boss", requirement = "build", configID = 2, expectedName = "Dungeon Build" }))
feature:Check(); assert(feature.frame.shown and #feature.lastMessages == 1)
target = "Boss Creature"; feature:Check(); assert(not feature.frame.shown, "Raid baseline conflicts with boss-specific build")
lastSelected = 3; feature:Check()
assert(feature.frame.shown and feature.cards[1].context.texCoords[1] == 0 and feature.cards[1].context.texCoords[2] == 1,
	"A reused boss portrait retains the dungeon crop")
lastSelected = 2; feature:Check()
target = secret; feature:Check(); assert(feature.frame.shown, "Restricted target name was guessed")
feature:SetUpcomingBoss(500); assert(not feature.frame.shown, "Explicit upcoming boss fallback doesn't work")
feature:ShowTalentShortcut(); assert(#shortcuts == 2)
combat = true; local before = nodesRead
driver.OnEvent(driver, "PLAYER_REGEN_DISABLED"); feature:Check(); feature:ShowTalentShortcut()
assert(not feature.frame.shown and nodesRead == before and #shortcuts == 2)
for _ = 1, 20 do driver.OnEvent(driver, "PLAYER_TARGET_CHANGED") end; assert(#callbacks == 0)
combat = false; driver.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
-- Both rules and enable state are independent per spec, outside the account
-- table and distinct from Preparation/Custom Utility profiles.
spec = 269; core.OnEvent(core, "PLAYER_SPECIALIZATION_CHANGED", "player"); Drain()
assert(#feature:GetRules() == 0 and not feature._enabled and not feature.frame.shown and not next(driver.events))
spec = 270; core.OnEvent(core, "PLAYER_SPECIALIZATION_CHANGED", "player"); Drain()
assert(#feature:GetRules() == 3 and feature._enabled)
for index = 1, 3 do feature:SetRuleEnabled(index, false) end
local multi = { scope = "instances", instanceID = 1000, name = "Dungeon One + 2 more", requirement = "talent", entryID = 202, spellID = 1202, expectedName = "Multi Talent",
	instances = { { instanceID = 1001, name = "Dungeon Two", kind = "dungeon", contextIcon = 4201 }, { instanceID = 1000, name = "Dungeon One", kind = "dungeon", contextIcon = 4200 }, { instanceID = 2000, name = "Raid Three", kind = "raid", contextIcon = 4202 } } }
assert(feature:AddRule(multi) and #feature:GetRules() == 4)
map, kind, target = 33, "party", nil; feature:Check()
assert(#feature.lastMessages == 1 and feature.cards[1].detail.text == "Dungeon One" and feature.cards[1].context.texture == 4100,
	"Existing padded banner was preferred over the native square encounter icon")
feature.dismissButton.OnClick(); assert(not feature.frame.shown)
map = 34; feature:Check()
assert(feature.frame.shown and #feature.lastMessages == 1 and feature.cards[1].detail.text == "Dungeon Two" and feature.cards[1].context.texture == 4101,
	"Multi-instance rule doesn't match or rearm dismissal for another selected dungeon")
map, kind = 44, "raid"; feature:Check()
assert(#feature.lastMessages == 1 and feature.cards[1].detail.text == "Raid Three" and feature.cards[1].context.texture == 4102)
multi.instances = { multi.instances[3], multi.instances[2], multi.instances[1] }
assert(feature:AddRule(multi) and #feature:GetRules() == 4, "Same encounter set in another order creates duplicate rules")
multi.instances[2].instanceID = 1001
assert(not feature:AddRule(multi), "Duplicate targets accepted in one rule")
map, kind, target = 0, "none", nil
ns.DB.talentReminderLocked = false; feature:Check(); assert(feature.frame.shown and #feature.lastMessages == 0, "Unlocked reminder has no solo placement preview")
feature.dismissButton.OnClick(); feature:Check(); assert(not feature.frame.shown, "Preview dismissal did not persist")
feature:Check(true); assert(feature.frame.shown, "Explicit check cannot restore a dismissed preview")
ns.DB.talentReminderLocked = true; feature:Check(); assert(not feature.frame.shown)
assert(rawget(env.BetterUIDB, "talentReminderRules") == nil and env.BetterUICharDB.talentReminderSpecializations.profiles[270].talentReminderRules)
map, kind = 33, "party"; feature:Check(); assert(feature.frame.shown)
local beforeKey = nodesRead
-- The synchronous start event must hide immediately even if the API flag has
-- not updated yet; no target/ready/encounter/regen event may revive the row.
driver.OnEvent(driver, "CHALLENGE_MODE_START"); assert(not feature.frame.shown)
for _, event in ipairs({ "READY_CHECK", "PLAYER_TARGET_CHANGED", "ENCOUNTER_END", "PLAYER_REGEN_ENABLED", "TRAIT_CONFIG_UPDATED" }) do driver.OnEvent(driver, event) end
local _, suppressed = feature:Check(true)
assert(#callbacks == 0 and nodesRead == beforeKey and not feature.frame.shown and suppressed:find("key starts", 1, true), "Started key allows automatic or explicit reminder checks")
ns.DB.talentReminderLocked = false; feature:Check(); assert(not feature.frame.shown, "Placement preview appears in a started key")
ns.DB.talentReminderLocked = true
activeKey = true; driver.OnEvent(driver, "CHALLENGE_MODE_RESET"); activeKey = false; Drain()
assert(feature.frame.shown, "Reset relatches the stale synchronous API flag instead of allowing pre-key reminders")
-- Enable/reload recovery uses the API flag, not only the start event.
feature:Disable(); activeKey = true; feature:Enable(); Drain()
assert(not feature.frame.shown, "Loading the feature during an active key shows reminders")
activeKey = false; driver.OnEvent(driver, "READY_CHECK"); Drain(); assert(not feature.frame.shown, "Finished key reactivates reminders before reset/exit")
map, kind = 0, "none"; driver.OnEvent(driver, "ZONE_CHANGED_NEW_AREA"); Drain()
map, kind = 33, "party"; driver.OnEvent(driver, "ZONE_CHANGED_NEW_AREA"); Drain()
assert(feature.frame.shown, "Leaving the key doesn't clear started-instance suppression")
feature:Disable(); activeKey = secret; feature:Enable(); Drain(); assert(not feature.frame.shown, "Restricted active-key flag is treated as safely inactive")
activeKey = false; driver.OnEvent(driver, "READY_CHECK"); Drain(); assert(feature.frame.shown)
-- Avoid rules invert only the matched requirement, retain old Require rules,
-- and allow several unwanted build names for the same dungeon.
ns.DB.talentReminderRules = {}; map, kind, target, lastSelected = 33, "party", nil, 2
configs[1][20] = { 201, 1 }
local avoidTalent = { scope = "dungeon", instanceID = 1000, name = "Dungeon", requirement = "talent", entryID = 201, spellID = 1201, expectedName = "Talent 201", policy = "avoid" }
assert(feature:AddRule(avoidTalent)); feature:Check(true)
assert(#feature.lastMessages == 1 and feature.lastMessages[1]:find("Remove talent:", 1, true))
configs[1][20] = { 202, 1 }; driver.OnEvent(driver, "TRAIT_NODE_CHANGED"); Drain(); assert(not feature.frame.shown)
local avoidBuild = { scope = "dungeon", instanceID = 1000, name = "Dungeon", requirement = "build", configID = 2, expectedName = "Dungeon Build", policy = "avoid" }
assert(feature:AddRule(avoidBuild)); assert(feature.lastMessages[1]:find("Avoid build:", 1, true))
avoidBuild.configID, avoidBuild.expectedName = 3, "Raid Build"
assert(feature:AddRule(avoidBuild) and #feature:GetRules() == 3, "Second avoided build replaced the first")
lastSelected = nil; feature:Check(); assert(not feature.frame.shown, "No selected build triggers an avoided-name warning")
lastSelected = 3; feature:Check(); assert(feature.lastMessages[1]:find("Avoid build: Raid Build", 1, true))
avoidBuild.policy = "invalid"; assert(not feature:AddRule(avoidBuild))
avoidBuild.policy = "require"; assert(feature:AddRule(avoidBuild) and #feature:GetRules() == 4, "Require and Avoid rules overwrite each other")
assert(feature:AddRule({ scope = "boss", instanceID = 2000, bossID = 500, name = "Boss", requirement = "build", configID = 2, expectedName = "Dungeon Build", policy = "require" }))
assert(feature:AddRule({ scope = "raid", instanceID = 2000, name = "Raid", requirement = "build", configID = 2, expectedName = "Dungeon Build", policy = "avoid" }))
map, kind, target, lastSelected = 44, "raid", "Boss Creature", 2; feature:Check(true)
assert(#feature.lastMessages == 1 and feature.lastMessages[1]:find("Avoid build: Dungeon Build", 1, true), "Boss required-build override disabled a raid-wide avoidance rule")
feature:Disable(); assert(not feature.frame.shown and not next(driver.events))
-- Do not call native talent/window/action APIs, even behind securecallfunction.
-- The real client reproduced taint with that wrapper, unlike the old mock.
local function NativeUI() error("Reminder touched native UI/action state") end
env.TogglePlayerSpellsFrame, env.ShowUIPanel, env.RunBinding = NativeUI, NativeUI, NativeUI
combat = false
env.GetBindingKey = function() return "SHIFT-N" end
env.GetBindingText = function(key) assert(key == "SHIFT-N"); return "Shift+N" end
feature:ShowTalentShortcut(); assert(shortcuts[#shortcuts]:find("Shift+N", 1, true))
env.GetBindingKey = function() return nil end
feature:ShowTalentShortcut(); assert(shortcuts[#shortcuts]:find("Blizzard's Talents button", 1, true))
env.GetBindingKey = nil; feature:ShowTalentShortcut()
local count = #shortcuts
combat = true; feature:ShowTalentShortcut(); assert(#shortcuts == count)
combat = false
assert(not Read("Modules/Reminders/TalentReminders.lua"):find("OnUpdate", 1, true) and not Read("Modules/Reminders/TalentReminders.lua"):find("NewTicker", 1, true))
feature:Enable(); Drain(); feature:DismissAll(); feature:Check(); assert(#feature.lastMessages == 0)
local previews = 0
ns.AddonEditMode = { IsEditing = function(_, id) return id == 'talentReminders' end,
	RefreshPreview = function() previews = previews + 1 end }
feature:Check(true)
assert(previews == 1, 'Talent preview did not use the editor proxy')
ns.AddonEditMode = nil; feature:Check()
assert(#feature.lastMessages == 0, 'Preview force-check cleared real dismissal state')
print("PASS talent reminders: current-tree talents, name-only builds despite edits/staging/config-ID changes, native journal crop/reset, boss precedence, multi-context dismissal, combat and spec isolation")
