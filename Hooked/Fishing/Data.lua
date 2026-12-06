--[[ Hooked 2.0 - Tools/Fishing/Data.lua
     Species table per itemID: rarity (1-5 from raw Wowhead dropchance),
     water type, zone hints. Copied verbatim from Artisan - same shape.
     rarity: 1 common - 2 regular - 3 uncommon - 4 rare - 5 trophy
     water:  "coastal" (salt) | "inland" (fresh) | "any"

     + Fishing gear catalog (poles, outfit, lures) for GearSwap.
]]

local F = Hooked:Get("Fishing")
local Data = {}; F.Species = Data

-- { name, rarity, water, zones? }
Data.fish = {
	-- fresh / inland
	[6291]  = { name = "Raw Brilliant Smallfish",    rarity = 1, water = "inland" },
	[6289]  = { name = "Raw Longjaw Mud Snapper",    rarity = 1, water = "inland" },
	[6317]  = { name = "Raw Loch Frenzy",            rarity = 1, water = "inland" },
	[6308]  = { name = "Raw Bristle Whisker Catfish", rarity = 2, water = "inland",
	            zones = { "Loch Modan", "Duskwood", "Ashenvale" } },
	[21071] = { name = "Raw Sagefish",               rarity = 2, water = "inland" },
	[21153] = { name = "Raw Greater Sagefish",       rarity = 3, water = "inland" },
	[8365]  = { name = "Raw Mithril Head Trout",     rarity = 2, water = "inland" },
	[13758] = { name = "Raw Redgill",                rarity = 2, water = "inland" },
	[13757] = { name = "Lightning Eel",              rarity = 3, water = "inland" },
	[13759] = { name = "Raw Nightfin Snapper",       rarity = 3, water = "inland",
	            zones = { "Moonglade", "Winterspring", "Felwood" } },
	[13760] = { name = "Raw Sunscale Salmon",        rarity = 3, water = "inland" },
	[13889] = { name = "Raw Whitescale Salmon",      rarity = 3, water = "inland" },
	[13890] = { name = "Plated Armorfish",           rarity = 3, water = "inland" },
	[6522]  = { name = "Deviate Fish",               rarity = 4, water = "inland",
	            zones = { "The Barrens" } },
	[6299]  = { name = "Sickly Looking Fish",        rarity = 1, water = "any" },
	-- salt / coastal
	[6303]  = { name = "Raw Slitherskin Mackerel",   rarity = 1, water = "coastal" },
	[6361]  = { name = "Raw Rainbow Fin Albacore",   rarity = 1, water = "coastal" },
	[6362]  = { name = "Raw Rockscale Cod",          rarity = 2, water = "coastal" },
	[6358]  = { name = "Oily Blackmouth",            rarity = 2, water = "coastal",
	            zones = { "Darkshore", "Westfall", "Hillsbrad Foothills" } },
	[6359]  = { name = "Firefin Snapper",            rarity = 3, water = "coastal",
	            zones = { "Tanaris", "Stranglethorn Vale", "Dustwallow Marsh" } },
	[6360]  = { name = "Steelscale Crushfish",       rarity = 3, water = "coastal" },
	[4603]  = { name = "Raw Spotted Yellowtail",     rarity = 2, water = "coastal",
	            zones = { "Tanaris", "The Hinterlands", "Azshara" } },
	[13754] = { name = "Raw Glossy Mightfish",       rarity = 3, water = "coastal",
	            zones = { "Tanaris", "Azshara", "Feralas" } },
	[13893] = { name = "Large Raw Mightfish",        rarity = 4, water = "coastal" },
	[13888] = { name = "Darkclaw Lobster",           rarity = 3, water = "coastal",
	            zones = { "Azshara", "Tanaris" } },
	[13422] = { name = "Stonescale Eel",             rarity = 4, water = "coastal",
	            zones = { "Tanaris", "Azshara", "Stranglethorn Vale" } },
	[13756] = { name = "Raw Summer Bass",            rarity = 3, water = "coastal" },
	[13755] = { name = "Winter Squid",               rarity = 3, water = "inland",
	            zones = { "Moonglade", "Winterspring", "Felwood" } },
	-- trophy "X Pound" - rare off-hand trophies
	[6292]  = { name = "10 Pound Mud Snapper",       rarity = 4, water = "inland" },
	[6294]  = { name = "12 Pound Mud Snapper",       rarity = 4, water = "inland" },
	[6295]  = { name = "15 Pound Mud Snapper",       rarity = 4, water = "inland" },
	[6300]  = { name = "17 Pound Catfish",           rarity = 4, water = "inland" },
	[6301]  = { name = "19 Pound Catfish",           rarity = 4, water = "inland" },
	[13782] = { name = "22 Pound Catfish",           rarity = 4, water = "inland" },
	[13783] = { name = "26 Pound Catfish",           rarity = 4, water = "inland" },
	[13784] = { name = "32 Pound Catfish",           rarity = 4, water = "inland" },
	[13787] = { name = "34 Pound Redgill",           rarity = 4, water = "inland" },
	[13788] = { name = "37 Pound Redgill",           rarity = 4, water = "inland" },
	[13789] = { name = "42 Pound Redgill",           rarity = 4, water = "inland" },
	[13790] = { name = "45 Pound Redgill",           rarity = 4, water = "inland" },
	[13791] = { name = "52 Pound Redgill",           rarity = 4, water = "inland" },
	[13801] = { name = "15 Pound Salmon",            rarity = 4, water = "inland" },
	[13802] = { name = "18 Pound Salmon",            rarity = 4, water = "inland" },
	[13803] = { name = "22 Pound Salmon",            rarity = 4, water = "inland" },
	[13804] = { name = "25 Pound Salmon",            rarity = 4, water = "inland" },
	[13805] = { name = "29 Pound Salmon",            rarity = 4, water = "inland" },
	[13777] = { name = "7 Pound Lobster",            rarity = 4, water = "coastal" },
	[13778] = { name = "9 Pound Lobster",            rarity = 4, water = "coastal" },
	[13779] = { name = "12 Pound Lobster",           rarity = 4, water = "coastal" },
	[13780] = { name = "15 Pound Lobster",           rarity = 4, water = "coastal" },
	[13781] = { name = "19 Pound Lobster",           rarity = 4, water = "coastal" },
	[13785] = { name = "21 Pound Lobster",           rarity = 4, water = "coastal" },
	[13786] = { name = "22 Pound Lobster",           rarity = 4, water = "coastal" },
	[14017] = { name = "40 Pound Yellowtail",        rarity = 4, water = "coastal" },
	[14018] = { name = "47 Pound Yellowtail",        rarity = 4, water = "coastal" },
	[14019] = { name = "53 Pound Yellowtail",        rarity = 4, water = "coastal" },
	[14020] = { name = "59 Pound Yellowtail",        rarity = 4, water = "coastal" },
	[14021] = { name = "68 Pound Yellowtail",        rarity = 4, water = "coastal" },
	[13894] = { name = "70 Pound Mightfish",         rarity = 5, water = "coastal" },
	[13896] = { name = "85 Pound Mightfish",         rarity = 5, water = "coastal" },
	[13917] = { name = "103 Pound Mightfish",        rarity = 5, water = "coastal" },
	-- bloated - fish with treasure inside
	[6643]  = { name = "Bloated Smallfish",          rarity = 2, water = "inland" },
	[6644]  = { name = "Bloated Mud Snapper",        rarity = 2, water = "inland" },
	[6645]  = { name = "Bloated Oily Blackmouth",    rarity = 2, water = "coastal" },
	[6647]  = { name = "Bloated Catfish",            rarity = 2, water = "inland" },
	[8366]  = { name = "Bloated Trout",              rarity = 2, water = "inland" },
	[13881] = { name = "Bloated Redgill",            rarity = 3, water = "inland" },
	[13891] = { name = "Bloated Salmon",             rarity = 3, water = "inland" },
	[13895] = { name = "Bloated Mightfish",          rarity = 3, water = "coastal" },
	[14022] = { name = "Bloated Yellowtail",         rarity = 3, water = "coastal" },
	-- special / quest
	[34484] = { name = "Old Ironjaw",                rarity = 5, water = "inland",
	            zones = { "Ironforge" } },
	[34486] = { name = "Old Crafty",                 rarity = 5, water = "inland",
	            zones = { "Orgrimmar" } },
	[12238] = { name = "Darkshore Grouper",          rarity = 2, water = "coastal",
	            zones = { "Darkshore" } },
	[27388] = { name = "Mr. Pinchy",                 rarity = 5, water = "inland" },
}

