--[[ Hooked 2.0 - Tools/Fishing/Init.lua
     Fishing: one-key fishing mode + fish music (lifted from Artisan's Guild 2.0's
     Hooked-based tool). Sub-modules are plain tables on the namespace:
     F.Engine / F.Catch / F.Audio / F.Hud / F.ZenClock - files
     load in toc order, F:OnEnable wires them in dependency order.

     Settings: Hooked2DB.settings.fishing (core DB, vault-mirrored).
     Catch data: Hooked2DB.fish (account-wide: logbook/totals/recent -
     one table is enough).
     Frame names use HookedFish* so a parallel-run of old Artisan (AF*) can
     never collide.
]]

local F = Hooked:Register("Fishing")
F.deps = { "DB", "Events", "Theme", "Widgets", "Toast" }
local ev = Hooked:Get("Events")

F.strings = {
	hud_ready = "ready", hud_waiting = "waiting...",
	hud_listen = "listen for the splash", hud_splash = "SPLASH!",
	hud_click = "click the bobber!", hud_perfect = "perfect! %.2fs",
	hud_perfect_win = "perfect catch", hud_missed = "missed...",
	hud_catch = "%s  %s", hud_press = "press %s",
	hud_mode_tip = "toggle fishing mode",
	bite_day = "day bite", bite_night = "night bite",
	btn_cast = "cast", btn_reel = "reel!",
	mode_on = "on", mode_off = "off",
	mode_status = "fishing mode: %s (key %s)",
	combat_blocked = "can't enter fishing mode in combat",
	no_interact = "no interact key on this client - click the bobber",
	skill_up = "%s skill raised to %d",
	session_line = "session: %d catches - %d%% perfect",
	ms_first = "first catch!", ms_species = "new species: %s",
	ms_rarest = "new rarest catch!", ms_nth = "%d catches - keep going!",
	page_hint = "equip a fishing pole and press %s",
	loot_title = "zone loot", loot_empty = "nothing caught here yet",
	loot_dex = "%d/%d species here",
	lb_title = "lures", lb_none = "no lure", lure_apply = "apply lure!",
	lure_reminder = "no lure on your pole - %s in bags",
	zs_min = "min %d",
}
function F:S(k) return self.strings[k] or k end

function F:Print(fmt, ...)
	DEFAULT_CHAT_FRAME:AddMessage("|cFF58B5D9Hooked!|r: " .. format(tostring(fmt), ...))
end

local FISH_DEFAULTS = {
	hud = true,            -- cast pill while a pole is equipped
	lurebar = true,        -- lure buttons + zone/skill line under the HUD
	zenClock = true,       -- HH:MM clock during fish mode
	timeScale = "24",      -- clock format: off|24|12|best
	zenChat = true,        -- keep chat visible in the zen UI
	locked = false,        -- windows locked (no drag)
	audioFocus = true,     -- duck music/ambience so the bobber stays audible
	musicVol = 0.05, sfxVol = 1.0, ambVol = 0.2,
	missSound = "sadtrombone", -- off|random|sadtrombone|ohno|fail|noluck|failure
	missChance = 15,       -- % chance the loser sting plays on a miss
	winSound = "winner",   -- off|random|winner|winning|luckydrums|bonus
	winChance = { [1] = 0, [2] = 25, [3] = 60, [4] = 100 },
	                       -- jingle % per rarity: common/uncommon/rare/epic
	fishKey = "F",         -- override binding during fish mode
	dblRightCast = true,   -- easy cast+reel: double right-click in the world
	hideUI = true,         -- hide the whole UI during fish mode
	autoSwap = true,       -- swap the saved gear set on fish mode (pole always)
	gearSet = {},          -- [pole|head|hands|feet] = itemID
	positions = {},        -- [frameName] = { point, relPoint, x, y }
}

function F:Settings()
	local s = Hooked2DB.settings
	s.fishing = s.fishing or {}
	local f = s.fishing
	for k, v in pairs(FISH_DEFAULTS) do
		if f[k] == nil then
			f[k] = type(v) == "table" and {} or v
		end
	end
	return f
end

local FISHDB_DEFAULTS = {
	logbook = {},   -- [itemID] = { count, bestRarity, bestZone, zones, subzones, bestSession }
	totals  = { catches = 0, perfects = 0, rarest = 0, rare = 0, vendorValue = 0 },
	recent  = {},   -- last 10 catches
}
local function copyDefaults(src, dst)
	for k, v in pairs(src) do
		if type(v) == "table" then
			dst[k] = dst[k] or {}
			copyDefaults(v, dst[k])
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

function F:Data()
	Hooked2DB.fish = Hooked2DB.fish or {}
	copyDefaults(FISHDB_DEFAULTS, Hooked2DB.fish)
	return Hooked2DB.fish
