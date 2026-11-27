local _, NS = ...
local Feature = {}
NS.Features.TricksOfTheTrade = Feature
local driver = CreateFrame("Frame")
local states, viewers, hooked, identities = {}, {}, setmetatable({}, { __mode = "k" }), {}
local suppressed = setmetatable({}, { __mode = "k" })
local queued
local cooldownQueued
local SPELLS = { [57934] = true, [1224098] = true, [59628] = true }
local Scan, Queue
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Accessible(frame) return Public(frame) and not (frame.IsForbidden and frame:IsForbidden()) end
local function DB() return NS.DB or BetterUIDB or {} end
local function Enabled() return Feature._enabled and UnitClassBase("player") == "ROGUE" end
function Feature:ResolveCooldownSpellID(id)
	if not SPELLS[id] then return id end
	-- Select the equipped variant, not whichever ID happens to report an
	-- active timer. An inactive variant's short/category timer must not take
	-- priority over the actual ability cooldown after the aura ends.
	local known = C_SpellBook and C_SpellBook.IsSpellKnown and Public(C_SpellBook.IsSpellKnown(441403))
	if known == true then return 1224098 end
	if known == false then return 57934 end
	local override = C_Spell.GetOverrideSpell and Public(C_Spell.GetOverrideSpell(57934))
	if override == 57934 or override == 1224098 then return override end
	if id == 1224098 then return id end
	return 57934
end
local function ReadCooldown()
	local id = Feature:ResolveCooldownSpellID(57934)
	local info = C_Spell.GetSpellCooldown(id)
	local active, duration = false, nil
	-- A held cast can report a 0.001-second placeholder. The public flags,
	-- not that placeholder duration, establish whether a cooldown is running.
	if not Secret(info) and info and (Public(info.isEnabled) == false or Public(info.isActive) == false) then
		-- The held variant has no live ability cooldown.
	else
		duration = C_Spell.GetSpellCooldownDuration(id, true)
		if not Secret(duration) and duration then active = duration:IsActive() else duration = nil end
	end
	return { duration = duration, active = active,
		markerAlpha = not Secret(info) and info and Public(info.isActive) == true and 0 or 1 }
end
local function UpdateCooldown(state, snapshot)
	if not state.parent then return end
	snapshot = snapshot or ReadCooldown()
	if snapshot.duration then state.cooldown:SetCooldownFromDurationObject(snapshot.duration) else state.cooldown:Clear() end
	state.base:SetDesaturated(snapshot.active)
	state.base:SetAlpha(state.showBase and 1 or 0)
	state.marker:SetAlpha(snapshot.markerAlpha)
end
local function QueueCooldownRefresh()
	if cooldownQueued then return end
	cooldownQueued = true
	C_Timer.After(0, function()
		cooldownQueued = nil
		if not Enabled() then return end
		local snapshot
		for _, state in ipairs(states) do
			if state.parent then snapshot = snapshot or ReadCooldown(); UpdateCooldown(state, snapshot) end
		end
	end)
end
local function RestoreBase(state)
	for _, region in ipairs(state.muted or {}) do
		local saved = suppressed[region]
		if saved and saved.owner == state then
			saved.owner = nil
			if Accessible(region) then region:SetAlpha(saved.alpha) end
		end
	end
	state.muted = nil
