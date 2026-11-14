local _, NS = ...
local Feature = {}
NS.Features.SquareCooldownIcons = Feature
NS.CooldownIconStyle = Feature
local driver = CreateFrame("Frame")
local borders = setmetatable({}, { __mode = "k" })
local artInsets = setmetatable({}, { __mode = "k" })
local ownedIcons = setmetatable({}, { __mode = "k" })
local glowEdges = setmetatable({}, { __mode = "k" })
local glowHalos = setmetatable({}, { __mode = "k" })
local hookedViewers = setmetatable({}, { __mode = "k" })
local hookedIcons = setmetatable({}, { __mode = "k" })
local hookedCounters = setmetatable({}, { __mode = "k" })
local countdownLayers = setmetatable({}, { __mode = "k" })
local hookedSwipes = setmetatable({}, { __mode = "k" })
local applying, queued, pending
-- Baseline for addon-owned artwork. Native icon grids also need their
-- deliberate negative layout padding compensated (see StyleNative).
local ART_INSET = 1.5
local BORDER_PIXELS = 4
local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }
local function Secret(value) return issecretvalue and issecretvalue(value) end
function Feature:IsSelected() return (NS.DB or BetterUIDB or {}).squareCooldownIcons == true end
local function Accessible(region)
	if Secret(region) then return false end
	return region and not (region.IsForbidden and region:IsForbidden())
end
local function Border(parent, inset)
	if (NS.DB or BetterUIDB or {}).squareCooldownIconBorders ~= true then return end
	local scale = parent.GetEffectiveScale and parent:GetEffectiveScale()
	if Secret(scale) or type(scale) ~= "number" or scale <= 0 then return end
	local pixel = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
	if Secret(pixel) or type(pixel) ~= "number" or pixel <= 0 then return end
	local thickness = BORDER_PIXELS * pixel / scale
	local state = borders[parent]
	if state then
		for side, texture in pairs(state.edges) do
			if side == "TOP" or side == "BOTTOM" then texture:SetHeight(thickness) else texture:SetWidth(thickness) end
		end
		return
	end
	local level = parent:GetFrameLevel()
	if Secret(level) or type(level) ~= "number" then return end
	local edge = CreateFrame("Frame", nil, parent)
	edge:EnableMouse(false)
	inset = inset or ART_INSET
	edge:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
	edge:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
	edge:SetFrameLevel(level + 4)
	local edges = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local texture = edge:CreateTexture(nil, "OVERLAY")
		edges[side] = texture
		texture:SetColorTexture(0, 0, 0, 1)
		if side == "TOP" or side == "BOTTOM" then
			texture:SetPoint(side .. "LEFT"); texture:SetPoint(side .. "RIGHT"); texture:SetHeight(thickness)
		else
			texture:SetPoint("TOP" .. side); texture:SetPoint("BOTTOM" .. side); texture:SetWidth(thickness)
		end
	end
	borders[parent] = { frame = edge, edges = edges }
end
-- A glow uses the same square edge as the optional black border, with a
-- native feathered rectangular halo. The halo never changes layout bounds.
-- It sits above that border, inheriting its owner's alpha/visibility/animation.
-- Call only while constructing addon-owned visuals, before aura export.
function Feature:LayoutGlow(glow, anchor, inset)
	local scale = anchor:GetEffectiveScale()
	local level, parentLevel = anchor:GetFrameLevel(), glow:GetParent():GetFrameLevel()
	if Secret(scale) or type(scale) ~= "number" or scale <= 0
		or Secret(level) or Secret(parentLevel) then return nil end
	local factor = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
	local pixel = factor / scale
	local thickness = BORDER_PIXELS * pixel
	inset = inset or artInsets[anchor] or ART_INSET
	glow:ClearAllPoints()
	glow:SetPoint("TOPLEFT", anchor, "TOPLEFT", inset, -inset)
	glow:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -inset, inset)
	glow:SetFrameLevel(math.max(level + 6, parentLevel + 1))
	for side, edge in pairs(glowEdges[glow]) do
		if side == "TOP" or side == "BOTTOM" then
			edge:SetHeight(thickness)
		else
			-- Avoid doubled brightness at corners during alpha pulses.
			edge:ClearAllPoints()
			edge:SetPoint("TOP" .. side, glow, "TOP" .. side, 0, -thickness)
			edge:SetPoint("BOTTOM" .. side, glow, "BOTTOM" .. side, 0, thickness)
			edge:SetWidth(thickness)
		end
	end
	local halo = glowHalos[glow]
	if halo then
		for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
			local texture = halo[corner]
			texture:ClearAllPoints(); texture:SetSize(12 * pixel, 12 * pixel)
			local x = corner:find("LEFT", 1, true) and -6 * pixel or 6 * pixel
			local y = corner:find("TOP", 1, true) and 6 * pixel or -6 * pixel
			texture:SetPoint(corner, glow, corner, x, y)
		end
	end
