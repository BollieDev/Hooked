--[[ Hooked 2.0 - Legacy/Compat.lua
     Bridge so the Hooked v1.x feature modules (combo, bounties,
     achievements, leaderboard, comms, events, prices, trivia) run on the
     2.0 core: EventBus = Events, Species = Fishing.Species, DB gets the
     v1 accessors, and HookedDB/HookedCharDB are proxies into Hooked2DB.fish
     and Hooked2CharDB.fish (only Hooked2DB/Hooked2CharDB are saved).
]]

local H = Hooked
local ev = H:Get("Events")
local DB = H:Get("DB")
local F = H:Get("Fishing")

H.modules.EventBus = ev; H.EventBus = ev
H.modules.Species = F.Species; H.Species = F.Species

local Sp = F.Species
Sp.POINTS = Sp.POINTS or { 1, 3, 8, 20, 60 }
function Sp:Points(id) return self.POINTS[self:Rarity(id)] or 1 end
function Sp:Get(id) return self.fish[id] end

local ACC = {
	totals = { catches = 0, perfects = 0, bestCombo = 0, bestPerfectStreak = 0,
		points = 0, rarest = 0, rare = 0, casts = 0, fishTime = 0, sessions = 0,
		vendorValue = 0, lastCastEnd = 0 },
	stats = { zones = {}, days = {} },
	ach = {}, peers = {}, commEvents = {},
	dailyStreak = { days = 0, lastDate = "" },
}
local CHAR = { meta = {}, bountyProgress = {}, seenSeeds = {}, ahPrices = {}, mapSpots = {} }
local SET = {
	mini = true, topCatches = false, lootWin = true, priceSource = "auto",
	catchMap = true, bountyWin = true, trophyCard = true, trivia = true,
	triviaChance = 25, comms = { guild = true, friends = true }, profTab = true,
}

local function fill(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then dst[k] = {}; fill(dst[k], v) else dst[k] = v end
		elseif type(v) == "table" and type(dst[k]) == "table" then fill(dst[k], v) end
	end
end

local function charFish()
	Hooked2CharDB.fish = Hooked2CharDB.fish or {}
	return Hooked2CharDB.fish
end

local baseInit = DB.OnInit
function DB:OnInit(...)
	baseInit(self, ...)
	local fish = F:Data()
	fill(fish, ACC)
	fill(charFish(), CHAR)
	fill(Hooked2DB.settings, SET)
end

-- v1 accessors
function DB:Logbook()    return F:Data().logbook end
function DB:Totals()     return F:Data().totals end
function DB:Peers()      return F:Data().peers end
function DB:Char()       return charFish() end
function DB:Meta()       return charFish().meta end
function DB:BountyProg() return charFish().bountyProgress end
function DB:UpdateMeta()
	local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
	local _, class = UnitClass("player")
	charFish().meta = { name = name, realm = realm, class = class,
		guild = GetGuildInfo and GetGuildInfo("player") or nil,
		faction = UnitFactionGroup and UnitFactionGroup("player") or nil,
		level = UnitLevel("player"), skill = F.Engine and F.Engine:Skill() or 0 }
end

-- proxies: v1 code reads/writes HookedDB.x / HookedCharDB.x directly
HookedDB = setmetatable({}, {
	__index = function(_, k)
		if k == "settings" then return Hooked2DB.settings end
		return F:Data()[k]
	end,
	__newindex = function(_, k, v) F:Data()[k] = v end,
})
HookedCharDB = setmetatable({}, {
	__index = function(_, k)
		if k == "recent" then return F:Data().recent end
		return charFish()[k]
	end,
	__newindex = function(_, k, v) charFish()[k] = v end,
})

-- open the Hooked shell (v1 opened its Board here)
function H:OpenBoard(tool)
	if self.Shell then
		if tool then self.Shell:Open(tool) else self.Shell:Toggle() end
	end
end

ev:OnGameEvent("PLAYER_ENTERING_WORLD", function() if DB.UpdateMeta then pcall(DB.UpdateMeta, DB) end end)