-- estimated vendor value (copper) per rarity - vendor prices are not
-- per-item known on this client; approximation for logbook totals.
Data.VENDOR = { 4, 8, 15, 40, 100 }

function Data:Vendor(itemID)
	return self.VENDOR[self:Rarity(itemID)] or 1
end

function Data:Rarity(itemID)
	local s = self.fish[itemID]
	return (s and s.rarity) or 1
end

function Data:DisplayName(itemID, linkName)
	local s = self.fish[itemID]
	if s then return linkName or s.name end
	return linkName or "Unknown Fish"
end

-- fishing gear catalog: poles, outfit, lures. Per item: slot, +skill
-- bonus, source. GearSwap uses the "pole" entries for best-pole-in-bags.
F.Gear = {
	items = {
		-- hengels
		{ id = 6256,  name = "Fishing Pole",                    slot = "pole", bonus = 0 },
		{ id = 12225, name = "Blump Family Fishing Pole",       slot = "pole", bonus = 3 },
		{ id = 6365,  name = "Strong Fishing Pole",             slot = "pole", bonus = 5 },
		{ id = 6366,  name = "Darkwood Fishing Pole",           slot = "pole", bonus = 15 },
		{ id = 6367,  name = "Big Iron Fishing Pole",           slot = "pole", bonus = 20 },
		{ id = 19022, name = "Nat Pagle's Extreme Angler FC-5000", slot = "pole", bonus = 25 },
		{ id = 19970, name = "Arcanite Fishing Pole",           slot = "pole", bonus = 40 },
		-- uitrusting
		{ id = 19972, name = "Lucky Fishing Hat",               slot = "head", bonus = 5 },
		{ id = 19969, name = "Nat Pagle's Extreme Anglin' Boots", slot = "feet", bonus = 5 },
		{ id = 19971, name = "High Test Eternium Fishing Line", slot = "line", bonus = 5 },
		-- lokaas (10 min buff op hengel)
		{ id = 6529,  name = "Shiny Bauble",                    slot = "lure", bonus = 25 },
		{ id = 6813,  name = "Aquadynamic Fish Lens",           slot = "lure", bonus = 50 },
		{ id = 6530,  name = "Nightcrawlers",                   slot = "lure", bonus = 50 },
		{ id = 6532,  name = "Bright Baubles",                  slot = "lure", bonus = 75 },
		{ id = 6533,  name = "Aquadynamic Fish Attractor",      slot = "lure", bonus = 100 },
		{ id = 7307,  name = "Flesh Eating Worm",               slot = "lure", bonus = 75 },
	},
	-- gearset-slots die de swap ondersteunt (inventory-slot ids)
	slots = {
		{ key = "pole",  inv = 16 },
		{ key = "head",  inv = 1 },
		{ key = "hands", inv = 10 },
		{ key = "feet",  inv = 8 },
	},
}