end
local function SuppressBase(state, regions)
	local same = state.muted and #state.muted == #regions
	if same then
		for index, region in ipairs(regions) do
			if state.muted[index] ~= region then same = false; break end
		end
	end
	-- A refresh of the same presentation must not restore native art between
	-- passes. Setter observers already keep these regions suppressed.
	if same then return end
	RestoreBase(state)
	state.muted = {}
	for _, region in ipairs(regions) do
		if Accessible(region) and region.SetAlpha and region.GetAlpha then
			local saved = suppressed[region]
			if not saved then
				saved = {}; suppressed[region] = saved
				local function Enforce()
					if not saved.owner or saved.setting or not Accessible(region) then return end
					local alpha = Public(region:GetAlpha())
					if type(alpha) == "number" then saved.alpha = alpha end
					saved.setting = true; region:SetAlpha(0); saved.setting = nil
				end
				for _, method in ipairs({ "SetAlpha", "SetAlphaFromBoolean", "SetVertexColor" }) do
					if region[method] then hooksecurefunc(region, method, Enforce) end
				end
			end
			local alpha = Public(region:GetAlpha())
			saved.alpha = type(alpha) == "number" and alpha or 1
			saved.owner, saved.setting = state, true; region:SetAlpha(0); saved.setting = nil
			state.muted[#state.muted + 1] = region
		end
	end
end
local function WarningEnabled()
	local known = C_SpellBook and C_SpellBook.IsSpellKnown and Public(C_SpellBook.IsSpellKnown(441403))
	if known ~= true then return false end
	local _, kind = GetInstanceInfo(); kind = Public(kind)
	return kind == "party" and DB().tricksWarningDungeons ~= false
		or kind == "raid" and DB().tricksWarningRaids ~= false
		or kind == "arena" and DB().tricksWarningArenas == true
		or kind == "pvp" and DB().tricksWarningBattlegrounds == true
end
local function Initialize(button, level, armed)
	button:SetFrameLevel(level); button:SetAllPoints(); button:EnableMouse(false)
	local icon = button:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(button)
	local mask = button:CreateMaskTexture(); mask:SetAllPoints(button); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); icon:AddMaskTexture(mask)
	local backing = button:CreateTexture(nil, "BACKGROUND"); backing:SetAllPoints(icon); backing:SetColorTexture(0, 0, 0, 1)
	local overlay = button:CreateTexture(nil, "OVERLAY"); overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay"); overlay:SetAllPoints(button)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(button, icon, mask, overlay, 0, true) end
	if not (NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected()) then backing:AddMaskTexture(mask) end
	if armed then icon:SetDesaturated(true); icon:SetVertexColor(.35, .65, 1, 1) end
	local cooldown = CreateFrame("Cooldown", nil, button)
	cooldown:SetAllPoints(icon); cooldown:SetReverse(false); cooldown:SetDrawSwipe(true)
	cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"); cooldown:SetSwipeColor(1, .82, .15, .55)
	cooldown:SetCountdownFont("GameFontHighlightOutline"); cooldown:SetHideCountdownNumbers(false)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, icon, false, true) end
	if not armed then
		-- Text must stay above the separate gold swipe in rounded mode too.
		local text = cooldown:GetCountdownFontString()
		local layer = CreateFrame("Frame", nil, button); layer:SetAllPoints(button); layer:SetFrameLevel(level + 50); layer:EnableMouse(false)
		text:SetParent(layer); text:ClearAllPoints(); text:SetPoint("CENTER", button, "CENTER", 0, 0)
	end
	if armed then
		-- Waiting for the first damaging action is NOT active redirection.
		-- Blue remaining-duration sweep for the armed window; gold is reserved
		-- for actual redirection. Both phases keep their native centered timer.
		cooldown:SetSwipeColor(.35, .65, 1, .55)
	else
		-- Active artwork/countdown always renders here, without a swipe. A
		-- separate native container under an external gate supplies optional gold.
		cooldown:SetDrawSwipe(false)
	end
	-- Native Cooldown formatting handles both six seconds and So Tricky's hour.
	-- No timer math or access to exported text/regions after initialization.
	button:SetIcon(icon); button:SetDurationCooldown(cooldown)
