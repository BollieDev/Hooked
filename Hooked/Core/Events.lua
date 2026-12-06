--[[ Hooked 2.0 - Core/Events.lua
     Internal pub/sub + shared game-event dispatcher (same model as Hooked).
     Internal:  ev:On("CATCH", fn) / ev:Fire("CATCH", ...)
     Game:      ev:OnGameEvent("LOOT_READY", fn) - one frame for the whole
                toolkit, plugins included.

     Camelot rules (empirical, from Tallystone/Hooked):
      - RegisterEvent MUST be called directly - via pcall it gets blocked
        as "untainted-required" (allowed: file scope, direct).
      - RegisterEventCallback is forbidden for addon code, period.
      - Register at file scope only, never inside event/timer callbacks.
]]

local ev = Hooked:Register("Events")

ev.handlers = {}

function ev:On(event, fn)
	assert(type(fn) == "function")
	self.handlers[event] = self.handlers[event] or {}
	table.insert(self.handlers[event], fn)
end

function ev:Fire(event, ...)
	for _, fn in ipairs(self.handlers[event] or {}) do
		local ok, err = pcall(fn, event, ...)
		if not ok then
			Hooked:Print("|cFFFF4444event %s handler error: %s|r", event, err)
		end
	end
end

-- Game events via one shared frame; handlers get (event, ...) as payload.
ev.gameFrame = CreateFrame("Frame")
ev.gameFrame:SetScript("OnEvent", function(_, event, ...)
	ev:Fire("GAME:" .. event, ...)
end)

ev.registered = {}

function ev:RegisterGameEvent(event)
	if self.registered[event] then return end
	if C_EventUtils and C_EventUtils.IsEventValid
		and not C_EventUtils.IsEventValid(event) then
		Hooked:Print("|cFFFF8800unknown event: " .. tostring(event) .. "|r")
		return
	end
	self.registered[event] = true
	self.gameFrame:RegisterEvent(event) -- direct, no pcall (Camelot)
end

function ev:OnGameEvent(event, fn)
	self:RegisterGameEvent(event)
	self:On("GAME:" .. event, fn)
end

-- Polling hook (5 Hz) for trackers without an event
local pollAcc, pollFns = 0, {}
ev.gameFrame:SetScript("OnUpdate", function(_, dt)
	pollAcc = pollAcc + dt
	if pollAcc < 0.2 then return end
	pollAcc = 0
	for _, fn in ipairs(pollFns) do pcall(fn, 0.2) end
end)

function ev:OnPoll(fn)
	pollFns[#pollFns + 1] = fn
end

-- Repaint hooks for modules deferring protected UI calls (Show/Hide/SetShown,
-- SetPoint on secure frames) during combat: ev:OnRegen(fn) runs pcall'd as
-- soon as combat ends.
ev.regenFns = {}
function ev:OnRegen(fn)
	assert(type(fn) == "function")
	self.regenFns[#self.regenFns + 1] = fn
end
ev:RegisterGameEvent("PLAYER_REGEN_ENABLED")
ev:On("GAME:PLAYER_REGEN_ENABLED", function()
	for _, fn in ipairs(ev.regenFns) do pcall(fn) end
end)
