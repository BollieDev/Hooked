--[[ Hooked — Modules\Comms.lua
     P2P leaderboard-sync via addon-berichten (gilde + party).
     Werkt alleen tussen spelers die Hooked draaien. Trust-based,
     zelfde aanname als Tallystone-comms.
     Format:  H1|season|points|rarity|bestStreak
     Event:   E1|name|ts|where
     Trophy:  T1|itemID|rarity|name
]]

local Comms = Hooked:Register("Comms")
Comms.deps = { "DB", "EventBus", "Leaderboard" }

local PREFIX = "HOOKED"
local THROTTLE = 30  -- sec tussen broadcasts
local PERIODIC = 300 -- elke 5 min ook zonder wijziging

function Comms:OnEnable(addon)
	self.db  = addon:Get("DB")
	self.bus = addon:Get("EventBus")
	self.lb  = addon:Get("Leaderboard")
	self.lastSend = 0
	self.pendingJoin = 5 -- eerste broadcast ~5 s na boot

	self.bus:On("CATCH",         function() self:MaybeBroadcast() end)
	self.bus:On("TROPHY_CAUGHT", function(_, c) self:AnnounceTrophy(c) end)
	self.ready = true
end

function Comms:Serialize()
	local row = self.lb:SelfRow()
	return strjoin("|", "H1", row.season or 0, row.points or 0,
		row.rarity or 0, row.streak or 0, row.catches or 0)
end

function Comms:MaybeBroadcast()
	if not self.db:Settings().comms.guild then return end
	local now = GetTime()
	if now - self.lastSend < THROTTLE then return end
	self.lastSend = now
	if IsInGuild() then
		C_ChatInfo.SendAddonMessage(PREFIX, self:Serialize(), "GUILD")
	elseif IsInGroup() then
		C_ChatInfo.SendAddonMessage(PREFIX, self:Serialize(), "PARTY")
	end
end

function Comms:AnnounceTrophy(c)
	if not self.db:Settings().comms.guild then return end
	local msg = strjoin("|", "T1", c.itemID or 0, c.rarity or 0, c.name or "?")
	if IsInGuild() then
		C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
	end
end

-- community-event naar de guild sturen
function Comms:AnnounceEvent(name, ts, where)
	if not self.db:Settings().comms.guild then return end
	local msg = strjoin("|", "E1", name or "?", tostring(ts or 0), where or "")
	if IsInGuild() then
		C_ChatInfo.SendAddonMessage(PREFIX, msg, "GUILD")
	end
end

function Comms:OnMessage(msg, sender)
	local v = { strsplit("|", msg) }
	if v[1] == "H1" then
		local peers = self.db:Peers()
		peers[sender] = {
			season = tonumber(v[2]),
			points = tonumber(v[3]) or 0, rarity = tonumber(v[4]) or 0,
			streak = tonumber(v[5]) or 0, catches = tonumber(v[6]) or 0,
			seen = time(),
		}
		self.bus:Fire("PEERS_UPDATED")
	elseif v[1] == "T1" then
		self.bus:Fire("PEER_TROPHY", {
			sender = sender, itemID = tonumber(v[2]),
			rarity = tonumber(v[3]) or 0, name = v[4],
		})
	elseif v[1] == "E1" then
		-- inkomend community-event: opslaan met afzender, niet heruitzenden
		local ev = Hooked:Get("FishEvents")
		if ev then
			ev:Add(v[2], tonumber(v[3]), v[4], sender, true)
			self.bus:Fire("EVENT_UPDATED")
		end
	end
end

-- ---- registratie op file-scope ----------------------------------------------
local bus = Hooked:Get("EventBus")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
	C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
bus:OnGameEvent("CHAT_MSG_ADDON", function(_, prefix, msg, channel, sender)
	if prefix == PREFIX and Comms.ready then Comms:OnMessage(msg, sender) end
end)

-- Periodieke + eerste broadcast (poll-accumulator; RegisterEvent hoeft niet)
local acc = 0
bus:OnPoll(function(dt)
	if not Comms.ready then return end
	acc = acc + dt
	if Comms.pendingJoin and acc >= Comms.pendingJoin then
		Comms.pendingJoin = nil
		Comms.lastSend = 0
		Comms:MaybeBroadcast()
	elseif acc >= PERIODIC then
		acc = 0
		Comms.lastSend = 0
		Comms:MaybeBroadcast()
	end
end)
