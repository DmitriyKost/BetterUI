-- Presentation of public/predicted totals on native CDM icons. Does not query
-- auras or inspect native visibility to infer restricted bleed presence.
local _, NS = ...
local Feature = {}
NS.BleedCoverageIcons = Feature
local driver = CreateFrame("Frame")
local states = setmetatable({}, { __mode = "k" })
local hookedViewers = setmetatable({}, { __mode = "k" })
local hookedItems = setmetatable({}, { __mode = "k" })
local coverage, total, enabled, queued = {}, 0, false, false
local Scan, Queue
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Public(value) if not Secret(value) then return value end end
local function Accessible(frame) return Public(frame) and not (frame.IsForbidden and frame:IsForbidden()) end
local function Identify(item, state)
	local id = item.GetCooldownID and Public(item:GetCooldownID())
	local raw = item.GetBaseSpellID and item:GetBaseSpellID()
	local spell = Public(raw)
	if spell == 703 or spell == 1943 then return spell, id end
	local restricted = Secret(raw)
	local info = item.GetCooldownInfo and item:GetCooldownInfo()
	if Secret(info) then restricted = true
	elseif type(info) == "table" then
		for _, key in ipairs({ "spellID", "overrideSpellID", "linkedSpellID" }) do
			local value = info[key]
			if Secret(value) then restricted = true
			elseif value == 703 or value == 1943 then return value, id end
		end
	end
	if restricted and state and type(id) == "number" and id == state.id then return state.spell, id end
end
local function Position(state)
	if not state.active or not state.points or state.positioning or not Accessible(state.text) then return end
	state.positioning = true
	state.text:ClearAllPoints(); state.text:SetPoint("TOP", state.icon, "TOP", 0, -2)
	state.positioning = nil
end
local function Restore(state)
	if not state.active then return end
	state.active = false; state.layer:Hide()
	if state.points and Accessible(state.text) then
		state.text:ClearAllPoints()
		for _, point in ipairs(state.points) do state.text:SetPoint(unpack(point, 1, 5)) end
	end
	if state.color and Accessible(state.cooldown) then state.cooldown:SetSwipeColor(unpack(state.color)) end
end
local function Snapshot(text)
	if not Accessible(text) or not text.GetNumPoints then return end
	local count = Public(text:GetNumPoints())
	if type(count) ~= "number" or count < 0 or count > 8 then return end
	local points = {}
	for index = 1, count do
		local point = { text:GetPoint(index) }
		for field = 1, 5 do if Secret(point[field]) then return end end
		points[index] = point
	end
	return points
end
local function BindCountdown(state)
	local text = state.cooldown.GetCountdownFontString and state.cooldown:GetCountdownFontString()
	if not Accessible(text) or text == state.text then return end
	if state.points and Accessible(state.text) then
		state.positioning = true
		state.text:ClearAllPoints(); for _, point in ipairs(state.points) do state.text:SetPoint(unpack(point, 1, 5)) end
		state.positioning = nil
	end
	state.text, state.points = text, Snapshot(text)
	for _, method in ipairs({ "ClearAllPoints", "SetPoint", "SetAllPoints" }) do
		if text[method] then hooksecurefunc(text, method, function() if state.text == text then Position(state) end end) end
	end
end
local function PaintCoverage(state)
	local data = coverage[state.spell] or { count = 0 }
	if state.count == data.count and state.total == total then return end
	state.count, state.total = data.count, total
	state.label:SetText(data.count .. "/" .. total)
	if total > 0 and data.count == total then state.label:SetTextColor(.2, 1, .3, 1)
	else state.label:SetTextColor(1, .2, .15, 1) end
