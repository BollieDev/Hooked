--[[ Hooked — Modules\Achievements.lua
     Milestones: eerste vangst, X vangsten, perfects, rare catches,
     combo's en daily-streaks. Unlock eenmalig → ACH_UNLOCKED → toast.
     Achievements tellen NIET mee voor de leaderboard.
]]

local Ach = Hooked:Register("Achievements")
Ach.deps = { "DB", "EventBus" }

-- Fishing-skill milestones (classic ranks: 75/150/225/300)
local SKILL_GATES = { 75, 150, 225, 300 }

-- Huidige fishing-skill via de skill-lines (GetProfessionInfo bestaat
-- niet overal). Naam = gelokaliseerde spell-naam van Fishing (7620).
local function FishingSkill()
	if not GetNumSkillLines or not GetSkillLineInfo then return nil end
	local want = (GetSpellInfo and GetSpellInfo(7620)) or "Fishing"
	for i = 1, GetNumSkillLines() do
		local name, _, _, rank = GetSkillLineInfo(i)
		if name == want or name == "Fishing" or name == "Vissen" then
			return rank or 0
		end
	end
	return nil
end

-- aantal ontdekte soorten in het journal (lifetime)
local function UniqueSpecies()
	local n = 0
	for _, e in pairs(HookedDB.logbook or {}) do
		if (e.count or 0) > 0 then n = n + 1 end
	end
	return n
end

-- { id, val(totals) → huidige waarde, need, show?, descKey }
-- `show` = weergave-string voor de toast (tijd/geld), `need` = drempel
local DEFS = {
	{ id = "c1",    val = function(t) return t.catches end,            need = 1,    desc = "achd_catches" },
	{ id = "c10",   val = function(t) return t.catches end,            need = 10,   desc = "achd_catches" },
	{ id = "c100",  val = function(t) return t.catches end,            need = 100,  desc = "achd_catches" },
	{ id = "c250",  val = function(t) return t.catches end,            need = 250,  desc = "achd_catches" },
	{ id = "c500",  val = function(t) return t.catches end,            need = 500,  desc = "achd_catches" },
	{ id = "c1000", val = function(t) return t.catches end,            need = 1000, desc = "achd_catches" },
	{ id = "c10000",val = function(t) return t.catches end,            need = 10000,   desc = "achd_catches" },
	{ id = "c1m",   val = function(t) return t.catches end,            need = 1000000, desc = "achd_catches" },
	{ id = "p1",    val = function(t) return t.perfects end,           need = 1,    desc = "achd_perfects" },
	{ id = "p50",   val = function(t) return t.perfects end,           need = 50,   desc = "achd_perfects" },
	{ id = "p200",  val = function(t) return t.perfects end,           need = 200,  desc = "achd_perfects" },
	{ id = "r1",    val = function(t) return t.rare or 0 end,          need = 1,    desc = "achd_rare" },
	{ id = "r25",   val = function(t) return t.rare or 0 end,          need = 25,   desc = "achd_rare" },
	{ id = "t5",    val = function(t) return t.rarest or 0 end,        need = 5,    desc = "achd_trophy" },
	{ id = "x15",   val = function(t) return t.bestCombo or 0 end,     need = 15,   desc = "achd_combo" },
	{ id = "x30",   val = function(t) return t.bestCombo or 0 end,     need = 30,   desc = "achd_combo" },
	{ id = "d7",    val = function() return HookedDB.dailyStreak.days or 0 end, need = 7, desc = "achd_streak" },
	-- lifetime stats (Stats-tab → LIFETIME grid)
	{ id = "cast100",  val = function(t) return t.casts or 0 end,      need = 100,    desc = "achd_casts" },
	{ id = "cast500",  val = function(t) return t.casts or 0 end,      need = 500,    desc = "achd_casts" },
	{ id = "cast2500", val = function(t) return t.casts or 0 end,      need = 2500,   desc = "achd_casts" },
	{ id = "sess10",   val = function(t) return t.sessions or 0 end,   need = 10,     desc = "achd_sessions" },
	{ id = "sess50",   val = function(t) return t.sessions or 0 end,   need = 50,     desc = "achd_sessions" },
	{ id = "time1",    val = function(t) return t.fishTime or 0 end,   need = 3600,   show = "1h",  desc = "achd_time" },
	{ id = "time10",   val = function(t) return t.fishTime or 0 end,   need = 36000,  show = "10h", desc = "achd_time" },
	{ id = "time24",   val = function(t) return t.fishTime or 0 end,   need = 86400,  show = "24h", desc = "achd_time" },
	{ id = "u10",      val = function() return UniqueSpecies() end,    need = 10,     desc = "achd_unique" },
	{ id = "u20",      val = function() return UniqueSpecies() end,    need = 20,     desc = "achd_unique" },
	{ id = "u30",      val = function() return UniqueSpecies() end,    need = 30,     desc = "achd_unique" },
	{ id = "v1",       val = function(t) return t.vendorValue or 0 end, need = 10000,  show = "1g",  desc = "achd_vendor" },
	{ id = "v10",      val = function(t) return t.vendorValue or 0 end, need = 100000, show = "10g", desc = "achd_vendor" },
}
Ach.DEFS = DEFS
Ach.SKILL_GATES = SKILL_GATES

