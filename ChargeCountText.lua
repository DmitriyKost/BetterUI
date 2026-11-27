local _, NS = ...
local Feature = {}
NS.Features.ChargeCountText = Feature
local driver = CreateFrame("Frame")
local originals = setmetatable({}, { __mode = "k" })
local viewers = setmetatable({}, { __mode = "k" })
local function Public(value) if not (issecretvalue and issecretvalue(value)) then return value end end
local function Accessible(value) return Public(value) and not (value.IsForbidden and value:IsForbidden()) end
local function Style(item)
	if not Feature._enabled or not Accessible(item) then return end
	local frame = item.ChargeCount
	local text = Accessible(frame) and frame.Current
	if not Accessible(text) or not text.SetFontObject or not _G.GameFontHighlightOutline then return end
	if not originals[text] then
		local font = text.GetFontObject and Public(text:GetFontObject())
		if not font then return end
		local color
		if text.GetTextColor then
			local r, g, b, a = text:GetTextColor()
			if type(Public(r)) == "number" and type(Public(g)) == "number" and type(Public(b)) == "number" and type(Public(a)) == "number" then color = { r, g, b, a } end
		end
		local scale = text.GetScale and Public(text:GetScale())
		originals[text] = { font = font, color = color, scale = type(scale) == "number" and scale or nil }
	end
	-- Same native outlined font as Skyriding's Second Wind count. Never read
	-- charge values, resize native frames or alter anchors/count visibility.
	text:SetFontObject(_G.GameFontHighlightOutline)
	-- Both the old number font and the new outlined font are 12pt for
	-- Roman text. Explicitly enlarge the label without changing native
	-- FontObjects or repeatedly multiplying its current scale on reuse.
	local scale = originals[text].scale
	if scale and text.SetScale then text:SetScale(scale * 7 / 6) end
	text:SetTextColor(0, 1, 1, 1)
end
local function Scan()
	if not Feature._enabled then return end
	for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer" }) do
		local viewer = _G[name]
		if Accessible(viewer) then
			if not viewers[viewer] and viewer.OnAcquireItemFrame then
				viewers[viewer] = true
				hooksecurefunc(viewer, "OnAcquireItemFrame", function(_, item) Style(item) end)
			end
			local pool = viewer.itemFramePool
			if pool and pool.EnumerateActive then for item in pool:EnumerateActive() do Style(item) end end
		end
	end
end
function Feature:Enable()
	self._enabled = true
	driver:RegisterEvent("ADDON_LOADED"); driver:RegisterEvent("COOLDOWN_VIEWER_DATA_LOADED")
	Scan()
end
function Feature:Disable()
	if not self._enabled then return end
	self._enabled = false; driver:UnregisterAllEvents()
	for text, saved in pairs(originals) do
		if Accessible(text) then
			text:SetFontObject(saved.font)
			if saved.scale and text.SetScale then text:SetScale(saved.scale) end
			if saved.color then text:SetTextColor(unpack(saved.color)) end
		end
		originals[text] = nil
	end
end
driver:SetScript("OnEvent", Scan)
