--[[ Hooked 2.0 - Tools/Fishing/Modules/Engine.lua
     1-click fishing engine + statemachine (port of Artisan's Fishing.lua).

     States:   IDLE -> WAITING (channel running) -> SPLASH -> IDLE
               mode: on/off ("vismodus") - override binding only active in mode.

     1-click:  the same key does alternating actions via SetOverrideBinding*:
               IDLE    -> click on secure cast button (type=spell "Fishing")
               WAITING -> client interact binding (SPIKE S1: soft-interact
                         on interface 16001 verified by behaviour; if it fails
                         the HUD shows "click the bobber", perfect timing then
                         splash->loot still works)

     Splash:   SPIKE S2 - no FISHING_SPLASH event. We scan WorldFrame
               children for the bobber frame and detect the dip movement.
               Fallback: no perfect-catch, combo still works (miss = channel
               ends without LOOT_OPENED).

     CAMELot:  all OnGameEvent/RegisterEvent calls at file scope.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local E = {}; F.Engine = E

local CAST_BTN = "HookedFishCastBtn"
local FISH_SPELL_ID = 7620
-- Candidate interact commands - order = most -> least likely (S1)
local INTERACT_COMMANDS = { "INTERACTTARGET", "INTERACTMOUSEOVER", "INTERACT" }
-- Soft-interact cvars (needed on clients with an interact key); enabled
-- during fish mode and restored afterwards.
local SOFT_CVARS = {
	SoftTargetInteract      = "3",
	SoftTargetIconInteract  = "1",
	SoftTargetInteractRange = "30",
}
local SPLASH_DIP_PX = 4

function E:Init()
	self.state = "IDLE"      -- IDLE | WAITING | SPLASH
	self.mode = false        -- vismodus (override binding active)
	self.splashAt = nil
	self.castAt = nil
	self.looted = false
	self.bobber = nil
	self.lastBobTop = nil
	self.ready = true

	self.fishSpell = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(FISH_SPELL_ID))
		or (GetSpellInfo and GetSpellInfo(FISH_SPELL_ID)) or "Fishing"

	-- Secure cast button: key -> SetOverrideBindingClick -> real hardware cast.
	local btn = CreateFrame("Button", CAST_BTN, UIParent, "SecureActionButtonTemplate")
	btn:SetAttribute("type", "spell")
	btn:SetAttribute("spell", self.fishSpell)
	btn:SetAttribute("unit", "player")
	btn:RegisterForClicks("AnyUp")
	btn:SetAttribute("useOnKeyDown", false)
	btn:Hide()
	self.castBtn = btn
	self.bindOwner = CreateFrame("Frame") -- owner of override bindings

	-- ESC during fish mode: first close open windows (bags, dialogs - same
	-- as a normal ESC); only when nothing closes does ESC leave fish mode.
	-- The button need not be visible to receive binding clicks.
	local exitBtn = CreateFrame("Button", "HookedFishZenExit", UIParent)
	exitBtn:SetScript("OnClick", function()
		-- CloseAllWindows = what a real ESC does: CloseAllBags() (also the
		-- combined bag, NOT in UISpecialFrames) + CloseWindows()
		local ok, closed = pcall(function()
			if CloseAllWindows then return CloseAllWindows() end
			return CloseWindows and CloseWindows()
		end)
		if ok and closed then return end
		E:SetMode(false)
	end)

	-- S1: which interact command does this client know? GetBindingIndex
	-- gives an index for known commands, nil for unknown ones.
	local bindingIndex = C_KeyBindings and C_KeyBindings.GetBindingIndex
		or GetBindingIndex
	for _, c in ipairs(INTERACT_COMMANDS) do
		if bindingIndex and bindingIndex(c) then
			self.interactCmd = c
			break
		end
	end
	if not self.interactCmd and not bindingIndex then
		self.interactCmd = INTERACT_COMMANDS[1]
	end

	-- fast detection frame: runs only while WAITING
	local det = CreateFrame("Frame")
	det.elapsed = 0
	det:SetScript("OnUpdate", function(_, dt)
		det.elapsed = det.elapsed + dt
		if det.elapsed < 0.03 then return end
		det.elapsed = 0
		E:DetectSplash()
	end)
	self.det = det
	det:Hide()

	-- Double right-click easy-cast (ForeverFishing pattern, proven on this
	-- client): the first quick right-click release "arms" a temporary
	-- BUTTON2 override binding; the second press IS a real hardware
	-- binding -> cast/interact works without Click() or secure snippets.
	self.dblOwner = CreateFrame("Frame")
	self.dblUntil = nil
end

-- No programmatic cast: Click() on the secure button and CastSpellByName
-- are both protected without a hardware event (ADDON_ACTION_FORBIDDEN).
-- Casting only happens via the override bindings + the secure HUD button.

function E:IsFishing()
	return self.state == "WAITING" or self.state == "SPLASH"
end

-- Fish loot gate: only open around the moment the bobber is looted.
function E:LootGateOpen()
	if self.lootOpen then return true end
	return self.fishUntil ~= nil and GetTime() < self.fishUntil
end

function E:OpenLootGate(sec)
	self.fishUntil = GetTime() + (sec or 4)
end

function E:ChannelName()
	local name = UnitChannelInfo and UnitChannelInfo("player")
	return name
end

-- UnitChannelInfo returns can be secret values on this client:
-- no string functions (lower/find) - only == on spellID and name.
function E:IsFishChannel()
	if not UnitChannelInfo then return false end
	local name, _, _, _, _, _, _, spellID = UnitChannelInfo("player")
	if not name then return false end
	if spellID == FISH_SPELL_ID then return true end
	return name == self.fishSpell or name == "Fishing"
end

function E:Skill()
	local base, _, maxRank = self:SkillDetail()
	return base, maxRank
end

-- fishing skill with bonus split: (base, bonus, max) - rank is the base,
-- tempPoints+modifier are the buffs/gear bonus.
local FISH_SKILL_NAMES = { Fishing = true, Vissen = true }

-- Camelot: the server reports tempPoints/modifier as 0, so the real
-- bonus lives only in item tooltips. The equipped pole tooltip carries
-- all pole-side bonuses: "Increased Fishing +20" (equip line),
-- "Fishing +5" (Eternium line enchant), "+75 Fishing Skill" (lure).
local skillTip
local function poleBonus()
	if not (GetInventoryItemID and GetInventoryItemID("player", 16)) then return 0 end
	if not skillTip then
		skillTip = CreateFrame("GameTooltip", "HookedFishSkillTip", nil, "GameTooltipTemplate")
		skillTip:SetOwner(UIParent, "ANCHOR_NONE")
	end
	skillTip:ClearLines()
	if not pcall(skillTip.SetInventoryItem, skillTip, "player", 16) then return 0 end
	local n = 0
	for i = 1, (skillTip:NumLines() or 0) do
		local fs = _G["HookedFishSkillTipTextLeft" .. i]
		local t = fs and fs:GetText()
		if type(t) == "string" then
			local v = tonumber(t:match("Fishing %+(%d+)") or t:match("%+(%d+)%s-Fishing"))
			if v then n = n + v end
		end
	end
	return n
end

-- gear+lure bonus: pole tooltip covers pole/line/lure; other slots by
-- catalog itemID (hat, gloves, boots).
function E:GearBonus()
	local now = GetTime()
	if self._gearB and now - self._gearT < 5 then return self._gearB end
	local b = poleBonus()
	for _, s in ipairs(F.Gear.slots) do
		if s.key ~= "pole" and GetInventoryItemID then
			local id = GetInventoryItemID("player", s.inv)
			for _, it in ipairs(F.Gear.items) do
				if it.slot == s.key and it.id == id then
					b = b + (it.bonus or 0)
				end
			end
		end
	end
	self._gearB, self._gearT = b, now
	return b
end

function E:SkillDetail()
	local want = self.fishSpell or "Fishing"
	FISH_SKILL_NAMES[want] = true
	local base, bonus, maxRank = 0, 0, 0
	if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
		for i = 1, C_SkillInfo.GetNumSkillLines() do
			local info = C_SkillInfo.GetSkillLineInfo(i)
			if info and info.name and not info.isHeader
				and FISH_SKILL_NAMES[info.name] then
				base = info.rank or 0
				bonus = (info.tempPoints or 0) + (info.modifier or 0)
				maxRank = info.maxRank or 0
				break
			end
		end
	elseif GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, _, _, rank, temp, mod, mx = GetSkillLineInfo(i)
			if FISH_SKILL_NAMES[name] then
				base, bonus, maxRank = rank or 0, (temp or 0) + (mod or 0), mx or 0
				break
			end
		end
	end
	return base, math.max(bonus, self:GearBonus()), maxRank
end

-- vismodus & bindings ---------------------------------------------------

function E:ToggleMode()
	if InCombatLockdown() then
		F:Print("%s", F:S("combat_blocked"))
		return
	end
	self:SetMode(not self.mode)
	F:Print(F:S("mode_status"),
		self.mode and F:S("mode_on") or F:S("mode_off"),
		F:Settings().fishKey or "F")
	if self.mode and not self.interactCmd and not self.noInteractWarned then
		self.noInteractWarned = true
		F:Print("%s", F:S("no_interact"))
	end
end

function E:SetMode(on)
	if self.mode == on then return end
	if InCombatLockdown() then
		self.pendingMode = on -- bindings/zen/UI not allowed in combat
		return
	end
	self.mode = on
	_G.HookedFishMode = on
	_G.AGFishMode = on                       -- ArtisanSoundscapes polls this
	self:ApplyInteractCVars(on)
	self:ApplyZenUI(on)
	self:SyncBindings()
	ev:Fire("FISH_MODE", on)
end

-- Zen mode: hide the UI during fish mode. ForeverFishing pattern: hide
-- UIParent (covers EVERYTHING - Blizzard and other addons like
-- EllesmereUI, no frame list needed) and reparent the keep-frames to a
-- root under WorldFrame that overlaps UIParent.
--
-- Frames that must STAY visible during fish mode: chat (incl. tabs, dock,
-- scroll buttons), tooltips, dialogs (lure-replace popup!), dropdown
-- menus, errors and all HookedFish windows.
local BAG_WINDOW_NAMES = {
	"ContainerFrameCombinedBags",
	"EUI_MainBagFrame", "EUI_ReagentBagFrame", "EUI_BagsWindowFrame",
	"EUI_BankFrame", "EUI_BagsStackSplitFrame",
}
-- Invite dialogs (PARTY_INVITE etc.) don't belong in zen mode. They are
-- NOT hidden or declined but parked under the hidden UIParent: pending +
-- invisible, and back once fish mode ends.
local function suppressedPopup(f)
	local w = f and f.which
	return type(w) == "string" and w:find("INVITE") ~= nil
end
local function keepFrames()
	local list, seen = {}, {}
	local function Add(f)
		if f and not seen[f] then seen[f] = true; list[#list + 1] = f end
	end
	local eui = _G.EllesmereUI
	local euiChat
	if eui and eui._chatCFD and _G.ChatFrame1 then
		local ok, d = pcall(eui._chatCFD, _G.ChatFrame1)
		euiChat = ok and type(d) == "table" and d.bg ~= nil
	end
	-- chat can be off in zen mode (settings.zenChat): then everything
	-- chat-like neatly disappears under the hidden UIParent
	local wantChat = F:Settings().zenChat ~= false
	-- chat frames are collected ALWAYS (E.chatKeep) so SyncZenChat can
	-- move them between UIParent/visRoot live; Add only when wantChat.
	E.chatKeep = {}
	local function Keep(f)
		if f then E.chatKeep[#E.chatKeep + 1] = f
			if wantChat then Add(f) end
		end
	end
	local function ChatParts(name)
		if not euiChat then
			Keep(_G[name]); Keep(_G[name .. "Tab"])
			Keep(_G[name .. "Minimized"]); Keep(_G[name .. "ButtonFrame"])
		end
		Keep(_G[name .. "EditBox"]); Keep(_G[name .. "TabDropDown"])
	end
	for _, n in ipairs(CHAT_FRAMES or {}) do ChatParts(n) end
	for i = 1, NUM_CHAT_WINDOWS or 10 do ChatParts("ChatFrame" .. i) end
	Keep(_G.ChatFrameEditBox)
	if not euiChat then
		Keep(_G.GeneralDockManager); Keep(_G.GeneralDockManagerOverflowButton)
	end
	for _, n in ipairs({
		"ChatFrameMenuButton", "ChatFrameChannelButton",
		"ChatMenu", "TextToSpeechButtonFrame", "QuickJoinToastButton",
		"BNToastFrame", "ChatAlertFrame", "ChatConfigFrame",
	}) do Keep(_G[n]) end
	for _, n in ipairs({
		"GameTooltip", "ItemRefTooltip",
		"ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
		"ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
		"DropDownList1", "DropDownList2", "DropDownList3",
		"RaidWarningFrame", -- skill-up raid text mid-screen
		"UIErrorsFrame",
		"HookedFishHud", "HookedFishCastbar", "HookedFishClock",
		"HookedFishGearWin", "HookedFishBag", "HookedFishLast",
		"HookedToastAnchor", "HookedToastListAnchor", "HookedShell",
		"SoundscapesMini_fish", "SoundscapesOptions_fish",
	}) do Add(_G[n]) end
	-- static popups stay (lure dialog!), invites don't
	for i = 1, 4 do
		local f = _G["StaticPopup" .. i]
		if f and not suppressedPopup(f) then Add(f) end
	end
	-- EllesmereUIChat: the visible chat lives in EUI's own anonymous frames
	-- (ScrollingMessageFrame on d.bg panels + tab-strip/sidebar chrome) -
	-- UIParent children that would otherwise vanish with UIParent:Hide().
	if euiChat then
		for i = 1, 20 do
			local cf = _G["ChatFrame" .. i]
			if cf then
				local ok, d = pcall(eui._chatCFD, cf)
				if ok and d then
					Keep(d.bg); Keep(d.sidebar); Keep(d.resizeGrip)
				end
			end
		end
		local nsm = eui._ModuleNS and eui._ModuleNS.EllesmereUIChat
		if nsm then
			for _, f in ipairs({ nsm._chatPanelBorder, nsm._chatTabStrip,
				nsm._sidebarSeparateBorder, nsm._chatBgExt,
				nsm._chatHoverOverlay }) do
				Keep(f)
			end
		end
	end
	-- Bags + loot during fish mode: Blizzard container frames (in case
	-- EUI bags are off) and the EUI bag windows with their dialogs.
	for i = 1, NUM_CONTAINER_FRAMES or 13 do
		Add(_G["ContainerFrame" .. i])
	end
	for _, n in ipairs(BAG_WINDOW_NAMES) do Add(_G[n]) end
	for _, n in ipairs({
		"StackSplitFrame", "LootFrame", "GroupLootContainer",
	}) do Add(_G[n]) end
	-- EUI bag select/pin overlays are cached on the window table as
	-- anonymous UIParent children - sniff them out on every (re)scan.
	for _, t in ipairs({ _G.EUI_Bags, _G.EUI_BagsReagent,
		_G.EUI_BagsWindow, _G.EUI_BankFrame }) do
		if type(t) == "table" then
			for _, v in pairs(t) do
				if type(v) == "table" and v.GetParent
					and v:GetParent() == UIParent then
					Add(v)
				end
			end
		end
	end
	return list
end

function E:EnsureVisRoot()
	if self.visRoot then return self.visRoot end
	local root = CreateFrame("Frame", "HookedFishVisRoot", WorldFrame)
	root:SetPoint("CENTER", UIParent, "CENTER")
	root:SetSize(UIParent:GetWidth(), UIParent:GetHeight())
	-- root's effective scale equals UIParent's -> reparented frames keep
	-- their screen position and size
	local ws = WorldFrame:GetEffectiveScale()
	local us = UIParent:GetEffectiveScale()
	if ws and ws > 0 and us then root:SetScale(us / ws) end
	root:EnableMouse(false)
	self.visRoot = root
	return root
end

-- Blizzard's FCF code treats the PARENT of a docked chatframe as "the
-- dock" (FCFDock_GetDock -> GetParent -> dock.DOCKED_CHAT_FRAMES). Since
-- we put chatframes under HookedFishVisRoot the root must own those fields,
-- otherwise FCF_Tab_OnClick crashes with pairs(nil).
local function syncDockFields(root)
	local gd = _G.GENERAL_DOCK
	if gd then
		for _, k in ipairs({ "DOCKED_CHAT_FRAMES", "scrollFrame",
			"overflowButton", "primary", "isDirty", "isDocked" }) do
			root[k] = gd[k]
		end
	else
		root.DOCKED_CHAT_FRAMES = root.DOCKED_CHAT_FRAMES or {}
	end
end

-- Move keep-frames to the vis root. zenMoves is a map frame->origin so a
-- re-scan (new temp chat windows during fish mode) can add more.
function E:MoveKeepsToRoot()
	local root = self.visRoot
	if not root then return end
	syncDockFields(root)
	for _, f in ipairs(keepFrames()) do
		if f ~= UIParent and f ~= root and f.SetParent and f.GetParent then
			pcall(function()
				if f:GetParent() == root then return end
				if not self.zenMoves[f] then
					self.zenMoves[f] = {
						p = f:GetParent(),
						strata = f.GetFrameStrata and f:GetFrameStrata(),
						level  = f.GetFrameLevel and f:GetFrameLevel(),
					}
				end
				f:SetParent(root)
				-- HookedFish windows get one strata higher so they don't fall
				-- behind the WorldFrame root or leftovers
				local n = f.GetName and f:GetName()
				if n and n:find("^HookedFish") and f.SetFrameStrata then
					f:SetFrameStrata("HIGH")
				end
			end)
		end
	end
	-- tooltips must render above the HookedFish windows (HIGH strata). Other
	-- UI code (EUI skins) can re-strata them lower, so re-assert TOOLTIP
	-- every pass - the 2s zen rescan keeps this alive.
	for _, n in ipairs({ "GameTooltip", "ItemRefTooltip",
		"ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3",
		"ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2" }) do
		local tt = _G[n]
		if tt and tt.SetFrameStrata then
			pcall(tt.SetFrameStrata, tt, "TOOLTIP")
		end
	end
	-- invite popups already on the root (or a reused popup frame) go back
	-- under the hidden UIParent - pending, no decline
	for i = 1, 4 do
		local f = _G["StaticPopup" .. i]
		if f and suppressedPopup(f) and f.GetParent and f:GetParent() == root then
			pcall(f.SetParent, f, UIParent)
		end
	end
	local gi = _G.GuildInviteFrame
	if gi and gi.IsShown and gi:IsShown() and gi.GetParent
		and gi:GetParent() ~= UIParent then
		if not self.zenMoves[gi] then
			self.zenMoves[gi] = { p = gi:GetParent() }
		end
		pcall(gi.SetParent, gi, UIParent)
	end
end

-- Live chat on/off while fish mode is up: chat keep-frames move between
-- the hidden UIParent and the visible root. No-ops outside zen mode.
function E:SyncZenChat()
	if not (self.mode and (self.uiHidden or self.uiFaded)
		and self.visRoot) then return end
	if InCombatLockdown() then return end
	local want = F:Settings().zenChat ~= false
	for _, f in ipairs(self.chatKeep or {}) do
		if f.SetParent then
			pcall(f.SetParent, f, want and self.visRoot or UIParent)
		end
	end
end

function E:ApplyZenUI(on)
	local s = F:Settings()
	if on and s.hideUI == false then return end
	if on then
		if InCombatLockdown() then return end -- no reparents/hides in combat
		self:EnsureVisRoot()
		-- 1. move keep-frames to the WorldFrame root
		self.zenMoves = self.zenMoves or {}
		self:MoveKeepsToRoot()
		-- 2. bags CLOSED by default in fish mode: anything open gets
		-- hidden; the whitelist keeps them reachable via B. Not on the
		-- 2s re-scan - that would close player-opened bags.
		if CloseAllBags then pcall(CloseAllBags) end
		for _, n in ipairs(BAG_WINDOW_NAMES) do
			local f = _G[n]
			if f and f.IsShown and f:IsShown() then pcall(f.Hide, f) end
		end
		for i = 1, NUM_CONTAINER_FRAMES or 13 do
			local f = _G["ContainerFrame" .. i]
			if f and f.IsShown and f:IsShown() then pcall(f.Hide, f) end
		end
		-- 3. hide the whole UIParent hierarchy (Blizzard + all addons).
		-- UIParent:Hide() is protected on this client -> falls back to
		-- alpha-fade, which is not protected.
		local ok = pcall(UIParent.Hide, UIParent)
		self.uiHidden = ok and not UIParent:IsShown()
		if not self.uiHidden then
			self.uiFaded = pcall(UIParent.SetAlpha, UIParent, 0)
				and UIParent:GetAlpha() == 0 or nil
			-- faded frames still take mouse focus -> click-through so the
			-- dbl-right-click world check isn't fooled by invisible UI
			if self.uiFaded then
				pcall(UIParent.EnableMouse, UIParent, false)
			end
		end
	else
		if InCombatLockdown() then return end -- no reparents/shows in combat
		-- restore reparents first, then show UIParent again
		if self.zenMoves then
			for f, r in pairs(self.zenMoves) do
				pcall(function()
					if f:GetParent() == self.visRoot then f:SetParent(r.p) end
					if r.strata and f.SetFrameStrata then f:SetFrameStrata(r.strata) end
					if r.level and f.SetFrameLevel then f:SetFrameLevel(r.level) end
				end)
			end
			self.zenMoves = nil
		end
		if self.uiHidden then
			pcall(UIParent.Show, UIParent)
		end
		if self.uiFaded then
			pcall(UIParent.EnableMouse, UIParent, true)
			pcall(UIParent.SetAlpha, UIParent, 1)
		end
		self.uiHidden, self.uiFaded = nil, nil
	end
end

-- Soft-interact cvars on during fish mode, old values back afterwards.
local cvarGet = C_CVar and C_CVar.GetCVar or GetCVar
local cvarSet = C_CVar and C_CVar.SetCVar or SetCVar
function E:ApplyInteractCVars(on)
	if not (cvarGet and cvarSet) then return end
	if on then
		self.savedCVars = self.savedCVars or {}
		for name, v in pairs(SOFT_CVARS) do
			if cvarGet(name) ~= nil then
				if self.savedCVars[name] == nil then self.savedCVars[name] = cvarGet(name) end
				pcall(cvarSet, name, v)
			end
		end
	elseif self.savedCVars then
		for name, v in pairs(self.savedCVars) do pcall(cvarSet, name, v) end
		self.savedCVars = nil
	end
end

function E:SyncBindings()
	-- Clear/SetOverrideBindings are protected during combat; the regen
	-- handler calls SyncBindings again when combat ends
	if not self.bindOwner or InCombatLockdown() then return end
	ClearOverrideBindings(self.bindOwner)
	if not self.mode then return end
	-- ESC leaves fish mode (the button closes open windows first)
	SetOverrideBindingClick(self.bindOwner, true, "ESCAPE", "HookedFishZenExit", "LeftButton")
	local key = F:Settings().fishKey or "F"
	if self.state == "IDLE" then
		-- Cast: prefer the spell API, else click the secure button.
		if SetOverrideBindingSpell then
			SetOverrideBindingSpell(self.bindOwner, true, key, self.fishSpell)
		elseif self.castBtn then
			SetOverrideBindingClick(self.bindOwner, true, key, CAST_BTN, "LeftButton")
		end
	elseif self.interactCmd then
		-- S1: if the interact binding doesn't work on 16001 the key does
		-- nothing during WAITING and the player loots with the mouse - the
		-- rest of the addon (timing, combo) still works fully.
		SetOverrideBinding(self.bindOwner, true, key, self.interactCmd)
		-- During SPLASH: left AND right = interact ("click anywhere to
		-- reel in"). The HUD goes click-through so a click on the REEL
		-- pill falls through to the world -> binding.
		if self.state == "SPLASH" and F:Settings().dblRightCast ~= false then
			SetOverrideBinding(self.bindOwner, true, "BUTTON1", self.interactCmd)
			SetOverrideBinding(self.bindOwner, true, "BUTTON2", self.interactCmd)
		end
	end
end

function E:SetState(state)
	if self.state == state then return end
	self.state = state
	self:DisarmDbl()
	self:SyncBindings()
	ev:Fire("FISH_STATE", { state = state, mode = self.mode })
end

-- Double right-click (armed-override pattern from ForeverFishing)
-- 1st quick right-click release in the world -> BUTTON2 override for 0.5s.
-- The 2nd press then fires the hardware binding (cast at IDLE, else interact).
local DBL_WINDOW, DBL_HOLD = 0.5, 0.25

local function worldClick()
	if GetMouseFoci then
		local foci = GetMouseFoci() or {}
		for _, f in ipairs(foci) do
			if f ~= WorldFrame then return false end
		end
		return true
	end
	local f = GetMouseFocus and GetMouseFocus()
	return f == nil or f == WorldFrame
end

function E:DisarmDbl()
	self.dblUntil = nil
	self.dblFired = nil
	if self.dblOwner and not InCombatLockdown() then
		ClearOverrideBindings(self.dblOwner)
	end
end

function E:ApplyDblBinding()
	if not self.dblOwner or InCombatLockdown() then return end
	ClearOverrideBindings(self.dblOwner)
	if self:IsFishing() or self:IsFishChannel() then
		if self.interactCmd then
			SetOverrideBinding(self.dblOwner, true, "BUTTON2", self.interactCmd)
		end
	elseif SetOverrideBindingSpell then
		SetOverrideBindingSpell(self.dblOwner, true, "BUTTON2", self.fishSpell)
	elseif self.castBtn then
		SetOverrideBindingClick(self.dblOwner, true, "BUTTON2", CAST_BTN, "LeftButton")
	end
end

function E:OnMouseInput(phase, button)
	if not self.ready or F:Settings().dblRightCast == false then return end
	if button ~= "RightButton" then
		if phase == "down" and self.dblUntil then self:DisarmDbl() end
		return
	end
	if InCombatLockdown()
		or (IsShiftKeyDown and IsShiftKeyDown())
		or (IsControlKeyDown and IsControlKeyDown())
		or (IsAltKeyDown and IsAltKeyDown()) then
		self:DisarmDbl()
		return
	end
	local now = GetTime()
	if phase == "down" then
		if self.dblUntil and now < self.dblUntil then self.dblFired = true end
		self.rDownAt = now
	else -- up
		local held = self.rDownAt and (now - self.rDownAt) or 99
		self.rDownAt = nil
		if self.dblFired then
			self:DisarmDbl()
			return
		end
		if held > DBL_HOLD or not worldClick() then return end
		if self.dblUntil and now < self.dblUntil then return end
		self.dblUntil = now + DBL_WINDOW
		self:ApplyDblBinding()
		if C_Timer and C_Timer.After then
			C_Timer.After(DBL_WINDOW, function()
				if E.dblUntil and GetTime() >= E.dblUntil then
					E:DisarmDbl()
				end
			end)
		end
	end
end

-- Splash detection (S2)

local function regionHasBobber(f)
	for j = 1, (f.GetNumRegions and f:GetNumRegions()) or 0 do
		local r = select(j, f:GetRegions())
		if r and r.GetTexture then
			local tex = r:GetTexture()
			if type(tex) == "string" and tex:lower():find("bobber") then
				return true
			end
		end
	end
end

function E:FindBobber()
	if self.bobber and self.bobber.IsShown and self.bobber:IsShown() then
		return self.bobber
	end
	if not (WorldFrame and WorldFrame.GetChildren) then return nil end
	for _, f in ipairs({ WorldFrame:GetChildren() }) do
		local ok, shown = pcall(f.IsShown, f)
		if ok and shown then
			local name = f.GetName and f:GetName()
			if (name and name:lower():find("bobber")) or regionHasBobber(f) then
				self.bobber = f
				self.lastBobTop = f.GetTop and f:GetTop() or nil
				return f
			end
		end
	end
	self.bobber = nil
	return nil
end

function E:DetectSplash()
	if self.state ~= "WAITING" then return end
	local f = self:FindBobber()
	if not f or not f.GetTop then return end
	local top = f:GetTop()
	if self.lastBobTop and top and self.lastBobTop - top > SPLASH_DIP_PX then
		self:OnSplash()
	end
	self.lastBobTop = top
end

function E:OnSplash()
	if self.state ~= "WAITING" then return end
	self.splashAt = GetTime()
	self:SetState("SPLASH")
	ev:Fire("SPLASH", { at = self.splashAt })
	-- ~1.4s no loot -> back to WAITING (splash passed, combo untouched)
	self.splashDeadline = self.splashAt + 1.4
	self:OpenLootGate(2.5)
end

-- file-scope game-events (Camelot: never register inside callbacks)

ev:OnGameEvent("UNIT_SPELLCAST_CHANNEL_START", function(_, unit)
	if unit ~= "player" or not E.ready then return end
	if E:IsFishChannel() then
		E:SetMode(true)          -- auto fish mode as soon as you really fish
		E.castAt = GetTime()
		-- channel duration: real end time when readable (secret-safe),
		-- else the fixed fishing channel (~21.7s) - castbar counts down
		E.castDur = 21.7
		pcall(function()
			local _, _, _, sT, eT = UnitChannelInfo("player")
			if eT and sT and eT > sT then E.castDur = (eT - sT) / 1000 end
		end)
		E.splashAt = nil
		E.splashDeadline = nil
		E.looted = false
		E.bobber = nil
		E.lastBobTop = nil
		E:SetState("WAITING")
		-- Show is protected during combat; regen handler restores det
		if not InCombatLockdown() then E.det:Show() end
	end
end)

local function endChannel(missed)
	if not E.ready or not E:IsFishing() then return end
	E.castAt = nil
	if not InCombatLockdown() then E.det:Hide() end
	E.channelEndedAt = nil
	E.lootOpen = false
	E.fishUntil = nil
	E:SetState("IDLE")
	if missed then
		ev:Fire("FISH_MISS", {})
	end
end

ev:OnGameEvent("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
	if unit ~= "player" or not E.ready then return end
	if E:IsFishing() then
		-- STOP can precede LOOT_OPENED: wait briefly; the poll decides
		-- after ~1.2s whether it was a miss. Open the loot gate already
		-- for the "loot after channel stop" order.
		E.channelEndedAt = GetTime()
		E:OpenLootGate(3)
	end
end)

ev:OnGameEvent("UNIT_SPELLCAST_INTERRUPTED", function(_, unit)
	if unit ~= "player" or not E.ready then return end
	if E:IsFishing() then endChannel(not E.looted) end
end)

-- Fishing skill up -> raid-warning style text mid-screen.
-- Baseline at login; only announce increases.
local lastSkillRank
local function SkillBaseline()
	local cur = E:Skill()
	if cur > 0 then lastSkillRank = cur end
end
ev:OnGameEvent("PLAYER_ENTERING_WORLD", SkillBaseline)
ev:OnGameEvent("SKILL_LINES_CHANGED", function()
	if not E.ready then return end
	local cur = E:Skill()
	if cur <= 0 then return end
	if lastSkillRank == nil then lastSkillRank = cur return end
	if cur > lastSkillRank then
		local msg = format(F:S("skill_up"), E.fishSpell or "Fishing", cur)
		if RaidNotice_AddMessage and RaidWarningFrame then
			pcall(RaidNotice_AddMessage, RaidWarningFrame, msg,
				ChatTypeInfo and ChatTypeInfo.RAID_WARNING
				or { r = 1, g = 0.8, b = 0 })
		else
			F:Print("%s", msg)
		end
		ev:Fire("SKILL_UP", { skill = cur })
	end
	lastSkillRank = cur
end)

ev:OnGameEvent("UNIT_SPELLCAST_FAILED", function(_, unit)
	if unit ~= "player" or not E.ready then return end
	if E:IsFishing() then endChannel(false) end
end)

-- Reel-in: loot event while fishing (or channel just stopped).
-- Reaction time = lootT - splashAt (not keypress - works however the
-- player reels in).
ev:OnGameEvent("LOOT_OPENED", function()
	if not E.ready then return end
	if not (E:IsFishing() or E.channelEndedAt) then return end
	E.looted = true
	E.lootOpen = true
	E:OpenLootGate(4)
	local now = GetTime()
	local reaction = E.splashAt and (now - E.splashAt) or nil
	ev:Fire("FISH_REEL", { reaction = reaction, at = now })
end)

ev:OnGameEvent("LOOT_CLOSED", function()
	if not E.ready or not E.lootOpen then return end
	E.lootOpen = false
	E.fishUntil = nil
	if E:IsFishing() or E.channelEndedAt then
		E.channelEndedAt = nil
		E.looted = false
		E.castAt = nil
		E:SetState("IDLE")
	end
end)

ev:OnGameEvent("PLAYER_REGEN_DISABLED", function()
	if not InCombatLockdown() then
		if E.bindOwner then ClearOverrideBindings(E.bindOwner) end
		if E.dblOwner then ClearOverrideBindings(E.dblOwner) end
	end
	E.dblUntil = nil
end)

ev:OnGameEvent("PLAYER_REGEN_ENABLED", function()
	if E.ready then E:SyncBindings() end
	if E.pendingMode ~= nil then
		local on = E.pendingMode
		E.pendingMode = nil
		E:SetMode(on)
	end
	if E.det then E.det:SetShown(E.state == "WAITING") end
end)

-- Easy cast + reel: double right-click in the world via the armed-
-- override pattern (ForeverFishing). GLOBAL_MOUSE_* are real events on
-- this client - no WorldFrame hook or secure snippet needed.
ev:OnGameEvent("GLOBAL_MOUSE_DOWN", function(_, button)
	E:OnMouseInput("down", button)
end)

ev:OnGameEvent("GLOBAL_MOUSE_UP", function(_, button)
	E:OnMouseInput("up", button)
end)

-- Splash deadline + channel-stop follow-up via poll
ev:OnPoll(function()
	if not E.ready then return end
	local now = GetTime()
	if E.dblUntil and now >= E.dblUntil and not E.dblFired then
		E:DisarmDbl()
	end
	if E.state == "SPLASH" and E.splashDeadline
		and now > E.splashDeadline and not E.looted then
		E.splashAt = nil
		E.splashDeadline = nil
		E:SetState("WAITING")
	end
	if E.channelEndedAt and now > E.channelEndedAt + 1.2
		and not E:IsFishChannel() then
		endChannel(not E.looted)
	end
	-- zen active: every 2s new keep-frames (temp chat windows etc.) get
	-- picked up - they spawn AFTER the hide under UIParent
	if E.zenMoves and not InCombatLockdown() then
		if now >= (E.zenRescanAt or 0) then
			E.zenRescanAt = now + 2
			E:MoveKeepsToRoot()
		end
	end
end)

-- park invites immediately on open (no flash until the 2s rescan):
-- reparent to the hidden UIParent -> invisible but pending
for i = 1, 4 do
	local f = _G["StaticPopup" .. i]
	if f and f.HookScript then
		f:HookScript("OnShow", function(dlg)
			if not (E.mode and (E.uiHidden or E.uiFaded)) then return end
			if InCombatLockdown() or not suppressedPopup(dlg) then return end
			pcall(dlg.SetParent, dlg, UIParent)
		end)
	end
end
if GuildInviteFrame and GuildInviteFrame.HookScript then
	GuildInviteFrame:HookScript("OnShow", function(f)
		if not (E.mode and (E.uiHidden or E.uiFaded)) then return end
		if InCombatLockdown() or f:GetParent() == UIParent then return end
		if E.zenMoves and not E.zenMoves[f] then
			E.zenMoves[f] = { p = f:GetParent() }
		end
		pcall(f.SetParent, f, UIParent)
	end)
end

-- ESC opens the game menu -> leave fish mode.
if GameMenuFrame and GameMenuFrame.HookScript then
	GameMenuFrame:HookScript("OnShow", function()
		if E.mode then E:SetMode(false) end
	end)
end

-- tooltips instantly back on top when they open in fish mode - the 2s
-- zen rescan does this too, but a tooltip you can't read for 2s is broken
if GameTooltip and GameTooltip.HookScript then
	pcall(GameTooltip.HookScript, GameTooltip, "OnShow", function(tt)
		if E.mode and tt.SetFrameStrata then
			pcall(tt.SetFrameStrata, tt, "TOOLTIP")
		end
	end)
end
