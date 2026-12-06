local _, NS = ...
local Aura = {}
NS.CustomUtilityPotionAura = Aura
local states = setmetatable({}, { __mode = "k" })
local deferred = {}
local driver = CreateFrame("Frame")
-- Verified Midnight item effects/buffs; Liquid Luster's stack-bearing aura is
-- Lustrous Gleam, distinct from its parent potion driver.
local POTIONS = { [1236616] = true, [1236998] = true, [1236994] = true, [1238443] = true, [1295015] = true, [1295132] = true }
local GLEAM = 1295147
local stackFormatter, durationFormatter
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Selection(entry)
	if not entry then return end
	if entry.kind == "category" and entry.id == 4 then return "combat", POTIONS, { [GLEAM] = true } end
	if entry.kind ~= "item" or not C_Item or not C_Item.GetItemSpell then return end
	local _, spell = C_Item.GetItemSpell(entry.id)
	if Secret(spell) or not POTIONS[spell] then return end
	return spell, { [spell] = true }, spell == 1295132 and { [GLEAM] = true } or {}
end
local function Initialize(button, stacks)
	button:SetAllPoints(); button:EnableMouse(false)
	-- Fully opaque base covers the live item cooldown/count underneath. No
	-- visibility inspection or aura-dependent Lua callbacks are necessary.
	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetColorTexture(0, 0, 0, 1)
	local icon = button:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints(button)
	local mask = button:CreateMaskTexture(); mask:SetAllPoints(button); mask:SetAtlas("UI-HUD-CoolDownManager-Mask")
	icon:AddMaskTexture(mask)
	local overlay = button:CreateTexture(nil, "OVERLAY"); overlay:SetAtlas("UI-HUD-CoolDownManager-IconOverlay")
	overlay:SetAllPoints(button)
	if NS.CooldownIconStyle then
		-- The parent duration sweep is raised to cross Gleam's artwork. Its
		-- border must also stay above that sweep when no Gleam slot is shown.
		NS.CooldownIconStyle:StyleOwned(button, icon, mask, overlay, 2, true, not stacks and 24 or nil)
	end
	-- Cover the underlying timer only inside the artwork. A full-button black
	-- backing adds the artwork inset to the normal border on all four sides.
	background:SetAllPoints(icon)
	if not (NS.CooldownIconStyle and NS.CooldownIconStyle:IsSelected()) then background:AddMaskTexture(mask) end
	local textLayer = CreateFrame("Frame", nil, button)
	textLayer:SetAllPoints(button); textLayer:EnableMouse(false)
	-- Gleam has NO duration. It supplies only artwork and native stacks;
	-- the parent potion's timer must render above its icon, below its counter.
	textLayer:SetFrameLevel(button:GetFrameLevel() + 14)
	local cooldown, duration
	if not stacks then
		-- Always constrain the radial widget, not just when square styling runs.
		-- Clip the sweep separately; duration/count text lives outside this clip.
		local sweepArea = CreateFrame("Frame", nil, button)
		sweepArea:SetAllPoints(icon); sweepArea:SetClipsChildren(true); sweepArea:EnableMouse(false)
		-- Potion button is root+1; Gleam icon is root+20 and its border root+24.
		-- Put the parent's sweep at root+22, above Gleam art but below its border.
		sweepArea:SetFrameLevel(button:GetFrameLevel() + 20)
		cooldown = CreateFrame("Cooldown", nil, sweepArea)
		cooldown:SetAllPoints(sweepArea); cooldown:SetReverse(false)
		cooldown:SetDrawEdge(false); cooldown:SetDrawBling(false); cooldown:SetDrawSwipe(true)
		cooldown:SetSwipeTexture("Interface\\HUD\\UI-HUD-CoolDownManager-Icon-Swipe")
		cooldown:SetSwipeColor(1, .82, .15, .55) -- Match active Bloodlust.
		cooldown:SetHideCountdownNumbers(true)
		-- Countdown uses the separate native duration-text renderer below.
		if NS.CooldownIconStyle then NS.CooldownIconStyle:StyleCooldown(cooldown, sweepArea, false, true, 8) end
		cooldown:ClearAllPoints(); cooldown:SetAllPoints(sweepArea)
		textLayer:SetFrameLevel(cooldown:GetFrameLevel() + 10)
		duration = textLayer:CreateFontString(nil, "OVERLAY", "GameFontHighlightOutline")
		duration:SetPoint("CENTER", button, "CENTER", 0, 0)
		duration:SetTextColor(1, 1, 1, 1); duration:SetShadowOffset(0, 0)
		if not durationFormatter then
			durationFormatter = C_StringUtil.CreateNumericRuleFormatter()
			durationFormatter:AddBreakpoint({ threshold = 0, step = 1,
				rounding = Enum.NumericRuleFormatRounding.Up, format = "%d" })
		end
	end
	local count
	if stacks then
		count = textLayer:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
		count:SetTextColor(1, 1, 1, 1); count:SetShadowOffset(0, 0)
		if not stackFormatter then
			stackFormatter = C_StringUtil.CreateNumericRuleFormatter()
			stackFormatter:AddBreakpoint({ threshold = 0, format = "" })
			stackFormatter:AddBreakpoint({ threshold = 1, format = "%d" })
		end
	end
	-- All region setup precedes transfer to the native renderer. Never retain
	-- or touch the exported regions on resizing, refresh, disable or pooling.
	button:SetIcon(icon)
	if cooldown then button:SetDurationCooldown(cooldown) end
	if duration then button:SetDurationText(duration, { textFormatter = durationFormatter }) end
	if count then button:SetApplicationCount(count, { formatter = stackFormatter }) end
