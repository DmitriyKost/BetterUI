local root = (arg[1] or '.') .. '/'
local secret = {}
local objects = {}
local function Object()
	local o = { scripts = {}, shown = true, width = 700, height = 400, text = '' }; objects[#objects + 1] = o
	function o:SetScript(event, callback) self.scripts[event] = callback end
	function o:HookScript(event, callback) self.scripts[event] = callback end
	function o:SetText(text) self.text = text; if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
	function o:SetSize(w, h) self.width, self.height = w, h end
	function o:GetWidth() return self.width end
	function o:GetHeight() return self.height end
	function o:SetHeight(value) self.height = value end
	function o:GetFont() return 'native.ttf', 14 end
	function o:GetNumLines() return 1 + select(2, self.text:gsub('\n', '\n')) end
	function o:Show() self.shown = true end
	function o:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
	function o:SetFocus() self.focused = true end
	function o:ClearFocus() self.focused = false end
	function o:HighlightText() self.highlighted = true end
	function o:SetVerticalScroll(value) self.offset = value end
	function o:GetVerticalScroll() return self.offset or 0 end
	return setmetatable(o, { __index = function(_, method)
		if method:match('^Set') or method:match('^Register') or method:match('^Enable') or method == 'ClearAllPoints'
			or method == 'StopMovingOrSizing' or method == 'UpdateScrollChildRect' then return function() end end
	end })
end
local prints = {}
local ns = { Print = function(message) prints[#prints + 1] = message end,
	ReminderStyle = { Header = function() end, Text = Object, Button = Object } }
local env = setmetatable({ CreateFrame = Object, UIParent = Object(), UISpecialFrames = {}, SlashCmdList = {},
	issecretvalue = function(value) return value == secret end }, { __index = _G })
local loader = assert(loadfile(root .. 'Modules/Social/ChatCopy.lua')); setfenv(loader, env); loader('BetterUI', ns)
local lines = {
	'|cff00ff00Alice|r: |Hitem:123|h[Some item]|h https://example.com',
	'Привет |cnNORMAL_FONT_COLOR:world|r |Ttexture:16|t|Aatlas:16:16|a literal ||cffffffff',
	secret,
	'|Kq123|k: hello',
}
local frame = { IsForbidden = function() return false end, GetNumMessages = function() return #lines end,
	GetMessageInfo = function(_, index) return lines[index] end }
local text, status = ns.ChatCopy:GetText(frame)
assert(text == 'Alice: [Some item] https://example.com\nПривет world  literal |cffffffff\n[private]: hello', text)
assert(status:find('3 copied lines', 1, true) and status:find('1 unavailable', 1, true))
assert(ns.ChatCopy:GetText({ IsForbidden = function() return true end }) == nil)
assert(ns.ChatCopy:GetText({ GetNumMessages = function() return secret end, GetMessageInfo = function() error('Queried after secret count') end }) == nil)
assert(ns.ChatCopy:GetText({ GetNumMessages = function() error('forbidden history table') end, GetMessageInfo = function() end }) == nil)
local initial = #objects
env.SELECTED_CHAT_FRAME = frame; env.SlashCmdList.BETTERUICOPY()
assert(ns.ChatCopy.window.shown and ns.ChatCopy.edit.text == text and ns.ChatCopy.edit.focused and ns.ChatCopy.edit.highlighted)
assert(#env.UISpecialFrames == 1 and #objects > initial)
local allocated = #objects
ns.ChatCopy.edit.scripts.OnEscapePressed(); assert(not ns.ChatCopy.window.shown and ns.ChatCopy.edit.text == '' and not ns.ChatCopy.edit.focused)
lines = { 'new pooled conversation' }; ns.ChatCopy:Open(frame)
assert(#objects == allocated and #env.UISpecialFrames == 1 and ns.ChatCopy.edit.text == lines[1], 'Reopen retained old whisper or allocated another window')
local huge = { GetNumMessages = function() return 5000 end, GetMessageInfo = function(_, index) return tostring(index) end }
local bounded, summary = ns.ChatCopy:GetText(huge)
assert(summary:find('2000 copied lines', 1, true) and bounded:match('^3001\n') and bounded:match('5000$'))
print('PASS chat copy: selected-tab snapshot, plain links/URLs/Unicode, literal pipes, private/forbidden history isolation, bounded recent history, selectable text, Escape cleanup and cached reopen')
