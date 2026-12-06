--[[ Hooked 2.0 - Tools/Fishing/UI/Hud.lua
     Fishing HUD: pill above the action bar during fish mode.
     Status + key hint + perfect-window bar (0.5s drain) + own castbar
     (water bar drains full->0, bobber dips on SPLASH).
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local Hud = {}; F.Hud = Hud

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local FLAT = "Interface\\Buttons\\WHITE8X8"
local PERFECT_WINDOW = 0.5

local function fs(parent, size, color)
	return T:FS(parent, size or 10, color or C.mut)
end

local function mkBar(parent, w, h, color)
	local b = CreateFrame("StatusBar", nil, parent)
	b:SetSize(w, h)
	b:SetStatusBarTexture(FLAT)
	b:SetStatusBarColor(T:C(color))
	b:SetMinMaxValues(0, 1)
	return b
end

function Hud:Init()
	self.fishing = F.Engine
	self:Build()

	ev:On("FISH_STATE",    function(_, e) self:OnState(e.state) end)
	ev:On("FISH_MODE",     function(_, on) self:ApplyVisibility(on) end)
	ev:On("SPLASH",        function() self:OnSplash() end)
	ev:On("CATCH",         function(_, c) self:OnCatch(c) end)
	ev:On("FISH_MISS",     function() self:Flash(F:S("hud_missed"), C.bad) end)
	ev:On("PERFECT_CATCH", function(_, e)
		self:Flash(format(F:S("hud_perfect"), e.reaction or 0), C.good)
	end)
	Hooked:On("THEME_CHANGED", function() self:Restyle() end)
end

-- flavor hint: which fish bites now. Classic cycle - Sunscale Salmon by
-- day (06-18), Nightfin Snapper at night (18-06). Purely cosmetic.
local function biteHint()
	local ok, h = pcall(GetGameTime)
	if not ok or type(h) ~= "number" then return nil end
	if h >= 6 and h < 18 then return F:S("bite_day") end
	return F:S("bite_night")
end

function Hud:Build()
	local f = W:Panel(UIParent, 380, 46, "HookedFishHud", "panel")
	F:RestorePos(f, "HookedFishHud", "BOTTOM", "BOTTOM", 0, 82)
	f:SetFrameStrata("MEDIUM")
	f:Hide()
	self.frame = f

	-- mode toggle: click the fish icon = fish mode on/off
	-- (accent edge = mode on, desaturated = off)
	f.icon = CreateFrame("Button", nil, f)
	f.icon:SetSize(30, 30)
	f.icon:SetPoint("LEFT", 8, 0)
	f.icon.tex = f.icon:CreateTexture(nil, "ARTWORK")
	f.icon.tex:SetAllPoints()
	f.icon.tex:SetTexture("Interface\\Icons\\INV_Misc_Fish_21")
	f.icon.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	f.icon.edge = f.icon:CreateTexture(nil, "BACKGROUND")
	f.icon.edge:SetTexture(FLAT)
	f.icon.edge:SetPoint("TOPLEFT", -1, 1)
	f.icon.edge:SetPoint("BOTTOMRIGHT", 1, -1)
	f.icon.edge:SetVertexColor(T:C(C.fish))
	f.icon:SetScript("OnClick", function() self.fishing:ToggleMode() end)
	f.icon:SetScript("OnEnter", function(b)
		GameTooltip:SetOwner(b, "ANCHOR_TOP")
		GameTooltip:SetText(F:S("hud_mode_tip"), 1, 1, 1)
		GameTooltip:Show()
	end)
	f.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

	f.status = fs(f, 11, C.txt)
	f.status:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -3)
	f.status:SetJustifyH("LEFT")

	f.sub = fs(f, 9, C.mut)
	f.sub:SetPoint("TOPLEFT", f.status, "BOTTOMLEFT", 0, -1)
	f.sub:SetJustifyH("LEFT")

	f.perfect = mkBar(f, 140, 5, C.good)
	f.perfect:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 8, 6)
	f.perfect:SetMinMaxValues(0, PERFECT_WINDOW)
	f.perfect:SetValue(0)
	f.perfect:Hide()

	f.key = fs(f, 10, C.fish)
	f.key:SetPoint("RIGHT", -82, 7)
	f.key:SetText("[" .. (F:Settings().fishKey or "F") .. "]")

	-- CAST: real secure spell button - hardware click casts Fishing always
	local ok, cast = pcall(CreateFrame, "Button", "HookedFishCast", f, "SecureActionButtonTemplate")
	if not ok or not cast then cast = nil end
	if cast then
		cast:SetSize(58, 26)
		cast:SetPoint("RIGHT", -10, 0)
		cast:SetAttribute("type", "spell")
		cast:SetAttribute("spell", self.fishing.fishSpell)
		cast:RegisterForClicks("AnyUp")
		cast:SetAttribute("useOnKeyDown", false)
		cast.bg = cast:CreateTexture(nil, "ARTWORK")
		cast.bg:SetAllPoints()
		cast.bg:SetTexture(FLAT)
		cast.bg:SetVertexColor(T:C(C.fish))
		cast.txt = fs(cast, 11)
		cast.txt:SetPoint("CENTER", 0, 1)
		cast.txt:SetText(F:S("btn_cast"))
		cast.txt:SetTextColor(1, 1, 1)
		cast:SetFrameLevel(f:GetFrameLevel() + 2)
	end
	f.cast = cast

	-- REEL: visual pill during SPLASH - not a real button. Interact only
	-- works via hardware bindings (like F). The HUD goes click-through
	-- during SPLASH, so a click on "REEL!" falls through to the world ->
	-- the BUTTON1/BUTTON2 override fires the same interact as F.
	local reel = CreateFrame("Frame", nil, f)
	reel:SetSize(58, 26)
	reel:SetPoint("RIGHT", -10, 0)
	reel:EnableMouse(false)
	reel.bg = reel:CreateTexture(nil, "ARTWORK")
	reel.bg:SetAllPoints()
	reel.bg:SetTexture(FLAT)
	reel.bg:SetVertexColor(T:C(C.good))
	reel.txt = fs(reel, 11)
	reel.txt:SetPoint("CENTER", 0, 1)
	reel.txt:SetText(F:S("btn_reel"))
	reel.txt:SetTextColor(1, 1, 1)
	reel:Hide()
	f.reel = reel

	-- wait indicator during the channel
	f.wait = fs(f, 13, C.txt)
	f.wait:SetPoint("RIGHT", -26, 0)
	f.wait:SetText("|cff888888---|r")
	f.wait:Hide()

	self:BuildCastbar(f)
	self:UpdateModeBtn()
	self:OnState("IDLE")
