local ADDON_NAME, NS = ...

local FEATURE_NAME = "DamageMeter"
local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local SMOOTH_TEXTURE = "Interface\\AddOns\\BetterUI\\Smooth.tga"
local BAR_BACKGROUND = { 0.12, 0.12, 0.12, 1 }
local WINDOW_BACKGROUND = { 0.08, 0.08, 0.08, 1 }
local HEADER_BACKGROUND = { 0.10, 0.10, 0.10, 0.65 }
local COMPACT_HEADER_HEIGHT = 28
local BORDER_PIXELS = 2

local Feature = NS.Features[FEATURE_NAME] or {}
NS.Features[FEATURE_NAME] = Feature

local eventFrame = CreateFrame("Frame")
local entryStates = setmetatable({}, { __mode = "k" })
local entryRegions = setmetatable({}, { __mode = "k" })
local windowStates = setmetatable({}, { __mode = "k" })
local headerSeparators = setmetatable({}, { __mode = "k" })
local hookedEntries = setmetatable({}, { __mode = "k" })
local hookedWindows = setmetatable({}, { __mode = "k" })
local hookedScrollBoxes = setmetatable({}, { __mode = "k" })
local scrollBarStates = setmetatable({}, { __mode = "k" })
local entryNameOwners = setmetatable({}, { __mode = "k" })
local entryNameStates = setmetatable({}, { __mode = "k" })
local ownerNameMaps = setmetatable({}, { __mode = "k" })
local entryNameTooltipHooks = setmetatable({}, { __mode = "k" })
local entryClassColorHooks = setmetatable({}, { __mode = "k" })
local enemyEntries = setmetatable({}, { __mode = "k" })
local ownerHooked = false
local syncingWindowSizes = false
local sizedFontFamilies = setmetatable({}, { __mode = "k" })
local sizedFontFamilyCount = 0

local function CaptureFont(fontString)
	if not fontString then
		return nil
	end
	local file, size, flags = fontString:GetFont()
	local shadowX, shadowY = fontString:GetShadowOffset()
	local red, green, blue, alpha = fontString:GetTextColor()
	return {
		fontObject = fontString.GetFontObject and fontString:GetFontObject(),
		file = file,
		size = size,
		flags = flags,
		shadowX = shadowX,
		shadowY = shadowY,
		red = red,
		green = green,
		blue = blue,
		alpha = alpha,
	}
end

local function GetSizedFontFamily(base, height)
	if not CreateFontFamily or not base.GetFontObjectForAlphabet then return nil end
	local sizes = sizedFontFamilies[base]
	if sizes and sizes[height] then return sizes[height] end
	local members = {}
	for _, alphabet in ipairs({ "roman", "russian", "korean", "simplifiedchinese", "traditionalchinese" }) do
		local member = base:GetFontObjectForAlphabet(alphabet)
		if member then
			local file, _, flags = member:GetFont()
			members[#members + 1] = { alphabet = alphabet, file = file, height = height, flags = flags or "" }
		end
	end
	if #members == 0 then return nil end
	sizedFontFamilyCount = sizedFontFamilyCount + 1
	local family = CreateFontFamily("BetterUIDamageMeterFont" .. sizedFontFamilyCount, members)
	if not sizes then sizes = {}; sizedFontFamilies[base] = sizes end
	sizes[height] = family
	return family
end

local function ApplyFont(fontString, state, heightScale)
	if not fontString or not state or not state.size then
		return
	end
	local fontObject = _G.SystemFont_NamePlateCastBar or _G.GameFontHighlightSmall
	if fontObject then
		-- Preserve Blizzard's alphabet-specific font family members. Copying only
		-- GetFont()'s current file drops Cyrillic and other language fallbacks.
		local justifyH, justifyV = fontString:GetJustifyH(), fontString:GetJustifyV()
		local height = state.size * (heightScale or 1)
		local family = GetSizedFontFamily(fontObject, height)
		fontString:SetFontObject(family or fontObject)
		-- SetTextHeight alone can leave other alphabet members at the base
		-- family's height (e.g. Russian 10 while Roman becomes 14).
		if not family then fontString:SetTextHeight(height) end
		fontString:SetJustifyH(justifyH)
		fontString:SetJustifyV(justifyV)
		fontString:SetShadowOffset(0, 0)
		fontString:SetTextColor(1, 1, 1, 1)
	end
end

local function RestoreFont(fontString, state)
	if not fontString or not state or not state.file or not state.size then
		return
	end
	if state.fontObject and fontString.SetFontObject then
		fontString:SetFontObject(state.fontObject)
	else
		fontString:SetFont(state.file, state.size, state.flags or "")
	end
	fontString:SetShadowOffset(state.shadowX or 0, state.shadowY or 0)
	fontString:SetTextColor(state.red or 1, state.green or 1, state.blue or 1, state.alpha or 1)
end

local function CaptureTexture(texture)
	if not texture then
		return nil
	end
	local red, green, blue, alpha = texture:GetVertexColor()
	return {
		atlas = texture:GetAtlas(),
		texture = texture:GetTexture(),
		texCoords = { texture:GetTexCoord() },
		red = red,
		green = green,
		blue = blue,
		alpha = alpha,
		regionAlpha = texture:GetAlpha(),
		shown = texture:IsShown(),
	}
end

local function CaptureGeometry(region, captureSize)
	if not region then
		return nil
	end
	local width, height
	if captureSize ~= false then
		width, height = region:GetSize()
	end
	local points = {}
	for index = 1, region:GetNumPoints() do
		points[index] = { region:GetPoint(index) }
	end
	return { width = width, height = height, points = points }
end

local function RestoreGeometry(region, state)
	if not region or not state then
		return
	end
	if state.width and state.height then
		region:SetSize(state.width, state.height)
	end
	region:ClearAllPoints()
	for _, point in ipairs(state.points or {}) do
		region:SetPoint(unpack(point))
	end
end

local function RestoreTexture(texture, state)
	if not texture or not state then
		return
	end
	if state.atlas then
		texture:SetAtlas(state.atlas)
	elseif state.texture then
		texture:SetTexture(state.texture)
	else
		texture:SetTexture(nil)
	end
	if state.texCoords then
		texture:SetTexCoord(unpack(state.texCoords))
	end
	texture:SetVertexColor(state.red or 1, state.green or 1, state.blue or 1, state.alpha or 1)
	texture:SetAlpha(state.regionAlpha or 1)
	texture:SetShown(state.shown ~= false)
end

local function RestoreTextureAsset(texture, state)
	if not texture or not state then
		return
	end
	if state.atlas then
		texture:SetAtlas(state.atlas)
	elseif state.texture then
		texture:SetTexture(state.texture)
	else
		texture:SetTexture(nil)
	end
	if state.texCoords then
		texture:SetTexCoord(unpack(state.texCoords))
	end
end

local function SetFlatTexture(texture, color)
	if not texture then
		return
	end
	texture:SetTexture(FLAT_TEXTURE)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
end

local function SetSmoothAsset(texture)
	if not texture then
		return
	end
	texture:SetTexture(NS.BarAppearance and NS.BarAppearance:Texture(SMOOTH_TEXTURE) or SMOOTH_TEXTURE)
	texture:SetTexCoord(0, 1, 0, 1)
end

local function GetPixel(frame)
	local effectiveScale = frame:GetEffectiveScale()
	if not effectiveScale or effectiveScale <= 0 then
		return 1
	end
	if PixelUtil and PixelUtil.GetPixelToUIUnitFactor then
		return PixelUtil.GetPixelToUIUnitFactor() / effectiveScale
	end
	local physicalHeight = select(2, GetPhysicalScreenSize())
	if physicalHeight and physicalHeight > 0 then
		return (768 / physicalHeight) / effectiveScale
	end
	return 1 / effectiveScale
end

local function CreateEdges(owner, layer, sublevel)
	local edges = {}
	for index = 1, 4 do
		local edge = owner:CreateTexture(nil, layer or "OVERLAY", nil, sublevel or 7)
		edge:SetColorTexture(0, 0, 0, 1)
		edges[index] = edge
	end
	return edges
end

local function LayoutEdges(target, edges, outside)
	local pixel = GetPixel(target)
	local size = BORDER_PIXELS * pixel
	local inset = outside and pixel or 0
	local top, bottom, left, right = unpack(edges)

	top:ClearAllPoints()
	top:SetPoint("TOPLEFT", target, "TOPLEFT", -inset, inset)
	top:SetPoint("TOPRIGHT", target, "TOPRIGHT", inset, inset)
	top:SetHeight(size)

	bottom:ClearAllPoints()
	bottom:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -inset, -inset)
	bottom:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", inset, -inset)
	bottom:SetHeight(size)

	left:ClearAllPoints()
	left:SetPoint("TOPLEFT", target, "TOPLEFT", -inset, inset)
	left:SetPoint("BOTTOMLEFT", target, "BOTTOMLEFT", -inset, -inset)
	left:SetWidth(size)

	right:ClearAllPoints()
	right:SetPoint("TOPRIGHT", target, "TOPRIGHT", inset, inset)
	right:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", inset, -inset)
	right:SetWidth(size)
