local root = (arg[1] or ".") .. "/"
local function Case(selected, blackBorders, cropPercent)
	local objects, callbacks, combat, reloads, reads, hooks = {}, {}, false, 0, 0, 0
	local poolScans = 0
	local secret, secretAlpha, chargeData = {}, {}, {}
	local function Object(parent)
		local o = { parent = parent, constructing = parent and parent.constructing, masks = {}, regions = {}, events = {}, shown = true, coords = { 0, 1, 0, 1 } }
		objects[#objects + 1] = o
		function o:IsForbidden() return self.forbidden == true end
		function o:GetFrameLevel() return self.level or 10 end
		function o:SetFrameLevel(level) assert((not combat or self.constructing) and not self.forbidden); self.level = level end
		function o:GetEffectiveScale() return self.scale or 1 end
		function o:GetParent() return self.parent end
		function o:SetHeight(value) self.height = value end
		function o:SetWidth(value) self.width = value end
		function o:SetTexture(value) self.texture = value end
		function o:SetColorTexture(...) self.color = { ... } end
		function o:SetVertexColor(...) self.vertexColor = { ... } end
		function o:SetSize(width, height) self.width, self.height = width, height end
		function o:CreateAnimationGroup()
			local group = { animations = {} }
			function group:SetLooping(mode) self.mode = mode end
			function group:CreateAnimation()
				local animation = {}
				self.animations[#self.animations + 1] = animation
				for _, field in ipairs({ 'Target', 'FromAlpha', 'ToAlpha', 'StartDelay', 'Duration', 'Order' }) do
					animation['Set' .. field] = function(self, value) self[field] = value end
				end
				return animation
			end
			function group:Stop() self.stopped = true end
			return group
		end
		function o:RegisterEvent(key) self.events[key] = true end
		function o:UnregisterAllEvents() self.events = {} end
		function o:SetScript(_, callback) self.callback = callback end
		function o:GetNumMaskTextures() assert(not self.forbidden); reads = reads + 1; return #self.masks end
		function o:GetMaskTexture(index) assert(not self.forbidden); return self.masks[index] end
		function o:RemoveMaskTexture(mask)
			assert((not combat or self.constructing) and not self.forbidden)
			for i, current in ipairs(self.masks) do if current == mask then table.remove(self.masks, i); return end end
		end
		function o:SetTexCoord(...) assert(not self.forbidden); self.coords = { ... } end
		function o:SetAllPoints(target) self.allPoints = target end
		function o:SetSwipeTexture(value) self.swipe = value end
		function o:SetSwipeColor(...) self.swipeColor = { ... } end
		function o:SetDrawSwipe(value) self.drawSwipe = value end
		function o:SetEdgeTexture(value, r, g, b, a) self.edge, self.edgeAlpha = value, a end
		function o:GetNumPoints() return #(self.points or {}) end
		function o:GetPoint(index) return unpack(self.points[index], 1, 5) end
		function o:SetParent(parent) self.parent = parent end
		function o:SetDrawBling(value) self.bling = value end
		function o:SetAlpha(value) self.alpha = value end
		function o:SetCooldown() error('Square styling rewrote cooldown timing') end
		function o:ClearAllPoints() assert((not combat or self.constructing) and not self.forbidden); self.points = {} end
		function o:SetPoint(...)
			assert((not combat or self.constructing) and not self.forbidden)
			self.points = self.points or {}; self.points[#self.points + 1] = { ... }
		end
		function o:GetRegions() return unpack(self.regions) end
		function o:GetAtlas() return self.atlas end
		function o:Hide() assert((not combat or self.constructing) and not self.forbidden); self.shown = false end
		function o:CreateTexture() assert(not self.forbidden); return Object(self) end
		return setmetatable(o, { __index = function(_, method)
			if method:match('^Set') or method == 'EnableMouse' then
				return function(self) assert((not combat or self.constructing) and not self.forbidden) end
			end
		end })
	end
	local function Item(bar)
		local item = Object()
		local owner = item
		if bar then item.Bar, item.Icon = Object(item), Object(item); owner = item.Icon end
		owner.Icon = Object(owner); owner.Icon.masks = { Object(owner) }
		local trim = Object(owner); trim.atlas = 'UI-HUD-CoolDownManager-IconOverlay'
		local other = Object(owner); other.atlas = 'UI-CooldownManager-OORshadow'
		owner.regions = { trim, other }
		return item, owner, trim, other
	end
	local native = {}
	local env = setmetatable({
		CreateFrame = function(_, _, parent) assert(not combat or parent and parent.constructing); local frame = Object(parent); frame.createdFrame = true; return frame end,
		InCombatLockdown = function() return combat end,
		issecretvalue = function(value) return value == secret or value == secretAlpha end,
		C_Spell = { GetSpellCharges = function(id) assert(id == 11); return chargeData end },
		Enum = { LuaCurveType = { Step = 1 } },
		C_CurveUtil = { CreateCurve = function()
			error('Numeric curve evaluation is not secret-safe in addon execution')
		end,
		EvaluateColorValueFromBoolean = function(value, yes, no)
			assert(yes == .7 and no == .5)
			if value == secret then return secretAlpha end
			return value and yes or no
		end },
		C_Timer = { After = function(_, fn) callbacks[#callbacks + 1] = fn end },
		ReloadUI = function() reloads = reloads + 1 end,
		ActionButtonSpellAlertManager = { ShowAlert = function(_, item)
			item.SpellActivationAlert.ProcLoopFlipbook.texture = 'native-round-flipbook'
		end },
		hooksecurefunc = function(object, method, callback)
			hooks = hooks + 1; local original = object[method]
			object[method] = function(self, ...) original(self, ...); callback(self, ...) end
		end,
	}, { __index = _G }); env._G = env
	for index, name in ipairs({ 'EssentialCooldownViewer', 'UtilityCooldownViewer', 'BuffIconCooldownViewer', 'BuffBarCooldownViewer' }) do
		local item, owner, trim, other = Item(index == 4)
		local offset = index == 4 and 0 or -4
		native[index] = { item = item, owner = owner, trim = trim, other = other, inset = index == 4 and 1.5 or 2 }
		env[name] = { GetAdditionalPaddingOffset = function() return offset end,
			OnAcquireItemFrame = function() end, itemFramePool = { EnumerateActive = function()
			poolScans = poolScans + 1
			local done; return function() if not done then done = true; return item end end
		end } }
		item.parent = env[name]
		if index < 3 then
			item.spell, item.cooldownID = 11, index
			function item:GetBaseSpellID() return self.spell end
			function item:GetCooldownID() return self.cooldownID end
			item.OutOfRange = other
			other.alpha, other.shown = .5, index == 2
			item.Cooldown, item.CooldownFlash = Object(item), Object(item)
			item.Cooldown.reverse, item.Cooldown.duration = true, 'opaque-native-duration'
			item.CooldownFlash.alpha = 1
		end
		native[index].rangeShown = other.shown
		if index < 4 then
			local key = index == 3 and 'Applications' or 'ChargeCount'
			item[key] = Object(item); item[key].level = 11
			item[key].points = { { 'BOTTOMRIGHT', item, 'BOTTOMRIGHT', -2, 2 } }
		end
		item.SpellActivationAlert = Object(item)
		for _, key in ipairs({ 'ProcStartFlipbook', 'ProcLoopFlipbook', 'ProcAltGlow' }) do
			item.SpellActivationAlert[key] = Object(item.SpellActivationAlert)
		end
	end
	local ns = { DB = { squareCooldownIcons = selected, squareCooldownIconBorders = blackBorders, iconArtworkCrop = cropPercent }, Features = {} }
	local appearance = assert(loadfile(root .. 'Modules/Appearance/BarAppearance.lua')); setfenv(appearance, env); appearance('BetterUI', ns)
	local crop = (cropPercent or 8) / 100
	local chunk = assert(loadfile(root .. 'Modules/Appearance/SquareCooldownIcons.lua')); setfenv(chunk, env); chunk('BetterUI', ns)
	local feature = ns.CooldownIconStyle; local driver = objects[#objects]
	assert(feature:GetChargeSwipeAlpha(nil) == .7)
	assert(feature:GetChargeSwipeAlpha({ maxCharges = 1, currentCharges = 1 }) == .7)
	assert(feature:GetChargeSwipeAlpha({ maxCharges = 2, currentCharges = 0 }) == .7)
	assert(feature:GetChargeSwipeAlpha({ maxCharges = 2, currentCharges = 1 }) == .5)
	assert(feature:GetChargeSwipeAlpha({ maxCharges = 2, currentCharges = secret }) == .7)
	assert(feature:GetChargeSwipeAlpha({ maxCharges = 2, currentCharges = secret }, .7, secret) == secretAlpha)
	local function Drain()
		for _ = 1, 5 do
			if #callbacks == 0 then return end
			local work = callbacks; callbacks = {}; for _, fn in ipairs(work) do fn() end
		end
		error('Square styling queued itself indefinitely')
	end
	if not selected then
		local count = #objects
		feature:Disable()
		feature:StyleOwned(native[1].owner, native[1].owner.Icon, native[1].owner.Icon.masks[1], native[1].trim)
		assert(#objects == count and hooks == 0 and reads == 0 and not next(driver.events) and reloads == 0)
		for _, state in ipairs(native) do assert(#state.owner.Icon.masks == 1 and state.trim.shown) end
		local parent = Object()
		assert(feature:CreateGlow(parent) == nil, 'Disabled CDM square styling created a regular CDM glow')
		local auraGlow, halo, edges = feature:CreateGlow(parent, parent, 0, true)
		local haloCount, edgeCount = 0, 0
		for _ in pairs(halo) do haloCount = haloCount + 1 end
		for _ in pairs(edges) do edgeCount = edgeCount + 1 end
		assert(auraGlow and haloCount == 8 and edgeCount == 4,
			'Independent square aura styling cannot reuse the shared feathered glow')
		return
	end
	feature:Enable(); Drain()
	local beforeScans, beforeReads = poolScans, reads
	for _ = 1, 20 do native[1].owner.Icon:SetTexCoord(0, 1, 0, 1); Drain() end
	assert(poolScans == beforeScans, 'One icon cosmetic change rescans all four CDM pools')
	assert(reads - beforeReads == 20, 'Targeted icon repair restyles unrelated native icons')
	chargeData.maxCharges, chargeData.currentCharges = 2, 1
	local chargeCooldown = native[1].item.Cooldown
	chargeCooldown:SetSwipeColor(0, 0, 0, .7)
	assert(chargeCooldown.swipeColor[4] == .5, 'Usable charge sweep is not the requested visible 50% shading')
	chargeData.currentCharges = 0
	chargeCooldown:SetSwipeColor(0, 0, 0, .7)
	assert(chargeCooldown.swipeColor[4] == .7, 'Zero charges incorrectly use the faint swipe')
	chargeData.currentCharges = secret
	native[1].item.spell = secret
	chargeCooldown:SetSwipeColor(0, 0, 0, .7)
	assert(chargeCooldown.swipeColor[4] == .7, 'Private numeric count was used without a safe boolean predicate')
	chargeCooldown:SetDrawSwipe(false)
	assert(chargeCooldown.swipeColor[4] == .5, 'Native usable-charge state did not select a visible light swipe')
	chargeCooldown:SetDrawSwipe(secret)
	assert(chargeCooldown.swipeColor[4] == secretAlpha, 'Native secret charge-state boolean was not forwarded safely')
	chargeCooldown:SetDrawSwipe(true)
	assert(chargeCooldown.swipeColor[4] == .7, 'Native zero-charge state did not restore dark shading')
	native[1].item.cooldownID = 999
	chargeCooldown:SetSwipeColor(0, 0, 0, .7)
	assert(chargeCooldown.swipeColor[4] == .7, 'Recycled private icon reused another spell charge state')
	native[1].item.spell, native[1].item.cooldownID = 11, 1
	chargeCooldown:SetSwipeColor(1, .82, .15, .55)
	chargeCooldown:SetDrawSwipe(true)
	assert(chargeCooldown.swipeColor[1] == 1 and chargeCooldown.swipeColor[4] == .55, 'Charge shading modified a colored aura sweep')
	chargeData = {}
	assert(native[1].item.SpellActivationAlert.ProcStartFlipbook.texture == nil)
	assert(native[1].item.SpellActivationAlert.ProcAltGlow.texture == nil)
	env.ActionButtonSpellAlertManager:ShowAlert(native[1].item)
	assert(native[1].item.SpellActivationAlert.ProcLoopFlipbook.texture == 'native-round-flipbook',
		'Square icon styling replaced the original proc glow artwork')
	local actionButton = Object(Object())
	actionButton.SpellActivationAlert = { ProcLoopFlipbook = Object(actionButton) }
	env.ActionButtonSpellAlertManager:ShowAlert(actionButton)
	assert(actionButton.SpellActivationAlert.ProcLoopFlipbook.texture == 'native-round-flipbook',
		'CDM square glows leaked into action bars')
	for _, state in ipairs(native) do
		assert(#state.owner.Icon.masks == 0 and state.owner.Icon.coords[1] == crop and state.owner.Icon.coords[2] == 1 - crop)
		assert(not state.trim.shown and state.other.shown == state.rangeShown, 'Changed native range visibility')
		if state.item.OutOfRange then
			assert(state.other.color[1] == 0 and state.other.color[2] == 0 and state.other.color[3] == 0)
			assert(state.other.allPoints == state.owner.Icon and state.other.alpha == .5,
				'Range shadow is not square/inset or its native opacity was overwritten')
			local cooldown = state.item.Cooldown
			assert(cooldown.swipe == 'Interface\\Buttons\\WHITE8X8' and cooldown.edge == cooldown.swipe)
			assert(cooldown.allPoints == state.owner.Icon and cooldown.bling == false and state.item.CooldownFlash.alpha == 0,
				'Cooldown or native finish art extends beyond the squared artwork')
			assert(cooldown.reverse and cooldown.duration == 'opaque-native-duration', 'Changed native cooldown values/direction')
		end
		local counter = state.item.ChargeCount or state.item.Applications
		if counter then
			assert(counter:GetFrameLevel() >= state.item:GetFrameLevel() + 30,
				'Stack/charge frame is covered by the square border or glow')
			assert(counter.points[1][4] == -2 and counter.points[1][5] == 2,
				'Layering fix moved the native corner label')
		end
		local points = state.owner.Icon.points
		assert(points[1][2] == state.owner and points[1][4] == state.inset and points[1][5] == -state.inset
			and points[2][4] == -state.inset and points[2][5] == state.inset,
			'Square art grew to the full frame bounds, consuming visible padding')
		if state.inset == 2 then
			-- Blizzard's grid uses iconPadding - 4 in the same child coordinate
			-- space as its icon widths/anchors. Both the gutter and the insets
			-- scale together; padding 1 must never collapse to touching edges.
			for _, padding in ipairs({ 0, 1, 2, 5 }) do
				for _, scale in ipairs({ 0.5, 0.85, 1, 1.7 }) do
					local gap = (padding - 4 + points[1][4] - points[2][4]) * scale
					assert(math.abs(gap - padding * scale) < 0.00001, 'Native -4 layout compensation lost the requested visual gap')
				end
			end
		end
		local borderCount = 0
		for _, object in ipairs(objects) do
			if object.createdFrame and object.parent == state.owner then
				borderCount = borderCount + 1
				assert(object.points[1][4] == state.inset and object.points[2][4] == -state.inset,
					'Optional border expanded outside the inset artwork')
			end
		end
		assert(borderCount == (blackBorders and 1 or 0), 'Black border was not optional')
	end
	local count = #objects
	for _ = 1, 20 do env.EssentialCooldownViewer:OnAcquireItemFrame() end
	assert(#callbacks == 1); Drain(); assert(#objects == count, 'Pooled reuse allocated additional borders')
	local charge = native[1].item.ChargeCount
	native[1].item.Cooldown:SetDrawSwipe(false)
	assert(native[1].item.Cooldown.drawSwipe == true, 'Native charge refresh removed the only visible recharge indicator')
	charge:SetFrameLevel(11); Drain()
	assert(charge:GetFrameLevel() == 40, 'Native counter-level refresh was not corrected')
	-- Native coordinate changes are observed, not methods replaced by addon
	-- code. Coalesced reapplication restores the crop without recursion.
	native[1].owner.Icon:SetTexCoord(0, 1, 0, 1); Drain()
	assert(native[1].owner.Icon.coords[1] == crop)
	combat = true; local priorReads = reads
	native[1].owner.Icon:SetTexCoord(0, 1, 0, 1)
	env.EssentialCooldownViewer:OnAcquireItemFrame()
	assert(#callbacks == 0 and reads == priorReads and #objects == count)
	combat = false; driver.callback(driver, 'PLAYER_REGEN_ENABLED'); Drain()
	assert(native[1].owner.Icon.coords[1] == crop)
	local parent, icon, overlay = Object(), Object(), Object()
	local mask = Object(); icon.masks = { mask }
	feature:StyleOwned(parent, icon, mask, overlay)
	assert(#icon.masks == 0 and icon.coords[1] == crop and not overlay.shown)
	assert(icon.points[1][4] == 1.5 and icon.points[2][4] == -1.5, 'Custom Utility/addon trackers use a different artwork footprint')
	local cooldown = Object(parent)
	local timer = Object(cooldown)
	timer:SetPoint('CENTER', cooldown, 'CENTER', 0, 0)
	function cooldown:GetCountdownFontString() return timer end
	feature:StyleCooldown(cooldown, parent)
	assert(cooldown.edgeAlpha == 0, 'Cooldown edge draws an opaque rotating white square')
	assert(timer.parent ~= cooldown and timer.parent:GetFrameLevel() > parent:GetFrameLevel() + 30,
		'Long countdown text remains behind square borders/glows')
	assert(timer.points[1][2] == cooldown, 'Countdown layering moved native text anchors')
	assert(cooldown.allPoints == icon and cooldown.swipe == 'Interface\\Buttons\\WHITE8X8',
		'General Utility cooldown was not aligned to its cached icon artwork')
	cooldown.forbidden = true
	feature:StyleCooldown(cooldown, parent) -- Exported aura cooldowns are untouched.
	if blackBorders then
		local potion, potionIcon = Object(), Object()
		feature:StyleOwned(potion, potionIcon, nil, nil, 2, true, 24)
		local raised
		for _, object in ipairs(objects) do
			if object.createdFrame and object.parent == potion then raised = object end
		end
		assert(raised and raised:GetFrameLevel() == potion:GetFrameLevel() + 24,
			'Owned potion border cannot clear the higher cross-aura duration sweep')
		for _, scale in ipairs({ .64, .85, 1, 1.7 }) do
			parent.scale = scale
			feature:StyleOwned(parent, icon, nil, overlay)
			for _, object in ipairs(objects) do
				if object.createdFrame and object.parent == parent then
					for _, child in ipairs(objects) do
						if child.parent == object then
							assert(math.abs((child.width or child.height) * scale - 4) < .00001,
								'Border does not stay four physical pixels at different icon scales')
						end
					end
				end
			end
		end
	end
	assert(feature.StyleGlow == nil, 'Rejected custom glow texture styling was retained')
	local glowParent = Object(parent)
	local gold = feature:CreateGlow(glowParent, parent)
	assert(gold.points[1][4] == icon.points[1][4] and gold.points[2][4] == icon.points[2][4],
		'Gold glow is outside the square artwork/black-border bounds')
	local goldCount, haloCount = 0, 0
	for _, object in ipairs(objects) do
		if object.parent == gold then
			if not object.texture then
				assert(object.color[1] == 1 and object.color[2] == .82 and object.color[3] == .2 and object.color[4] == .3)
				goldCount = goldCount + 1
				assert(math.abs((object.width or object.height) * (parent.scale or 1) - 4) < .00001)
			else
				haloCount = haloCount + 1
				assert(object.texture:find('Interface\\Common\\GlowBorder-', 1, true), 'Halo does not use native feathered rectangular art')
				assert(object.vertexColor[4] == .75, 'Halo opacity was not softened consistently')
				if object.texture:find('Corner', 1, true) then
					assert(math.abs(object.width * (parent.scale or 1) - 12) < .00001)
				end
			end
		end
	end
	assert(goldCount == 4 and haloCount == 8, 'Missing four-pixel core or native eight-piece halo')
	assert(not feature.GetGlowAnimation, 'Rejected chasing-edge animation remains installed')
	feature:LayoutGlow(gold, native[1].owner)
	assert(gold.points[1][2] == native[1].owner and gold.points[1][4] == 2,
		'Pooled native proc glow did not follow its new icon and footprint')
	-- Exported custom aura art is not registered for later native-frame scans.
	parent.forbidden, icon.forbidden, overlay.forbidden = true, true, true
	driver.callback(driver, 'PLAYER_ENTERING_WORLD'); Drain()
	feature:StyleOwned(parent, icon, nil, overlay) -- Must refuse forbidden regions.
	combat = true
	local fresh = Object(); fresh.constructing = true
	local freshIcon, freshMask, freshTrim = Object(fresh), Object(fresh), Object(fresh)
	freshIcon.masks = { freshMask }
	local freshCooldown = Object(fresh)
	feature:StyleOwned(fresh, freshIcon, freshMask, freshTrim, 2, true)
	feature:StyleCooldown(freshCooldown, freshIcon, false, true)
	assert(#freshIcon.masks == 0 and freshIcon.points[1][4] == 2 and freshCooldown.allPoints == freshIcon,
		'First-combat aura constructor exported rounded or oversized art before styling')
	local freshText = Object(freshCooldown)
	freshText:SetPoint('CENTER', freshCooldown, 'CENTER', 0, 0)
	function freshCooldown:GetCountdownFontString() return freshText end
	feature:StyleCooldown(freshCooldown, freshIcon, false, true, 0)
	assert(freshText.parent.level == freshCooldown:GetFrameLevel(), 'HotJS regular timer was lifted above the Unity icon')
	combat = false
	ns.DB.squareCooldownIcons = false; feature:Disable(); Drain()
	assert(reloads == 1 and not next(driver.events), 'Style change must rebuild UI rather than restore exported art live')
end
Case(false, false); Case(true, false); Case(true, true)
Case(true, true, 0); Case(true, true, 12)
print('PASS square icons: inset footprint retains visual padding; optional inset black borders; four viewers and owned icons; disabled/pool/combat/ownership and reload restoration')
