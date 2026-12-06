--[[ Hooked — Modules\Leaderboard.lua
     Merge eigen score + peers → drie competities.
     Grand Angler   = meeste punten (zeldzame vissen wegen zwaarder)
     Trophy Hunter  = zeldzaamste enkelvangst (hoogste rarity)
     Precision      = hoogste perfect-streak
]]

local LB = Hooked:Register("Leaderboard")
LB.deps = { "DB", "EventBus" }

LB.COMPETITIONS = {
	{ id = "angler",    field = "points" },    -- labels: S("comp_angler") etc.
	{ id = "trophy",    field = "rarity" },
	{ id = "precision", field = "streak" },
}

function LB:OnEnable(addon)
	self.db  = addon:Get("DB")
	self.bus = addon:Get("EventBus")
end

function LB:Season()
	return tonumber(date("%Y%m"))
end

-- Eigen rij in het leaderboard-formaat
function LB:SelfRow()
	local m = self.db:Meta()
	local t = self.db:Totals()
	return {
		name = m.name or "?", guild = m.guild, isSelf = true,
		season = self:Season(), catches = t.catches or 0, points = t.points or 0,
		rarity = t.rarest or 0, streak = t.bestPerfectStreak or 0,
	}
end

-- Merged lijst: self + peers (alleen peers van het huidige seizoen)
function LB:Rows()
	local rows = { self:SelfRow() }
	local season = self:Season()
	for name, p in pairs(self.db:Peers()) do
		if p.season == season then
			rows[#rows + 1] = {
				name = name:match("^([^%-]+)") or name, guild = p.guild,
				season = p.season, points = p.points or 0,
				rarity = p.rarity or 0, streak = p.streak or 0,
				catches = p.catches or 0,
			}
		end
	end
	return rows
end

function LB:Sorted(competition)
	local field = "points"
	for _, c in ipairs(self.COMPETITIONS) do
		if c.id == competition then field = c.field end
	end
	local rows = self:Rows()
	table.sort(rows, function(a, b) return (a[field] or 0) > (b[field] or 0) end)
	for i, r in ipairs(rows) do r.pos = i end
	return rows, field
end

function LB:SelfPos(competition)
	local rows = self:Sorted(competition)
	for _, r in ipairs(rows) do
		if r.isSelf then return r.pos, #rows end
	end
	return nil, #rows
end

function LB:FormatValue(field, v)
	if field == "rarity" then return Hooked:Stars(math.max(v or 0, 1)) end
	if field == "streak" then return format("×%d", v or 0) end
	return tostring(BreakUpLargeNumbers and BreakUpLargeNumbers(v or 0) or v or 0)
end
