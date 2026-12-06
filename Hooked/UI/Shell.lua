--[[ Hooked 2.0 - UI/Shell.lua
     Shell v2: 960x620 window. 172px sidebar (brand + sectioned nav +
     version strip) next to the host (header: title/sub + page extras +
     scale + close; hairline; page host; status footer).

     Tool contract (Docs/PLUGIN.md):
       AG:RegisterTool{ id, title, sub, icon, accent, order, section,
                         CreatePage(parent) -> frame }
       section: "core" | "tools" | "system"  (settings lives under system)
     Pages build lazily on first select; page.refresh() runs on select.
     Footer via Shell:SetFooter/SetFooterRight. A page may mount a header
     widget via Shell:SetHeaderExtra(frame).
]]

local Shell = Hooked:Register("Shell")
Shell.deps = { "DB", "Events", "Theme", "Widgets" }
local T = Hooked.Theme; local C = T.colors; local W = Hooked.Widgets

local FRAME_W, FRAME_H, RAIL_W = 960, 620, 172
local RAIL_MIN = 48        -- icon-only rail width
local HDR_H, FTR_H = 52, 38
local WHITE8 = "Interface\\Buttons\\WHITE8x8"
local SHELL_ICON = Hooked.ICON
local MAX_NAV = 12  -- tools beyond this collapse under "More…"

local frame, sub, hdrTitle, hdrSub, footerL, footerR, hdrExtra
local nav = {}          -- toolID -> button
local active = nil
local deferredOpen, deferredSelect = false, nil
local railCollapsed = false
local secPool, secN = {}, 0   -- pooled section labels (hidden when collapsed)

-- ── nav ─────────────────────────────────────────────────────────
local function paintNav()
	for id, b in pairs(nav) do
		local on = id == active
		local tool = Hooked.tools[id]
		local acc = tool and T:Accent(tool.accent) or C.bronze
		b.stripe:SetShown(on)
		b.stripe:SetVertexColor(T:C(acc))
		b.bgT:SetShown(on)
		b.bgT:SetVertexColor(T:C(acc, 0.10))
		b.label:SetTextColor(T:C(on and acc or C.mut))
		if b.ic then b.ic:SetDesaturated(not on); b.ic:SetAlpha(on and 1 or 0.6) end
	end
end

function Shell:Select(id)
	local tool = Hooked.tools[id]
	if not tool or tool.hidden then return end
	-- page build may create protected children (secure buttons ->
	-- SetAttribute): not allowed in combat; replay the select after regen.
	if not tool.page and InCombatLockdown() then deferredSelect = id; return end
	active = id
	if Hooked2DB.settings.rememberTab ~= false then
		Hooked2DB.settings.lastTab = id
	end
	if not tool.page and tool.CreatePage then
		tool.page = tool.CreatePage(sub)
		tool.page:SetAllPoints(sub)
	end
	for k, t in pairs(Hooked.tools) do
		if t.page then t.page:SetShown(k == id) end
	end
	if hdrTitle then
		hdrTitle:SetText(tool.title)
		hdrTitle:SetTextColor(T:C(T:Accent(tool.accent)))
		hdrSub:SetText(tool.sub or "")
	end
	-- header extra: only the active page's widget stays mounted
	if hdrExtra then
		for _, c in ipairs({ hdrExtra:GetChildren() }) do c:Hide() end
	end
	if tool.page and tool.page.headerExtra then
		tool.page.headerExtra:SetParent(hdrExtra)
		tool.page.headerExtra:ClearAllPoints()
		tool.page.headerExtra:SetPoint("RIGHT", hdrExtra, "RIGHT", 0, 0)
		tool.page.headerExtra:Show()
	end
	paintNav()
	footerL:SetText("")
	footerR:SetText("")
	if tool.page and tool.page.refresh then tool.page:refresh() end
end

