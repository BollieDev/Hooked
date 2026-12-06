--[[ Hooked 2.0 - Tools/Fishing/Modules/LDB.lua
     LibDataBroker feed: fishing mode on/off from any broker bar
     (EllesmereUI databars, Bazooka, Titan, ...). Left-click toggles,
     right-click opens the Fishing page in the shell.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
if not LDB then return end

local ICON = "Interface\\Icons\\INV_Misc_Fish_02"

local obj = LDB:NewDataObject("Hooked - Fishing", {
	type = "data source",
	icon = ICON,
	text = "fishing: off",
	label = "Fishing",
	OnClick = function(_, btn)
		if btn == "RightButton" then
			Hooked.Shell:Open("fishing")
		elseif F.Engine then
			F.Engine:ToggleMode()
		end
	end,
	OnTooltipShow = function(tt)
		tt:AddLine("|cff58b5d9Hooked!|r")
		local fs = F.Engine
		local d = F:Data()
		tt:AddDoubleLine("mode", (fs and fs.mode) and "ON" or "off",
			1, 1, 1, 0.36, 0.71, 0.85, 1)
		if fs then
			tt:AddDoubleLine("state", fs.state or "-", 1, 1, 1, 0.6, 0.6, 0.6)
		end
		tt:AddDoubleLine("catches", tostring(d.totals.catches or 0), 1, 1, 1, 0.6, 0.6, 0.6)
		tt:AddLine("|cff7a7060click: mode on/off - right: open|r", 1, 1, 1)
	end,
})

local function paint()
	local on = F.Engine and F.Engine.mode
	obj.text = on and "|cff58b5d9fishing: on|r" or "fishing: off"
end

ev:On("FISH_MODE", paint)
paint()
