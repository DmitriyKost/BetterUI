local _, NS = ...
local Feature = {}
NS.Features.MouseoverFrames = Feature
local driver = CreateFrame("Frame")
local catalog = {
	{ "bar1", "Action bar 1", "MainActionBar" }, { "bar2", "Action bar 2", "MultiBarBottomLeft" },
	{ "bar3", "Action bar 3", "MultiBarBottomRight" }, { "bar4", "Action bar 4", "MultiBarRight" },
	{ "bar5", "Action bar 5", "MultiBarLeft" }, { "bar6", "Action bar 6", "MultiBar5" },
	{ "bar7", "Action bar 7", "MultiBar6" }, { "bar8", "Action bar 8", "MultiBar7" },
	{ "stance", "Stance / shapeshift bar", "StanceBar" }, { "petbar", "Pet action bar", "PetActionBar" },
	{ "minimap", "Minimap", "MinimapCluster" }, { "bags", "Bags", "BagsBar" },
	{ "micro", "Micro menu", "MicroMenu" }, { "tracking", "XP / reputation bars", "StatusTrackingBarManager" },
	{ "objectives", "Objective Tracker", "ObjectiveTrackerFrame" },
	{ "buffs", "Player buffs", "BuffFrame" }, { "debuffs", "Player debuffs", "DebuffFrame" },
	{ "chat", "Chat windows" }, { "meters", "Damage Meter windows" },
	{ "generalUtility", "General Utility" },
	{ "groupManager", "Party / raid control panel" },
	{ "player", "Player frame", "PlayerFrame" }, { "target", "Target frame", "TargetFrame" },
	{ "focus", "Focus frame", "FocusFrame" }, { "pet", "Pet frame", "PetFrame" },
	{ "targettarget", "Target of target" }, { "focustarget", "Target of focus" },
	{ "party", "Party frames (regular and compact)" }, { "raid", "Raid frames" },
	{ "boss", "Boss frames" }, { "arenaUnits", "Arena unit frames" },
}
local instances = { { "world", "Open world" }, { "dungeon", "Dungeons / M+" }, { "raid", "Raids" },
	{ "scenario", "Delves / scenarios" }, { "arena", "Arenas" }, { "pvp", "Battlegrounds" } }
local rules, tracked, wanted = {}, {}, {}
local clock, elapsed, discovery = 0, 0, 0
local fading, nextTransition
local hiddenMinimap, lastMinimapOpacity
local effectHooks = setmetatable({}, { __mode = "k" })
local inheritedHighlights = setmetatable({}, { __mode = "k" })
local effectOwners = setmetatable({}, { __mode = "k" })
local readyState, readyJustStarted, readyResultsUntil, watchingReady
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Accessible(frame) return Public(frame) and not (frame.IsForbidden and frame:IsForbidden()) end
local function Number(value, default, low, high)
	return type(value) == "number" and value == value and math.min(high, math.max(low, value)) or default
end
local function ReadyCheckReveal()
	if readyState ~= "finished" and GetReadyCheckTimeLeft then
		local left = Public(GetReadyCheckTimeLeft())
		if type(left) == "number" then
			if left > 0 then readyState, readyJustStarted = "active", nil; return true end
			if readyJustStarted then readyJustStarted = nil; return true end
			if readyState == "active" then
				readyState = "finished"
				readyResultsUntil = clock + Number(Public(_G.CUF_READY_CHECK_DECAY_TIME), 11, 0, 30)
			end
		end
	end
	return readyState == "active" or readyResultsUntil and clock < readyResultsUntil or false
end
local function WatchReadyChecks(wanted)
	watchingReady = wanted
	for _, event in ipairs({ "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED" }) do
		if wanted then driver:RegisterEvent(event) else driver:UnregisterEvent(event) end
	end
	if not wanted then readyState, readyJustStarted, readyResultsUntil = nil, nil, nil end
