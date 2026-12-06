--[[ Hooked 2.0 - UI/Toast.lua
     Toast notifications v1: one clean "card" style (icon + title + body,
     left accent bar, bottom-center stack). Styles mini/dock land later;
     Hooked2DB.settings.toastStyle already accepts "card"|"mini"|"dock".

     Toast:Show(body, icon, accentKey, title)
     Toast:Unlock() - drag the anchor; position persists in toastPos.
     Toast:ApplyLayout() - re-read scale/pos after settings change.
]]

local Toast = Hooked:Register("Toast")
Toast.deps = { "DB", "Theme" }
local T = Hooked.Theme; local C = T.colors

local WHITE8 = "Interface\\Buttons\\WHITE8x8"
local pool = {}
local MAX_SHOW = 4

-- two anchors: regular toasts (toastPos) and the list card (toastListPos,
-- used by sold-mail/ledger-style overview cards). Both drag-persist the
-- same way; default spots keep them out of each other's way.
local anchor, listAnchor = nil, nil

local function anchorPos(key, defX, defY)
	local p = Hooked2DB and Hooked2DB.settings[key]
	return p and p.x or defX, p and p.y or defY
end

local function makeAnchor(name, posKey, defX, defY)
	local a = CreateFrame("Frame", name, UIParent)
	a:SetSize(330, 52)
	a._posKey = posKey
	local function place()
		a:ClearAllPoints()
		a:SetPoint("BOTTOM", UIParent, "BOTTOM", anchorPos(posKey, defX, defY))
		a:SetScale((Hooked2DB and Hooked2DB.settings.toastScale or 100) / 100)
	end
	a._place = place
	-- drag handle: Unlock makes it movable; the card's own "move" button
	-- drags it directly via StartDrag/StopDrag
	a:SetMovable(true); a:EnableMouse(false); a:RegisterForDrag("LeftButton")
	a:SetScript("OnDragStart", a.StartMoving)
	a:SetScript("OnDragStop", function()
		a:StopMovingOrSizing()
		local es = a:GetEffectiveScale()
		Hooked2DB.settings[posKey] = {
			x = (a:GetLeft() + a:GetWidth() / 2 - GetScreenWidth() / 2) / es,
			y = a:GetBottom() / es }
		place()
	end)
	a.StartDrag = function() a:StartMoving() end
	a.StopDrag = function()
		a:StopMovingOrSizing()
		local es = a:GetEffectiveScale()
		Hooked2DB.settings[posKey] = {
			x = (a:GetLeft() + a:GetWidth() / 2 - GetScreenWidth() / 2) / es,
			y = a:GetBottom() / es }
		place()
	end
	a.grip = a:CreateTexture(nil, "OVERLAY")
	a.grip:SetAllPoints(); a.grip:SetTexture(WHITE8)
	a.grip:SetVertexColor(T:C(C.bronze, 0.15)); a.grip:Hide()
	place()
	return a
end

local function makeToast(i)
	local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	f:SetSize(330, 52)
	f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	f:SetBackdropColor(T:C(C.panel2)); f:SetBackdropBorderColor(T:C(C.line))
	f:SetFrameStrata("TOOLTIP"); f:SetAlpha(0); f:Hide()
	f.acc = f:CreateTexture(nil, "ARTWORK"); f.acc:SetWidth(2)
	f.acc:SetPoint("TOPLEFT"); f.acc:SetPoint("BOTTOMLEFT")
	f.ic = f:CreateTexture(nil, "ARTWORK"); f.ic:SetSize(20, 20)
	f.ic:SetPoint("LEFT", 12, 0)
	f.ti = T:FS(f, 10, C.gold); f.ti:SetPoint("TOPLEFT", 40, -9)
	f.tx = T:FS(f, 10, C.mut); f.tx:SetPoint("TOPLEFT", f.ti, "BOTTOMLEFT", 0, -2)
	f.tx:SetWidth(280); f.tx:SetJustifyH("LEFT")
	return f
end

function Toast:ApplyLayout()
	if anchor then anchor._place() end
	if listAnchor then listAnchor._place() end
end

local function ensureAnchor()
	if not anchor then
		anchor = makeAnchor("HookedToastAnchor", "toastPos", 0, 130)
	end
	if not listAnchor then
		listAnchor = makeAnchor("HookedToastListAnchor", "toastListPos", 380, 130)
	end
end

