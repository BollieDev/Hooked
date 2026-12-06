--[[ Hooked 2.0 - Core/DB.lua
     SavedVariables wrapper:
     Hooked2DB     = account-wide: settings, fish logbook (Hooked2DB.fish)
     Hooked2CharDB = per-character: shell visibility

     Camelot quirk: per-addon SavedVariables files are not always read
     back on /reload on this client, but Blizzard_Console_SavedVars is.
     We therefore mirror Hooked2DB into AddOnVault.Hooked2 as well.
]]

local DB = Hooked:Register("DB")
DB.deps = { "Events", "Theme" }

local ACCOUNT_DEFAULTS = {
	settings = {
		theme = "Forever",      -- Theme.palettes key
		scale = 120,            -- shell scale %
		fontScale = 100,        -- global % for every Theme:FS fontstring
		minimap = true,
		minimapAngle = 210,
		rememberTab = true,     -- reopen shell on last selected page
		toastStyle = "card",    -- card | mini | dock
		toastScale = 100,
		toastPos = nil,         -- { x, y } - BOTTOM anchor on UIParent
		toastListPos = nil,     -- { x, y } - list-card anchor
		lastTab = "fishing",
	},
	tools = {},   -- [toolID] = { enabled=false } - default = shown
}

local CHAR_DEFAULTS = {
	shellShown = false,
}

local function copyDefaults(src, dst)
	for k, v in pairs(src) do
		if type(v) == "table" then
			dst[k] = dst[k] or {}
			copyDefaults(v, dst[k])
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end

local function getConsoleVault(create)
	local c = _G.Blizzard_Console_SavedVars
	if type(c) ~= "table" then return nil end
	if type(c.AddOnVault) ~= "table" then
		if not create then return nil end
		c.AddOnVault = {}
	end
	return c.AddOnVault
end

local function hasData(tbl)
	return type(tbl) == "table" and next(tbl) ~= nil
end

function DB:OnInit()
	local vault = getConsoleVault(false)
	if not hasData(Hooked2DB) and vault and hasData(vault.Hooked2) then
		Hooked2DB = vault.Hooked2
	end
	Hooked2DB = type(Hooked2DB) == "table" and Hooked2DB or {}
	copyDefaults(ACCOUNT_DEFAULTS, Hooked2DB)

	Hooked2CharDB = type(Hooked2CharDB) == "table" and Hooked2CharDB or {}
	copyDefaults(CHAR_DEFAULTS, Hooked2CharDB)

	self.D.Theme:Set(Hooked2DB.settings.theme)   -- before any UI build
	self:FlushToVault()
end

function DB:FlushToVault()
	if not Hooked2DB then return end
	local vault = getConsoleVault(true)
	if vault then
		vault.Hooked2 = Hooked2DB
	end
end

function DB:Settings() return Hooked2DB.settings end
function DB:Prices()   return Hooked2DB.prices end

-- vault flush on the way out (file-scope registrations - Camelot rule)
local ev = Hooked:Get("Events")
ev:OnGameEvent("PLAYER_LOGOUT",        function() DB:FlushToVault() end)
ev:OnGameEvent("PLAYER_LEAVING_WORLD", function() DB:FlushToVault() end)
