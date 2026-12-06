--[[ Hooked — Data\BountyDefs.lua
     Template-pools voor daily/weekly/monthly bounties.
     Bounties.lua trekt hier deterministisch uit via een ge-seedde PRNG,
     zodat iedereen op dezelfde dag/week/maand dezelfde taken heeft.

     kind-velden (geëvalueerd door Modules\Bounties.lua):
       species      {species=itemID, n}                    vang N× die soort
       speciesZone  {species=itemID, zone="Zone", n}       vang N× soort in zone
       perfect      {n}                                    land N perfect catches
       streak       {n, times}                             bereik N× perfect-streak van len
       combo        {n}                                    bereik een combo van N
       nightCatch   {n}                                    vang N vissen 21:00–06:00
       zoneVariety  {n}                                    vang in N verschillende zones
       count        {n}                                    vang N vissen totaal
]]

local Defs = Hooked:Register("BountyDefs")

Defs.daily = {
	{ id = "d_species",   kind = "species",    nMin = 4,  nMax = 10 },
	{ id = "d_speczone",  kind = "speciesZone", nMin = 3, nMax = 8, },
	{ id = "d_perfect",   kind = "perfect",    nMin = 3,  nMax = 8, },
	{ id = "d_night",     kind = "nightCatch", nMin = 5,  nMax = 10 },
	{ id = "d_count",     kind = "count",      nMin = 10, nMax = 20 },
	{ id = "d_combo",     kind = "combo",      nMin = 8,  nMax = 15 },
	{ id = "d_zones",     kind = "zoneVariety", nMin = 2, nMax = 3, },
}

Defs.weekly = {
	{ id = "w_zones",     kind = "zoneVariety", nMin = 4,  nMax = 8, },
	{ id = "w_streak",    kind = "streak",     nMin = 10, nMax = 15, times = 2 },
	{ id = "w_streak2",   kind = "streak",     nMin = 15, nMax = 20, times = 3 },
	{ id = "w_perfect",   kind = "perfect",    nMin = 30, nMax = 50 },
	{ id = "w_combo",     kind = "combo",      nMin = 20, nMax = 30 },
	{ id = "w_species",   kind = "species",    nMin = 15, nMax = 30 },
}

Defs.monthly = {
	{ id = "m_count",     kind = "count",      nMin = 200, nMax = 400 },
	{ id = "m_night",     kind = "nightCatch", nMin = 150, nMax = 250 },
	{ id = "m_perfect",   kind = "perfect",    nMin = 200, nMax = 350 },
	{ id = "m_zones",     kind = "zoneVariety", nMin = 15, nMax = 25 },
}

Defs.COUNT = { daily = 3, weekly = 2, monthly = 1 }
