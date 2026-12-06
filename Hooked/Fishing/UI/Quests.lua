--[[ Hooked 2.0 - Fishing/UI/Quests.lua
     "Bounties" shell page: daily/weekly/monthly bounties (same tasks for
     everyone, seeded per period) + daily streak, and the achievement
     grid. Toasts for bounty / achievement / streak / peer trophies.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local WHITE8 = W.WHITE8

local Q = {}; F.Quests = Q

local function bar(parent, w)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(w, 4)
	b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
	b.bg:SetTexture(WHITE8); b.bg:SetVertexColor(T:C(C.slot))
	b.fg = b:CreateTexture(nil, "ARTWORK"); b.fg:SetPoint("TOPLEFT"); b.fg:SetPoint("BOTTOMLEFT")
	b.fg:SetTexture(WHITE8)
	function b:Set(p, col)
		p = math.max(0, math.min(1, p or 0))
		self.fg:SetWidth(math.max(1, w * p)); self.fg:SetVertexColor(T:C(col or C.fish))
		self.fg:SetShown(p > 0)
	end
	return b
end

local function achList()
	local A = Hooked:Get("Achievements")
	local ach = F:Data().ach or {}
	local t = F:Data().totals
	local out = {}
	for _, d in ipairs((A and A.DEFS) or {}) do
		local v = d.val(t) or 0
		out[#out + 1] = { id = d.id, name = Hooked:S("ach_" .. d.id),
			desc = format(Hooked:S(d.desc), d.show or d.need), done = ach[d.id], p = v / d.need }
	end
	local skill = F.Engine and F.Engine:Skill() or 0
	for _, need in ipairs((A and A.SKILL_GATES) or {}) do
		out[#out + 1] = { id = "s" .. need, name = Hooked:S("ach_s" .. need),
			desc = format(Hooked:S("achd_skill"), need), done = ach["s" .. need], p = skill / need }
	end
	local zN, zD, fN, fD = 0, 0, 0, 0
	for k in pairs(ach) do
		if k:find("^z:") then zD = zD + 1 elseif k:find("^f:") then fD = fD + 1 end
	end
	for _ in pairs((F:Data().stats or {}).zones or {}) do zN = zN + 4 end
	for _ in pairs(F:Data().logbook) do fN = fN + 4 end
	out[#out + 1] = { name = "Zone milestones", desc = "1 / 10 / 100 / 1000 catches per zone",
		info = format("%d / %d", zD, zN), done = zN > 0 and zD == zN, p = zN > 0 and zD / zN or 0 }
	out[#out + 1] = { name = "Species milestones", desc = "1 / 10 / 100 / 1000 of every fish",
		info = format("%d / %d", fD, fN), done = fN > 0 and fD == fN, p = fN > 0 and fD / fN or 0 }
	table.sort(out, function(a, b)
		if (a.done and 1 or 0) ~= (b.done and 1 or 0) then return not a.done end
		return (a.p or 0) > (b.p or 0)
	end)
	return out
end

function Q:CreatePage(parent)
	local page = CreateFrame("Frame", nil, parent)
	page:SetAllPoints()
	local st = { tab = "bounty" }
	local refresh

	local seg = W:Segment(page, { { id = "bounty", label = "bounties" }, { id = "ach", label = "achievements" } },
		function() return st.tab end, function(v) st.tab = v; refresh() end)
	seg:SetPoint("TOPLEFT", 16, -14)
	local streak = T:FS(page, 11, C.gold); streak:SetPoint("TOPRIGHT", -18, -16)
	local sep = W:Sep(page); sep:SetPoint("TOPLEFT", 14, -44); sep:SetPoint("RIGHT", -14, 0)

	-- bounty view
	local bv = CreateFrame("Frame", nil, page)
	bv:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -8); bv:SetPoint("BOTTOMRIGHT", -14, 10)
	bv.secs, bv.rows = {}, {}
	local y = 0
	for _, period in ipairs({ "daily", "weekly", "monthly" }) do
		local h = T:FS(bv, 10, C.fish); h:SetPoint("TOPLEFT", 4, -y); h:SetText(period:upper())
		local rs = T:FS(bv, 9, C.dim); rs:SetPoint("LEFT", h, "RIGHT", 10, 0)
		bv.secs[period] = rs
		y = y + 18
		bv.rows[period] = {}
		for i = 1, 3 do
			local r = CreateFrame("Frame", nil, bv, "BackdropTemplate")
			r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", 0, 0); r:SetHeight(30)
			r:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
			r:SetBackdropColor(T:C(C.panel2)); r:SetBackdropBorderColor(T:C(C.hairline))
			r.desc = T:FS(r, 10, C.txt); r.desc:SetPoint("TOPLEFT", 10, -5); r.desc:SetJustifyH("LEFT")
			r.cnt = T:FS(r, 10, C.mut); r.cnt:SetPoint("TOPRIGHT", -10, -5)
			r.bar = bar(r, 520); r.bar:SetPoint("BOTTOMLEFT", 10, 5)
			bv.rows[period][i] = r
			y = y + 34
		end
		y = y + 6
	end

	-- achievement view
	local list = W:ScrollList(page, 580, 370, {
		rowH = 34, gap = 3,
		makeRow = function(p2)
			local r = CreateFrame("Frame", nil, p2, "BackdropTemplate")
			r:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
			r.chk = T:FS(r, 14, C.good); r.chk:SetPoint("LEFT", 10, 0)
			r.name = T:FS(r, 10, C.txt); r.name:SetPoint("TOPLEFT", 34, -5)
			r.desc = T:FS(r, 9, C.mut); r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
			r.info = T:FS(r, 9, C.mut); r.info:SetPoint("RIGHT", -10, 4)
			r.bar = bar(r, 120); r.bar:SetPoint("BOTTOMRIGHT", -10, 6)
			return r
		end,
		bind = function(r, a)
			r:SetBackdropColor(T:C(a.done and C.panel2 or C.panel))
			r:SetBackdropBorderColor(T:C(a.done and C.line or C.hairline))
			r.chk:SetText(a.done and "v" or "-"); r.chk:SetTextColor(T:C(a.done and C.good or C.dim))
			r.name:SetText(a.name); r.name:SetTextColor(T:C(a.done and C.gold or C.txt))
			r.desc:SetText(a.desc)
			r.info:SetText(a.info or (a.done and "done" or format("%d%%", math.floor(math.min(1, a.p or 0) * 100))))
			r.bar:Set(a.done and 1 or a.p, a.done and C.good or C.fish)
		end,
	})
	list.clip:SetPoint("TOPLEFT", sep, "BOTTOMLEFT", 0, -8)

	refresh = function()
		local B = Hooked:Get("Bounties")
		local ds = F:Data().dailyStreak or {}
		streak:SetText(format("daily streak %dd", ds.days or 0))
		local isB = st.tab == "bounty"
		bv:SetShown(isB); list.clip:SetShown(not isB); if list.sb then list.sb:SetShown(not isB) end
		if isB and B and B.active then
			for period, rows in pairs(bv.rows) do
				local items = B:Get(period)
				bv.secs[period]:SetText(B:ResetText(period))
				for i, r in ipairs(rows) do
					local b = items[i]
					if b then
						r:Show()
						r.desc:SetText(b.desc); r.desc:SetTextColor(T:C(b.done and C.good or C.txt))
						r.cnt:SetText(b.done and "done" or format("%d / %d", b.cur, b.need))
						r.bar:Set(b.cur / math.max(1, b.need), b.done and C.good or C.fish)
					else r:Hide() end
				end
			end
		elseif not isB then
			list:SetEntries(achList())
		end
	end
	page:SetScript("OnShow", refresh)
	for _, e in ipairs({ "CATCH", "BOUNTY_PROGRESS", "BOUNTIES_REFRESHED", "ACH_UNLOCKED", "DAILY_STREAK" }) do
		ev:On(e, function() if page:IsShown() then refresh() end end)
	end
	return page
end

-- toasts
local function toast(body, icon, acc, title)
	if Hooked.Toast then Hooked.Toast:Show(body, icon, acc or "fish", title or "HOOKED") end
end
ev:On("BOUNTY_DONE", function(_, e)
	toast(e.desc, "Interface\\Icons\\INV_Misc_Note_01", "gold", e.period:upper() .. " BOUNTY")
	pcall(PlaySoundFile, "Interface\\AddOns\\Hooked\\Sounds\\Fishing\\win-bonus.mp3", "Master")
end)
ev:On("ACH_UNLOCKED", function(_, e)
	local name, body
	if e.kind == "zone" then
		name, body = e.zone, format(Hooked:S("achd_zone_catches"), e.need)
	elseif e.kind == "fish" then
		name, body = F.Species:DisplayName(e.itemID), format(Hooked:S("achd_fish_catches"), e.need)
	else
		name, body = Hooked:S("ach_" .. e.id), format(Hooked:S(e.desc or "achd_catches"), e.need or 0)
	end
	toast(name .. " - " .. body, "Interface\\Icons\\Achievement_General", "gold", "ACHIEVEMENT")
end)
ev:On("DAILY_STREAK", function(_, e)
	toast(format("all dailies done - streak %d days", e.days or 1), "Interface\\Icons\\INV_Misc_PocketWatch_01", "gold", "DAILY STREAK")
end)
ev:On("PEER_TROPHY", function(_, e)
	toast(format("%s caught %s %s", e.from or e.sender or "?", e.name or "?", Hooked:Stars(e.rarity or 5)),
		Hooked:ItemIcon(e.itemID), "fish", "GUILD TROPHY")
end)

Hooked:RegisterTool{
	id = "bounties", title = "Bounties",
	sub = "daily, weekly & monthly tasks + achievements",
	icon = "Interface\\Icons\\INV_Misc_Note_01", accent = "fish", order = 42,
	CreatePage = function(parent) return Q:CreatePage(parent) end,
}
