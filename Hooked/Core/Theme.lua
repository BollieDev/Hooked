--[[ Hooked 2.0 - Core/Theme.lua
     Forever palette v2: warm near-black surfaces, bronze #DCA77F accents,
     parchment text. Tool accent keys ride on top - tools reference them
     for their rail icon + active stripe.
]]

local T = Hooked:Register("Theme")

local BASE = {
	bg        = { 0.031, 0.024, 0.016, 1 },      -- #080604 app edge
	panel     = { 0.075, 0.055, 0.035, 1 },      -- #130E09 espresso surface
	panel2    = { 0.106, 0.078, 0.063, 1 },      -- #1B1410 cards/inputs
	slot      = { 0.133, 0.102, 0.075, 1 },      -- #221A13 raised slot
	raise     = { 0.169, 0.129, 0.094, 1 },      -- #2B2118 icon chips
	line      = { 0.373, 0.271, 0.165, 1 },      -- #5F452A borders
	lineDim   = { 0.227, 0.169, 0.114, 1 },      -- #3A2B1D
	hairline  = { 0.161, 0.122, 0.082, 1 },      -- #291F15 separators
	bronze    = { 0.910, 0.635, 0.306, 1 },      -- #E8A24E warm amber accent
	bronzeHi  = { 1.000, 0.780, 0.510, 1 },      -- #FFC782 hover/highlight
	bronzeDim = { 0.604, 0.420, 0.239, 1 },      -- #9A6B3D
	glow      = { 0.949, 0.698, 0.373, 1 },      -- #F2B25F
	txt       = { 0.941, 0.894, 0.816, 1 },      -- #F0E4D0 warm parchment
	mut       = { 0.651, 0.573, 0.478, 1 },      -- #A6927A
	dim       = { 0.431, 0.365, 0.286, 1 },      -- #6E5D49 captions
	gold      = { 0.941, 0.698, 0.369, 1 },      -- #F0B25E headings
	enchant   = { 0.765, 0.580, 1.000, 1 },      -- #C394FF
	good      = { 0.663, 0.769, 0.435, 1 },      -- #A9C46F warm olive-green
	bad       = { 0.882, 0.439, 0.361, 1 },      -- #E1705C
	lock      = { 0.369, 0.345, 0.314, 1 },      -- #5E5850
	parch     = { 0.831, 0.682, 0.424, 1 },      -- #D4AE6C (Dex accent)
	fish      = { 0.345, 0.710, 0.851, 1 },      -- #58B5D9 (Fishing accent)
	dust      = { 0.541, 0.427, 0.231, 1 },      -- mat-icon dust
	ess       = { 0.416, 0.239, 0.604, 1 },      -- mat-icon essence
	shard     = { 0.239, 0.416, 0.604, 1 },      -- mat-icon shard
	-- compat alias: ported pages from Artisan still say C.bg2 (= panel2)
	bg2       = { 0.106, 0.078, 0.063, 1 },
}

T.colors = {}
for k, v in pairs(BASE) do T.colors[k] = v end

local function pal(over)
	local c = {}
	for k, v in pairs(BASE) do c[k] = v end
	for k, v in pairs(over or {}) do c[k] = v end
	return c
end