-- dynamische milestones: per zone en per vis-soort
Ach.ZONE_TIERS = { 1, 10, 100, 1000 }
Ach.FISH_TIERS = { 1, 10, 100, 1000 }

function Ach:OnEnable(addon)
	self.db  = addon:Get("DB")
	self.bus = addon:Get("EventBus")

	self.bus:On("CATCH",         function() self:Check() end)
	self.bus:On("COMBO_CHANGED", function() self:Check() end)
	self.bus:On("DAILY_STREAK",  function() self:Check() end)
	self.bus:On("FISH_STATE",    function() self:Check() end) -- casts/sessies/tijd updaten per cast

	self:CheckSkill()
end

-- Fishing-skill gates: bij eerste scan worden al bereikte ranks meteen
-- unlocked (retro, eenmalig — ach[] is persistent). Daarna vuurt alleen
-- een unlock als de skill echt een gate passeert.
function Ach:CheckSkill()
	local skill = FishingSkill()
	if not skill then return end
	local ch = HookedCharDB
	local prev = ch.fishSkill
	ch.fishSkill = skill
	if prev and skill <= prev then return end
	local ach = HookedDB.ach
	for _, need in ipairs(SKILL_GATES) do
		local id = "s" .. need
		if not ach[id] and skill >= need then
			ach[id] = true
			self.bus:Fire("ACH_UNLOCKED", { id = id, need = need, desc = "achd_skill" })
		end
	end
end

function Ach:Check()
	local ach = HookedDB.ach
	local t = self.db:Totals()
	for _, d in ipairs(DEFS) do
		if not ach[d.id] and d.val(t) >= d.need then
			ach[d.id] = true
			self.bus:Fire("ACH_UNLOCKED", { id = d.id,
				need = d.show or d.need, desc = d.desc })
		end
	end

	-- per-zone: first / 10 / 100 / 1000 vangsten per zone
	local st = HookedDB.stats
	for zname, z in pairs((st and st.zones) or {}) do
		local c = z.catches or 0
		for _, need in ipairs(self.ZONE_TIERS) do
			local id = "z:" .. zname .. ":" .. need
			if not ach[id] and c >= need then
				ach[id] = true
				self.bus:Fire("ACH_UNLOCKED", { id = id, kind = "zone",
					zone = zname, need = need })
			end
		end
	end

	-- per-fish: first / 10 / 100 / 1000 van elke soort
	for itemID, e in pairs(HookedDB.logbook or {}) do
		local c = e.count or 0
		for _, need in ipairs(self.FISH_TIERS) do
			local id = "f:" .. itemID .. ":" .. need
			if not ach[id] and c >= need then
				ach[id] = true
				self.bus:Fire("ACH_UNLOCKED", { id = id, kind = "fish",
					itemID = itemID, need = need })
			end
		end
	end
end

-- Skill-ups live op file-scope (Camelot-regel). SKILL_LINES_CHANGED vuurt
-- ook bij login — de fishSkill-baseline in CheckSkill houdt dat netjes.
local bootBus = Hooked:Get("EventBus")
bootBus:OnGameEvent("SKILL_LINES_CHANGED", function()
	if Ach.CheckSkill then Ach:CheckSkill() end
end)
