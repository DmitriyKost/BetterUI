local root = (arg[1] or ".") .. "/"
local file = assert(io.open(root .. "Modules/Cooldowns/CooldownManager.lua")); local source = file:read("*a"); file:close()
local first = assert(source:find("local function IsOpportunityItem(", 1, true))
local last = assert(source:find("local function ScanCooldownManager()", first, true))
local gateFirst = assert(source:find("local function OpportunityGlowEnabled()", 1, true))
local gateLast = assert(source:find("\nend", gateFirst, true)) + 4
local combat, stacks, present, spec, class, secret = false, 0, false, 260, "ROGUE", {}
local auraID = 195627
local db, objects, containers = { cooldownManagerOpportunityGlow = true }, {}, {}
local function Object(parent)
	local o = { parent = parent, shown = true, alpha = 1, children = {} }
	objects[#objects + 1] = o
	if parent then parent.children[#parent.children + 1] = o end
	function o:GetParent() return self.parent end
	function o:GetFrameLevel() return 10 end
	function o:IsForbidden() return self.forbidden == true end
	function o:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
	function o:SetParent(value) assert(not combat); self.parent = value end
	function o:SetAlpha(value) assert(not self.forbidden); self.alpha = value end
	function o:SetPoint(...) assert(not combat); self.point = { ... } end
	function o:SetFrameLevel(value) assert(not combat); self.level = value end
	function o:Hide() assert(not combat); self.shown = false end
	function o:Show() assert(not combat); self.shown = true end
	function o:CreateTexture() assert(not self.forbidden); return Object(self) end
	function o:SetAtlas(value) self.atlas = value end
	function o:GetStatusBarTexture()
		assert(not self.forbidden)
		self.texture = self.texture or Object(self); return self.texture
	end
	function o:SetApplicationBar(bar, options)
		self.bar, self.options = bar, options
		bar.forbidden = true
		for _, child in ipairs(bar.children) do child.forbidden = true end
	end
	function o:ApplyNative()
		for id, button in pairs(self.buttons or {}) do
			button.bar.shown = self.enabled and present and auraID == id and stacks >= button.options.minApplications or false
		end
	end
	function o:AddAuraSlot(key, filter, options)
		local id = tonumber(key:match('betterui%-opportunity%-six%-(%d+)'))
		assert((id == 195627 or id == 473192) and filter == "HELPFUL")
		assert(options.candidateFilters.includeSpellIDs[id] == true)
		self.buttons = self.buttons or {}; local button = Object(self); self.buttons[id] = button
		if id == 195627 then self.button = button end
		options.initializeFrame(button)
	end
	function o:SetEnabled(value) assert(not combat); self.enabled = value; self:ApplyNative() end
	function o:SetUnit(value) assert(type(value) == "string"); self.unit = value end
	function o:GetCooldownID() return self.cooldownID end
	function o:GetBaseSpellID() return self.spellID end
	function o:GetCooldownInfo() return self.info end
	function o:SetCooldownID(value) self.cooldownID = value end
	function o:ClearCooldownID() self.cooldownID = nil end
	return setmetatable(o, { __index = function(_, key)
		if key:match("^Set") or key == "EnableMouse" or key == "ClearAllPoints" then
			return function(self) assert(not self.forbidden, "Touched native renderer-owned display") end
		elseif key == "CreateAnimationGroup" then return function() error("Opportunity glow must not animate") end end
	end })
end
local env = setmetatable({
	NS = {},
	Feature = { _enabled = true }, GetDB = function() return db end,
	IsSecret = function(value) return value == secret end,
	InCombatLockdown = function() return combat end,
	UnitClassBase = function() return class end, GetSpecialization = function() return 1 end,
	GetSpecializationInfo = function() return spec end,
	LoadAuraContainer = function() return true end,
	CreateFrame = function(kind, _, parent)
		assert(not combat); local frame = Object(parent)
		if kind == "AuraContainer" then containers[#containers + 1] = frame end
		return frame
	end,
	hooksecurefunc = function(object, method, callback)
		local old = object[method]
		object[method] = function(self, ...) old(self, ...); callback(self, ...) end
	end,
	C_UnitAuras = { GetPlayerAuraBySpellID = function() error("Do not query restricted Opportunity stacks") end },
}, { __index = _G })
env._G = env
local loader = assert(loadstring("local opportunityOverlay; local OPPORTUNITY_AURAS = { [195627]=true, [473192]=true }; local opportunityCooldownIDs = {}; local opportunityHookedItems = setmetatable({}, {__mode='k'})\n"
	.. source:sub(gateFirst, gateLast) .. "\n" .. source:sub(first, last - 1)
	.. "\nreturn {match=IsOpportunityItem,attach=AttachOpportunityGlow,detach=DetachOpportunityGlow,findBar=FindOpportunityBarItem,enabled=OpportunityGlowEnabled,state=function()return opportunityOverlay end}"))
setfenv(loader, env); local glow = loader()
assert(glow.enabled()); spec = 259; assert(not glow.enabled()); spec = 260
class = "MONK"; assert(not glow.enabled()); class = "ROGUE"
db.cooldownManagerOpportunityGlow = false; assert(not glow.enabled()); db.cooldownManagerOpportunityGlow = true
local item = Object(); item.spellID, item.cooldownID = 195627, 40
assert(glow.match(item)); glow.attach(item)
local state = glow.state(); local container = state.container; local bar = container.button.bar
assert(state.host.parent == item and state.host.point[4] == 2 and state.host.point[5] == -2)
assert(bar.texture.alpha == 0 and bar.children[2].atlas == "UI-HUD-RotationHelper-ProcAltGlow")
local count = #objects
for _, value in ipairs({ 0, 1, 3, 5, 6, 5, 6, 0 }) do
	stacks, present = value, value > 0; container:ApplyNative()
	assert(bar.shown == (value == 6), "Native gate must show steady glow only at current six-stack cap")
end
combat, stacks, present = true, 6, true; container:ApplyNative()
item.spellID = secret
assert(glow.match(item), "Known CDM identity was lost when spell ID became private")
glow.attach(item); assert(#objects == count and state.host.alpha == 1 and bar.shown)
stacks = 5; container:ApplyNative(); assert(not bar.shown)
item.spellID = 999; item:SetCooldownID(41)
assert(state.host.alpha == 0 and not glow.match(item), "Pool reuse left glow on another spell")
glow.detach(); assert(state.host.alpha == 0)
combat = false; glow.detach(); assert(not container.enabled and not state.host.shown and state.item == nil)
item.spellID = 195627; item:SetCooldownID(40); assert(glow.match(item)); glow.attach(item)
assert(#containers == 1 and #objects == count and state.host.alpha == 1)
item:Hide(); assert(not state.host:IsVisible(), "Hidden/pool-released icon retained a visible overlay")
item:Show(); item:ClearCooldownID(); assert(state.host.alpha == 0)
local forbidden = Object(); forbidden.forbidden = true
assert(not glow.match(forbidden))
local linked = Object(); linked.spellID, linked.cooldownID = 185763, 51
assert(not glow.match(linked), 'A Pistol Shot spell entry alone matched the buff glow')
linked.info = { spellID = 185763, linkedSpellIDs = { 195627 } }
assert(glow.match(linked), 'Linked Opportunity buff metadata was rejected because the base was a cast spell')
linked.spellID, linked.info = secret, { linkedSpellIDs = secret }
assert(glow.match(linked), 'Private linked metadata lost its verified cooldown identity')
local trackedBar = Object(); trackedBar.spellID, trackedBar.cooldownID = 473192, 52
trackedBar.Bar, trackedBar.Icon = Object(trackedBar), Object(trackedBar)
env.BuffBarCooldownViewer = { itemFramePool = { EnumerateActive = function()
	local returned = false; return function() if not returned then returned = true; return trackedBar end end
end } }
assert(glow.findBar() == trackedBar, 'Tracked buff-bar pool was never searched')
glow.attach(trackedBar)
assert(state.host.parent == trackedBar.Icon and state.host.point[2] == trackedBar.Icon,
	'Tracked-bar glow stretches around the entire bar instead of its icon')
auraID, stacks, present = 473192, 6, true; container:ApplyNative()
assert(container.buttons[473192].bar.shown and not container.buttons[195627].bar.shown)
trackedBar.Icon:Hide(); assert(not state.host:IsVisible())
print("PASS Opportunity: native six-stack gate, verified/linked buff identities, buff-icon and tracked-bar icon layouts, combat-private cache, pooled reuse/clear, no stack queries and single-container reuse")
