--[[ Hooked — Modules\Combo.lua
     Combo & perfect-tracking.
     Combo:   +1 per gevangen vis; miss (channel zonder loot) → reset.
     Multiplier: combo ≥ 5 → ×2 · ≥ 15 → ×5 · ≥ 30 → ×10
     Perfect:  reaction ≤ 0.5 s → perfect-streak + indicator.
]]

local Combo = Hooked:Register("Combo")
Combo.deps = { "DB", "EventBus" }

local MULT_TIERS = { { 5, 2 }, { 15, 5 }, { 30, 10 } }

function Combo:OnEnable(addon)
	self.db  = addon:Get("DB")
	self.bus = addon:Get("EventBus")
	self.combo = 0
	self.perfectStreak = 0

	self.bus:On("CATCH", function(_, c) self:OnCatch(c) end)
	self.bus:On("FISH_MISS", function() self:OnMiss() end)
end

function Combo:Mult()
	local m = 1
	for _, t in ipairs(MULT_TIERS) do
		if self.combo >= t[1] then m = t[2] end
	end
	return m
end

function Combo:OnCatch(c)
	self.combo = self.combo + 1
	if c.perfect then
		self.perfectStreak = self.perfectStreak + 1
		local t = self.db:Totals()
		t.perfects = t.perfects + 1
		if self.perfectStreak > (t.bestPerfectStreak or 0) then
			t.bestPerfectStreak = self.perfectStreak
		end
		self.bus:Fire("PERFECT_CATCH", { streak = self.perfectStreak, reaction = c.reaction })
	else
		self.perfectStreak = 0
	end
	local t = self.db:Totals()
	if self.combo > (t.bestCombo or 0) then t.bestCombo = self.combo end
	self.bus:Fire("COMBO_CHANGED", {
		combo = self.combo, mult = self:Mult(),
		perfectStreak = self.perfectStreak,
	})
end

function Combo:OnMiss()
	if self.combo > 0 then
		self.bus:Fire("COMBO_BROKEN", { combo = self.combo })
	end
	self.combo = 0
	self.perfectStreak = 0
	self.bus:Fire("COMBO_CHANGED", { combo = 0, mult = 1, perfectStreak = 0 })
end
