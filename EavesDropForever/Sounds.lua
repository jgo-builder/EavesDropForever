-- Sound cues. Each cue has its own switch and a built-in sound kit.
-- Off by default. PlaySound is used with a SOUNDKIT id.
local _, ns = ...

local KITS = {
  crit = "soundCritKit",
  kill = "soundKillKit",
  interrupt = "soundInterruptKit",
  proc = "soundProcKit",
  lowHealth = "soundLowHealthKit",
  combat = "soundCombatKit",
}

local FLAGS = {
  crit = "soundCrit",
  kill = "soundKill",
  interrupt = "soundInterrupt",
  proc = "soundProc",
  lowHealth = "soundLowHealth",
  combat = "soundCombat",
}

function ns.PlayCue(kind)
  if not ns.On("soundCues") then return end
  local flag = FLAGS[kind]
  if flag and not ns.On(flag) then return end
  local p = ns.Profile()
  local kit = p and p[KITS[kind] or ""] or nil
  kit = tonumber(kit)
  if not kit then return end
  if PlaySound then pcall(PlaySound, kit) end
end

function ns.CycleSound(kind)
  local key = KITS[kind]
  if not key then return end
  local choices = { 856, 857, 850, 851, 841, 8959 }
  local p = ns.Profile()
  local cur = tonumber(p[key]) or choices[1]
  local nextKit = choices[1]
  for i, kit in ipairs(choices) do
    if kit == cur then nextKit = choices[i + 1] or choices[1] break end
  end
  p[key] = nextKit
  if PlaySound then pcall(PlaySound, nextKit) end
end
