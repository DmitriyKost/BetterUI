local _, NS = ...
local Copy = {}
NS.ChatCopy = Copy
local window, edit, status, scroll, sourceFrame
local MAX_LINES, MAX_BYTES = 2000, 200000
local function Secret(value) return issecretvalue and issecretvalue(value) end
local function Plain(text)
	-- Preserve literal pipes while removing display markup. Keep hyperlink
	-- labels (including typed URLs), never expose encoded Battle.net identities.
	return (text:gsub("||", "\001"):gsub("|H.-|h(.-)|h", "%1")
		:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "[private]")
		:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", "")
		:gsub("|r", ""):gsub("|n", "\n"):gsub("\001", "|"))
end
function Copy:GetText(frame)
	if Secret(frame) or not frame or (frame.IsForbidden and frame:IsForbidden())
		or type(frame.GetNumMessages) ~= "function" or type(frame.GetMessageInfo) ~= "function" then
		return nil, "This chat history is unavailable."
	end
	-- The public getters can encounter inaccessible history storage on reused
	-- or restricted frames. Catch that boundary; secret text is checked separately.
	local ok, count = pcall(frame.GetNumMessages, frame)
	if not ok or Secret(count) or type(count) ~= "number" then return nil, "This chat history is unavailable." end
	local lines, bytes, skipped = {}, 0, 0
	for index = count, math.max(1, count - MAX_LINES + 1), -1 do
		local readable, text = pcall(frame.GetMessageInfo, frame, index)
		if not readable then skipped = skipped + 1; break end
		if Secret(text) then skipped = skipped + 1
		elseif type(text) == "string" then
			text = Plain(text)
			if bytes + #text + 1 > MAX_BYTES then break end
			lines[#lines + 1], bytes = text, bytes + #text + 1
		end
	end
	local ordered = {}
	for index = #lines, 1, -1 do ordered[#ordered + 1] = lines[index] end
	return table.concat(ordered, "\n"), string.format("%d copied lines (of %d buffered); %d unavailable. Snapshot only.", #lines, count, skipped)
end
local function Load(frame)
	local text, message = Copy:GetText(frame)
	if not text then NS.Print(message); return false end
	sourceFrame = frame
	status:SetText(message)
	edit:SetText(text); edit:SetCursorPosition(0)
	scroll:SetVerticalScroll(0)
	edit:SetFocus(); edit:HighlightText()
	return true
end
local function CreateWindow()
	if window then return end
	window = CreateFrame("Frame", "BetterUIChatCopyWindow", UIParent, "BackdropTemplate")
	window:Hide(); window:SetFrameStrata("DIALOG"); window:EnableMouse(true)
	window:SetMovable(true); window:SetClampedToScreen(true)
	window:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
	window:SetBackdropColor(.08, .08, .08, 1); window:SetBackdropBorderColor(0, 0, 0, 1)
	local header = CreateFrame("Button", nil, window)
	header:SetPoint("TOPLEFT", 2, -2); header:SetPoint("TOPRIGHT", -2, -2)
	NS.ReminderStyle.Header(header, "COPY CHAT")
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function() window:StartMoving() end)
	header:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)
	local close = CreateFrame("Button", nil, header, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT"); close:SetScript("OnClick", function() window:Hide() end)
	local help = NS.ReminderStyle.Text(window, "GameFontHighlightSmall")
	help:SetPoint("TOPLEFT", 14, -34); help:SetText("Select text with the mouse, or Ctrl+A; press Ctrl+C to copy.")
	scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 14, -58); scroll:SetPoint("BOTTOMRIGHT", -34, 66)
	edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject(ChatFontNormal or GameFontHighlight)
	edit:SetMaxLetters(MAX_BYTES); edit:SetHeight(1)
	scroll:SetScrollChild(edit)
	scroll:HookScript("OnSizeChanged", function(_, width) edit:SetWidth(math.max(100, width - 4)) end)
	edit:SetScript("OnTextChanged", function(self)
		local _, height = self:GetFont()
		self:SetHeight(math.max(40, self:GetNumLines() * (height or 14) + 16))
		scroll:UpdateScrollChildRect()
	end)
	edit:SetScript("OnCursorChanged", function(_, _, y, _, height)
		local top, view = scroll:GetVerticalScroll(), scroll:GetHeight()
		if -y < top then scroll:SetVerticalScroll(-y)
		elseif -y + height > top + view then scroll:SetVerticalScroll(-y + height - view) end
	end)
	edit:SetScript("OnEscapePressed", function() window:Hide() end)
	status = NS.ReminderStyle.Text(window, "GameFontDisableSmall")
	status:SetPoint("BOTTOMLEFT", 14, 44); status:SetPoint("RIGHT", -14, 0); status:SetJustifyH("LEFT")
	local selectAll = NS.ReminderStyle.Button(window, "Select all", 110, 24)
	selectAll:SetPoint("BOTTOMLEFT", 14, 12)
	selectAll:SetScript("OnClick", function() edit:SetFocus(); edit:HighlightText() end)
	local refresh = NS.ReminderStyle.Button(window, "Refresh snapshot", 150, 24)
	refresh:SetPoint("LEFT", selectAll, "RIGHT", 8, 0)
	refresh:SetScript("OnClick", function() if sourceFrame then Load(sourceFrame) end end)
	window:SetScript("OnHide", function()
		window:StopMovingOrSizing(); edit:ClearFocus(); edit:SetText(""); sourceFrame = nil
	end)
	UISpecialFrames[#UISpecialFrames + 1] = "BetterUIChatCopyWindow"
	Copy.window, Copy.edit = window, edit
end
function Copy:Open(frame)
	frame = frame or SELECTED_CHAT_FRAME or DEFAULT_CHAT_FRAME
	CreateWindow()
	window:SetSize(math.max(280, math.min(760, UIParent:GetWidth() - 40)), math.max(220, math.min(500, UIParent:GetHeight() - 40)))
	window:ClearAllPoints(); window:SetPoint("CENTER")
	edit:SetWidth(math.max(100, window:GetWidth() - 52))
	window:Show()
	if not Load(frame) then window:Hide() end
end
SLASH_BETTERUICOPY1 = "/buicopy"
SlashCmdList.BETTERUICOPY = function() Copy:Open() end
