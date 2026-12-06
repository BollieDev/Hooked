--[[ Hooked 2.0 - UI/Widgets.lua
     Widget kit v2: modern dark surfaces, pill toggles, segmented
     controls, search boxes, declarative SettingRow for options pages.

     SettingRow(parent, def) renders one option row:
       label + desc left, typed control right.
       def = { t="toggle"|"segment"|"dropdown"|"slider"|"input"|
                 "buttons"|"swatches"|"custom", label, desc, keywords,
               get, set, items, min, max, fmt, w, buttons, build }
     Returns row frame + pixel height.
]]

local W = Hooked:Register("Widgets")
W.deps = { "Theme" }
local T = Hooked.Theme
local C = Hooked.Theme.colors

local WHITE8 = "Interface\\Buttons\\WHITE8x8"
W.WHITE8 = WHITE8

-- ── surfaces ────────────────────────────────────────────────────

-- Dark surface + 1px edge. kind: "panel"|"panel2"|"slot"
function W:Panel(parent, w, h, name, kind)
	local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
	f:SetSize(w, h)
	f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	f:SetBackdropColor(T:C(kind == "slot" and C.slot or kind == "panel" and C.panel or C.panel2))
	f:SetBackdropBorderColor(T:C(C.line))
	return f
end

-- thin separator line (position at call site)
function W:Sep(parent, alpha)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetTexture(WHITE8); t:SetHeight(1); t:SetVertexColor(T:C(C.hairline, alpha or 1))
	return t
end

-- ── buttons ─────────────────────────────────────────────────────

-- Button: dark, bronze edge, hover glow. variant "ghost" = muted.
function W:Button(parent, w, h, text, variant)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w, h)
	b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	local ghost = variant == "ghost"
	b:SetBackdropColor(T:C(C.panel2))
	b:SetBackdropBorderColor(T:C(ghost and C.line or C.bronzeDim))
	b.label = T:FS(b, 10, ghost and C.mut or C.bronze)
	b.label:SetPoint("CENTER")
	b.label:SetText(text)
	b:SetScript("OnEnter", function()
		b:SetBackdropBorderColor(T:C(C.bronze))
		b.label:SetTextColor(T:C(ghost and C.txt or C.bronzeHi))
	end)
	b:SetScript("OnLeave", function()
		b:SetBackdropBorderColor(T:C(b._on and C.bronzeDim or (ghost and C.line or C.bronzeDim)))
		b.label:SetTextColor(T:C(b._on and C.bronze or (ghost and C.mut or C.bronze)))
	end)
	-- active pill state
	function b:SetOn(on)
		b._on = on and true or false
		b:SetBackdropBorderColor(T:C(on and C.bronzeDim or C.line))
		b:SetBackdropColor(T:C(on and C.slot or C.panel2))
		b.label:SetTextColor(T:C(on and C.bronze or C.mut))
	end
	return b
end

-- Pill switch (34x18): knob slides right when on. get()/set(v), s:Refresh().
function W:Toggle(parent, get, set)
	local s = CreateFrame("Button", nil, parent, "BackdropTemplate")
	s:SetSize(34, 18)
	s:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	s.knob = s:CreateTexture(nil, "OVERLAY")
	s.knob:SetSize(12, 12); s.knob:SetTexture(WHITE8)
	function s:Apply(on)
		self._on = on and true or false
		self.knob:ClearAllPoints()
		self.knob:SetPoint("LEFT", self._on and 19 or 3, 0)
		self.knob:SetVertexColor(T:C(self._on and C.bronze or C.mut))
		self:SetBackdropColor(T:C(self._on and C.slot or C.panel2))
		self:SetBackdropBorderColor(T:C(self._on and C.bronzeDim or C.line))
	end
	s:SetScript("OnClick", function()
		local v = not s._on
		s:Apply(v)
		if set then set(v) end
	end)
	s:SetScript("OnEnter", function() s:SetBackdropBorderColor(T:C(C.bronze)) end)
	s:SetScript("OnLeave", function() s:SetBackdropBorderColor(T:C(s._on and C.bronzeDim or C.line)) end)
	function s:Refresh() self:Apply(get and get() or false) end
	s:Refresh()
	return s