end

local function SetEdgesShown(edges, shown)
	if not edges then
		return
	end
	for index = 1, #edges do
		edges[index]:SetShown(shown)
	end
end

local function CaptureEntry(entry)
	local state = entryStates[entry]
	if state then
		return state
	end
	local bar = entry.StatusBar
	local fill = bar and bar:GetStatusBarTexture()
	if not bar or not fill then
		return nil
	end
	state = {
		fill = CaptureTexture(fill),
		fillSnapToPixelGrid = fill.GetSnapToPixelGrid and fill:GetSnapToPixelGrid(),
		fillTexelSnappingBias = fill.GetTexelSnappingBias and fill:GetTexelSnappingBias(),
		background = CaptureTexture(bar.Background),
		backgroundEdge = CaptureTexture(bar.BackgroundEdge),
		nameFont = CaptureFont(bar.Name),
		valueFont = CaptureFont(bar.Value),
	}
	entryStates[entry] = state
	return state
end

local function RefreshEntryNativeStyle(entry, state)
	local bar = entry.StatusBar
	if not bar then
		return
	end
	local background = CaptureTexture(bar.Background)
	local backgroundEdge = CaptureTexture(bar.BackgroundEdge)
	if background and state.background then
		state.background.atlas = background.atlas
		state.background.texture = background.texture
		state.background.texCoords = background.texCoords
		state.background.shown = background.shown
	end
	if backgroundEdge and state.backgroundEdge then
		state.backgroundEdge.atlas = backgroundEdge.atlas
		state.backgroundEdge.texture = backgroundEdge.texture
		state.backgroundEdge.texCoords = backgroundEdge.texCoords
		state.backgroundEdge.shown = backgroundEdge.shown
	end
end

local function EnsureEntryRegions(entry)
	local regions = entryRegions[entry]
	if regions then
		return regions
	end
	local background = entry.StatusBar:CreateTexture(nil, "BACKGROUND", nil, -7)
	background:SetAllPoints(entry.StatusBar)
	background:SetColorTexture(unpack(BAR_BACKGROUND))
	regions = {
		background = background,
		edges = CreateEdges(entry.StatusBar, "OVERLAY", 7),
	}
	entryRegions[entry] = regions
	return regions
end

local function GetPublicPlayerIdentity(source)
	local fullName = source and source.sourceName
	if issecretvalue and issecretvalue(fullName) then return nil end
	if fullName == nil then
		fullName = source and source.name
	end
	local classFilename = source and source.classFilename
	local isCreature = source and source.isCreature
	if type(fullName) ~= "string" or (issecretvalue and issecretvalue(fullName))
		or type(classFilename) ~= "string" or (issecretvalue and issecretvalue(classFilename))
		or classFilename == "" or (issecretvalue and issecretvalue(isCreature)) or isCreature then
		return nil
	end
	return fullName, classFilename
end

local function GetShortPlayerName(source)
	local fullName = GetPublicPlayerIdentity(source)
	if not fullName then return nil end
	local shortName = Ambiguate and Ambiguate(fullName, "short") or fullName:match("^([^-]+)-") or fullName
	if type(shortName) ~= "string" or (issecretvalue and issecretvalue(shortName)) then
		return nil
	end
	return shortName, fullName