local function makeNav(tool, rail)
	local rw = railCollapsed and RAIL_MIN or RAIL_W
	local b = CreateFrame("Button", nil, rail)
	b:SetSize(rw - 16, 30)
	b.bgT = b:CreateTexture(nil, "BACKGROUND"); b.bgT:SetAllPoints()
	b.bgT:SetTexture(WHITE8); b.bgT:SetVertexColor(1, 1, 1, 0); b.bgT:Hide()
	b.stripe = b:CreateTexture(nil, "ARTWORK"); b.stripe:SetSize(2, 18)
	b.stripe:SetPoint("LEFT", 0, 0); b.stripe:SetTexture(WHITE8); b.stripe:Hide()
	b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(16, 16)
	if railCollapsed then b.ic:SetPoint("CENTER") else b.ic:SetPoint("LEFT", 10, 0) end
	b.ic:SetTexture(tool.icon or SHELL_ICON); b.ic:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	b.label = T:FS(b, 11, C.mut); b.label:SetPoint("LEFT", 34, 0); b.label:SetText(tool.title)
	b.label:SetShown(not railCollapsed)
	b.badge = T:FS(b, 8, C.good); b.badge:SetPoint("RIGHT", -8, 0)
	b.badge:SetShown(not railCollapsed)
	if tool.badge then b.badge:SetText(tool.badge()) end
	b:SetScript("OnEnter", function()
		if active ~= tool.id then b.bgT:SetShown(true); b.bgT:SetVertexColor(T:C(C.bronze, 0.05)) end
	end)
	b:SetScript("OnLeave", function()
		if active ~= tool.id then b.bgT:Hide() end
	end)
	b:SetScript("OnClick", function() Shell:Select(tool.id) end)
	nav[tool.id] = b
	return b
end

local function secLabel(rail, y, text)
	secN = secN + 1
	local h = secPool[secN]
	if not h then h = T:FS(rail, 8, C.dim); secPool[secN] = h end
	h:ClearAllPoints(); h:SetPoint("TOPLEFT", 14, y)
	h:SetText(text:upper()); h:SetShown(not railCollapsed)
	return y - 14
end

-- collapsed rail: icon-only nav, no labels/section text
local function applyRail()
	if not frame then return end
	local rw = railCollapsed and RAIL_MIN or RAIL_W
	frame.rail:SetWidth(rw)
	frame.railDiv:ClearAllPoints()
	frame.railDiv:SetPoint("TOPLEFT", rw + 1, -1)
	frame.railDiv:SetPoint("BOTTOMLEFT", rw + 1, 1)
	frame.host:ClearAllPoints()
	frame.host:SetPoint("TOPLEFT", rw + 1, -1)
	frame.host:SetPoint("BOTTOMRIGHT", -1, 1)
	for _, fs in ipairs(frame._railText) do fs:SetShown(not railCollapsed) end
	for _, fs in ipairs(secPool) do fs:SetShown(not railCollapsed) end
	for _, b in pairs(nav) do
		b:SetWidth(rw - 16)
		b.ic:ClearAllPoints()
		if railCollapsed then b.ic:SetPoint("CENTER") else b.ic:SetPoint("LEFT", 10, 0) end
		b.label:SetShown(not railCollapsed); b.badge:SetShown(not railCollapsed)
	end
	local mb = frame._moreBtn
	if mb then
		mb:SetWidth(rw - 16)
		mb.ic:ClearAllPoints()
		if railCollapsed then mb.ic:SetPoint("CENTER") else mb.ic:SetPoint("LEFT", 10, 0) end
		mb.label:SetShown(not railCollapsed)
	end
	local cb = frame._colBtn
	if cb then
		cb:ClearAllPoints()
		if railCollapsed then
			cb:SetPoint("BOTTOM", 0, 34); cb.label:SetText("»")
		else
			cb:SetPoint("BOTTOMRIGHT", -10, 34); cb.label:SetText("«")
		end
	end
	footerL:SetWidth(FRAME_W - rw - 300)
end