end
local function Create(keepWarm)
	if InCombatLockdown() or not C_AddOns then return end
	local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer"); loaded = Public(loaded)
	if not loaded then C_AddOns.LoadAddOn("Blizzard_AuraContainer"); _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer"); loaded = Public(loaded) end
	if not loaded then return end
	local root = CreateFrame("Frame", nil, UIParent); root:SetSize(32, 32); root:EnableMouse(false); root:SetAlpha(0)
	local base = root:CreateTexture(nil, "BACKGROUND"); base:SetAllPoints(root)
	base:SetTexture(Public(C_Spell.GetSpellTexture(57934)) or 134400)
	local baseMask = root:CreateMaskTexture(); baseMask:SetAllPoints(root); baseMask:SetAtlas("UI-HUD-CoolDownManager-Mask"); base:AddMaskTexture(baseMask)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(root, base, baseMask, nil, 0, true) end
	local warning = CreateFrame("Frame", nil, root); warning:SetAllPoints(root); warning:EnableMouse(false)
	local icon = warning:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(warning)
	icon:SetTexture(Public(C_Spell.GetSpellTexture(57934)) or 134400)
	icon:SetDesaturated(true); icon:SetVertexColor(.65, .2, .2, 1); icon:SetAlpha(.45)
	local mask = warning:CreateMaskTexture(); mask:SetAllPoints(warning); mask:SetAtlas("UI-HUD-CoolDownManager-Mask"); icon:AddMaskTexture(mask)
	local overlay = warning:CreateTexture(nil, "OVERLAY"); overlay:SetAllPoints(warning); overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleOwned(warning, icon, mask, overlay, 0, true) end
	local marker = warning:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	marker:SetPoint("CENTER"); marker:SetText("!"); marker:SetTextColor(1, .15, .15, 1)
	local cooldown = CreateFrame("Cooldown", nil, root); cooldown:SetAllPoints(base); cooldown:SetFrameLevel(root:GetFrameLevel() + 2)
	cooldown:SetDrawSwipe(true); cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false)
	cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"); cooldown:SetSwipeColor(0, 0, 0, .7)
	cooldown:SetCountdownFont("GameFontHighlightOutline"); cooldown:SetHideCountdownNumbers(false)
	if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, base, false, true) end
	local container = CreateFrame("AuraContainer", nil, root, "CustomAuraContainerTemplate"); container:SetAllPoints(root)
	-- Armed and actively redirecting are separate auras. Active redirection wins
	-- if both are present; only effects sourced from this Rogue cover the warning.
	-- Live player snapshots: 57934 is armed without So Tricky, 1224098 with it.
	-- A single native slot accepts either variant, without talent-based guesses.
	for _, entry in ipairs({ { "armed", { [57934] = true, [1224098] = true }, 63 }, { "active", { [59628] = true }, 123 } }) do
		local level = root:GetFrameLevel() + entry[3]
		local armed = entry[1] == "armed"
		container:AddAuraSlot(entry[1], "HELPFUL", { candidateFilters = { includeSpellIDs = entry[2], isFromPlayerOrPlayerPet = true },
			initializeFrame = function(button) Initialize(button, level, armed) end })
	end
	container:SetUnit("player"); container:SetEnabled(true)
	-- This gate is OUTSIDE every renderer-owned button subtree. Only its native
	-- container's descendants transfer ownership. No native widget is retained.
	local goldGate = CreateFrame("Frame", nil, root); goldGate:SetAllPoints(root); goldGate:EnableMouse(false)
	goldGate:SetFrameLevel(root:GetFrameLevel() + 124); goldGate:SetAlpha(0)
	local goldContainer = CreateFrame("AuraContainer", nil, goldGate, "CustomAuraContainerTemplate"); goldContainer:SetAllPoints(goldGate)
	goldContainer:AddAuraSlot("gold", "HELPFUL", {
		candidateFilters = { includeSpellIDs = { [59628] = true }, isFromPlayerOrPlayerPet = true },
		initializeFrame = function(button)
			button:SetAllPoints(); button:EnableMouse(false)
			local cooldown = CreateFrame("Cooldown", nil, button)
			cooldown:SetAllPoints(button); cooldown:SetReverse(false); cooldown:SetDrawSwipe(true)
			cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false); cooldown:SetHideCountdownNumbers(true)
			cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe"); cooldown:SetSwipeColor(1, .82, .15, .55)
			if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, button, false, true) end
			button:SetDurationCooldown(cooldown)
		end,
	})
	goldContainer:SetUnit("player"); goldContainer:SetEnabled(true)
	local state = { root = root, container = container, warning = warning, marker = marker, base = base, cooldown = cooldown,
		goldGate = goldGate, goldContainer = goldContainer, enabled = true, keepWarm = keepWarm }
	states[#states + 1] = state; return state
end
local function Stop(state)
	if not state then return end
	RestoreBase(state)
	state.root:SetAlpha(0); state.parent, state.anchor = nil, nil
	if not InCombatLockdown() and state.enabled and (not state.keepWarm or not Feature._enabled) then
		state.container:SetEnabled(false); state.goldContainer:SetEnabled(false); state.enabled = false
	end
end
local function Attach(state, parent, anchor, cooldown, flash)
	if not state or not Accessible(parent) or not Accessible(anchor) then Stop(state); return end
	if state.parent ~= parent or state.anchor ~= anchor then
		if InCombatLockdown() and ((parent.IsProtected and Public(parent:IsProtected()) ~= false)
			or (state.root.IsProtected and Public(state.root:IsProtected()) ~= false)) then Stop(state); return end
		local level = Public(parent:GetFrameLevel())
		if type(level) ~= "number" then Stop(state); return end
		state.root:SetParent(parent); state.root:ClearAllPoints(); state.root:SetAllPoints(anchor)
		state.root:SetFrameLevel(level + 100)
		state.parent, state.anchor = parent, anchor
	end
	if not state.enabled then
		if InCombatLockdown() then return end
		state.container:SetEnabled(true); state.goldContainer:SetEnabled(true); state.enabled = true
	end
	local warning = WarningEnabled()
	state.goldGate:SetAlpha(1)
	-- The missing artwork must blend with the world, not an opaque backing or
	-- a second full-opacity native icon. This is location/talent gated only;
	-- native aura layers still decide whether armed/active artwork covers it.
	local regions = { anchor }
	if cooldown then regions[#regions + 1] = cooldown end
	if flash then regions[#regions + 1] = flash end
	SuppressBase(state, regions)
	state.showBase = not warning
	state.warning:SetAlpha(warning and 1 or 0); state.root:SetAlpha(1)
	UpdateCooldown(state)
end
local function Matches(item)
	if not Accessible(item) then return false end
	local id = item.GetCooldownID and Public(item:GetCooldownID())
	local raw = item.GetBaseSpellID and item:GetBaseSpellID()
	local spell = Public(raw)
	local restricted = Secret(raw)
	local matched = SPELLS[spell] == true
	local info = item.GetCooldownInfo and item:GetCooldownInfo()
	if Secret(info) then restricted = true
	elseif type(info) == "table" then
		for _, key in ipairs({ "spellID", "overrideSpellID", "linkedSpellID" }) do
			local value = info[key]
			if Secret(value) then restricted = true
			elseif SPELLS[value] then matched = true end
		end
	end
	if matched then if type(id) == "number" then identities[id] = true end; return true end
	if restricted then return type(id) == "number" and identities[id] == true end
	if type(id) == "number" then identities[id] = nil end
	return false
end
function Feature:ApplySlot(slot)
	if not Enabled() or not slot.entry or slot.entry.kind ~= "spell" or not SPELLS[slot.entry.id] then self:StopSlot(slot); return end
	local state = self.slotStates and self.slotStates[slot]
	if not state then
		state = Create(); if not state then return end
		self.slotStates = self.slotStates or setmetatable({}, { __mode = "k" }); self.slotStates[slot] = state
	end
	Attach(state, slot.frame, slot.icon or slot.frame, slot.cooldown)
end
function Feature:StopSlot(slot)
	if self.slotStates then Stop(self.slotStates[slot]) end
end
function Feature:PrintDiagnostics()
	local function Value(value)
		if Secret(value) then return "secret" end
		local kind = type(value)
		return (kind == "boolean" or kind == "number" or kind == "string") and tostring(value) or "unavailable"
	end
	local known = C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(441403)
	local override = C_Spell.GetOverrideSpell and C_Spell.GetOverrideSpell(57934)
	NS.Print("Tricks: So Tricky=" .. Value(known) .. ", override=" .. Value(override)
		.. ", selected cooldown=" .. Value(self:ResolveCooldownSpellID(57934)))
	for _, id in ipairs({ 57934, 1224098 }) do
		local info = C_Spell.GetSpellCooldown(id)
		if not Secret(info) and info then
			NS.Print(id .. ": enabled=" .. Value(info.isEnabled) .. ", active=" .. Value(info.isActive)
				.. ", duration=" .. Value(info.duration))
		end
	end
	-- Manual, out-of-combat snapshot only. Indexed/general aura APIs have a
	-- separate access restriction: don't query unless explicitly unrestricted.
	local blocked = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
	if InCombatLockdown() or Public(blocked) ~= false then
		NS.Print("Player aura snapshot skipped: combat or aura-access restriction."); return
	end
	local name = C_Spell.GetSpellName and Public(C_Spell.GetSpellName(57934))
	if type(name) ~= "string" or not C_UnitAuras or not C_UnitAuras.GetUnitAuras then
		NS.Print("Player aura snapshot unavailable."); return
	end
	local auras = C_UnitAuras.GetUnitAuras("player", "HELPFUL")
	if Secret(auras) or type(auras) ~= "table" then return end
	local matches = 0
	for _, aura in ipairs(auras) do
		if not Secret(aura) and type(aura) == "table" then
			local auraName, id = Public(aura.name), Public(aura.spellId)
			if auraName == name or SPELLS[id] then
				matches = matches + 1
				NS.Print("Player Tricks aura: id=" .. Value(aura.spellId) .. ", duration=" .. Value(aura.duration)
					.. ", own=" .. Value(aura.isFromPlayerOrPlayerPet))
			end
		end
	end
	if matches == 0 then NS.Print("No readable matching Tricks aura on player.") end
end
Scan = function()
	if not Enabled() then return end
	for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer" }) do
		local viewer = _G[name]
		local state = viewers[name]
		if not state and not InCombatLockdown() then state = Create(true); viewers[name] = state end
		local match
		if Accessible(viewer) then
			if viewer.OnAcquireItemFrame and not hooked[viewer] then
				hooked[viewer] = true; hooksecurefunc(viewer, "OnAcquireItemFrame", Queue)
			end
			local pool = viewer.itemFramePool
			if pool and pool.EnumerateActive then
				for item in pool:EnumerateActive() do
					if Matches(item) then match = item end
					if Accessible(item) and item.SetCooldownID and not hooked[item] then
						hooked[item] = true
						hooksecurefunc(item, "SetCooldownID", function()
							-- Native refreshes can set the same identity repeatedly while
							-- the armed aura remains. Only release on verified reuse.
							if state and state.parent == item and not Matches(item) then Stop(state) end
							Queue()
						end)
					end
				end
			end
		end
		if match then Attach(state, match, match.Icon, match.Cooldown, match.CooldownFlash) else Stop(state) end
	end
	local custom = NS.Features.CustomUtility
	if custom and custom.groups then
		for _, group in pairs(custom.groups) do
			for _, slot in ipairs(group.slots or {}) do
				if custom._enabled then Feature:ApplySlot(slot) else Feature:StopSlot(slot) end
			end
		end
	end
end
Queue = function()
	if not Enabled() or queued then return end
	queued = true; C_Timer.After(0, function() queued = nil; if Enabled() then Scan() end end)
end
function Feature:RefreshSettings() if DB().enableTricksOfTheTrade then self:Enable() else self:Disable() end end
if NS.RegisterPerformanceProbe then
	NS.RegisterPerformanceProbe("Tricks scan", function() return Scan end, function(fn) Scan = fn end)
	NS.RegisterPerformanceProbe("Tricks cooldown", function() return UpdateCooldown end, function(fn) UpdateCooldown = fn end)
end
function Feature:Enable()
	if UnitClassBase("player") ~= "ROGUE" then return end
	self._enabled = true
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ADDON_LOADED", "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED", "COOLDOWN_VIEWER_DATA_LOADED", "SPELL_UPDATE_COOLDOWN" }) do driver:RegisterEvent(event) end
	Queue()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; driver:UnregisterAllEvents()
	for _, state in ipairs(states) do Stop(state) end
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED") end
end
driver:SetScript("OnEvent", function(_, event)
	if not Feature._enabled then
		if not InCombatLockdown() then for _, state in ipairs(states) do Stop(state) end; driver:UnregisterAllEvents() end
	elseif event == "SPELL_UPDATE_COOLDOWN" then
		QueueCooldownRefresh()
	else Queue() end
end)
