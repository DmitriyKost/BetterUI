local sourcePath = assert(arg[1], "Pass DamageMeter.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

local first = assert(source:find("local function GetPublicPlayerIdentity", 1, true))
local last = assert(source:find("local function StyleEntry", first, true))
local chunk = source:sub(first, last - 1) .. "\nreturn UpdateEntryName, RemoveEntryName, RebuildOwnerNameMap"

local env = setmetatable({
	Feature = { _enabled = true },
	entryNameOwners = setmetatable({}, { __mode = "k" }),
	entryNameStates = setmetatable({}, { __mode = "k" }),
	ownerNameMaps = setmetatable({}, { __mode = "k" }),
	entryStates = setmetatable({}, { __mode = "k" }),
	ApplyFont = function(fontString, state, scale) fontString.height = state.size * (scale or 1) end,
	UIParent = {
		CreateFontString = function()
			return {
				Hide = function() end,
				SetText = function(self, text) self.text = text end,
				SetTextScale = function(self, scale) self.scale = scale end,
				GetStringHeight = function(self)
					local cyrillic = self.text and self.text:find("[\208\209][\128-\191]")
					return (self.height or 10) * (cyrillic and 0.8 or 1)
				end,
			}
		end,
	},
	issecretvalue = function() return false end,
	Ambiguate = function(name) return name:match("^([^-]+)-") or name end,
	DAMAGE_METER_SOURCE_NAME = "%d. %s",
	CreateAtlasMarkup = function(atlas) return "[" .. atlas .. "]" end,
}, { __index = _G })
local loader = assert(loadstring(chunk))
setfenv(loader, env)
local updateName, _, rebuildNames = loader()

local function Entry(fullName, classFilename)
	local name = { text = "1. " .. fullName, scale = 0.6 }
	function name:SetText(text) self.text = text end
	function name:SetTextScale(scale) self.scale = scale end
	function name:GetTextScale() return self.scale end
	function name:SetTextHeight(height) self.height = height end
	function name:GetStringHeight()
		local cyrillic = self.text and self.text:find("[\208\209][\128-\191]")
		return (self.height or 10) * (self.scale or 1) * (cyrillic and 0.8 or 1)
	end
	local value = { GetTextScale = function() return 1.25 end }
	local entry = {
		sourceName = fullName,
		classFilename = classFilename or "MAGE",
		index = 1,
		deathRecapID = 0,
		StatusBar = { Name = name, Value = value },
	}
	env.entryStates[entry] = { valueFont = { size = 10 } }
	return entry
end

local sources = {}
local function NewProvider()
	local provider = {}
	function provider:GetSize() return #sources end
	function provider:EnumerateEntireRange()
		local index = 0
		return function()
			index = index + 1
			if sources[index] then return index, sources[index] end
		end
	end
	return provider
end
local provider = NewProvider()
local owner = { GetDataProvider = function() return provider end }
local firstAlice = Entry("Alice-RealmA")
sources[1] = { name = "Alice-RealmA", classFilename = "MAGE" }
env.entryNameOwners[firstAlice] = owner
rebuildNames(owner)
updateName(firstAlice, true)
assert(firstAlice.StatusBar.Name.text == "1. Alice", "A unique player retained its realm")
assert(firstAlice.StatusBar.Name.scale == 0.6, "BetterUI overrode Blizzard's shared text scale")

local secondAlice = Entry("Alice-RealmB")
sources[2] = { name = "Alice-RealmB", classFilename = "MAGE" }
env.entryNameOwners[secondAlice] = owner
rebuildNames(owner)
updateName(secondAlice)
updateName(firstAlice)
assert(firstAlice.StatusBar.Name.text == "1. Alice", "First duplicate displayed its realm")
assert(secondAlice.StatusBar.Name.text == "1. Alice", "Second duplicate displayed its realm")
assert(env.entryNameStates[firstAlice].hasCollision and env.entryNameStates[firstAlice].fullName == "Alice-RealmA",
	"First duplicate did not retain its full hover identity")
assert(env.entryNameStates[secondAlice].hasCollision and env.entryNameStates[secondAlice].fullName == "Alice-RealmB",
	"Second duplicate did not retain its full hover identity")

sources[2] = nil
provider = NewProvider()
rebuildNames(owner)
updateName(firstAlice, true)
assert(firstAlice.StatusBar.Name.text == "1. Alice", "Remaining player did not return to a short name")

local pinnedAlice = Entry("Alice-RealmA")
sources[2] = { name = "Alice-RealmA", classFilename = "MAGE" }
rebuildNames(owner)
env.entryNameOwners[pinnedAlice] = owner
updateName(pinnedAlice)
assert(firstAlice.StatusBar.Name.text == "1. Alice" and pinnedAlice.StatusBar.Name.text == "1. Alice",
	"Two frames for the same player were treated as a cross-realm collision")

local creature = Entry("Training-Dummy", "")
env.entryNameOwners[creature] = owner
updateName(creature)
assert(creature.StatusBar.Name.text == "1. Training-Dummy", "A creature name was ambiguated")

local elite = Entry("Elite-Realm", "MAGE")
elite.classification = "elite"
sources[3] = { name = "Elite-Realm", classFilename = "MAGE" }
env.entryNameOwners[elite] = owner
rebuildNames(owner)
updateName(elite)
assert(elite.StatusBar.Name.text == "1. [nameplates-icon-elite-gold] Elite", "Classification markup was lost")

local cyrillic = Entry("Дивс-Realm", "MAGE")
sources[4] = { name = "Дивс-Realm", classFilename = "MAGE" }
env.entryNameOwners[cyrillic] = owner
rebuildNames(owner)
updateName(cyrillic)
assert(math.abs((cyrillic.StatusBar.Name.height or 0) - 12.5) < 0.001,
	"Cyrillic fallback metrics were not normalized: " .. tostring(cyrillic.StatusBar.Name.height))

assert(not source:find("entry.nameText", 1, true), "BetterUI still reads Blizzard's secret Damage Meter nameText")
print("PASS damage meter names: short players, hover-resolved collisions, pinned duplicates, fixed scale, creatures")