T.palettes = {
	Forever  = pal(),
	Emerald  = pal({ -- teal #0CD29D
		bronze = { 0.047, 0.824, 0.616, 1 }, bronzeDim = { 0.028, 0.42, 0.32, 1 },
		bronzeHi = { 0.55, 0.95, 0.83, 1 },
		line = { 0.10, 0.36, 0.29, 1 }, lineDim = { 0.055, 0.19, 0.155, 1 },
		glow = { 0.30, 0.86, 0.70, 1 }, gold = { 0.55, 0.95, 0.83, 1 } }),
	Midnight = pal({ -- #7841C8 deep purple
		panel = { 0.045, 0.038, 0.075, 1 }, panel2 = { 0.065, 0.055, 0.100, 1 },
		slot = { 0.085, 0.072, 0.125, 1 }, raise = { 0.105, 0.090, 0.150, 1 },
		bronze = { 0.60, 0.42, 0.92, 1 }, bronzeDim = { 0.34, 0.24, 0.55, 1 },
		bronzeHi = { 0.78, 0.66, 1.0, 1 },
		line = { 0.25, 0.16, 0.42, 1 }, lineDim = { 0.13, 0.09, 0.24, 1 },
		glow = { 0.55, 0.35, 0.85, 1 }, gold = { 0.72, 0.60, 0.93, 1 } }),
	Horde    = pal({ -- #FF5A1F
		panel = { 0.070, 0.050, 0.050, 1 }, panel2 = { 0.100, 0.065, 0.055, 1 },
		slot = { 0.120, 0.080, 0.065, 1 }, raise = { 0.140, 0.095, 0.075, 1 },
		bronze = { 1.0, 0.42, 0.18, 1 }, bronzeDim = { 0.55, 0.20, 0.09, 1 },
		bronzeHi = { 1.0, 0.62, 0.40, 1 },
		line = { 0.42, 0.16, 0.08, 1 }, lineDim = { 0.22, 0.09, 0.05, 1 },
		glow = { 0.95, 0.45, 0.25, 1 }, gold = { 0.95, 0.68, 0.42, 1 } }),
	Alliance = pal({ -- ink-navy surfaces, cyan accent, gold headings
		bg = { 0.027, 0.039, 0.051, 1 },
		panel = { 0.039, 0.055, 0.075, 1 }, panel2 = { 0.055, 0.075, 0.098, 1 },
		slot = { 0.071, 0.098, 0.125, 1 }, raise = { 0.090, 0.122, 0.153, 1 },
		line = { 0.145, 0.200, 0.247, 1 }, lineDim = { 0.090, 0.125, 0.157, 1 },
		hairline = { 0.075, 0.105, 0.133, 1 },
		bronze = { 0.220, 0.710, 0.830, 1 }, bronzeDim = { 0.082, 0.380, 0.455, 1 },
		bronzeHi = { 0.561, 0.859, 0.941, 1 },
		glow = { 0.561, 0.859, 0.941, 1 },
		txt = { 0.847, 0.875, 0.898, 1 }, mut = { 0.486, 0.529, 0.580, 1 },
		gold = { 0.788, 0.635, 0.306, 1 } }),
	Dark     = pal({ -- white accent
		bronze = { 0.85, 0.85, 0.85, 1 }, bronzeDim = { 0.50, 0.50, 0.50, 1 },
		bronzeHi = { 1, 1, 1, 1 },
		line = { 0.30, 0.30, 0.30, 1 }, lineDim = { 0.16, 0.16, 0.16, 1 },
		hairline = { 0.13, 0.13, 0.13, 1 },
		glow = { 0.80, 0.80, 0.80, 1 }, gold = { 0.85, 0.85, 0.85, 1 } }),
}
T.order = { "Forever", "Emerald", "Midnight", "Horde", "Alliance", "Dark" }

-- mutates the existing colors table (captured module refs stay valid);
-- UI repaint happens via Shell:Rebuild()
function T:Set(name)
	local p = self.palettes[name] or self.palettes.Forever
	for k, v in pairs(p) do self.colors[k] = v end
	Hooked:Fire("THEME_CHANGED", name)
end

-- Tool accent lookup: tools pass their accent key ("enchant", "fish",
-- "parch", "good", "bronze") and get the live color table.
function T:Accent(key)
	return self.colors[key] or self.colors.bronze
end

local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

-- font scale: every T:FS fontstring is registered (weak keys - dead
-- strings GC themselves) so ApplyFontScale can refont them all live.
local fsReg = setmetatable({}, { __mode = "k" })

local function Scaled(size)
	local sc = Hooked2DB and Hooked2DB.settings
		and Hooked2DB.settings.fontScale or 100
	return math.max(6, math.floor((size or 11) * sc / 100 + .5))
end

function T:FS(parent, size, color, layer)
	local f = parent:CreateFontString(nil, layer or "OVERLAY")
	f:SetFont(FONT, Scaled(size), "")
	f._sz = size or 11      -- unscaled base, for later re-scales
	fsReg[f] = true
	if color then f:SetTextColor(unpack(color)) end
	return f
end

function T:ApplyFontScale()
	local sc = Hooked2DB and Hooked2DB.settings
		and Hooked2DB.settings.fontScale or 100
	for f in pairs(fsReg) do
		local file, _, flags = f:GetFont()
		f:SetFont(file or FONT,
			math.max(6, math.floor((f._sz or 11) * sc / 100 + .5)),
			flags or "")
	end
end

function T:C(c, a)
	return c[1], c[2], c[3], a ~= nil and a or c[4] or 1
end

-- "RRGGBB" hex string for |cFF... inline colors
function T:Hex(c)
	return format("%02X%02X%02X",
		(c[1] or 1) * 255, (c[2] or 1) * 255, (c[3] or 1) * 255)
end

-- "4g 21s 03c" / "18s 05c" / "90c" - never drops nonzero lower units
function T:Money(copper)
	if type(copper) ~= "number" or copper ~= copper
		or copper == math.huge or copper == -math.huge then
		return "?"
	end
	copper = math.floor(copper)
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	if g > 0 then return string.format("%dg %02ds %02dc", g, s, c) end
	if s > 0 then return string.format("%ds %02dc", s, c) end
	return string.format("%dc", c)
end
