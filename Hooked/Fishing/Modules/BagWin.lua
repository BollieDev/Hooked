--[[ Hooked 2.0 - Tools/Fishing/Modules/BagWin.lua
     Fish-mode side windows, anchored to the lure bar so the whole stack
     reads as one unit: HookedFishLast on the LEFT (your last catches),
     HookedFishBag on the RIGHT (every fish in your bags, count desc).
     Visibility follows fish mode; survives zen (keep-list in Engine).
     Toggle: Options -> Fishing -> "Fish bag panel".
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local BagWin = {}; F.BagWin = BagWin

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

local ROW_H, MAX_ROWS, MAX_RECENT = 18, 12, 4
local PANEL_W = 190

local function scanFish()
	-- catalog species + anything the logbook ever recorded (covers junk
	-- caught through the loot gate: lockboxes, potions...)
	local fish, lb = F.Species.fish, F:Data().logbook
	local out = {}
	for bag = 0, 5 do
		local n = C_Container.GetContainerNumSlots(bag) or 0
		for slot = 1, n do
			local id = C_Container.GetContainerItemID(bag, slot)
			if id and (fish[id] or lb[id]) then
				local info = C_Container.GetContainerItemInfo(bag, slot)
				out[id] = (out[id] or 0) + (info and info.stackCount or 1)
			end
		end
	end
	return out
end

function BagWin:Init()
	self:Build()

	ev:On("CATCH", function()
		if self.bag and self.bag:IsShown() then self:Refresh() end
	end)
	ev:OnGameEvent("BAG_UPDATE_DELAYED", function()
		if self.bag and self.bag:IsShown() then self:Refresh() end
	end)
	-- self-healing visibility: the fish-mode show can be swallowed by
	-- protected-call timing on this client (zen reparent in the same
	-- frame) -> re-assert desired state every tick
	ev:OnPoll(function()
		if not self.bag then return end
		local want = F.Engine and F.Engine.mode
			and F:Settings().bagWin ~= false
		if InCombatLockdown() then return end
		for _, fr in ipairs({ self.bag, self.last }) do
			if want and not fr:IsShown() then
				pcall(fr.Show, fr)
				if fr == self.bag then self:Refresh() end
			elseif not want and fr:IsShown() then
				pcall(fr.Hide, fr)
			end
		end
	end)
	ev:OnRegen(function()
		if self.refreshDirty then
			self.refreshDirty = nil
			if self.bag and self.bag:IsShown() then self:Refresh() end
		end
	end)
end

local function makeRow(f, width)
	local r = CreateFrame("Frame", nil, f)
	r:SetSize(width - 20, ROW_H)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(row)
		if not row.itemID or not GameTooltip then return end
		GameTooltip:SetOwner(row, "ANCHOR_LEFT")
		pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. row.itemID)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(15, 15)
	r.icon:SetPoint("LEFT", 0, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.name = T:FS(r, 10, C.txt)
	r.name:SetPoint("LEFT", 19, 0)
	r.name:SetWidth(width - 70)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.ct = T:FS(r, 10, C.bronze)
	r.ct:SetPoint("RIGHT", 0, 0)
	r:Hide()
	return r
end

local function makePanel(name, title)
	local f = W:Panel(UIParent, PANEL_W, 100, name, "panel")
	f:SetFrameStrata("MEDIUM")
	f:Hide()
	f.title = T:FS(f, 10, C.gold)
	f.title:SetPoint("TOPLEFT", 10, -8)
	f.title:SetText(title)
	-- mousewheel scroll, no scrollbar: rows shift within the fixed height
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(fr, delta)
		fr.offset = math.max(0, (fr.offset or 0) - delta)
		if BagWin.Refresh then BagWin:Refresh() end
	end)
	return f
end

function BagWin:Build()
	-- right: fish in bags
	local bag = makePanel("HookedFishBag", "fish bag")
	self.bag = bag
	bag.rows = {}
	for i = 1, MAX_ROWS do bag.rows[i] = makeRow(bag, PANEL_W) end
	bag.empty = T:FS(bag, 9, C.mut)
	bag.empty:SetText("no fish in bags")
	bag.empty:Hide()

	-- left: last catches
	local last = makePanel("HookedFishLast", "last catches")
	self.last = last
	last.rows = {}
	for i = 1, MAX_RECENT do last.rows[i] = makeRow(last, PANEL_W) end
	last.empty = T:FS(last, 9, C.mut)
	last.empty:SetText("no catches yet")
	last.empty:Hide()

	self:Anchor()
end

function BagWin:Anchor()
	local hud = F.Hud and F.Hud.frame
	if not hud then return end
	if InCombatLockdown() then return end
	-- two-point anchors: top kisses the cast pill's top edge, bottom the
	-- clock row's bottom edge - WoW computes the height live, so the side
	-- windows always span exactly the stack's height
	local clock = _G.HookedFishClock
	local ctrl = _G.HookedFishCtrl
	local cb = _G.HookedFishCastbar or hud
	self.last:ClearAllPoints()
	self.last:SetPoint("TOPRIGHT", cb, "TOPLEFT", -8, 0)
	if clock then
		self.last:SetPoint("BOTTOMRIGHT", clock, "BOTTOMLEFT", -8, 0)
	end
	self.bag:ClearAllPoints()
	self.bag:SetPoint("TOPLEFT", cb, "TOPRIGHT", 8, 0)
	if ctrl then
		self.bag:SetPoint("BOTTOMLEFT", ctrl, "BOTTOMRIGHT", 8, 0)
	end
end

local function fillRows(f, list, fmtCount)
	local y = -26
	-- panel height is anchor-driven (spans the stack) - fill only what
	-- fits, mousewheel scrolls the rest (no scrollbar chrome)
	local fits = math.max(1, math.floor(((f:GetHeight() or 100) - 30) / ROW_H))
	local off = math.min(f.offset or 0, math.max(0, #list - fits))
	f.offset = off
	local shown = math.min(#list - off, #f.rows, fits)
	for i = 1, shown do
		local r = f.rows[i]
		local c = list[i + off]
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 10, y)
		r.itemID = c.id
		r.icon:SetTexture(Hooked:ItemIcon(c.id) or "Interface\\Icons\\INV_Misc_Fish_02")
		local col = c.rare >= 4 and C.good or C.txt
		r.name:SetText("|cFF" .. T:Hex(col) .. (c.name or "?") .. "|r")
		r.ct:SetText(fmtCount(c))
		r:Show()
		y = y - ROW_H
	end
	for i = shown + 1, #f.rows do f.rows[i]:Hide() end
	if shown == 0 then
		f.empty:ClearAllPoints()
		f.empty:SetPoint("TOPLEFT", 10, y)
		f.empty:Show()
		y = y - 14
	else
		f.empty:Hide()
	end
	return -y + 8
end

function BagWin:Refresh()
	if not self.bag then return end
	if InCombatLockdown() then
		self.refreshDirty = true
		return
	end
	self:Anchor()

	-- right: fish in bags, count desc
	local counts = scanFish()
	local bagList = {}
	for id, ct in pairs(counts) do
		bagList[#bagList + 1] = { id = id, ct = ct,
			name = Hooked:ItemName(id),
			rare = F.Species:Rarity(id) }
	end
	table.sort(bagList, function(a, b)
		if a.ct ~= b.ct then return a.ct > b.ct end
		return (a.name or "") < (b.name or "")
	end)
	fillRows(self.bag, bagList, function(c) return "x" .. c.ct end)

	-- left: last catches, newest first
	local rec = F:Data().recent
	local lastList = {}
	for i = math.max(1, #rec - MAX_RECENT + 1), #rec do
		local e = rec[i]
		lastList[#lastList + 1] = { id = e.itemID, name = e.name,
			rare = e.rarity or 1, perfect = e.perfect }
	end
	-- newest on top
	local rev = {}
	for i = #lastList, 1, -1 do rev[#rev + 1] = lastList[i] end
	fillRows(self.last, rev, function(c)
		return c.perfect and ("|cFF" .. T:Hex(C.gold) .. "!|r") or ""
	end)
end
