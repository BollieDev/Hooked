--[[ Hooked 2.0 - Fishing/UI/Dex.lua
     Fishdex: pokedex of every fish species per zone, caught or not.
     Zone pools = static classic table below + Species.zones hints +
     every zone the logbook ever recorded a catch in (self-learning).
     Caught cards show icon, count, own drop-% in that zone and last
     date; missing ones a dark silhouette with water/rarity hints.
     Header carries the fishing-guide bracket for the shown zone.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local WHITE8 = W.WHITE8 or "Interface\\Buttons\\WHITE8X8"

local Dex = {}; F.Dex = Dex

local IN  = { 6291, 6289, 6643, 6299 }            -- starter fresh water
local POOLS = {
	["Elwynn Forest"] = { 6291, 6289, 6643, 6299 },
	["Dun Morogh"] = { 6291, 6289, 6643, 6299 },
	["Tirisfal Glades"] = { 6291, 6289, 6643, 6299 },
	["Mulgore"] = { 6291, 6289, 6643, 6299 },
	["Teldrassil"] = { 6291, 6289, 6643, 6303, 6299 },
	["Durotar"] = { 6291, 6303, 6643, 6299 },
	["Stormwind City"] = { 6291, 6289 },
	["Ironforge"] = { 6291, 34484 },
	["Orgrimmar"] = { 6291, 34486 },
	["Undercity"] = { 6291 },
	["Thunder Bluff"] = { 6291 },
	["Darnassus"] = { 6291, 6289 },
	["Westfall"] = { 6291, 6289, 6303, 6361, 6358, 6645, 6644 },
	["Loch Modan"] = { 6289, 6308, 6317, 6644, 6292, 6294, 6295 },
	["Darkshore"] = { 6303, 6361, 6358, 6645, 12238, 6289 },
	["Silverpine Forest"] = { 6289, 6308, 6361, 6358, 6644 },
	["The Barrens"] = { 6289, 6522, 6303, 6361, 6644 },
	["Redridge Mountains"] = { 6289, 6308, 6644, 6300 },
	["Duskwood"] = { 6308, 6289, 21071, 6647, 6300, 6301 },
	["Ashenvale"] = { 6308, 21071, 8365, 6647 },
	["Wetlands"] = { 6308, 6289, 6358, 6362, 6645 },
	["Hillsbrad Foothills"] = { 6308, 6358, 6362, 21071, 6645 },
	["Stonetalon Mountains"] = { 6308, 21071, 8365, 6647 },
	["Arathi Highlands"] = { 8365, 21153, 6362, 6359, 8366 },
	["Desolace"] = { 8365, 6362, 6359, 4603, 6360 },
	["Stranglethorn Vale"] = { 8365, 6362, 6359, 4603, 6360, 13422, 6645, 8366 },
	["Dustwallow Marsh"] = { 8365, 6362, 6359, 4603, 21153 },
	["Swamp of Sorrows"] = { 8365, 13758, 6359, 21153 },
	["Tanaris"] = { 4603, 6359, 13754, 13888, 13422, 13893, 14017, 14018, 14019, 14020, 14021, 14022 },
	["Feralas"] = { 8365, 13758, 13754, 4603, 21153, 13881 },
	["The Hinterlands"] = { 8365, 13758, 13757, 4603, 21153, 13881 },
	["Azshara"] = { 13754, 13888, 13422, 4603, 13893, 13756, 13894, 13896, 13917, 13895 },
	["Felwood"] = { 13759, 13755, 13758, 13881 },
	["Un'Goro Crater"] = { 13758, 13757, 13760, 13889, 13891 },
	["Winterspring"] = { 13759, 13755, 13889, 13891 },
	["Moonglade"] = { 13759, 13755 },
	["Western Plaguelands"] = { 13758, 13757, 13889, 13890 },
	["Eastern Plaguelands"] = { 13758, 13757, 13889, 13890, 13891 },
	["Silithus"] = { 13758, 13756 },
}
Dex.POOLS = POOLS
local _ = IN

local function curZone()
	return (GetRealZoneText and GetRealZoneText()) or GetZoneText() or ""
end

-- union of static pool + species zone hints + logbook catches
function Dex:ZoneList(zone)
	local seen, out = {}, {}
	local function add(id) if id and not seen[id] then seen[id] = true; out[#out + 1] = id end end
	for _, id in ipairs(POOLS[zone] or {}) do add(id) end
	for id, s in pairs(F.Species.fish) do
		for _, z in ipairs(s.zones or {}) do if z == zone then add(id) end end
	end
	for id, e in pairs(F:Data().logbook) do
		if e.zones and e.zones[zone] then add(id) end
	end
	return out
end

function Dex:AllSpecies()
	local seen, out = {}, {}
	for id in pairs(F.Species.fish) do seen[id] = true; out[#out + 1] = id end
	for id in pairs(F:Data().logbook) do
		if not seen[id] then seen[id] = true; out[#out + 1] = id end
	end
	return out
end

function Dex:Zones()
	local seen, out = {}, {}
	local function add(z) if z and z ~= "" and not seen[z] then seen[z] = true; out[#out + 1] = z end end
	for z in pairs(POOLS) do add(z) end
	for _, s in pairs(F.Species.fish) do for _, z in ipairs(s.zones or {}) do add(z) end end
	for _, e in pairs(F:Data().logbook) do for z in pairs(e.zones or {}) do add(z) end end
	local min = function(z) return F.Guide:ZoneMin(z) or 999 end
	table.sort(out, function(a, b)
		if min(a) ~= min(b) then return min(a) < min(b) end
		return a < b
	end)
	return out
end

-- "x/y species here" for the zen clock / loot line
function Dex:Progress(zone)
	local lb = F:Data().logbook
	local list = self:ZoneList(zone or curZone())
	local n = 0
	for _, id in ipairs(list) do
		local e = lb[id]
		if e and e.zones and e.zones[zone or curZone()] then n = n + 1 end
	end
	return n, #list
end

local function category(id, s)
	local name = (s and s.name) or ""
	if name:find("Pound") then return "trophy" end
	if name:find("^Bloated") then return "bloated" end
	if s and s.rarity == 5 then return "special" end
	return "fish"
end

local WATER = { inland = "fresh water", coastal = "salt water", any = "any water" }
local COLS, CARD_W, CARD_H = 4, 134, 58

local function makeCard(parent)
	local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	c:SetSize(CARD_W, CARD_H)
	c:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(30, 30); c.icon:SetPoint("TOPLEFT", 6, -6)
	c.name = T:FS(c, 9, C.txt); c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 6, 0)
	c.name:SetPoint("RIGHT", -4, 0); c.name:SetJustifyH("LEFT"); c.name:SetMaxLines(2)
	c.stars = T:FS(c, 8, C.fish); c.stars:SetPoint("BOTTOMLEFT", 6, 5)
	c.info = T:FS(c, 8, C.mut); c.info:SetPoint("BOTTOMRIGHT", -6, 5); c.info:SetJustifyH("RIGHT")
	c:EnableMouse(true)
	c:SetScript("OnEnter", function(s)
		s:SetBackdropBorderColor(T:C(C.bronzeDim))
		if not s._id then return end
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
		if s._caught then
			GameTooltip:SetItemByID(s._id)
		else
			GameTooltip:AddLine("???", T:C(C.mut))
			GameTooltip:AddLine(s._hint or "", T:C(C.dim))
		end
		GameTooltip:Show()
	end)
	c:SetScript("OnLeave", function(s)
		s:SetBackdropBorderColor(T:C(s._caught and C.line or C.hairline)); GameTooltip:Hide()
	end)
	return c
end

local function bindCard(c, d)
	c._id, c._caught = d.id, d.caught
	local s = F.Species.fish[d.id]
	c.icon:SetTexture(W:Icon(d.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
	c.stars:SetText(Hooked:Stars(d.rarity))
	if d.caught then
		c:SetBackdropColor(T:C(C.panel2)); c:SetBackdropBorderColor(T:C(C.line))
		c.icon:SetDesaturated(false); c.icon:SetVertexColor(1, 1, 1)
		c.name:SetText(F.Species:DisplayName(d.id)); c.name:SetTextColor(T:C(C.txt))
		c.info:SetText(d.pct and format("%dx  %d%%", d.count, d.pct) or (d.count .. "x"))
		c.stars:SetAlpha(1)
	else
		c:SetBackdropColor(T:C(C.panel)); c:SetBackdropBorderColor(T:C(C.hairline))
		c.icon:SetDesaturated(true); c.icon:SetVertexColor(0.12, 0.12, 0.12)
		c.name:SetText("???"); c.name:SetTextColor(T:C(C.dim))
		c.info:SetText((s and WATER[s.water]) or "")
		c.stars:SetAlpha(0.45)
	end
	c._hint = format("%s - %s", (s and WATER[s.water]) or "unknown water",
		s and s.zones and table.concat(s.zones, ", ") or "keep fishing")
end

function Dex:CreatePage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	local st = { zone = nil, filter = "all", cat = "all" }

	local zoneFs = T:FS(page, 14, C.fish); zoneFs:SetPoint("TOPLEFT", 16, -14)
	local prog = T:FS(page, 10, C.mut); prog:SetPoint("TOPLEFT", zoneFs, "BOTTOMLEFT", 0, -3)
	local guide = T:FS(page, 9, C.dim); guide:SetPoint("TOPLEFT", prog, "BOTTOMLEFT", 0, -2)

	local refresh
	local function step(d)
		local zs = Dex:Zones()
		if st.zone == "*" then st.zone = zs[d > 0 and 1 or #zs]; return refresh() end
		local idx = 0
		for i, z in ipairs(zs) do if z == st.zone then idx = i end end
		idx = idx + d
		if idx < 1 or idx > #zs then st.zone = "*" else st.zone = zs[idx] end
		refresh()
	end
	local nxt = W:Button(page, 24, 20, ">", "ghost"); nxt:SetPoint("TOPRIGHT", -16, -14)
	local here = W:Button(page, 50, 20, "here", "ghost"); here:SetPoint("RIGHT", nxt, "LEFT", -4, 0)
	local all = W:Button(page, 40, 20, "all", "ghost"); all:SetPoint("RIGHT", here, "LEFT", -4, 0)
	local prev = W:Button(page, 24, 20, "<", "ghost"); prev:SetPoint("RIGHT", all, "LEFT", -4, 0)
	prev:SetScript("OnClick", function() step(-1) end)
	nxt:SetScript("OnClick", function() step(1) end)
	here:SetScript("OnClick", function() st.zone = curZone(); refresh() end)
	all:SetScript("OnClick", function() st.zone = "*"; refresh() end)

	local seg = W:Segment(page, {
		{ id = "all", label = "all" }, { id = "caught", label = "caught" }, { id = "missing", label = "missing" },
	}, function() return st.filter end, function(v) st.filter = v; refresh() end)
	seg:SetPoint("TOPRIGHT", -16, -40)
	local cat = W:Segment(page, {
		{ id = "all", label = "every" }, { id = "fish", label = "fish" }, { id = "trophy", label = "trophy" },
		{ id = "bloated", label = "bloated" }, { id = "special", label = "special" },
	}, function() return st.cat end, function(v) st.cat = v; refresh() end)
	cat:SetPoint("TOPRIGHT", seg, "BOTTOMRIGHT", 0, -4)

	local sep = W:Sep(page); sep:SetPoint("TOPLEFT", 14, -94); sep:SetPoint("RIGHT", -14, 0)

	local list = W:ScrollList(page, COLS * (CARD_W + 6) + 12, 330, {
		rowH = CARD_H, gap = 6,
		makeRow = function(p2)
			local r = CreateFrame("Frame", nil, p2)
			r.cards = {}
			for i = 1, COLS do
				local c = makeCard(r); c:SetPoint("LEFT", (i - 1) * (CARD_W + 6), 0)
				r.cards[i] = c
			end
			return r
		end,
		bind = function(r, row)
			for i = 1, COLS do
				local d = row[i]
				if d then r.cards[i]:Show(); bindCard(r.cards[i], d) else r.cards[i]:Hide() end
			end
		end,
	})
	list.clip:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 2, -10)
	local empty = T:FS(page, 10, C.dim); empty:SetPoint("TOP", sep, "BOTTOM", 0, -40)

	refresh = function()
		if not st.zone then st.zone = curZone() end
		local lb = F:Data().logbook
		local zone = st.zone
		local ids = zone == "*" and Dex:AllSpecies() or Dex:ZoneList(zone)
		local zoneTotal = 0
		if zone ~= "*" then
			for _, e in pairs(lb) do zoneTotal = zoneTotal + ((e.zones and e.zones[zone]) or 0) end
		end
		local cards, caughtN = {}, 0
		for _, id in ipairs(ids) do
			local s = F.Species.fish[id]
			local e = lb[id]
			local n = e and (zone == "*" and e.count or (e.zones and e.zones[zone])) or 0
			local caught = (n or 0) > 0
			if caught then caughtN = caughtN + 1 end
			local okF = st.filter == "all" or (st.filter == "caught") == caught
			local okC = st.cat == "all" or category(id, s) == st.cat
			if okF and okC then
				cards[#cards + 1] = {
					id = id, caught = caught, count = n or 0,
					rarity = (s and s.rarity) or (e and e.bestRarity) or 1,
					pct = (caught and zone ~= "*" and zoneTotal > 0) and math.floor(100 * n / zoneTotal + 0.5) or nil,
					name = F.Species:DisplayName(id),
				}
			end
		end
		table.sort(cards, function(a, b)
			if a.caught ~= b.caught then return a.caught end
			if a.rarity ~= b.rarity then return a.rarity < b.rarity end
			return a.name < b.name
		end)
		local rows = {}
		for i, d in ipairs(cards) do
			local ri = math.floor((i - 1) / COLS) + 1
			rows[ri] = rows[ri] or {}
			rows[ri][#rows[ri] + 1] = d
		end
		list:SetEntries(rows)
		zoneFs:SetText(zone == "*" and "All fish" or (zone ~= "" and zone or "Unknown zone"))
		prog:SetText(format("%d / %d species caught", caughtN, #ids))
		local min = zone ~= "*" and F.Guide:ZoneMin(zone)
		local skill = F.Engine and F.Engine.Skill and F.Engine:Skill() or 0
		if min then
			guide:SetText(format("junk-free from skill %d - yours %d%s", min, skill,
				skill < min and "  |cffE1705C(too low)|r" or ""))
		else
			local b
			for _, br in ipairs(F.Guide.brackets) do if skill >= br.lo and skill < br.hi then b = br end end
			b = b or F.Guide.brackets[#F.Guide.brackets]
			guide:SetText("best at your skill: " .. table.concat(b.zones, ", "))
		end
		empty:SetText(#cards == 0 and (#ids == 0 and "no fish known here yet - cast a line!" or "nothing matches this filter") or "")
	end
	page:SetScript("OnShow", function() st.zone = st.zone or curZone(); refresh() end)
	ev:On("CATCH", function() if page:IsShown() then refresh() end end)
	return page
end

Hooked:RegisterTool{
	id = "fishdex", title = "Fishdex",
	sub = "every fish per zone - caught or still a silhouette",
	icon = "Interface\\Icons\\INV_Misc_Book_09", accent = "fish", order = 41,
	CreatePage = function(parent) return Dex:CreatePage(parent) end,
	stats = function()
		local n, t = 0, #Dex:AllSpecies()
		for _ in pairs(F:Data().logbook) do n = n + 1 end
		return { { "species", n .. " / " .. t }, pct = t > 0 and n / t or 0 }
	end,
}
