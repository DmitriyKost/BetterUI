local root = (arg[1] or '.') .. '/'
local objects, kind, editMode, combat, settings = {}, 'none', false, false, false
local secret = {}
local readyLeft, readyReads = 0, 0
local function Object(parent, alpha)
	local o = { parent = parent, alpha = alpha or 1, shown = true, over = false, scripts = {}, writes = 0 }
	objects[#objects + 1] = o
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
	function o:UnregisterEvent(event) if self.events then self.events[event] = nil end end
	function o:Hide() self.shown = false end
	function o:Show() self.shown = true end
	function o:IsForbidden() return self.forbidden or false end
	function o:IsShown() return self.shown end
	function o:IsVisible() self.visibilityReads = (self.visibilityReads or 0) + 1; return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:IsMouseOver() self.hitTests = (self.hitTests or 0) + 1; return self.over end
	function o:GetAlpha() self.alphaReads = (self.alphaReads or 0) + 1; assert(not self.forbidden); return self.secretAlpha and secret or self.alpha end
	function o:SetIgnoreParentAlpha(value) self.ignoreParentAlpha = value end
	function o:IsIgnoringParentAlpha() return self.ignoreParentAlpha == true end
	function o:GetEffectiveAlpha()
		return self.alpha * ((self.ignoreParentAlpha or not self.parent) and 1 or self.parent:GetEffectiveAlpha())
	end
	function o:SetVertexColor(_, _, _, alpha) self.alpha = alpha or 1 end
	function o:SetAlpha(value)
		assert(not self.forbidden and type(value) == 'number'); self.writes = self.writes + 1
		self.alpha = math.floor(value * 100 + .5) / 100 -- coarse native read-back quantization
	end
	function o:IsDescendantOf(other) local p = self.parent; while p do if p == other then return true end; p = p.parent end; return false end
	function o:GetName() return self.name end
	function o:GetChildren()
		assert(not self.forbidden)
		local children = {}; for _, object in ipairs(objects) do if object.parent == self then children[#children + 1] = object end end
		return unpack(children)
	end
	return o
end
local chatOpacity, mirrorWrites = 1, 0
local updateCalls, alphaCalls, discoveryCalls = 0, 0, 0
local probeProviders = {}
local ns = { DB = { mouseoverFrameRules = {}, mouseoverFrameGroups = {} }, Features = {
	ChatStyle = { SetHoverOpacity = function(_, value) chatOpacity = value; mirrorWrites = mirrorWrites + 1 end },
}, IsSettingsOpen = function() return settings end }
ns.RegisterPerformanceProbe = function(name, get, set)
	if name == 'Hover update' then
		local original = get()
		set(function(...) updateCalls = updateCalls + 1; original(...) end)
	elseif name == 'Hover alpha' then
		local original = get()
		set(function(...) alphaCalls = alphaCalls + 1; original(...) end)
	elseif name == 'Hover discovery' then
		local original = get()
		set(function(...) discoveryCalls = discoveryCalls + 1; original(...) end)
	end
end
ns.RegisterPerformanceProbeProvider = function(provider) probeProviders[#probeProviders + 1] = provider end
local env = setmetatable({
	CreateFrame = function() return Object() end,
	issecretvalue = function(value) return value == secret end,
	GetInstanceInfo = function() return 'zone', kind end,
	wipe = function(t) for key in pairs(t) do t[key] = nil end end,
	EditModeManagerFrame = { IsEditModeActive = function() return editMode end },
	InCombatLockdown = function() return combat end,
	GetReadyCheckTimeLeft = function() readyReads = readyReads + 1; return readyLeft end,
	CUF_READY_CHECK_DECAY_TIME = 11,
	NUM_CHAT_WINDOWS = 2,
	hooksecurefunc = function(object, method, callback)
		local original = object[method]
		object[method] = function(self, ...) original(self, ...); callback(self, ...) end
	end,
}, { __index = _G }); env._G = env
env.MainActionBar, env.MultiBarBottomLeft, env.MinimapCluster = Object(nil, .73), Object(), Object()
env.Minimap = Object(env.MinimapCluster)
env.ChatFrame1 = Object(); env.ChatFrame1.name = 'ChatFrame1'
env.ChatFrame1Tab, env.ChatFrame1EditBox = Object(), Object()
env.QuickJoinToastButton, env.ChatFrameMenuButton, env.ChatFrame1ButtonFrame = Object(), Object(), Object()
env.ChatFrame1EditBox.HasFocus = function(self) return self.focused or false end
local fn = assert(loadfile(root .. 'Core/MouseoverFrames.lua')); setfenv(fn, env); fn('BetterUI', ns)
local feature, driver = ns.Features.MouseoverFrames, objects[#objects]
local function Step(seconds, fps)
	fps = fps or 60
	for _ = 1, math.ceil(seconds * fps) do if driver.scripts.OnUpdate then driver.scripts.OnUpdate(driver, 1 / fps) end end
end
local frames = ns.DB.mouseoverFrameRules
local group = { enabled = true, members = { bar1 = true, bar2 = true }, delay = .2, fadeIn = .1, fadeOut = .1,
	always = { dungeon = true, raid = true } }
ns.DB.mouseoverFrameGroups[1] = group
frames.minimap = { enabled = true, delay = 0, fadeOut = 0, always = { world = true } }
feature:Enable(); Step(1)
assert(env.MainActionBar.alpha == 0 and env.MultiBarBottomLeft.alpha == 0 and env.MinimapCluster.alpha == 1)
assert(env.ChatFrame1.alpha == 1, 'Unconfigured frames changed')
settings = true; feature.editor = Object(); Step(.2)
assert(env.MainActionBar.alpha == .73)
settings = false; Step(.2)
assert(env.MainActionBar.alpha == .73, 'Editor itself failed to retain the configuration reveal')
feature.editor.shown = false; Step(.6)
assert(env.MainActionBar.alpha == 0 and env.MultiBarBottomLeft.alpha == 0,
	'Closing the handed-off editor did not resume hover without refresh/reload')
env.MainActionBar.over = true; Step(.3)
assert(env.MainActionBar.alpha == .73 and env.MultiBarBottomLeft.alpha == 1, 'Hover did not reveal entire group')
env.MainActionBar.over = false; env.MultiBarBottomLeft.over = true; Step(.3)
assert(env.MainActionBar.alpha == .73, 'Moving within group reset reveal')
env.MultiBarBottomLeft.over = false; Step(.1); assert(env.MainActionBar.alpha == .73, 'Hide ignored grace period')
Step(.4); assert(env.MainActionBar.alpha == 0)
for _ = 1, 20 do env.MainActionBar.over = true; Step(.3); env.MainActionBar.over = false; Step(.5) end
env.MainActionBar.over = true; Step(.3); assert(env.MainActionBar.alpha == .73, 'Quantization progressively collapsed native alpha')
env.MainActionBar.over = false; kind = 'party'; Step(.2)
assert(env.MainActionBar.alpha == .73 and env.MinimapCluster.alpha == 0, 'Grouped/individual instance policies are not independent')
assert(not env.Minimap.shown, 'Native minimap markers remain rendered when the cluster is fully transparent')
env.MinimapCluster.over = true; Step(.3)
assert(env.Minimap.shown and env.MinimapCluster.alpha == 1, 'Hidden minimap cannot be revealed via its cluster hit area')
env.MinimapCluster.over = false
kind = 'raid'; Step(.2); assert(env.MultiBarBottomLeft.alpha == 1)
kind = 'scenario'; Step(.6); assert(env.MultiBarBottomLeft.alpha == 0)
env.MainActionBar.shown = false; editMode = true; Step(.1)
assert(not env.MainActionBar.shown and env.MainActionBar.alpha == .73 and env.MultiBarBottomLeft.alpha == 1,
	'Edit Mode changed native visibility or failed to reveal configured roots')
editMode = false; env.MainActionBar.shown = true
group.enabled = false; frames.bar1 = { enabled = true }; feature:Refresh(); Step(1)
assert(env.MainActionBar.alpha == .73, 'Disabled group allowed a member individual rule to override it')
group.enabled = true; group.members.bar1 = nil; feature:Refresh(); Step(3)
assert(env.MainActionBar.alpha == 0, 'Ungrouped configured frame cannot hover independently')
frames.bar1.enabled = false; feature:Refresh(); assert(env.MainActionBar.alpha == .73, 'Removing rule failed to restore native alpha')
frames.chat = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0 }; feature:Refresh(); Step(.2)
assert(env.ChatFrame1.alpha == 0 and env.ChatFrame1Tab.alpha == 0 and chatOpacity == 0)
assert(env.QuickJoinToastButton.alpha == 0 and env.ChatFrameMenuButton.alpha == 0 and env.ChatFrame1ButtonFrame.alpha == 0,
	'Social/chat side controls were omitted from hover ownership')
env.ChatFrame1EditBox.focused = true; Step(.2)
assert(env.ChatFrame1.alpha == 1 and chatOpacity == 1, 'Typing did not reveal chat')
env.ChatFrame1EditBox.focused = false; Step(.2)
local temporary = Object(); temporary.name = 'ChatFrame99'; env.ChatFrame99Tab = Object()
ns.Features.ChatStyle.ForEachHoverFrame = function(_, callback) callback(temporary) end
Step(.8); assert(temporary.alpha == 0 and env.ChatFrame99Tab.alpha == 0, 'Temporary chat discovery failed')
temporary.forbidden = true; Step(.2) -- Must never touch it again.
settings = true; Step(.1); assert(env.ChatFrame1.alpha == 1 and chatOpacity == 1)
settings = false; combat = true; Step(.4); assert(env.ChatFrame1.alpha == 0, 'Hover disabled during combat')
feature:Disable()
assert(not driver.scripts.OnUpdate and env.ChatFrame1.alpha == 1 and env.MainActionBar.alpha == .73 and chatOpacity == 1)
assert(env.Minimap.shown, 'Disabling hover left the minimap renderer hidden')
local writes = env.ChatFrame1.writes; feature:Disable(); assert(env.ChatFrame1.writes == writes, 'Disabled cleanup not idempotent')
env.Minimap.shown = false; feature:Enable(); Step(.5)
feature:Disable(); assert(not env.Minimap.shown, 'Hover revealed a minimap already hidden by the game')
env.Minimap.shown = true; env.Minimap.IsProtected = function() return true end
combat = true; feature:Enable(); Step(.5)
assert(env.Minimap.shown, 'Protected minimap renderer was hidden during combat')
combat = false; Step(.2); assert(not env.Minimap.shown)
combat = true; feature:Disable()
assert(not env.Minimap.shown and driver.events.PLAYER_REGEN_ENABLED, 'Protected restoration was not deferred')
combat = false; driver.scripts.OnEvent(driver, 'PLAYER_REGEN_ENABLED')
assert(env.Minimap.shown and not driver.events.PLAYER_REGEN_ENABLED, 'Deferred renderer restoration leaked')
env.Minimap.IsProtected = function() return false end
local utilityKeys = { 'left', 'right' }
local left, right, third, general = Object(), Object(), Object(), Object()
ns.Features.CustomUtility = { _enabled = true, groups = { left = { host = left }, right = { host = right } },
	GetGroupKeys = function() return utilityKeys end,
	HasGroup = function(_, key) for _, candidate in ipairs(utilityKeys) do if candidate == key then return true end end; return false end }
ns.Features.GeneralUtility = { GetHoverFrame = function() return general end }
frames['utility:left'] = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0, combat = true }
frames['utility:right'] = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0, always = { dungeon = true } }
frames['utility:group3'] = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0 }
frames.generalUtility = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0, combat = true }
group.combat = true; kind = 'none'; feature:Enable(); Step(.3)
assert(left.alpha == 0 and right.alpha == 0 and general.alpha == 0)
left.over = true; Step(.2); assert(left.alpha == 1 and right.alpha == 0, 'Utility groups did not hover independently')
left.over = false; combat = true; Step(.2)
assert(left.alpha == 1 and general.alpha == 1 and env.MultiBarBottomLeft.alpha == 1 and right.alpha == 0,
	'Combat reveal failed for individual utility/general or linked native frames')
