--[[ Hooked 2.0 - Tools/Fishing/UI/ZenClock.lua
     Fishing clock for fish mode. Small clock pill (follows timeScale);
     when loot is open it grows into a name-window + range bar + clean
     logbook info for species caught before.

     [local x.x pm]                - clock only
     [   <name>    ] [x.x pm]      - species + clock on open
     [-0.5  (-*---)  +0.5]         - reaction bar under the name
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local Zen = {}; F.Zen = Zen

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local WHITE8 = "Interface\\Buttons\\WHITE8x8"

local CLOCK_W = 64
local WIN_W, WIN_H = 196, 56
local GAP = 4

local lastWindow, lastIdle = nil, 0

function Zen:Init()
	local s = F:Settings()
	local f = W:Panel(UIParent, CLOCK_W, 24, "HookedFishClock", "panel")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:EnableMouse(true)

	f:SetScript("OnEnter", function(fr)
		GameTooltip:SetOwner(fr, "ANCHOR_TOP")
		local tot = F:Data().totals
		GameTooltip:SetText("Hooked!", 1, 1, 1)
		GameTooltip:AddLine(format("%d caught  %d species", tot.catches or 0,
			self:SpeciesCount()), 0.9, 0.9, 0.9)
		GameTooltip:AddLine("drag to move", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)

	f.clock = T:FS(f, 13, C.fish); f.clock:SetPoint("CENTER", 0, 1)
	f.mut = T:FS(f, 11, C.mut); f.mut:SetPoint("BOTTOM", f, "TOP", 0, 4)
	f.mut:Hide()
	f.gain = T:FS(f, 10, C.good); f.gain:SetPoint("TOP", f, "BOTTOM", 0, -3)
	f.gain:Hide()
	f.win = T:FS(f, 10, C.fish); f.win:SetPoint("RIGHT", f, "LEFT", -6, 0)
	f.win:SetWidth(WIN_W - 70)
	f.win:SetJustifyH("RIGHT")
	f.win:Hide()

	-- species name-window left of the clock
	local name = W:Panel(UIParent, WIN_W, 22, "HookedFishNameWin", "panel")
	name:ClearAllPoints()
	name:SetPoint("RIGHT", f, "LEFT", -GAP, 0)
	name:SetFrameStrata("HIGH")
	name:SetToplevel(true)
	name.txt = T:FS(name, 10, C.fish)
	name.txt:SetPoint("CENTER", 0, 1)
	name.txt:SetWidth(WIN_W - 10)
	name.txt:SetJustifyH("CENTER"); name.txt:SetMaxLines(1)
	name:Hide()

	-- range bar under the name-window: target half of the channel
	-- (0.75s perfect) vs reaction time
	local range = CreateFrame("Frame", nil, UIParent)
	range:SetSize(WIN_W, 10)
	range:SetPoint("TOP", name, "BOTTOM", 0, -3)
	range:SetFrameStrata("HIGH")
	range:SetToplevel(true)

	range.bg = range:CreateTexture(nil, "BACKGROUND"); range.bg:SetAllPoints()
	range.bg:SetTexture(WHITE8)
	range.bg:SetVertexColor(T:C(C.txt, 0.08))

	range.mid = range:CreateTexture(nil, "BORDER")
	range.mid:SetTexture(WHITE8)
	range.mid:SetSize(1, 10)
	range.mid:SetPoint("LEFT", WIN_W * 0.75, 0)
	range.mid:SetVertexColor(0.62, 0.62, 0.62, 0.8)

	range.mark = range:CreateTexture(nil, "OVERLAY")
	range.mark:SetTexture(WHITE8)
	range.mark:SetSize(2, 10)
	range.mark:SetPoint("LEFT", WIN_W * 0.5, 0)
	range.mark:SetVertexColor(0.9, 0.9, 0.9, 1)

	range.min = T:FS(range, 8, C.dim); range.min:SetPoint("RIGHT", range, "LEFT", -3, 0)
	range.midL = T:FS(range, 8, C.dim); range.midL:SetPoint("TOP", range.mid, "BOTTOM", 0, -1)
	range.max = T:FS(range, 8, C.dim); range.max:SetPoint("LEFT", range, "RIGHT", 3, 0)
	range.min:SetText("-0.5"); range.midL:SetText("0.75"); range.max:SetText("+0.5")

	local info = W:Panel(UIParent, WIN_W, 40, "HookedFishInfoWin", "panel")
	info:ClearAllPoints()
	info:SetPoint("TOP", range, "BOTTOM", 0, -12)
	info:SetFrameStrata("HIGH")
	info:SetToplevel(true)
	info.l1 = T:FS(info, 9, C.mut); info.l1:SetPoint("TOPLEFT", 6, -4)
	info.l1:SetJustifyH("LEFT"); info.l1:SetWidth(WIN_W - 12); info.l1:SetMaxLines(1)
	info.l2 = T:FS(info, 9, C.mut); info.l2:SetPoint("TOPLEFT", info.l1, "BOTTOMLEFT", 0, -2)
	info.l2:SetJustifyH("LEFT"); info.l2:SetWidth(WIN_W - 12); info.l2:SetMaxLines(1)
	info.l3 = T:FS(info, 9, C.mut); info.l3:SetPoint("TOPLEFT", info.l2, "BOTTOMLEFT", 0, -2)
	info.l3:SetJustifyH("LEFT"); info.l3:SetWidth(WIN_W - 12); info.l3:SetMaxLines(1)
	info:Hide()

	f.nameWin = name; f.range = range; f.info = info
	f:Hide()
	self.frame = f
	self.ready = true
	self.f = f

	-- clock text while in fishing mode (timeScale "off"|"24"|"12"|"best")
	-- + catch-window auto-hide after 8s idle
	ev:OnPoll(function()
		-- self-healing visibility: the fish-mode show can be swallowed by
		-- protected-call timing on this client (zen reparent in the same
		-- frame) -> re-assert desired state every tick instead of trusting
		-- the one-shot event
		local want = F.Engine and F.Engine.mode
			and F:Settings().zenClock ~= false
		if want and not self.f:IsShown() and not InCombatLockdown() then
			pcall(self.f.Show, self.f)
		end
		if not self.f or not self.f:IsShown() then return end
		if lastWindow ~= 0 and GetTime() - lastIdle > 8 then
			lastWindow = 0
			self.f.nameWin:Hide()
			self.f.range:Hide()
			self.f.info:Hide()
			self.f.win:Hide()
			self.f:SetWidth(CLOCK_W)
		end
		local mode = F:Settings().timeScale or "off"
		local lbl
		if mode == "off" then lbl = ""
		else
			local okH, h24 = pcall(GetGameTime)
			if not okH or type(h24) ~= "number" then h24 = tonumber(date("%H")) or 0 end
			local m = tonumber(date("%M")) or 0
			if mode == "24" then
				lbl = format("%02d:%02d", h24, m)
			elseif mode == "12" then
				lbl = format("%d:%02d %s", ((h24 + 11) % 12) + 1, m,
					(h24 < 12) and "am" or "pm")
			else -- "best": real-world clock; 24h if possible
				if okH and type(h24) == "number" then
					lbl = format("%02d:%02d", h24, m)
				else
					lbl = date("%I:%M %p"):lower()
				end
			end
		end
		self.f.clock:SetText(lbl)
	end)

	ev:On("FISH_MODE", function(_, on) if not on then self:HideAll() end self:Sync() end)
end

function Zen:SpeciesCount()
	local n = 0
	for _ in pairs(F:Data().logbook) do n = n + 1 end
	return n
end

-- left-aligned with the lure bar: [clock ... chat gear] bottom row
function Zen:Anchor()
	if not self.ready or InCombatLockdown() then return end
	local hud = F.Hud and F.Hud.frame
	if not hud then return end
	local lb = F.LureBar and F.LureBar.frame
	local host = (lb and lb:IsShown()) and lb or hud
	self.f:ClearAllPoints()
	self.f:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 0, -2)
end

function Zen:Sync()
	if not self.ready then return end
	self:Anchor()
	local fs = F.Engine
	local s = F:Settings()
	local on = fs and fs.mode and s.zenClock ~= false
	pcall(self.f.SetShown, self.f, on and true or false)
	-- close any leftovers when fish mode ends
	if not on then
		pcall(self.f.nameWin.Hide, self.f.nameWin)
		pcall(self.f.range.Hide, self.f.range)
		pcall(self.f.info.Hide, self.f.info)
		pcall(self.f.mut.Hide, self.f.mut)
		pcall(self.f.gain.Hide, self.f.gain)
		self.f.win:Hide()
		self.f:SetWidth(CLOCK_W)
	end
end

function Zen:HideAll()
	if not self.ready then return end
	local f = self.f
	pcall(f.Hide, f)
	pcall(f.nameWin.Hide, f.nameWin)
	pcall(f.range.Hide, f.range)
	pcall(f.info.Hide, f.info)
	pcall(f.mut.Hide, f.mut)
	pcall(f.gain.Hide, f.gain)
	f.win:Hide()
end

function Zen:OnCatch(c)
	if not self.ready then return end
	local f = self.f
	if not f:IsShown() then return end

	lastWindow = GetTime(); lastIdle = lastWindow

	local line = (c.name or "fish") .. "  +" .. (c.rarity or 1)
	f:SetWidth(CLOCK_W)
	f.win:SetText(line)
	f.nameWin.txt:SetText(line)
	f.nameWin:Show()
	-- range bar + info: 'all' | 'new' only - but always for a record
	local showInfo = (F:Settings().lootMode == "all")
		or c.isNew or c.isRecord
	f.range:SetShown(showInfo)
	f.info:SetShown(showInfo)
	if showInfo then
		f.range.mark:ClearAllPoints()
		local rt = math.max(-0.5, math.min(0.5, (c.reaction or 0.5) - 0.75))
		f.range.mark:SetPoint("LEFT", WIN_W * (rt + 0.5), 0)
		local fb = F.Species
		local vt = fb:Vendor(c.itemID) or 0
		local t = F:Data().totals
		local avg = (t.catches or 0) > 0 and math.floor((t.vendorValue or 0) / t.catches) or 0
		f.info.l1:SetText(format("worth %s  |cFF888888·|r  avg %s",
			T:Money(vt), T:Money(avg)))
		f.info.l2:SetText(format("%s  #%d",
			Hooked:Stars(c.rarity or 1), self:SpeciesCount()))
		f.info.l3:SetText(c.isNew and "first time" or
			format("%dx", F:Data().logbook[c.itemID].count))
	end
end

-- file-scope registrations (Camelot)
ev:On("SPLASH", function() lastIdle = GetTime() end)
ev:On("FISH_STATE", function(_, e)
	if e and e.state == "WAITING" then lastIdle = GetTime() end
end)
ev:On("CATCH", function(_, c) if Zen.OnCatch then Zen:OnCatch(c) end end)
