--[[ Hooked 2.0 - Tools/Fishing/Modules/Catch.lua
     Records fish loot, rolls rarity/points, updates logbook + totals and
     fires CATCH for the HUD and milestone toasts.

     Loot detection via CHAT_MSG_LOOT ("You receive loot: [X]") - fires on
     every client, even when LOOT_READY is late. Only items inside the
     fish loot gate (Engine:LootGateOpen) count - trade/mailbox/other
     loot is ignored.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local Catch = {}; F.Catch = Catch

function Catch:Init()
	self.fishing = F.Engine
	-- session (not persisted) - items: per-species counter for bestSession
	self.session = { catches = 0, perfects = 0, rarest = 0, items = {} }
end

-- itemID from a loot message ("You receive loot: |cff...|Hitem:123|h[X]|h|r")
local function linkItemID(msg)
	local id = msg and msg:match("item:(%d+)")
	return id and tonumber(id) or nil
end

function Catch:Record(itemID, link)
	if not itemID then return end
	local sp = F.Species
	local rarity = sp:Rarity(itemID)
	local zone = GetRealZoneText and GetRealZoneText() or GetZoneText() or ""
	local sub = (GetMinimapZoneText and GetMinimapZoneText()) or ""
	if sub == "" then sub = zone end

	-- logbook + totals
	local db = F:Data()
	local lb = db.logbook
	local isNew = lb[itemID] == nil
	local e = lb[itemID] or { count = 0, bestRarity = 0, zones = {}, bestSession = 0 }
	e.zones = e.zones or {}
	e.subzones = e.subzones or {}
	e.count = e.count + 1
	e.zones[zone] = (e.zones[zone] or 0) + 1
	if sub ~= "" then e.subzones[sub] = (e.subzones[sub] or 0) + 1 end
	e.lastDate = date("%d %b %y")
	local isRecord = rarity > (e.bestRarity or 0)
	if isRecord then e.bestRarity = rarity; e.bestZone = zone end
	lb[itemID] = e

	local t = db.totals
	t.catches = t.catches + 1
	local isRarestEver = rarity > (t.rarest or 0)
	if isRarestEver then t.rarest = rarity; t.rarestItem = itemID end
	if rarity >= 4 then t.rare = (t.rare or 0) + 1 end
	t.vendorValue = (t.vendorValue or 0) + sp:Vendor(itemID)

	local name = sp:DisplayName(itemID,
		link and (link:match("%[(.-)%]")) or nil)

	local reaction = self.lastReaction
	self.lastReaction = nil
	local perfect = reaction ~= nil and reaction <= 0.5

	local catch = {
		itemID = itemID, name = name, rarity = rarity, stars = rarity,
		zone = zone, hour = tonumber(date("%H")),
		isTrophy = rarity >= 5,
		isRecord = isRecord, isRarestEver = isRarestEver, isNew = isNew,
		reaction = reaction, perfect = perfect,
	}

	-- recent list: last 10 catches
	local rec = db.recent
	rec[#rec + 1] = { itemID = itemID, name = name, rarity = rarity,
		zone = zone, ts = time(), perfect = perfect }
	while #rec > 10 do table.remove(rec, 1) end

	local s = self.session
	s.catches = s.catches + 1
	if perfect then s.perfects = s.perfects + 1
		t.perfect = (t.perfect or 0) + 1 end
	if rarity > s.rarest then s.rarest = rarity end
	s.items = s.items or {}
	s.items[itemID] = (s.items[itemID] or 0) + 1
	if s.items[itemID] > (e.bestSession or 0) then e.bestSession = s.items[itemID] end

	-- shared price watch: catches get priced once the AH scan runs
	if Hooked.PriceSource then Hooked.PriceSource:Watch(itemID) end

	ev:Fire("CATCH", catch)
	if perfect then
		ev:Fire("PERFECT_CATCH", { reaction = reaction })
	end
	if catch.isTrophy then
		ev:Fire("TROPHY_CAUGHT", catch)
	end

	-- personal milestones: hard moments as toast
	local Toast = Hooked.Toast
	if Toast then
		local icon = Hooked:ItemIcon(itemID)
		if t.catches == 1 then
			Toast:Show(F:S("ms_first"), icon, "fish", "FISHING")
		elseif catch.isNew then
			Toast:Show(format(F:S("ms_species"), name), icon, "fish", "FISHING")
		end
		if isRarestEver and t.catches > 1 then
			Toast:Show(F:S("ms_rarest"), icon, "gold", "FISHING")
		end
		if t.catches % 100 == 0 then
			Toast:Show(format(F:S("ms_nth"), t.catches), icon, "fish", "FISHING")
		end
	end
	Hooked.DB:FlushToVault()
end

function Catch:PrintSession()
	local s = self.session
	local pct = s.catches > 0 and math.floor(100 * s.perfects / s.catches) or 0
	F:Print(F:S("session_line"), s.catches, pct)
end

-- file-scope registrations (Camelot)

-- Primary loot route: "You receive loot: [item]" - only inside the fish
-- loot gate (bobber looted, not trade/mailbox/other loot).
ev:OnGameEvent("CHAT_MSG_LOOT", function(_, msg)
	if not Catch.fishing or not Catch.fishing:LootGateOpen() then return end
	local itemID = linkItemID(msg)
	if itemID then
		-- fish loot received -> the reel succeeded. Without this, looted
		-- stays false under autoloot (no LOOT_OPENED) and the poll fires
		-- FISH_MISS on every successful catch.
		Catch.fishing.looted = true
		local link = msg:match("(|c%x+|Hitem:[^|]+|h%[[^%]]+%]|h|r)") or msg:match("(%[[^%]]+%])")
		Catch:Record(itemID, link)
	end
end)

-- internal bus event (Engine fires it via ev:Fire), not a game event
ev:On("FISH_REEL", function(_, e)
	-- keep reaction time for the next CATCH record (same tick)
	Catch.lastReaction = e.reaction
end)