combat = false; kind = 'party'; Step(.3)
assert(left.alpha == 0 and general.alpha == 0 and right.alpha == 1, 'Combat option replaced instance policy')
utilityKeys = { 'right', 'left', 'group3' }; ns.Features.CustomUtility.groups.group3 = { host = third }
Step(.8)
assert(third.alpha == 0 and left.alpha == 0 and right.alpha == 1, 'Group creation/reorder required a reload or moved rules to another identity')
local found = false
for _, entry in ipairs(feature:GetCatalog()) do if entry[1] == 'utility:left' then found = entry[2] == 'Custom Utility: Group 2' end end
assert(found, 'Editor label failed to follow group order while preserving stable identity')
utilityKeys = { 'right' }; left.shown = false; third.shown = false; Step(.8)
assert(left.alpha == 1 and third.alpha == 1 and not left.shown, 'Profile change failed to release old utility hosts')
feature:Disable(); assert(general.alpha == 1 and right.alpha == 1)
assert(readyReads == 0, 'Unrelated hover rules sampled ready-check state')
-- Native unit buttons remain shown/clickable; only presentation fades.
ns.DB.mouseoverFrameRules, ns.DB.mouseoverFrameGroups = {}, {}
frames = ns.DB.mouseoverFrameRules
local function Rule() return { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0 } end
env.CompactRaidFrameManager = Object()
local manager = env.CompactRaidFrameManager
manager.toggleButtonForward, manager.toggleButtonBack, manager.displayFrame = Object(manager), Object(manager), Object(manager)
manager.displayFrame.shown, manager.toggleButtonBack.shown = false, false
frames.groupManager = Rule()
env.PlayerFrame, env.TargetFrame, env.FocusFrame, env.PetFrame = Object(), Object(), Object(), Object()
env.TargetFrame.totFrame, env.FocusFrame.totFrame = Object(env.TargetFrame), Object(env.FocusFrame)
env.TargetFrame.spellbar = Object() -- Some native attached bars are sibling frames.
frames.player, frames.target, frames.focus, frames.pet, frames.targettarget, frames.focustarget = Rule(), Rule(), Rule(), Rule(), Rule(), Rule()
env.PartyFrame, env.CompactPartyFrame = Object(), Object()
local compact = Object(env.CompactPartyFrame); env.CompactPartyFrameMember1 = compact
compact.selectionHighlight, compact.readyCheckIcon = Object(compact), Object(compact)
compact.selectionHighlight.ignoreParentAlpha = true
compact.readyCheckIcon.Icon = Object(compact.readyCheckIcon)
local partyMember = Object(env.PartyFrame)
env.PartyFrame.PartyMemberFramePool = { EnumerateActive = function()
	local done; return function() if not done then done = true; return partyMember end end
end }
frames.party = Rule()
env.CompactRaidFrameContainer = Object(); env.CompactRaidGroup1Member1 = Object(env.CompactRaidFrameContainer)
env.CompactRaidGroup1Member1.selectionHighlight = Object(env.CompactRaidGroup1Member1)
local recycledRaid = Object(env.CompactRaidFrameContainer)
env.CompactRaidFrame57 = recycledRaid -- native numbering grows beyond raid size after frame reuse/layout changes
recycledRaid.selectionHighlight = Object(recycledRaid)
recycledRaid.selectionHighlight.ignoreParentAlpha = true
env.Boss1TargetFrame, env.CompactArenaFrameMember1 = Object(), Object()
frames.raid, frames.boss, frames.arenaUnits = Rule(), Rule(), Rule()
feature:Enable(); Step(.3)
assert(manager.alpha == 0 and env.PlayerFrame.alpha == 0 and env.TargetFrame.alpha == 0 and env.FocusFrame.alpha == 0
	and env.PetFrame.alpha == 0 and env.CompactPartyFrame.alpha == 0 and env.PartyFrame.alpha == 0,
	'Unit frames or group control panel cannot fade individually')