end

local function ApplyEntryNameFont(entry, force)
	local visualState = entryStates[entry]
	local fontState = visualState and (visualState.valueFont or visualState.nameFont)
	local name = entry and entry.StatusBar and entry.StatusBar.Name
	if not fontState or not name then return end
	local nameState = entryNameStates[entry] or {}
	entryNameStates[entry] = nameState
	if force or not nameState.fontApplied then
		ApplyFont(name, fontState)
		nameState.fontApplied = true
	end
	-- Pooled rows can retain a different local text scale. The numeric column
	-- follows native Edit Mode sizing and is authoritative for every alphabet.
	local value = entry.StatusBar.Value
	local scale = value and value.GetTextScale and value:GetTextScale()
	local nameScale = name.GetTextScale and name:GetTextScale()
	if not (issecretvalue and (issecretvalue(scale) or issecretvalue(nameScale)))
		and type(scale) == "number" and scale > 0 and name.SetTextScale
		and scale ~= nameScale then
		name:SetTextScale(scale)
	end
end

local function RebuildOwnerNameMap(owner)
	if not owner then return nil, false end
	local provider = owner and owner.GetDataProvider and owner:GetDataProvider()
	local map = ownerNameMaps[owner]
	if not map then
		map = { entries = setmetatable({}, { __mode = "k" }), generation = 0 }
		ownerNameMaps[owner] = map
	end
	local size = provider and provider.GetSize and provider:GetSize() or 0
	local changed = map.provider ~= provider or map.size ~= size
	if not changed and provider and provider.EnumerateEntireRange then
		for index, source in provider:EnumerateEntireRange() do
			local fullName, classFilename = GetPublicPlayerIdentity(source)
			if map.sourceNames[index] ~= (fullName or false) or map.sourceClasses[index] ~= (classFilename or false) then
				changed = true
				break
			end
		end
	end
	if not changed then return map, false end

	map.provider, map.size, map.names = provider, size, {}
	map.sourceNames, map.sourceClasses = {}, {}
	map.generation = map.generation + 1
	if provider and provider.EnumerateEntireRange then
		for index, source in provider:EnumerateEntireRange() do
			local shortName, fullName = GetShortPlayerName(source)
			local _, classFilename = GetPublicPlayerIdentity(source)
			map.sourceNames[index] = fullName or false
			map.sourceClasses[index] = classFilename or false
			if shortName then
				local names = map.names[shortName]
				if not names then
					names = {}
					map.names[shortName] = names
				end
				names[fullName] = true
			end
		end
	end
	return map, true
end

local function HasNameCollision(map, shortName)
	local first
	for fullName in pairs(map.names[shortName] or {}) do
		if first and first ~= fullName then return true end
		first = fullName
	end
	return false
end

local function GetEntryLabelState(entry)
	local index, deathRecapID = entry.index, entry.deathRecapID
	if (issecretvalue and issecretvalue(index)) or (issecretvalue and issecretvalue(deathRecapID)) then
		return nil
	end
	if type(index) ~= "number" or (deathRecapID ~= nil and type(deathRecapID) ~= "number") then return nil end
	return index, deathRecapID or 0
end

local function GetEntryNameAtlas(entry)
	local classification = entry.classification
	if not (issecretvalue and issecretvalue(classification)) then
		if classification == "elite" or classification == "worldboss" then
			return "nameplates-icon-elite-gold"
		elseif classification == "rare" then
			return "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star"
		elseif classification == "rareelite" then
			return "nameplates-icon-elite-silver"
		end
	end
	local classColor, sourceType, faction = entry.isClassColorDesired, entry.sourceDisplayType, entry.factionGroup
	if (issecretvalue and (issecretvalue(classColor) or issecretvalue(sourceType) or issecretvalue(faction)))
		or not classColor or not Enum or not Enum.DamageMeterSourceDisplayType
		or sourceType ~= Enum.DamageMeterSourceDisplayType.Enemy then
		return nil
	end
	if PLAYER_FACTION_GROUP and faction == PLAYER_FACTION_GROUP[0] then return "HordeSymbol" end
	if PLAYER_FACTION_GROUP and faction == PLAYER_FACTION_GROUP[1] then return "AllianceSymbol" end
end

local function FormatEntryLabel(entry, index, deathRecapID, name)
	if deathRecapID ~= 0 then return name end
	local atlas = GetEntryNameAtlas(entry)
	if atlas and CreateAtlasMarkup then name = CreateAtlasMarkup(atlas) .. " " .. name end
	if type(DAMAGE_METER_SOURCE_NAME) == "string" then return DAMAGE_METER_SOURCE_NAME:format(index, name) end
	return ("%d. %s"):format(index, name)
end

local function RenderEntryName(entry, map, shortName, fullName, index, deathRecapID, syncScale, nativeNameUpdated)
	if not Feature._enabled or not entry or not entry.StatusBar or not entry.StatusBar.Name then
		return
	end
	local names = map.names[shortName]
	if not (names and names[fullName]) then return end
	local hasCollision = HasNameCollision(map, shortName)
	local replacement = shortName
	local state = entryNameStates[entry] or {}
	entryNameStates[entry] = state
	local textChanged = state.renderedSourceName ~= fullName
		or state.renderedIndex ~= index or state.renderedDeathRecapID ~= deathRecapID
		or state.renderedGeneration ~= map.generation
	if textChanged or nativeNameUpdated then
		entry.StatusBar.Name:SetText(FormatEntryLabel(entry, index, deathRecapID, replacement))
		state.renderedSourceName = fullName
		state.renderedIndex = index
		state.renderedDeathRecapID = deathRecapID
		state.renderedGeneration = map.generation
	end
	state.hasCollision = hasCollision
	state.nativeLabel = FormatEntryLabel(entry, index, deathRecapID, fullName)
end

local function EnsureEntryNameTooltip(entry)
	if entryNameTooltipHooks[entry] or not entry or not entry.HookScript then return end
	entryNameTooltipHooks[entry] = true
	entry:HookScript("OnEnter", function(frame)
		if not Feature._enabled or not GameTooltip then return end
		local state = entryNameStates[frame]
		if not state or not state.hasCollision or type(state.fullName) ~= "string" then return end
		GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
		GameTooltip:SetText(state.fullName, 1, 1, 1)
		GameTooltip:Show()
	end)
	entry:HookScript("OnLeave", function(frame)
		if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
	end)
