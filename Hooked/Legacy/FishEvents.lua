--[[ Hooked! — Modules\Events.lua
     Upcoming fishing events:
       BLIZZARD   → deterministisch berekend uit servertijd
         · Stranglethorn Fishing Extravaganza (zon 14:00–16:00)
         (op WoW Forever is dit momenteel het enige vis-event)
       COMMUNITY  → speler-events, opgeslagen in HookedDB.commEvents
         en gedeeld via addon-berichten (E1|name|ts|where) in Comms.
]]

local Ev = Hooked:Register("FishEvents")
Ev.deps = { "DB", "EventBus" }

local function nowTs()
	if GetServerTime then return GetServerTime() end
	return time()
end

local function dget(ts) return date("*t", ts) end

-- volgende doordeweekse dag w (1=zon … 7=za) op uur h
local function nextWeekdayHour(w, h)
	local t = nowTs(); local d = dget(t)
	local days = (w - d.wday) % 7
	if days == 0 and d.hour >= h then days = 7 end
	return time({ year = d.year, month = d.month, day = d.day + days,
		hour = h, min = 0, sec = 0 })
end

function Ev:OnEnable(addon)
	self.db = addon:Get("DB")
end

-- ===== BLIZZARD =====
-- { id, nameKey, whereKey, tipKey?, ts (start), live }
function Ev:Blizzard()
	local t = nowTs(); local d = dget(t)
	local out = {}

	-- STV Extravaganza: zondag 14:00–16:00
	local stvStart = (d.wday == 1 and d.hour >= 14 and d.hour < 16)
		and time({ year = d.year, month = d.month, day = d.day, hour = 14, min = 0, sec = 0 })
		or nextWeekdayHour(1, 14)
	out[#out + 1] = { id = "stv", icon = "INV_Misc_Trophy_01",
		nameKey = "ev_stv", whereKey = "ev_stv_w", tipKey = "ev_stv_tip",
		ts = stvStart, live = (d.wday == 1 and d.hour >= 14 and d.hour < 16) }

	-- WoW Forever heeft momenteel alleen de STV Extravaganza.
	-- (Nightfin/Sunscale-vensters en seizoensvissen zitten er (nog) niet in.)

	table.sort(out, function(a, b) return a.ts < b.ts end)
	return out
end

-- ===== COMMUNITY =====
function Ev:List()
	local list = {}
	local now = nowTs()
	for _, e in ipairs(HookedDB.commEvents or {}) do
		if (e.ts or 0) > now - 7200 then -- verlopen events verdwijnen na 2 u
			list[#list + 1] = e
		end
	end
	table.sort(list, function(a, b) return (a.ts or 0) < (b.ts or 0) end)
	return list
end

function Ev:Add(name, ts, where, from, silent)
	HookedDB.commEvents = HookedDB.commEvents or {}
	HookedDB.commEvents[#HookedDB.commEvents + 1] = {
		name = name, ts = ts, where = where or "",
		from = from or UnitName("player"), created = time(),
	}
	-- opruimen: verlopen events weg
	local keep, now = {}, nowTs() - 7200
	for _, e in ipairs(HookedDB.commEvents) do
		if (e.ts or 0) > now then keep[#keep + 1] = e end
	end
	HookedDB.commEvents = keep
	Hooked:Get("DB"):FlushToVault()
	if not silent then
		Hooked:Get("EventBus"):Fire("EVENT_UPDATED")
	end
end

-- "YYYY-MM-DD HH:MM" of "DD-MM HH:MM" → timestamp (nil bij ongeldig)
function Ev:ParseWhen(s)
	s = strtrim(s or "")
	if s == "" then return nil end
	local a, b, c, d2, e = s:match("(%d+)%D+(%d+)%D+(%d+)%D*(%d*)%D*(%d*)")
	if not a then return nil end
	local y, mo, da, h, mi
	if tonumber(a) > 31 then -- YYYY-MM-DD
		y, mo, da = tonumber(a), tonumber(b), tonumber(c)
	else                    -- DD-MM-YYYY
		da, mo, y = tonumber(a), tonumber(b), tonumber(c)
		if y < 100 then y = y + 2000 end
	end
	h = tonumber(d2) or 20
	mi = tonumber(e) or 0
	if not (y and mo and da and mo >= 1 and mo <= 12 and da >= 1 and da <= 31) then
		return nil
	end
	return time({ year = y, month = mo, day = da, hour = h, min = mi, sec = 0 })
end

-- relatieve tijd-tekst: "now!" / "in 4h 12m" / "in 2d 4h"
function Ev:Until(ts)
	local diff = ts - nowTs()
	if diff <= 0 then return Hooked:S("ev_now") end
	local m = math.floor(diff / 60)
	if m < 60 then return format(Hooked:S("ev_in_m"), m) end
	local h = math.floor(m / 60)
	if h < 48 then return format(Hooked:S("ev_in_h"), h, m % 60) end
	return format(Hooked:S("ev_in_d"), math.floor(h / 24), h % 24)
end