end

-- old name kept for ported pages
W.Switch = W.Toggle

-- Segmented control. items = array of { id = ..., label = ... }.
-- get() -> current id; set(id) on click. seg.refresh() repaints.
function W:Segment(parent, items, get, set)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(22)
	f.cells = {}
	local x = 0
	for i, it in ipairs(items) do
		local c = CreateFrame("Button", nil, f, "BackdropTemplate")
		c:SetHeight(20)
		c:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
		c:SetBackdropColor(T:C(C.panel2))
		c:SetBackdropBorderColor(T:C(C.hairline))
		c.fs = T:FS(c, 9, C.mut); c.fs:SetPoint("CENTER"); c.fs:SetText(it.label)
		c:SetWidth(c.fs:GetStringWidth() + 22)
		c:SetPoint("LEFT", x - (i - 1), 0)   -- 1px shared borders
		x = x + c:GetWidth() - 1
		local id = it.id
		c:SetScript("OnClick", function() set(id); f:refresh() end)
		c:SetScript("OnEnter", function() if get() ~= id then c.fs:SetTextColor(T:C(C.txt)) end end)
		c:SetScript("OnLeave", function() c.fs:SetTextColor(T:C(get() == id and C.bronze or C.mut)) end)
		f.cells[i] = { btn = c, id = id }
	end
	f:SetWidth(x + 1)
	function f:refresh()
		local cur = get()
		for _, cell in ipairs(self.cells) do
			local on = cell.id == cur
			cell.btn:SetBackdropColor(T:C(on and C.slot or C.panel2))
			cell.btn.fs:SetTextColor(T:C(on and C.bronze or C.mut))
		end
	end
	f:refresh()
	return f
end

-- Checkbox in house style (ported pages use Check)
function W:Check(parent, label, initial, onClick)
	local b = CreateFrame("CheckButton", nil, parent, "BackdropTemplate")
	b:SetSize(14, 14)
	b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	b:SetBackdropColor(T:C(C.panel2))
	b:SetBackdropBorderColor(T:C(C.line))
	b.tick = b:CreateTexture(nil, "ARTWORK")
	b.tick:SetTexture(WHITE8); b.tick:SetSize(8, 8); b.tick:SetPoint("CENTER")
	b.tick:SetVertexColor(T:C(C.bronze))
	b.txt = T:FS(b, 11, C.txt); b.txt:SetPoint("LEFT", b, "RIGHT", 6, 0); b.txt:SetText(label)
	b:SetChecked(initial)
	b:SetScript("OnClick", function(self)
		self.tick:SetShown(self:GetChecked())
		onClick(self:GetChecked())
	end)
	b:SetScript("OnShow",  function(self) self.tick:SetShown(self:GetChecked()) end)
	b.tick:SetShown(initial)
	return b
end

-- Small filter pill (toggle button sized to its label)
function W:Pill(parent, text, on, warn)
	local b = self:Button(parent, 10, 18, text)
	b:SetScript("OnClick", function() b:Toggle() end)
	b:SetSize(14 + b.label:GetStringWidth(), 18)
	function b:Toggle() self:SetOn(not self._on) end
	b:SetOn(on)
	if warn then
		b:SetBackdropBorderColor(T:C(C.bad))
		b.label:SetTextColor(T:C(C.bad))
	end
	return b
end