end
function Aura:Stop(slot)
	local state = states[slot]; if not state then return end
	state.root:SetAlpha(0)
	if InCombatLockdown() then
		deferred[state] = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	else state.container:SetEnabled(false); state.enabled = false; deferred[state] = nil end
end
function Aura:Apply(slot)
	if InCombatLockdown() then return end
	local key, potions, gleam = Selection(slot.entry)
	if not key then self:Stop(slot); return end
	local state = states[slot]
	if not state then
		if not C_AddOns or not C_AddOns.IsAddOnLoaded or not C_AddOns.LoadAddOn then return end
		local _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer")
		if Secret(loaded) then return end
		if not loaded then C_AddOns.LoadAddOn("Blizzard_AuraContainer"); _, loaded = C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") end
		if Secret(loaded) or not loaded then return end
		local root = CreateFrame("Frame", nil, slot.frame); root:SetAllPoints(slot.frame); root:EnableMouse(false)
		-- Square mode raises the underlying cooldown's text by forty levels.
		-- Cover that foreground text as well as its icon/swipe and item count.
		root:SetFrameLevel(slot.frame:GetFrameLevel() + 100)
		local container = CreateFrame("AuraContainer", nil, root, "CustomAuraContainerTemplate")
		container:SetAllPoints(root)
		container:AddAuraSlot("potion", "HELPFUL", { candidateFilters = { includeSpellIDs = potions },
			initializeFrame = function(button) button:SetFrameLevel(root:GetFrameLevel() + 1); Initialize(button, false) end })
		container:AddAuraSlot("gleam", "HELPFUL", { candidateFilters = { includeSpellIDs = gleam },
			initializeFrame = function(button) button:SetFrameLevel(root:GetFrameLevel() + 20); Initialize(button, true) end })
		container:SetUnit("player")
		state = { root = root, container = container, key = key }; states[slot] = state
	elseif state.key ~= key then
		state.container:SetEnabled(false)
		state.enabled = false
		state.container:SetAuraSlotCandidateFilters("potion", { includeSpellIDs = potions })
		state.container:SetAuraSlotCandidateFilters("gleam", { includeSpellIDs = gleam })
		state.key = key
	end
	deferred[state] = nil
	if not state.enabled then state.container:SetEnabled(true); state.enabled = true end
	state.root:SetAlpha(1); state.root:Show()
end
driver:SetScript("OnEvent", function()
	if InCombatLockdown() then return end
	for state in pairs(deferred) do state.container:SetEnabled(false); state.enabled = false; deferred[state] = nil end
	driver:UnregisterAllEvents()
end)