end
local expandedCatalog, catalogSignature
function Feature:GetCatalog()
	local utility = NS.Features.CustomUtility
	local keys = utility and utility.GetGroupKeys and utility:GetGroupKeys() or {}
	local signature = table.concat(keys, ":")
	if not expandedCatalog or signature ~= catalogSignature then
		expandedCatalog, catalogSignature = {}, signature
		for _, entry in ipairs(catalog) do expandedCatalog[#expandedCatalog + 1] = entry end
		for index, key in ipairs(keys) do expandedCatalog[#expandedCatalog + 1] = { "utility:" .. key, "Custom Utility: Group " .. index } end
	end
	return expandedCatalog
end
function Feature:GetInstances() return instances end
function Feature:GetConfig()
	local db = NS.DB or BetterUIDB
	if type(db.mouseoverFrameRules) ~= "table" then db.mouseoverFrameRules = {} end
	if type(db.mouseoverFrameGroups) ~= "table" then db.mouseoverFrameGroups = {} end
	return db.mouseoverFrameRules, db.mouseoverFrameGroups
end
function Feature:FindGroup(key)
	local _, groups = self:GetConfig()
	for index, group in ipairs(groups) do
		if type(group) == "table" and type(group.members) == "table" and group.members[key] then return index end
	end
end
local function Context()
	local _, kind = GetInstanceInfo()
	kind = Public(kind)
	if kind == "none" then return "world" end
	if kind == "party" then return "dungeon" end
	return kind
end
local function ChatAlpha(value)
	local chat = NS.Features.ChatStyle
	if chat and chat.SetHoverOpacity then chat:SetHoverOpacity(value) end
end
local function Restore(frame, state)
	if Accessible(frame) then
		state.setting = true
		if state.inherited then frame:SetIgnoreParentAlpha(state.ignoreParentAlpha)
		else
			local current = Public(frame:GetAlpha())
			if type(current) == "number" and state.applied ~= nil and current ~= state.applied then state.nativeAlpha = current end
			if state.opacity ~= 1 then frame:SetAlpha(state.nativeAlpha) end
		end
		state.setting = nil
	end
end
local function ObserveEffect(region)
	if effectHooks[region] then return end
	effectHooks[region] = true
	local function Enforce()
		local state = tracked[region]
		if not Feature._enabled or not state or state.setting or not Accessible(region) then return end
		local alpha = Public(region:GetAlpha())
		if type(alpha) == "number" then state.nativeAlpha = alpha end
		state.setting = true; region:SetAlpha(state.opacity * state.nativeAlpha); state.setting = nil
		state.applied = Public(region:GetAlpha())
	end
	-- Compact selection colors restore alpha even while their parent stays
	-- faded. Observe only these known alpha-independent presentation regions.
	for _, method in ipairs({ "SetAlpha", "SetAlphaFromBoolean", "SetVertexColor", "SetVertexColorFromBoolean" }) do
		if region[method] then hooksecurefunc(region, method, Enforce) end
	end
end
local function CanToggleMap(frame)
	return not (InCombatLockdown() and frame.IsProtected and Public(frame:IsProtected()) ~= false)
end
local function RestoreMinimap()
	if not hiddenMinimap then return end
	if not Accessible(hiddenMinimap) then hiddenMinimap = nil; driver:UnregisterEvent("PLAYER_REGEN_ENABLED"); return end
	if not CanToggleMap(hiddenMinimap) then driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	hiddenMinimap:Show(); hiddenMinimap = nil
	driver:UnregisterEvent("PLAYER_REGEN_ENABLED")
end
local function MinimapOpacity(opacity)
	local map = _G.Minimap
	if hiddenMinimap and (hiddenMinimap ~= map or opacity ~= 0) then RestoreMinimap() end
	-- Native minimap blips ignore alpha (even Minimap's own alpha). Only stop
	-- the unprotected map renderer once the cluster has fully faded. Its
	-- containing frame remains shown/hit-testable so hover can reveal it.
	if opacity == 0 and Accessible(map) and CanToggleMap(map) and Public(map:IsShown()) == true then
		map:Hide(); hiddenMinimap = map
	end
end
local function RestoreAll()
	for frame, state in pairs(tracked) do Restore(frame, state); tracked[frame] = nil end
	RestoreMinimap(); lastMinimapOpacity = nil
	ChatAlpha(1)
end
local function AddRoot(frames, frame, parents)
	if not Accessible(frame) then return end
	for _, parent in ipairs(frames) do
		if frame == parent then return end
		if frame.IsDescendantOf and Public(frame:IsDescendantOf(parent)) == true then parents[frame] = parent; return end
	end
	for index = #frames, 1, -1 do
		local child = frames[index]
		if child.IsDescendantOf and Public(child:IsDescendantOf(frame)) == true then
			parents[child] = frame; table.remove(frames, index)
		end
	end
	frames[#frames + 1] = frame
end
local function Resolve(key, frames, hits, effects, parents)
	local function Add(list, frame) AddRoot(list, frame, parents) end
	local function Hit(frame)
		if not Accessible(frame) then return end
		for _, existing in ipairs(hits) do if existing == frame then return end end
		hits[#hits + 1] = frame
		if not parents[frame] then
			for _, parent in ipairs(frames) do
				if frame == parent then break end
				if frame.IsDescendantOf and Public(frame:IsDescendantOf(parent)) == true then parents[frame] = parent; break end
			end
		end
	end
	local function Effect(region, highlight, owner)
		if not Accessible(region) then return end
		effectOwners[region] = owner
		if highlight and region.SetIgnoreParentAlpha then
			inheritedHighlights[region] = true
			if not effectHooks[region] then
				effectHooks[region] = true
				hooksecurefunc(region, "SetIgnoreParentAlpha", function(_, ignore)
					local state = tracked[region]
					if not Feature._enabled or not state or state.setting or not Accessible(region) then return end
					ignore = Public(ignore)
					if type(ignore) == "boolean" then state.ignoreParentAlpha = ignore end
					if state.opacity < 1 then state.setting = true; region:SetIgnoreParentAlpha(false); state.setting = nil end
				end)
			end
		else ObserveEffect(region) end
		for _, existing in ipairs(effects) do if existing == region then return end end
		effects[#effects + 1] = region
	end
	local function Unit(frame)
		if not Accessible(frame) then return end
		Add(frames, frame); Hit(frame)
		-- Attached casts/target-of-target can extend outside the native root's
		-- rectangle. Keep those areas hoverable without double-applying alpha.
		local cast = frame.spellbar
		if Accessible(cast) then Add(frames, cast); Hit(cast) end
		Hit(frame.totFrame)
		-- These native compact-frame elements deliberately ignore parent alpha.
		-- No traversal of possibly forbidden buffs/debuffs tables is needed.
		Effect(frame.selectionHighlight, true, frame)
		local ready = frame.readyCheckIcon
		Effect(ready, nil, frame); if Accessible(ready) then Effect(ready.Icon, nil, frame) end
	end
	local utilityKey = key:match("^utility:(.+)$")
	if key == "groupManager" then
		local manager = _G.CompactRaidFrameManager
		if Accessible(manager) then
			Add(frames, manager)
			-- The collapsed root is mostly offscreen. Its tab extends beyond
			-- those bounds, so include it for hit-testing without double-fading.
			Hit(manager.toggleButtonForward); Hit(manager.toggleButtonBack)
			Hit(manager.displayFrame); Hit(manager.BottomButtons)
		end
	elseif key == "party" then
		Add(frames, _G.PartyFrame); Add(frames, _G.CompactPartyFrame)
		for index = 1, 5 do
			Unit(_G["PartyMemberFrame" .. index])
			Unit(_G["CompactPartyFrameMember" .. index]); Unit(_G["CompactPartyFramePet" .. index])
		end
		local party = _G.PartyFrame
		local pool = Accessible(party) and party.PartyMemberFramePool
		if pool and pool.EnumerateActive then for frame in pool:EnumerateActive() do Unit(frame) end end
	elseif key == "raid" then
		Add(frames, _G.CompactRaidFrameContainer)
		local function Members(parent)
			if not Accessible(parent) or not parent.GetChildren then return end
			-- Native frame indices grow across layouts/reservations and are not
			-- bounded by the raid's 40 members. Inspect direct container/group
			-- children only, never aura tables or arbitrary descendants.
			for _, child in ipairs({ parent:GetChildren() }) do
				if Accessible(child) and (Accessible(child.selectionHighlight) or Accessible(child.readyCheckIcon)) then Unit(child) end
			end
		end
		Members(_G.CompactRaidFrameContainer)
		for group = 1, 8 do
			local groupFrame = _G["CompactRaidGroup" .. group]
			Add(frames, groupFrame); Members(groupFrame)
			for index = 1, 5 do Unit(_G["CompactRaidGroup" .. group .. "Member" .. index]) end
		end
		for index = 1, 40 do Unit(_G["CompactRaidFrame" .. index]) end
	elseif key == "boss" then
		for index = 1, MAX_BOSS_FRAMES or 5 do Unit(_G["Boss" .. index .. "TargetFrame"]) end
	elseif key == "arenaUnits" then
		for index = 1, 5 do
			Unit(_G["ArenaEnemyFrame" .. index]); Unit(_G["CompactArenaFrameMember" .. index]); Unit(_G["CompactArenaFramePet" .. index])
		end
	elseif key == "targettarget" or key == "focustarget" then
		local owner = key == "targettarget" and _G.TargetFrame or _G.FocusFrame
		if Accessible(owner) then Unit(owner.totFrame) end
	elseif key == "player" or key == "target" or key == "focus" or key == "pet" then
		for _, entry in ipairs(catalog) do if entry[1] == key then Unit(_G[entry[3]]); break end end
	elseif utilityKey then
		local utility = NS.Features.CustomUtility
		if utility and utility._enabled and utility:HasGroup(utilityKey) then
			local group = utility.groups and utility.groups[utilityKey]
			if group then Add(frames, group.host) end
		end
	elseif key == "generalUtility" then
		local utility = NS.Features.GeneralUtility
		if utility and utility.GetHoverFrame then Add(frames, utility:GetHoverFrame()) end
	elseif key == "chat" then
		local seen = {}
		local function Chat(frame)
			if not Accessible(frame) or seen[frame] then return end
			seen[frame] = true; Add(frames, frame)
			local name = Public(frame:GetName())
			if type(name) == "string" then
				Add(frames, _G[name .. "ButtonFrame"])
				Add(frames, _G[name .. "Tab"]); Add(frames, _G[name .. "EditBox"])
			end
		end
		for index = 1, NUM_CHAT_WINDOWS or 10 do Chat(_G["ChatFrame" .. index]) end
		-- ChatStyle already tracks temporary/reused windows outside that range.
		local style = NS.Features.ChatStyle
		if style and style.ForEachHoverFrame then style:ForEachHoverFrame(Chat) end
		for _, name in ipairs({ "QuickJoinToastButton", "ChatFrameMenuButton", "FriendsMicroButton" }) do Add(frames, _G[name]) end
	elseif key == "meters" then
		local owner = _G.DamageMeter
		if Accessible(owner) and owner.ForEachSessionWindow then
			owner:ForEachSessionWindow(function(frame)
				Add(frames, frame)
				if Accessible(frame) and frame.GetSourceWindow then Add(frames, frame:GetSourceWindow()) end
			end)
		end
	else
		for _, entry in ipairs(catalog) do if entry[1] == key then Add(frames, _G[entry[3]]); return end end
	end
end
local function ForceReveal()
	if Feature.editor and Public(Feature.editor:IsShown()) == true then return true end
	if NS.IsSettingsOpen and NS.IsSettingsOpen() then return true end
	local edit = _G.EditModeManagerFrame
	if Accessible(edit) and edit.IsEditModeActive and Public(edit:IsEditModeActive()) == true then return true end
	for _, name in ipairs({ "QuickKeybindFrame", "PlayerSpellsFrame", "SpellBookFrame" }) do
		local frame = _G[name]
		if Accessible(frame) and Public(frame:IsShown()) == true then return true end
	end
end
local function ApplyAlpha(frame, opacity)
	if inheritedHighlights[frame] then
		local state = tracked[frame]
		if not state then
			local ignore = frame.IsIgnoringParentAlpha and Public(frame:IsIgnoringParentAlpha())
			state = { inherited = true, ignoreParentAlpha = type(ignore) ~= "boolean" or ignore }; tracked[frame] = state
		end
		-- Let the renderer compose native (possibly private/animated) alpha
		-- with the parent fade. Color/Show updates cannot bypass this rule.
		state.opacity = opacity
		local desired = state.ignoreParentAlpha; if opacity < 1 then desired = false end
		local current = frame.IsIgnoringParentAlpha and Public(frame:IsIgnoringParentAlpha())
		if current ~= desired then state.setting = true; frame:SetIgnoreParentAlpha(desired); state.setting = nil end
		return
	end
	local alpha = Public(frame:GetAlpha())
	if type(alpha) ~= "number" then
		if tracked[frame] then Restore(frame, tracked[frame]); tracked[frame] = nil end
		return
	end
	local state = tracked[frame]
	if state and state.opacity == opacity and state.applied == alpha then return end
	if not state then state = { nativeAlpha = alpha }; tracked[frame] = state
	elseif state.applied ~= nil and alpha ~= state.applied then state.nativeAlpha = alpha end
	local desired = opacity * state.nativeAlpha
	state.opacity = opacity
	if alpha ~= desired then
		state.setting = true; frame:SetAlpha(desired); state.setting = nil
		alpha = Public(frame:GetAlpha())
	end
	-- Record actual stored C alpha, not requested alpha: native quantization
	-- must never be mistaken for an external baseline change (Forever fix).
	state.applied = alpha
end
local function Visibility(rule, frame)
	local visible = rule.visible[frame]
	if visible ~= nil then return visible end
	local parent = rule.parents[frame]
	if parent and Visibility(rule, parent) == false then visible = false
	else visible = Accessible(frame) and Public(frame:IsVisible()) end
	rule.visible[frame] = visible
	return visible
end
local function ApplyRuleAlpha(rule, frame)
	local state = tracked[frame]
	local maintained = state and state.opacity == rule.opacity
		and (rule.opacity == 1 or state.inherited or rule.visible[effectOwners[frame] or frame] == false)
	-- Prime hidden states/indicators once and on policy changes. Hooks maintain
	-- inherited highlights; visibility scans resume reads when units reappear.
	if not maintained and Accessible(frame) then ApplyAlpha(frame, rule.opacity) end
end
local function UpdateRule(rule, scan, dt, discover, reveal, context, inCombat, readyCheck)
	if scan then
		local always = reveal or rule.groupFrames and readyCheck or rule.combat and inCombat or context and rule.always[context] == true
		local raidVisible = not (rule.raid and not always and ShouldShowRaidFrames and Public(ShouldShowRaidFrames()) == false)
		if always or (rule.raid and #rule.keys == 1 and not raidVisible) then
			-- Do not impose any alpha while forced visible or out of scope.
			-- Omitting these regions from wanted restores them once below.
			rule.bypassed, rule.opacity, rule.hovered = true, 1, always
			rule.untilTime = clock + rule.delay
			return
		end
		if rule.bypassed or rule.raid and rule.raidVisible ~= raidVisible then discover = true end
		rule.bypassed, rule.raidVisible = nil, raidVisible
		if discover then
			wipe(rule.frames); wipe(rule.hits); wipe(rule.effects); wipe(rule.parents)
			for _, key in ipairs(rule.keys) do
				if key ~= "raid" or raidVisible then Resolve(key, rule.frames, rule.hits, rule.effects, rule.parents) end
			end
		end
		local hovered = always
		wipe(rule.checked); wipe(rule.visible)
		for _, frame in ipairs(rule.frames) do
			wanted[frame] = true; rule.checked[frame] = true
			if not hovered then
				local visible = Visibility(rule, frame)
				if visible == true then
					local over = frame.IsMouseOver and frame:IsMouseOver()
					if Public(over) == nil or over == true then hovered = true end
					if rule.chat and frame.HasFocus and Public(frame:HasFocus()) ~= false then hovered = true end
				end
			end
		end
		for _, frame in ipairs(rule.hits) do
			if not hovered and not rule.checked[frame] then
				local visible = Visibility(rule, frame)
				if visible == true then
					local over = frame.IsMouseOver and frame:IsMouseOver()
					if Public(over) == nil or over == true then hovered = true end
				end
			end
		end
		for _, region in ipairs(rule.effects) do wanted[region] = true end
		rule.hovered = hovered
		if hovered then rule.untilTime = clock + rule.delay end
		if always then rule.opacity = 1 end
	end
	if rule.bypassed then return end
	local target = (rule.hovered or clock < rule.untilTime) and 1 or rule.minimum
	local previous, fadeTime = rule.opacity, dt
	if target < previous then fadeTime = math.min(dt, math.max(0, clock - rule.untilTime)) end
	local duration = target > previous and rule.fadeIn or rule.fadeOut
	if duration == 0 then rule.opacity = target
	elseif target > previous then rule.opacity = math.min(target, previous + fadeTime / duration)
	else rule.opacity = math.max(target, previous - fadeTime / duration) end
	if rule.opacity ~= target then fading = true end
	if not rule.hovered and rule.minimum < 1 and clock < rule.untilTime
		and (not nextTransition or rule.untilTime < nextTransition) then nextTransition = rule.untilTime end
	if scan or previous ~= rule.opacity then
		for _, frame in ipairs(rule.frames) do ApplyRuleAlpha(rule, frame) end
		for _, region in ipairs(rule.effects) do ApplyRuleAlpha(rule, region) end
	end
end
local function Update(scan, dt, discover)
	fading, nextTransition = false, nil
	local reveal, context, inCombat, readyCheck
	if scan then
		wipe(wanted); reveal, context, inCombat = ForceReveal(), Context(), InCombatLockdown()
		readyCheck = watchingReady and ReadyCheckReveal()
	end
	local chatOpacity, minimapOpacity = 1, nil
	for _, rule in ipairs(rules) do
		rule.run(rule, scan, dt, discover, reveal, context, inCombat, readyCheck)
		if rule.chat then chatOpacity = rule.opacity end
		if rule.minimap then minimapOpacity = rule.opacity end
	end
	ChatAlpha(chatOpacity)
	if scan or minimapOpacity ~= lastMinimapOpacity then MinimapOpacity(minimapOpacity); lastMinimapOpacity = minimapOpacity end
	if scan then
		for frame, state in pairs(tracked) do if not wanted[frame] then Restore(frame, state); tracked[frame] = nil end end
	end
end
function Feature:Refresh()
	if not self._enabled then return end
	RestoreAll(); wipe(rules)
	local singles, groups = self:GetConfig()
	local used = {}
	local function Valid(key)
		if type(key) ~= "string" then return false end
		if key == "utility:left" or key == "utility:right" or key:match("^utility:group%d+$") then return true end
		for _, entry in ipairs(catalog) do if entry[1] == key then return true end end
	end
	local function Rule(config, keys, label)
		if type(config) ~= "table" or config.enabled ~= true or #keys == 0 then return end
		local rule = { keys = keys, run = UpdateRule, label = label, frames = {}, hits = {}, effects = {}, checked = {}, visible = {}, parents = {}, opacity = 1, untilTime = clock + 2.5,
			minimum = Number(config.minimum, 0, 0, 1), delay = Number(config.delay, 2.5, 0, 10),
			fadeIn = Number(config.fadeIn, .16, 0, 2), fadeOut = Number(config.fadeOut, .25, 0, 2),
			combat = config.combat == true,
			always = type(config.always) == "table" and config.always or {} }
		for _, key in ipairs(keys) do
			if key == "chat" then rule.chat = true end
			if key == "minimap" then rule.minimap = true end
			if key == "party" or key == "raid" then rule.groupFrames = true end
			if key == "raid" then rule.raid = true end
		end
		rule.untilTime = clock + rule.delay
		rules[#rules + 1] = rule
	end
	for index = 1, math.min(8, #groups) do
		local group, keys = groups[index], {}
		if type(group) == "table" and type(group.members) == "table" then
			for key, member in pairs(group.members) do
				if member and Valid(key) and not used[key] then used[key] = true; keys[#keys + 1] = key end
			end
			Rule(group, keys, "Group " .. index)
		end
	end
	-- Keep saved utility identities compiled even while absent from this spec.
	-- Discovery can then attach their later-created hosts without a reload.
	for key, config in pairs(singles) do if Valid(key) and not used[key] then Rule(config, { key }, "Ungrouped " .. key) end end
	elapsed, discovery = 0, 0
	local groupFrames = false; for _, rule in ipairs(rules) do if rule.groupFrames then groupFrames = true end end
	WatchReadyChecks(groupFrames)
	if #rules == 0 then driver:SetScript("OnUpdate", nil); return end
	Update(true, 0, true)
	driver:SetScript("OnUpdate", function(_, dt)
		clock, elapsed, discovery = clock + dt, elapsed + dt, discovery + dt
		local scan = elapsed >= .08
		local discover = scan and discovery >= .5
		if scan then elapsed = 0 end
		if discover then discovery = 0 end
		-- Only fades need full frame-rate work. Preserve an exact wakeup for
		-- grace expiry, while settled frames keep the existing hover scan rate.
		if scan or fading or nextTransition and clock >= nextTransition then Update(scan, dt, discover) end
	end)
end
function Feature:Enable() self._enabled = true; self:Refresh() end
if NS.RegisterPerformanceProbeProvider then
	NS.RegisterPerformanceProbeProvider(function()
		local probes = {}
		for _, rule in ipairs(rules) do
			local target = rule
			probes[#probes + 1] = { name = "Hover " .. target.label .. " [" .. table.concat(target.keys, ",") .. "]",
				get = function() return target.run end, set = function(fn) target.run = fn end }
		end
		return probes
	end)
end
if NS.RegisterPerformanceProbe then
	NS.RegisterPerformanceProbe("Hover update", function() return Update end, function(fn) Update = fn end)
	NS.RegisterPerformanceProbe("Hover discovery", function() return Resolve end, function(fn) Resolve = fn end)
	NS.RegisterPerformanceProbe("Hover alpha", function() return ApplyAlpha end, function(fn) ApplyAlpha = fn end)
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; driver:SetScript("OnUpdate", nil); RestoreAll(); wipe(rules)
	WatchReadyChecks(false)
end
driver:SetScript("OnEvent", function(_, event)
	if Feature._enabled and (event == "READY_CHECK" or event == "READY_CHECK_CONFIRM" or event == "READY_CHECK_FINISHED") then
		if event == "READY_CHECK" then readyState, readyJustStarted, readyResultsUntil = "active", true, nil
		elseif event == "READY_CHECK_FINISHED" then
			readyState, readyJustStarted = "finished", nil
			readyResultsUntil = clock + Number(Public(_G.CUF_READY_CHECK_DECAY_TIME), 11, 0, 30)
		end
		Update(true, 0, true)
		return
	end
	if not InCombatLockdown() then RestoreMinimap() end
end)