end

-- fish icon mirrors the mode: accent edge + saturated = on
function Hud:UpdateModeBtn()
	local ic = self.frame and self.frame.icon
	if not ic or not self.fishing then return end
	local on = self.fishing.mode and true or false
	ic.tex:SetDesaturated(not on)
	ic.tex:SetAlpha(on and 1 or 0.55)
	ic.edge:SetShown(on)
end

-- own fishing castbar
-- Rod left, water bar filling right, bobber right that bobs softly and
-- gets "pulled under" on SPLASH. Child of the HUD pill: drags along and
-- inherits mode/setting visibility.
local BOB_TEX = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask" -- round disc

function Hud:BuildCastbar(f)
	local ok, cb = pcall(CreateFrame, "Frame", "HookedFishCastbar", f, "BackdropTemplate")
	if not ok or not cb then cb = CreateFrame("Frame", "HookedFishCastbar", f) end
	cb:SetSize(380, 30)
	cb:SetPoint("BOTTOM", f, "TOP", 0, 2)
	if cb.SetBackdrop then
		cb:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1,
			insets = { left = 1, right = 1, top = 1, bottom = 1 } })
		cb:SetBackdropColor(T:C(C.panel2))
		cb:SetBackdropBorderColor(T:C(C.line))
	end
	cb:Hide()
	self.castbar = cb

	cb.rod = cb:CreateTexture(nil, "ARTWORK")
	cb.rod:SetSize(20, 20)
	cb.rod:SetPoint("LEFT", 8, 0)
	cb.rod:SetTexture("Interface\\Icons\\INV_Fishingpole_02")
	cb.rod:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	-- water bar: drains from full to 0 (countdown)
	cb.bar = mkBar(cb, 276, 8, C.fish)
	cb.bar:SetPoint("LEFT", cb.rod, "RIGHT", 8, 0)
	cb.bar:SetMinMaxValues(0, 1)
	cb.bar:SetValue(0)

	cb.time = fs(cb, 10, C.mut)
	cb.time:SetPoint("LEFT", cb.bar, "RIGHT", 6, 0)

	-- bobber right: white disc + red top + stem
	local bob = CreateFrame("Frame", nil, cb)
	bob:SetSize(18, 18)
	bob:SetPoint("RIGHT", -8, 0)
	cb.bob = bob
	bob.white = bob:CreateTexture(nil, "ARTWORK")
	bob.white:SetAllPoints()
	bob.white:SetTexture(BOB_TEX)
	bob.white:SetVertexColor(0.96, 0.94, 0.88, 1) -- cream bottom half
	bob.red = bob:CreateTexture(nil, "OVERLAY")
	bob.red:SetPoint("TOP", 0, 0)
	bob.red:SetSize(18, 9)
	bob.red:SetTexture(BOB_TEX)
	bob.red:SetTexCoord(0, 1, 0, 0.5)             -- top half only
	bob.red:SetVertexColor(0.90, 0.20, 0.16, 1)   -- bright red
	bob.stem = bob:CreateTexture(nil, "OVERLAY")
	bob.stem:SetTexture(FLAT)
	bob.stem:SetVertexColor(0.15, 0.12, 0.10, 1)
	bob.stem:SetSize(2, 5)
	bob.stem:SetPoint("BOTTOM", bob, "TOP", 0, -1)

	cb.bobT = 0
	cb:SetScript("OnUpdate", function(_, dt) self:CastTick(dt) end)