assert(env.TargetFrame.spellbar.alpha == 0, 'Sibling target cast bar remains visible')
env.TargetFrame.spellbar.over = true; Step(.2)
assert(env.TargetFrame.alpha == 1 and env.TargetFrame.spellbar.alpha == 1, 'Hovering an attached cast bar failed to reveal its unit frame')
env.TargetFrame.spellbar.over = false; Step(.2)
assert(compact.alpha == 1 and partyMember.alpha == 1, 'Parent and child opacity were both multiplied')
assert(compact.selectionHighlight:GetEffectiveAlpha() == 0 and compact.readyCheckIcon.alpha == 0 and compact.readyCheckIcon.Icon.alpha == 0,
	'Alpha-independent compact unit indicators remain visible')
readyLeft = 30; driver.scripts.OnEvent(driver, 'READY_CHECK')
assert(env.CompactPartyFrame.alpha == 1 and env.PartyFrame.alpha == 1 and env.CompactRaidFrameContainer.alpha == 1
	and env.PlayerFrame.alpha == 0, 'Ready check did not immediately reveal just party/raid rules')
Step(5)
assert(env.CompactPartyFrame.alpha == 1 and env.CompactRaidFrameContainer.alpha == 1, 'Ready-check reveal ended before the check did')
compact.readyCheckIcon.Icon:SetAlpha(1); driver.scripts.OnEvent(driver, 'READY_CHECK_CONFIRM')
assert(compact.readyCheckIcon.Icon.alpha == 1, 'Native ready response stays faded while group frames are revealed')
-- Finish is authoritative even if the native remaining-time getter lags.
driver.scripts.OnEvent(driver, 'READY_CHECK_FINISHED'); Step(10)
assert(env.CompactPartyFrame.alpha == 1 and env.CompactRaidFrameContainer.alpha == 1, 'Native result display was cut short')
Step(1.5)
assert(env.CompactPartyFrame.alpha == 0 and env.CompactRaidFrameContainer.alpha == 0 and compact.readyCheckIcon.Icon.alpha == 0,
	'Finished ready-check icons float after the group frames fade')
