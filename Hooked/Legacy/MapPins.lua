--[[ Hooked 2.0 - Legacy/MapPins.lua
     Vangst-pins op de Blizzard-wereldkaart.
     Catch:Record slaat per vangst { mapID, x, y, itemID, rarity, zone, ts }
     op in HookedCharDB.mapSpots (rollend, max 500). Dit venster tekent
     die spots als gouden stipjes op de canvas van de geopende kaart —
     groter/helderder naarmate de vangst zeldzamer was, met tooltip.
     Toggle: Options → INTERFACE ("catch map pins").
]]

local MapPins = Hooked:Register("MapPins")
MapPins.deps = { "EventBus", "DB" }
MapPins.pins = {}

local MAX_PINS = 500
local FLAT = "Interface\\Buttons\\WHITE8X8"

-- canvas van de wereldkaart: retail = GetCanvas(), oud = ScrollContainer.Child
local function canvas()
	if not WorldMapFrame then return nil end
	if WorldMapFrame.GetCanvas then
		local ok, c = pcall(function() return WorldMapFrame:GetCanvas() end)
		if ok and c then return c end
	end
	local sc = WorldMapFrame.ScrollContainer
	return sc and sc.Child or nil
end

function MapPins:OnEnable(addon)
	self.bus   = addon:Get("EventBus")
	self.db    = addon:Get("DB")
	self.seen  = nil -- laatst getoonde mapID
end

local function pinTip(pin)
	local s = pin.spot
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	GameTooltip:SetText(Hooked:ItemName(s.i) or ("item " .. s.i))
	GameTooltip:AddLine(Hooked:Stars(s.r or 1), 1, 1, 1)
	if s.z and s.z ~= "" then
		GameTooltip:AddLine(s.z, 0.7, 0.7, 0.7)
	end
	if s.t then
		GameTooltip:AddLine(date("%d %b %y", s.t), 0.5, 0.5, 0.5)
	end
	GameTooltip:Show()
end

function MapPins:Pin(parent, i)
	local p = self.pins[i]
	if p then return p end
	p = CreateFrame("Button", nil, parent)
	p:SetSize(10, 10)
	p.dot = p:CreateTexture(nil, "OVERLAY")
	p.dot:SetAllPoints()
	p.dot:SetTexture("Interface\\AddOns\\Hooked\\Media\\circle.tga")
	p:SetScript("OnEnter", pinTip)
	p:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self.pins[i] = p
	return p
end

function MapPins:Refresh()
	if not self.db then return end -- nog niet geboot
	-- pins zijn Buttons + SetParent: protected tijdens combat → na combat
	if InCombatLockdown() then
		self.refreshDirty = true
		return
	end
	local cv = canvas()
	if not cv then return end
	if self.pinParent ~= cv then
		-- canvas-object gewisseld → pin-pool opnieuw parenten
		for _, p in ipairs(self.pins) do p:SetParent(cv) end
		self.pinParent = cv
	end
	local w, h = cv:GetSize()
	if not w or w == 0 then return end
	local mapID = WorldMapFrame:GetMapID()
	local fc = Hooked.Theme.colors.fish
	local shown = 0
	if self.db:Settings().catchMap ~= false then
		for _, s in ipairs(HookedCharDB.mapSpots or {}) do
			if s.m == mapID and shown < MAX_PINS then
				shown = shown + 1
				local p = self:Pin(cv, shown)
				p.spot = s
				local r = s.r or 1
				local sz = 6 + r * 1.6
				p:SetSize(sz, sz)
				p:SetPoint("CENTER", cv, "TOPLEFT", s.x * w, -s.y * h)
				p.dot:SetVertexColor(fc[1], fc[2], fc[3])
				p.dot:SetAlpha(0.45 + r * 0.11)
				p:SetFrameLevel(cv:GetFrameLevel() + 10 + r)
				p:Show()
			end
		end
	end
	for i = shown + 1, #self.pins do self.pins[i]:Hide() end
end

-- poll: is de kaart open en/of is de mapID gewisseld? (dekt OnShow +
-- kaart-wissels zonder op laadvolgorde van Blizzard_WorldMap te leunen)
local bus = Hooked:Get("EventBus")
bus:OnPoll(function()
	if not WorldMapFrame or not WorldMapFrame:IsShown() then
		MapPins.seen = nil
		return
	end
	local id = WorldMapFrame:GetMapID()
	if id ~= MapPins.seen then
		MapPins.seen = id
		MapPins:Refresh()
	end
end)

-- nieuwe vangst terwijl de kaart open staat → meteen hertekenen
bus:On("CATCH", function()
	if WorldMapFrame and WorldMapFrame:IsShown() then MapPins:Refresh() end
end)

bus:OnRegen(function()
	if MapPins.refreshDirty then
		MapPins.refreshDirty = nil
		MapPins:Refresh()
	end
end)