-- Category chip (label inside a hairline box); color variants via .kind
function W:Chip(parent, text, kind)
	local f = self:Panel(parent, 10, 15)
	f:SetBackdropColor(T:C(C.panel2))
	f.txt = T:FS(f, 9, C.mut)
	f.txt:SetPoint("CENTER")
	f.txt:SetText(text)
	if kind == "in" then f.txt:SetTextColor(T:C(C.good)); f:SetBackdropBorderColor(0.165, 0.29, 0.165, 1)
	elseif kind == "gb" then f.txt:SetTextColor(T:C(C.enchant)); f:SetBackdropBorderColor(0.24, 0.18, 0.33, 1)
	elseif kind == "need" then f.txt:SetTextColor(T:C(C.bad)); f:SetBackdropBorderColor(0.35, 0.23, 0.20, 1)
	elseif kind == "out" then f.txt:SetTextColor(T:C(C.bronze))
	end
	f:SetSize(f.txt:GetStringWidth() + 14, 15)
	return f
end

-- Labeled slider: custom track + fill + thumb, caption left, value right.
function W:Slider(parent, w, min, max, caption, fmt, get, set)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, 30)
	f.label = T:FS(f, 10, C.mut); f.label:SetPoint("TOPLEFT", 0, 0); f.label:SetText(caption or "")
	f.val = T:FS(f, 10, C.txt); f.val:SetPoint("TOPRIGHT", 0, 0); f.val:SetJustifyH("RIGHT")

	local tr = CreateFrame("Frame", nil, f)
	tr:SetPoint("BOTTOMLEFT", 0, 6); tr:SetPoint("BOTTOMRIGHT", 0, 6); tr:SetHeight(8)
	tr:EnableMouse(true)
	local trLine = tr:CreateTexture(nil, "BACKGROUND")
	trLine:SetPoint("LEFT"); trLine:SetPoint("RIGHT"); trLine:SetHeight(3)
	trLine:SetTexture(WHITE8); trLine:SetVertexColor(T:C(C.lineDim))
	local fill = tr:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("LEFT"); fill:SetHeight(3)
	fill:SetTexture(WHITE8); fill:SetVertexColor(T:C(C.bronzeDim))
	local th = CreateFrame("Button", nil, tr); th:SetSize(10, 10)
	th.tex = th:CreateTexture(nil, "OVERLAY"); th.tex:SetAllPoints(); th.tex:SetTexture(WHITE8)
	th.tex:SetVertexColor(T:C(C.bronze))

	local lastV
	local function paint(v)
		f.val:SetText((fmt or "%d"):format(v))
		local w2 = tr:GetWidth() or 1
		local frac = (v - min) / math.max(1, max - min)
		fill:SetWidth(math.max(1, frac * w2))
		th:ClearAllPoints(); th:SetPoint("CENTER", tr, "LEFT", frac * w2, 0)
	end
	local function apply(v, silent)
		v = math.max(min, math.min(max, math.floor(v + 0.5)))
		if v == lastV then return end
		lastV = v
		paint(v)
		if not silent then set(v) end
	end
	local function fromCursor()
		local w2 = tr:GetWidth()
		if not w2 or w2 <= 0 then return end
		local x = GetCursorPosition() / tr:GetEffectiveScale() - tr:GetLeft()
		apply(min + (max - min) * math.max(0, math.min(1, x / w2)))
	end
	local function startDrag() tr._drag = true; fromCursor() end
	tr:SetScript("OnMouseDown", startDrag)
	th:SetScript("OnMouseDown", startDrag)
	tr:SetScript("OnUpdate", function()
		if not tr._drag then return end
		if not IsMouseButtonDown() then tr._drag = false; return end
		fromCursor()
	end)
	function f:SetValue(v) apply(v) end
	function f:GetValue() return lastV end
	lastV = math.max(min, math.min(max, get() or min))
	paint(lastV)
	f:SetScript("OnShow", function() lastV = nil; apply(get() or min, true) end)
	tr:SetScript("OnSizeChanged", function()
		local w2 = tr:GetWidth() or 1
		local frac = ((lastV or min) - min) / math.max(1, max - min)
		fill:SetWidth(math.max(1, frac * w2))
		th:ClearAllPoints(); th:SetPoint("CENTER", tr, "LEFT", frac * w2, 0)
	end)
	return f
end