-- overflow popup for collapsed tools
local morePop
local function showMore(anchor, tools)
	if not morePop then
		morePop = W:Panel(UIParent, 160, 10, nil, "panel")
		morePop:SetFrameStrata("FULLSCREEN_DIALOG")
		morePop.rows = {}
	end
	local y = -6
	for i, tool in ipairs(tools) do
		local r = morePop.rows[i]
		if not r then
			r = CreateFrame("Button", nil, morePop)
			r:SetHeight(24)
			r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
			r.bg:SetTexture(WHITE8); r.bg:SetVertexColor(T:C(C.bronze, 0.10)); r.bg:Hide()
			r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(14, 14); r.ic:SetPoint("LEFT", 8, 0)
			r.fs = T:FS(r, 10, C.mut); r.fs:SetPoint("LEFT", 28, 0)
			r:SetScript("OnEnter", function(self) self.bg:Show() end)
			r:SetScript("OnLeave", function(self) self.bg:Hide() end)
			morePop.rows[i] = r
		end
		r.ic:SetTexture(tool.icon or SHELL_ICON)
		r.fs:SetText(tool.title)
		r:ClearAllPoints(); r:SetPoint("TOPLEFT", 4, y); r:SetPoint("TOPRIGHT", -4, y)
		local id = tool.id
		r:SetScript("OnClick", function() morePop:Hide(); Shell:Select(id) end)
		r:Show()
		y = y - 24
	end
	for i = #tools + 1, #morePop.rows do morePop.rows[i]:Hide() end
	morePop:SetHeight(12 + #tools * 24)
	morePop:ClearAllPoints()
	morePop:SetPoint("LEFT", anchor, "RIGHT", 6, 0)
	morePop:Show()
end

function Shell:RebuildNav()
	if not frame then return end
	secN = 0
	for id, b in pairs(nav) do
		if not Hooked:ToolEnabled(id) then b:Hide() end
	end
	local rail = frame.rail
	local y = -64

	local core = Hooked:ToolsOrdered("core")
	if #core > 0 then y = secLabel(rail, y, "Core") end
	for _, tool in ipairs(core) do
		local b = nav[tool.id] or makeNav(tool, rail)
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8, y); b:Show()
		y = y - 30
	end

	local tools = Hooked:ToolsOrdered("tools")
	if #tools > 0 then y = secLabel(rail, y - 8, "Tools") end
	local shown = math.min(#tools, MAX_NAV)
	for i = 1, shown do
		local tool = tools[i]
		local b = nav[tool.id] or makeNav(tool, rail)
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8, y); b:Show()
		y = y - 30
	end
	if frame._moreBtn then frame._moreBtn:Hide() end
	if #tools > shown then
		local extra = {}
		for i = shown + 1, #tools do extra[#extra + 1] = tools[i] end
		local mb = frame._moreBtn
		if not mb then
			mb = CreateFrame("Button", nil, rail)
			mb.bgT = mb:CreateTexture(nil, "BACKGROUND"); mb.bgT:SetAllPoints()
			mb.bgT:SetTexture(WHITE8); mb.bgT:Hide()
			mb.label = T:FS(mb, 11, C.mut); mb.label:SetPoint("LEFT", 34, 0)
			mb.ic = mb:CreateTexture(nil, "ARTWORK"); mb.ic:SetSize(16, 16)
			mb.ic:SetTexture("Interface\\Icons\\INV_Misc_Dice_02")
			mb:SetScript("OnEnter", function() mb.bgT:SetShown(true); mb.bgT:SetVertexColor(T:C(C.bronze, 0.05)) end)
			mb:SetScript("OnLeave", function() mb.bgT:Hide() end)
			frame._moreBtn = mb
		end
		mb.label:SetText(format("%d more", #extra))
		mb:SetWidth((railCollapsed and RAIL_MIN or RAIL_W) - 16)
		mb.ic:ClearAllPoints()
		if railCollapsed then mb.ic:SetPoint("CENTER") else mb.ic:SetPoint("LEFT", 10, 0) end
		mb.label:SetShown(not railCollapsed)
		mb:ClearAllPoints(); mb:SetPoint("TOPLEFT", 8, y); mb:Show()
		mb:SetScript("OnClick", function() showMore(mb, extra) end)
		y = y - 30
	end

	y = secLabel(rail, y - 8, "System")
	for _, tool in ipairs(Hooked:ToolsOrdered("system")) do
		local b = nav[tool.id] or makeNav(tool, rail)
		b:ClearAllPoints(); b:SetPoint("TOPLEFT", 8, y); b:Show()
		y = y - 30
	end
	for i = secN + 1, #secPool do secPool[i]:Hide() end

	if active and not Hooked:ToolEnabled(active) then
		local first = Hooked:ToolsOrdered()[1]
		if first then self:Select(first.id) end
	end
	paintNav()
end

-- footer API for pages
function Shell:SetFooter(text)      if footerL then footerL:SetText(text or "") end end
function Shell:SetFooterRight(text) if footerR then footerR:SetText(text or "") end end

-- ── frame build ─────────────────────────────────────────────────
function Shell:Build()
	if frame then return frame end

	frame = W:Panel(UIParent, FRAME_W, FRAME_H, "HookedShell", "panel")
	frame:SetPoint("CENTER")
	frame:SetScale((Hooked2DB.settings.scale or 120) / 100)
	frame:SetMovable(true); frame:EnableMouse(true); frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
	frame:SetFrameStrata("FULLSCREEN_DIALOG"); frame:SetToplevel(true); frame:SetClampedToScreen(true)
	table.insert(UISpecialFrames, "HookedShell")
	frame:Hide()
	frame:SetScript("OnShow", function()
		if SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
	end)
	frame:SetScript("OnHide", function()
		if SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
		if Hooked2CharDB then Hooked2CharDB.shellShown = false end
		if morePop then morePop:Hide() end
	end)

	-- rail
	local rail = CreateFrame("Frame", nil, frame, "BackdropTemplate")
	rail:SetPoint("TOPLEFT", 1, -1); rail:SetPoint("BOTTOMLEFT", 1, 1); rail:SetWidth(RAIL_W)
	rail:SetBackdrop({ bgFile = WHITE8 })
	rail:SetBackdropColor(0.039, 0.031, 0.024, 1)
	frame.rail = rail
	local dv = frame:CreateTexture(nil, "ARTWORK")
	dv:SetWidth(1); dv:SetPoint("TOPLEFT", RAIL_W + 1, -1); dv:SetPoint("BOTTOMLEFT", RAIL_W + 1, 1)
	dv:SetTexture(WHITE8); dv:SetVertexColor(T:C(C.hairline))
	frame.railDiv = dv

	-- brand: emblem + HOOKED! + tagline
	local emb = CreateFrame("Frame", nil, rail, "BackdropTemplate")
	emb:SetSize(30, 30); emb:SetPoint("TOPLEFT", 12, -14)
	emb:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	emb:SetBackdropColor(T:C(C.slot)); emb:SetBackdropBorderColor(T:C(C.bronze))
	local ei = emb:CreateTexture(nil, "ARTWORK"); ei:SetAllPoints()
	ei:SetTexture(SHELL_ICON); ei:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local rtitle = T:FS(rail, 11, C.gold); rtitle:SetPoint("LEFT", emb, "RIGHT", 8, 6)
	rtitle:SetText("HOOKED!")
	local rtitle2 = T:FS(rail, 11, C.gold); rtitle2:SetPoint("TOPLEFT", rtitle, "BOTTOMLEFT", 0, -1)
	rtitle2:SetText("2.0")
	local rsub = T:FS(rail, 7, C.bronzeDim); rsub:SetPoint("TOPLEFT", rtitle2, "BOTTOMLEFT", 0, -2)
	rsub:SetText(Hooked:S("tagline"):upper())

	-- rail footer: version + status
	local rfl = rail:CreateTexture(nil, "ARTWORK")
	rfl:SetHeight(1); rfl:SetPoint("BOTTOMLEFT", 0, 30); rfl:SetPoint("BOTTOMRIGHT", 0, 30)
	rfl:SetTexture(WHITE8); rfl:SetVertexColor(T:C(C.hairline))
	local ver = T:FS(rail, 8, C.lock); ver:SetPoint("BOTTOMLEFT", 14, 11)
	ver:SetText("v" .. Hooked.version)
	local st = T:FS(rail, 8, C.good); st:SetPoint("BOTTOMRIGHT", -14, 11)
	st:SetText("● ok")
	frame._railText = { rtitle, rtitle2, rsub, ver, st }

	-- rail collapse toggle: « full / » icons only
	local cb = W:Button(rail, 22, 16, "«", "ghost")
	cb:SetPoint("BOTTOMRIGHT", -10, 34)
	cb:SetScript("OnClick", function() Shell:SetRailCollapsed(not railCollapsed) end)
	cb:SetScript("OnEnter", function()
		GameTooltip:SetOwner(cb, "ANCHOR_RIGHT")
		GameTooltip:AddLine(railCollapsed and "expand sidebar" or "icons only", 1, 1, 1)
		GameTooltip:Show()
	end)
	cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame._colBtn = cb

	-- host: header + hline + sub + footer
	local host = CreateFrame("Frame", nil, frame)
	host:SetPoint("TOPLEFT", RAIL_W + 1, -1); host:SetPoint("BOTTOMRIGHT", -1, 1)
	frame.host = host

	hdrTitle = T:FS(host, 15, C.gold); hdrTitle:SetPoint("TOPLEFT", 20, -14)
	hdrSub = T:FS(host, 9, C.bronzeDim); hdrSub:SetPoint("TOPLEFT", hdrTitle, "BOTTOMLEFT", 0, -2)

	local close = W:Button(host, 26, 26, "x"); close:SetPoint("TOPRIGHT", -14, -13)
	close:SetScript("OnClick", function() Shell:Toggle(false) end)

	-- reset-position handle (✥): recenters the shell
	local mv = W:Button(host, 26, 26, "+", "ghost"); mv:SetPoint("RIGHT", close, "LEFT", -6, 0)
	mv:SetScript("OnClick", function()
		frame:ClearAllPoints(); frame:SetPoint("CENTER")
	end)
	mv:SetScript("OnEnter", function()
		mv:SetBackdropBorderColor(T:C(C.bronze))
		GameTooltip:SetOwner(mv, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Recenter window", 1, 1, 1); GameTooltip:Show()
	end)
	mv:SetScript("OnLeave", function() mv:SetBackdropBorderColor(T:C(C.line)); GameTooltip:Hide() end)

	-- scale slider (compact custom: track + fill + thumb)
	local slW = 84
	local sl = CreateFrame("Frame", nil, host); sl:SetSize(slW + 44, 16)
	sl:SetPoint("RIGHT", mv, "LEFT", -12, 0)
	sl:EnableMouse(true)
	local slPct = T:FS(sl, 9, C.mut); slPct:SetPoint("RIGHT", 0, 0); slPct:SetWidth(30); slPct:SetJustifyH("RIGHT")
	local tr = CreateFrame("Frame", nil, sl); tr:SetPoint("LEFT", 0, 0); tr:SetPoint("RIGHT", slPct, "LEFT", -8, 0)
	tr:SetHeight(10); tr:EnableMouse(true)
	local trLine = tr:CreateTexture(nil, "BACKGROUND")
	trLine:SetPoint("LEFT"); trLine:SetPoint("RIGHT"); trLine:SetHeight(3)
	trLine:SetTexture(WHITE8); trLine:SetVertexColor(T:C(C.lineDim))
	local trFill = tr:CreateTexture(nil, "ARTWORK")
	trFill:SetPoint("LEFT"); trFill:SetHeight(3)
	trFill:SetTexture(WHITE8); trFill:SetVertexColor(T:C(C.bronzeDim))
	local th = CreateFrame("Button", nil, tr); th:SetSize(9, 9)
	th.tex = th:CreateTexture(nil, "OVERLAY"); th.tex:SetAllPoints(); th.tex:SetTexture(WHITE8)
	th.tex:SetVertexColor(T:C(C.bronze))
	local MINV, MAXV = 80, 150
	local lastV
	local function applyScale(v)
		v = math.max(MINV, math.min(MAXV, math.floor(v + 0.5)))
		if v == lastV then return end
		lastV = v
		Hooked2DB.settings.scale = v
		frame:SetScale(v / 100)
		slPct:SetText(v .. "%")
		local w = tr:GetWidth() or 1
		local frac = (v - MINV) / (MAXV - MINV)
		trFill:SetWidth(math.max(1, frac * w))
		th:ClearAllPoints(); th:SetPoint("CENTER", tr, "LEFT", frac * w, 0)
	end
	local function fromCursor()
		local w = tr:GetWidth()
		if not w or w <= 0 then return end
		local x = GetCursorPosition() / tr:GetEffectiveScale() - tr:GetLeft()
		applyScale(MINV + (MAXV - MINV) * math.max(0, math.min(1, x / w)))
	end
	tr:SetScript("OnMouseDown", function() tr._drag = true; fromCursor() end)
	th:SetScript("OnMouseDown", function() tr._drag = true end)
	tr:SetScript("OnUpdate", function()
		if not tr._drag then return end
		if not IsMouseButtonDown() then tr._drag = false; return end
		fromCursor()
	end)
	sl._lbl = T:FS(sl, 9, C.mut); sl._lbl:SetPoint("RIGHT", tr, "LEFT", -6, 0); sl._lbl:SetText("scale")
	applyScale(Hooked2DB.settings.scale or 120)

	-- page-header extra mount (pages like Settings mount widgets here)
	hdrExtra = CreateFrame("Frame", nil, host)
	hdrExtra:SetPoint("RIGHT", sl, "LEFT", -14, 0); hdrExtra:SetSize(240, 26)

	local hd = host:CreateTexture(nil, "ARTWORK")
	hd:SetHeight(1); hd:SetPoint("TOPLEFT", 20, -HDR_H + 4); hd:SetPoint("RIGHT", -20, 0)
	hd:SetTexture(WHITE8); hd:SetVertexColor(T:C(C.hairline))

	sub = CreateFrame("Frame", nil, host)
	sub:SetPoint("TOPLEFT", 0, -HDR_H); sub:SetPoint("BOTTOMRIGHT", 0, FTR_H)
	frame.sub = sub

	local fl = host:CreateTexture(nil, "ARTWORK")
	fl:SetHeight(1); fl:SetPoint("BOTTOMLEFT", 0, FTR_H); fl:SetPoint("BOTTOMRIGHT", 0, FTR_H)
	fl:SetTexture(WHITE8); fl:SetVertexColor(T:C(C.hairline))
	footerL = T:FS(host, 10, C.mut); footerL:SetPoint("BOTTOMLEFT", 20, 12)
	footerL:SetWidth(FRAME_W - RAIL_W - 300); footerL:SetJustifyH("LEFT")
	footerR = T:FS(host, 9, C.mut); footerR:SetPoint("BOTTOMRIGHT", -20, 12)
	footerR:SetJustifyH("RIGHT")

	railCollapsed = Hooked2DB.settings.railCollapsed == true
	self:RebuildNav()
	applyRail()
	return frame
end

-- public API
function Shell:SetRailCollapsed(v)
	railCollapsed = v and true or false
	Hooked2DB.settings.railCollapsed = railCollapsed
	applyRail()
end
function Shell:IsRailCollapsed() return railCollapsed end

function Shell:Rebuild()   -- theme switch: destroy + rebuild
	local was = frame and frame:IsShown()
	local cur = active
	if frame then frame:Hide() end
	frame, sub, hdrTitle, hdrSub, footerL, footerR, hdrExtra = nil, nil, nil, nil, nil, nil, nil
	for _, t in pairs(Hooked.tools) do t.page = nil end
	nav = {}
	active = nil
	if was then self:Toggle(true); if cur and Hooked.tools[cur] then self:Select(cur) end end
end

function Shell:Toggle(show)
	if not Hooked2DB then return end              -- settings merged at Boot
	if InCombatLockdown() and not frame then deferredOpen = true; return end
	self:Build()
	local want = (show == nil) and not frame:IsShown() or show
	frame:SetShown(want)
	if Hooked2CharDB then Hooked2CharDB.shellShown = want and true or false end
	if want then
		local id = active
		if not id or not Hooked.tools[id] or Hooked.tools[id].hidden
			or not Hooked:ToolEnabled(id) then
			id = Hooked2DB.settings.lastTab
			if not id or not Hooked.tools[id] or Hooked.tools[id].hidden
				or not Hooked:ToolEnabled(id) then
				local first = Hooked:ToolsOrdered()[1]
				id = first and first.id or nil
			end
		end
		if id then self:Select(id) end
	end
end

function Shell:Open(id)   -- open the shell straight onto a tool page
	self:Toggle(true)
	if id and Hooked.tools[id] then self:Select(id) end
end

-- late tool registrations (plugins may load after the shell exists)
Hooked:On("TOOL_REGISTERED", function() Shell:RebuildNav() end)

local ev = Hooked:Get("Events")
ev:OnGameEvent("PLAYER_REGEN_ENABLED", function()
	if deferredOpen then deferredOpen = false; Shell:Toggle(true) end
	if deferredSelect then
		local id = deferredSelect; deferredSelect = nil
		Shell:Select(id)
	end
end)
ev:OnGameEvent("PLAYER_ENTERING_WORLD", function()
	-- defer one tick: Boot() on its own frame may fire after this handler,
	-- and DB:OnInit is what creates Hooked2CharDB.
	C_Timer.After(0, function()
		if Hooked2CharDB and Hooked2CharDB.shellShown then Shell:Toggle(true) end
	end)
end)
