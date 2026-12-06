--[[ Hooked 2.0 - Tools/Fishing/UI/Page.lua
     Shell page for the Fishing tool: stats strip + logbook list.
     Logbook = every species ever caught with count, best rarity, top
     zone, last date. Data lives in Hooked2DB.fish.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

local function statRow(parent, y)
	local p = CreateFrame("Frame", nil, parent)
	p:SetPoint("TOPLEFT", 10, y); p:SetPoint("TOPRIGHT", -10, y)
	p:SetHeight(34)
	return p
end

function F:CreatePage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	local stats = {}

	-- stats strip
	local strip = statRow(page, -12)
	local function stat(x, label)
		local v = T:FS(strip, 14, C.fish); v:SetPoint("LEFT", x, 6); v:SetJustifyH("LEFT")
		local l = T:FS(strip, 9, C.mut); l:SetPoint("TOPLEFT", v, "BOTTOMLEFT", 0, -2)
		l:SetText(label)
		return v
	end
	stats.catches = stat(0, "catches")
	stats.species = stat(150, "species")
	stats.perfect = stat(300, "perfects")
	stats.value = stat(450, "vendor value")

	-- mode line
	local mode = T:FS(page, 10, C.mut)
	mode:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 6, -10)
	mode:SetJustifyH("LEFT")

	local sep = W:Sep(page); sep:SetPoint("TOPLEFT", mode, "BOTTOMLEFT", -6, -8)
	sep:SetPoint("RIGHT", -14, 0)

	-- logbook list
	local list = W:ScrollList(page, 560, 380, {
		rowH = 24, gap = 2,
		makeRow = function(p2)
			local r = CreateFrame("Frame", nil, p2)
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 2, 0)
			r.name = T:FS(r, 10, C.txt); r.name:SetPoint("LEFT", 28, 0)
			r.name:SetWidth(180); r.name:SetJustifyH("LEFT"); r.name:SetMaxLines(1)
			r.count = T:FS(r, 10, C.mut); r.count:SetPoint("LEFT", 216, 0)
			r.stars = T:FS(r, 10, C.fish); r.stars:SetPoint("LEFT", 260, 0)
			r.zone = T:FS(r, 9, C.mut); r.zone:SetPoint("LEFT", 316, 0)
			r.zone:SetWidth(130); r.zone:SetJustifyH("LEFT"); r.zone:SetMaxLines(1)
			r.date = T:FS(r, 9, C.dim); r.date:SetPoint("LEFT", 452, 0)
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(s)
				if s._id then
					GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
					GameTooltip:SetItemByID(s._id)
					GameTooltip:Show()
				end
			end)
			r:SetScript("OnLeave", function() GameTooltip:Hide() end)
			return r
		end,
		bind = function(r, e)
			r._id = e.id
			r.icon:SetTexture(W:Icon(e.id))
			r.name:SetText(e.name)
			r.count:SetText(e.count .. "x")
			r.stars:SetText(Hooked:Stars(e.rarity))
			r.zone:SetText(e.zone or "")
			r.date:SetText(e.date or "")
		end,
	})
	list.clip:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -10)
	page._list = list

	local function refresh()
		local db = F:Data()
		local t = db.totals
		local n = 0
		for _ in pairs(db.logbook) do n = n + 1 end
		stats.catches:SetText(tostring(t.catches or 0))
		stats.species:SetText(tostring(n))
		stats.perfect:SetText(tostring(t.perfect or 0))
		stats.value:SetText(T:Money(t.vendorValue or 0))
		local fs = F.Engine
		local set = F:Settings().gearSet or {}
		local gs = {}
		for _, k in ipairs({ "pole", "head", "hands", "feet" }) do
			if set[k] then gs[#gs + 1] = k end
		end
		mode:SetText(format("mode %s · rod %s · state %s · set %s",
			(fs and fs.mode) and "ON" or "off",
			F:RodEquipped() and "equipped" or "none",
			fs and fs.state or "-",
			#gs > 0 and table.concat(gs, "+") or "pole only"))

		local sp = F.Species
		local rows = {}
		for id, e in pairs(db.logbook) do
			local top, topN
			for z, c in pairs(e.zones or {}) do
				if not topN or c > topN then top, topN = z, c end
			end
			rows[#rows + 1] = {
				id = id, name = sp:DisplayName(id), count = e.count or 0,
				rarity = e.bestRarity or 1, zone = top, date = e.lastDate,
			}
		end
		table.sort(rows, function(a, b)
			if a.rarity ~= b.rarity then return a.rarity > b.rarity end
			return a.count > b.count
		end)
		list:SetEntries(rows)
	end
	page:SetScript("OnShow", refresh)
	ev:On("CATCH", function() if page:IsShown() then refresh() end end)

	return page
end