end
function Feature:CreateGlow(parent, anchor, inset, forAura)
	if not forAura and not self:IsSelected() then return nil end
	anchor = anchor or parent
	local glow = CreateFrame("Frame", nil, parent)
	glow:EnableMouse(false)
	local edges = {}
	glowEdges[glow] = edges
	local halo = {}
	glowHalos[glow] = halo
	-- Same eight-piece rectangular halo used by Blizzard_HelpPlate's
	-- BoxHighlight. Native feathering keeps corners/edges continuous instead
	-- of approximating light with concentric opaque rectangles.
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local texture = glow:CreateTexture(nil, "OVERLAY", nil, -2)
		texture:SetTexture("Interface\\Common\\GlowBorder-Corner")
		texture:SetBlendMode("ADD"); texture:SetVertexColor(1, 0.82, 0.2, 0.75)
		local left = corner:find("LEFT", 1, true) ~= nil
		local top = corner:find("TOP", 1, true) ~= nil
		texture:SetTexCoord(left and 0 or 1, left and 1 or 0, top and 0 or 1, top and 1 or 0)
		halo[corner] = texture
	end
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local texture = glow:CreateTexture(nil, "OVERLAY", nil, -2)
		texture:SetTexture("Interface\\Common\\GlowBorder-" .. ((side == "TOP" or side == "BOTTOM") and "Top" or "Left"))
		texture:SetBlendMode("ADD"); texture:SetVertexColor(1, 0.82, 0.2, 0.75)
		if side == "TOP" or side == "BOTTOM" then
			texture:SetPoint("TOPLEFT", halo[side .. "LEFT"], "TOPRIGHT")
			texture:SetPoint("BOTTOMRIGHT", halo[side .. "RIGHT"], "BOTTOMLEFT")
		else
			texture:SetPoint("TOPLEFT", halo["TOP" .. side], "BOTTOMLEFT")
			texture:SetPoint("BOTTOMRIGHT", halo["BOTTOM" .. side], "TOPRIGHT")
		end
		if side == "BOTTOM" then texture:SetTexCoord(0, 1, 1, 0)
		elseif side == "RIGHT" then texture:SetTexCoord(1, 0, 0, 1) end
		halo[side] = texture
	end
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local edge = glow:CreateTexture(nil, "OVERLAY")
		edges[side] = edge
		edge:SetColorTexture(1, 0.82, 0.2, 0.3)
		if side == "TOP" or side == "BOTTOM" then
			edge:SetPoint(side .. "LEFT"); edge:SetPoint(side .. "RIGHT")
		else
			edge:SetPoint("TOP" .. side); edge:SetPoint("BOTTOM" .. side)
		end
	end
	self:LayoutGlow(glow, anchor, inset)
	return glow, halo, edges
end
local function InsetArt(parent, icon, inset)
	inset = inset or ART_INSET
	artInsets[parent] = inset
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", parent, "TOPLEFT", inset, -inset)
	icon:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -inset, inset)
end
-- Called by addon icon constructors BEFORE native aura ownership transfer.
-- Never revisit these regions when settings change; the toggle reloads UI.
function Feature:StyleOwned(parent, icon, mask, overlay, inset, initializing)
	if not self:IsSelected() or (InCombatLockdown() and not initializing) then return end
	if not Accessible(parent) or not Accessible(icon) then return end
	if mask then icon:RemoveMaskTexture(mask) end
	ownedIcons[parent] = icon
	InsetArt(parent, icon, inset)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	if overlay then overlay:Hide() end
	Border(parent, inset)
