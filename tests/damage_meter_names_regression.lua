local sourcePath = assert(arg[1], "Pass Modules/Combat/DamageMeter.lua")
local file = assert(io.open(sourcePath, "r"))
local source = file:read("*a")
file:close()

local first = assert(source:find("local function GetPublicPlayerIdentity", 1, true))
local last = assert(source:find("local function StyleEntry", first, true))
local chunk = source:sub(first, last - 1) .. "\nreturn UpdateEntryName, RemoveEntryName, RebuildOwnerNameMap, ApplyEntryNameFont"

local env = setmetatable({
	Feature = { _enabled = true },
	entryNameOwners = setmetatable({}, { __mode = "k" }),
	entryNameStates = setmetatable({}, { __mode = "k" }),
	ownerNameMaps = setmetatable({}, { __mode = "k" }),
	entryStates = setmetatable({}, { __mode = "k" }),
	ApplyFont = function(fontString, state)
		fontString:SetTextHeight(state.size)
		fontString.scale = 1 -- Font reassignment must not lose native Edit Mode scale.
	end,
	issecretvalue = function() return false end,
	Ambiguate = function(name) return name:match("^([^-]+)-") or name end,
	DAMAGE_METER_SOURCE_NAME = "%d. %s",
	CreateAtlasMarkup = function(atlas) return "[" .. atlas .. "]" end,
}, { __index = _G })
local loader = assert(loadstring(chunk))
setfenv(loader, env)
local updateName, _, rebuildNames, applyNameFont = loader()

local function Entry(fullName, classFilename)
	local name = { text = "1. " .. fullName, scale = 0.6 }
	function name:SetText(text) self.text = text end
	function name:SetTextScale(scale) self.scale = scale end
	function name:GetTextScale() return self.scale end
	function name:SetTextHeight(height) self.height = height; self.heightWrites = (self.heightWrites or 0) + 1 end
	function name:GetStringHeight()
		local cyrillic = self.text and self.text:find("[\208\209][\128-\191]")
		return (self.height or 10) * (self.scale or 1) * (cyrillic and 0.8 or 1)
	end
	local value = { scale = 1.25, GetTextScale = function(self) return self.scale end }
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
assert(firstAlice.StatusBar.Name.scale == 1.25, "Name retained a different scale from the native value column")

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
assert(cyrillic.StatusBar.Name.height == 10 and firstAlice.StatusBar.Name.height == 10,
	"Alphabet-specific name sizing is still active")
assert(cyrillic.StatusBar.Name.scale == cyrillic.StatusBar.Value:GetTextScale(), 'Cyrillic has a different scale')
firstAlice.StatusBar.Name.scale = 0.7
updateName(firstAlice, true)
assert(firstAlice.StatusBar.Name.scale == 1.25, 'Unchanged Latin row retained stale pooled text scale')
firstAlice.StatusBar.Value.scale = 1.4
updateName(firstAlice, true)
assert(firstAlice.StatusBar.Name.scale == 1.4 and firstAlice.StatusBar.Name.height == 10,
	'Native Edit Mode text scale was not followed')
assert(not source:find('damageMeterFontProbe', 1, true) and not source:find('HasCyrillic', 1, true),
	'Alphabet-specific measurement machinery remains')

-- A native label rewrite can occur while the public identity/rank cache is
-- unchanged. Exercise the actual UpdateName post-hook, not only acquisition.
local hookStart = assert(source:find('local function HookEntry(', 1, true))
local hookEnd = assert(source:find('local function TrackEntry(', hookStart, true))
env.hookedEntries, env.UpdateEntryName = {}, updateName
env.hooksecurefunc = function(entry, method, fn)
	local native = entry[method]
	entry[method] = function(self, ...) native(self, ...); fn(self, ...) end
end
local hookLoader = assert(loadstring(source:sub(hookStart, hookEnd - 1) .. '\nreturn HookEntry'))
setfenv(hookLoader, env)
local hookEntry = hookLoader()
function cyrillic:UpdateName()
	self.StatusBar.Name:SetText('1. ' .. self.sourceName)
end
hookEntry(cyrillic)
-- Let the normal styling pass finish the freshly bound row's font setup.
updateName(cyrillic, true)
local heightWrites = cyrillic.StatusBar.Name.heightWrites
for _ = 1, 3 do
	cyrillic:UpdateName()
	assert(cyrillic.StatusBar.Name.text == '1. Дивс', 'Native name update restored a realm despite unchanged identity')
end
assert(cyrillic.StatusBar.Name.heightWrites == heightWrites, 'Native label repair repeated Cyrillic sizing work')
env.Feature._enabled = false
cyrillic:UpdateName()
assert(cyrillic.StatusBar.Name.text == '1. Дивс-Realm', 'Disabled feature still replaced native names')