readyLeft = 0
compact.selectionHighlight:SetVertexColor(1, 1, 1)
assert(compact.selectionHighlight:GetEffectiveAlpha() == 0, 'Native selection-color refresh revealed faded party highlight between scans')
assert(recycledRaid.selectionHighlight:GetEffectiveAlpha() == 0, 'Raid selection highlight beyond CompactRaidFrame40 was not discovered')
recycledRaid.selectionHighlight:SetVertexColor(1, 1, 1)
assert(recycledRaid.selectionHighlight:GetEffectiveAlpha() == 0, 'Native raid target update exposed an alpha-independent highlight')
compact.selectionHighlight.secretAlpha = true
compact.selectionHighlight:SetAlpha(1); compact.selectionHighlight:Show(); Step(.3)
assert(compact.selectionHighlight:GetEffectiveAlpha() == 0, 'Private native highlight alpha escaped the parent fade')
recycledRaid.selectionHighlight:SetIgnoreParentAlpha(true)
assert(recycledRaid.selectionHighlight:GetEffectiveAlpha() == 0, 'Native ignore-parent reset escaped fade enforcement')
compact.selectionHighlight.secretAlpha = false
manager.toggleButtonForward.over = true; Step(.2)
assert(manager.alpha == 1 and not manager.displayFrame.shown and manager.toggleButtonForward.alpha == 1,
	'Collapsed out-of-root-bounds tab cannot reveal the manager or was double faded')
