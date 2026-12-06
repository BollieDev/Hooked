--[[ Hooked 2.0 - Tools/Fishing/Modules/Audio.lua
     Fishing audio: audio focus (CVar ducking) during fish mode + miss
     sting / win jingle. The old addon routed these through a core Audio
     service; Hooked has none, so Focus/Play live here - same
     behaviour, one place.

     Focus: save Sound CVars, apply "listen closely" levels (bobber/SFX
     stays loud, music+ambience duck), restore on leave/combat/logout.
]]

local F = Hooked:Get("Fishing")
local ev = Hooked:Get("Events")
local Audio = {}; F.Audio = Audio

local DIR = "Interface\\AddOns\\Hooked\\Sounds\\Fishing\\"

Audio.MISS_SOUNDS = { "off", "sadtrombone", "ohno", "fail", "noluck", "failure" }
local MISS_FILES = {
	sadtrombone = DIR .. "miss-sadtrombone.mp3",
	ohno        = DIR .. "miss-ohno.mp3",
	fail        = DIR .. "miss-fail.mp3",
	noluck      = DIR .. "miss-noluck.mp3",
	failure     = DIR .. "miss-failure.mp3",
}

Audio.WIN_SOUNDS = { "off", "winner", "winning", "luckydrums", "bonus" }
local WIN_FILES = {
	winner     = DIR .. "win-winner.mp3",
	winning    = DIR .. "win-winning.mp3",
	luckydrums = DIR .. "win-luckydrums.mp3",
	bonus      = DIR .. "win-bonus.mp3",
}

local getCVar = C_CVar and C_CVar.GetCVar or GetCVar
local setCVar = C_CVar and C_CVar.SetCVar or SetCVar
local CVARS = { "Sound_MusicVolume", "Sound_SFXVolume",
	"Sound_AmbienceVolume", "Sound_MasterVolume" }

Audio.focused = false
local saved

function Audio:Enter()
	local s = F:Settings()
	if not s.audioFocus then return end
	if self.focused or not setCVar then return end
	self.focused = true
	saved = {}
	for _, c in ipairs(CVARS) do saved[c] = getCVar and getCVar(c) or nil end
	setCVar("Sound_MusicVolume", s.musicVol or 0.05)
	setCVar("Sound_SFXVolume", s.sfxVol or 1.0)
	setCVar("Sound_AmbienceVolume", s.ambVol or 0.2)
end

function Audio:Leave()
	if not self.focused then return end
	self.focused = false
	for c, v in pairs(saved or {}) do
		if v then pcall(setCVar, c, v) end
	end
	saved = nil
end

local function play(path)
	if not path or not PlaySoundFile then return false end
	local ok, willPlay = pcall(PlaySoundFile, path, "Master")
	return ok and willPlay and true or false
end

local MISS_KEYS = { "sadtrombone", "ohno", "fail", "noluck", "failure" }
local WIN_KEYS  = { "winner", "winning", "luckydrums", "bonus" }

-- Loser sting on a miss. s.missSound picks the pack or "random";
-- "off"/missing file falls back to a soft Blizzard 'no'.
function Audio:PlayMiss(preview)
	local s = F:Settings()
	local id = preview or s.missSound or "sadtrombone"
	-- real miss: not always - configurable chance (default 15%)
	if not preview and math.random(100) > (s.missChance or 15) then return end
	if id == "random" then id = MISS_KEYS[math.random(#MISS_KEYS)] end
	if not play(MISS_FILES[id]) and id ~= "off" and PlaySound then
		pcall(PlaySound, 8455) -- IG_QUEST_FAILED-ish soft 'no'
	end
end

-- Jingle per-rarity chance: s.winChance[1..4] for common/uncommon/rare/
-- epic (quality clamps: <=1 common, >=4 epic). Defaults 0/25/60/100.
-- s.winSound picks the pack or "random".
function Audio:PlayWin(preview, rarity)
	local s = F:Settings()
	if not preview then
		local wc = s.winChance or {}
		local r = math.max(1, math.min(4, rarity or 1))
		if math.random(100) > (wc[r] or 0) then return end
	end
	local id = preview or s.winSound or "winner"
	if id == "random" then id = WIN_KEYS[math.random(#WIN_KEYS)] end
	play(WIN_FILES[id])
end

function Audio:Init()
	-- audio focus follows fish MODE, not the cast: while zen mode is on,
	-- music/ambience stay ducked (SFX keeps the bobber audible)
	ev:On("FISH_MODE", function(_, on)
		if on then self:Enter() else self:Leave() end
	end)
	-- combat unducks audio globally; if a fight ends while fish mode is
	-- still on, re-duck for the rest of it
	ev:OnGameEvent("PLAYER_REGEN_ENABLED", function()
		if F.Engine and F.Engine.mode then self:Enter() end
	end)
	ev:On("FISH_MISS", function() self:PlayMiss() end)
	ev:On("CATCH", function(_, e)
		self:PlayWin(nil, e and e.rarity)
	end)
end

-- safety: never leave user volumes dimmed (file scope, Camelot)
ev:OnGameEvent("PLAYER_LOGOUT", function() Audio:Leave() end)
ev:OnGameEvent("PLAYER_REGEN_DISABLED", function() Audio:Leave() end)