end

local function RemoveEntryName(entry)
	local state = entryNameStates[entry]
	local map = state and state.map
	if map then map.entries[entry] = nil end
	entryNameStates[entry] = nil
end

local function UpdateEntryName(entry, syncScale, nativeNameUpdated)
	local owner = entryNameOwners[entry]
	local shortName, fullName = GetShortPlayerName(entry)
	local index, deathRecapID = GetEntryLabelState(entry)
	if not owner or not shortName or not index then
		RemoveEntryName(entry)
		return
	end
	local map = ownerNameMaps[owner]
	if not map or map.provider ~= (owner.GetDataProvider and owner:GetDataProvider()) then return end
	ApplyEntryNameFont(entry)
	local state = entryNameStates[entry]
	if state and state.map == map and state.shortName == shortName and state.fullName == fullName
		and state.index == index and state.deathRecapID == deathRecapID and state.generation == map.generation then
		if syncScale or nativeNameUpdated then
			RenderEntryName(entry, map, shortName, fullName, index, deathRecapID, syncScale, nativeNameUpdated)
		end
		return
	end
	if state and state.map == map then RemoveEntryName(entry) else entryNameStates[entry] = nil end
	state = entryNameStates[entry] or {}
	state.map, state.shortName, state.fullName = map, shortName, fullName
	state.index, state.deathRecapID, state.generation = index, deathRecapID, map.generation
	entryNameStates[entry] = state
	map.entries[entry] = true
	RenderEntryName(entry, map, shortName, fullName, index, deathRecapID, syncScale, nativeNameUpdated)
end

local function PublicClassColorValue(value)
	if not (issecretvalue and issecretvalue(value)) then return value end
end
local function RestoreEntryClassDim(entry, state)
	if not state.classDimmed then return end
	local texture = entry.StatusBar and entry.StatusBar:GetStatusBarTexture()
	if texture ~= state.classDimTexture then
		state.classDimTexture:SetVertexColor(state.classNativeR, state.classNativeG, state.classNativeB, state.classNativeA)
	else
		-- Native pools cache their chosen ColorMixin and may skip a redundant
		-- setter on reuse. Restore the CURRENT chosen color, not the first class.
		local color = PublicClassColorValue(entry.statusBarColor)
		if type(color) == "table" then
			local r, g, b = color.r, color.g, color.b
			if type(r) ~= "nil" and type(g) ~= "nil" and type(b) ~= "nil" then
				local _, _, _, alpha = texture:GetVertexColor()
				texture:SetVertexColor(r, g, b, alpha)
			end
		end
	end
	state.classDimmed = false
end
local function ApplyEntryClassDim(entry, state)
	local texture = entry.StatusBar and entry.StatusBar:GetStatusBarTexture()
	if state.classDimmed and texture ~= state.classDimTexture then RestoreEntryClassDim(entry, state) end
	if not Feature._enabled or (NS.DB or _G.BetterUIDB or {}).unitFramesDimClassColors ~= true
		or PublicClassColorValue(entry.isClassColorDesired) ~= true then
		RestoreEntryClassDim(entry, state); return
	end
	local token = PublicClassColorValue(entry.classFilename)
	if issecretvalue and issecretvalue(entry.classFilename) then RestoreEntryClassDim(entry, state); return end
	if token == nil or token == false then token = PublicClassColorValue(entry.unitClassFilename) end
	local color = PublicClassColorValue(entry.statusBarColor)
	-- The native selected-color identity is sufficient; do not call IsCreature.
	-- Spell rows implement that method with secret isPet/isMob Boolean tests.
	-- Never call GetDesiredBarColor from addon execution or write its cache field.
	if not texture or type(token) ~= "string" or not RAID_CLASS_COLORS or type(color) ~= "table" or color ~= RAID_CLASS_COLORS[token] then
		RestoreEntryClassDim(entry, state); return
	end
	local r, g, b = PublicClassColorValue(color.r), PublicClassColorValue(color.g), PublicClassColorValue(color.b)
	if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then RestoreEntryClassDim(entry, state); return end
	if state.classDimmed and state.classDimColor == color and state.classNativeR == r and state.classNativeG == g and state.classNativeB == b then return end
	local _, _, _, alpha = texture:GetVertexColor()
	state.classDimTexture, state.classNativeR, state.classNativeG, state.classNativeB, state.classNativeA = texture, r, g, b, alpha
	state.classDimColor = color
	state.classDimmed = true; texture:SetVertexColor(r * .65, g * .65, b * .65, alpha)
end
local function CaptureEnemyRow(entry, data)
	enemyEntries[entry] = nil
	data = PublicClassColorValue(data)
	if type(data) ~= "table" or isforbiddentable and isforbiddentable(data) then return end
	if not Enum or not Enum.DamageMeterType or PublicClassColorValue(data.damageMeterType) ~= Enum.DamageMeterType.EnemyDamageTaken then return end
	enemyEntries[entry] = true
end
local function RestoreEntryEnemyColor(entry, state)
	if not state.enemyPainted then return end
	local texture = entry.StatusBar and entry.StatusBar:GetStatusBarTexture()
	if texture ~= state.enemyTexture then
		state.enemyTexture:SetVertexColor(state.enemyNativeR, state.enemyNativeG, state.enemyNativeB, state.enemyNativeA)
	else
		local color = PublicClassColorValue(entry.statusBarColor)
		if type(color) == "table" and not (isforbiddentable and isforbiddentable(color)) then
			local r, g, b = color.r, color.g, color.b
			if type(r) ~= "nil" and type(g) ~= "nil" and type(b) ~= "nil" then
				local _, _, _, alpha = texture:GetVertexColor()
				texture:SetVertexColor(r, g, b, alpha)
			end
		end
	end
	state.enemyPainted = false