manager.toggleButtonForward.over = false; manager.toggleButtonForward.shown = false
manager.displayFrame.shown, manager.toggleButtonBack.shown, manager.toggleButtonBack.over = true, true, true
Step(.2); assert(manager.alpha == 1)
manager.toggleButtonBack.over = false; Step(.2); assert(manager.alpha == 0)
compact.over = true; Step(.2)
assert(env.CompactPartyFrame.alpha == 1 and compact.selectionHighlight.alpha == 1 and env.PartyFrame.alpha == 1,
	'Hovering a compact unit did not reveal both party variants and their indicators')
assert(compact.selectionHighlight:IsIgnoringParentAlpha(), 'Fully revealed party frame lost its native highlight behavior')
compact.over = false
frames.player.combat = true; feature:Refresh(); combat = true; Step(.3)
assert(env.PlayerFrame.alpha == 1 and env.TargetFrame.alpha == 0 and env.TargetFrame.shown,
	'Combat rule changes native unit visibility: ' .. tostring(env.PlayerFrame.alpha) .. '/' .. tostring(env.TargetFrame.alpha) .. '/' .. tostring(env.TargetFrame.shown))
combat = false
env.Boss2TargetFrame = Object(); Step(.8); assert(env.Boss2TargetFrame.alpha == 0, 'Late boss frame required reload')
env.FocusFrame.forbidden = true; Step(.2) -- Never access forbidden native unit frames.
feature:Disable(); assert(not driver.events.READY_CHECK and not driver.events.READY_CHECK_FINISHED)
readyLeft = 12; feature:Enable()
assert(env.CompactPartyFrame.alpha == 1, 'Enabling hover during an active check failed to reveal group frames')
readyLeft = 0; driver.scripts.OnEvent(driver, 'READY_CHECK_FINISHED'); Step(12)
local group = Rule(); group.members = { party = true, raid = true, bar1 = true }
ns.DB.mouseoverFrameGroups = { group }; feature:Refresh(); Step(.2)
assert(env.MainActionBar.alpha == 0)
readyLeft = 20; driver.scripts.OnEvent(driver, 'READY_CHECK')
assert(env.MainActionBar.alpha > 0 and env.CompactPartyFrame.alpha == 1, 'Ready-check reveal split a linked group')
readyLeft = 0; driver.scripts.OnEvent(driver, 'READY_CHECK_FINISHED'); Step(12)
assert(env.MainActionBar.alpha == 0 and env.CompactPartyFrame.alpha == 0)
readyLeft = 0; driver.scripts.OnEvent(driver, 'READY_CHECK')
assert(env.CompactPartyFrame.alpha == 1, 'Ready event lost immediate reveal while native getter lagged')
readyLeft = secret; Step(2)
assert(env.CompactPartyFrame.alpha == 1, 'Private ready-check time broke event-driven reveal')
driver.scripts.OnEvent(driver, 'READY_CHECK_FINISHED'); Step(12)
assert(env.CompactPartyFrame.alpha == 0)
feature:Disable()
assert(compact.selectionHighlight:IsIgnoringParentAlpha() and recycledRaid.selectionHighlight:IsIgnoringParentAlpha(),
	'Disabling hover did not restore native highlight alpha inheritance')
