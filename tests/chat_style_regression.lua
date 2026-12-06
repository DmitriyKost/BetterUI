local root = (arg[1] or "."):gsub("/$", "") .. "/"
local function Read(path) local file = assert(io.open(path)); local text = file:read("*a"); file:close(); return text end
local source = Read(root .. "Modules/Social/ChatStyle.lua")
local combat, hooks, callbacks, objects = false, {}, {}, {}
local function Object()
	local object = { alpha = 0.4, shown = true, scripts = {}, events = {}, file = "Native.ttf", fontHeight = 16, flags = "", textColor = { 1, 0.82, 0, 1 }, horizontal = "LEFT", vertical = "BOTTOM", points = {} }
	function object:GetAlpha() return self.alpha end
	function object:SetAlpha(alpha) self.alpha = alpha end
	function object:CreateTexture() local texture = Object(); texture.parent = self; objects[#objects + 1] = texture; return texture end
	function object:CreateFontString() local label = Object(); label.isFontString = true; label.parent = self; objects[#objects + 1] = label; return label end
	function object:GetFrameLevel() return self.level or 5 end
	function object:SetFrameLevel(value) self.level = value end
	function object:GetFrameStrata() return self.strata or "LOW" end
	function object:SetFrameStrata(value) self.strata = value end
	function object:GetParent() return self.parent end
	function object:SetParent(parent) self.parent = parent end
	function object:EnableMouse(value) self.mouse = value end
	function object:SetClipsChildren(value) self.clips = value end
	function object:SetPoint(...) self.point = { ... }; self.points[#self.points + 1] = self.point end
	function object:ClearAllPoints() self.points = {} end
	function object:GetNumPoints() return self.secretPointCount or #self.points end
	function object:GetPoint(index) return unpack(self.points[index], 1, 5) end
	function object:IsForbidden() return self.forbidden or false end
	function object:SetAllPoints(target) self.target = target end
	function object:SetColorTexture(...) self.color = { ... } end
	function object:SetHeight(height) self.height = height end
	function object:SetSize(width, height) self.width, self.height = width, height end
	function object:SetEnabled(value) self.enabled = value end
	function object:Show() self.shown = true end
	function object:Hide() self.shown = false end
	function object:IsShown() return self.shown end
	function object:IsVisible() return self.shown end
	function object:GetEffectiveAlpha() return self.ignoreAlpha and self.alpha or self.alpha * (self.parent and self.parent:GetEffectiveAlpha() or 1) end
	function object:SetShown(value) self.shown = value end
	function object:SetText(value) self.text = value end
	function object:GetText() return self.text end
	function object:SetWordWrap() end
	function object:SetScript(event, callback) self.scripts[event] = callback end
	function object:RegisterEvent(event) self.events[event] = true end
	function object:UnregisterEvent(event) self.events[event] = nil end
	function object:GetFont() return self.file, self.fontHeight, self.flags end
	function object:GetFontObject() return self.fontObject end
	function object:GetSpacing() return self.spacing or 0 end
	function object:SetSpacing(value) self.spacing = value end
	function object:SetFontObject(font)
		self.fontObject = font; self.file, self.fontHeight, self.flags = font.members[1].file, font.members[1].height, font.members[1].flags
		-- Reproduce native FontObject inheritance resetting text formatting.
		self.horizontal, self.vertical = "CENTER", "MIDDLE"
		self.spacing = 0
	end
	function object:GetJustifyH() return self.horizontal end
	function object:GetJustifyV() return self.vertical end
	function object:SetJustifyH(value) self.horizontal = value end
	function object:SetJustifyV(value) self.vertical = value end
	function object:SetFont(file, height, flags) self.file, self.fontHeight, self.flags = file, height, flags end
	function object:GetTextColor() return unpack(self.textColor) end
	function object:SetTextColor(...)
		self.textColor = { ... }
		if self.isFontString and self.textColor[4] then self.alpha = self.textColor[4] end
	end
	function object:IsIgnoringParentAlpha() return self.ignoreAlpha or false end
	function object:SetIgnoreParentAlpha(value) self.ignoreAlpha = value end
	return object
end
local diagnostics = {}
local ns = { Features = {}, DB = { enableChatStyle = false }, Print = function(text) diagnostics[#diagnostics + 1] = text end }
local env = setmetatable({
	NUM_CHAT_WINDOWS = 3, InCombatLockdown = function() return combat end,
	issecretvalue = function(value) return type(value) == "table" and value.secret end,
	C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end },
	CreateFrame = function(_, _, parent) local frame = Object(); frame.parent = parent; objects[#objects + 1] = frame; return frame end,
	FCF_OpenNewWindow = function() end, FCF_OpenTemporaryWindow = function() end,
	FCF_Close = function() end, FCF_DockUpdate = function() end, FCFDock_SelectWindow = function() end,
	GENERAL_CHAT_DOCK = Object(),
	FCFTab_UpdateColors = function() end, FCF_SetChatWindowFontSize = function() end,
	SystemFont_NamePlateCastBar = { GetFontObjectForAlphabet = function(_, alphabet)
		return { GetFont = function() return alphabet .. ".ttf", 10, "OUTLINE, SLUG" end }
	end },
	CreateFontFamily = function(_, members) return { members = members } end,
	SetCVar = function() error("Chat styling changed routing") end,
	UIParent = Object(),
	GameFontHighlight = { members = { { file = "Native.ttf", height = 14, flags = "" } } },
	GameFontHighlightSmall = { members = { { file = "Native.ttf", height = 12, flags = "" } } },
}, { __index = _G }); env._G = env
for _, name in ipairs({ "Number12Font", "QuestFont_Large", "NumberFont_Outline_Huge" }) do
	local fontName = name
	env[fontName] = { GetFontObjectForAlphabet = function(_, alphabet)
		return { GetFont = function() return fontName .. "-" .. alphabet .. ".ttf", 14, "SLUG" end }
	end }
end
env.hooksecurefunc = function(owner, method, callback)
	if type(owner) == "string" then hooks[owner] = method; return end
	local original = owner[method]
	owner[method] = function(self, ...) original(self, ...); callback(self, ...) end
end
local suffixes = { "Background", "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture",
	"LeftTexture", "RightTexture", "TopTexture", "BottomTexture" }
for index = 1, 3 do
	local frame = Object()
	frame.ScrollBar, frame.ScrollToBottomButton = Object(), Object()
	frame.isDocked = true
	frame.FontStringContainer = Object()
	frame.FontStringContainer:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	frame.FontStringContainer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	frame.isTemporary = index == 2
	if index == 3 then frame.isTemporary = { secret = true } end
	frame.CreateTexture = index == 1 and frame.CreateTexture or function() error("Touched temporary/restricted frame") end
	frame.SetAlpha = function() error("Changed chat frame visibility") end
	if index ~= 1 then frame.GetFont = function() error("Inspected restricted message font") end end
	frame.HasFocus = function() error("Read protected focus") end
	frame.editBox = setmetatable({}, { __index = function() error("Touched chat input") end })
	env["ChatFrame" .. index] = frame
	for _, suffix in ipairs(suffixes) do env["ChatFrame" .. index .. suffix] = Object() end
	local tab = Object()
	tab.parent = env.GENERAL_CHAT_DOCK
	tab.Text = Object()
	local setNativeFont = tab.Text.SetFontObject
	function tab.Text:SetFontObject(font) setNativeFont(self, font); self.alpha = 1 end
	tab.Text:SetText("Window " .. index)
	function tab:SetText(value) self.Text.text = value end
	for _, kind in ipairs({ "Normal", "Highlight", "Disabled" }) do
		local field = kind .. "Font"
		tab[field] = { members = { { file = "Native" .. kind .. ".ttf", height = kind == "Highlight" and 18 or 12, flags = "" } }, GetFont = function(self) return self.members[1].file, self.members[1].height, self.members[1].flags end }
		tab["Get" .. kind .. "FontObject"] = function(self) return self[field] end
		tab["Set" .. kind .. "FontObject"] = function(self, font) self[field] = font; self.Text:SetFontObject(font) end
	end
	for _, key in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }) do
		tab[key] = Object()
	end
	env["ChatFrame" .. index .. "Tab"] = tab
	local editBox = Object()
	editBox.fontHeight = 20 -- Native input size need not match the message pane.
	editBox.HasFocus = function() error("Read protected focus") end
	editBox.GetNumPoints = function() error("Read restricted geometry") end
	editBox.GetText = function() error("Read private input") end
	editBox.header = Object()
	env["ChatFrame" .. index .. "EditBox"] = editBox
	for _, suffix in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
		env["ChatFrame" .. index .. "EditBox" .. suffix] = Object()
	end
end
env.FCFDock_GetSelectedWindow = function() return env.ChatFrame1 end
local load = assert(loadstring(source)); setfenv(load, env); load("BetterUI", ns)
local feature, eventFrame = ns.Features.ChatStyle, objects[1]
local allocations = #objects
feature:Disable()
assert(#objects == allocations and not next(hooks), "Disabled startup installed hooks/regions")
ns.DB.enableChatStyle = true; feature:RefreshSettings()
assert(#callbacks == 1 and eventFrame.events.PLAYER_ENTERING_WORLD, "Startup did not schedule settling unselected tabs")
callbacks[1](); callbacks = {}
assert(env.ChatFrame1Background.alpha == 0 and env.ChatFrame1Tab.Left.alpha == 0)
assert(env.ChatFrame2Background.alpha == 0.4 and env.ChatFrame3Background.alpha == 0.4)
assert(env.ChatFrame1Tab.glow.alpha == 0.4, "Removed native message alert glow")
assert(env.ChatFrame1.fontHeight == 16 and env.ChatFrame1.flags == "OUTLINE, SLUG")
assert(env.ChatFrame1EditBox.fontHeight == env.ChatFrame1.fontHeight and env.ChatFrame1EditBox.file == 'russian.ttf',
	'Input keeps a different size or a Roman-only editable glyph face')
local inputMembers = env.ChatFrame1EditBox.fontObject.members
assert(#inputMembers == 5 and inputMembers[1].alphabet == 'roman' and inputMembers[1].file == inputMembers[2].file
	and inputMembers[3].alphabet == 'korean' and inputMembers[4].alphabet == 'simplifiedchinese'
	and inputMembers[5].alphabet == 'traditionalchinese', 'Input workaround discarded non-Latin family members')
assert(env.ChatFrame1:GetSpacing() == 2 and env.ChatFrame2:GetSpacing() == 0,
	"Message rows lack outline spacing or temporary whisper spacing was changed")
assert(env.ChatFrame1.horizontal == "LEFT" and env.ChatFrame1.vertical == "BOTTOM", "Font setup centered chat messages")
assert(objects[3].height == 28 and objects[3].points[1][1] == "BOTTOMLEFT"
	and objects[3].points[1][2] == objects[2] and objects[3].points[1][3] == "TOPLEFT"
	and objects[3].points[2][1] == "BOTTOMRIGHT" and objects[3].points[2][3] == "TOPRIGHT",
	"Header does not meet the body exactly")
assert(objects[2].points[1][2] == env.ChatFrame1, "Body follows expanding Combat Log background")
assert(objects[2].points[1][5] == 0, "Header includes empty overscan above the message viewport")
local clipping = env.ChatFrame1.FontStringContainer
assert(clipping.points[1][5] == 0 and clipping.points[2][5] == -2,
	"Lower clipping edge lacks descender allowance or top clipping changed")
assert(objects[2].points[2][5] == -2, "Unused bottom body padding still leaves space before input")
assert(env.ChatFrame2.FontStringContainer.points[2][5] == 0, "Changed temporary whisper clipping")
for _, member in ipairs(env.ChatFrame1.fontObject.members) do assert(member.height == 16 and member.flags == "OUTLINE, SLUG") end
local tab = env.ChatFrame1Tab
local label, underline
for _, object in ipairs(objects) do
	if object.target == tab.Text then label = object end
	if object.color and object.color[1] == 1 and object.color[2] == 0.82 then underline = object end
end
assert(label and underline and label.ignoreAlpha and label.alpha == 1 and label.fontHeight == 12)
local headerLayer = label.parent.parent
assert(label.parent ~= tab and headerLayer.parent == env.UIParent and headerLayer.target == tab:GetParent()
	and headerLayer.clips and headerLayer.ignoreAlpha and not label.parent.mouse,
	"Header still inherits the native dock's rendering context")
assert(headerLayer.strata == "MEDIUM" and label.parent.strata == "MEDIUM"
	and env.ChatFrame1:GetFrameStrata() == "LOW", "Visual header remains in the attenuated LOW rendering layer")
env.GENERAL_CHAT_DOCK:SetAlpha(0.1)
assert(headerLayer:GetEffectiveAlpha() == 1 and label.parent:GetEffectiveAlpha() == 1,
	"Native dock attenuation affects independent header layer")
local headerFont = label.fontHeight
feature:SetHoverOpacity(0)
assert(headerLayer.alpha == 0 and label.fontHeight == headerFont, 'Hover fade rebuilt or restyled chat labels')
assert(label:GetEffectiveAlpha() == 0, 'Ignore-parent-alpha tab label remained visible after hover fade')
feature:Apply() -- Native startup/docking styling after the fade has settled.
assert(label:GetEffectiveAlpha() == 0, 'Late startup tab color reset made settled hidden chat visible')
feature:SetHoverOpacity(.4)
assert(headerLayer.alpha == .4)
assert(label:GetEffectiveAlpha() == .4, 'Tab opacity compounded instead of following hover directly')
feature:SetHoverOpacity(1)
assert(headerLayer:GetEffectiveAlpha() == 1)
env.GENERAL_CHAT_DOCK:Hide()
assert(not headerLayer.shown, "Independent header ignores native container visibility")
env.GENERAL_CHAT_DOCK:Show()
assert(headerLayer.shown, "Independent header did not follow container Show")
assert(underline.parent == label.parent and label.parent.level > tab:GetFrameLevel()
	and label.parent.level > env.ChatFrame1:GetFrameLevel())
tab:SetAlpha(0.1)
assert(label.parent.ignoreAlpha and label.alpha == 1 and underline.alpha == 1,
	"Native tab fade can dim the selected highlight")
assert(not tab.Text.shown and label.text == "Window 1", "Native text was not replaced visually")
assert(underline.shown and underline.height == 2, "Initially selected tab has no highlight")
tab:Hide()
assert(not label.parent.shown, "Independent header remains visible over a hidden tab")
tab:Show()
assert(label.parent.shown, "Independent header did not follow native tab Show")
assert(label.textColor[1] == 1 and label.textColor[2] == 0.82 and label.textColor[3] == 0.20,
	"Selected tab text is not bright gold")
local beforeDiagnostics = #objects
feature:PrintDiagnostics()
assert(#objects == beforeDiagnostics and #diagnostics == 5 and diagnostics[2]:find("nativeSelected=true", 1, true)
	and diagnostics[3]:find("RGBA=1.000,0.820,0.200,1.000", 1, true), "Live diagnostics missing selection/alpha/color evidence")
assert(tab.NormalFont ~= tab.HighlightFont, "Skin changed native button font objects")
local lateHighlight = { members = { { file = "LateNativeHighlight.ttf", height = 20, flags = "" } } }
tab:SetHighlightFontObject(lateHighlight)
assert(tab.Text.fontHeight == 20, "Failed to reproduce native setup after initial styling")
assert(label.fontHeight == 12, "Late native initialization changed the visible label")
assert(not tab.Text.shown and tab.Text.alpha == 1, "Font inheritance exposed native label beneath addon text")
tab.Text:Show()
assert(not tab.Text.shown and label.shown, "Native Show escaped label suppression")
for _ = 1, 10 do eventFrame.scripts.OnEvent(eventFrame, "UPDATE_CHAT_WINDOWS") end
eventFrame.scripts.OnEvent(eventFrame, "PLAYER_ENTERING_WORLD")
assert(#callbacks == 1, "Setup events were not coalesced")
callbacks[1](); callbacks = {}
assert(label.fontHeight == 12 and tab.HighlightFont == lateHighlight,
	"Unselected tab needed its first click to get the correct font")
for _, kind in ipairs({ "Normal", "Highlight", "Disabled" }) do
	tab.Text:SetFontObject(tab[kind .. "Font"])
	assert(label.fontHeight == 12, "Hover/selected state changed visible tab text size")
end
tab:SetText("Renamed tab")
assert(label.text == "Renamed tab", "Button:SetText did not update addon label")
tab.Text:SetText("Direct label")
assert(label.text == "Direct label", "FontString:SetText did not update addon label")
tab:SetText({ secret = true })
assert(not label.shown and tab.Text.shown, "Restricted label did not fall back to native rendering")
tab:SetText("Readable again")
assert(label.shown and not tab.Text.shown and label.text == "Readable again")
assert(env.ChatFrame1EditBoxLeft.alpha == 0 and env.ChatFrame1EditBox.fontHeight == 16)
local inputPanel
for _, object in ipairs(objects) do
	if object.color and object.color[1] == 0.10 and object.color[4] == 0.85 then inputPanel = object end
end
assert(inputPanel and inputPanel.height == 28 and not inputPanel.target, "Input panel lacks padding for descenders/outline")
assert(objects[3].height == inputPanel.height, "Header and input heights differ")
assert(inputPanel.points[1][1] == "TOPLEFT" and inputPanel.points[1][2] == objects[2]
	and inputPanel.points[1][3] == "BOTTOMLEFT" and inputPanel.points[1][5] == 0
	and inputPanel.points[2][1] == "TOPRIGHT" and inputPanel.points[2][2] == objects[2]
	and inputPanel.points[2][3] == "BOTTOMRIGHT" and inputPanel.points[2][5] == 0,
	"Input panel does not share the body edges without a gap")
assert(not source:find("state.separator", 1, true) and not source:find("state.inputLine", 1, true),
	"Black panel separator was reintroduced")
assert(env.ChatFrame1EditBox.header.flags == "OUTLINE, SLUG" and env.ChatFrame2EditBox.header.flags == "")
assert(env.ChatFrame2EditBoxLeft.alpha == 0.4 and env.ChatFrame3EditBoxLeft.alpha == 0.4)
env.ChatFrame1Tab.Text:SetTextColor(1, 0.82, 0, 1)
hooks.FCFTab_UpdateColors(env.ChatFrame1Tab, false)
assert(label.textColor[1] == 0.85 and label.textColor[3] == 0.85 and not underline.shown)
hooks.FCFTab_UpdateColors(tab, true)
assert(underline.shown and label.textColor[1] == 1 and label.textColor[2] == 0.82,
	"Selected tab highlight did not track native selection")
allocations = #objects
env.ChatFrame1Background:SetAlpha(0.7)
assert(env.ChatFrame1Background.alpha == 0 and objects[2].alpha == 0.7, "Native opacity did not reach skin")
for _ = 1, 20 do hooks.FCF_DockUpdate() end
assert(#callbacks == 1, "Dock burst did not coalesce")
callbacks[1](); callbacks = {}
assert(#objects == allocations, "Repeated styling leaked regions")
assert(env.ChatFrame1:GetSpacing() == 2, "Repeated styling accumulated extra line spacing")
local unknownClip = Object(); unknownClip.secretPointCount = { secret = true }
env.ChatFrame1.FontStringContainer = unknownClip
feature:Apply()
assert(clipping.points[2][5] == 0 and #unknownClip.points == 0,
	"Restricted clipping snapshot was queried/mutated or superseded container was not restored")
env.ChatFrame1.FontStringContainer = clipping
feature:Apply()
assert(clipping.points[2][5] == -2)
env.ChatFrame1Background:SetPoint("TOPLEFT", env.ChatFrame1, "TOPLEFT", -2, 27)
-- Top-level chat selection can raise the window above the tab dock while
-- leaving a custom child overlay's original explicit frame level stale.
env.ChatFrame1:SetFrameLevel(40)
env.ChatFrame1:SetFrameStrata("MEDIUM")
hooks.FCFDock_SelectWindow()
callbacks[1](); callbacks = {}
assert(label.parent.level > 40, "Selected window header still renders above the label/highlight")
assert(label.parent.strata == "MEDIUM" and tab:GetFrameStrata() == "LOW",
	"Header in a higher strata can still dim the custom tab label")
assert(objects[3].height == inputPanel.height and objects[3].points[1][2] == objects[2],
	"Combat Log background expansion broke the joined header/body")
assert(env.ChatFrame1.horizontal == "LEFT" and env.ChatFrame1.vertical == "BOTTOM")
local newContainer = Object()
local beforeReparent = #objects
tab:SetParent(newContainer)
assert(not label.parent.shown and #callbacks == 1, "Reparented tab retained an overlay in its old container")
callbacks[1](); callbacks = {}
assert(label.parent.parent.target == newContainer and label.parent.parent.parent == env.UIParent and label.parent.shown,
	"Independent header did not follow native docking/clipping container")
assert(#objects == beforeReparent + 1, "Docking allocated more than one cached independent clip layer")
allocations = #objects
local viewport, scrollChild = Object(), Object()
viewport.GetScrollChild = function() return scrollChild end
env.GENERAL_CHAT_DOCK.scrollFrame = viewport
tab:SetParent(scrollChild); callbacks[1](); callbacks = {}
assert(label.parent.parent.target == viewport and label.parent.parent.clips,
	"Scrollable tabs are clipped to full scroll child instead of native viewport")
allocations = #objects
env.ChatFrame1:SetFont("roman.ttf", 18, "OUTLINE")
hooks.FCF_SetChatWindowFontSize(nil, env.ChatFrame1)
callbacks[1](); callbacks = {}
assert(env.ChatFrame1.fontHeight == 18 and env.ChatFrame1.flags == "OUTLINE, SLUG", "Native size change did not reach family")
combat = true
eventFrame.scripts.OnEvent(eventFrame, "UPDATE_FLOATING_CHAT_WINDOWS")
assert(#callbacks == 0, "Combat setup events scheduled avoidable wakeups")
env.ChatFrame1Background:SetAlpha(0.6)
assert(feature._pending and env.ChatFrame1Background.alpha == 0.6)
ns.DB.enableChatStyle = false; feature:RefreshSettings()
assert(not eventFrame.events.UPDATE_CHAT_WINDOWS and not eventFrame.events.PLAYER_ENTERING_WORLD, "Disabled skin retained setup listeners")
assert(feature._pending and eventFrame.events.PLAYER_REGEN_ENABLED)
env.ChatFrame1Background:SetAlpha(0.6)
assert(env.ChatFrame1Background.alpha == 0.6, "Disabled skin continues enforcing native opacity")
-- Native font restoration may refresh its tab text synchronously. Once the
-- feature is disabled, permanent hooks must not hide the native text again.
local nativeSetFont, restorationRefreshes = env.ChatFrame1.SetFont, 0
function env.ChatFrame1:SetFont(...)
	nativeSetFont(self, ...)
	if not feature._enabled then
		restorationRefreshes = restorationRefreshes + 1
		tab.Text:Show()
		assert(tab.Text.shown, "Disabled chat hook re-entered native label suppression during font restoration")
		tab:SetText("Restored native tab")
	end
end
combat = false; eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(restorationRefreshes == 1)
assert(env.ChatFrame1Background.alpha == 0.6 and env.ChatFrame1Tab.Left.alpha == 0.4)
assert(env.ChatFrame1.file == "Native.ttf" and env.ChatFrame1.fontHeight == 18 and env.ChatFrame1.flags == "")
assert(env.ChatFrame1:GetSpacing() == 0, "Disabling did not restore native message spacing")
assert(clipping.points[1][5] == 0 and clipping.points[2][5] == 0,
	"Native clip bounds were not restored after combat-deferred disabling")
assert(env.ChatFrame1.horizontal == "LEFT" and env.ChatFrame1.vertical == "BOTTOM")
assert(tab.HighlightFont == lateHighlight and tab.NormalFont.members[1].height == 12, "Latest native button fonts did not restore")
assert(tab.Text.shown and not label.shown and not underline.shown)
assert(env.ChatFrame1EditBoxLeft.alpha == 0.4 and env.ChatFrame1EditBox.file == "Native.ttf")
assert(not eventFrame.events.PLAYER_REGEN_ENABLED and not feature._pending)
ns.DB.enableChatStyle = true; feature:RefreshSettings()
callbacks[1](); callbacks = {}
env.ChatFrame1.isTemporary = true
hooks.FCF_OpenTemporaryWindow(); callbacks[1](); callbacks = {}
assert(env.ChatFrame1Background.alpha == 0.6, "Reused temporary frame retained skin")
for index = 2, 4 do assert(not objects[index].shown, "Reused temporary frame retained custom region") end
env.ChatFrame1.isTemporary = false
hooks.FCF_OpenNewWindow(); callbacks[1](); callbacks = {}
assert(env.ChatFrame1Background.alpha == 0 and #objects == allocations)
hooks.FCF_Close(); feature:Disable(); callbacks[1]()
assert(env.ChatFrame1Background.alpha == 0.6 and not feature._enabled, "Stale callback restored disabled skin")
feature:Enable(); callbacks[1](); callbacks = {}
feature:ToggleFontProbe()
local comparison
for _, object in ipairs(objects) do if object.strata == "TOOLTIP" then comparison = object end end
assert(comparison and comparison.shown and comparison.mouse == false, "Visual comparison is missing or intercepts input")
feature:ToggleFontProbe()
assert(not comparison.shown, "Visual comparison toggle did not hide")
feature:ToggleFontProbe(); feature:Disable()
assert(not comparison.shown, "Disabling skin retained temporary comparison")
env.ChatFrame1:SetSpacing(3)
feature:Enable(); callbacks[1](); callbacks = {}
assert(env.ChatFrame1:GetSpacing() == 5, "Existing nonzero native spacing was not preserved plus outline allowance")
feature:Apply()
assert(env.ChatFrame1:GetSpacing() == 5)
feature:Disable()
assert(env.ChatFrame1:GetSpacing() == 3, "Nonzero native spacing did not restore")
local secretSpacing = { secret = true }
env.ChatFrame1:SetSpacing(secretSpacing)
feature:Enable(); callbacks[1](); callbacks = {}
assert(env.ChatFrame1:GetSpacing() == secretSpacing and env.ChatFrame1.file == "Native.ttf",
	"Unknown spacing did not preserve native message font/layout")
feature:Disable()
assert(env.ChatFrame1:GetSpacing() == secretSpacing)
env.ChatFrame1:SetSpacing(0)
ns.DB.chatFont = "arial"
feature:Enable(); callbacks[1](); callbacks = {}
assert(env.ChatFrame1.file == "Number12Font-roman.ttf" and env.ChatFrame1.fontHeight == 18
	and label.file == "Number12Font-roman.ttf" and label.fontHeight == 12
	and env.ChatFrame1EditBox.file == "Number12Font-russian.ttf" and env.ChatFrame1EditBox.fontHeight == 18, "Font choice did not reach all chat typography")
local arialFamily = label.fontObject
for _, member in ipairs(arialFamily.members) do assert(member.height == 12 and member.flags:find("SLUG", 1, true)) end
combat = true; ns.DB.chatFont = "morpheus"; feature:RefreshSettings()
assert(label.fontObject == arialFamily, "Combat font selection applied immediately")
combat = false; eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(label.file == "QuestFont_Large-roman.ttf" and env.ChatFrame1.fontHeight == 18)
ns.DB.chatFont = "arial"; feature:RefreshSettings(); callbacks[1](); callbacks = {}
assert(label.fontObject == arialFamily, "Font family cache was not reused")
ns.DB.chatFont = "invalid"; feature:RefreshSettings(); callbacks[1](); callbacks = {}
assert(feature:GetFontKey() == "default" and label.file == "roman.ttf", "Unknown saved font did not fall back")
feature:Disable()
assert(env.ChatFrame1.file == "Native.ttf" and env.ChatFrame1:GetSpacing() == 0)
local beforeToggles = #objects
for _ = 1, 5 do
	ns.DB.enableChatStyle = true; feature:RefreshSettings()
	local work = callbacks; callbacks = {}; for _, callback in ipairs(work) do callback() end
	ns.DB.enableChatStyle = false; feature:RefreshSettings()
	assert(not feature._enabled and tab.Text.shown and not label.shown and not underline.shown)
	assert(env.ChatFrame1.file == "Native.ttf" and env.ChatFrame1:GetSpacing() == 0)
end
assert(#objects == beforeToggles, "Repeated toggles allocate new regions or hooks")
assert(not source:find("CHAT_MSG_") and not source:find("SetCVar") and not source:find("NewTicker")
	and not source:find("HookScript") and not source:find("HasFocus"), "Chat skin touches forbidden lifecycle paths")
print("PASS chat style: UIParent header/clipping mirror, selection, joined panels, descender allowance/secret-safe restoration, alignment, fonts and routing isolation")

-- Execute the real panel prefix and section constructor together. Isolated
-- control tests cannot catch a section inserted before panel initialization.
local settings = Read(root .. "Core/Settings.lua")
local sectionStart = assert(settings:find("local function CreateCollapsibleSection", 1, true))
local buildStart = assert(settings:find("local function BuildPanelUI", sectionStart, true))
local buildEnd = assert(settings:find('\n\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "continuousResources"', buildStart, true))
local function Widget()
	local object = Object()
	object.CreateFontString = Widget; object.CreateTexture = Widget
	function object:SetText(text) self.text = text end
	function object:SetWidth(width) self.width = width end
	function object:SetJustifyH() end
	function object:SetShown(shown) self.shown = shown end
	function object:GetHeight() return self.height or 0 end
	function object:ClearAllPoints() end
	return object
end
local panel, settingsRoot = {}, Widget()
local saved = { enableChatStyle = false }
ns.DB.enableChatStyle = false
local fontButton, menuChoices
local reloads = 0
local uiEnv = setmetatable({
	InCombatLockdown = function() return combat end,
	ReloadUI = function() reloads = reloads + 1 end,
	CreateFrame = function(_, _, _, template)
		local widget = Widget()
		if template == "UIPanelButtonTemplate" then fontButton = widget end
		return widget
	end, CreateScrollableContent = function() return settingsRoot end,
	MenuUtil = { CreateContextMenu = function(_, build)
		menuChoices = {}
		build(nil, { CreateTitle = function() end, CreateRadio = function(_, name, selected, choose)
			menuChoices[#menuChoices + 1] = { name = name, selected = selected, choose = choose }
		end })
	end },
	SECTION_HEADER_HEIGHT = 24, SECTION_CONTENT_OFFSET = 28, SECTION_SPACING = 8, SECTION_SPECS = {},
	LEGACY_SECTION_KEYS = {}, BetterUIDB = saved, ADDON_NAME = "BetterUI", NS = ns,
	CreateCheckbox = function(_, _, _, key, _, _, changed)
		assert(panel._buiSections and panel._buiRefreshSectionLayout, "Section was constructed before panel layout initialization")
		return { key = key, changed = changed, SetChecked = function(self, value) self.checked = value end }
	end,
	ResourceNote = function(_, _, y, height) return y - height end,
	SetCheckboxEnabled = function(check, value) check.enabled = value end,
}, { __index = _G }); uiEnv._G = uiEnv
local prefix = settings:sub(sectionStart, buildStart - 1) .. settings:sub(buildStart, buildEnd - 1)
	.. "\nend\nreturn BuildPanelUI"
local construct = assert(loadstring(prefix)); setfenv(construct, uiEnv)
construct()(panel)
assert(#panel._buiSections == 1 and panel._buiSections[1].key == "chat")
assert(#panel._buiChecks == 2 and panel._buiChecks[1].key == "enableChatStyle"
	and panel._buiChecks[2].key == 'chatHideScrollBar' and not panel._buiChecks[2].enabled)
assert(panel._buiSections[1].collapsed and saved.settingsCollapsedSections == nil)
assert(fontButton and not fontButton.enabled and ns.DB.chatFont == "invalid",
	"Building font selector enabled a disabled control or changed saved preference")
ns.DB.enableChatStyle = true
panel._buiRefreshChatEnabledState()
assert(fontButton.enabled and not feature._enabled, "Read-only font refresh restyled chat")
assert(panel._buiChecks[2].enabled and not panel._buiChecks[2].checked)
fontButton.scripts.OnClick(fontButton)
assert(#menuChoices == 4 and menuChoices[1].selected() and menuChoices[2].name == "Arial Narrow")
menuChoices[2].choose()
callbacks[1](); callbacks = {}
assert(ns.DB.chatFont == "arial" and fontButton.text == "Arial Narrow" and menuChoices[2].selected()
	and label.file == "Number12Font-roman.ttf", "Font menu did not save/apply selected choice")
local scrollbarFont = env.ChatFrame1.fontObject
ns.DB.chatHideScrollBar = true; panel._buiChecks[2].changed()
assert(env.ChatFrame1.ScrollBar.alpha == 0 and env.ChatFrame1.fontObject == scrollbarFont,
	'Chat scrollbar checkbox refreshed/restored fonts instead of just scrollbar visuals')
ns.DB.chatHideScrollBar = false; panel._buiChecks[2].changed()
assert(env.ChatFrame1.ScrollBar.alpha == .4, 'Chat scrollbar checkbox did not restore native opacity live')
ns.DB.enableChatStyle = false
local beforeDisableFont = env.ChatFrame1.file
panel._buiChecks[1].changed()
assert(reloads == 1 and feature._enabled and env.ChatFrame1.file == beforeDisableFont,
	"Turning chat styling off restores native font objects live instead of requesting a UI reload")
panel._buiRefreshChatEnabledState()
assert(not fontButton.enabled and ns.DB.chatFont == "arial", "Disabling cleared font preference")
assert(not panel._buiChecks[2].enabled, 'Chat scrollbar option remained enabled with parent styling off')
feature:Disable()
print("PASS chat settings: real panel/section construction order, visible registered section, read-only saved state")

-- Dynamic pop-outs use names above NUM_CHAT_WINDOWS and recycle the same
-- native frame for different recipients. Input contents/clip geometry must
-- remain untouched and native fonts must never be restored live on release.
local function Whisper(index, chatType)
	local name = "ChatFrame" .. index
	local frame = Object()
	frame.isTemporary, frame.inUse, frame.chatType, frame.isDocked = true, true, chatType, true
	frame.ScrollBar, frame.ScrollToBottomButton = Object(), Object()
	frame.GetMessageInfo = function() error("Read private whisper history") end
	frame.SetFont = function() error("Restored temporary message font live") end
	frame.FontStringContainer = Object()
	frame.FontStringContainer.GetNumPoints = function() error("Read temporary clip geometry") end
	env[name] = frame
	for _, suffix in ipairs(suffixes) do env[name .. suffix] = Object() end
	local tab = Object(); tab.parent = env.GENERAL_CHAT_DOCK; tab.Text = Object()
	tab.Text:SetText("Whisper " .. index)
	function tab:SetText(value) self.Text.text = value end
	for _, key in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }) do tab[key] = Object() end
	tab.conversationIcon = Object()
	env[name .. "Tab"] = tab
	local input = Object(); input.header = Object()
	input.SetFont = function() error("Restored temporary input font live") end
	input.GetNumPoints = function() error("Read temporary input geometry") end
	input.GetText = function() error("Read whisper input") end
	input.HasFocus = function() error("Read whisper input focus") end
	input.header.SetFont = function() error("Restored temporary recipient font live") end
	env[name .. "EditBox"] = input
	for _, suffix in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do env[name .. "EditBox" .. suffix] = Object() end
	return frame, tab, input
end
local function DrainChat()
	local work = callbacks; callbacks = {}; for _, callback in ipairs(work) do callback() end
	assert(#callbacks == 0, "Temporary styling created a recurring callback")
end
local whisper, whisperTab, whisperInput = Whisper(11, "WHISPER")
local battleNet, battleTab = Whisper(12, "BN_WHISPER")
local unsupported = Whisper(13, "PET_BATTLE_COMBAT_LOG")
unsupported.CreateTexture = function() error("Styled non-whisper temporary window") end
env.CHAT_FRAMES = { "ChatFrame1", "ChatFrame11", "ChatFrame11", "ChatFrame12", "ChatFrame13", { secret = true } }
ns.DB.enableChatStyle = false
feature:RefreshSettings(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0.4, "Disabled chat styling touched temporary windows")
ns.DB.enableChatStyle = true; feature:RefreshSettings(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0 and env.ChatFrame12Background.alpha == 0,
	"Character/Battle.net pop-outs above the regular frame range were not styled")
assert(env.ChatFrame13Background.alpha == 0.4)
assert(whisperInput.file == "Number12Font-russian.ttf" and whisper.file == "Number12Font-roman.ttf"
	and whisperInput.header.file == "Number12Font-roman.ttf" and whisper.fontHeight == 16
	and whisperInput.fontHeight == 16 and whisper.horizontal == "LEFT" and whisper:GetSpacing() == 2)
local whisperLabel
for _, object in ipairs(objects) do if object.target == whisperTab.Text then whisperLabel = object end end
assert(whisperLabel and whisperLabel.text == "Whisper 11" and not whisperTab.Text.shown)
assert(whisperTab.glow.alpha == 0.4 and whisperTab.conversationIcon.alpha == 0.4,
	"Whisper skin altered native conversation/unread artwork")
local allocated = #objects
local fontBeforeScrollbar = whisper.fontObject
ns.DB.chatHideScrollBar = true; feature:RefreshScrollbarSettings()
for _, frame in ipairs({ env.ChatFrame1, whisper, battleNet }) do
	assert(frame.ScrollBar.alpha == 0 and frame.ScrollBar.shown and frame.ScrollToBottomButton.alpha == .4
		and frame.ScrollToBottomButton.shown, 'Hiding slider changed native visibility/jump-to-bottom behavior')
end
assert(whisper.fontObject == fontBeforeScrollbar and #objects == allocated, 'Scrollbar toggle rebuilt typography/regions')
combat = true
whisper.ScrollBar:SetAlpha(.6); battleNet.ScrollBar:SetAlpha(.8)
assert(whisper.ScrollBar.alpha == 0 and battleNet.ScrollBar.alpha == 0, 'Native combat fades exposed hidden scrollbars')
whisper.ScrollBar:SetAlpha({ secret = true })
assert(whisper.ScrollBar.alpha == 0, 'Restricted fade bypassed cosmetic masking')
combat = false
ns.DB.chatHideScrollBar = false; feature:RefreshScrollbarSettings()
assert(whisper.ScrollBar.alpha == .6 and battleNet.ScrollBar.alpha == .8, 'Unchecking did not restore latest public native alpha')
whisper.ScrollBar:SetAlpha(.3); assert(whisper.ScrollBar.alpha == .3)
ns.DB.chatHideScrollBar = true; feature:RefreshScrollbarSettings()
whisper.chatType = "BN_WHISPER"; whisperTab:SetText("Reused conversation")
hooks.FCF_OpenTemporaryWindow(); DrainChat()
assert(#objects == allocated and whisperLabel.text == "Reused conversation", "Reused pop-out leaked regions or retained its old label")
whisper.file, whisper.fontHeight = "CopiedNative.ttf", 18
whisperInput.file, whisperInput.fontHeight = "CopiedInput.ttf", 18
ns.DB.chatFont = "morpheus"; feature:RefreshSettings(); DrainChat()
assert(whisper.file == "QuestFont_Large-roman.ttf" and whisper.fontHeight == 18
	and whisperInput.file == "QuestFont_Large-russian.ttf" and whisperInput.fontHeight == 18,
	"Chat font choice or native copied size did not reach temporary typography")
whisper.fontHeight = 20; hooks.FCF_SetChatWindowFontSize(nil, whisper); DrainChat()
assert(whisper.fontHeight == 20 and whisper.file == "QuestFont_Large-roman.ttf")
local undockedParent = Object()
whisperTab:SetParent(undockedParent); DrainChat()
assert(whisperLabel.parent.parent.target == undockedParent)
whisperTab:Hide(); assert(not whisperLabel.parent.shown)
whisperTab:Show(); assert(whisperLabel.parent.shown)
allocated = #objects
whisperTab:SetText({ secret = true })
assert(not whisperLabel.shown and whisperTab.Text.shown, "Restricted whisper title did not retain native rendering")
whisperTab:SetText("Public again")
assert(whisperLabel.shown and not whisperTab.Text.shown)
whisper.inUse = false; hooks.FCF_Close(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0.4 and not whisperLabel.parent.shown and whisperTab.Text.shown,
	"Released temporary frame retained its artwork/tab replacement")
assert(whisper.ScrollBar.alpha == .3, 'Released whisper retained its hidden scrollbar state')
whisper.inUse = true; hooks.FCF_OpenTemporaryWindow(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0 and #objects == allocated)
assert(whisper.ScrollBar.alpha == 0, 'Reused whisper did not restore selected scrollbar suppression')
ns.DB.chatHideScrollBar = false; feature:RefreshScrollbarSettings()
whisper.chatType = "PET_BATTLE_COMBAT_LOG"; hooks.FCF_OpenTemporaryWindow(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0.4 and whisper.file == "QuestFont_Large-roman.ttf")
whisper.chatType = "WHISPER"; hooks.FCF_OpenTemporaryWindow(); DrainChat()
whisper.inUse = { secret = true }; feature:Apply()
assert(env.ChatFrame11Background.alpha == 0.4, "Restricted pool state was treated as eligible")
whisper.inUse = true; feature:Apply()
ns.DB.enableChatStyle = false
local beforeWhisperOff = whisper.file
panel._buiChecks[1].changed()
assert(reloads == 2 and whisper.file == beforeWhisperOff and env.ChatFrame11Background.alpha == 0,
	"Unified chat off-toggle attempted live font restoration instead of requesting reload")
-- In this isolated fixture ReloadUI does not actually rebuild Lua. Exercise
-- lifecycle cleanup separately to ensure closing/pooled reuse never SetFont.
feature:RefreshSettings(); DrainChat()
assert(env.ChatFrame11Background.alpha == 0.4 and env.ChatFrame12Background.alpha == 0.4)
assert(env.ChatFrame1Background.alpha == 0.6, "Unified disable did not restore permanent chat")
ns.DB.enableChatStyle = true; feature:RefreshSettings(); DrainChat()
combat = true
local combatWhisper = Whisper(14, "WHISPER"); env.CHAT_FRAMES[#env.CHAT_FRAMES + 1] = "ChatFrame14"
combatWhisper.GetFont = function() return { secret = true }, 16, "" end
combatWhisper.SetFontObject = function() error("Styled restricted temporary font") end
env.ChatFrame14EditBox.GetFont = combatWhisper.GetFont
env.ChatFrame14EditBox.SetFontObject = combatWhisper.SetFontObject
env.ChatFrame14EditBox.header.GetFont = combatWhisper.GetFont
env.ChatFrame14EditBox.header.SetFontObject = combatWhisper.SetFontObject
allocated = #objects
hooks.FCF_OpenTemporaryWindow()
assert(feature._pending and #callbacks == 0 and #objects == allocated and env.ChatFrame14Background.alpha == 0.4)
combat = false; eventFrame.scripts.OnEvent(eventFrame, "PLAYER_REGEN_ENABLED")
assert(env.ChatFrame14Background.alpha == 0 and not feature._pending)
local combatLabel
for _, object in ipairs(objects) do if object.target == env.ChatFrame14Tab.Text then combatLabel = object end end
combatWhisper.forbidden = true
combatWhisper.GetFrameLevel = function() error("Read forbidden temporary frame") end
feature:Apply()
assert(combatLabel and not combatLabel.parent.shown)
feature:Disable()
assert(env.ChatFrame11Background.alpha == 0.4 and env.ChatFrame12Background.alpha == 0.4)
print("PASS unified chat: normal and pop-out fonts, native sizes, no temporary font restoration, restricted input/typography, dynamic reuse, combat deferral and reload-on-disable")