-- Restyling reassigns font families; native numeric text scale must survive
-- that operation before it becomes the authoritative scale for the name.
env.Feature._enabled = true
env.ApplyEntryNameFont = applyNameFont
env.CaptureEntry = function(entry) return env.entryStates[entry] end
env.EnsureEntryNameTooltip, env.SetSmoothAsset = function() end, function() end
env.ApplyEntryColors = function() end -- color behavior has its own real-helper fixture
env.LayoutEdges, env.SetEdgesShown = function() end, function() end
env.EnsureEntryRegions = function() return { background = { Show = function() end }, edges = {} } end
firstAlice.StatusBar.GetStatusBarTexture = function() return {} end
function firstAlice.StatusBar.Value:SetTextHeight(height) self.height = height end
function firstAlice.StatusBar.Value:SetTextScale(scale) self.scale = scale end
local styleEnd = assert(source:find('local function RestoreEntry(', last, true))
local styleLoader = assert(loadstring(source:sub(last, styleEnd - 1) .. '\nreturn StyleEntry'))
setfenv(styleLoader, env)
styleLoader()(firstAlice, false)
assert(firstAlice.StatusBar.Value.scale == 1.4 and firstAlice.StatusBar.Name.scale == 1.4,
	'Reassigning font family reset the native numeric scale or desynchronized the name')

-- Model Retail's font-family behavior from the live diagnostic: local
-- SetTextHeight changes Roman to 14 but Russian still resolves at 10.
local alphabets = { 'roman', 'russian', 'korean', 'simplifiedchinese', 'traditionalchinese' }
local base = { members = {} }
function base:GetFontObjectForAlphabet(alphabet)
	local member = self.members[alphabet]
	return { GetFont = function() return member.file, member.height, member.flags end }
end
for _, alphabet in ipairs(alphabets) do
	base.members[alphabet] = { file = 'Fonts/' .. alphabet .. '.ttf', height = 10, flags = 'OUTLINE, SLUG' }
end
local families = 0
local fontEnv = setmetatable({ SystemFont_NamePlateCastBar = base,
	CreateFontFamily = function(_, members)
		families = families + 1
		local family = { members = {} }
		for _, member in ipairs(members) do family.members[member.alphabet] = member end
		return family
	end,
}, { __index = _G }); fontEnv._G = fontEnv
local familyStart = assert(source:find('local function GetSizedFontFamily(', 1, true))
local familyEnd = assert(source:find('local function RestoreFont(', familyStart, true))
local familyLoader = assert(loadstring('local sizedFontFamilies, sizedFontFamilyCount = {}, 0\n'
	.. source:sub(familyStart, familyEnd - 1) .. '\nreturn ApplyFont'))
setfenv(familyLoader, fontEnv)
local applyActualFont = familyLoader()
local label = { alphabet = 'roman', scale = 0.9 }
function label:GetJustifyH() return 'LEFT' end
function label:GetJustifyV() return 'MIDDLE' end
function label:SetJustifyH() end
function label:SetJustifyV() end
function label:SetShadowOffset() end
function label:SetTextColor() end
function label:SetFontObject(font) self.font = font; self.romanHeight = nil end
function label:SetTextHeight(height) self.romanHeight = height end
function label:GetFont()
	local member = self.font.members[self.alphabet]
	return member.file, self.alphabet == 'roman' and self.romanHeight or member.height, member.flags
end
applyActualFont(label, { size = 14 })
for _, alphabet in ipairs(alphabets) do
	label.alphabet = alphabet
	local file, height, flags = label:GetFont()
	assert(height == 14 and file == 'Fonts/' .. alphabet .. '.ttf' and flags == 'OUTLINE, SLUG',
		'Native alphabet file/flags/height not preserved uniformly: ' .. alphabet)
end
label.alphabet = 'roman' -- pooled row reused by a Latin player
applyActualFont(label, { size = 14 })
assert(families == 1 and label.scale == 0.9, 'Font family was recreated per row or scaled differently')
applyActualFont(label, { size = 16 })
label.alphabet = 'russian'
local _, resizedHeight = label:GetFont()
assert(resizedHeight == 16 and families == 2, 'New nominal height left alternate alphabet stale')
for _, alphabet in ipairs(alphabets) do assert(base.members[alphabet].height == 10, 'Native font family was modified') end

assert(not source:find("entry.nameText", 1, true), "BetterUI still reads Blizzard's secret Damage Meter nameText")
print("PASS damage meter names: short labels, native rewrite repair, fixed scale, uniform five-alphabet family heights, cached families and pooled alphabet switches")
