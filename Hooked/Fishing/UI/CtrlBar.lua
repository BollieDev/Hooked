--[[ Hooked 2.0 - Tools/Fishing/UI/CtrlBar.lua
     Control strip under the lure bar: chat toggle + gear-set button.
     Child of the HUD pill -> rides its visibility and the zen reparent.
     (Fishing music moved to ArtisanSoundscapes - its own mini player.)
]]

local F = Hooked:Get("Fishing")
local CtrlBar = {}; F.CtrlBar = CtrlBar

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

function CtrlBar:Init()
	local hud = F.Hud.frame
	local f = W:Panel(hud, 96, 24, "HookedFishCtrl", "panel")
	f:SetFrameStrata("MEDIUM")
	self.frame = f
	self:Anchor()

	local bx = 8
	local function btn(w, txt, tip, fn)
		local b = W:Button(f, w, 18, txt, "ghost")
		b:SetPoint("LEFT", bx, 0)
		bx = bx + w + 3
		b:SetScript("OnClick", fn)
		if tip then
			b:SetScript("OnEnter", function(s)
				GameTooltip:SetOwner(s, "ANCHOR_TOP")
				GameTooltip:AddLine(tip, 1, 1, 1)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		end
		return b
	end

	f.chat = btn(40, "chat", "show/hide chat in fish mode", function()
		local s = F:Settings()
		s.zenChat = not (s.zenChat ~= false)
		if F.Engine and F.Engine.SyncZenChat then F.Engine:SyncZenChat() end
		self:Paint()
	end)
	f.gear = btn(40, "gear", "fishing set", function()
		if F.GearWin then F.GearWin:Toggle() end
	end)

	self:Paint()
end

-- sits under the lure bar when that's up, else tight on the HUD pill
function CtrlBar:Anchor()
	local hud = F.Hud and F.Hud.frame
	if not (hud and self.frame) then return end
	local lb = F.LureBar and F.LureBar.frame
	-- right-aligned with the lure bar: [clock ... chat gear] bottom row
	self.frame:ClearAllPoints()
	self.frame:SetPoint("TOPRIGHT", (lb and lb:IsShown()) and lb or hud,
		"BOTTOMRIGHT", 0, -2)
end

function CtrlBar:Paint()
	local f = self.frame
	if not f then return end
	f.chat:SetOn(F:Settings().zenChat ~= false)
end
