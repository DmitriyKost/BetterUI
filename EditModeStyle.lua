local _, NS = ...
local Feature = {}
NS.EditModeStyle = Feature
local driver = CreateFrame("Frame")
local textures = setmetatable({}, { __mode = "k" })
local selections = setmetatable({}, { __mode = "k" })
local managers = setmetatable({}, { __mode = "k" })
local editing, opacity = false, 1
local pieces = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
	"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Accessible(value)
	return not Secret(value) and value and not (value.IsForbidden and value:IsForbidden())
end
local function Alpha(value)
	return not Secret(value) and type(value) == "number" and value == value and value >= 0 and value <= 1
end
local function SetAlpha(texture, state, value)
	state.setting = true; texture:SetAlpha(value); state.setting = nil
end
local function StyleTexture(texture)
	if not Accessible(texture) or not texture.GetAlpha or not texture.SetAlpha then return end
	local state = textures[texture]
	if not state then
		state = {}; textures[texture] = state
		hooksecurefunc(texture, "SetAlpha", function(_, value)
			if state.setting or not state.active then return end
			if not Alpha(value) then state.active = nil; return end
			state.alpha = value
			if editing and opacity < 1 and not InCombatLockdown() then SetAlpha(texture, state, value * opacity)
			else state.active = nil end
		end)
	end
	if not state.active then
		local value = texture:GetAlpha()
		if not Alpha(value) then return end
		state.alpha = value
	end
	state.active = true
	SetAlpha(texture, state, state.alpha * opacity)
end
local function StyleSelection(selection)
	if not editing or opacity == 1 or InCombatLockdown() or not Accessible(selection) then return end
	for _, key in ipairs(pieces) do
		StyleTexture(selection[key])
		if Accessible(selection.MouseOverHighlight) then StyleTexture(selection.MouseOverHighlight[key]) end
	end
	-- Observe state changes on actual instances, never mutate native mixins.
	if not selections[selection] then
		selections[selection] = true
		for _, method in ipairs({ "ShowHighlighted", "ShowSelected", "ShowEditInstructions" }) do
			if selection[method] then hooksecurefunc(selection, method, function() StyleSelection(selection) end) end
		end
	end
end
local function Discover()
	local manager = EditModeManagerFrame
	if not Accessible(manager) or not manager.GetRegisteredSystemFrame or not Enum or not Enum.EditModeSystem then return end
	if not managers[manager] and manager.RegisterSystemFrame then
		managers[manager] = true
		hooksecurefunc(manager, "RegisterSystemFrame", function(_, frame)
			if Accessible(frame) then StyleSelection(frame.Selection) end
		end)
	end
	-- Use the public lookup: the native registeredSystemFrames table may be
	-- protected. Include singleton systems, chat indices, and native enums.
	local indices = { [0] = true }
	for index = 1, NUM_CHAT_WINDOWS or 10 do indices[index] = true end
	for name, values in pairs(Enum) do
		if type(name) == "string" and name:match("^EditMode.*SystemIndices$") and type(values) == "table" then
			for _, index in pairs(values) do if type(index) == "number" then indices[index] = true end end
		end
	end
	for _, system in pairs(Enum.EditModeSystem) do
		local function Find(index)
			local frame = manager:GetRegisteredSystemFrame(system, index)
			if Accessible(frame) then StyleSelection(frame.Selection) end
		end
		Find(nil)
		for index in pairs(indices) do Find(index) end
	end
end
function Feature:RefreshSettings()
	if InCombatLockdown() then driver:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
	driver:UnregisterAllEvents()
	local value = tonumber((NS.DB or BetterUIDB or {}).editModeHighlightOpacity) or 100
	opacity = math.max(0, math.min(100, value)) / 100
	if editing and opacity < 1 then
		for selection in pairs(selections) do StyleSelection(selection) end
		Discover()
	else
		for texture, state in pairs(textures) do
			if state.active then
				state.active = nil
				if Accessible(texture) then SetAlpha(texture, state, state.alpha) end
			end
		end
	end
end
driver:SetScript("OnEvent", function() Feature:RefreshSettings() end)
if EventRegistry then
	EventRegistry:RegisterCallback("EditMode.Enter", function() editing = true; Feature:RefreshSettings() end, Feature)
	EventRegistry:RegisterCallback("EditMode.Exit", function() editing = false; Feature:RefreshSettings() end, Feature)
end
