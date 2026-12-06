--[[ Hooked — Modules\Bounties.lua
     Daily/Weekly/Monthly taken via deterministic seeds.
     seed = hash("Hooked" .. periodKey) → eigen xorshift32-PRNG (niet
     math.random — die is niet deterministisch over clients).
     Iedereen met de addon trekt zo exact dezelfde taken.
     Draw is puur geheugen (reproduceerbaar); progressie staat in HookedCharDB.
]]

local B = Hooked:Register("Bounties")
B.deps = { "DB", "EventBus", "BountyDefs", "Species" }

local NIGHT_FROM, NIGHT_TO = 21, 6

-- ===== seeds & PRNG ===========================================================

local function hash32(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
	return h
end

-- LCG i.p.v. xorshift: geen bit-library nodig, puur rekenkundig deterministisch
local function xorshift(state)
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function randInt(rnd, a, b) return a + math.floor(rnd() * (b - a + 1)) end

-- ===== periodes ===============================================================

function B:PeriodKey(period)
	if period == "daily" then
		return date("%Y-%j")
	elseif period == "weekly" then
		return date("%Y") .. "W" .. date("%W")
	end
	return date("%Y%m")
end

function B:ResetText(period)
	if period == "daily" then
		local t = date("!*t")
		return format(Hooked:S("reset_daily"), 23 - t.hour, 59 - t.min)
	elseif period == "weekly" then
		return Hooked:S("reset_weekly")
	end
	return format(Hooked:S("reset_monthly"), date("1 %B", time() + 32 * 86400))
end

-- ===== draw ====================================================================

function B:Draw(period)
	local defs = self.defs[period]
	local key = self:PeriodKey(period)
	local rnd = xorshift(hash32("Hooked" .. period .. key))
	local count = self.defs.COUNT[period]
	local used, out = {}, {}
	while #out < count do
		local i = randInt(rnd, 1, #defs)
		if not used[i] then
			used[i] = true
			out[#out + 1] = self:Instantiate(defs[i], rnd, i)
		end
	end
	return key, out
end

function B:Instantiate(def, rnd, slot)
	local b = {
		id = def.id .. "#" .. slot, kind = def.kind,
		minStars = def.minStars, minRarity = def.minRarity, times = def.times,
	}
	if def.nMin then b.need = randInt(rnd, def.nMin, def.nMax) end

	if def.kind == "species" or def.kind == "speciesZone" then
		local ids = {}
		for itemID, s in pairs(self.species.fish) do
			if def.kind ~= "speciesZone" or s.zones then ids[#ids + 1] = itemID end
		end
		if #ids == 0 then ids = { 6291 } end
		b.species = ids[randInt(rnd, 1, #ids)]
		b.fishName = self.species.fish[b.species].name
		if def.kind == "speciesZone" then
			local zs = self.species.fish[b.species].zones
			b.zone = zs[randInt(rnd, 1, #zs)]
		end
	end

	b.desc = self:Describe(b)
	b.need = b.need or b.times or 1
	return b
end

function B:Describe(b)
	local k = b.kind
	if k == "species"     then return format(Hooked:S("b_species"), b.need, b.fishName)
	elseif k == "speciesZone" then return format(Hooked:S("b_species_zone"), b.need, b.fishName, b.zone)
	elseif k == "perfect" then return format(Hooked:S("b_perfect"), b.need)
	elseif k == "streak"  then return format(Hooked:S("b_streak"), b.times, b.need)
	elseif k == "combo"   then return format(Hooked:S("b_combo"), b.need)
	elseif k == "nightCatch" then return format(Hooked:S("b_night"), b.need)
	elseif k == "zoneVariety" then return format(Hooked:S("b_zones"), b.need)
	elseif k == "stars"   then return format(Hooked:S("b_stars"), b.need, Hooked:Stars(b.minStars))
	elseif k == "rare"    then return format(Hooked:S("b_rare"), Hooked:Stars(b.minRarity or 4))
	elseif k == "count"   then return format(Hooked:S("b_count"), b.need)
	end
	return "Bounty"
end

-- ===== actieve set + progress ==================================================

function B:OnEnable(addon)
	self.db      = addon:Get("DB")
	self.bus     = addon:Get("EventBus")
	self.defs    = addon:Get("BountyDefs")
	self.species = addon:Get("Species")

	self.active = {} -- [period] = { key, list }
	for _, p in ipairs({ "daily", "weekly", "monthly" }) do self:Refresh(p) end

	self.bus:On("CATCH",         function(_, c) self:OnCatch(c) end)
	self.bus:On("PERFECT_CATCH", function(_, e) self:OnPerfect(e) end)
	self.bus:On("COMBO_CHANGED", function(_, e) self:OnCombo(e) end)
end

function B:Refresh(period)
	local key = self:PeriodKey(period)
	local a = self.active[period]
	if a and a.key == key then return end
	local newKey, list = self:Draw(period)
	self.active[period] = { key = newKey, list = list }
	-- progress-tabel voor deze periode aanmaken
	local prog = self.db:BountyProg()
	prog[newKey] = prog[newKey] or {}
	for _, b in ipairs(list) do
		prog[newKey][b.id] = prog[newKey][b.id] or { cur = 0, done = false, zones = {}, timesDone = 0 }
	end
	self.bus:Fire("BOUNTIES_REFRESHED", { period = period, key = newKey })
end

function B:Prog(period, bountyID)
	return self.db:BountyProg()[self.active[period].key][bountyID]
end

function B:Get(period)
	self:Refresh(period)
	local a = self.active[period]
	local out = {}
	for _, b in ipairs(a.list) do
		local p = self:Prog(period, b.id)
		out[#out + 1] = {
			id = b.id, kind = b.kind, desc = b.desc,
			cur = math.min(p.cur or 0, b.need), need = b.need, done = p.done,
		}
	end
	return out
end

-- ===== evaluatie ================================================================

local function bump(self, period, b, amount)
	local p = self:Prog(period, b.id)
	if p.done then return end
	p.cur = (p.cur or 0) + (amount or 1)
	if p.cur >= b.need then
		p.cur = b.need
		p.done = true
		self.bus:Fire("BOUNTY_DONE", { period = period, id = b.id, desc = b.desc })
		if period == "daily" then self:CheckDailyStreak() end
	end
	self.bus:Fire("BOUNTY_PROGRESS", { period = period, id = b.id, cur = p.cur, need = b.need })
end

function B:OnCatch(c)
	for _, period in ipairs({ "daily", "weekly", "monthly" }) do
		local a = self.active[period]
		for _, b in ipairs(a.list) do
			local p = self:Prog(period, b.id)
			if not p.done then
				local k = b.kind
				if k == "count" then bump(self, period, b)
				elseif k == "species" and c.itemID == b.species then bump(self, period, b)
				elseif k == "speciesZone" and c.itemID == b.species and c.zone == b.zone then bump(self, period, b)
				elseif k == "perfect" and c.perfect then bump(self, period, b)
				elseif k == "stars" and (c.rarity or 1) >= (b.minStars or 3) then bump(self, period, b)
				elseif k == "rare" and (c.rarity or 1) >= (b.minRarity or 4) then p.cur = b.need bump(self, period, b, 0)
				elseif k == "nightCatch" and (c.hour >= NIGHT_FROM or c.hour < NIGHT_TO) then bump(self, period, b)
				elseif k == "zoneVariety" and c.zone ~= "" and not p.zones[c.zone] then
					p.zones[c.zone] = true
					bump(self, period, b)
				end
			end
		end
	end
end

function B:OnPerfect(e)
	for _, period in ipairs({ "daily", "weekly", "monthly" }) do
		for _, b in ipairs(self.active[period].list) do
			local p = self:Prog(period, b.id)
			if b.kind == "streak" and not p.done and e.streak == b.need then
				p.timesDone = (p.timesDone or 0) + 1
				if p.timesDone >= (b.times or 1) then
					p.cur = b.need
					bump(self, period, b, 0)
				else
					p.cur = p.timesDone
					self.bus:Fire("BOUNTY_PROGRESS", { period = period, id = b.id, cur = p.cur, need = b.times })
				end
			end
		end
	end
end

function B:OnCombo(e)
	for _, period in ipairs({ "daily", "weekly", "monthly" }) do
		for _, b in ipairs(self.active[period].list) do
			local p = self:Prog(period, b.id)
			if b.kind == "combo" and not p.done and e.combo >= b.need then
				p.cur = b.need
				bump(self, period, b, 0)
			end
		end
	end
end

-- Daily-streak: +1 dag als álle dailies klaar zijn
function B:CheckDailyStreak()
	local allDone = true
	for _, b in ipairs(self.active.daily.list) do
		if not self:Prog("daily", b.id).done then allDone = false break end
	end
	if not allDone then return end
	local s = HookedDB.dailyStreak
	local today = date("%Y-%m-%d")
	if s.lastDate ~= today then
		local yesterday = date("%Y-%m-%d", time() - 86400)
		s.days = (s.lastDate == yesterday) and (s.days + 1) or 1
		s.lastDate = today
		self.bus:Fire("DAILY_STREAK", { days = s.days })
	end
end

-- Periode-rollover check (elke 5 s poll → datum kan verlopen tijdens sessie)
local bus = Hooked:Get("EventBus")
local acc = 0
bus:OnPoll(function()
	if not B.db then return end
	acc = acc + 0.2
	if acc < 5 then return end
	acc = 0
	for _, p in ipairs({ "daily", "weekly", "monthly" }) do B:Refresh(p) end
end)
