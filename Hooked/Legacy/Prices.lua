--[[ Hooked! — Modules\Prices.lua
     Prijs-per-item voor de Top Catches-lijst. Bron configureerbaar via
     settings.priceSource: "auto" | "tsm" | "auc" | "ah" | "vendor".

     - tsm:     TSM_API.GetCustomPriceValue("dbMarket"/"dbMinBuyout")
     - auc:     AucAdvanced.API.GetMarketValue
     - ah:      eigen scan via de C_AuctionHouse-API — enkel de
                vis die je al gevangen hebt (logbook), resultaat
                = laagste buyout per stuk in HookedCharDB.ahPrices
     - vendor:  GetItemInfo sell price (index 11)
     auto probeert in die volgorde en valt terug op vendor.

     Best-effort: ontbrekende API's op deze client → nette fallback.
]]

local Prices = Hooked:Register("Prices")
Prices.deps = { "DB" }

Prices.SOURCES = { "auto", "tsm", "auc", "ah", "vendor" }

local function sellPrice(itemID)
	local gi = GetItemInfo or (C_Item and C_Item.GetItemInfo)
	if not gi then return nil end
	local ok, p = pcall(function() return select(11, gi(itemID)) end)
	return (ok and type(p) == "number" and p > 0) and p or nil
end

local function tsmPrice(itemID)
	local api = _G.TSM_API
	if not (api and api.GetCustomPriceValue) then return nil end
	local item = "i:" .. itemID
	for _, key in ipairs({ "dbMarket", "dbMinBuyout", "dbmarket", "dbminbuyout" }) do
		local ok, v = pcall(api.GetCustomPriceValue, key, item)
		if ok and type(v) == "number" and v > 0 then return v end
	end
	return nil
end

local function aucPrice(itemID)
	local api = _G.AucAdvanced and _G.AucAdvanced.API
	if not (api and api.GetMarketValue) then return nil end
	local ok, v = pcall(api.GetMarketValue, itemID)
	return (ok and type(v) == "number" and v > 0) and v or nil
end

local function ahCached(itemID)
	local ap = HookedCharDB and HookedCharDB.ahPrices
	return ap and ap[itemID] or nil
end

function Prices:OnEnable(addon)
	self.db = addon:Get("DB")
end

-- → copper-per-stuk, sourceId ("tsm"|"auc"|"ah"|"vendor")
function Prices:Of(itemID)
	if not itemID then return nil, "vendor" end
	local src = self.db:Settings().priceSource or "auto"
	local function vendor() return sellPrice(itemID), "vendor" end
	if src == "tsm" then
		local v = tsmPrice(itemID); if v then return v, "tsm" end; return vendor()
	elseif src == "auc" then
		local v = aucPrice(itemID); if v then return v, "auc" end; return vendor()
	elseif src == "ah" then
		local v = ahCached(itemID); if v then return v, "ah" end; return vendor()
	elseif src == "vendor" then
		return vendor()
	end
	local v = tsmPrice(itemID); if v then return v, "tsm" end
	v = aucPrice(itemID); if v then return v, "auc" end
	v = ahCached(itemID); if v then return v, "ah" end
	return vendor()
end

-- ===== eigen AH-scan (C_AuctionHouse-API, best-effort) =======================

local AH = C_AuctionHouse
local AH_SORTS = Enum and Enum.AuctionHouseSortOrder
	and { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } } or {}

local function ahOpen()
	local f = _G.AuctionHouseFrame or _G.AuctionFrame
	return f and f.IsShown and f:IsShown()
end

local function ahReady()
	return AH and AH.MakeItemKey and AH.SendSearchQuery
		and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo
		and AH.GetNumCommoditySearchResults and AH.GetCommoditySearchResultInfo
end

function Prices:QueueAhScan()
	if not ahReady() then return end
	if self.scanning or not ahOpen() then return end
	self.scanQueue = {}
	for id in pairs(HookedDB and HookedDB.logbook or {}) do
		local ok, key = pcall(AH.MakeItemKey, id)
		if ok and key then
			self.scanQueue[#self.scanQueue + 1] = { id = id, itemKey = key }
		end
	end
	if #self.scanQueue > 0 then
		self.scanning = true
		self.scanNext = 0
	end
end

-- één query per ~1,5 s (SendSearchQuery mag max 100/min)
function Prices:ScanTick()
	if not self.scanning then return end
	if not ahOpen() then self.scanning = nil; self.scanQueue = nil; self.scanPending = nil; return end
	if GetTime() < (self.scanNext or 0) then return end
	local q = table.remove(self.scanQueue, 1)
	if not q then
		self.scanning = nil
		self.db:FlushToVault()
		Hooked:Get("EventBus"):Fire("PRICES_UPDATED")
		return
	end
	self.scanNext = GetTime() + 1.5
	self.scanPending = q
	pcall(AH.SendSearchQuery, q.itemKey, AH_SORTS, false)
end

-- resultaat-events: laagste buyout/stuk voor de pending query
-- (commodity → unitPrice, los item → buyoutAmount / quantity)
function Prices:OnAuctionList()
	local q = self.scanPending
	if not q or not ahReady() then return end
	self.scanPending = nil
	local best
	for i = 1, AH.GetNumCommoditySearchResults(q.id) or 0 do
		local r = AH.GetCommoditySearchResultInfo(q.id, i)
		local p = r and tonumber(r.unitPrice)
		if p and p > 0 and (not best or p < best) then best = p end
	end
	for i = 1, AH.GetNumItemSearchResults(q.itemKey) or 0 do
		local r = AH.GetItemSearchResultInfo(q.itemKey, i)
		local p, n = r and tonumber(r.buyoutAmount), r and r.quantity
		if p and p > 0 and (n or 0) > 0 then
			local unit = math.floor(p / n)
			if not best or unit < best then best = unit end
		end
	end
	if best then
		HookedCharDB.ahPrices = HookedCharDB.ahPrices or {}
		HookedCharDB.ahPrices[q.id] = best
		Hooked:Get("EventBus"):Fire("PRICES_UPDATED")
	end
end

function Prices:IsScanning()
	return self.scanning and true or false
end

-- ===== file-scope game-events (Camelot) =======================================
local bus = Hooked:Get("EventBus")
-- auto-scan zodra het auction house open gaat (bron "ah" of "auto")
bus:OnGameEvent("AUCTION_HOUSE_SHOW", function()
	if not Prices.db then return end
	local src = Prices.db:Settings().priceSource or "auto"
	if src == "ah" or src == "auto" then Prices:QueueAhScan() end
end)
-- resultaat-events voor SendSearchQuery (item- én commodity-resultaten)
bus:OnGameEvent("AUCTION_HOUSE_NEW_RESULTS_RECEIVED", function()
	if Prices.db then Prices:OnAuctionList() end
end)
bus:OnGameEvent("ITEM_SEARCH_RESULTS_UPDATED", function()
	if Prices.db then Prices:OnAuctionList() end
end)
bus:OnGameEvent("COMMODITY_SEARCH_RESULTS_UPDATED", function()
	if Prices.db then Prices:OnAuctionList() end
end)
bus:OnPoll(function()
	if Prices.db and Prices.scanning then Prices:ScanTick() end
end)
