--[[ Hooked 2.0 - Tools/Fishing/Modules/LureBar.lua
     Lure-toolbar: buttons for every lure in the gear catalog.
     Click = apply lure to the equipped pole (secure item-button,
     hardware click). Shows bag count per lure and remaining lure time
     on the pole (GetWeaponEnchantInfo).
     Above the HUD a zone/skill line: current zone, fishing skill
     (base + bonus) and this zone's min-skill (FishingGuide brackets).
     Toggle: Options -> Fishing -> "Lure bar".
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local LureBar = {}; F.LureBar = LureBar

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local BTN, GAP = 28, 5

-- Temp enchant on the pole (main hand). Camelot:
-- C_Item.GetWeaponEnchantInfo(slot) -> { hasEnchant, timeLeft(ms), ... }
local function rodEnchant()
	if C_Item and C_Item.GetWeaponEnchantInfo then
		local slot = Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand or 0
		local info = C_Item.GetWeaponEnchantInfo(slot)
		if type(info) == "table" then
			local e = info[1] or info   -- forever returns enchants[], not a struct
			return e.hasEnchant, e.timeLeft, e.enchantID
		end
		return false
	end
	if GetWeaponEnchantInfo then
		-- legacy: hasMainHandEnchant, mainHandExpiration, ...
		return GetWeaponEnchantInfo()
	end
	return nil
end

local function lureLeft()
	local has, exp, enchID = rodEnchant()
	if not has or not exp then return nil end
	local s = math.floor(exp / 1000)
	local nm = enchID and GetSpellInfo and GetSpellInfo(enchID) or nil
	return format("%d:%02d", math.floor(s / 60), s % 60), nm
end

function LureBar:Init()
	-- lures from the catalog, ascending +skill
	self.lures = {}
	for _, it in ipairs(F.Gear.items) do
		if it.slot == "lure" and it.id then
			self.lures[#self.lures + 1] = it
		end
	end
	table.sort(self.lures, function(a, b) return (a.bonus or 0) < (b.bonus or 0) end)
	self:Build()
end

function LureBar:Build()
	local labelW = 46
	local hud = F.Hud.frame
	-- child of the HUD pill: sits right under it (bottom of the stack),
	-- same width, moves with drags and inherits HUD visibility
	-- (no pole = no lure bar needed). Not draggable itself.
	local f = W:Panel(hud, 380, 40, "HookedLureBar", "panel")
	f:SetPoint("TOP", hud, "BOTTOM", 0, -2)
	f:SetMovable(false)
	f:SetFrameStrata("MEDIUM")
	self.frame = f

	f.label = T:FS(f, 10, C.gold)
	f.label:SetPoint("LEFT", 8, 0)
	f.label:SetText(F:S("lb_title"))

	f.btns = {}
	for i, lure in ipairs(self.lures) do
		local b = CreateFrame("Button", "HookedLureBtn" .. i, f, "SecureActionButtonTemplate")
		b:SetSize(BTN, BTN)
		b:SetPoint("LEFT", 8 + labelW + (i - 1) * (BTN + GAP), 0)
		-- macro: /use the lure + /use slot 16 -> straight onto mainhand
		-- (the pole), no extra target-click on the weapon needed
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", format("/use item:%d\n/use 16", lure.id))
		b:RegisterForClicks("AnyUp")
		b:SetAttribute("useOnKeyDown", false)

		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.icon:SetTexture(Hooked:ItemIcon(lure.id)
			or "Interface\\Icons\\INV_Misc_Orb_02")

		-- glow ring lights up when the lure is in your bags
		b.glow = b:CreateTexture(nil, "OVERLAY", nil, 3)
		b.glow:SetPoint("CENTER")
		b.glow:SetSize(BTN + 14, BTN + 14)
		b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		b.glow:SetBlendMode("ADD")
		b.glow:SetVertexColor(T:C(C.fish))
		b.glow:Hide()

		b.count = T:FS(b, 8, C.txt)
		b.count:SetPoint("BOTTOMRIGHT", -1, 1)

		b.bonus = T:FS(b, 8, C.gold)
		b.bonus:SetPoint("TOP", 0, 3)
		b.bonus:SetText("+" .. (lure.bonus or 0))

		b:SetScript("OnEnter", function(btn)
			GameTooltip:SetOwner(btn, "ANCHOR_TOP")
			GameTooltip:SetHyperlink("item:" .. lure.id)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)

		f.btns[i] = b
	end

	f.timer = T:FS(f, 10, C.mut)
	f.timer:SetPoint("RIGHT", -6, 0)

	-- zone/skill info: slim bar above the HUD pill (child of the lure
	-- bar -> moves with it, hides with it)
	local zi = W:Panel(f, 380, 18, "HookedZoneInfo", "panel")
	zi:SetPoint("BOTTOM", hud, "TOP", 0, 2)
	zi:SetMovable(false)
	zi:EnableMouse(false)
	zi:SetFrameStrata("MEDIUM")
	zi.txt = T:FS(zi, 9, C.mut)
	zi.txt:SetPoint("CENTER")
	zi.txt:SetJustifyH("CENTER")
	f.zoneInfo = zi

	-- 1s tick for the lure countdown + bag counts
	f.tick = 0
	f:SetScript("OnUpdate", function(_, dt)
		f.tick = f.tick + dt
		if f.tick < 1 then return end
		f.tick = 0
		self:Refresh()
	end)

	-- the bar only exists while the HUD pill is up (pole equipped)
	local function syncShown()
		f:SetShown(F:Settings().lurebar ~= false and hud:IsShown())
		self:ApplyCastbarAnchor()
		if F.CtrlBar then F.CtrlBar:Anchor() end
	end
	hud:HookScript("OnShow", syncShown)
	hud:HookScript("OnHide", function() f:Hide() end)
	syncShown()
	self:Refresh()
end

-- castbar on top of the stack: above the zone bar when the lure bar
-- is visible, else tight on the HUD pill (no floating gap)
function LureBar:ApplyCastbarAnchor()
	local cb, hud = F.Hud.castbar, F.Hud.frame
	if not (cb and hud) or InCombatLockdown() then return end
	cb:ClearAllPoints()
	cb:SetPoint("BOTTOM",
		(self.frame:IsShown() and self.frame.zoneInfo) or hud, "TOP", 0, 2)
end

function LureBar:Refresh()
	local f = self.frame
	if not f then return end
	self:RefreshZoneInfo()
	for i, lure in ipairs(self.lures) do
		local b = f.btns[i]
		local n = Hooked:ItemCount(lure.id)
		b.count:SetText(n > 0 and n or "")
		b.icon:SetDesaturated(n == 0)
		b.icon:SetAlpha(n > 0 and 1 or 0.35)
		if not InCombatLockdown() then b.glow:SetShown(n > 0) end -- protected in combat
	end
	local left, lureName = lureLeft()
	-- lure reminder: no enchant on the pole + lures in bags -> one-off
	-- chat hint + timer shows "apply lure" (resets on lure/no-pole)
	local noEnchant = (rodEnchant() == false)
	if noEnchant and F:RodEquipped() then
		local best
		for _, lure in ipairs(self.lures) do
			if Hooked:ItemCount(lure.id) > 0 then best = lure end
		end
		if best then
			f.timer:SetText("|cFF" .. T:Hex(C.fish) .. F:S("lure_apply") .. "|r")
			if not self.lureWarned then
				self.lureWarned = true
				F:Print(F:S("lure_reminder"), Hooked:ItemName(best.id) or "lure")
			end
			return
		end
	else
		self.lureWarned = nil
	end
	f.timer:SetText(left
		and ("|cFF" .. T:Hex(C.fish)
			.. (lureName and (lureName .. " ") or "") .. left .. "|r")
		or  ("|cff777777" .. F:S("lb_none") .. "|r"))
end

-- junk-free threshold for the current zone from the FishingGuide brackets
function LureBar:ZoneMinSkill(zone)
	local fg = F.Guide
	if not (fg and zone and zone ~= "") then return nil end
	return fg:ZoneMin(zone)
end

-- "Elwynn Forest - Fishing 255 (225+30) /300 - min 1"
-- effective skill = base + tempPoints + modifier; green when >= zone-min
function LureBar:RefreshZoneInfo()
	local zi = self.frame and self.frame.zoneInfo
	if not (zi and zi:IsShown()) then return end
	local zone = (GetRealZoneText and GetRealZoneText())
		or (GetZoneText and GetZoneText()) or "?"
	local fs = F.Engine
	local base, bonus, maxRank = fs and fs:SkillDetail() or 0, 0, 0
	local eff = base + bonus
	local min = self:ZoneMinSkill(zone)
	local effC = (min and eff < min) and "|cFFD98A8A" or "|cFF" .. T:Hex(C.fish)
	local bonusTxt = bonus > 0
		and (" |cff888888(" .. base .. "+" .. bonus .. ")|r") or ""
	local minTxt = min
		and ("  |cff777777-|r  |cff888888" .. format(F:S("zs_min"), min) .. "|r") or ""
	zi.txt:SetText(zone .. "  |cff777777-|r  " .. (fs and fs.fishSpell or "Fishing")
		.. " " .. effC .. eff .. "|r" .. bonusTxt
		.. " |cff777777/" .. (maxRank or 0) .. "|r" .. minTxt)
end

-- BAG_UPDATE at file scope (Camelot rule); refreshes the counts.
ev:OnGameEvent("BAG_UPDATE", function()
	if LureBar.frame and LureBar.frame:IsShown() then LureBar:Refresh() end
end)

-- keep-frames so the bar survives the zen UIParent-hide
ev:On("FISH_MODE", function(_, on)
	if on then LureBar:Refresh() end
end)
