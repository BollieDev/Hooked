--[[ Hooked — Modules\ProfButton.lua
     Zij-tab in Blizzard's ProfessionsFrame (load-on-demand): onderaan de
     profession-tabkolom aan de rechterrand, opent/togglet het board.
     Zelfde patroon als GottaCraftEmAll (LargeSideTabButtonTemplate).
     Ankert onder GCEAProfTab/SalvageProfTab als die addons er ook zijn —
     sibling-tabs vormen een vaste keten (GCEA → Salvage → Hooked), dus
     nooit cirkel-ankers.

     Camelot-regel: RegisterEvent ALLEEN op file-scope (zie EventBus.lua) —
     de ADDON_LOADED-sub hieronder staat daarom niet in OnEnable.
]]

local PB = Hooked:Register("ProfButton")
PB.deps = { "EventBus" }

local bus = Hooked:Get("EventBus")

local SIBLINGS = { "GCEAProfTab", "SalvageProfTab" }   -- eerder-gekoppelde addon-tabs

function PB:Reposition()
	local pf = ProfessionsFrame
	if not (self.tab and pf) then return end
	local last = pf.ProfessionsOverviewTab or pf
	for _, t in ipairs(pf.rightProfessionTabs or {}) do
		if t:IsShown() then last = t end
	end
	for _, name in ipairs(SIBLINGS) do
		local t = _G[name]
		if t and t.IsShown and t:IsShown() then last = t end
	end
	self.tab:ClearAllPoints()
	self.tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
end

function PB:Attach()
	if self.tab or not ProfessionsFrame then return end
	local pf = ProfessionsFrame

	local tab = CreateFrame("Frame", "HookedProfTab", pf, "LargeSideTabButtonTemplate")
	tab.Icon:SetTexture("Interface\\Icons\\INV_Misc_Fish_21")
	tab.Icon:SetSize(30, 30)
	tab.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
	if tab.SetFillToInterior then tab:SetFillToInterior(true) end
	if tab.SetChecked then tab:SetChecked(false) end
	tab.tooltipText = "Hooked!"
	if tab.SetCustomOnMouseUpHandler then
		tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
			if button == "LeftButton" and upInside then
				Hooked:OpenBoard()
			end
		end)
	end
	self.tab = tab

	local soon = function() C_Timer.After(0, function() self:Reposition() end) end
	self:Reposition()
	pf:HookScript("OnShow", soon)
	-- native tabs kunnen ná Attach alsnog verschijnen/verdwijnen (profession-
	-- data arriveert later): elke show/hide herankeren, anders overlap.
	if pf.ProfessionsOverviewTab then pf.ProfessionsOverviewTab:HookScript("OnShow", soon) end
	for _, t in ipairs(pf.rightProfessionTabs or {}) do
		t:HookScript("OnShow", soon)
		t:HookScript("OnHide", soon)
	end
end

-- file-scope: ProfessionsFrame is load-on-demand (K opent Blizzard_Professions)
if ProfessionsFrame then
	PB:Attach()
else
	bus:OnGameEvent("ADDON_LOADED", function(_, name)
		if name == "Blizzard_Professions" then PB:Attach() end
	end)
end
