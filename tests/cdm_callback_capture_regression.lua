local root = (arg[1] or '.') .. '/'
local file = assert(io.open(root .. 'Core/Performance.lua')); local source = file:read('*a'); file:close()
local finish = assert(source:find('local _, NS = ...', 1, true))
local now, milliseconds, messages, timers = 0, 0, {}, {}
local env = setmetatable({ SlashCmdList = {}, GetTime = function() return now end,
	debugprofilestop = function() return milliseconds end,
	C_Timer = { NewTimer = function(seconds, callback)
		local timer = { callback = callback, seconds = seconds, Cancel = function(self) self.canceled = true end }
		timers[#timers + 1] = timer; return timer
	end },
}, { __index = _G }); env._G = env
local ns = { PerformanceProbes = {}, Print = function(text) messages[#messages + 1] = text end }
local opaque, inner, outer, runs = {}, nil, nil, 0
inner = function(value) assert(value == opaque); milliseconds = milliseconds + 2 end
outer = function(value) milliseconds = milliseconds + 1; inner(value); milliseconds = milliseconds + 3; runs = runs + 1 end
local savedInner, savedOuter = inner, outer
ns.PerformanceProbes = {
	{ name = 'inner', get = function() return inner end, set = function(fn) inner = fn end },
	{ name = 'outer', get = function() return outer end, set = function(fn) outer = fn end },
}
local loader = assert(loadstring(source:sub(1, finish - 1) .. '\nreturn InstallCallbackAudit')); setfenv(loader, env); loader()(ns)
assert(inner == savedInner and outer == savedOuter and #timers == 0, 'Diagnostic wraps or schedules while idle')
local command = env.SlashCmdList.BETTERUICDMPERF
command('nan'); command('0'); command('121'); assert(#timers == 0 and outer == savedOuter)
command('30'); local stale = outer; outer(opaque)
assert(runs == 1 and milliseconds == 6 and #timers == 1 and timers[1].seconds == 30)
now = 1; command('stop')
assert(inner == savedInner and outer == savedOuter and timers[1].canceled)
local text = table.concat(messages, '\n')
assert(text:find('outer: 1.0 calls/s; self 4.000 ms/s; inclusive 6.000 ms/s; max 6.000 ms', 1, true), 'Nested child time was double-counted')
assert(text:find('inner: 1.0 calls/s; self 2.000 ms/s; inclusive 2.000 ms/s; max 2.000 ms', 1, true))
stale(opaque); assert(runs == 2, 'Retained wrapper does not forward normally after stop')
command('5'); local firstTimer = timers[#timers]; command('10')
assert(firstTimer.canceled); firstTimer.callback(); assert(outer ~= savedOuter, 'Old timer stopped the new capture')
now = 11; timers[#timers].callback(); assert(outer == savedOuter and inner == savedInner)
-- Cleanup must not overwrite a newer callback installed by normal lifecycle work.
command('5'); local replacement = function() end; inner = replacement; command('stop'); assert(inner == replacement)
-- Errors propagate after stack bookkeeping, leaving subsequent calls measurable.
inner = function() error('expected callback failure') end
command('5'); local ok, failure = pcall(outer, opaque)
assert(not ok and tostring(failure):find('expected callback failure', 1, true))
command('stop'); assert(outer == savedOuter)
local providerReads, dynamicCalls = 0, 0
local dynamic = function() dynamicCalls = dynamicCalls + 1 end
local originalDynamic = dynamic
ns.PerformanceProbeProviders = { function()
	providerReads = providerReads + 1
	return { { name = 'actual mixed group', get = function() return dynamic end, set = function(fn) dynamic = fn end } }
end }
assert(providerReads == 0 and dynamic == originalDynamic)
command('5'); assert(providerReads == 1 and dynamic ~= originalDynamic)
dynamic(); command('stop'); assert(dynamicCalls == 1 and dynamic == originalDynamic)
assert(table.concat(messages, '\n'):find('actual mixed group:', 1, true), 'Dynamic rule capture did not report')
print('PASS callback capture: idle no-op, bounded/replaced sessions, nested self/inclusive timing, argument forwarding, safe restoration and error propagation')
