local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Core/Settings.lua')); local source = file:read('*a'); file:close()
local function Part(first, last)
	local start = assert(source:find(first, 1, true)); return source:sub(start, assert(source:find(last, start + #first, true)) - 1)
end
local objects, combat, changes, previews, stops = {}, false, 0, 0, 0
local function Object(parent, kind)
	local o = { parent = parent, kind = kind, scripts = {}, visible = true }; objects[#objects + 1] = o
	function o:SetPoint(...) self.point = { ... } end
	function o:ClearAllPoints() self.point = nil end
	function o:SetWidth(width) self.width = width end
	function o:SetJustifyH() end
	function o:SetText(text) self.text = text end
	function o:SetEnabled(enabled) self.enabled = enabled end
	function o:IsVisible() return self.visible end
	function o:SetScript(event, fn) self.scripts[event] = fn end
	function o:HookScript(event, fn) self.scripts[event] = fn end
	function o:CreateFontString() return Object(self, 'note') end
	return o
end
local feature = {
	RefreshSettings = function() changes = changes + 1 end,
	EnableTimeline = function() end, ResetPosition = function() end,
}
local content, panel, section = Object(), { _buiChecks = {} }, {}
section.Content = content
function section:SetContentHeight(height) self.height = height end
local ns = { DB = { enablePullCountdown = true }, Features = { PullCountdown = feature }, ReminderStyle = {
	Button = function(parent, text, width, height) local o = Object(parent, 'button'); o.text, o.width, o.height = text, width, height; return o end,
} }
local env = setmetatable({ NS = ns, panel = panel, root = {},
	InCombatLockdown = function() return combat end,
	CreateCollapsibleSection = function() return section end,
	CreateCheckbox = function(parent) return Object(parent, 'check') end,
	SetCheckboxEnabled = function(object, value) object:SetEnabled(value) end,
	CreateResourceSlider = function() return { RefreshResourceValue = function() end } end,
}, { __index = _G })
local loader = assert(loadstring(Part('local function ResourceNote(', 'local function ResourceScopeNote(')
	.. Part('\tif NS.Features.PullCountdown then', '\n\tdo\n\t\tlocal section = CreateCollapsibleSection(panel, root, "performance"')))
setfenv(loader, env); loader()
local note, anchor, notes = nil, nil, 0
for _, object in ipairs(objects) do
	if object.kind == 'note' then note = object; notes = notes + 1 end
	if object.text == 'Enable Blizzard Boss Timeline' then anchor = object end
	assert(not (object.text and (object.text:find('Start sound', 1, true) or object.text == 'Preview')), 'Removed sound controls remain')
end
assert(notes == 1, 'Obsolete description was left behind under the sound controls')
assert(note.point[2] == anchor and note.point[3] == 'BOTTOMLEFT' and note.point[5] < 0,
	'Description is not anchored beneath the control row')
local bottom = -anchor.point[3] + anchor.height - note.point[5]
local estimatedHeight = math.ceil(#note.text * 6 / note.width) * 14
assert(section.height > bottom + estimatedHeight, 'Description extends into the following settings section')
assert(changes == 0 and previews == 0, 'Opening pull settings performed runtime work')
print('PASS pull settings: removed sound controls, single description below remaining buttons, section bounds and read-only construction')
