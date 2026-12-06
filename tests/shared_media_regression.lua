local root = (arg[1] or '.') .. '/'
local function Case(available)
	local events, count, calls = {}, 0, {}
	local driver = {}
	function driver:RegisterEvent(event) events[event] = true end
	function driver:UnregisterEvent(event) events[event] = nil end
	function driver:SetScript(_, fn) self.callback = fn end
	local env = setmetatable({ CreateFrame = function() return driver end }, { __index = _G })
	local library = { Register = function(_, kind, name, path) calls[#calls + 1] = { kind, name, path } end }
	local function Install()
		env.LibStub = { GetLibrary = function(_, name, silent)
			assert(name == 'LibSharedMedia-3.0' and silent); count = count + 1; return library
		end }
	end
	if available then Install() end
	local loader = assert(loadfile(root .. 'Core/SharedMedia.lua')); setfenv(loader, env); loader('BetterUI', {})
	if not available then
		assert(events.ADDON_LOADED and #calls == 0)
		driver.callback(driver, 'ADDON_LOADED', 'OtherAddon'); assert(#calls == 0)
		Install(); driver.callback(driver, 'ADDON_LOADED', 'Platynator')
	end
	assert(#calls == 1 and count == 1 and not next(events), 'Media registration failed or retained its listener')
	assert(calls[1][1] == 'statusbar' and calls[1][2] == 'BetterUI Smooth'
		and calls[1][3] == 'Interface\\AddOns\\BetterUI\\Smooth.tga')
end
Case(true); Case(false)
print('PASS shared media: immediate/late library registration, original Smooth path, no embedded dependency and listener cleanup')