end
function Feature:StyleCooldown(cooldown, anchor, native, initializing, textLevelOffset)
	if not self:IsSelected() or not Accessible(cooldown) then return end
	anchor = ownedIcons[anchor] or anchor
	if not Accessible(anchor) then return end
	-- Keep the native timer/swipe state. Only replace rounded presentation
	-- assets, and align geometry outside combat before aura ownership export.
	cooldown:SetSwipeTexture("Interface\\Buttons\\WHITE8X8")
	cooldown:SetDrawSwipe(true)
	if native and not hookedSwipes[cooldown] then
		local settingSwipe
		hookedSwipes[cooldown] = true
		hooksecurefunc(cooldown, "SetDrawSwipe", function()
			if Feature._enabled and not settingSwipe then
				-- Native charge recharges normally use the decorative edge alone.
				-- Square mode suppresses that edge, so retain their radial swipe.
				settingSwipe = true; cooldown:SetDrawSwipe(true); settingSwipe = nil
			end
		end)
	end
	-- A WHITE8X8 edge is a rotating opaque square, not a radial highlight.
	-- Make only that decorative edge transparent, even if native cooldown
	-- refreshes turn edge drawing back on. The square dark swipe stays intact.
	if cooldown.SetEdgeTexture then cooldown:SetEdgeTexture("Interface\\Buttons\\WHITE8X8", 1, 1, 1, 0) end
	if cooldown.SetDrawBling then cooldown:SetDrawBling(false) end
	if not InCombatLockdown() or initializing then
		cooldown:ClearAllPoints(); cooldown:SetAllPoints(anchor)
		local text = cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()
		local level = cooldown:GetFrameLevel()
		if Accessible(text) and text.SetParent and not Secret(level) and type(level) == "number" then
			local layer = countdownLayers[cooldown]
			if not layer then
				local count = text:GetNumPoints()
				if Secret(count) or type(count) ~= "number" or count < 1 or count > 8 then return end
				local points = {}
				for index = 1, count do
					local point = { text:GetPoint(index) }
					for field = 1, 5 do if Secret(point[field]) then return end end
					points[index] = point
				end
				layer = CreateFrame("Frame", nil, cooldown)
				layer:SetAllPoints(cooldown); layer:EnableMouse(false)
				text:SetParent(layer)
				text:ClearAllPoints()
				for _, point in ipairs(points) do text:SetPoint(unpack(point, 1, 5)) end
				countdownLayers[cooldown] = layer
			end
			-- Raise text only: the swipe must remain below borders and glows.
			layer:SetFrameLevel(level + (textLevelOffset or 40))
		end
	end
end
local Queue
local function RaiseCounters(item)
	local level = item:GetFrameLevel()
	if Secret(level) or type(level) ~= "number" then return end
	for _, key in ipairs({ "ChargeCount", "Applications" }) do
		local counter = item[key]
		if Accessible(counter) and counter.GetFrameLevel then
			local current = counter:GetFrameLevel()
			if not Secret(current) and type(current) == "number" then
				-- Text remains in its native frame and anchors. This puts it above
				-- the black border, native cooldown, and addon aura-glow layers.
				if current < level + 30 then counter:SetFrameLevel(level + 30) end
				if not hookedCounters[counter] then
					hookedCounters[counter] = true
					hooksecurefunc(counter, "SetFrameLevel", function()
						if Feature._enabled and not applying then Queue() end
					end)
				end
			end
		end
	end