assert(manager.alpha == 1 and env.TargetFrame.alpha == 1 and env.CompactPartyFrame.alpha == 1
	and compact.selectionHighlight.alpha == 1 and compact.readyCheckIcon.Icon.alpha == 1,
	'Unit/control panel restoration left native indicators hidden')
ns.DB.mouseoverFrameRules = { player = { enabled = true, combat = true, delay = 0, fadeIn = 0, fadeOut = 0, minimum = .4 } }
ns.DB.mouseoverFrameGroups = {}; env.PlayerFrame.over = false; env.PlayerFrame.alpha = .73
feature:Enable(); Step(.2)
combat = true
local beforeHits = env.PlayerFrame.hitTests or 0
Step(1)
assert((env.PlayerFrame.hitTests or 0) == beforeHits, 'Always-shown rule still hit-tests its frames')
combat = false
env.PlayerFrame.hitTests = 0; feature:Refresh()
assert(env.PlayerFrame.hitTests == 1, 'Unit frame hit-tested twice through fade and hit-target lists')
Step(.2)
local writesBefore, readsBefore = env.PlayerFrame.writes, env.PlayerFrame.alphaReads
updateCalls = 0
Step(1, 120)
assert(updateCalls >= 10 and updateCalls <= 13, 'Settled hover runs the full updater every rendered frame: ' .. updateCalls)
readsBefore = env.PlayerFrame.alphaReads
Step(1)
assert(env.PlayerFrame.writes == writesBefore, 'Stable quantized opacity repeatedly writes the same alpha')
assert(env.PlayerFrame.alphaReads - readsBefore <= 13, 'Stable hover scan rereads alpha after making no change')
env.PlayerFrame:SetAlpha(.8); Step(.2)
assert(env.PlayerFrame.alpha == .32, 'Idle optimization missed a native alpha change')
feature:Disable(); assert(env.PlayerFrame.alpha == .8, 'Optimized hover lost current native-alpha restoration')
-- A hide deadline can land between two hover scans. It must still wake the
-- fade promptly, and an active fade must continue at render-frame cadence.
ns.DB.mouseoverFrameRules.player = { enabled = true, delay = .12, fadeIn = .1, fadeOut = .1 }
env.PlayerFrame.over = true; feature:Enable(); Step(.09, 120)
env.PlayerFrame.over = false; Step(.08, 120)
assert(env.PlayerFrame.alpha == .8, 'Short grace period ended too early')
updateCalls = 0; Step(.04, 120)
assert(env.PlayerFrame.alpha < .8 and env.PlayerFrame.alpha > 0 and updateCalls >= 2,
	'Grace expiry waited for the next scan or fade stopped running per frame')
