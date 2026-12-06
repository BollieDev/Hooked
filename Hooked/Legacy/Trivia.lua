--[[ Hooked! — Data\Trivia.lua
     Vis-weetjes voor de chat, getoond na een vangst (25% kans).
     byItem[itemID] heeft voorrang op een algemene trivia — per soort
     cyclend zodat dezelfde vis niet telkens hetzelfde feitje geeft.
]]

local Trivia = Hooked:Register("Trivia")
Trivia.deps = { "DB" }

function Trivia:OnEnable(addon)
	self.db = addon:Get("DB")
end

-- per-soort feitjes, gecycled per itemID
Trivia.byItem = {
	[6522] = { -- Deviate Fish
		"Deviate Fish can turn you into a pirate or a ninja. Savory Deviate Delight is one of the oldest disguises in the game.",
		"Deviate Fish swim near the Wailing Caverns. Nobody ever explained what they deviated from.",
	},
	[13759] = { -- Raw Nightfin Snapper
		"Nightfin Snapper only bite at night. Nightfin Soup has kept more healers alive than most priests.",
	},
	[13760] = { -- Raw Sunscale Salmon
		"Sunscale Salmon bite during the day and make the best Strength food a fisher can cook.",
	},
	[13422] = { -- Stonescale Eel
		"Stonescale Eels are worth more as alchemy oil than as dinner.",
	},
	[13755] = { -- Winter Squid
		"Winter Squid only appear in the cold months. When summer comes, the bass take over.",
	},
	[13756] = { -- Raw Summer Bass
		"Summer Bass only bite in the warm months. They winter somewhere nicer than you do.",
	},
	[6358] = { -- Oily Blackmouth
		"Oily Blackmouth is mostly caught for the oil. The fish itself is an acquired taste.",
	},
	[6359] = { -- Firefin Snapper
		"Firefin Snapper oil makes fire resistance potions. The fish did not volunteer.",
	},
	[6299] = { -- Sickly Looking Fish
		"A Sickly Looking Fish is technically a catch. Technically.",
	},
	[13888] = { -- Darkclaw Lobster
		"Darkclaw Lobster pinch. You have been warned.",
	},
	[21071] = { -- Raw Sagefish
		"Sagefish restore mana. Casters have known this since before it was cool.",
	},
	[13890] = { -- Plated Armorfish
		"The Plated Armorfish is so tough that even the fish vendors are afraid of it.",
	},
}

-- algemene vissen-weetjes
Trivia.generic = {
	"Nat Pagle has lost more fishing rods than most anglers have owned.",
	"In vanilla, fishing was the only way to summon Gahz'ranka in Zul'Gurub.",
	"Pools of fish sparkle. If a pool sparkles, the fish are home.",
	"Your bobber splashes on a sound channel. Trust your ears, not your eyes.",
	"Fishing skill rises with every catch, no matter the zone. Even a sickly fish counts.",
	"The best time to fish is while the raid is still forming anyway.",
	"A fisherman never blames the rod. He blames the lure.",
	"Old Crafty haunts Orgrimmar and Old Ironjaw haunts Ironforge. Both are still winning.",
	"Darkshore and the Barrens share fish, but not fishing stories.",
	"Some of the rarest catches in Azeroth hide in the middle of capital cities.",
	"Fishermen measure time in casts, not in minutes.",
	"The fish that got away is always at least two stars rarer than it was.",
}

-- interne cycle-teller per itemID
Trivia.cursor = {}

function Trivia:Fact(itemID)
	local list = itemID and self.byItem[itemID]
	if list and #list > 0 then
		local i = (self.cursor[itemID] or 0) % #list + 1
		self.cursor[itemID] = i
		return list[i]
	end
	-- willekeurige generic; niet twee keer dezelfde achter elkaar
	local n = #self.generic
	if n == 0 then return nil end
	local i = math.random(n)
	if i == self.cursor._g and n > 1 then i = i % n + 1 end
	self.cursor._g = i
	return self.generic[i]
end

-- % kans op een weetje in de chat na een vangst (instelbaar, default 25)
local bus = Hooked:Get("EventBus")
bus:On("CATCH", function(_, c)
	if not c or not Trivia.db then return end
	local s = Trivia.db:Settings()
	if s.trivia == false then return end
	if math.random(100) > (s.triviaChance or 25) then return end
	local fact = Trivia:Fact(c.itemID)
	if fact then
		Hooked:Print("|cFF9A9A9A" .. Hooked:S("trivia_tag") .. "|r  " .. fact)
	end
end)
