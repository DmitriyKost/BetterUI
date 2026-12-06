local root = (arg[1] or ".") .. "/"
local function Case(direction, stride, count, scale)
	local combat, queued, writes, nativeCalls, secret, nativeWriting = false, {}, 0, 0, {}, false
	local db = { cooldownManagerCenterEssentialRows = true }
	local items, viewer, driver = {}, { horizontal = true }, nil
	local function Item()
		local item = {}
		function item:IsForbidden() return false end
		function item:IsProtected() return self.protected == true end
		function item:GetNumPoints() return self.point and 1 or 0 end
		function item:GetPoint() return unpack(self.point) end
		function item:GetWidth() return self.width or 30 end
		function item:ClearAllPoints() assert(nativeWriting or not combat or not self.protected); if not nativeWriting then writes = writes + 1 end; self.point = nil end
		function item:SetPoint(...) assert(nativeWriting or not combat or not self.protected); if not nativeWriting then writes = writes + 1 end; self.point = { ... } end
		return item
	end
	for _ = 1, count do items[#items + 1] = Item() end
	function viewer:IsForbidden() return false end
	function viewer:IsHorizontal() return self.horizontal end
	function viewer:GetStride() return stride end
	function viewer:GetItemFrames() return items end
	function viewer:GetItemContainerFrame() return self end
	function viewer:Layout()
		nativeCalls = nativeCalls + 1
		if self.noLayout then return end
		nativeWriting = true
		for index, item in ipairs(items) do
			local column, row = (index - 1) % stride, math.floor((index - 1) / stride)
			local point = direction == 1 and 'TOPLEFT' or 'TOPRIGHT'
			-- Actual CDM layout: native padding 2 plus additional offset -4.
			item:ClearAllPoints(); item:SetPoint(point, viewer, point, direction * column * 28, -row * 28)
		end
		nativeWriting = false
	end
	local ns = { Features = {}, DB = db }
	local env = setmetatable({
		EssentialCooldownViewer = viewer,
		issecretvalue = function(value) return value == secret end,
		InCombatLockdown = function() return combat end,
		CreateFrame = function()
			driver = { events = {} }
			function driver:RegisterEvent(key) self.events[key] = true end
			function driver:UnregisterAllEvents() self.events = {} end
			function driver:SetScript(_, fn) self.callback = fn end
			return driver
		end,
		C_Timer = { After = function(_, fn) queued[#queued + 1] = fn end },
		hooksecurefunc = function(object, method, fn)
			local original = object[method]
			object[method] = function(self, ...) original(self, ...); fn(self, ...) end
		end,
	}, { __index = _G }); env._G = env
	local function Drain()
		local iterations = 0
		while #queued > 0 do
			iterations = iterations + 1; assert(iterations < 5, 'Layout centering queued itself indefinitely')
			local work = queued; queued = {}; for _, fn in ipairs(work) do fn() end
		end
	end
	local loader = assert(loadfile(root .. 'Modules/Cooldowns/CooldownRowAlignment.lua')); setfenv(loader, env); loader('BetterUI', ns)
	local feature = ns.Features.CooldownRowAlignment
	feature:Disable(); assert(writes == 0 and not next(driver.events), 'Disabled startup modified native layout')
	viewer:Layout(); feature:Enable(); Drain()
	local function CheckCenters()
		local rowCenters = {}
		for index, item in ipairs(items) do
			local row = math.floor((index - 1) / stride) + 1
			local left = item.point[4] - (direction == -1 and 30 or 0)
			local bounds = rowCenters[row] or { left, left + 30 }
			bounds[1], bounds[2] = math.min(bounds[1], left), math.max(bounds[2], left + 30)
			rowCenters[row] = bounds
		end
		local center = (rowCenters[1][1] + rowCenters[1][2]) / 2
		for _, bounds in ipairs(rowCenters) do
			assert(math.abs(((bounds[1] + bounds[2]) / 2 - center) * scale) < .00001, 'Short row is not centered')
		end
	end
	CheckCenters()
	if count == stride + 1 then
		-- The old trailing icon's centered point equals native column two.
		-- Pool reuse after a spec switch must not mistake it for our old write.
		items[count + 1] = items[count]
		items[count], items[count + 2] = Item(), Item()
		viewer:Layout(); CheckCenters()
		for index = 1, #items do assert(items[index].point[4] == direction * ((index - 1) % stride) * 28,
			'Spec-switched centered icon swallowed its neighbor at an anchor collision') end
		viewer.noLayout = true; viewer:Layout(); CheckCenters(); viewer.noLayout = false
	end
	local prior = writes
	feature:Enable(); Drain(); assert(writes == prior, 'Repeated refresh accumulates offsets or rewrites stable anchors')
	for _ = 1, 20 do viewer:Layout(); CheckCenters() end
	assert(#queued == 0, 'Native layout corrections wait until the next rendered frame'); Drain(); CheckCenters()
	local layouts = nativeCalls
	feature:Enable(); Drain(); assert(nativeCalls == layouts, 'Addon forced native Layout/RefreshLayout')
	-- Public unprotected CDM anchors stay centered synchronously in combat.
	combat = true; prior = writes
	viewer:Layout(); CheckCenters(); assert(#queued == 0)
	-- An actually protected item still defers the entire grid atomically.
	items[#items].protected = true; prior = writes
	viewer:Layout(); assert(writes == prior)
	items[#items].protected = false
	combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain(); CheckCenters()
	-- Non-horizontal configuration must restore the original anchor, not
	-- silently turn a vertical column into a row layout.
	viewer.horizontal = false; feature:Enable(); Drain()
	for index, item in ipairs(items) do assert(item.point[4] == direction * ((index - 1) % stride) * 28) end
	viewer.horizontal = true; feature:Enable(); Drain(); CheckCenters()
	-- Defer disables in combat and restore at combat exit without native calls.
	combat = true; prior = writes; feature:Disable(); assert(writes == prior)
	combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain()
	for index, item in ipairs(items) do assert(item.point[4] == direction * ((index - 1) % stride) * 28) end
	assert(not next(driver.events))
	-- Preflight prevents partial edits when one point is unreadable.
	viewer:Layout(); items[#items].point[4] = secret; prior = writes
	feature:Enable(); Drain(); assert(writes == prior)
	items[#items].point[4] = direction * ((#items - 1) % stride) * 28
	-- A recycled frame's new anchor belongs to native code, not the old
	-- centered row snapshot. Disable must not overwrite it.
	feature:Enable(); Drain(); local last = items[#items]
	last.point = { 'TOPLEFT', viewer, 'TOPLEFT', 999, 999 }
	feature:Disable(); assert(last.point[4] == 999)
end
for _, direction in ipairs({ 1, -1 }) do
	for _, scale in ipairs({ .64, 1, 1.7 }) do
		Case(direction, 3, 4, scale)
		Case(direction, 6, 9, scale); Case(direction, 6, 12, scale); Case(direction, 12, 6, scale)
	end
end
print('PASS CDM centered rows: synchronous native layout correction, combat-unprotected centering, protected atomic deferral, Left/Right/scaled grids, stable refresh, restricted preflight and pooled/native restoration')
