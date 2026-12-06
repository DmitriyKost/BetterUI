local root = (arg[1] or ".") .. "/"
local db = { cooldownManagerRTBTripleSound = false, cooldownManagerRTBJackpotSound = false, cooldownManagerRTBSoundVolume = 100 }
local combat, settings, reject = false, true, false
local driver, added, removed, played, stopped = nil, {}, {}, {}, {}
local nextID = 0
local env = setmetatable({
	CreateFrame = function()
		driver = { events = {}, RegisterEvent = function(self, key) self.events[key] = true end,
			UnregisterEvent = function(self, key) self.events[key] = nil end,
			SetScript = function(self, _, fn) self.callback = fn end }
		return driver
	end,
	InCombatLockdown = function() return combat end,
	Enum = { UnitAuraSoundTrigger = { Added = 0 } },
	C_UnitAuras = {
		AddAuraSound = function(trigger, info)
			assert(not combat and trigger == 0 and info.unitToken == "player" and info.outputChannel == "Master")
			assert(info.spellID == 1214935 or info.spellID == 1214937)
			assert(info.throttleSeconds == 1 and info.volume == nil and info.soundKitID == nil)
			if reject then return nil end
			nextID = nextID + 1; added[#added + 1] = { id = nextID, info = info }; return nextID
		end,
		RemoveAuraSound = function(id) assert(not combat); removed[#removed + 1] = id end,
		GetPlayerAuraBySpellID = function() error("Native sound triggers need no aura identity queries") end,
	},
	PlaySoundFile = function(path, channel) assert(not combat and channel == "Master"); played[#played + 1] = path; return true, #played end,
	StopSound = function(id) stopped[#stopped + 1] = id end,
}, { __index = _G })
local ns = { DB = db, IsSettingsOpen = function() return settings end }
local loader = assert(loadfile(root .. "Modules/ClassFeatures/RollTheBonesSound.lua")); setfenv(loader, env); loader("BetterUI", ns)
local sound = ns.RollTheBonesSound
assert(not next(driver.events) and #added == 0, "Disabled startup retained event work")
sound:Refresh(true); assert(#added == 0)
db.cooldownManagerRTBTripleSound, db.cooldownManagerRTBJackpotSound = true, true
sound:Refresh(true); assert(#added == 2 and #removed == 0)
sound:Refresh(true); assert(#added == 2, "Unchanged scans duplicated native registrations")
db.cooldownManagerRTBSoundVolume = 50; sound:Refresh(true)
assert(#removed == 2 and #added == 4 and added[3].info.soundFileName:find("-50.ogg", 1, true))
sound:Preview(); assert(played[1]:find("-50.ogg", 1, true) and driver.events.PLAYER_REGEN_DISABLED)
sound:Preview(); assert(stopped[1] == 1 and #played == 2, "Previews overlapped")
settings = false; sound:Preview(); assert(#played == 2 and #stopped == 2)
settings = true; sound:Preview()
combat = true; driver.callback(driver, "PLAYER_REGEN_DISABLED")
assert(#stopped == 3 and not driver.events.PLAYER_REGEN_DISABLED)
sound:Preview(); assert(#played == 3)
sound:Refresh(false); assert(#removed == 2 and driver.events.PLAYER_REGEN_ENABLED)
combat = false; driver.callback(driver, "PLAYER_REGEN_ENABLED")
assert(#removed == 4 and not next(driver.events))
db.cooldownManagerRTBTripleSound = false; sound:Refresh(true)
assert(#added == 5 and added[5].info.spellID == 1214937)
db.cooldownManagerRTBSoundVolume = 0; sound:Refresh(true); sound:Preview()
assert(#removed == 5 and #played == 3, "Zero volume did not mute both native and preview sounds")
db.cooldownManagerRTBSoundVolume = 100; reject = true; sound:Refresh(true)
assert(#added == 5)
reject = false; sound:Refresh(true); assert(#added == 6, "Rejected registration was cached as successful")
sound:Refresh(false); assert(#removed == 6)
-- Asset paths must resolve for all levels offered by the slider.
for level = 10, 100, 10 do
	local file = assert(io.open(root .. "Sounds/rtb-cash-register-" .. level .. ".ogg", "rb"))
	assert(file:read(4) == "OggS"); file:close()
end
print("PASS RTB sounds: native Added filters, distinct outcomes, volume re-registration/dedup, mute, preview ownership/closure, combat deferral, failed-registration retry and all audio assets")
