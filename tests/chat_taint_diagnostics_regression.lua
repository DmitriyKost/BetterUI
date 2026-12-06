local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Modules/Social/ChatStyle.lua')); local source = file:read('*a'); file:close()
local first = assert(source:find('function Feature:PrintTaintDiagnostics()', 1, true))
local last = assert(source:find('function Feature:RefreshSettings()', first, true))
local secret, output, checks = {}, {}, {}
local function Native()
	return setmetatable({}, { __index = function(_, key)
		if key == 'IsForbidden' then return function() return false end end
		error('Diagnostics read native data/method ' .. key)
	end })
end
local chat, extra, report = Native(), Native(), Native()
local fields = { 'OnEvent', 'MessageEventHandler', 'SystemEventHandler', 'RemoveMessagesByPredicate', 'historyBuffer',
	'PackageEntry', 'UnpackageEntry', 'fontObject', 'hasOwnFontObject' }
local feature = {}
local env = setmetatable({ Feature = feature, frames = { [chat] = {}, [extra] = {} }, securityFields = fields,
	securityBefore = { [chat] = { historyBuffer = { secure = true } } },
	Secret = function(value) return value == secret end,
	NS = { Print = function(text) output[#output + 1] = text end },
	NUM_CHAT_WINDOWS = 2, ChatFrame1 = chat, ChatFrame2 = secret, ReportFrame = report,
	issecurevariable = function(object, key)
		checks[#checks + 1] = { object, key }
		if object == chat and key == 'historyBuffer' then return false, 'BetterUI' end
		return true
	end,
}, { __index = _G }); env._G = env
local loader = assert(loadstring(source:sub(first, last - 1))); setfenv(loader, env); loader()
feature:PrintTaintDiagnostics()
local joined = table.concat(output, '\n')
assert(joined:find('ChatFrame1.historyBuffer: BetterUI; secure before styling', 1, true))
assert(joined:find('1 insecure', 1, true))
local inspected = 0
for _, check in ipairs(checks) do if check[1] == chat and check[2] == 'historyBuffer' then inspected = inspected + 1 end end
assert(inspected == 1, 'The same chat frame was inspected twice')
assert(next(chat) == nil and next(extra) == nil and next(report) == nil, 'Diagnostics wrote native state')
env.issecurevariable = nil; feature:PrintTaintDiagnostics()
assert(output[#output]:find('unavailable', 1, true))
print('PASS chat taint diagnostics: flags only, no history/message/sender reads or native writes, before-style comparison, temporary-frame deduplication and restricted-frame isolation')