end

-- window drag + position persistence under settings.fishing.positions
function F:RestorePos(f, key, point, rel, x, y)
	local pos = self:Settings().positions
	local p = pos[key]
	f:ClearAllPoints()
	if p then
		f:SetPoint(p.point, UIParent, p.rel, p.x, p.y)
	else
		f:SetPoint(point, UIParent, rel, x, y)
	end
	f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(s)
		if not self:Settings().locked then s:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(s)
		s:StopMovingOrSizing()
		local pt, _, rp, px, py = s:GetPoint()
		pos[key] = { point = pt, rel = rp, x = px, y = py }
	end)
end

-- default anchors per window (same fallback as each module's RestorePos)
local WIN_DEFAULTS = {
	HookedFishHud     = { "BOTTOM", "BOTTOM", 0, 82 },
	HookedFishClock   = { "BOTTOM", "BOTTOM", 0, 150 },
	HookedFishLoot    = { "CENTER", "CENTER", 280, -56 },
	HookedFishGearWin = { "CENTER", "CENTER", 0, 60 },
	HookedFishBag     = { "CENTER", "CENTER", 0, 0 },
}

-- reset all fishing window positions live (off-screen rescue)
function F:ResetWindowPositions()
	local pos = self:Settings().positions
	if pos then wipe(pos) end
	if InCombatLockdown() then return end -- SetPoint protected in combat
	for key, d in pairs(WIN_DEFAULTS) do
		local f = _G[key]
		if f then
			f:ClearAllPoints()
			f:SetPoint(d[1], UIParent, d[2], d[3], d[4])
		end
	end
end

-- rod in main hand? subclass check covers unknown poles
-- (LE_ITEM_WEAPON_FISHINGPOLE); learned ids get cached.
function F:RodEquipped()
	local id = GetInventoryItemID and GetInventoryItemID("player", 16)
	if not id then
		local link = GetInventoryItemLink and GetInventoryItemLink("player", 16)
		id = link and tonumber(link:match("item:(%d+)")) or nil
	end
	if not id then return false end
	self.poleIDs = self.poleIDs or {}
	if self.poleIDs[id] then return true end
	local f = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
	if f then
		local ok, subID = pcall(function() return select(7, f(id)) end)
		if ok and subID == (LE_ITEM_WEAPON_FISHINGPOLE or 14) then
			self.poleIDs[id] = true
			return true
		end
	end
	return false
end

function F:OnInit()
	self:Data()
end

function F:OnEnable()
	-- dependency order: engine -> catch -> audio -> music -> gear ->
	-- hud -> lures (child of the HUD pill) -> clock -> loot table
	-- NOTE: the clock module registers as F.Zen, not F.ZenClock. A nil hole
	-- in this list stops ipairs cold and silently kills every module after
	-- it - keep names exact.
	for _, m in ipairs({ self.Engine, self.Catch, self.Audio,
		self.GearSwap, self.Hud, self.LureBar,
		self.CtrlBar, self.Zen, self.BagWin, self.Windows }) do
		if m and m.Init then m:Init(self) end
	end
end

Hooked:RegisterTool{
	id = "fishing", title = "Fishing",
	sub = "cast, reel, relax - one-key fishing",
	icon = "Interface\\Icons\\INV_Misc_Fish_02", accent = "fish", order = 40,
	CreatePage = function(parent) return F:CreatePage(parent) end,
	OnAction = function(action)
		if F.Engine and (action == "cast" or action == "mode" or action == "hud") then
			F.Engine:ToggleMode()
		end
	end,
	stats = function()
		local d = F:Data()
		local s = F.Catch and F.Catch.session or { catches = 0 }
		local base, bonus, max = 0, 0, 0
		if F.Engine and F.Engine.SkillDetail then
			base, bonus, max = F.Engine:SkillDetail()
		end
		return {
			{ "skill", base .. (bonus > 0 and " (+" .. bonus .. ")" or "") .. "/" .. max },
			{ "session", tostring(s.catches or 0) .. " catches" },
			{ "lifetime", tostring(d.totals.catches or 0) .. " ≈ " .. Hooked.Theme:Money(d.totals.vendorValue or 0) },
		}
	end,
	options = { rows = {
		{ t = "header", label = "Hooked extras" },
		{ t = "toggle", label = "Session window", desc = "combo, multiplier, session + today stats in fish mode",
			get = function() return Hooked2DB.settings.mini ~= false end,
			set = function(v) Hooked2DB.settings.mini = v; if F.Windows then F.Windows:Sync() end end },
		{ t = "toggle", label = "Zone loot table", desc = "own drop-% for the current subzone in fish mode",
			get = function() return Hooked2DB.settings.lootWin ~= false end,
			set = function(v) Hooked2DB.settings.lootWin = v; if F.Windows then F.Windows:Sync() end end },
		{ t = "toggle", label = "Top catches", desc = "most valuable catches in fish mode",
			get = function() return Hooked2DB.settings.topCatches ~= false end,
			set = function(v) Hooked2DB.settings.topCatches = v; if F.Windows then F.Windows:Sync() end end },
		{ t = "dropdown", label = "Price source", desc = "for top catches", w = 120,
			items = { { id = "auto", label = "auto" }, { id = "tsm", label = "TSM" }, { id = "auc", label = "Auctioneer" },
				{ id = "ah", label = "own AH scan" }, { id = "vendor", label = "vendor" } },
			get = function() return Hooked2DB.settings.priceSource or "auto" end,
			set = function(v) Hooked2DB.settings.priceSource = v; if F.Windows then F.Windows:RefreshAll() end end },
		{ t = "toggle", label = "Trophy card", desc = "celebration card on 5-star or record catches",
			get = function() return Hooked2DB.settings.trophyCard ~= false end,
			set = function(v) Hooked2DB.settings.trophyCard = v end },
		{ t = "toggle", label = "Catch map pins", desc = "your catch spots on the world map",
			get = function() return Hooked2DB.settings.catchMap ~= false end,
			set = function(v) Hooked2DB.settings.catchMap = v
				local mp = Hooked:Get("MapPins"); if mp and mp.Refresh then mp:Refresh() end end },
		{ t = "toggle", label = "Fish trivia", desc = "a fish fact in chat after some catches",
			get = function() return Hooked2DB.settings.trivia ~= false end,
			set = function(v) Hooked2DB.settings.trivia = v end },
		{ t = "slider", label = "Trivia chance", desc = "% chance per catch", min = 5, max = 100, fmt = "%d%%",
			get = function() return Hooked2DB.settings.triviaChance or 25 end,
			set = function(v) Hooked2DB.settings.triviaChance = math.floor(v) end },
		{ t = "toggle", label = "Share with guild & party", desc = "leaderboard, trophies and community events",
			get = function() return Hooked2DB.settings.comms.guild ~= false end,
			set = function(v) Hooked2DB.settings.comms.guild = v end },
		{ t = "header", label = "Windows" },
		{ t = "toggle", label = "Fishing HUD (cast pill)", desc = "status pill while a pole is equipped",
			get = function() return F:Settings().hud ~= false end,
			set = function(v) F:Settings().hud = v
				if F.Hud then F.Hud:ApplyVisibility() end end },
		{ t = "toggle", label = "Lure bar", desc = "lure buttons + zone/skill line under the HUD",
			get = function() return F:Settings().lurebar ~= false end,
			set = function(v) F:Settings().lurebar = v
				if F.LureBar and F.LureBar.frame then
					F.LureBar.frame:SetShown(v
						and F.Hud.frame and F.Hud.frame:IsShown())
					F.LureBar:ApplyCastbarAnchor()
				end end },

		{ t = "toggle", label = "Fish bag panel", desc = "last catches + fish in bags, bottom-right in fish mode",
			get = function() return F:Settings().bagWin ~= false end,
			set = function(v) F:Settings().bagWin = v
				if F.BagWin and F.BagWin.frame then
					F.BagWin.frame:SetShown(v and F.Engine and F.Engine.mode)
				end end },
		{ t = "buttons", label = "Window positions", desc = "rescue off-screen windows",
			buttons = {
				{ label = "reset all", click = function() F:ResetWindowPositions() end },
			}},
		{ t = "toggle", label = "Clock during fish mode", desc = "HH:MM server time, top of screen",
			get = function() return F:Settings().zenClock ~= false end,
			set = function(v) F:Settings().zenClock = v
				if F.Zen then F.Zen:Sync() end end },
		{ t = "dropdown", label = "Clock format", desc = "24h, 12h or auto", w = 110,
			items = {
				{ id = "24", label = "24:00" }, { id = "12", label = "12:00 am" },
				{ id = "best", label = "auto" }, { id = "off", label = "hidden" },
			},
			get = function() return F:Settings().timeScale or "24" end,
			set = function(v) F:Settings().timeScale = v end },
		{ t = "toggle", label = "Keep chat visible in fish mode", desc = "chat frames survive the zen UI",
			get = function() return F:Settings().zenChat ~= false end,
			set = function(v) F:Settings().zenChat = v end },
		{ t = "toggle", label = "Lock windows", desc = "no dragging HUD/clock/music",
			get = function() return F:Settings().locked == true end,
			set = function(v) F:Settings().locked = v end },
		{ t = "header", label = "Behaviour" },
		{ t = "toggle", label = "Double right-click cast & reel", desc = "two quick right-clicks in the world cast / reel",
			get = function() return F:Settings().dblRightCast ~= false end,
			set = function(v) F:Settings().dblRightCast = v end },
		{ t = "toggle", label = "Hide UI while fishing", desc = "zen mode: everything hides but chat/tooltips",
			get = function() return F:Settings().hideUI ~= false end,
			set = function(v) F:Settings().hideUI = v end },
		{ t = "input", label = "Fishing key", desc = "override binding during fish mode (e.g. F)", w = 56,
			get = function() return F:Settings().fishKey or "F" end,
			set = function(v) F:Settings().fishKey = (v and v ~= "") and v or "F"
				if F.Engine and F.Engine.SyncBindings then F.Engine:SyncBindings() end end },
		{ t = "header", label = "Gear" },
		{ t = "toggle", label = "Swap fishing gear in fish mode", desc = "pole always swaps; this adds head/hands/feet from your saved set",
			get = function() return F:Settings().autoSwap ~= false end,
			set = function(v) F:Settings().autoSwap = v end },
		{ t = "buttons", label = "Fishing set", desc = "save what you're wearing now as your fishing gear",
			buttons = {
				{ label = "use equipped", primary = true, click = function()
					local n = F.GearSwap and F.GearSwap:CaptureAll() or 0
					F:Print("fishing set saved (%d slots)", n)
				end },
				{ label = "edit set", click = function()
					if F.GearWin then F.GearWin:Toggle() end
				end },
				{ label = "clear", click = function()
					F:Settings().gearSet = {}
					F:Print("fishing set cleared - pole auto-picks best in bags")
				end },
			}},
		{ t = "header", label = "Audio" },
		{ t = "toggle", label = "Audio focus in fish mode", desc = "duck music/ambience so the bobber stays audible",
			get = function() return F:Settings().audioFocus ~= false end,
			set = function(v) F:Settings().audioFocus = v
				if F.Audio and F.Engine and F.Engine.mode then
					if v then F.Audio:Enter() else F.Audio:Leave() end
				end end },
		{ t = "dropdown", label = "Miss sting", desc = "loser sound when a cast gets away", w = 130,
			items = {
				{ id = "off", label = "off" }, { id = "random", label = "random" },
				{ id = "sadtrombone", label = "sad trombone" },
				{ id = "ohno", label = "oh no" }, { id = "fail", label = "fail" },
				{ id = "noluck", label = "no luck" }, { id = "failure", label = "failure" },
			},
			get = function() return F:Settings().missSound or "sadtrombone" end,
			set = function(v) F:Settings().missSound = v
				if F.Audio then F.Audio:PlayMiss(v) end end },
		{ t = "dropdown", label = "Win jingle", desc = "rare/epic catch sound", w = 130,
			items = {
				{ id = "off", label = "off" }, { id = "random", label = "random" },
				{ id = "winner", label = "winner" },
				{ id = "winning", label = "winning" }, { id = "luckydrums", label = "lucky drums" },
				{ id = "bonus", label = "bonus" },
			},
			get = function() return F:Settings().winSound or "winner" end,
			set = function(v) F:Settings().winSound = v
				if F.Audio then F.Audio:PlayWin(v) end end },
		{ t = "slider", label = "Miss sound chance", desc = "% of misses that play the sting", min = 0, max = 100, fmt = "%d%%", w = 150,
			get = function() return F:Settings().missChance or 15 end,
			set = function(v) F:Settings().missChance = v end },
		{ t = "slider", label = "Jingle chance - common", min = 0, max = 100, fmt = "%d%%", w = 150,
			get = function() return (F:Settings().winChance or {})[1] or 0 end,
			set = function(v) F:Settings().winChance = F:Settings().winChance or {}
				F:Settings().winChance[1] = v end },
		{ t = "slider", label = "Jingle chance - uncommon", min = 0, max = 100, fmt = "%d%%", w = 150,
			get = function() return (F:Settings().winChance or {})[2] or 0 end,
			set = function(v) F:Settings().winChance = F:Settings().winChance or {}
				F:Settings().winChance[2] = v end },
		{ t = "slider", label = "Jingle chance - rare", min = 0, max = 100, fmt = "%d%%", w = 150,
			get = function() return (F:Settings().winChance or {})[3] or 0 end,
			set = function(v) F:Settings().winChance = F:Settings().winChance or {}
				F:Settings().winChance[3] = v end },
		{ t = "slider", label = "Jingle chance - epic", min = 0, max = 100, fmt = "%d%%", w = 150,
			get = function() return (F:Settings().winChance or {})[4] or 0 end,
			set = function(v) F:Settings().winChance = F:Settings().winChance or {}
				F:Settings().winChance[4] = v end },
	}},
}