end

-- Per-frame: counting-down castbar (own timer - UnitChannelInfo times
-- are not reliably numeric on this client) + bobber animation.
function Hud:CastTick(dt)
	local cb = self.castbar
	local fsx = self.fishing
	if not cb or not fsx or not fsx.castAt then return end

	local dur = fsx.castDur or 21.7
	local left = dur - (GetTime() - fsx.castAt)
	if left <= 0 then cb.bar:SetValue(0); cb.time:SetText("0s")
	else
		cb.bar:SetValue(math.max(0, math.min(left / dur, 1)))
		cb.time:SetText(format("%ds", math.ceil(left)))
	end

	-- bobber: soft bobbing; briefly submerged on SPLASH
	cb.bobT = cb.bobT + dt
	local off = math.sin(cb.bobT * 3.2) * 1.2
	local fillCol = C.fish
	if cb.splashAge then
		cb.splashAge = cb.splashAge + dt
		if cb.splashAge < 0.5 then
			off = -5 * math.sin(math.pi * cb.splashAge / 0.5) -- pulled down
			fillCol = C.good
		else
			cb.splashAge = nil
		end
	end
	-- SetPoint is protected on the (secure-holding) HUD tree in combat
	if not InCombatLockdown() then
		cb.bob:ClearAllPoints()
		cb.bob:SetPoint("RIGHT", -8, off)
	end
	cb.bar:SetStatusBarColor(T:C(fillCol))
end

local function rodEquipped()
	return F:RodEquipped()
end

-- The HUD is the CAST/REEL button - visible when the setting is on,
-- except while flying or without a rod (unless already fishing - then
-- the rod is there by definition).
function Hud:ShouldShow()
	local s = F:Settings()
	if s.hud == false then return false end
	if IsFlying and IsFlying() then return false end
	-- fish mode on = pill always up (zone + hud + lure stack, no cast needed)
	if self.fishing and self.fishing.mode then return true end
	if self.fishing and self.fishing:IsFishing() then return true end
	return rodEquipped()
end

function Hud:ApplyVisibility()
	if not self.frame then return end
	-- SetShown is protected during combat -> repaint after combat
	if InCombatLockdown() then
		self.combatDirty = true
		return
	end
	self.frame:SetShown(self:ShouldShow())
	self:UpdateModeBtn()
end

function Hud:OnState(state)
	if InCombatLockdown() then
		self.combatDirty = true
		return
	end
	if not self:ShouldShow() then self.frame:Hide() return end
	self.frame:Show()
	self.frame.status:SetTextColor(T:C(C.txt))

	local f = self.frame
	if state == "IDLE" then
		f:EnableMouse(true)
		f.status:SetText(F:S("hud_ready"))
		local press = format(F:S("hud_press"), F:Settings().fishKey or "F")
		if not (self.catchHold and GetTime() < self.catchHold) then
			local hint = biteHint()
			f.sub:SetText(hint and (press .. "  |cFF8899AA- " .. hint .. "|r") or press)
		end
		f.biteBase = press
		f.perfect:Hide()
		f:SetBackdropBorderColor(T:C(C.line))
		if f.cast then f.cast:Show(); f.cast:SetEnabled(true) end
		f.reel:Hide(); f.wait:Hide()
		if self.castbar then self.castbar:Hide() end
	elseif state == "WAITING" then
		f:EnableMouse(true)
		f.status:SetText(F:S("hud_waiting"))
		local base = F:S("hud_listen")
		if not (self.catchHold and GetTime() < self.catchHold) then
			local hint = biteHint()
			f.sub:SetText(hint and (base .. "  |cFF8899AA- " .. hint .. "|r") or base)
		end
		f.biteBase = nil
		f.perfect:Hide()
		f:SetBackdropBorderColor(T:C(C.line))
		if f.cast then f.cast:Hide() end
		f.reel:Hide(); f.wait:Show()
		if self.castbar then
			self.castbar.splashAge = nil
			self.castbar.bar:SetValue(1) -- countdown starts full -> drains
			self.castbar.bar:SetStatusBarColor(T:C(C.fish))
			self.castbar:Show()
		end
	elseif state == "SPLASH" then
		-- click-through: clicks on the HUD (incl. "REEL!") fall through
		-- to the world -> BUTTON1/BUTTON2 override does the interact
		f:EnableMouse(false)
		f.status:SetText(F:S("hud_splash"))
		f.status:SetTextColor(T:C(C.good))
		f.sub:SetText(self.fishing.interactCmd
			and F:S("hud_perfect_win") or F:S("hud_click"))
		f:SetBackdropBorderColor(T:C(C.good))
		if f.cast then f.cast:Hide() end
		f.reel:Show(); f.wait:Hide()
		if self.castbar then self.castbar.splashAge = 0 end
	end
