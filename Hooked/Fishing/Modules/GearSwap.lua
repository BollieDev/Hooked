--[[ Hooked 2.0 - Tools/Fishing/Modules/GearSwap.lua
     GearSet-builder: save a fishing set (pole/head/hands/feet) and swap
     in on FISH_MODE on, back on off. EquipItemByName is unprotected but
     combat-guarded - out-of-combat only, deferred restore on regen.
     Lure is NOT in the swap (it's a use-item on the pole).
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local GS = {}; F.GearSwap = GS

-- inventory-slot mapping (same order as F.Gear.slots)
local SLOTS = { pole = 16, head = 1, hands = 10, feet = 8 }
local EQUIP_LOC = { head = "INVTYPE_HEAD", hands = "INVTYPE_HAND", feet = "INVTYPE_FEET" }
local ITEM_CACHE = {}

local function itemName(id)
	if not id then return nil end
	if ITEM_CACHE[id] then return ITEM_CACHE[id] end
	local n = Hooked:ItemName(id)
	if n then ITEM_CACHE[id] = n end
	return n
end
GS.itemName = itemName

function GS:Init()
	self.prev = nil     -- { [slotKey] = itemID } before the swap
	ev:On("FISH_MODE", function(_, on)
		if on then self:SwapIn() else self:SwapOut() end
	end)
end

-- find a pole: gearSet.pole wins; else the best catalog pole in bags,
-- else any weapon with the fishing-pole subclass (custom server ids).
function GS:FindPole()
	if not (C_Container and C_Container.GetContainerNumSlots) then return nil end
	local catalog = {}
	for _, it in ipairs(F.Gear and F.Gear.items or {}) do
		if it.slot == "pole" and it.id then catalog[it.id] = it.bonus or 0 end
	end
	local sub = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
	local POLE_SUB = LE_ITEM_WEAPON_FISHINGPOLE or 14
	local best, bestBonus, any
	for bag = 0, 5 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local id = C_Container.GetContainerItemID(bag, slot)
			if id then
				local b = catalog[id]
				if b and (not bestBonus or b > bestBonus) then
					best, bestBonus = id, b
				elseif not any and sub then
					local ok, subID = pcall(function()
						return select(7, sub(id))
					end)
					if ok and subID == POLE_SUB then any = id end
				end
			end
		end
	end
	return best or any
end

function GS:Set()
	return F:Settings().gearSet or {}
end

function GS:SetSlot(key, itemID)
	local s = F:Settings()
	s.gearSet = s.gearSet or {}
	s.gearSet[key] = itemID
	Hooked.DB:FlushToVault()
end

-- fill a slot with what you're wearing now
function GS:CaptureFromEquipped(key)
	local inv = SLOTS[key]
	if not inv or not GetInventoryItemID then return nil end
	local id = GetInventoryItemID("player", inv)
	if id then self:SetSlot(key, id) end
	return id
end

-- capture every equipped slot into the gear set (page button)
function GS:CaptureAll()
	local n = 0
	for key in pairs(SLOTS) do
		if self:CaptureFromEquipped(key) then n = n + 1 end
	end
	return n
end

-- weapon slots snapshotted on every mode-on: a fishing pole is 2H, so
-- equipping it bumps the offhand to bags - only a saved pair can put
-- mainhand + offhand (or a two-hander) back on mode-off.
local WEAPON_SLOTS = { 16, 17 }

-- equip: first itemID (documented ItemInfo), then the name as fallback -
-- which form the client accepts differs; double call is harmless.
local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
local function doEquip(itemID, inv)
	if not (equip and itemID and inv) then return end
	pcall(equip, itemID, inv)
	local n = itemName(itemID)
	if n then pcall(equip, n, inv) end
end

-- original slot was EMPTY -> the fishing gear must come off, not be
-- replaced. Pick it onto the cursor and park it in the first free bag
-- (PutItemInBag wants the bag's inventory id 20-23; try container ids
-- too, client variants differ). ClearCursor returns it to the slot.
local BAG_IDS = { 20, 21, 22, 23, 0, 1, 2, 3, 4 }
local function tryUnequip(inv)
	if not (PickupInventoryItem and GetCursorInfo) then return end
	if InCombatLockdown and InCombatLockdown() then return end
	PickupInventoryItem(inv)
	if GetCursorInfo() == nil then return end -- slot was already empty
	for _, bag in ipairs(BAG_IDS) do
		pcall(PutItemInBag, bag)
		if GetCursorInfo() == nil then return end
	end
	if ClearCursor then pcall(ClearCursor) end
end

function GS:SwapIn()
	if InCombatLockdown and InCombatLockdown() then return end
	if not equip then return end
	self.weapons = {}
	for _, inv in ipairs(WEAPON_SLOTS) do
		self.weapons[inv] = GetInventoryItemID
			and GetInventoryItemID("player", inv) or nil
	end
	local s = F:Settings()
	local set = s.gearSet or {}
	self.prev = {}
	local function swap(key, itemID)
		local inv = SLOTS[key]
		if inv and itemID then
			self.prev[key] = GetInventoryItemID("player", inv)
			doEquip(itemID, inv)
		end
	end
	-- the pole is the core of fish mode: always swap (autoSwap gates only
	-- the extra gear slots). gearSet.pole wins, else best pole in bags.
	swap("pole", set.pole or self:FindPole())
	if s.autoSwap then
		for key, itemID in pairs(set) do
			if key ~= "pole" then swap(key, itemID) end
		end
	end
end

function GS:SwapOut()
	if InCombatLockdown and InCombatLockdown() then
		self.restorePending = true
		return
	end
	-- prev holds only what actually swapped - no autoSwap gate needed
	if self.prev then
		for key, oldID in pairs(self.prev) do
			local inv = SLOTS[key]
			if inv then
				if oldID then doEquip(oldID, inv) else tryUnequip(inv) end
			end
		end
		self.prev = nil
	end
	-- restore weapons after the gear-set slots so slot 16/17 always end
	-- on the snapshot (covers the bumped offhand a gear-set swap missed)
	if self.weapons then
		for _, inv in ipairs(WEAPON_SLOTS) do
			local id = self.weapons[inv]
			if id then doEquip(id, inv) else tryUnequip(inv) end
		end
		self.weapons = nil
	end
end

-- combat end -> do the deferred restore (file scope, Camelot)
ev:OnGameEvent("PLAYER_REGEN_ENABLED", function()
	if GS.restorePending then
		GS.restorePending = false
		GS:SwapOut()
	end
end)
