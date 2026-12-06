--[[ Hooked 2.0 - Fishing/UI/Anglers.lua
     "Anglers" shell page: monthly leaderboards shared via guild/party
     (Grand Angler, Trophy Hunter, Precision Master), fishing events
     (STV Extravaganza timer + shared community events) and lifetime stats.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local WHITE8 = W.WHITE8

local A = {}; F.Anglers = A

local function card(parent, h)
	local c = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	c:SetHeight(h)
	c:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	c:SetBackdropColor(T:C(C.panel2)); c:SetBackdropBorderColor(T:C(C.hairline))
	return c
end

local function hms(s)
	s = math.floor(s or 0)
	if s >= 3600 then return format("%dh %02dm", s / 3600, (s % 3600) / 60) end
	return format("%dm", s / 60)
end

function A:CreatePage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	local st = { tab = "rank", comp = "angler" }
	local refresh

	local seg = W:Segment(page, { { id = "rank", label = "leaderboard" }, { id = "event", label = "events" },
		{ id = "stats", label = "lifetime" } }, function() return st.tab end, function(v) st.tab = v; refresh() end)
	seg:SetPoint("TOPLEFT", 16, -14)
	local sep = W:Sep(page); sep:SetPoint("TOPLEFT", 14, -44); sep:SetPoint("RIGHT", -14, 0)

	-- leaderboard
	local rank = CreateFrame("Frame", nil, page)
	rank:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -8); rank:SetPoint("BOTTOMRIGHT", -14, 10)
	local comp = W:Segment(rank, { { id = "angler", label = Hooked:S("comp_angler") },
		{ id = "trophy", label = Hooked:S("comp_trophy") }, { id = "precision", label = Hooked:S("comp_precision") } },
		function() return st.comp end, function(v) st.comp = v; refresh() end)
	comp:SetPoint("TOPLEFT", 2, 0)
	rank.me = T:FS(rank, 10, C.gold); rank.me:SetPoint("TOPRIGHT", -4, -4)
	local rl = W:ScrollList(rank, 580, 300, {
		rowH = 24, gap = 2,
		makeRow = function(p2)
			local r = card(p2, 24)
			r.pos = T:FS(r, 11, C.fish); r.pos:SetPoint("LEFT", 10, 0)
			r.name = T:FS(r, 10, C.txt); r.name:SetPoint("LEFT", 44, 0)
			r.guild = T:FS(r, 9, C.dim); r.guild:SetPoint("LEFT", 200, 0)
			r.val = T:FS(r, 10, C.gold); r.val:SetPoint("RIGHT", -10, 0)
			return r
		end,
		bind = function(r, d)
			r.pos:SetText("#" .. d.pos)
			r.name:SetText(d.name); r.name:SetTextColor(T:C(d.isSelf and C.gold or C.txt))
			r.guild:SetText(d.guild and ("<" .. d.guild .. ">") or "")
			r.val:SetText(d.valText)
			r:SetBackdropBorderColor(T:C(d.isSelf and C.bronzeDim or C.hairline))
		end,
	})
	rl.clip:SetPoint("TOPLEFT", comp, "BOTTOMLEFT", -2, -10)
	rank.hint = T:FS(rank, 9, C.dim); rank.hint:SetPoint("BOTTOMLEFT", 2, 0)
	rank.hint:SetText("season = this month - shared with guild & party members running Hooked")

	-- events
	local evv = CreateFrame("Frame", nil, page)
	evv:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -8); evv:SetPoint("BOTTOMRIGHT", -14, 10)
	local h1 = T:FS(evv, 10, C.fish); h1:SetPoint("TOPLEFT", 4, 0); h1:SetText("BLIZZARD EVENTS")
	evv.bl = {}
	for i = 1, 2 do
		local c = card(evv, 36); c:SetPoint("TOPLEFT", 0, -16 - (i - 1) * 40); c:SetPoint("RIGHT", 0, 0)
		c.name = T:FS(c, 10, C.txt); c.name:SetPoint("TOPLEFT", 10, -5)
		c.where = T:FS(c, 9, C.mut); c.where:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2)
		c.when = T:FS(c, 11, C.gold); c.when:SetPoint("RIGHT", -10, 0)
		evv.bl[i] = c
	end
	local h2 = T:FS(evv, 10, C.fish); h2:SetPoint("TOPLEFT", 4, -104); h2:SetText("COMMUNITY EVENTS")
	evv.cl = {}
	for i = 1, 5 do
		local c = card(evv, 26); c:SetPoint("TOPLEFT", 0, -120 - (i - 1) * 29); c:SetPoint("RIGHT", 0, 0)
		c.name = T:FS(c, 10, C.txt); c.name:SetPoint("LEFT", 10, 0)
		c.where = T:FS(c, 9, C.mut); c.where:SetPoint("LEFT", 230, 0)
		c.when = T:FS(c, 10, C.gold); c.when:SetPoint("RIGHT", -10, 0)
		evv.cl[i] = c
	end
	evv.none = T:FS(evv, 9, C.dim); evv.none:SetPoint("TOPLEFT", 8, -124); evv.none:SetText(Hooked:S("ev_none"))
	local h3 = T:FS(evv, 10, C.fish); h3:SetPoint("BOTTOMLEFT", 4, 52); h3:SetText("NEW COMMUNITY EVENT")
	local nameEb = W:EditBox(evv, 220, 22, "event name"); nameEb:SetPoint("BOTTOMLEFT", 2, 24)
	local whenEb = W:EditBox(evv, 140, 22, "2026-12-24 20:00"); whenEb:SetPoint("LEFT", nameEb, "RIGHT", 8, 0)
	local add = W:Button(evv, 110, 22, "add + share"); add:SetPoint("LEFT", whenEb, "RIGHT", 8, 0)
	local msg = T:FS(evv, 9, C.dim); msg:SetPoint("BOTTOMLEFT", 4, 6); msg:SetText(Hooked:S("ev_share"))
	add:SetScript("OnClick", function()
		local E = Hooked:Get("FishEvents")
		local nm = (nameEb:GetText() or ""):gsub("|", "")
		local ts = E and E:ParseWhen(whenEb:GetText() or "")
		if nm == "" or not ts then msg:SetText("|cffE1705C" .. Hooked:S("ev_badinput") .. "|r"); return end
		local where = (GetRealZoneText and GetRealZoneText()) or ""
		E:Add(nm, ts, where, UnitName("player"))
		local CM = Hooked:Get("Comms")
		if CM and CM.AnnounceEvent then pcall(CM.AnnounceEvent, CM, nm, ts, where) end
		msg:SetText(Hooked:S("ev_added")); nameEb:SetText(""); whenEb:SetText("")
		refresh()
	end)

	-- lifetime stats
	local sv = CreateFrame("Frame", nil, page)
	sv:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -8); sv:SetPoint("BOTTOMRIGHT", -14, 10)
	sv.cells = {}
	for i = 1, 12 do
		local c = card(sv, 52); c:SetWidth(186)
		c:SetPoint("TOPLEFT", ((i - 1) % 3) * 194, -math.floor((i - 1) / 3) * 58)
		c.v = T:FS(c, 14, C.fish); c.v:SetPoint("TOPLEFT", 10, -8)
		c.l = T:FS(c, 9, C.mut); c.l:SetPoint("TOPLEFT", c.v, "BOTTOMLEFT", 0, -4)
		sv.cells[i] = c
	end

	refresh = function()
		rank:SetShown(st.tab == "rank"); evv:SetShown(st.tab == "event"); sv:SetShown(st.tab == "stats")
		if st.tab == "rank" then
			local LB = Hooked:Get("Leaderboard")
			if not (LB and LB.db) then return end
			local rows, field = LB:Sorted(st.comp)
			for _, r in ipairs(rows) do r.valText = LB:FormatValue(field, r[field]) end
			rl:SetEntries(rows)
			local pos, n = LB:SelfPos(st.comp)
			rank.me:SetText(format("you: #%d of %d", pos or 0, n or 0))
		elseif st.tab == "event" then
			local E = Hooked:Get("FishEvents")
			if not E then return end
			local bl = E:Blizzard()
			for i, c in ipairs(evv.bl) do
				local e = bl[i]
				if e then
					c:Show(); c.name:SetText(Hooked:S(e.nameKey))
					c.where:SetText(Hooked:S(e.whereKey) .. (e.tipKey and (" - " .. Hooked:S(e.tipKey)) or ""))
					c.when:SetText(e.live and Hooked:S("ev_now") or E:Until(e.ts))
				else c:Hide() end
			end
			local cl = E:List()
			for i, c in ipairs(evv.cl) do
				local e = cl[i]
				if e then
					c:Show(); c.name:SetText(e.name or "?")
					c.where:SetText((e.where or "") .. (e.from and (" - " .. e.from) or ""))
					c.when:SetText(E:Until(e.ts))
				else c:Hide() end
			end
			evv.none:SetShown(#cl == 0)
		else
			local t = F:Data().totals
			local n = 0
			for _ in pairs(F:Data().logbook) do n = n + 1 end
			local zones = 0
			for _ in pairs((F:Data().stats or {}).zones or {}) do zones = zones + 1 end
			local pc = (t.catches or 0) > 0 and math.floor(100 * (t.perfect or t.perfects or 0) / t.catches) or 0
			local cells = {
				{ t.catches or 0, "catches" }, { t.points or 0, "points" }, { n, "species" },
				{ t.casts or 0, "casts" }, { hms(t.fishTime), "time fishing" }, { t.sessions or 0, "sessions" },
				{ "x" .. (t.bestCombo or 0), "best combo" }, { "x" .. (t.bestPerfectStreak or 0), "best perfect streak" },
				{ pc .. "%", "perfect rate" }, { t.rare or 0, "rare catches" }, { zones, "zones fished" },
				{ T:Money(t.vendorValue or 0), "vendor value" },
			}
			for i, c in ipairs(sv.cells) do c.v:SetText(tostring(cells[i][1])); c.l:SetText(cells[i][2]) end
		end
	end
	page:SetScript("OnShow", refresh)
	for _, e in ipairs({ "CATCH", "PEERS_UPDATED", "EVENT_UPDATED" }) do
		ev:On(e, function() if page:IsShown() then refresh() end end)
	end
	local acc = 0
	ev:OnPoll(function()
		acc = acc + 0.2
		if acc >= 15 and page:IsShown() and st.tab == "event" then acc = 0; refresh() end
	end)
	return page
end

Hooked:RegisterTool{
	id = "anglers", title = "Anglers",
	sub = "leaderboards, fishing events & lifetime stats",
	icon = "Interface\\Icons\\INV_Misc_Trophy_01", accent = "fish", order = 43,
	CreatePage = function(parent) return A:CreatePage(parent) end,
}
