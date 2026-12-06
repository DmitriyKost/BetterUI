local root = (arg[1] or ".") .. "/"
local objects, callbacks, hooks, combat, grouped, raid, editing = {}, {}, {}, false, true, false, false
local secret = {}
local registry = {}
local function Object(parent)
	local object = { parent = parent, scripts = {}, events = {}, shown = true }
	objects[#objects + 1] = object
	function object:SetScript(name, fn) self.scripts[name] = fn end
	function object:RegisterEvent(name) self.events[name] = true end
	function object:UnregisterAllEvents() self.events = {} end
	function object:GetFrameLevel() return 2 end
	function object:IsForbidden() return self.forbidden end
	function object:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function object:SetPoint(...) assert(not combat); self.point = { ... } end
	function object:ClearAllPoints() assert(not combat) end
	function object:SetScale(scale) assert(not combat); self.scale = scale end
	function object:SetHeight(value) self.height = value end
	function object:SetWidth(value) self.width = value end
	function object:SetSize(width, height) self.width, self.height = width, height end
	function object:SetColorTexture(...) self.color = { ... } end
	function object:SetFlowLayoutAxis(axis) assert(not combat); self.axis = axis end
	function object:SetFlowLayoutAnchorPoint(point) assert(not combat); self.flowAnchor = point end
	function object:SetFlowLayoutMaximumLineSize(limit) assert(not combat); self.lineLimit = limit end
	function object:SetFlowLayoutGrowthDirection(x, y) assert(not combat); self.growth = { x, y } end
	function object:CreateTexture() return Object(self) end
	function object:CreateFontString() return Object(self) end
	function object:SetText(text) self.text = text end
	function object:SetTexture(texture) self.texture = texture end
	function object:SetAlpha(alpha) self.alpha = alpha end
	function object:SetIcon(icon) self.icon = icon end
	function object:SetDurationCooldown(cooldown) self.cooldown = cooldown end
	function object:SetEnabled(enabled) self.enabled = enabled end
	function object:SetEditModePreviewEnabled(enabled) self.nativePreviewEnabled = enabled end
	function object:SetUnit(unit) assert(type(unit) == "string", "Native SetUnit rejects nil"); self.unitToken = unit end
	function object:SetAuraGroupCandidateFilters(_, filters) assert(not combat); self.filters = filters; self.filterUpdates = (self.filterUpdates or 0) + 1 end
	function object:SetAuraGroupMaxFrameCount(_, count) assert(not combat); self.maximum = count end
	function object:AddAuraGroup(key, filter, options)
		self.groupKey, self.filter, self.options, self.filters = key, filter, options, options.candidateFilters
		local button = Object(self); options.initializeFrame(button); self.button = button
	end
	function object:Show() assert(not combat); self.shown = true end
	function object:Hide() assert(not combat); self.shown = false end
	function object:SetShown(shown) if shown then self:Show() else self:Hide() end end
	function object:SetAttribute() error("Mutated native secure unit attributes") end
	return setmetatable(object, { __index = function(_, key) if key:match("^Set") or key:match("^Enable") then return function() end end end })
end
local first = Object(); first.unit = "party1"
first.attributes = { ["show-big-defensive"] = true, ["max-buffs"] = 3, ["max-debuffs"] = 3 }
function first:GetAttribute(key) return self.attributes[key] end
function first:SetAttribute(key, value)
	assert(not combat, "Mutated native secure attributes in combat")
	assert(key == "show-big-defensive" or key == "update-settings", "Changed unrelated aura settings")
	local old = self.attributes[key]
	self.attributes[key] = value
	if key == "update-settings" and value ~= old then
		self.rendererShowsCenter = self.attributes["show-big-defensive"]
		self.rendererUpdates = (self.rendererUpdates or 0) + 1
	end
end
function first:SetPrivateAuraAnchorSettings() self:SetAttribute("show-big-defensive", self.nativeCenter ~= false) end
local ns = { Features = {}, DB = { enablePartyDefensives = false } }
local env = setmetatable({
	CreateFrame = function(kind, _, parent, template)
		local object = Object(parent); object.kind, object.template = kind, template; return object
	end,
	CompactPartyFrameMember1 = first,
	EditModeManagerFrame = { IsEditModeActive = function() return editing end },
	AnchorUtil = { FlowLayoutAxis = { Horizontal = 1, Vertical = 2 }, FlowDirection = { Right = 1, Left = -1, Down = -1 } },
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end,
		NewTicker = function() error("Unnecessary party polling") end },
	C_AddOns = { IsAddOnLoaded = function() return true end },
	C_Spell = { GetSpellInfo = function(value) local id = tonumber(value); return id and { spellID = id } end },
	C_UnitAuras = setmetatable({}, { __index = function() error("Addon queried live party aura data") end }),
	EventRegistry = {
		RegisterCallback = function(_, name, callback, owner)
			local entry = registry[name] or { owners = {} }; registry[name] = entry; entry.owners[owner] = callback
			entry[1] = function(...) for _, fn in pairs(entry.owners) do fn(...) end end
		end,
		UnregisterCallback = function(_, name, owner)
			local entry = assert(registry[name]); assert(entry.owners[owner]); entry.owners[owner] = nil
			if not next(entry.owners) then registry[name] = nil end
		end,
	},
	InCombatLockdown = function() return combat end,
	IsInGroup = function() return grouped end, IsInRaid = function() return raid end,
	issecretvalue = function(value) return value == secret end,
	CompactUnitFrame_SetUnit = function() end,
	hooksecurefunc = function(owner, name, callback)
		if type(owner) == "string" then
			assert(owner == "CompactUnitFrame_SetUnit"); local old = hooks[owner]
			hooks[owner] = function(...) if old then old(...) end; name(...) end
		else local original = owner[name]; owner[name] = function(...) original(...); callback(...) end end
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadfile(root .. "Modules/UnitFrames/PartyDefensives.lua")); setfenv(loader, env); loader("BetterUI", ns)
local feature = ns.Features.PartyDefensives
local driver = objects[#objects]
local function Drain() local jobs = callbacks; callbacks = {}; for _, job in ipairs(jobs) do job() end end
local originalCount = #objects
feature:Disable()
assert(#objects == originalCount and not next(hooks) and not next(driver.events), "Disabled load touched native UI")
assert(#feature.classes == 13)
ns.DB.enablePartyDefensives = true; feature:RefreshSettings(); Drain()
local display = assert(feature.displays[first]); local container = display.container
assert(display.host.parent == first and container.unitToken == "party1" and container.enabled)
assert(display.host.point[3] == "CENTER" and first.attributes["show-big-defensive"] == false)
assert(first.attributes["max-buffs"] == 3 and first.attributes["max-debuffs"] == 3, "Replacement touched normal aura slots")
first.rendererShowsCenter = true -- A pre-existing native renderer still has its previous setting.
first:SetPrivateAuraAnchorSettings()
assert(first.rendererShowsCenter == false, "Native settings post-hook suppressed only the attribute, not the renderer")
assert(first.attributes["show-big-defensive"] == false, "Native refresh exposed center defensive")
ns.DB.partyDefensiveReplaceNative = false; feature:RefreshSettings(); Drain()
assert(first.attributes["show-big-defensive"] == true, "Disabling replacement did not restore native choice")
ns.DB.partyDefensiveReplaceNative, ns.DB.partyDefensivePlacement = true, "outside"
feature:RefreshSettings(); Drain()
assert(first.attributes["show-big-defensive"] == false and display.host.point[3] == "TOPRIGHT")
ns.DB.partyDefensivePlacement = "inside"; feature:RefreshSettings(); Drain()
assert(container.filter == "HELPFUL" and container.filters.includeSpellIDs[31224]
	and container.filters.includeSpellIDs[5277] and container.filters.includeSpellIDs[1966], "Default Rogue set lacks Cloak/Evasion/Feint")
assert(container.options.initializeFrame and container.button.icon and container.button.cooldown)
local borders = 0
for _, region in ipairs(objects) do
	if region.parent == container.button and region.color and region.color[1] == 0 and region.color[2] == 0 then
		assert(region.width == 1 or region.height == 1, "Defensive border was not thinned to one unit")
		borders = borders + 1
	end
end
assert(borders == 4)
local unchangedFilters = container.filterUpdates or 0
ns.DB.partyDefensiveOffsetX = 12; feature:RefreshSettings(); Drain()
driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
feature:RefreshSettings(); Drain()
assert((container.filterUpdates or 0) == unchangedFilters, "Layout/roster-only updates rebuilt identical aura filters")
ns.DB.partyDefensiveOffsetX = nil
assert(container.filters.includeSpellIDs[120954] and not container.filters.includeSpellIDs[115203]
	and container.filters.includeSpellIDs[374349] and not container.filters.includeSpellIDs[374348]
	and container.filters.includeSpellIDs[184662] and not container.filters.includeSpellIDs[1261562],
	"Native whitelist uses cast/passive IDs instead of audited helpful effects")
for _, id in ipairs({ 122278, 115176, 213602, 110913, 194679, 47536, 108270, 81781 }) do
	assert(not container.filters.includeSpellIDs[id], "Removed defensive entered native filter")
end
assert(not driver.events.UNIT_AURA and not driver.scripts.OnUpdate, "Addon duplicates native aura updates")
feature:SelectClass("ROGUE", false); Drain()
assert((container.filterUpdates or 0) == unchangedFilters + 1, "Selection change did not update filters exactly once")
assert(not container.filters.includeSpellIDs[31224] and not container.filters.includeSpellIDs[5277] and not container.filters.includeSpellIDs[1966])
feature:SetSelected(31224, true); Drain()
assert(container.filters.includeSpellIDs[31224] and not container.filters.includeSpellIDs[1966])
assert(feature:AddSpell("123456")); Drain()
assert(container.filters.includeSpellIDs[123456]); feature:RemoveSpell(123456); Drain()
assert(not container.filters.includeSpellIDs[123456])
local soloPreview = Object(); soloPreview.unit = "player"; env.CompactPartyFrameMember5 = soloPreview
grouped, editing = false, true
registry["EditMode.Enter"][1](); Drain()
assert(display.preview and display.preview.shown and display.preview.alpha == 1 and not container.enabled,
	"Solo Edit Mode did not replace live tracking with a preview")
assert(feature.displays[soloPreview].preview.shown and not feature.displays[soloPreview].container.enabled
	and container.nativePreviewEnabled == false, "Solo preview requires a previously constructed party row or native fake auras")
assert(#display.samples == 8 and display.samples[1].spellID == 31224 and display.samples[1].text.text == "15",
	"Preview does not show selected spell artwork and sample duration")
local previewAllocations = #objects
ns.DB.partyDefensiveColumns = 3; feature:RefreshSettings(); Drain()
assert(container.axis == 1 and container.lineLimit == 64 and container.growth[1] == 1 and container.growth[2] == -1)
assert(display.samples[3].frame.point[4] == 44 and display.samples[3].frame.point[5] == 0
	and display.samples[4].frame.point[4] == 0 and display.samples[4].frame.point[5] == -22
	and display.samples[8].frame.point[4] == 22 and display.samples[8].frame.point[5] == -44,
	"Row-first preview does not wrap after configured columns")
ns.DB.partyDefensiveFillOrder = "column"; feature:RefreshSettings(); Drain()
assert(container.axis == 2 and container.lineLimit == 64)
assert(display.samples[3].frame.point[4] == 0 and display.samples[3].frame.point[5] == -44
	and display.samples[4].frame.point[4] == 22 and display.samples[4].frame.point[5] == 0
	and display.samples[8].frame.point[4] == 44 and display.samples[8].frame.point[5] == -22,
	"Column-first preview does not match native vertical wrapping")
ns.DB.partyDefensiveColumns = 12; ns.DB.partyDefensiveFillOrder = "row"; feature:RefreshSettings(); Drain()
assert(#objects == previewAllocations, "Layout policies reallocate preview or forbidden native pools")
ns.DB.partyDefensiveMaxIcons = 3; feature:RefreshSettings(); Drain()
assert(display.samples[3].frame.shown and not display.samples[4].frame.shown and #objects == previewAllocations,
	"Preview count changes allocate new pools or ignore the configured maximum")
feature:SetSelected(31224, false); Drain()
assert(display.samples[1].spellID ~= 31224, "Preview includes excluded buffs")
feature:SetSelected(31224, true); Drain()
editing = false; registry["EditMode.Exit"][1]()
assert(display.preview.alpha == 0, "Exit left preview visible until deferred callback")
Drain(); assert(not display.preview.shown and not container.enabled)
editing = true; registry["EditMode.Enter"][1](); Drain()
assert(display.preview.shown and #objects == previewAllocations, "Repeated Edit Mode entry leaks sample frames")
combat, editing = true, false; registry["EditMode.Exit"][1](); Drain()
assert(display.preview.alpha == 0 and not container.enabled, "Combat Edit Mode exit retained sample artwork")
combat, grouped = false, true; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
assert(not display.preview.shown and container.enabled, "Live aura tracking did not recover after preview")
ns.DB.partyDefensiveMaxIcons = 8; feature:RefreshSettings(); Drain()
local allocated = #objects
for size = 12, 36 do ns.DB.partyDefensiveIconSize = size; feature:RefreshSettings(); Drain() end
assert(#objects == allocated and feature.displays[first].container == container and display.host.scale == 1.8,
	"Size slider creates new forbidden aura-button pools")
combat = true; first.unit = "party3"
hooks.CompactUnitFrame_SetUnit(first); Drain()
assert(container.unitToken == "party3", "Combat unit reassignment kept another member's auras")
ns.DB.partyDefensiveIconSize = 24; ns.DB.partyDefensiveColumns = 2; ns.DB.partyDefensiveFillOrder = "column"
feature:SetSelected(1966, true); Drain()
assert(feature._pending and not container.filters.includeSpellIDs[1966] and display.host.scale == 1.8,
	"Combat settings edit changed structural/filter presentation")
assert(container.axis == 1 and container.lineLimit == 174, "Combat layout setting bypassed deferral")
local later = Object(); later.unit = "party2"; env.CompactPartyFrameMember2 = later
driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
assert(not feature.displays[later], "Created child hierarchy during combat")
first.unit = secret; hooks.CompactUnitFrame_SetUnit(first); Drain()
assert(container.unitToken == "party3" and not container.enabled, "Restricted unit identity was used as a filter token")
combat = false; first.unit = "party4"; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED"); Drain()
assert(display.host.scale == 1.2 and container.filters.includeSpellIDs[1966] and container.unitToken == "party4")
assert(container.axis == 2 and container.lineLimit == 86, "Combat-exit recovery did not apply column-first rows/columns")
assert(feature.displays[later] and feature.displays[later].container.unitToken == "party2")
raid = true; driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
assert(not container.enabled and not feature.displays[later].container.enabled, "Party tracking runs against raid layout")
assert(first.attributes["show-big-defensive"] == true, "Replacement leaked to raid state")
raid = false
local forbidden = Object(); forbidden.forbidden = true
function forbidden:GetFrameLevel() error("Accessed forbidden frame") end
env.CompactPartyFrameMember3 = forbidden
driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
assert(not feature.displays[forbidden])
local legacy = Object(); legacy.unit, legacy.shown = "party1", false
env.PartyFrame = { PartyMemberFramePool = { EnumerateActive = function()
	local used; return function() if not used then used = true; return legacy end end
end } }
driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
assert(not feature.displays[legacy], "Hidden party style allocates redundant aura renderer")
legacy.shown, first.shown = true, false
registry["EditMode.Exit"][1](); Drain()
assert(not container.enabled and not feature.displays[legacy], "Regular party frames should remain native")
assert(first.attributes["show-big-defensive"] == true, "Hidden compact style kept suppression")
first.shown = true; driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
for _, class in ipairs(feature.classes) do feature:SelectClass(class[1], false) end
Drain(); assert(not container.enabled and first.attributes["show-big-defensive"] == false, "Empty selection did not suppress centered defensive")
feature:SelectClass("ROGUE", true); Drain()
assert(container.enabled)
combat = true; ns.DB.enablePartyDefensives = false; feature:RefreshSettings()
assert(not feature._enabled and driver.events.PLAYER_REGEN_ENABLED)
combat = false; driver.scripts.OnEvent(driver, "PLAYER_REGEN_ENABLED")
assert(not container.enabled and not display.host.shown and not next(driver.events))
assert(first.attributes["show-big-defensive"] == true, "Combat disable never restored native centered setting")
assert(not next(registry), "Disabled feature retained Edit Mode callback")
hooks.CompactUnitFrame_SetUnit(first); Drain(); assert(not display.host.shown, "Disabled callback restarted tracking")
ns.DB.enablePartyDefensives, editing, grouped = true, true, false
feature:RefreshSettings(); Drain()
assert(display.preview.shown and not container.enabled and not feature.displays[legacy], "Compact solo preview/regular-frame exclusion failed")
ns.DB.enablePartyDefensives = false; feature:RefreshSettings()
assert(not display.preview.shown and display.preview.alpha == 0 and not next(registry), "Disable retained Edit Mode sample/callbacks")
-- A native explicit false preference remains false after replacement ends.
first.nativeCenter = false; first:SetPrivateAuraAnchorSettings()
ns.DB.enablePartyDefensives = true; feature:RefreshSettings(); Drain()
ns.DB.enablePartyDefensives = false; feature:RefreshSettings()
assert(first.attributes["show-big-defensive"] == false, "Replacement lost native false setting")
editing = false
-- Independent offensive feature shares only the renderer implementation.
local offensiveLoader = assert(loadfile(root .. "Modules/UnitFrames/PartyOffensives.lua")); setfenv(offensiveLoader, env); offensiveLoader("BetterUI", ns)
local offensive, offensiveDriver = ns.Features.PartyOffensives, objects[#objects]
assert(not offensive._enabled and not next(offensiveDriver.events) and not next(offensive.displays))
ns.DB.enablePartyOffensives = true
ns.DB.partyOffensiveMaxIcons, ns.DB.partyOffensiveColumns = 4, 1
ns.DB.partyOffensiveFillOrder, ns.DB.partyOffensivePlacement = "column", "left"
ns.DB.partyOffensiveDisabledSpells, ns.DB.partyOffensiveExtraSpells = {}, {}
first.nativeCenter = true; first:SetPrivateAuraAnchorSettings()
local nativeUpdates = first.rendererUpdates
grouped = true; offensive:RefreshSettings(); Drain()
local damage = assert(offensive.displays[first])
assert(damage ~= display and damage.container ~= container and damage.container.enabled)
assert(damage.host.point[1] == "TOPLEFT" and damage.host.point[3] == "TOPLEFT" and damage.host.point[4] < 0,
	"Offensive display does not default to the left")
assert(damage.container.axis == env.AnchorUtil.FlowLayoutAxis.Vertical or damage.container.flowAxis == env.AnchorUtil.FlowLayoutAxis.Vertical)
assert(damage.container.flowAnchor == "TOPRIGHT" and damage.container.growth[1] == -1
	and damage.container.point[1] == "TOPRIGHT" and damage.container.point[3] == "TOPRIGHT",
	"Offensive icons do not default to the edge nearest the party frame")
assert(first.attributes["show-big-defensive"] and first.rendererUpdates == nativeUpdates, "Offensives altered native defensive settings")
assert(damage.container.filters.includeSpellIDs[365362] and not damage.container.filters.includeSpellIDs[365350], "Offensive filter uses Arcane Surge cast instead of buff")
assert(damage.container.filters.includeSpellIDs[186254] and damage.container.filters.includeSpellIDs[194249])
assert(not damage.container.filters.includeSpellIDs[31224] and not damage.container.filters.includeSpellIDs[360194], "Offensive filter includes defensive or hostile debuff")
local oldDefensive = ns.DB.partyDefensiveDisabledSpells
offensive:SetSelected(13750, false); Drain(); assert(not offensive:IsSelected(13750) and feature:IsSelected(13750))
assert(ns.DB.partyDefensiveDisabledSpells == oldDefensive and ns.DB.partyOffensiveDisabledSpells[13750])
assert(offensive:AddSpell("999991")); Drain(); assert(damage.container.filters.includeSpellIDs[999991] and not ns.DB.partyDefensiveExtraSpells[999991])
-- Both can remain enabled, with separate pools/settings/filters.
ns.DB.enablePartyDefensives = true; feature:RefreshSettings(); Drain()
assert(container.enabled and damage.container.enabled and first.attributes["show-big-defensive"] == false)
editing = true; registry["EditMode.Enter"][1](); Drain()
assert(display.preview.shown and damage.preview.shown and not container.enabled and not damage.container.enabled)
ns.DB.partyOffensiveColumns, ns.DB.partyOffensiveMaxIcons, ns.DB.partyOffensiveFillOrder = 3, 8, "row"
offensive:RefreshSettings(); Drain()
assert(damage.samples[1].frame.point[1] == "TOPRIGHT" and damage.samples[1].frame.point[4] == 0
	and damage.samples[3].frame.point[4] == -44 and damage.samples[4].frame.point[4] == 0,
	"Right-aligned preview does not wrap from the right-hand edge")
assert(damage.host.width == 64 and damage.container.point[3] == "TOPRIGHT")
ns.DB.partyOffensiveAlignment = "left"; offensive:RefreshSettings(); Drain()
assert(damage.container.flowAnchor == "TOPLEFT" and damage.container.growth[1] == 1
	and damage.container.point[1] == "TOPLEFT" and damage.samples[3].frame.point[4] == 44,
	"Left alignment does not restore native and preview growth")
assert(container.flowAnchor == "TOPLEFT" and container.growth[1] == 1, "Offensive alignment changed the defensive display")
ns.DB.partyOffensiveAlignment, ns.DB.partyOffensiveFillOrder = "right", "column"; offensive:RefreshSettings(); Drain()
assert(damage.samples[4].frame.point[4] == -22 and damage.samples[4].frame.point[5] == 0,
	"Right-aligned column-first preview has incorrect wrapping")
editing = false; registry["EditMode.Exit"][1](); Drain()
assert(container.enabled and damage.container.enabled)
combat = true; ns.DB.partyOffensiveAlignment = "left"; offensive:RefreshSettings(); Drain()
assert(damage.container.flowAnchor == "TOPRIGHT", "Combat alignment edit changed native aura layout immediately")
combat = false; offensiveDriver.scripts.OnEvent(offensiveDriver, "PLAYER_REGEN_ENABLED"); Drain()
assert(damage.container.flowAnchor == "TOPLEFT", "Deferred alignment did not apply after combat")
ns.DB.partyOffensiveAlignment = "right"; offensive:RefreshSettings(); Drain()
local offFilters = damage.container.filterUpdates or 0
ns.DB.partyOffensiveOffsetY = 10; offensive:RefreshSettings(); Drain()
assert((damage.container.filterUpdates or 0) == offFilters, "Offensive layout edit rebuilt unchanged aura filters")
raid = true; offensiveDriver.scripts.OnEvent(offensiveDriver, "GROUP_ROSTER_UPDATE"); driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
assert(not container.enabled and not damage.container.enabled and first.attributes["show-big-defensive"] == true)
raid = false; offensiveDriver.scripts.OnEvent(offensiveDriver, "GROUP_ROSTER_UPDATE"); driver.scripts.OnEvent(driver, "GROUP_ROSTER_UPDATE"); Drain()
combat = true; ns.DB.enablePartyOffensives = false; offensive:RefreshSettings()
assert(not offensive._enabled and offensiveDriver.events.PLAYER_REGEN_ENABLED and feature._enabled)
combat = false; offensiveDriver.scripts.OnEvent(offensiveDriver, "PLAYER_REGEN_ENABLED")
assert(not damage.host.shown and not damage.container.enabled and container.enabled, "Disabling offense changed defensives")
ns.DB.enablePartyDefensives = false; feature:RefreshSettings()
assert(first.attributes["show-big-defensive"] == true and not next(registry), "Independent cleanup left native setting/callbacks modified")
-- Optional second argument validates the installed client's actual filter
-- policy without making the normal regression suite depend on a UI checkout.
if arg[2] then
local file = assert(io.open(arg[2]))
local native = file:read("*a"); file:close()
native = native:sub(1, assert(native:find("local AuraContainerSortComparators", 1, true)) - 1)
local policy = setmetatable({ TimerUtil = { CreateTimedSignalCallbackMap = function() return {} end },
	C_Secrets = { GetSpellAuraSecrecy = function() return 2 end }, Enum = { SecrecyLevel = { NeverSecret = 0 } },
	UnitIsPlayerControlledOrGroupMember = function(unit) return unit == "party1" end,
	UnitCanAssist = function() return false end,
}, { __index = _G })
local check = assert(loadstring(native)); setfenv(check, policy); check()
local filters = { includeSpellIDs = { [31224] = true, [1966] = true, [5277] = true } }
for _, id in ipairs({ 31224, 1966, 5277 }) do
	assert(policy.AuraContainerUtil.DoesAuraPassCandidateFilters("party1", { isHelpful = true, spellId = id }, filters))
end
assert(not policy.AuraContainerUtil.DoesAuraPassCandidateFilters("party1", { isHelpful = true, spellId = 999999 }, filters))
policy.UnitCanAssist = function() return true end
assert(not policy.AuraContainerUtil.DoesAuraPassCandidateFilters("party1", { isHarmful = true, spellId = 1966 }, filters))
end
print("PASS party defensives: compact-only center replacement/restoration, inside/outside preview grids, normal aura isolation, combat recovery, native filters and no aura reads")