end

function Hud:OnSplash()
	if InCombatLockdown() then
		self.combatDirty = true
		return
	end
	self.perfectUntil = GetTime() + PERFECT_WINDOW
	self.frame.perfect:Show()
	self.frame:SetScript("OnUpdate", function(_, dt)
		local left = (self.perfectUntil or 0) - GetTime()
		self.frame.perfect:SetValue(math.max(left, 0))
		if left <= 0 then
			self.frame:SetScript("OnUpdate", nil)
			self.frame.perfect:Hide()
			self.frame.status:SetTextColor(T:C(C.txt))
		end
	end)
end

function Hud:OnCatch(c)
	self.frame.status:SetTextColor(T:C(C.txt))
	-- hold the catch text for a few seconds - OnState would otherwise
	-- overwrite the flash on the way back to IDLE and you never see it
	self.catchHold = GetTime() + 5
	self:Flash(format(F:S("hud_catch"), c.name or "fish",
		Hooked:Stars(c.stars or 1)), C.fish)
end

function Hud:Flash(text, color)
	self.frame.sub:SetText("|cFF" .. T:Hex(color or C.fish) .. text .. "|r")
end

function Hud:Restyle()
	local f = self.frame
	if not f then return end
	f:SetBackdropColor(T:C(C.panel))
	f:SetBackdropBorderColor(T:C(C.line))
	local cb = self.castbar
	if cb and cb.SetBackdropColor then
		cb:SetBackdropColor(T:C(C.panel2))
		cb:SetBackdropBorderColor(T:C(C.line))
		cb.time:SetTextColor(T:C(C.mut))
	end
end

-- file-scope game-events (Camelot)
-- Rod/equipment changes: update HUD immediately + auto fish mode.
local lastRod = nil
local function RodChanged()
	if not Hud.frame or not Hud.fishing then return end
	local has = rodEquipped() and true or false
	Hud:ApplyVisibility()
	if has == lastRod then return end
	lastRod = has
	local fsx = Hud.fishing
	if not fsx or fsx:IsFishing() then return end
	fsx:SetMode(has)
end

ev:OnGameEvent("UNIT_INVENTORY_CHANGED", function(_, unit)
	if unit == "player" then RodChanged() end
end)
ev:OnGameEvent("PLAYER_EQUIPMENT_CHANGED", function(_, slot)
	if slot == nil or slot == 16 then RodChanged() end
end)

-- IsFlying has no reliable event -> low-frequency poll (0.5s).
local nextVisCheck = 0
ev:OnPoll(function()
	if not Hud.frame then return end
	local now = GetTime()
	if now < nextVisCheck then return end
	nextVisCheck = now + 0.5
	Hud:ApplyVisibility()
	-- bite hint follows the clock (day<->night at 6h/18h), only rewrite
	-- while the sub still shows the base text
	local f = Hud.frame
	if f.biteBase and f:IsShown() and f.sub:GetText() ~= "" then
		local hint = biteHint()
		local want = hint and (f.biteBase .. "  |cFF8899AA- " .. hint .. "|r") or f.biteBase
		local cur = f.sub:GetText() or ""
		if cur == f.biteBase or cur:find("^" .. f.biteBase:gsub("%[", "%%["):gsub("%]", "%%]")) then
			if cur ~= want then f.sub:SetText(want) end
		end
	end
end)

-- Protected calls (Show/Hide/SetShown/EnableMouse) are blocked during
-- combat -> apply everything that fell in one repaint afterwards.
ev:OnRegen(function()
	if not Hud.combatDirty then return end
	Hud.combatDirty = nil
	Hud:ApplyVisibility()
	Hud:OnState(Hud.fishing and Hud.fishing.state or "IDLE")
end)
