--[[ Hooked 2.0 - Fishing/Modules/Score.lua
     v1 scoring on top of the 2.0 catch record: points (rarity x combo
     multiplier), per-zone / per-day stats, session points and the
     world-map catch spots. Called by Catch:Record right before CATCH.
]]

local F = Hooked:Get("Fishing")
local Score = {}; F.Score = Score

function Score:Apply(c, itemID, sub)
	local combo = Hooked:Get("Combo")
	local mult = (combo and combo.Mult) and combo:Mult() or 1
	local pts = F.Species:Points(itemID) * mult
	c.points, c.mult = pts, mult

	local db = F:Data()
	local t = db.totals
	t.points = (t.points or 0) + pts
	t.perfects = t.perfects or 0

	db.stats = db.stats or { zones = {}, days = {} }
	local st = db.stats
	local z = st.zones[c.zone]
	if not z then z = { catches = 0, points = 0, rarest = 0 }; st.zones[c.zone] = z end
	z.catches = z.catches + 1
	z.points = z.points + pts
	if c.rarity >= 4 then z.rares = (z.rares or 0) + 1 end
	if c.rarity > (z.rarest or 0) then z.rarest = c.rarity end
	local dkey = date("%Y-%m-%d")
	local d = st.days[dkey]
	if not d then d = { catches = 0, points = 0, perfects = 0 }; st.days[dkey] = d end
	d.catches = d.catches + 1
	d.points = d.points + pts
	if c.perfect then d.perfects = d.perfects + 1 end

	if F.Catch and F.Catch.session then
		local s = F.Catch.session
		s.points = (s.points or 0) + pts
	end

	local ch = Hooked2CharDB and Hooked2CharDB.fish
	if ch and C_Map and C_Map.GetBestMapForUnit then
		local mapID = C_Map.GetBestMapForUnit("player")
		local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
		if mapID and pos then
			ch.mapSpots = ch.mapSpots or {}
			local ms = ch.mapSpots
			ms[#ms + 1] = { m = mapID, x = pos.x, y = pos.y,
				i = itemID, r = c.rarity, z = sub, t = time() }
			while #ms > 500 do table.remove(ms, 1) end
		end
	end
end

-- casts, fishing time and sessions (gap > 5 min = new session)
local ev = Hooked:Get("Events")
local castAt
ev:On("FISH_STATE", function(_, e)
	if not e or not Hooked2DB then return end
	local t = F:Data().totals
	if e.state == "WAITING" and not castAt then
		castAt = GetTime()
		t.casts = (t.casts or 0) + 1
		if time() - (t.lastCastEnd or 0) > 300 then t.sessions = (t.sessions or 0) + 1 end
		local st = F:Data().stats
		local d = st and st.days and st.days[date("%Y-%m-%d")]
		if d then d.casts = (d.casts or 0) + 1 end
	elseif e.state == "IDLE" and castAt then
		t.fishTime = (t.fishTime or 0) + math.min(35, GetTime() - castAt)
		t.lastCastEnd = time()
		castAt = nil
	end
end)
