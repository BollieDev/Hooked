--[[ Hooked 2.0 - Fishing/UI/Windows.lua
     v1 side windows rebuilt in the 2.0 fishing-HUD style:
       Mini     - combo, multiplier, session + today + daily streak
       Loot     - own drop-% for the current subzone + dex progress
       Top      - most valuable catches (Prices: TSM/Auctioneer/AH/vendor)
       Trophy   - celebration card on 5-star / record catches
     Mini/Loot/Top show in fishing mode when enabled (draggable, saved
     under settings.fishing.positions). /hk mini|loot|top toggles.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

local Win = {}; F.Windows = Win
local S = function() return Hooked2DB.settings end
local function hex(c) return format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end

local function panel(name, w, h, title, icon)
	local f = W:Panel(UIParent, w, h, name, "panel")
	f:SetFrameStrata("MEDIUM"); f:Hide()
	f.ico = f:CreateTexture(nil, "ARTWORK"); f.ico:SetSize(14, 14); f.ico:SetPoint("TOPLEFT", 8, -7)
	f.ico:SetTexture(icon); f.ico:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.title = T:FS(f, 10, C.gold); f.title:SetPoint("LEFT", f.ico, "RIGHT", 6, 0)
	f.title:SetText(title)
	local sep = W:Sep(f); sep:SetPoint("TOPLEFT", 6, -26); sep:SetPoint("TOPRIGHT", -6, -26)
	return f
end

local function itemRow(parent, w)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(w, 18)
	r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 0, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.name = T:FS(r, 9, C.txt); r.name:SetPoint("LEFT", 20, 0); r.name:SetJustifyH("LEFT")
	r.name:SetWidth(w - 80); r.name:SetMaxLines(1)
	r.val = T:FS(r, 9, C.fish); r.val:SetPoint("RIGHT", 0, 0)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(s)
		if not s.itemID then return end
		GameTooltip:SetOwner(s, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(s.itemID); GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:Hide()
	return r
end

local function subzone()
	local zone = (GetRealZoneText and GetRealZoneText()) or GetZoneText() or ""
	local sub = (GetMinimapZoneText and GetMinimapZoneText()) or ""
	return zone, sub ~= "" and sub or zone
end

-- ── Mini (session) ──────────────────────────────────────────────
function Win:BuildMini()
	local f = panel("HookedMiniWin", 190, 132, "session", "Interface\\Icons\\INV_Misc_Fish_21")
	f.mult = T:FS(f, 14, C.gold); f.mult:SetPoint("TOPRIGHT", -8, -5)
	f.combo = T:FS(f, 18, C.fish); f.combo:SetPoint("TOPLEFT", 10, -32)
	f.comboL = T:FS(f, 9, C.mut); f.comboL:SetPoint("BOTTOMLEFT", f.combo, "BOTTOMRIGHT", 6, 2)
	f.comboL:SetText("combo")
	f.l = {}
	for i = 1, 5 do
		local fs = T:FS(f, 9, i <= 2 and C.txt or C.mut)
		fs:SetPoint("TOPLEFT", 10, -56 - (i - 1) * 14); fs:SetJustifyH("LEFT"); fs:SetWidth(170)
		f.l[i] = fs
	end
	F:RestorePos(f, "mini", "RIGHT", "RIGHT", -40, 120)
	self.mini = f
end

function Win:RefreshMini()
	local f = self.mini; if not f or not f:IsShown() then return end
	local cb = Hooked:Get("Combo")
	local s = (F.Catch and F.Catch.session) or {}
	f.combo:SetText("x" .. ((cb and cb.combo) or 0))
	f.mult:SetText("x" .. ((cb and cb:Mult()) or 1) .. " pts")
	local n = s.catches or 0
	f.l[1]:SetText(format("%d catches  -  %d%% perfect", n, n > 0 and math.floor(100 * (s.perfects or 0) / n) or 0))
	f.l[2]:SetText(format("%d pts  -  rarest %s", s.points or 0, Hooked:Stars(math.max(1, s.rarest or 0))))
	local d = F:Data().stats and F:Data().stats.days[date("%Y-%m-%d")] or {}
	local dc = d.catches or 0
	f.l[3]:SetText(format("today: %d catches - %d pts", dc, d.points or 0))
	f.l[4]:SetText(format("perfect today: %d%%", dc > 0 and math.floor(100 * (d.perfects or 0) / dc) or 0))
	local ds = F:Data().dailyStreak
	f.l[5]:SetText(format("daily streak: |cff%s%dd|r", hex(C.gold), (ds and ds.days) or 0))
end

-- ── Loot table (current subzone) ────────────────────────────────
local LOOT_ROWS = 8
function Win:BuildLoot()
	local f = panel("HookedLootWin", 230, 40 + LOOT_ROWS * 18 + 18, "zone loot", "Interface\\Icons\\INV_Misc_Map_01")
	f.rows = {}
	for i = 1, LOOT_ROWS do
		local r = itemRow(f, 212); r:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 18); f.rows[i] = r
	end
	f.empty = T:FS(f, 9, C.dim); f.empty:SetPoint("TOPLEFT", 10, -34)
	f.empty:SetText("nothing caught here yet")
	f.dex = T:FS(f, 9, C.fish); f.dex:SetPoint("BOTTOMLEFT", 10, 7)
	F:RestorePos(f, "loot", "RIGHT", "RIGHT", -40, -60)
	self.loot = f
end

function Win:RefreshLoot()
	local f = self.loot; if not f or not f:IsShown() then return end
	local zone, sub = subzone()
	f.title:SetText("zone loot |cff" .. hex(C.dim) .. "- " .. sub .. "|r")
	local list, total = {}, 0
	for id, e in pairs(F:Data().logbook) do
		local c = e.subzones and e.subzones[sub] or 0
		if c > 0 then total = total + c; list[#list + 1] = { id = id, c = c, r = e.bestRarity or 1 } end
	end
	table.sort(list, function(a, b) return a.c > b.c end)
	for i, r in ipairs(f.rows) do
		local d = list[i]
		if d then
			r.itemID = d.id
			r.icon:SetTexture(W:Icon(d.id))
			r.name:SetText(F.Species:DisplayName(d.id))
			r.name:SetTextColor(T:C(d.r >= 4 and C.gold or C.txt))
			local p = 100 * d.c / total
			r.val:SetText(p >= 10 and format("%.0f%%", p) or format("%.1f%%", p))
			r:Show()
		else r:Hide() end
	end
	f.empty:SetShown(#list == 0)
	if F.Dex then
		local n, t = F.Dex:Progress(zone)
		f.dex:SetText(format("%d/%d species in %s", n, t, zone))
	end
end

-- ── Top catches ─────────────────────────────────────────────────
local TOP_ROWS = 8
function Win:BuildTop()
	local f = panel("HookedTopWin", 230, 40 + TOP_ROWS * 18 + 18, "top catches", "Interface\\Icons\\INV_Misc_Coin_02")
	f.rows = {}
	for i = 1, TOP_ROWS do
		local r = itemRow(f, 212); r:SetPoint("TOPLEFT", 10, -32 - (i - 1) * 18); f.rows[i] = r
	end
	f.total = T:FS(f, 9, C.gold); f.total:SetPoint("BOTTOMLEFT", 10, 7)
	f.src = T:FS(f, 8, C.dim); f.src:SetPoint("BOTTOMRIGHT", -10, 7)
	F:RestorePos(f, "top", "LEFT", "LEFT", 40, -60)
	self.top = f
end

function Win:RefreshTop()
	local f = self.top; if not f or not f:IsShown() then return end
	local P = Hooked:Get("Prices")
	local list, total, src = {}, 0, "vendor"
	for id, e in pairs(F:Data().logbook) do
		local unit, s = P and P:Of(id)
		src = s or src
		local val = (unit or 0) * (e.count or 0)
		total = total + val
		list[#list + 1] = { id = id, n = e.count or 0, val = val, r = e.bestRarity or 1 }
	end
	table.sort(list, function(a, b) return a.val > b.val end)
	for i, r in ipairs(f.rows) do
		local d = list[i]
		if d then
			r.itemID = d.id
			r.icon:SetTexture(W:Icon(d.id))
			r.name:SetText(format("%s |cff%sx%d|r", F.Species:DisplayName(d.id), hex(C.dim), d.n))
			r.name:SetTextColor(T:C(d.r >= 4 and C.gold or C.txt))
			r.val:SetText(T:Money(d.val))
			r:Show()
		else r:Hide() end
	end
	f.total:SetText("total " .. T:Money(total))
	f.src:SetText(src)
end

-- ── Trophy card ─────────────────────────────────────────────────
function Win:BuildTrophy()
	local f = W:Panel(UIParent, 260, 150, "HookedTrophyCard", "panel")
	f:SetPoint("CENTER", 0, 140); f:SetFrameStrata("DIALOG"); f:Hide()
	f.kind = T:FS(f, 9, C.gold); f.kind:SetPoint("TOP", 0, -10); f.kind:SetText("T R O P H Y   C A T C H")
	f.stars = T:FS(f, 14, C.gold); f.stars:SetPoint("TOP", f.kind, "BOTTOM", 0, -3)
	f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(40, 40)
	f.icon:SetPoint("TOP", f.stars, "BOTTOM", 0, -6); f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.name = T:FS(f, 11, C.txt); f.name:SetPoint("TOP", f.icon, "BOTTOM", 0, -5)
	f.pts = T:FS(f, 13, C.fish); f.pts:SetPoint("TOP", f.name, "BOTTOM", 0, -2)
	f.rec = T:FS(f, 9, C.good); f.rec:SetPoint("TOP", f.pts, "BOTTOM", 0, -3)
	f:EnableMouse(true)
	f:SetScript("OnMouseUp", function() f:Hide(); Hooked:OpenBoard("fishdex") end)
	self.trophy = f
end

function Win:ShowTrophy(c)
	if S().trophyCard == false then return end
	if not (c.isTrophy or c.isRecord) then return end
	local f = self.trophy; if not f then return end
	f:SetBackdropBorderColor(T:C(C.gold))
	f.stars:SetText(Hooked:Stars(c.rarity or 1))
	f.icon:SetTexture(W:Icon(c.itemID))
	f.name:SetText(c.name or "?")
	f.pts:SetText(format("+%d pts", c.points or 0))
	f.rec:SetText(c.isRecord and "NEW RECORD!" or "")
	f.until_ = GetTime() + 3.5
	f:Show()
	f:SetScript("OnUpdate", function(s)
		if GetTime() > s.until_ then s:SetScript("OnUpdate", nil); s:Hide() end
	end)
end

-- ── visibility ──────────────────────────────────────────────────
local KEYS = { mini = "mini", loot = "lootWin", top = "topCatches" }
function Win:Sync()
	if InCombatLockdown() then self.dirty = true; return end
	local on = F.Engine and F.Engine.mode
	for k, key in pairs(KEYS) do
		local f = self[k]
		if f then f:SetShown(on and S()[key] ~= false) end
	end
	self:RefreshAll()
end

function Win:RefreshAll()
	if InCombatLockdown() then self.dirty = true; return end
	self:RefreshMini(); self:RefreshLoot(); self:RefreshTop()
end

function Win:Toggle(k)
	local key = KEYS[k]; if not key then return false end
	S()[key] = S()[key] == false
	Hooked:Print("%s window %s", k, S()[key] and "on (fish mode)" or "off")
	self:Sync()
	return true
end

function Win:Init()
	self:BuildMini(); self:BuildLoot(); self:BuildTop(); self:BuildTrophy()
	self.ready = true
	self:Sync()
end

ev:On("FISH_MODE", function() if Win.ready then Win:Sync() end end)
ev:On("CATCH", function(_, c)
	if not Win.ready then return end
	Win:RefreshAll()
	Win:ShowTrophy(c)
end)
for _, e in ipairs({ "COMBO_CHANGED", "PRICES_UPDATED", "DAILY_STREAK" }) do
	ev:On(e, function() if Win.ready then Win:RefreshAll() end end)
end
for _, ge in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do
	ev:OnGameEvent(ge, function() if Win.ready then Win:RefreshLoot() end end)
end
ev:OnRegen(function()
	if Win.dirty then Win.dirty = nil; Win:Sync() end
end)