-- Styled editbox with placeholder. box.onChanged(eb, userText) hook point.
function W:EditBox(parent, w, h, placeholder)
	local eb = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	eb:SetSize(w, h or 22)
	eb:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	eb:SetBackdropColor(T:C(C.panel2)); eb:SetBackdropBorderColor(T:C(C.line))
	eb:SetFontObject("GameFontHighlightSmall")
	eb:SetTextInsets(7, 7, 0, 0); eb:SetAutoFocus(false)
	eb.ph = T:FS(eb, 9, C.mut); eb.ph:SetPoint("LEFT", 7, 0)
	eb.ph:SetText(placeholder or "")
	eb:SetScript("OnTextChanged", function(self, user)
		local s = self:GetText()
		self.ph:SetShown(s == "")
		if not user then return end
		if self.onChanged then self:onChanged(s) end
	end)
	eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
	eb:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(T:C(C.bronzeDim)) end)
	eb:SetScript("OnEditFocusLost",   function(self) self:SetBackdropBorderColor(T:C(C.line)) end)
	return eb
end

-- Search box: icon + editbox. Returns frame; .eb is the EditBox.
function W:SearchBox(parent, w, placeholder, onChanged)
	local f = W:Panel(parent, w, 22)
	f:SetBackdropColor(T:C(C.panel2)); f:SetBackdropBorderColor(T:C(C.line))
	f.ic = T:FS(f, 10, C.mut); f.ic:SetPoint("LEFT", 7, 0); f.ic:SetText("?")
	local eb = W:EditBox(f, w - 24, 18, placeholder)
	eb:ClearAllPoints(); eb:SetPoint("LEFT", 22, 0); eb:SetPoint("RIGHT", -4, 0)
	eb:SetBackdrop(nil)
	eb.onChanged = function(_, s) if onChanged then onChanged(s) end end
	f.eb = eb
	return f
end

