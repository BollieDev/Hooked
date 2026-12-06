--[[ Hooked 2.0 - UI/Minimap.lua
     One minimap button for the whole toolkit. Click = shell toggle,
     drag = orbit the minimap. Tools no longer get their own buttons.
]]

local Mini = Hooked:Register("Minimap")
Mini.deps = { "DB", "Events", "Theme" }
local T = Hooked.Theme; local C = T.colors

local btn

local function place()
	local angle = math.rad((Hooked2DB and Hooked2DB.settings.minimapAngle) or 210)
	local r = (Minimap:GetWidth() / 2) + 4
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

function Mini:OnEnable()
	if btn then return end
	btn = CreateFrame("Button", "HookedMinimapButton", Minimap, "BackdropTemplate")
	btn:SetSize(28, 28); btn:SetFrameStrata("MEDIUM"); btn:SetFrameLevel(8)
	btn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	btn:SetBackdropColor(T:C(C.panel2))
	btn:SetBackdropBorderColor(T:C(C.bronze))
	btn.ic = btn:CreateTexture(nil, "ARTWORK"); btn.ic:SetSize(18, 18); btn.ic:SetPoint("CENTER")
	btn.ic:SetTexture(Hooked.ICON)
	btn:RegisterForClicks("LeftButtonUp")
	btn:RegisterForDrag("LeftButton")
	btn:SetMovable(true)

	local dragging = false
	btn:SetScript("OnDragStart", function() dragging = true; btn:SetScript("OnUpdate", function()
		local mx, my = Minimap:GetCenter()
		local cx, cy = GetCursorPosition()
		local s = Minimap:GetEffectiveScale()
		cx, cy = cx / s, cy / s
		Hooked2DB.settings.minimapAngle = math.deg(math.atan2(cy - my, cx - mx))
		place()
	end) end)
	btn:SetScript("OnDragStop", function() dragging = false; btn:SetScript("OnUpdate", nil) end)
	btn:SetScript("OnClick", function() if not dragging then Hooked.Shell:Toggle() end end)
	btn:SetScript("OnEnter", function()
		GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
		GameTooltip:AddLine("|cff58b5d9Hooked!|r")
		for _, d in ipairs(Hooked:ToolsOrdered()) do
			if d.stats then
				local ok, rows = pcall(d.stats)
				local row = ok and rows and rows[1]
				if row then
					GameTooltip:AddDoubleLine(d.title,
						string.format("%s |cff7a7060%s|r", tostring(row[2]), tostring(row[1])),
						1, 1, 1, 0.91, 0.75, 0.48)
				end
			end
		end
		GameTooltip:AddLine("|cff7a7060" .. Hooked:S("minimap_tip") .. "|r", 1, 1, 1)
		GameTooltip:Show()
	end)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	place()
	if Hooked2DB and not Hooked2DB.settings.minimap then btn:Hide() end
	self.btn = btn
end

function Mini:SetShown(v)
	if self.btn then self.btn:SetShown(v) end
end