Step(.2, 120); assert(env.PlayerFrame.alpha == 0)
feature:Disable(); assert(env.PlayerFrame.alpha == .8)
-- Hidden frames still get primed and policy changes, but do not need repeated
-- alpha maintenance. Native values changed while hidden must recover on show.
ns.DB.mouseoverFrameRules.player = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0, minimum = .4 }
env.PlayerFrame:Hide(); feature:Enable(); Step(.2)
alphaCalls = 0; Step(1, 120)
assert(alphaCalls == 0, 'Hidden, settled frames still enter the alpha handler')
env.PlayerFrame:SetAlpha(.5); env.PlayerFrame:Show(); Step(.1)
assert(env.PlayerFrame.alpha == .2, 'Visible recovery missed a native alpha change while hidden')
env.PlayerFrame:Hide(); env.PlayerFrame:SetAlpha(.6); feature:Disable()
assert(env.PlayerFrame.alpha == .6, 'Disable discarded an unscanned native alpha change')
env.PlayerFrame:Show(); ns.DB.mouseoverFrameRules.player.combat = true; combat = true
feature:Enable(); Step(.2)
alphaCalls = 0; Step(1, 120)
assert(alphaCalls == 0, 'Fully revealed frames still enter the alpha handler')
env.PlayerFrame:SetAlpha(.7); Step(.2); feature:Disable()
assert(env.PlayerFrame.alpha == .7, 'Revealed native opacity was overwritten on disable')
combat = false
-- A city can retain a complete hidden raid pool. Its 120 independent ready /
-- selection regions must not continue through alpha maintenance every scan.
ns.DB.mouseoverFrameRules = { raid = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0 } }
env.CompactRaidFrameContainer:Hide()
for index = 1, 40 do
	local member = Object(env.CompactRaidFrameContainer)
	member.selectionHighlight = Object(member); member.selectionHighlight.ignoreParentAlpha = true
	member.readyCheckIcon = Object(member); member.readyCheckIcon.Icon = Object(member.readyCheckIcon)
	member.readyCheckIcon.ignoreParentAlpha, member.readyCheckIcon.Icon.ignoreParentAlpha = true, true
	env['CompactRaidFrame' .. index] = member