-- Compact dropdown. items = array of { id = ..., label = ... }.
-- get() -> current id; set(id) on select. Returns dd with .refresh().
function W:Dropdown(parent, w, items, get, set)
	local dd = CreateFrame("Button", nil, parent, "BackdropTemplate")
	dd:SetSize(w, 22)
	dd:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	dd:SetBackdropColor(T:C(C.panel2)); dd:SetBackdropBorderColor(T:C(C.line))
	dd.label = T:FS(dd, 10, C.txt); dd.label:SetPoint("LEFT", 8, 0); dd.label:SetJustifyH("LEFT")
	dd.arrow = T:FS(dd, 9, C.mut); dd.arrow:SetPoint("RIGHT", -8, 0); dd.arrow:SetText("v")

	local function hidePop()
		if dd.pop then dd.pop:Hide() end
		if dd.cover then dd.cover:Hide() end
	end

	local function showPop()
		if not dd.cover then
			dd.cover = CreateFrame("Button", nil, UIParent)
			dd.cover:SetAllPoints(UIParent)
			dd.cover:SetFrameStrata("TOOLTIP")
			dd.cover:SetScript("OnClick", hidePop)
		end
		if not dd.pop then
			dd.pop = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
			dd.pop:SetFrameStrata("TOOLTIP"); dd.pop:SetFrameLevel(10)
			dd.pop:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
			dd.pop.rows = {}
		end
		dd.pop:SetBackdropColor(T:C(C.panel)); dd.pop:SetBackdropBorderColor(T:C(C.line))
		local y = -4
		for i, it in ipairs(items) do
			local r = dd.pop.rows[i]
			if not r then
				r = CreateFrame("Button", nil, dd.pop)
				r:SetHeight(20)
				r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
				r.bg:SetTexture(WHITE8); r.bg:SetVertexColor(T:C(C.bronze, 0.12)); r.bg:Hide()
				r.fs = T:FS(r, 10, C.txt); r.fs:SetPoint("LEFT", 8, 0)
				r:SetScript("OnEnter", function(self) self.bg:Show() end)
				r:SetScript("OnLeave", function(self) self.bg:Hide() end)
				dd.pop.rows[i] = r
			end
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:SetPoint("TOPRIGHT", 0, y)
			r.fs:SetText(it.label)
			local id = it.id
			r:SetScript("OnClick", function()
				set(id); dd.label:SetText(it.label); hidePop()
			end)
			r:Show()
			y = y - 20
		end
		for i = #items + 1, #dd.pop.rows do dd.pop.rows[i]:Hide() end
		dd.pop:ClearAllPoints()
		dd.pop:SetPoint("TOPLEFT", dd, "BOTTOMLEFT", 0, -2)
		dd.pop:SetSize(w, 8 + #items * 20)
		dd.cover:Show(); dd.pop:Show()
	end

	dd:SetScript("OnClick", function()
		if dd.pop and dd.pop:IsShown() then hidePop() else showPop() end
	end)
	dd:SetScript("OnEnter", function() dd:SetBackdropBorderColor(T:C(C.bronzeDim)) end)
	dd:SetScript("OnLeave", function() dd:SetBackdropBorderColor(T:C(C.line)) end)
	dd.refresh = function()
		local id = get()
		for _, it in ipairs(items) do
			if it.id == id then dd.label:SetText(it.label); return end
		end
		dd.label:SetText(tostring(id or ""))
	end
	dd:refresh()
	return dd
end

-- Pooled index-based scroll list.
-- opt: rowH, gap?, makeRow(clip)->row, bind(row, entry, visibleIndex)
-- returns list with :SetEntries(t), :ScrollTo(i), :Refresh(), .rows, .first
function W:ScrollList(parent, w, h, opt)
	local clip = CreateFrame("Frame", nil, parent)
	clip:SetSize(w, h); clip:SetClipsChildren(true)
	local list = { rows = {}, entries = {}, first = 1, clip = clip }
	local rowH, gap = opt.rowH, opt.gap or 0
	local function cap() return math.max(1, math.floor(clip:GetHeight() / (rowH + gap))) end
	local function growTo(n)
		while #list.rows < n do
			local i = #list.rows + 1
			local r = opt.makeRow(clip)
			r:SetPoint("TOPLEFT", 0, -((i - 1) * (rowH + gap)))
			r:SetSize(w - 12, rowH); r:Hide()
			list.rows[i] = r
		end
	end
	growTo(math.ceil(h / (rowH + gap)) + 1)
	local sb = CreateFrame("Frame", nil, clip:GetParent())
	sb:SetPoint("TOPLEFT", clip, "TOPRIGHT", 2, 0)
	sb:SetPoint("BOTTOMLEFT", clip, "BOTTOMRIGHT", 2, 0); sb:SetWidth(8)
	local track = sb:CreateTexture(nil, "BACKGROUND"); track:SetAllPoints()
	track:SetTexture(WHITE8); track:SetVertexColor(T:C(C.panel2))
	local thumb = CreateFrame("Button", nil, sb); thumb:SetWidth(8)
	local th = thumb:CreateTexture(nil, "ARTWORK"); th:SetAllPoints()
	th:SetTexture(WHITE8); th:SetVertexColor(T:C(C.bronzeDim))
	list.sb, list.thumb = sb, thumb

	function list:ScrollTo(i)
		local maxFirst = math.max(1, #self.entries - cap() + 1)
		self.first = math.max(1, math.min(maxFirst, i))
		self:Refresh()
	end

	function list:Refresh()
		local total = #self.entries
		local vis = cap()
		growTo(vis + 1)
		for i, r in ipairs(self.rows) do
			local e = i <= vis and self.entries[self.first + i - 1] or nil
			if e then r:Show(); opt.bind(r, e, i) else r:Hide() end
		end
		if total <= vis then sb:Hide() return end
		sb:Show()
		local sbH = sb:GetHeight()
		thumb:Show()
		thumb:SetHeight(math.max(18, (vis / total) * sbH))
		local span = sbH - thumb:GetHeight()
		local t = (self.first - 1) / math.max(1, total - vis)
		thumb:ClearAllPoints(); thumb:SetPoint("TOP", sb, "TOP", 0, -t * span)
	end

	function list:SetEntries(e) self.entries = e or {}; self:Refresh() end

	clip:EnableMouseWheel(true)
	clip:SetScript("OnMouseWheel", function(_, d) list:ScrollTo(list.first - d * 3) end)
	clip:SetScript("OnSizeChanged", function() list:Refresh() end)
	thumb:SetScript("OnMouseDown", function(t2)
		t2._drag = true; t2._acc = list.first - 1
		t2._y0 = select(2, GetCursorPosition()) / t2:GetEffectiveScale()
	end)
	thumb:SetScript("OnUpdate", function(t2)
		if not t2._drag then return end
		if not IsMouseButtonDown() then t2._drag = false; return end
		local total = #list.entries
		local span = sb:GetHeight() - thumb:GetHeight()
		if span <= 0 then return end
		local y = select(2, GetCursorPosition()) / t2:GetEffectiveScale()
		t2._acc = t2._acc + (y - t2._y0) * (total - cap()) / span
		t2._y0 = y
		list:ScrollTo(math.floor(t2._acc) + 1)
	end)
	thumb:SetScript("OnMouseUp", function(t2) t2._drag = false end)
	return list
end

-- ── declarative option rows (settings pages) ────────────────────
-- W:SettingRow(parent, def) -> row, height
-- Row model: label+desc left, control right (wireframe "settings rows").
local ROW_H = 40

local function rowBase(parent, def)
	local r = CreateFrame("Frame", nil, parent)
	r:SetHeight(ROW_H)
	r:SetPoint("LEFT"); r:SetPoint("RIGHT")
	r.label = T:FS(r, 11, C.txt); r.label:SetPoint("TOPLEFT", 0, -3)
	r.label:SetText(def.label or "")
	r.desc = T:FS(r, 9, C.mut); r.desc:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -1)
	r.desc:SetText(def.desc or "")
	r.match = r:CreateTexture(nil, "BACKGROUND")
	r.match:SetAllPoints(); r.match:SetTexture(WHITE8)
	r.match:SetVertexColor(T:C(C.bronze, 0.08)); r.match:Hide()
	-- hairline under each row
	local hl = r:CreateTexture(nil, "ARTWORK")
	hl:SetHeight(1); hl:SetPoint("BOTTOMLEFT", 0, 0); hl:SetPoint("BOTTOMRIGHT", 0, 0)
	hl:SetTexture(WHITE8); hl:SetVertexColor(T:C(C.hairline, 0.8))
	return r
end

function W:SettingRow(parent, def)
	if def.t == "header" then
		local h = CreateFrame("Frame", nil, parent)
		h:SetHeight(26); h:SetPoint("LEFT"); h:SetPoint("RIGHT")
		h.fs = T:FS(h, 9, C.bronzeDim); h.fs:SetPoint("BOTTOMLEFT", 0, 4)
		h.fs:SetText((def.label or ""):upper())
		return h, 26
	end

	local r = rowBase(parent, def)
	r.ctl = CreateFrame("Frame", nil, r)
	r.ctl:SetPoint("RIGHT", -2, 0); r.ctl:SetHeight(26); r.ctl:SetWidth(2)

	if def.t == "toggle" then
		local s = self:Toggle(r.ctl, def.get, def.set)
		s:SetPoint("RIGHT", 0, 0)
	elseif def.t == "segment" then
		local sg = self:Segment(r.ctl, def.items, def.get, def.set)
		sg:SetPoint("RIGHT", 0, 0)
		r.ctl:SetWidth(sg:GetWidth())
	elseif def.t == "dropdown" then
		local d = self:Dropdown(r.ctl, def.w or 150, def.items, def.get, def.set)
		d:SetPoint("RIGHT", 0, 0)
		def._dd = d
	elseif def.t == "slider" then
		local sl = self:Slider(r.ctl, def.w or 150, def.min, def.max, "", def.fmt, def.get, def.set)
		sl:SetPoint("RIGHT", 0, 0); sl.label:Hide()
		def._sl = sl
	elseif def.t == "input" then
		local eb = self:EditBox(r.ctl, def.w or 48, 20, "")
		eb:SetPoint("RIGHT", def.unit and -18 or 0, 0)
		eb:SetText(tostring(def.get() or ""))
		if def.numeric then eb:SetNumeric(true); eb:SetMaxLetters(5) end
		eb.onChanged = function(_, s) def.set(def.numeric and tonumber(s) or s) end
		eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		if def.unit then
			local u = T:FS(r.ctl, 9, C.mut); u:SetPoint("RIGHT", 0, 0); u:SetText(def.unit)
			r.ctl:SetWidth((def.w or 48) + 20)
		end
	elseif def.t == "buttons" then
		local x = 0
		for _, bd in ipairs(def.buttons) do
			local b = self:Button(r.ctl, 16 + (bd.label:len() * 6), 20, bd.label, bd.primary and nil or "ghost")
			b:SetPoint("RIGHT", -x, 0); x = x + b:GetWidth() + 6
			local fn = bd.click
			b:SetScript("OnClick", fn)
		end
		r.ctl:SetWidth(x)
	elseif def.t == "swatches" then
		local x = 0
		for _, it in ipairs(def.items) do
			local b = CreateFrame("Button", nil, r.ctl, "BackdropTemplate")
			b:SetSize(def.compact and 22 or 76, 22)
			b:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
			b:SetBackdropColor(T:C(C.panel2)); b:SetBackdropBorderColor(T:C(C.line))
			b.sw = b:CreateTexture(nil, "ARTWORK")
			b.sw:SetSize(12, 12); b.sw:SetPoint("CENTER")
			b.sw:SetTexture(WHITE8); b.sw:SetVertexColor(it.color[1], it.color[2], it.color[3], 1)
			if not def.compact then
				b.fs = T:FS(b, 8, C.mut); b.fs:SetPoint("TOP", b, "BOTTOM", 0, -2); b.fs:SetText(it.id)
			end
			local id = it.id
			b:SetScript("OnClick", function() def.set(id); if def.repaint then def.repaint() end
				for _, o in ipairs(r.ctl._sws or {}) do o:repaint() end end)
			function b:repaint()
				local on = def.get() == id
				self:SetBackdropBorderColor(T:C(on and C.bronze or C.line))
			end
			b:repaint()
			b:SetPoint("RIGHT", -x, 0); x = x + b:GetWidth() + 6
			r.ctl._sws = r.ctl._sws or {}; r.ctl._sws[#r.ctl._sws + 1] = b
		end
		r.ctl:SetWidth(x)
		if not def.compact then r:SetHeight(ROW_H + 12) end
	elseif def.t == "custom" then
		local h = def.build and def.build(r) or 30
		r:SetHeight(math.max(h, 26))
	end

	if def.t ~= "header" and def.t ~= "custom" then
		r:SetHeight(def.desc and def.desc ~= "" and ROW_H or 30)
	end
	return r, r:GetHeight()
end

-- matches(rowdef, query): search support for option rows
function W:RowMatches(def, q)
	if not q or q == "" then return true end
	q = q:lower()
	for _, s in ipairs({ def.label, def.desc, def.keywords }) do
		if s and s:lower():find(q, 1, true) then return true end
	end
	return false
end

-- Item icon by itemID (defensive: modern or older API)
function W:Icon(itemID, link)
	if C_Item and C_Item.GetItemIconByID and itemID then
		local ok, icon = pcall(C_Item.GetItemIconByID, itemID)
		if ok and icon then return icon end
	end
	if link then
		local _, _, _, _, icon = C_Item.GetItemInfoInstant(link)
		if icon then return icon end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end