end
local function ApplyEntryColors(entry, state)
	-- A public tab choice and source-row kind are enough for a fixed color.
	-- No creature identity, name, classification or secret pet/mob test is used.
	local enemy = enemyEntries[entry] and type(entry.GetSpellID) ~= "function"
		and PublicClassColorValue(entry.classFilename) == ""
	if not Feature._enabled or not enemy then
		RestoreEntryEnemyColor(entry, state); ApplyEntryClassDim(entry, state); return
	end
	ApplyEntryClassDim(entry, state) -- drops any old pooled class tint before enemy coloring
	local texture = entry.StatusBar and entry.StatusBar:GetStatusBarTexture()
	if state.enemyPainted and state.enemyTexture ~= texture then RestoreEntryEnemyColor(entry, state) end
	if not texture then return end
	local base = PublicClassColorValue(entry.statusBarColor)
	if type(base) ~= "table" or isforbiddentable and isforbiddentable(base) then RestoreEntryEnemyColor(entry, state); return end
	if state.enemyPainted and state.enemyBase == base then return end
	local _, _, _, alpha = texture:GetVertexColor()
	state.enemyTexture, state.enemyNativeR, state.enemyNativeG, state.enemyNativeB, state.enemyNativeA = texture, base.r, base.g, base.b, alpha
	state.enemyBase = base
	-- Retain the accepted dimmed-red fallback (#951414), independently of
	-- external palettes and the optional class-health multiplier.
	state.enemyPainted = true; texture:SetVertexColor(.585, .078, .078, alpha)
end
local function StyleEntry(entry, refreshNativeStyle)
	if not Feature._enabled or not entry or not entry.StatusBar then
		return
	end
	local state = CaptureEntry(entry)
	if not state then
		return
	end
	if refreshNativeStyle then
		RefreshEntryNativeStyle(entry, state)
	end
	local bar = entry.StatusBar
	EnsureEntryNameTooltip(entry)
	local fill = bar:GetStatusBarTexture()
	SetSmoothAsset(fill)
	ApplyEntryColors(entry, state)
	if fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(false)
	end
	if fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(0)
	end
	if bar.Background then
		bar.Background:SetAlpha(0)
	end
	if bar.BackgroundEdge then
		bar.BackgroundEdge:SetAlpha(0)
	end
	local valueScale = bar.Value and bar.Value.GetTextScale and bar.Value:GetTextScale()
	ApplyFont(bar.Value, state.valueFont)
	if not (issecretvalue and issecretvalue(valueScale)) and type(valueScale) == "number"
		and valueScale > 0 and bar.Value.SetTextScale then
		bar.Value:SetTextScale(valueScale)
	end
	ApplyEntryNameFont(entry, true)
	UpdateEntryName(entry, true)
	local regions = EnsureEntryRegions(entry)
	regions.background:Show()
	-- Match Objective Tracker bars: a two-pixel edge overlaps the bar by one
	-- physical pixel and extends one pixel outward to preserve the fill area.
	LayoutEdges(bar, regions.edges, true)
	SetEdgesShown(regions.edges, true)
end

local function RestoreEntry(entry, state)
	if not entry or not state or not entry.StatusBar then
		return
	end
	local bar = entry.StatusBar
	local fill = bar:GetStatusBarTexture()
	RestoreEntryClassDim(entry, state)
	RestoreEntryEnemyColor(entry, state)
	-- Pooled rows may have a different class/source color now than at capture.
	RestoreTextureAsset(fill, state.fill)
	if state.fillSnapToPixelGrid ~= nil and fill.SetSnapToPixelGrid then
		fill:SetSnapToPixelGrid(state.fillSnapToPixelGrid)
	end
	if state.fillTexelSnappingBias ~= nil and fill.SetTexelSnappingBias then
		fill:SetTexelSnappingBias(state.fillTexelSnappingBias)
	end
	RestoreTexture(bar.Background, state.background)
	RestoreTexture(bar.BackgroundEdge, state.backgroundEdge)
	RestoreFont(bar.Name, state.nameFont)
	RestoreFont(bar.Value, state.valueFont)
	local nameState = entryNameStates[entry]
	local _, fullName = GetShortPlayerName(entry)
	local index, deathRecapID = GetEntryLabelState(entry)
	local nativeLabel = fullName and index and FormatEntryLabel(entry, index, deathRecapID, fullName)
		or nameState and nameState.nativeLabel
	if nativeLabel then bar.Name:SetText(nativeLabel) end
	RemoveEntryName(entry)
	local regions = entryRegions[entry]
	if regions then
		regions.background:Hide()
		SetEdgesShown(regions.edges, false)
	end
end

local function HookEntry(entry)
	if entry and type(entry.UpdateStatusBarColor) == "function" and not entryClassColorHooks[entry] then
		entryClassColorHooks[entry] = true
		hooksecurefunc(entry, "UpdateStatusBarColor", function(frame)
			local state = entryStates[frame]
			if Feature._enabled and state then ApplyEntryColors(frame, state) end
		end)
	end
	if not entry or hookedEntries[entry] then
		return
	end
	hookedEntries[entry] = true
	if type(entry.Init) == "function" then
		hooksecurefunc(entry, "Init", function(frame, data)
			if not Feature._enabled then return end
			CaptureEnemyRow(frame, data)
			local state = entryStates[frame]
			if state then ApplyEntryColors(frame, state) end
		end)
	end
	if type(entry.UpdateStyle) == "function" then
		hooksecurefunc(entry, "UpdateStyle", function(frame)
			StyleEntry(frame, true)
		end)
	end
	if type(entry.SetTextScale) == "function" then
		hooksecurefunc(entry, "SetTextScale", function(frame)
			StyleEntry(frame, false)
		end)
	end
	if type(entry.UpdateBackground) == "function" then
		hooksecurefunc(entry, "UpdateBackground", function(frame)
			local state = entryStates[frame]
			local edge = frame.StatusBar and frame.StatusBar.BackgroundEdge
			if state and state.backgroundEdge and edge and Feature._enabled then
				if state.background and frame.StatusBar.Background then
					state.background.regionAlpha = frame.StatusBar.Background:GetAlpha()
				end
				state.backgroundEdge.regionAlpha = edge:GetAlpha()
			end
			StyleEntry(frame, false)
		end)
	end
	if type(entry.UpdateName) == "function" then
		hooksecurefunc(entry, "UpdateName", function(frame)
			if Feature._enabled then
				-- Blizzard may have replaced the label even when our public
				-- identity cache is unchanged. Repair text, not font metrics.
				UpdateEntryName(frame, false, true)
			end
		end)
	end
end

local function TrackEntry(entry)
	if not entry then
		return
	end
	HookEntry(entry)
	StyleEntry(entry, false)
end

local function HookScrollBox(scrollBox)
	if not scrollBox or not ScrollUtil or not ScrollUtil.AddAcquiredFrameCallback then
		return
	end
	if not hookedScrollBoxes[scrollBox] then
		hookedScrollBoxes[scrollBox] = true
		ScrollUtil.AddAcquiredFrameCallback(scrollBox, function(_, frame)
			if Feature._enabled then
				TrackEntry(frame)
			end
		end)
		if ScrollUtil.AddInitializedFrameCallback then
			ScrollUtil.AddInitializedFrameCallback(scrollBox, function(_, frame, data)
				if Feature._enabled then
					entryNameOwners[frame] = scrollBox
					if PublicClassColorValue(data) ~= nil then
						CaptureEnemyRow(frame, data)
						local state = entryStates[frame]; if state then ApplyEntryColors(frame, state) end
					end
					UpdateEntryName(frame, true)
				end
			end)
		end
		if ScrollUtil.AddReleasedFrameCallback then
			ScrollUtil.AddReleasedFrameCallback(scrollBox, function(_, frame)
				RemoveEntryName(frame)
				entryNameOwners[frame] = nil
				local state = entryStates[frame]; if state then RestoreEntryEnemyColor(frame, state) end
				enemyEntries[frame] = nil
			end)
		end
	end
	if scrollBox.ForEachFrame then
		scrollBox:ForEachFrame(function(frame, data)
			entryNameOwners[frame] = scrollBox
			data = PublicClassColorValue(data)
			if data == nil and frame.GetElementData then data = PublicClassColorValue(frame:GetElementData()) end
			if data then CaptureEnemyRow(frame, data) end
			TrackEntry(frame)
		end)
	end
end

local function CaptureWindow(window, header, background, fonts)
	local state = windowStates[window]
	if state then
		return state
	end
	state = {
		header = CaptureTexture(header),
		headerGeometry = CaptureGeometry(header),
		background = CaptureTexture(background),
		fonts = {},
		controls = {},
	}
	for key, fontString in pairs(fonts) do
		state.fonts[key] = CaptureFont(fontString)
	end
	if header then
		state.controls.timer = CaptureGeometry(window.SessionTimer, false)
		state.controls.minimize = CaptureGeometry(window.MinimizeButton, false)
		state.controls.settings = CaptureGeometry(window.SettingsDropdown, false)
		state.controls.session = CaptureGeometry(window.SessionDropdown, false)
		state.controls.type = CaptureGeometry(window.DamageMeterTypeDropdown, false)
	end
	windowStates[window] = state
	return state
end

local function ApplyCompactHeaderLayout(window)
	window.Header:SetHeight(COMPACT_HEADER_HEIGHT)

	window.SessionTimer:ClearAllPoints()
	window.SessionTimer:SetPoint("LEFT", window.Header, "LEFT", 1, 0)

	window.MinimizeButton:ClearAllPoints()
	window.MinimizeButton:SetPoint("RIGHT", window.Header, "RIGHT", -3, 0)

	window.SettingsDropdown:ClearAllPoints()
	window.SettingsDropdown:SetPoint("RIGHT", window.MinimizeButton, "LEFT", -2, 0)

	window.SessionDropdown:ClearAllPoints()
	window.SessionDropdown:SetPoint("RIGHT", window.SettingsDropdown, "LEFT", -2, 0)

	window.DamageMeterTypeDropdown:ClearAllPoints()
	window.DamageMeterTypeDropdown:SetPoint("LEFT", window.SessionTimer, "RIGHT", 0, 0)
end

local function EnsureHeaderSeparator(window)
	local separator = headerSeparators[window]
	if separator then
		return separator
	end
	separator = window:CreateTexture(nil, "BACKGROUND", nil, 7)
	separator:SetPoint("BOTTOMLEFT", window.Header, "BOTTOMLEFT", 0, 0)
	separator:SetPoint("BOTTOMRIGHT", window.Header, "BOTTOMRIGHT", 0, 0)
	separator:SetColorTexture(1, 1, 1, 0.08)
	headerSeparators[window] = separator
	return separator
end

local function GetSessionFonts(window)
	return {
		timer = window.SessionTimer,
		typeName = window.DamageMeterTypeDropdown and window.DamageMeterTypeDropdown.TypeName,
		sessionName = window.SessionDropdown and window.SessionDropdown.SessionName,
		notActive = window.MinimizeContainer and window.MinimizeContainer.NotActive,
	}
end

local function SetScrollBarMargin(state, restore)
	local box = state.box
	if not box or state.setting or (box.IsForbidden and box:IsForbidden()) then return end
	if InCombatLockdown() and box.IsProtected and box:IsProtected() then return end
	local count = box:GetNumPoints()
	if (issecretvalue and issecretvalue(count)) or type(count) ~= "number" or count > 16 then return end
	local margin = state.margin
	if restore then
		local shown = state.shown
		if box.HasScrollableExtent then
			local scrollable = box:HasScrollableExtent()
			if not (issecretvalue and issecretvalue(scrollable)) and type(scrollable) == "boolean" then shown = scrollable end
		end
		state.shown = shown
		if shown then margin = margin - state.gutter end
	end
	for index = 1, count do
		local point = { box:GetPoint(index) }
		local public = true
		for field = 1, 5 do if issecretvalue and issecretvalue(point[field]) then public = false end end
		if public and point[1] == "BOTTOMRIGHT" and type(point[4]) == "number" and point[4] ~= margin then
			point[4] = margin
			state.setting = true; box:SetPoint(unpack(point)); state.setting = nil
			return
		end
	end
end
local function HideWindowScrollBar(window)
	if not Feature._enabled then return end
	local bar
	if window.GetScrollBar then bar = window:GetScrollBar() else bar = window.ScrollBar end
	if (issecretvalue and issecretvalue(bar)) or not bar or (bar.IsForbidden and bar:IsForbidden()) then return end
	local state = scrollBarStates[bar]
	if state and state.setting then return end
	if not state then
		state = {}; scrollBarStates[bar] = state
		local function Changed(shown)
			if state.setting or not state.active then return end
			if not (issecretvalue and issecretvalue(shown)) and type(shown) == "boolean" then state.shown = shown end
			state.setting = true; bar:Hide(); state.setting = nil
		end
		hooksecurefunc(bar, "Show", function() Changed(true) end)
		hooksecurefunc(bar, "Hide", function() Changed(false) end)
		hooksecurefunc(bar, "SetShown", function(_, shown) Changed(shown) end)
	end
	if not state.active then
		local shown = bar:IsShown()
		if (issecretvalue and issecretvalue(shown)) or type(shown) ~= "boolean" then return end
		state.shown = shown
	end
	local box
	if window.GetScrollBox then box = window:GetScrollBox() else box = window.ScrollBox end
	if not (issecretvalue and issecretvalue(box)) and box and not (box.IsForbidden and box:IsForbidden()) then
		if not state.box then
			state.box = box
			-- Matching native no-scrollbar anchors: session windows reserve 15
			-- units; spell-detail windows reserve 20. Keep all other anchors.
			state.margin, state.gutter = window.MinimizeContainer and -1 or -22, window.MinimizeContainer and 15 or 20
			hooksecurefunc(box, "SetPoint", function() if state.active then SetScrollBarMargin(state) end end)
		end
	end
	state.active, state.setting = true, true
	bar:Hide(); state.setting = nil
	SetScrollBarMargin(state)
end
local function RestoreScrollBars()
	for bar, state in pairs(scrollBarStates) do
		if state.active then
			state.active = nil
			SetScrollBarMargin(state, true)
			bar:SetShown(state.shown)
		end
	end
end

local function StyleSourceWindow(sourceWindow)
	if not Feature._enabled or not sourceWindow then
		return
	end
	local background = sourceWindow.Background
	CaptureWindow(sourceWindow, nil, background, {})
	SetFlatTexture(background, WINDOW_BACKGROUND)
	background:SetAlpha(sourceWindow.GetBackgroundAlpha and sourceWindow:GetBackgroundAlpha() or 1)
	HideWindowScrollBar(sourceWindow)
	HookScrollBox(sourceWindow.ScrollBox)
end

local function StyleSessionWindow(window)
	if not Feature._enabled or not window then
		return
	end
	local container = window.MinimizeContainer
	local background = container and container.Background
	local fonts = GetSessionFonts(window)
	local state = CaptureWindow(window, window.Header, background, fonts)
	HideWindowScrollBar(window)
	if state.background and background then
		state.background.regionAlpha = window.GetBackgroundAlpha and window:GetBackgroundAlpha() or background:GetAlpha()
	end
	SetFlatTexture(window.Header, HEADER_BACKGROUND)
	ApplyCompactHeaderLayout(window)
	SetFlatTexture(background, WINDOW_BACKGROUND)
	background:SetAlpha(window.GetBackgroundAlpha and window:GetBackgroundAlpha() or 1)
	for key, fontString in pairs(fonts) do
		ApplyFont(fontString, state.fonts[key])
	end
	local separator = EnsureHeaderSeparator(window)
	separator:SetHeight(GetPixel(window))
	separator:Show()
	local scrollBox = window.GetScrollBox and window:GetScrollBox()
	HookScrollBox(scrollBox)
	RebuildOwnerNameMap(scrollBox)
	for entry, owner in pairs(entryNameOwners) do
		if owner == scrollBox then UpdateEntryName(entry, true) end
	end
	local localPlayerEntry = window.GetLocalPlayerEntry and window:GetLocalPlayerEntry()
	if localPlayerEntry then
		entryNameOwners[localPlayerEntry] = scrollBox
		TrackEntry(localPlayerEntry)
	end
	StyleSourceWindow(window.GetSourceWindow and window:GetSourceWindow())
end

local function RestoreWindow(window, state)
	if not window or not state then
		return
	end
	local isSession = window.MinimizeContainer ~= nil
	local background = isSession and window.MinimizeContainer.Background or window.Background
	RestoreTexture(isSession and window.Header or nil, state.header)
	RestoreTexture(background, state.background)
	if isSession then
		RestoreGeometry(window.Header, state.headerGeometry)
		RestoreGeometry(window.SessionTimer, state.controls.timer)
		RestoreGeometry(window.MinimizeButton, state.controls.minimize)
		RestoreGeometry(window.SettingsDropdown, state.controls.settings)
		RestoreGeometry(window.SessionDropdown, state.controls.session)
		RestoreGeometry(window.DamageMeterTypeDropdown, state.controls.type)
		local fonts = GetSessionFonts(window)
		for key, fontString in pairs(fonts) do
			RestoreFont(fontString, state.fonts[key])
		end
	end
	local separator = headerSeparators[window]
	if separator then
		separator:Hide()
	end
end

local function HookWindow(window)
	if not window or hookedWindows[window] then
		return
	end
	hookedWindows[window] = true
	local function Restyle(frame)
		if Feature._enabled then
			StyleSessionWindow(frame)
		end
	end
	for _, method in ipairs({ "SetStyle", "SetTextScale", "SetBackgroundAlpha", "SetMinimized" }) do
		if type(window[method]) == "function" then
			hooksecurefunc(window, method, Restyle)
		end
	end
	if type(window.Refresh) == "function" then
		hooksecurefunc(window, "Refresh", function(frame)
			if not Feature._enabled then return end
			local owner = frame.GetScrollBox and frame:GetScrollBox()
			local _, changed = RebuildOwnerNameMap(owner)
			if changed then
				for entry, entryOwner in pairs(entryNameOwners) do
					if entryOwner == owner then UpdateEntryName(entry, true) end
				end
			end
		end)
	end
	local sourceWindow = window.GetSourceWindow and window:GetSourceWindow()
	if sourceWindow and not hookedWindows[sourceWindow] then
		hookedWindows[sourceWindow] = true
		sourceWindow:HookScript("OnShow", function(frame)
			if Feature._enabled then
				StyleSourceWindow(frame)
			end
		end)
	end
end

local function ForEachSessionWindow(callback)
	local owner = _G.DamageMeter
	if not owner or not owner.ForEachSessionWindow then
		return
	end
	owner:ForEachSessionWindow(callback)
end

local function GetCharacterSizeStore(create)
	local db = _G.BetterUIDB or NS.DB
	if not db then
		return nil, nil, nil
	end
	-- This key existed only in the local, unshipped prototype.
	db.damageMeterNativeWindowSizes = nil
	local name, realm = UnitFullName("player")
	local characterKey = name and (name .. "-" .. (realm or GetRealmName() or "")) or nil
	if not characterKey then
		return nil, nil, nil
	end
	if create then
		db.damageMeterNativeWindowSizesByCharacter = db.damageMeterNativeWindowSizesByCharacter or {}
		db.damageMeterNativeWindowSizesByCharacter[characterKey] = db.damageMeterNativeWindowSizesByCharacter[characterKey] or {}
	end
	local allSizes = db.damageMeterNativeWindowSizesByCharacter
	return allSizes and allSizes[characterKey], allSizes, characterKey
end

local function CleanupCharacterSizeStore(sizes, allSizes, characterKey)
	if sizes and not next(sizes) and allSizes and characterKey then
		allSizes[characterKey] = nil
		local db = _G.BetterUIDB or NS.DB
		if db and not next(allSizes) then
			db.damageMeterNativeWindowSizesByCharacter = nil
		end
	end
end

local function SyncSecondaryWindowSize(window)
	local owner = _G.DamageMeter
	local primary = owner and owner.GetPrimarySessionWindow and owner:GetPrimarySessionWindow()
	if not Feature._enabled or not window or not primary or window == primary then
		return
	end
	local width, height = owner:GetWidth(), owner:GetHeight()
	if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0 then
		return
	end
	local windowName = window.GetName and window:GetName()
	local sizes = GetCharacterSizeStore(true)
	if not windowName or not sizes then
		return
	end
	if not sizes[windowName] then
		sizes[windowName] = {
			width = window:GetWidth(),
			height = window:GetHeight(),
		}
	end
	if window:GetWidth() == width and window:GetHeight() == height then
		return
	end
	syncingWindowSizes = true
	window:SetSize(width, height)
	syncingWindowSizes = false
end

local function RestoreSecondaryWindowSize(window)
	local owner = _G.DamageMeter
	local primary = owner and owner.GetPrimarySessionWindow and owner:GetPrimarySessionWindow()
	if not window then
		return
	end
	local windowName = window and window.GetName and window:GetName()
	local sizes, allSizes, characterKey = GetCharacterSizeStore(false)
	if window == primary then
		if windowName and sizes then
			sizes[windowName] = nil
			CleanupCharacterSizeStore(sizes, allSizes, characterKey)
		end
		return
	end
	local size = windowName and sizes and sizes[windowName]
	if not size or type(size.width) ~= "number" or type(size.height) ~= "number"
		or size.width ~= size.width or size.height ~= size.height
		or size.width < 200 or size.width > 600 or size.height < 120 or size.height > 400 then
		if size and sizes then
			sizes[windowName] = nil
			CleanupCharacterSizeStore(sizes, allSizes, characterKey)
		end
		return
	end
	window:SetSize(size.width, size.height)
	sizes[windowName] = nil
	CleanupCharacterSizeStore(sizes, allSizes, characterKey)
end

local function SyncAllSecondaryWindowSizes()
	if syncingWindowSizes or not Feature._enabled then
		return
	end
	ForEachSessionWindow(SyncSecondaryWindowSize)
end

local function InstallOwnerHook()
	local owner = _G.DamageMeter
	if not owner or ownerHooked then
		return
	end
	ownerHooked = true
	if type(owner.SetupSessionWindow) == "function" then
		hooksecurefunc(owner, "SetupSessionWindow", function(_, _, windowData)
			local window = windowData and windowData.sessionWindow
			if window then
				HookWindow(window)
				if Feature._enabled then
					StyleSessionWindow(window)
					C_Timer.After(0, function()
						if Feature._enabled then
							SyncSecondaryWindowSize(window)
						end
					end)
				else
					RestoreSecondaryWindowSize(window)
				end
			end
		end)
	end
	owner:HookScript("OnSizeChanged", function()
		if Feature._enabled then
			SyncAllSecondaryWindowSizes()
		end
	end)
end

local function StyleAll()
	InstallOwnerHook()
	ForEachSessionWindow(function(window)
		HookWindow(window)
		StyleSessionWindow(window)
	end)
	SyncAllSecondaryWindowSizes()
end

function Feature:Enable()
	if self._enabled then
		StyleAll()
		return
	end
	self._enabled = true
	if _G.DamageMeter then
		StyleAll()
	elseif C_AddOns and C_AddOns.LoadAddOn then
		pcall(C_AddOns.LoadAddOn, "Blizzard_DamageMeter")
		if _G.DamageMeter then
			StyleAll()
		end
	end
end

function Feature:Disable()
	InstallOwnerHook()
	if not self._enabled then
		ForEachSessionWindow(RestoreSecondaryWindowSize)
		return
	end
	self._enabled = false
	RestoreScrollBars()
	for entry, state in pairs(entryStates) do
		RestoreEntry(entry, state)
	end
	for window, state in pairs(windowStates) do
		RestoreWindow(window, state)
	end
	ForEachSessionWindow(RestoreSecondaryWindowSize)
	-- Capture the current native presentation again after any settings changes
	-- made while the feature was disabled.
	entryStates = setmetatable({}, { __mode = "k" })
	enemyEntries = setmetatable({}, { __mode = "k" })
	windowStates = setmetatable({}, { __mode = "k" })
end

function Feature:RefreshClassColors()
	if not self._enabled then return end
	for entry, state in pairs(entryStates) do HookEntry(entry); ApplyEntryColors(entry, state) end
end

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:SetScript("OnEvent", function(_, _, addonName)
	if addonName == "Blizzard_DamageMeter" then
		C_Timer.After(0, function()
			if Feature._enabled then
				StyleAll()
			else
				InstallOwnerHook()
				ForEachSessionWindow(RestoreSecondaryWindowSize)
			end
		end)
	end
end)
