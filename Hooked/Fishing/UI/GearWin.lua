--[[ Hooked 2.0 - Tools/Fishing/UI/GearWin.lua
     Fishing set editor: per slot (pole/head/hands/feet) a dropdown with
     candidates - every catalog item for that slot (in bags or not) +
     whatever is equipped right now if it isn't in the catalog. "use
     equipped" fills the slot from what you're wearing; "none" clears it.
     gearSet lives in Hooked2DB.settings.fishing.gearSet (GearSwap reads).
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local GearWin = {}; F.GearWin = GearWin

local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

local SLOT_LABEL = { pole = "pole", head = "head", hands = "hands", feet = "feet" }

-- candidates for a slot: {none} + catalog items + equipped item.
-- id 0 = clear the slot.
local function candidates(key)
	local items = { { id = 0, label = "- none -" } }
	local seen = {}
	for _, it in ipairs(F.Gear.items) do
		if it.slot == key and it.id and not seen[it.id] then
			seen[it.id] = true
			local inBags = Hooked:ItemCount(it.id) > 0
			items[#items + 1] = {
				id = it.id,
				label = (Hooked:ItemName(it.id) or ("item " .. it.id))
					.. (it.bonus and ("  +"..it.bonus) or "")
					.. (inBags and "" or "  |cff777777(not in bags)|r"),
			}
		end
	end
	-- equipped now but not in the catalog -> still selectable
	local inv = ({ pole = 16, head = 1, hands = 10, feet = 8 })[key]
	local eq = inv and GetInventoryItemID and GetInventoryItemID("player", inv)
	if eq and not seen[eq] then
		items[#items + 1] = { id = eq,
			label = (Hooked:ItemName(eq) or ("item " .. eq))
				.. "  |cff777777(equipped)|r" }
	end
	return items
end

function GearWin:Build()
	if self.frame then return end
	local f = W:Panel(UIParent, 340, 40 + #F.Gear.slots * 30, "HookedFishGearWin", "panel")
	F:RestorePos(f, "HookedFishGearWin", "CENTER", "CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	self.frame = f

	f.title = T:FS(f, 10, C.gold)
	f.title:SetPoint("TOPLEFT", 10, -8)
	f.title:SetText("fishing set")

	local cb = W:Button(f, 16, 16, "x", "ghost")
	cb:SetPoint("TOPRIGHT", -6, -6)
	cb:SetScript("OnClick", function() f:Hide() end)

	f.rows = {}
	for i, s in ipairs(F.Gear.slots) do
		local key = s.key
		local r = CreateFrame("Frame", nil, f)
		r.key = key
		r:SetSize(310, 24)
		r:SetPoint("TOPLEFT", 10, -26 - (i - 1) * 30)

		r.label = T:FS(r, 10, C.mut)
		r.label:SetPoint("LEFT", 0, 0)
		r.label:SetWidth(40)
		r.label:SetText(SLOT_LABEL[key] or key)

		r.items = candidates(key)
		r.dd = W:Dropdown(r, 200, r.items,
			function() return (F:Settings().gearSet or {})[key] or 0 end,
			function(v) F.GearSwap:SetSlot(key, v ~= 0 and v or nil) end)
		r.dd:SetPoint("LEFT", 44, 0)
		r.dd.label:SetWidth(172)
		r.dd.label:SetMaxLines(1)
		r.dd.label:SetWordWrap(false)

		local eb = W:Button(r, 64, 20, "use worn", "ghost")
		eb:SetPoint("LEFT", r.dd, "RIGHT", 4, 0)
		eb:SetScript("OnClick", function()
			F.GearSwap:CaptureFromEquipped(key)
			self:RefreshRow(r)
		end)

		f.rows[i] = r
	end

	f:SetScript("OnShow", function() self:Refresh() end)
end

function GearWin:RefreshRow(r)
	local items = candidates(r.key)
	wipe(r.items)
	for _, it in ipairs(items) do r.items[#r.items + 1] = it end
	r.dd:refresh()
end

function GearWin:Refresh()
	for _, r in ipairs(self.frame.rows) do self:RefreshRow(r) end
end

function GearWin:Toggle()
	self:Build()
	self.frame:SetShown(not self.frame:IsShown())
end

-- keep the dropdown candidates honest when bags change while open
ev:OnGameEvent("BAG_UPDATE", function()
	if GearWin.frame and GearWin.frame:IsShown() then GearWin:Refresh() end
end)