function Toast:Unlock()
	ensureAnchor()
	anchor:EnableMouse(true); anchor.grip:Show()
	listAnchor:EnableMouse(true); listAnchor.grip:Show()
	Hooked:Print("toast anchors unlocked - drag them, /ag resettoast to reset")
end
function Toast:Lock()
	if anchor then anchor:EnableMouse(false); anchor.grip:Hide() end
	if listAnchor then listAnchor:EnableMouse(false); listAnchor.grip:Hide() end
end

function Toast:Show(body, icon, accentKey, title)
	ensureAnchor()
	local acc = T:Accent(accentKey)
	-- reuse a pooled frame or make one
	local f
	for _, t in ipairs(pool) do
		if not t:IsShown() then f = t break end
	end
	if not f then
		if #pool >= MAX_SHOW then pool[1]:Hide(); f = pool[1] else
			f = makeToast(#pool + 1); pool[#pool + 1] = f
		end
	end
	f:SetParent(anchor); f:ClearAllPoints()
	local n = 0
	for _, t in ipairs(pool) do if t:IsShown() and t ~= f then n = n + 1 end end
	if Hooked2DB and Hooked2DB.settings.toastDir == "down" then
		f:SetPoint("TOP", anchor, "TOP", 0, -n * 58)
	else
		f:SetPoint("BOTTOM", anchor, "BOTTOM", 0, n * 58)
	end
	f.ti:SetText(title or "Hooked!")
	f.ti:SetTextColor(T:C(acc))
	f.tx:SetText(body or "")
	f.acc:SetVertexColor(T:C(acc))
	if icon then f.ic:SetTexture(icon); f.ic:Show() else f.ic:Hide() end
	f:SetAlpha(0); f:Show()
	f._t = 0; f._life = 4
	f:SetScript("OnUpdate", function(self, dt)
		self._t = self._t + dt
		local t2 = self._t
		if t2 < 0.25 then self:SetAlpha(t2 / 0.25)
		elseif t2 > self._life - 0.4 then self:SetAlpha(math.max(0, (self._life - t2) / 0.4))
		else self:SetAlpha(1) end
		if t2 >= self._life then self:SetScript("OnUpdate", nil); self:Hide() end
	end)
end

-- list toast: overview card with title + {left,right} rows + total row.
-- Own frame (not the pool); height grows with the rows.
-- ShowList{ title, col, rows={{left,right},...}, foot={label,value},
--           icon, cat }
local LIST_W, LIST_ROW, LIST_MAX = 330, 13, 12
local listF, listRows = nil, {}

local function makeList()
	local f = CreateFrame("Frame", nil, listAnchor, "BackdropTemplate")
	f:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
	f:SetBackdropColor(T:C(C.panel2)); f:SetBackdropBorderColor(T:C(C.line))
	f:SetFrameStrata("TOOLTIP")
	f.acc = f:CreateTexture(nil, "ARTWORK"); f.acc:SetWidth(2)
	f.acc:SetPoint("TOPLEFT"); f.acc:SetPoint("BOTTOMLEFT")
	f.acc:SetVertexColor(T:C(C.bronze))
	f.ic = f:CreateTexture(nil, "ARTWORK"); f.ic:SetSize(20, 20)
	f.ic:SetPoint("TOPLEFT", 12, -8)
	f.cat = T:FS(f, 9, C.bronze); f.cat:SetPoint("LEFT", f.ic, "RIGHT", 8, -1)
	-- card controls: "x" dismisses early, "move" drags the list anchor.
	-- Both need mouse on the card; the card itself stays click-through.
	f.xb = CreateFrame("Button", nil, f)
	f.xb:SetSize(16, 16); f.xb:SetPoint("TOPRIGHT", -8, -8)
	local xl = T:FS(f.xb, 10, C.mut); xl:SetPoint("CENTER"); xl:SetText("x")
	f.xb:SetScript("OnClick", function()
		f:SetScript("OnUpdate", nil); f:Hide()
	end)
	f.mv = CreateFrame("Button", nil, f)
	f.mv:SetSize(34, 16); f.mv:SetPoint("RIGHT", f.xb, "LEFT", -6, 0)
	local ml = T:FS(f.mv, 8, C.mut); ml:SetPoint("CENTER"); ml:SetText("move")
	f.mv:SetScript("OnMouseDown", function() listAnchor:StartDrag() end)
	f.mv:SetScript("OnMouseUp", function() listAnchor:StopDrag() end)
	for _, b in ipairs({ f.xb, f.mv }) do
		b:SetScript("OnEnter", function(self)
			for _, fs in ipairs({ self:GetRegions() }) do
				if fs:GetObjectType() == "FontString" then fs:SetTextColor(T:C(C.bronze)) end
			end
		end)
		b:SetScript("OnLeave", function(self)
			for _, fs in ipairs({ self:GetRegions() }) do
				if fs:GetObjectType() == "FontString" then fs:SetTextColor(T:C(C.mut)) end
			end
		end)
	end
	f.head = T:FS(f, 10, C.gold)
	f.head:SetPoint("TOPLEFT", 12, -34); f.head:SetJustifyH("LEFT")
	f.colhead = T:FS(f, 10, C.mut)
	f.colhead:SetPoint("TOPRIGHT", -12, -34); f.colhead:SetJustifyH("RIGHT")
	for i = 1, LIST_MAX + 1 do
		local l = T:FS(f, 10, C.txt)
		l:SetPoint("TOPLEFT", 16, -48 - (i - 1) * LIST_ROW)
		l:SetWidth(200); l:SetJustifyH("LEFT"); l:SetWordWrap(false)
		local rr = T:FS(f, 10, C.gold)
		rr:SetPoint("TOPRIGHT", -12, -48 - (i - 1) * LIST_ROW)
		rr:SetJustifyH("RIGHT")
		listRows[i] = { l = l, r = rr }
	end
	f.sep = f:CreateTexture(nil, "ARTWORK")
	f.sep:SetHeight(1); f.sep:SetTexture(WHITE8)
	f.sep:SetVertexColor(T:C(C.lineDim, 0.6))
	f.flab = T:FS(f, 10, C.gold); f.flab:SetJustifyH("LEFT")
	f.fval = T:FS(f, 10, C.gold); f.fval:SetJustifyH("RIGHT")
	return f
end

function Toast:ShowList(o)
	if type(o) ~= "table" then return end
	ensureAnchor()
	if not listF then listF = makeList() end
	local f = listF
	f.ic:SetTexture(o.icon or Hooked.ICON); f.ic:Show()
	f.cat:SetText(o.cat or "")
	f.head:SetText(o.title or "")
	f.colhead:SetText(o.col or "")
	local rows = o.rows or {}
	local shown = math.min(#rows, LIST_MAX)
	local extra = #rows - shown
	for i, p in ipairs(listRows) do
		if i <= shown then
			p.l:SetText("- " .. tostring(rows[i][1] or ""))
			p.r:SetText(tostring(rows[i][2] or ""))
			p.l:Show(); p.r:Show()
		elseif i == shown + 1 and extra > 0 then
			p.l:SetText("+ " .. extra .. " more"); p.r:SetText("")
			p.l:Show(); p.r:Show()
		else
			p.l:Hide(); p.r:Hide()
		end
	end
	local vis = shown + (extra > 0 and 1 or 0)
	local sepY = -48 - vis * LIST_ROW - 6
	f.sep:ClearAllPoints()
	f.sep:SetPoint("TOPLEFT", 12, sepY)
	f.sep:SetPoint("TOPRIGHT", -12, sepY)
	f.sep:SetShown(o.foot ~= nil)
	local footH = 0
	if o.foot then
		f.flab:ClearAllPoints(); f.fval:ClearAllPoints()
		f.flab:SetPoint("TOPLEFT", 12, sepY - 6)
		f.fval:SetPoint("TOPRIGHT", -12, sepY - 6)
		f.flab:SetText(o.foot[1] or "")
		f.fval:SetText(o.foot[2] or "")
		footH = 18
	else
		f.flab:Hide(); f.fval:Hide()
	end
	f:SetSize(LIST_W, 48 + vis * LIST_ROW + 6 + footH + 9)
	-- own anchor (toastListPos) - never stacks onto live toasts
	f:ClearAllPoints()
	f:SetPoint("BOTTOM", listAnchor, "BOTTOM")
	f:SetAlpha(0); f:Show()
	f._t = 0; f._life = math.min(6 + vis, 12)
	f:SetScript("OnUpdate", function(self, dt)
		self._t = self._t + dt
		local t2 = self._t
		if t2 < 0.25 then self:SetAlpha(t2 / 0.25)
		elseif t2 > self._life - 0.4 then self:SetAlpha(math.max(0, (self._life - t2) / 0.4))
		else self:SetAlpha(1) end
		if t2 >= self._life then self:SetScript("OnUpdate", nil); self:Hide() end
	end)
end

Hooked.Toast_test = function()
	Toast:Show("this is a test toast - looks like the wireframe card",
		nil, "fish", "Fishing")
end
