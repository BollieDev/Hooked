--[[ Hooked 2.0 - Modules/Slash.lua
     /hooked, /hk          toggle shell (last tab)
     /hk fish              toggle fishing (zen) mode
     /hk <tool> [action]   open shell on that tool's page (+ tool.OnAction)
     /hk settings          open the settings page
     /hk minimap           toggle the minimap button
     /hk resettoast        reset toast anchor + scale
]]

SLASH_HOOKED1 = "/hooked"
SLASH_HOOKED2 = "/hk"

SlashCmdList.HOOKED = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local first, rest = msg:match("^(%S+)%s*(.*)$")
	local H = Hooked

	if msg == "" then
		H.Shell:Toggle()
		return
	end

	if first == "fish" or first == "zen" or first == "mode" then
		local F = H:Get("Fishing")
		if F and F.Engine then F.Engine:ToggleMode() end
		return
	end

	if first == "options" or first == "opt" or first == "config"
		or first == "settings" or first == "set" then
		H.Shell:Open("settings")
		return
	end

	if first == "minimap" then
		Hooked2DB.settings.minimap = not Hooked2DB.settings.minimap
		local mm = H:Get("Minimap")
		if mm then mm:SetShown(Hooked2DB.settings.minimap) end
		H:Print("minimap button %s", Hooked2DB.settings.minimap and "shown" or "hidden")
		return
	end

	if first == "resettoast" then
		Hooked2DB.settings.toastPos = nil
		Hooked2DB.settings.toastListPos = nil
		Hooked2DB.settings.toastScale = 100
		H.Toast:ApplyLayout()
		H:Print("toast position reset")
		return
	end

	if first == "testtoast" then
		H.Toast_test()
		return
	end

	if (first == "mini" or first == "loot" or first == "top") then
		local F = H:Get("Fishing")
		if F and F.Windows and F.Windows:Toggle(first) then return end
	end

	if first == "dex" then H.Shell:Open("fishdex"); return end

	if first == "session" then
		local F = H:Get("Fishing")
		local s = F and F.Catch and F.Catch.session or {}
		local n = s.catches or 0
		H:Print("session: %d catches - %d%% perfect - %d pts", n,
			n > 0 and math.floor(100 * (s.perfects or 0) / n) or 0, s.points or 0)
		return
	end

	local tool = first and H.tools[first]
	if tool then
		H.Shell:Open(tool.id)
		if rest and rest ~= "" and tool.OnAction then
			tool.OnAction(rest)
		end
		return
	end

	H:Print("usage: /hk [fish|dex|mini|loot|top|session|settings|minimap] - tools: |cff8a7d68%s|r", (function()
		local ids = {}
		for _, t in ipairs(H:ToolsOrdered()) do ids[#ids + 1] = t.id end
		return table.concat(ids, ", ")
	end)())
end