end
local function StyleNative(item, viewer)
	if InCombatLockdown() then pending = true; return end
	if not Accessible(item) then return end
	local parent, icon = item, item.Icon
	if item.Bar and Accessible(icon) and icon.Icon then parent, icon = icon, icon.Icon end
	if not Accessible(icon) or not icon.GetNumMaskTextures or not icon.GetMaskTexture then return end
	local count = icon:GetNumMaskTextures()
	if Secret(count) or type(count) ~= "number" or count < 0 or count > 16 then return end
	local masks = {}
	for index = 1, count do
		local mask = icon:GetMaskTexture(index)
		if not Accessible(mask) then return end
		masks[#masks + 1] = mask
	end
	local inset = ART_INSET
	if viewer and viewer.GetAdditionalPaddingOffset then
		local offset = viewer:GetAdditionalPaddingOffset()
		if not Secret(offset) and type(offset) == "number" and offset < 0 and offset > -64 then
			-- Native icon grids place frames at padding - 4. Return two units
			-- from each side so the visible gap equals padding, not padding - 1.
			-- Grid offsets and child artwork use the same scaled coordinates;
			-- dividing by icon scale would distort the gap on Edit Mode resize.
			inset = math.max(inset, -offset / 2)
		end
	end
	applying = true
	for _, mask in ipairs(masks) do icon:RemoveMaskTexture(mask) end
	InsetArt(parent, icon, inset)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local range = item.OutOfRange
	if Accessible(range) then
		-- Native code still tints the icon and owns range visibility/alpha.
		-- Replace only the baked rounded shadow, bounded by the same artwork.
		range:SetColorTexture(0, 0, 0, 1)
		range:SetTexCoord(0, 1, 0, 1)
		range:ClearAllPoints(); range:SetAllPoints(icon)
	end
	if Accessible(item.Cooldown) then Feature:StyleCooldown(item.Cooldown, icon, true) end
	if Accessible(item.CooldownFlash) then
		-- The native 22-frame finish flash is rounded, not the proc glow.
		-- Frame alpha suppresses its art without changing animation callbacks.
		item.CooldownFlash:SetAlpha(0)
	end
	applying = nil
	-- Native trim is an unnamed template region; inspect public atlas names
	-- only, and leave unrelated range/debuff/charge artwork untouched.
	if parent.GetRegions then
		for _, region in ipairs({ parent:GetRegions() }) do
			if Accessible(region) and region.GetAtlas then
				local atlas = region:GetAtlas()
				if not Secret(atlas) and atlas == "UI-HUD-CoolDownManager-IconOverlay" then region:Hide() end
			end
		end
	end
	Border(parent, inset)
	applying = true
	RaiseCounters(item)
	applying = nil
	if not hookedIcons[icon] then
		hookedIcons[icon] = true
		for _, method in ipairs({ "SetTexCoord", "SetPoint", "SetAllPoints", "ClearAllPoints" }) do
			hooksecurefunc(icon, method, function()
				if Feature._enabled and not applying then Queue() end
			end)
		end
	end
end
local function Scan()
	if not Feature._enabled then return end
	if InCombatLockdown() then pending = true; return end
	pending = nil
	for _, name in ipairs(VIEWERS) do
		local viewer = _G[name]
		if Accessible(viewer) then
			if viewer.OnAcquireItemFrame and not hookedViewers[viewer] then
				hookedViewers[viewer] = true
				hooksecurefunc(viewer, "OnAcquireItemFrame", function() if Feature._enabled then Queue() end end)
			end
			local pool = viewer.itemFramePool
			if pool and pool.EnumerateActive then
				for item in pool:EnumerateActive() do StyleNative(item, viewer) end
			end
		end
	end
end
Queue = function()
	if InCombatLockdown() then pending = true; return end
	if queued then return end
	queued = true
	C_Timer.After(0, function() queued = nil; Scan() end)
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("ADDON_LOADED"); driver:RegisterEvent("PLAYER_ENTERING_WORLD"); driver:RegisterEvent("PLAYER_REGEN_ENABLED")
	Queue()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; pending = nil
	driver:UnregisterAllEvents()
	-- Settings uses an immediate reload for both directions. Other callers
	-- must also rebuild the UI rather than mutate exported aura regions live.
	if InCombatLockdown() then pending = true; driver:RegisterEvent("PLAYER_REGEN_ENABLED") else ReloadUI() end
end
driver:SetScript("OnEvent", function(_, event, addon)
	if not Feature._enabled then
		if pending and event == "PLAYER_REGEN_ENABLED" then pending = nil; driver:UnregisterAllEvents(); ReloadUI() end
		return
	end
	if event == "ADDON_LOADED" and addon ~= "Blizzard_CooldownViewer" then return end
	Queue()
end)