end
feature:Enable(); Step(.2)
for index = 1, 40 do env['CompactRaidFrame' .. index].visibilityReads = 0 end
alphaCalls = 0; Step(1, 120)
assert(alphaCalls == 0, 'Hidden raid pool still repeatedly maintains its 120 indicator regions')
for index = 1, 40 do
	assert(env['CompactRaidFrame' .. index].visibilityReads == 0, 'Hidden raid children reread visibility despite a hidden known parent')
end
env.CompactRaidFrameContainer:Show(); env.CompactRaidFrame1.over = true; Step(.2)
assert(env.CompactRaidFrameContainer.alpha == 1 and env.CompactRaidFrame1.visibilityReads > 0,
	'Known-parent optimization failed to resume child hit tests when the raid container appeared')
feature:Disable(); env.CompactRaidFrameContainer:Show()
-- Diagnostics follow the user's actual mixed groups, not hardcoded frame
-- categories, and snapshot current rules only when a capture requests them.
ns.DB.mouseoverFrameRules = {}
ns.DB.mouseoverFrameGroups = { { enabled = true, members = { bar1 = true, chat = true, party = true }, delay = 0, fadeIn = 0, fadeOut = 0 } }
feature:Enable()
assert(#probeProviders == 1)
local probes = probeProviders[1]()
assert(#probes == 1 and probes[1].name:find('Group 1', 1, true))
for _, key in ipairs({ 'bar1', 'chat', 'party' }) do assert(probes[1].name:find(key, 1, true)) end
local calls, original = 0, probes[1].get()
probes[1].set(function(...) calls = calls + 1; original(...) end)
Step(.3); assert(calls > 0, 'Actual configured rule bypassed its diagnostic target')
for _ = 1, 10 do feature:Refresh() end
assert(#probeProviders == 1 and #probeProviders[1]() == 1, 'Rule rebuilds accumulated diagnostic registrations')
feature:Disable(); assert(#probeProviders[1]() == 0)
-- Forced visibility releases ownership instead of maintaining already-visible
-- frames. An instance transition must reacquire the same mixed group promptly.
kind = 'party'; ns.DB.mouseoverFrameGroups[1].always = { dungeon = true }
feature:Enable(); discoveryCalls, alphaCalls = 0, 0; Step(1)
assert(discoveryCalls == 0 and alphaCalls == 0, 'Always-shown mixed group still discovers or alpha-processes frames')
kind = 'none'; Step(.1)
assert(discoveryCalls > 0, 'Leaving always-show scope waited for slow discovery or never resumed')
feature:Disable()
local raidVisible = false
env.ShouldShowRaidFrames = function() return raidVisible end
ns.DB.mouseoverFrameGroups = {}
ns.DB.mouseoverFrameRules = { raid = { enabled = true, delay = 0, fadeIn = 0, fadeOut = 0 } }
feature:Enable(); discoveryCalls, alphaCalls = 0, 0; Step(1)
assert(discoveryCalls == 0 and alphaCalls == 0, 'Native out-of-scope raid still discovers or alpha-processes frames')
raidVisible = true; Step(.1)
assert(discoveryCalls > 0, 'Raid rule did not resume when native display eligibility changed')
feature:Disable()
-- Missing raid members must not park the other members of a linked group.
raidVisible = false; ns.DB.mouseoverFrameRules = {}
ns.DB.mouseoverFrameGroups = { { enabled = true, members = { bar1 = true, raid = true }, delay = 0, fadeIn = 0, fadeOut = 0 } }
env.MainActionBar.over = false; feature:Enable(); Step(.2)
assert(env.MainActionBar.alpha == 0 and env.CompactRaidFrameContainer.alpha == 1,
	'Out-of-scope raid parked the whole mixed group or retained its alpha ownership')
feature:Disable()
print('PASS hover runtime: linked/individual rules, combat/ready-check visibility, idle hit-test deduplication and quantized-alpha caching, pooling, secret isolation and restoration')