-- zone-gids per fishing-skill bracket (classic junk-free drempels):
-- onder de "safe" skill van een zone vang je er vooral junk.
F.Guide = {
	brackets = {
		{ lo = 1,   hi = 75,
			zones = { "Elwynn Forest", "Dun Morogh", "Teldrassil", "Durotar", "Mulgore", "Tirisfal Glades" } },
		{ lo = 75,  hi = 150,
			zones = { "Westfall", "Loch Modan", "Darkshore", "Silverpine Forest", "The Barrens", "Redridge Mountains" } },
		{ lo = 150, hi = 225,
			zones = { "Ashenvale", "Hillsbrad Foothills", "Stonetalon Mountains", "Duskwood", "Wetlands" } },
		{ lo = 225, hi = 300,
			zones = { "Stranglethorn Vale", "Arathi Highlands", "Desolace", "Dustwallow Marsh", "Tanaris", "Feralas", "The Hinterlands" } },
		{ lo = 300, hi = 375,
			zones = { "Azshara", "Felwood", "Un'Goro Crater", "Winterspring", "Eastern Plaguelands" } },
	},
}

-- junk-free min-skill van een zone (nil = onbekend/zone niet in gids)
function F.Guide:ZoneMin(zone)
	if not self.zoneMin then
		self.zoneMin = {}
		for _, b in ipairs(self.brackets) do
			for _, z in ipairs(b.zones) do
				self.zoneMin[z] = self.zoneMin[z] or b.lo
			end
		end
	end
	return self.zoneMin[zone]
end
