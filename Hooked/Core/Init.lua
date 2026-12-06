--[[ Hooked 2.0 - Core/Init.lua
     Addon table + DI container.

     Modules:   local M = AG:Register("DB"); M.deps = { "Events" }
     Lifecycle: Boot() resolves deps topologically, injects each dep into
                M.D[depName], then calls in order:
                  M:OnInit(addon)   - SavedVariables merged, other modules' OnInit of deps done
                  M:OnEnable(addon) - every module initialized, world ready
                M:OnDisable()       - optional, live tool toggles (no /reload)

     Tools:     AG:RegisterTool{ id, title, sub, icon, accent, order, section,
                                 CreatePage(parent)->frame, options={...} }
                section: "core" (home), "tools" (default), "system" (settings)

     Internal pub/sub stays on the addon table (kernel, not a module):
       AG:On(sig, fn) / AG:Fire(sig, ...)
]]

Hooked = {}
local AG = Hooked

AG.ICON = "Interface\\AddOns\\Hooked\\Media\\minimap.tga"
AG.modules = {}
local order = {}

function AG:Register(name)
	assert(type(name) == "string" and not self.modules[name] and self[name] == nil,
		"Hooked:Register - invalid, duplicate or colliding name " .. tostring(name))
	local m = { name = name, D = {} }
	self.modules[name] = m
	self[name] = m            -- modules reachable as AG.Events etc.
	order[#order + 1] = m
	return m
end

function AG:Get(name)
	return self.modules[name]
end

function AG:Print(fmt, ...)
	DEFAULT_CHAT_FRAME:AddMessage("|cFF58B5D9Hooked!|r: " .. format(fmt, ...))
end

-- rarity stars ("***") - shared by tool pages and toasts
function AG:Stars(n)
	n = tonumber(n) or 0
	if n <= 0 then return "" end
	return string.rep("*", math.min(n, 5))
end

-- compact age string ("3m"/"2h"/"5d") for list rows
function AG:TimeAgo(ts)
	if not ts then return "" end
	local d = (GetServerTime and GetServerTime() or time()) - ts
	if d < 90 then return "now" end
	if d < 3600 then return format("%dm", d / 60) end
	if d < 86400 then return format("%dh", d / 3600) end
	return format("%dd", d / 86400)
end

-- Item-API shims: newer engines name these C_Item.* and lack the
-- legacy globals (GetItemIcon, GetItemCount, GetItemInfo*).
local ITEM_NS = C_Item or {}
function AG:ItemIcon(itemID)
	if not itemID then return nil end
	if ITEM_NS.GetItemIconByID then
		local ok, icon = pcall(ITEM_NS.GetItemIconByID, itemID)
		if ok and icon then return icon end
	end
	if GetItemIcon then
		local ok, icon = pcall(GetItemIcon, itemID)
		if ok and icon then return icon end
	end
	local gii = GetItemInfoInstant or ITEM_NS.GetItemInfoInstant
	if gii then
		local ok, icon = pcall(function() return select(5, gii(itemID)) end)
		if ok and icon then return icon end
	end
	local gi = GetItemInfo or ITEM_NS.GetItemInfo
	if gi then
		local ok, icon = pcall(function() return select(10, gi(itemID)) end)
		if ok and icon then return icon end
	end
	return nil
end

function AG:ItemLink(itemID)
	local f = GetItemInfo or ITEM_NS.GetItemInfo
	if not (f and itemID) then return nil end
	local ok, link = pcall(function() return select(2, f(itemID)) end)
	return ok and link or nil
end

function AG:ItemCount(itemID)
	local f = GetItemCount or ITEM_NS.GetItemCount
	if not (f and itemID) then return 0 end
	local ok, n = pcall(f, itemID)
	return (ok and n) or 0
end

function AG:ItemName(itemID)
	local f = GetItemInfo or ITEM_NS.GetItemInfo
	if not (f and itemID) then return nil end
	local ok, name = pcall(f, itemID)
	return ok and name or nil
end

-- locales
-- strings.<locale> is filled by Locales/*.lua; S() falls back to enUS.
AG.strings = {}

local LOCALE_ALIAS = {
	enGB = "enUS", esMX = "esES", ptBR = "enUS", ptPT = "enUS",
	koKR = "enUS", zhCN = "enUS", zhTW = "enUS", ruRU = "enUS",
}

function AG:ResolveLocale()
	local loc = GetLocale and GetLocale() or "enUS"
	loc = LOCALE_ALIAS[loc] or loc
	self.lang = self.strings[loc] and loc or "enUS"
end

function AG:S(key)
	local lang = self.lang or "enUS"
	local s = self.strings[lang] and self.strings[lang][key]
	if s == nil and self.strings.enUS then
		s = self.strings.enUS[key]
	end
	return s or key
end

-- tool registry
-- Tools call RegisterTool at file scope. The Shell reads ToolsOrdered()
-- when it builds its rail (lazily on first open, always after load).
AG.tools = {}

function AG:RegisterTool(def)
	assert(type(def) == "table" and def.id and def.title,
		"Hooked:RegisterTool needs { id = <str>, title = <str>, ... }")
	assert(not self.tools[def.id], "Hooked:RegisterTool - duplicate tool id " .. tostring(def.id))
	def.order = def.order or 100
	def.section = def.section or "tools"
	self.tools[def.id] = def
	self:Fire("TOOL_REGISTERED", def)
end

function AG:GetTool(id)
	return self.tools[id]
end

local function sortTools(t)
	table.sort(t, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.id < b.id
	end)
	return t
end

-- enabled, non-hidden tools, optionally per section
function AG:ToolsOrdered(section)
	local t = {}
	for _, d in pairs(self.tools) do
		if self:ToolEnabled(d.id) and not d.hidden
			and (not section or d.section == section) then
			t[#t + 1] = d
		end
	end
	return sortTools(t)
end

-- hidden tools get no rail page, but their options DO belong in Settings
function AG:ToolsOrderedAll()
	local t = {}
	for _, d in pairs(self.tools) do
		if self:ToolEnabled(d.id) then t[#t + 1] = d end
	end
	return sortTools(t)
end

function AG:ToolEnabled(id)
	if not (Hooked2DB and Hooked2DB.tools) then return true end
	local t = Hooked2DB.tools[id]
	return not (t and t.enabled == false)
end

-- internal pub/sub
-- Cross-tool signals (PRICES_UPDATED, TOOL_REGISTERED, plugin-owned signals
-- namespaced like "SALVAGE_RESCANNED"). Listeners get (sig, ...).
local listeners = {}
function AG:On(sig, fn)
	listeners[sig] = listeners[sig] or {}
	table.insert(listeners[sig], fn)
end
function AG:Fire(sig, ...)
	for _, fn in ipairs(listeners[sig] or {}) do
		local ok, err = pcall(fn, sig, ...)
		if not ok then geterrorhandler()(err) end
	end
end

-- boot
function AG:Boot()
	if self.booted then return end
	self.booted = true
	self:ResolveLocale()
	-- phase 1: resolve deps topologically, inject into m.D, run OnInit
	local done = {}
	local function init(m)
		if done[m.name] then return end
		done[m.name] = true          -- cycle-safe
		for _, dep in ipairs(m.deps or {}) do
			local d = self.modules[dep]
			if not d then
				self:Print("|cFFFF4444module %s missing dep %s|r", m.name, dep)
			else
				m.D[dep] = d           -- dependency injection
				init(d)
			end
		end
		if m.OnInit then m:OnInit(self) end
	end
	for _, m in ipairs(order) do init(m) end
	-- phase 2: every module initialized -> enable
	for _, m in ipairs(order) do
		if m.OnEnable then m:OnEnable(self) end
	end
	self:Print(self:S("loaded"), self.version)
end

-- Boot once the player is in the world (SavedVariables + unit info ready).
-- PLAYER_LOGIN is unreliable on this client; PLAYER_ENTERING_WORLD it is -
-- with a PLAYER_LOGIN fallback in case PEW itself is not a valid event.
local bootFrame = CreateFrame("Frame")
if not (C_EventUtils and C_EventUtils.IsEventValid
	and C_EventUtils.IsEventValid("PLAYER_ENTERING_WORLD") == false) then
	bootFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
else
	bootFrame:RegisterEvent("PLAYER_LOGIN")
end
bootFrame:SetScript("OnEvent", function() AG:Boot() end)

AG.version = "2.0.0"
