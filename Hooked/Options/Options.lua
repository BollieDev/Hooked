--[[ Hooked 2.0 - Options/Options.lua
     Settings as a shell page (section "system" in the rail).
     Two panes: category nav left, option rows right. The header mounts
     a live search box (page.headerExtra) that filters rows by
     label/desc/keywords.

     Declarative rows: each category = { key, title, icon, rows = {
       { t="header", label }, { t="toggle"|"segment"|"dropdown"|"slider"|
       "input"|"buttons"|"swatches"|"custom", label, desc, keywords, ... }
     } }
     Tools contribute via tool.options = { title?, icon?, rows = {...} }
     or the escape hatch tool.options.build(child, y) -> height.
]]

local Opt = Hooked:Register("Options")
Opt.deps = { "DB", "Theme", "Widgets" }
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets
local WHITE8 = W.WHITE8

local SNAV_W = 172

-- ── core categories ─────────────────────────────────────────────
local function S() return Hooked2DB.settings end

local CORE_CATS = {
	{ section = "GENERAL", key = "general", title = "General",
		icon = "Interface\\Icons\\INV_Misc_Gear_01",
		rows = {
			{ t = "header", label = "Tools" },
			{ t = "custom", build = nil, _tools = true },   -- one toggle per tool, generated
			{ t = "header", label = "Startup" },
			{ t = "toggle", label = "Remember open tool", desc = "reopen the shell on the last selected page",
				keywords = "last tab restore",
				get = function() return S().rememberTab ~= false end,
				set = function(v) S().rememberTab = v end },
			{ t = "toggle", label = "Minimap button", desc = "launcher on the minimap ring",
				get = function() return S().minimap end,
				set = function(v)
					S().minimap = v
					local mm = Hooked:Get("Minimap"); if mm then mm:SetShown(v) end
				end },
		}},
	{ section = "GENERAL", key = "interface", title = "Interface",
		icon = "Interface\\Icons\\INV_Misc_Wrench_02",
		rows = {
			{ t = "header", label = "Theme" },
			{ t = "swatches", label = "Color theme", desc = "applies to shell, pages and widgets",
				keywords = "color palette skin dark",
				items = (function()
					local out = {}
					for _, k in ipairs(T.order) do
						out[#out + 1] = { id = k, color = T.palettes[k].bronze }
					end
					return out
				end)(),
				get = function() return S().theme end,
				set = function(v) S().theme = v; T:Set(v); Hooked.Shell:Rebuild() end },
			{ t = "header", label = "Text & scale" },
			{ t = "slider", label = "Font scale", desc = "scales every addon fontstring live",
				keywords = "text size readable", min = 80, max = 140, fmt = "%d%%", w = 150,
				get = function() return S().fontScale or 100 end,
				set = function(v) S().fontScale = v; T:ApplyFontScale() end },
			{ t = "slider", label = "Window scale", desc = "same as the header slider",
				min = 80, max = 150, fmt = "%d%%", w = 150,
				get = function() return S().scale or 120 end,
				set = function(v)
					S().scale = v
					local f = _G.HookedShell; if f then f:SetScale(v / 100) end
				end },
		}},
	{ section = "GENERAL", key = "notifications", title = "Notifications",
		icon = "Interface\\Icons\\INV_Misc_Bell_01",
		rows = {
			{ t = "header", label = "Toast" },
			{ t = "segment", label = "Toast style", desc = "how popups look",
				keywords = "popup alert",
				items = { { id = "mini", label = "mini" }, { id = "card", label = "card" }, { id = "dock", label = "dock" } },
				get = function() return S().toastStyle or "card" end,
				set = function(v) S().toastStyle = v end },
			{ t = "segment", label = "Grow direction", desc = "new toasts stack this way",
				items = { { id = "up", label = "up" }, { id = "down", label = "down" } },
				get = function() return S().toastDir or "up" end,
				set = function(v) S().toastDir = v end },
			{ t = "slider", label = "Toast scale", min = 50, max = 150, fmt = "%d%%", w = 150,
				get = function() return S().toastScale or 100 end,
				set = function(v) S().toastScale = v; Hooked.Toast:ApplyLayout() end },
			{ t = "buttons", label = "Toast position", desc = "drag the anchor or reset it",
				buttons = {
					{ label = "move", click = function() Hooked.Toast:Unlock() end },
					{ label = "test", click = function() Hooked.Toast_test() end },
					{ label = "reset", click = function()
						S().toastPos = nil; S().toastListPos = nil; S().toastScale = 100
						Hooked.Toast:ApplyLayout()
					end },
				}},
		}},
}

-- ── page build ──────────────────────────────────────────────────
Hooked:RegisterTool{
	id = "settings", title = "Settings", sub = "core + per-tool configuration",
	icon = "Interface\\Icons\\INV_Misc_Gear_01", accent = "bronze",
	order = 999, section = "system",
	CreatePage = function(parent)
		local p = CreateFrame("Frame", nil, parent)

		-- search box mounted in the shell header while this page is active
		local search = W:SearchBox(UIParent, 190, Hooked:S("search_ph"),
			function() if p.refresh then p:refresh() end end)
		search:SetFrameStrata("FULLSCREEN_DIALOG")
		search:Hide()
		p.headerExtra = search

		-- left category nav
		local snav = CreateFrame("Frame", nil, p)
		snav:SetPoint("TOPLEFT", 0, 0); snav:SetPoint("BOTTOMLEFT", 0, 0); snav:SetWidth(SNAV_W)
		local dv = p:CreateTexture(nil, "ARTWORK")
		dv:SetWidth(1); dv:SetPoint("TOPLEFT", SNAV_W, 0); dv:SetPoint("BOTTOMLEFT", SNAV_W, 0)
		dv:SetTexture(WHITE8); dv:SetVertexColor(T:C(C.hairline))

		-- scrollable content
		local sf = CreateFrame("ScrollFrame", nil, p)
		sf:SetPoint("TOPLEFT", SNAV_W + 1, -6); sf:SetPoint("BOTTOMRIGHT", -8, 4)
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(_, d)
			local v = sf:GetVerticalScroll() - d * 40
			local max = sf:GetVerticalScrollRange()
			sf:SetVerticalScroll(math.max(0, math.min(max or 0, v)))
		end)

		local cats, catBtns, secHeads = {}, {}, {}
		local stale = {}
		local curCat, query = nil, ""

		local function killStale(detach)
			for _, c in ipairs(stale) do
				c:Hide()
				if detach then c:SetParent(nil) end
			end
			if detach then wipe(stale) end
		end

		local function catRows(cat)
			-- expand generated rows (tool toggles)
			local out = {}
			for _, r in ipairs(cat.rows) do
				if r._tools then
					for _, tool in ipairs(Hooked:ToolsOrderedAll()) do
						if tool.id ~= "home" and tool.id ~= "settings" then
							local t = tool
							out[#out + 1] = { t = "toggle", label = t.title,
								desc = t.sub or "", keywords = "enable disable module",
								get = function() return Hooked:ToolEnabled(t.id) end,
								set = function(v)
									Hooked2DB.tools[t.id] = Hooked2DB.tools[t.id] or {}
									Hooked2DB.tools[t.id].enabled = v
									Hooked.Shell:RebuildNav()
									Hooked:Fire("TOOLS_CHANGED")
								end }
						end
					end
				elseif r.t == "custom" and r.build then
					out[#out + 1] = r   -- custom rows render but don't match search
				else
					out[#out + 1] = r
				end
			end
			return out
		end

		local function catMatches(cat)
			if query == "" then return -1 end   -- no filtering
			local n = 0
			for _, r in ipairs(catRows(cat)) do
				if W:RowMatches(r, query) then n = n + 1 end
			end
			return n
		end

		local function showCat(cat)
			killStale(true)
			curCat = cat
			local child = CreateFrame("Frame", nil, sf)
			stale[#stale + 1] = child
			local cw = sf:GetWidth()
			child:SetSize((cw and cw > 0) and cw - 26 or 560, 10)
			sf:SetScrollChild(child)
			sf:SetVerticalScroll(0)

			local y = 0
			local shown = 0
			for _, r in ipairs(catRows(cat)) do
				local match = W:RowMatches(r, query)
				local isHeader = r.t == "header"
				-- while searching: only matching non-header rows render
				if query == "" or (match and not isHeader) then
					local row, h
					if r.t == "custom" and r.build then
						row = CreateFrame("Frame", nil, child)
						row:SetPoint("TOPLEFT", 0, y); row:SetPoint("RIGHT")
						h = r.build(row) or 30
						row:SetHeight(h)
					else
						row, h = W:SettingRow(child, r)
						row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, y)
						row:SetPoint("RIGHT", child, "RIGHT", 0, 0)
					end
					if r.match then r.match:SetShown(query ~= "" and match) end
					y = y - h
					shown = shown + 1
				end
			end
			if shown == 0 and query ~= "" then
				local e = T:FS(child, 10, C.dim); e:SetPoint("TOPLEFT", 4, -20)
				e:SetText("no options match \"" .. query .. "\"")
				y = -60
			end
			child:SetHeight(math.max(-y + 20, sf:GetHeight() or 10))
			for k, b in pairs(catBtns) do
				b:SetOn(k == cat.key)
			end
		end

		local function buildNav()
			for _, b in pairs(catBtns) do b:Hide() end
			for _, h in ipairs(secHeads) do h:Hide() end
			local y, lastSec = -8, nil
			local visibleCats = {}
			local firstMatch = nil
			for _, cat in ipairs(cats) do
				local n = catMatches(cat)
				if query == "" or n > 0 then
					visibleCats[#visibleCats + 1] = { cat = cat, n = n }
					if not firstMatch and n and n > 0 then firstMatch = cat end
				end
			end
			local headN = 0
			for _, vc in ipairs(visibleCats) do
				local cat = vc.cat
				if cat.section ~= lastSec then
					lastSec = cat.section
					headN = headN + 1
					local h = secHeads[headN] or (function()
						local f = T:FS(snav, 8, C.dim); secHeads[headN] = f; return f
					end)()
					h:SetPoint("TOPLEFT", 18, y); h:SetText(cat.section); h:Show()
					y = y - 15
				end
				local b = catBtns[cat.key]
				if not b then
					b = W:Button(snav, SNAV_W - 20, 26, "")
					b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 32, 0); b.label:SetJustifyH("LEFT")
					b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(14, 14); b.ic:SetPoint("LEFT", 10, 0)
					b.n = T:FS(b, 8, C.dim); b.n:SetPoint("RIGHT", -8, 0)
					local cc = cat
					b:SetScript("OnClick", function() showCat(cc) end)
					catBtns[cat.key] = b
				end
				b.ic:SetTexture(cat.icon or "Interface\\Icons\\INV_Misc_Note_01")
				b.label:SetText(cat.title)
				b.n:SetText(vc.n and vc.n > 0 and tostring(vc.n) or "")
				b:ClearAllPoints(); b:SetPoint("TOPLEFT", 10, y); b:Show()
				y = y - 28
			end
			-- pick a category to show
			local sel = curCat
			if query ~= "" then sel = firstMatch or curCat end
			if not sel or (query ~= "" and catMatches(sel) == 0) then
				sel = firstMatch or visibleCats[1] and visibleCats[1].cat
			end
			if sel then showCat(sel) else killStale(true) end
		end

		-- collect categories: core + one per tool with declarative options
		local function collectCats()
			wipe(cats)
			for _, c in ipairs(CORE_CATS) do cats[#cats + 1] = c end
			for _, t in ipairs(Hooked:ToolsOrderedAll()) do
				if t.options and (t.options.rows or t.options.build)
					and not t.options.merged then
					cats[#cats + 1] = {
						section = "TOOLS", key = "tool:" .. t.id,
						title = t.options.title or t.title,
						icon = t.icon,
						rows = t.options.rows or {
							{ t = "custom", build = function(row)
								return t.options.build(row) or 30 end },
						},
					}
				end
			end
		end

		p:SetScript("OnShow", function()
			search.eb:SetText("")
		end)
		p:SetScript("OnHide", function()
			query = ""; killStale(false)
		end)

		p.refresh = function()
			local q = search.eb:GetText() or ""
			query = q:lower():gsub("^%s+", ""):gsub("%s+$", "")
			collectCats()
			buildNav()
			Hooked.Shell:SetFooter(Hooked:S("settings_saved"))
			Hooked.Shell:SetFooterRight("profile: |cffe8c07aaccount-wide|r")
		end
		return p
	end,
}