end
local function Attach(item, spell, id)
	local state = states[item]
	local icon, cooldown = item.Icon, item.Cooldown
	if not Accessible(icon) or not Accessible(cooldown) then return end
	if not state then
		if InCombatLockdown() then return end
		local level = Public(item:GetFrameLevel())
		if type(level) ~= "number" then return end
		local layer = CreateFrame("Frame", nil, item)
		layer:SetAllPoints(icon); layer:EnableMouse(false); layer:SetFrameLevel(level + 60)
		local label = NS.ReminderStyle.Text(layer, "GameFontHighlightOutline")
		label:SetPoint("BOTTOM", icon, "BOTTOM", 0, 2); label:SetJustifyH("CENTER")
		state = { icon = icon, cooldown = cooldown, layer = layer, label = label }
		states[item] = state
		hooksecurefunc(cooldown, "SetSwipeColor", function(_, red, green, blue, alpha)
			if not state.active or state.setting then return end
			if Secret(red) or Secret(green) or Secret(blue) or Secret(alpha) then state.color = nil; return end
			state.color = { red, green, blue, alpha }
			-- Native ordinary/recharge sweeps are black. Only the colored aura
			-- swipe is removed, retaining real Garrote cooldown presentation.
			if red ~= 0 or green ~= 0 or blue ~= 0 then
				state.setting = true; cooldown:SetSwipeColor(red, green, blue, 0); state.setting = nil
			end
		end)
	end
	BindCountdown(state)
	if not state.active then state.points = Snapshot(state.text) or state.points end
	state.active, state.spell, state.id = true, spell, id
	Position(state)
	if Accessible(state.text) and state.text.GetFont then
		local file, height, flags = state.text:GetFont()
		if not Secret(file) and not Secret(height) and not Secret(flags)
			and type(file) == "string" and type(height) == "number" and height > 0 then
			local size = height * .85
			if state.fontFile ~= file or state.fontSize ~= size or state.fontFlags ~= flags then
				-- Only the addon-owned numeric label changes. No native font or
				-- inherited FontObject is mutated; avoid SetTextHeight entirely.
				state.label:SetFont(file, size, flags or "")
				state.fontFile, state.fontSize, state.fontFlags = file, size, flags
			end
			local scale = state.text.GetScale and Public(state.text:GetScale())
			if type(scale) == "number" and scale > 0 then state.label:SetScale(scale) end
		end
	end
	-- Apply the current public native color immediately, rather than waiting
	-- for another aura refresh after enabling. Secret styles stay untouched.
	local color = item.cooldownSwipeColor
	if not Secret(color) and type(color) == "table" then
		local r, g, b, a = color.r, color.g, color.b, color.a
		if not Secret(r) and not Secret(g) and not Secret(b) and not Secret(a)
			and type(r) == "number" and type(g) == "number" and type(b) == "number" and type(a) == "number" then
			cooldown:SetSwipeColor(r, g, b, a)
		end
	end
	PaintCoverage(state)
	state.layer:Show()
end
Scan = function()
	if not enabled then return end
	local visited = {}
	for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer" }) do
		local viewer = _G[name]
		if Accessible(viewer) then
			if not hookedViewers[viewer] then
				hookedViewers[viewer] = true
				for _, method in ipairs({ "OnAcquireItemFrame", "RefreshData" }) do if viewer[method] then hooksecurefunc(viewer, method, Queue) end end
			end
			local pool = viewer.itemFramePool
			if pool and pool.EnumerateActive then
				for item in pool:EnumerateActive() do
					if Accessible(item) then
						if item.SetCooldownID and not hookedItems[item] then
							hookedItems[item] = true
							hooksecurefunc(item, "SetCooldownID", function()
								if not enabled then return end
								local state = states[item]
								if state and not Identify(item, state) then Restore(state) end
								Queue()
							end)
						end
						local spell, id = Identify(item, states[item])
						if spell then Attach(item, spell, id); visited[item] = true end
					end
				end
			end
		end
	end
	for item, state in pairs(states) do if not visited[item] then Restore(state) end end
end
Queue = function()
	if queued or not enabled then return end
	queued = true; C_Timer.After(0, function() queued = false; if enabled then Scan() end end)
end
function Feature:Update(data, engaged)
	local wasEnabled = enabled
	local same = enabled and total == engaged
	for _, spell in ipairs({ 703, 1943 }) do
		local old, current = coverage[spell], data[spell]
		if not old or not current or old.count ~= current.count or old.estimated ~= current.estimated then same = false end
	end
	if not enabled then
		for _, event in ipairs({ "ADDON_LOADED", "PLAYER_REGEN_ENABLED", "COOLDOWN_VIEWER_DATA_LOADED" }) do driver:RegisterEvent(event) end
	end
	coverage, total, enabled = data, engaged, true
	if not same then
		if not wasEnabled then Scan()
		else
			-- Counts change far more often than CDM structure. Repaint only our
			-- attached labels; native pool/data/identity events own discovery.
			for item, state in pairs(states) do
				if state.active and Accessible(item) then
					local spell, id = Identify(item, state)
					if spell == state.spell and id == state.id then PaintCoverage(state)
					else Restore(state); Queue() end
				end
			end
		end
	end
end
function Feature:Disable()
	enabled = false
	driver:UnregisterAllEvents()
	for _, state in pairs(states) do Restore(state) end
end
driver:SetScript("OnEvent", Queue)
