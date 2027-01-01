-- Banc d'essai hors jeu du Ray Saber (Lua 5.4+ : /opt/homebrew/bin/lua).
-- Usage, depuis la racine du dépôt : lua dev/test_saber.lua [mod/Contents/mods/PlasmaSaber/42/media]
-- Doit finir par « ALL OK ». Les fonctions du jeu sont simulées : ce test vérifie la logique du mod,
-- pas le comportement du jeu (celui-ci se vérifie en jeu, voir CHANGELOG.md).
-- Faux environnement Project Zomboid, juste assez pour exécuter le mod en solo.
local MOD = arg[1] or "mod/Contents/mods/PlasmaSaber/42/media"
local handlers = {}
Events = setmetatable({}, {__index = function(t, k)
  local e = {Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end, Remove = function() end}
  rawset(t, k, e); return e end})
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end
SandboxVars = { PlasmaSaber = { CellLifeMinutes = 240, HitCost = 0.5, DamageMultiplier = 1.0, LootMultiplier = 1.0 } }
function getDebug() return true end
function isClient() return false end
function isServer() return false end
function getText(k) return k end
local fakeMs = 0
function getTimestampMs() fakeMs = fakeMs + 16; return fakeMs end   -- 0.2.1
function getGameTime() return { getWorldAgeHours = function() return 100.0 end } end
function getTexture(k) return {name=k} end
log = {}
function syncItemActivated() end
function syncItemModData() end
function syncItemFields() end
function sendAddItemToContainer() end
function sendRemoveItemFromContainer() end
CharacterActionAnims = { Craft = "Craft" }
Keyboard = { KEY_APOSTROPHE = 40 }
HaloTextHelper = { addGoodText = function(p, t) print("  HALO+ " .. t) end, addBadText = function(p, t) print("  HALO- " .. t) end }
-- UseDelta de la cellule, lu dans le vrai script de l'objet (comme le jeu : 1 / UseDelta utilisations)
local function scriptUseDelta()
  local f = assert(io.open(MOD .. "/scripts/PlasmaSaber/PSB_Items.txt")); local txt = f:read("a"); f:close()
  local block = assert(txt:match("item SaberCell%s*{(.-)}"), "SaberCell block")
  local v = assert(block:match("UseDelta%s*=%s*([%d%.eE%-]+)"), "UseDelta")
  return tonumber(v)
end
CELL_DELTA = scriptUseDelta()
local nextId = 1
local function newItem(fullType, isWeapon)
  local it = { ft = fullType, id = nextId, md = nil, act = false, weapon = isWeapon, sprite = isWeapon and "PlasmaSaber.Saber" or nil }
  -- utilisations entières, comme DrainableComboItem : charge = uses × UseDelta ; max = floor(1 / UseDelta)
  it.delta = fullType == "PlasmaSaber.SaberCell" and CELL_DELTA or 1
  it.maxUses = math.floor(1 / it.delta + 1e-9)
  it.uses = it.maxUses
  nextId = nextId + 1
  function it:getContainer() return self.container end   -- 0.2.10
  function it:getFullType() return self.ft end
  function it:getID() return self.id end
  function it:hasModData() return self.md ~= nil end
  function it:getModData() self.md = self.md or {}; return self.md end
  function it:isActivated() return self.act end
  function it:setActivated(v) self.act = v end
  -- 0.2.12 : muet pour une arme en 42.23 (HandWeapon : seulement la lampe fixée à l'arme) ; le nom du son reste donné,
  -- lu dans SoundMap du script de l'objet
  function it:playActivateDeactivateSound() end
  function it:getSoundByID(id)
    local f = assert(io.open(MOD .. "/scripts/PlasmaSaber/PSB_Items.txt")); local txt = f:read("a"); f:close()
    return isWeapon and txt:match("SoundMap%s*=%s*" .. id .. "%s+([%w_]+)") or nil
  end
  function it:getWeaponSprite() return self.sprite end
  function it:setWeaponSprite(s) self.sprite = s end
  function it:getDoorDamage() return self._setDoorDamage or 1 end   -- 1 : le script de l'objet
  for _, m in ipairs({"setMinDamage","setMaxDamage","setCriticalChance","setDoorDamage","setTreeDamage","setSwingSound","setZombieHitSound","setImpactSound","setDoorHitSound","setHitFloorSound","setJobType","setJobDelta"}) do
    it[m] = function(self, v) self["_" .. m] = v end
  end
  function it:getCurrentUses() return self.uses end
  function it:setCurrentUses(n) self.uses = n end
  function it:getMaxUses() return self.maxUses end
  function it:getCurrentUsesFloat() return self.uses * self.delta end
  function it:setCurrentUsesFloat(v) v = math.max(0, math.min(1, v)); self.uses = math.floor(v / self.delta + 0.5) end
  function it:getDisplayName() return self.ft end
  function it:isInPlayerInventory() return true end
  function it:getWorldItem() return nil end            -- 0.2.1 : jamais au sol dans ce banc (voir test_sol.lua)
  function it:getName() return self.ft end
  return it
end
function instanceof(o, cls)
  if type(o) ~= "table" then return false end
  if cls == "HandWeapon" then return o.weapon == true end
  if cls == "IsoPlayer" then return o.isPlayer == true end
  if cls == "IsoCarBatteryCharger" then return o.isCharger == true end
  if cls == "IsoObject" then return o.isCharger == true or o.isIsoObject == true end
  if cls == "IsoZombie" then return o.isZombie == true end
  return false
end
function instanceItem(ft) return newItem(ft, ft == "PlasmaSaber.PlasmaSaber") end
local function newList(t) local l = {t = t}; function l:size() return #self.t end; function l:get(i) return self.t[i+1] end; function l:isEmpty() return #self.t == 0 end; return l end
-- joueur
local inv = { items = {} }
function inv:contains(it) for _, x in ipairs(self.items) do if x == it then return true end end return false end
function inv:getItemById(id) for _, x in ipairs(self.items) do if x.id == id then return x end end end
function inv:AddItem(it) table.insert(self.items, it); return it end
function inv:Remove(it) for i, x in ipairs(self.items) do if x == it then table.remove(self.items, i) return end end end
function inv:getAllTypeRecurse(ft) local r = {}; for _, x in ipairs(self.items) do if x.ft == ft then table.insert(r, x) end end; return newList(r) end
local emitter = { playing = {}, plays = 0, refuse = false }
function emitter:isPlaying(n) return self.playing[n] == true end
function emitter:playSound(n)
  self.plays = self.plays + 1
  if player.invisible or self.refuse then print("  emitter play " .. n .. " -> 0 (muted)"); return 0 end
  self.playing[n] = true; print("  emitter play " .. n); return 1000 + self.plays end
function emitter:setVolume(id, v) self.vol = v; print("  emitter volume " .. tostring(id) .. " = " .. v) end
function emitter:stopSoundByName(n) self.playing[n] = nil; print("  emitter stop " .. n) end
function emitter:stopSound(id) self.playing["PSB_Hum"] = nil; self.stoppedId = id; print("  emitter stopSound " .. tostring(id)) end
player = { isPlayer = true, prim = nil, sec = nil, invisible = false, x = 100.5, y = 200.5, z = 0 }
function player:isInvisible() return self.invisible end
function player:getX() return self.x end
function player:getY() return self.y end
function player:getZ() return self.z end
-- émetteur libre du monde (joueur invisible) : son local seulement (playSoundImpl), replacé sur le joueur
local world = { plays = 0, ids = 0 }
local wemit = { playing = {} }
function wemit:playSoundImpl(n, doWorld, parent)
  assert(doWorld == false and parent == nil, "playSoundImpl(nom, false, nil) : son local")
  world.plays = world.plays + 1; world.ids = world.ids + 1
  local id = 5000 + world.ids; self.playing[id] = n; print("  world emitter play " .. n .. " id " .. id); return id end
function wemit:isPlaying(id) return self.playing[id] ~= nil end
function wemit:setPos(x, y, z) self.pos = { x, y, z } end
function wemit:setVolume(id, v) self.vol = v end
function wemit:stopSound(id) self.playing[id] = nil; world.stopped = id; print("  world emitter stopSound " .. id) end
function getWorld() return { getFreeEmitter = function(_, x, y, z) wemit.pos = { x, y, z }; return wemit end } end
function player:getInventory() return inv end
function player:getPrimaryHandItem() return self.prim end
do local H = {}   -- comme le jeu : chaque main qui change déclenche son événement aussitôt
  local ev = { prim = "OnEquipPrimary", sec = "OnEquipSecondary" }
  player.prim, player.sec = nil, nil
  setmetatable(player, { __index = function(_, k) if ev[k] then return H[k] end end,
    __newindex = function(t, k, v) if not ev[k] then rawset(t, k, v) elseif H[k] ~= v then H[k] = v; fire(ev[k], t, v) end end })
end
function player:getSecondaryHandItem() return self.sec end
function player:isHandItem(it) return it == self.prim or it == self.sec end
function player:isDead() return false end
function player:isAsleep() return false end
function player:isDoShove() return self.doShove == true end
function player:getZombieKills() return self.kills or 0 end
function player:setZombieKills(v) self.kills = v end
function player:isLocalPlayer() return true end
function player:getPlayerNum() return 0 end
function player:getEmitter() return emitter end
player.sounds = {}
function player:playSound(n) table.insert(self.sounds, n); print("  player sound " .. n) end
function player:resetEquippedHandsModels() print("  resetEquippedHandsModels") end
function player:isTimedActionInstant() return false end
function getSpecificPlayer(i) return player end
function getNumActivePlayers() return 1 end
-- UI / actions du jeu
ISBaseTimedAction = {}
ISBaseTimedAction.__index = ISBaseTimedAction
function ISBaseTimedAction:derive(name) local c = setmetatable({}, {__index = self}); c.__index = c; c.Type = name; return c end
function ISBaseTimedAction.new(cls, character) return setmetatable({character = character}, cls) end
function ISBaseTimedAction:perform() end
function ISBaseTimedAction:stop() end
function ISBaseTimedAction:getJobDelta() return 0.5 end
function ISBaseTimedAction:setActionAnim() end
local queue = {}
ISTimedActionQueue = { queues = {}, add = function(a) table.insert(queue, a) end }
local function runQueue() while #queue > 0 do local a = table.remove(queue, 1); assert(a:isValid(), "action invalid " .. a.Type); a:start(); a:update(); a:perform(); print("  complete -> " .. tostring(a:complete())) end end
ISContextMenu = {}
local function newMenu() local m = {opts = {}}; function m:addOption(name, target, fn, ...) local o = {name = name, target = target, fn = fn, args = {...}}; table.insert(self.opts, o); return o end; function m:addSubMenu(o, sub) o.sub = sub end; return m end
function ISContextMenu:getNew() return newMenu() end
-- action du jeu « Connecter une batterie » (le mod l'enveloppe)
ISConnectCarBatteryToChargerAction = { complete = function(self)
  self.character:getInventory():Remove(self.battery); self.charger.battery = self.battery; print("  VANILLA connect"); return true end }
ISFixAction = { complete = function() return true end }   -- réparation du jeu (le mod l'enveloppe, 0.2.9)
ISInventoryPaneContextMenu = { onActivateItem = function() print("  VANILLA activate") end, transferIfNeeded = function() end, addToolTip = function() return {} end }
HUMVOL = 100
getFileReader = function() return nil end   -- ModOptions.ini : voir test_reglages.lua
getFileWriter = function() return nil end
PZAPI = { ModOptions = { create = function() return {
  addKeyBind = function(self, id, n, key) return { getValue = function() return key end } end,
  addSlider = function(self, id, n, mn, mx, step, v) return { getValue = function() return HUMVOL end } end } end } }
package.preload["PlasmaSaber/PSB_Core"] = function() dofile(MOD .. "/lua/shared/PlasmaSaber/PSB_Core.lua") end
package.preload["TimedActions/PlasmaSaber/PSB_CellActions"] = function() dofile(MOD .. "/lua/shared/TimedActions/PlasmaSaber/PSB_CellActions.lua") end
for _, n in ipairs({"ISUI/ISInventoryPaneContextMenu", "PZAPI/ModOptions", "TimedActions/ISBaseTimedAction", "TimedActions/ISConnectCarBatteryToChargerAction", "TimedActions/ISFixAction", "Items/ProceduralDistributions"}) do package.preload[n] = function() end end
require "PlasmaSaber/PSB_Core"
require "TimedActions/PlasmaSaber/PSB_CellActions"
dofile(MOD .. "/lua/client/PlasmaSaber/PSB_Client.lua")

local function ticks(n) for i = 1, n do fire("OnPlayerUpdate", player) end end
local function menu(item) local m = newMenu(); fire("OnFillInventoryObjectContextMenu", 0, m, {item}); return m end
local function click(o, ...) o.fn(o.target, table.unpack(o.args)) end

print("== objets")
local saber = inv:AddItem(instanceItem("PlasmaSaber.PlasmaSaber"))
local cell = inv:AddItem(instanceItem("PlasmaSaber.SaberCell")); cell:setCurrentUsesFloat(0.6)
player.prim, player.sec = saber, saber
fire("OnEquipPrimary", player, saber)
print("== allumer sans cellule (touche)")
fire("OnKeyPressed", 40); ticks(10)
print("== menu : insérer")
local m = menu(saber); print("  options: " .. m.opts[1].name .. (m.opts[1].sub and (" > " .. m.opts[1].sub.opts[1].name) or ""))
-- 0.2.14 : l'image d'un mod ne se trouve que par son chemin ; le nom court rendait nil en jeu, et la ligne n'avait pas d'icône
assert(m.opts[1].iconTexture and m.opts[1].iconTexture.name == "media/textures/Item_PSB_SaberCell.png", "insert icon by path")
click(m.opts[1].sub.opts[1]); runQueue()
assert(not inv:contains(cell), "cell should be gone"); print("  charge " .. PlasmaSaber.getCharge(saber))
print("== allumer via le menu du jeu")
ISInventoryPaneContextMenu.onActivateItem(saber, 0); ticks(10)
assert(saber.sprite == "PlasmaSaber.SaberLit" and saber._setMinDamage == 8.5 and saber._setMaxDamage == 8.5, "lit state")
print("== 50 coups")
for i = 1, 50 do fire("OnWeaponHitCharacter", player, {}, saber, 5) end
print("  charge " .. PlasmaSaber.getCharge(saber)); ticks(10)
print("== minutes jusqu'à vide")
local mins = 0
while saber:isActivated() and mins < 1000 do fire("EveryOneMinute"); mins = mins + 1; if mins % 20 == 0 then ticks(10) end end
ticks(10)
print("  éteint après " .. mins .. " minutes, sprite " .. saber.sprite .. ", min dmg " .. saber._setMinDamage)
print("== rallumer à vide")
fire("OnKeyPressed", 40)
print("== retirer la cellule")
m = menu(saber); print("  option: " .. m.opts[1].name)
assert(m.opts[1].iconTexture and m.opts[1].iconTexture.name == "media/textures/Item_PSB_SaberCell.png", "remove icon by path")
click(m.opts[1]); runQueue()
local back = inv:getAllTypeRecurse("PlasmaSaber.SaberCell"); print("  cellule rendue, charge " .. back:get(0):getCurrentUsesFloat())
assert(back:get(0):getModData().PSB_v, "removed cell is marked")
print("== cellule rechargée (comme par le chargeur), réinsérée, allumée puis rangée")
back:get(0):setCurrentUsesFloat(1.0)
m = menu(saber); click(m.opts[1].sub.opts[1]); runQueue()
fire("OnKeyPressed", 40); ticks(10)
player.prim, player.sec = nil, nil; ticks(10)
assert(not saber:isActivated(), "should turn off when leaving hands")
print("== joueur invisible : bourdonnement sur un émetteur du monde, local, qui suit le joueur")
player.prim, player.sec = saber, saber; player.invisible = true
local before = emitter.plays
fire("OnKeyPressed", 40); ticks(60)
assert(saber:isActivated(), "lit while invisible")
assert(emitter.plays == before, "no attempt on the (muted) character emitter while invisible")
assert(world.plays == 1 and wemit:isPlaying(5001), "hum started once on a world emitter, got " .. world.plays)
player.x = 110.5; ticks(10)
assert(wemit.pos[1] == 110.5 and world.plays == 1, "world emitter follows the player without restarting")
print("== redevenu visible : émetteur du monde arrêté, le bourdonnement démarre une fois sur le personnage")
player.invisible = false; ticks(60)
assert(world.stopped == 5001 and not wemit:isPlaying(5001), "world hum stopped when visible again")
assert(emitter.plays == before + 1 and emitter:isPlaying("PSB_Hum"), "hum once when visible")
fire("OnKeyPressed", 40); ticks(10)
assert(not emitter:isPlaying("PSB_Hum") and emitter.stoppedId == 1000 + emitter.plays, "hum stopped by its id (heard by other players too)")
print("== son refusé par le jeu : un seul essai jusqu'au prochain allumage")
emitter.refuse = true; before = emitter.plays
fire("OnKeyPressed", 40); ticks(60)
assert(emitter.plays == before + 1, "single failed attempt, got " .. (emitter.plays - before))
fire("OnKeyPressed", 40); ticks(10); emitter.refuse = false
player.prim, player.sec = nil, nil; ticks(10)
print("== volume du bourdonnement (option du joueur)")
player.prim, player.sec = saber, saber; emitter.playing = {}
fire("OnKeyPressed", 40); ticks(10)
assert(emitter:isPlaying("PSB_Hum") and emitter.vol == 1.0, "hum at 100 %")
HUMVOL = 40; ticks(10); assert(emitter.vol == 0.4, "volume follows the option")
HUMVOL = 0; ticks(10); assert(not emitter:isPlaying("PSB_Hum"), "volume 0 stops the hum")
before = emitter.plays; ticks(30); assert(emitter.plays == before, "no restart at 0")
HUMVOL = 250; ticks(10); assert(emitter:isPlaying("PSB_Hum") and emitter.vol == 2.5, "back on at 250 %")
HUMVOL = 100; fire("OnKeyPressed", 40); ticks(10); player.prim, player.sec = nil, nil; ticks(10)
print("== recette cellule")
local created = instanceItem("PlasmaSaber.SaberCell")
PlasmaSaberRecipes.OnCreateCell({ getAllCreatedItems = function() return newList({created}) end }, player)
print("  cellule fabriquée : " .. created:getCurrentUsesFloat())
assert(math.abs(created:getCurrentUsesFloat() - 0.25) < 1e-6 and created:getModData().PSB_v, "crafted cell 25 %, marked")
print("== son d'un coup au sol : celui de la lame quand elle est allumée")
player.prim, player.sec = saber, saber; fire("OnKeyPressed", 40); ticks(10)
assert(saber._setHitFloorSound == "PSB_Hit", "lit floor hit sound")
fire("OnKeyPressed", 40); ticks(10); assert(saber._setHitFloorSound == "LeadPipeHit", "off floor hit sound")
player.prim, player.sec = nil, nil; ticks(10)

print("== chargeur du jeu simulé (IsoCarBatteryCharger.update, 60 images/s, journée de 1 h 30)")
-- à chaque image : uses = floor(max × min(1, charge + 0,1667 × heures écoulées))
local function charge1h(delta, start)
  local max = math.floor(1 / delta + 1e-9); local uses = math.floor(start / delta + 0.5)
  local dt = 24 / (90 * 60) / 60                       -- heures de jeu par image
  for _ = 1, math.floor(1 / dt + 0.5) do               -- une heure de jeu
    uses = math.floor(max * math.min(1, uses / max + (1 / 6) * dt))
  end
  return uses / max
end
local old, new = charge1h(0.005, 0.25), charge1h(CELL_DELTA, 0.25)
print(string.format("  1 h de charge depuis 25 %% : ancienne cellule %.2f %%, nouvelle %.2f %% (attendu 41,67 %%)", old * 100, new * 100))
assert(old == 0.25, "old cell never charges (bug of 0.1.5)")
assert(new > 0.41 and new < 0.4168, "new cell charges at the game's rate")

print("== cellules d'avant la 0.1.6 (200 utilisations)")
m = menu(saber); click(m.opts[1]); runQueue()                 -- retire la cellule en place
for _, x in ipairs({table.unpack(inv.items)}) do if x.ft == "PlasmaSaber.SaberCell" then inv:Remove(x) end end
local oldCell = inv:AddItem(instanceItem("PlasmaSaber.SaberCell")); oldCell:setCurrentUses(100)   -- 50 % autrefois
assert(math.abs(PlasmaSaber.cellCharge(oldCell) - 0.5) < 1e-9, "old cell read as 50 %")
m = menu(saber); print("  menu : " .. m.opts[1].sub.opts[1].name)
assert(m.opts[1].sub.opts[1].name:find("(50 %)", 1, true), "menu shows 50 %")
click(m.opts[1].sub.opts[1]); runQueue()
assert(math.abs(PlasmaSaber.getCharge(saber) - 0.5) < 1e-9, "inserted old cell keeps 50 %")
m = menu(saber); click(m.opts[1]); runQueue()
local out = inv:getAllTypeRecurse("PlasmaSaber.SaberCell"):get(0)
assert(math.abs(out:getCurrentUsesFloat() - 0.5) < 1e-6 and out:getModData().PSB_v, "taken out at 50 %, new format")
inv:Remove(out)
local packed = inv:AddItem(instanceItem("PlasmaSaber.SaberCell")); packed:setCurrentUses(150)
fire("OnGameStart")
assert(math.abs(packed:getCurrentUsesFloat() - 0.75) < 1e-6 and packed:getModData().PSB_v, "converted at game start")
local onCharger = inv:AddItem(instanceItem("PlasmaSaber.SaberCell")); onCharger:setCurrentUses(40)
local charger = { battery = nil }; function charger:getBattery() return self.battery end
ISConnectCarBatteryToChargerAction.complete({ character = player, charger = charger, battery = onCharger })
assert(charger.battery == onCharger and math.abs(onCharger:getCurrentUsesFloat() - 0.2) < 1e-6, "converted when put on the charger")
assert(onCharger:getModData().PSB_v, "a cell put on the charger is marked")
print("== ancienne cellule déjà posée sur un chargeur : convertie quand sa case est chargée")
local function chargerSquare(battery)
  local ch = { battery = battery, isCharger = true }; function ch:getBattery() return self.battery end
  local sq = {}; function sq:getSpecialObjects() return newList({ch}) end
  return sq, ch
end
local oldOn = instanceItem("PlasmaSaber.SaberCell"); oldOn:setCurrentUses(120)          -- 60 % autrefois
fire("LoadGridsquare", (chargerSquare(oldOn)))
assert(math.abs(oldOn:getCurrentUsesFloat() - 0.6) < 1e-6, "old cell on a charger converted at square load")
local before2 = onCharger:getCurrentUses(); fire("LoadGridsquare", (chargerSquare(onCharger)))
assert(onCharger:getCurrentUses() == before2, "already converted cell untouched")
local emptySq = {}; function emptySq:getSpecialObjects() return newList({}) end
fire("LoadGridsquare", emptySq)
local marked = instanceItem("PlasmaSaber.SaberCell"); marked:setCurrentUses(100); PlasmaSaber.markCell(marked)
assert(PlasmaSaber.cellCharge(marked) < 0.001, "a marked (new) cell is never converted")
local empty = instanceItem("PlasmaSaber.SaberCell"); empty:setCurrentUses(0)
assert(PlasmaSaber.cellCharge(empty) == 0, "empty stays empty")

print("== un coup de lame allumée tue un zombie (option absente de la sauvegarde = activée)")
-- Faux zombie : santé en float comme dans le jeu (0.0001 revient en Lua comme 0.0000999…).
local function float(v) return (string.unpack("f", string.pack("f", v))) end
local function Zombie(h)
  local z = { isZombie = true, h = float(h), dead = false, sets = 0 }
  function z:getHealth() return self.h end
  function z:setHealth(v) self.h = float(v); self.sets = self.sets + 1 end
  function z:isDead() return self.dead end
  return z
end
local CLIENT = false
local realIsClient = isClient
-- Un coup comme IsoGameCharacter.Hit : événement Lua, puis dégâts réduits (≈ ×0,2) retirés de la
-- santé, ramenée à 0 dessous ; mort par le jeu (sauf chez un joueur en multijoueur : le serveur tue).
-- applied = false : le jeu ignore les dégâts du coup.
local function hitZ(z, weapon, damage, applied)
  fire("OnWeaponHitCharacter", player, z, weapon, damage)
  if not applied or z.dead or (CLIENT and z.remote) then return end
  z.h = float(z.h - damage * 0.2); if z.h < 0 then z.h = 0 end
  if z.h <= 0 and not CLIENT then z.dead = true end
end
local function tick() fire("OnTick") end
assert(PlasmaSaber.oneHitKill() == true, "default on")
saber:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 1.0 }
player.prim, player.sec = saber, saber
PlasmaSaber.setLit(player, saber, true, false, "test")
assert(saber:isActivated(), "lit for the test")
for _, h in ipairs({3.8, 3.5, 1.8, 0.5}) do
  local z = Zombie(h); hitZ(z, saber, 7.0, true); tick()
  assert(z.dead, "lit saber kills at health " .. h)
end
local tiny = Zombie(3.8); hitZ(tiny, saber, 7.0 * 0.25 * 0.01, true)
assert(tiny.dead, "even tiny damage kills")
print("  ok : lame allumée, un coup tue (santé 3,8 / 3,5 / 1,8 / 0,5, dégâts minuscules)")
local three = { Zombie(3.8), Zombie(2.0), Zombie(0.6) }
for _, z in ipairs(three) do hitZ(z, saber, 8.0, true) end
tick()
assert(three[1].dead and three[2].dead and three[3].dead, "3 targets of one swing all die")
print("  ok : un coup qui touche 3 zombies les tue tous les 3")
local ig = Zombie(2.9); local igh = ig:getHealth()
hitZ(ig, saber, 8.0, false)
assert(ig:getHealth() < 0.001, "health lowered during the hit")
tick()
assert(not ig.dead and ig:getHealth() == igh, "ignored hit: health restored")
tick(); assert(ig:getHealth() == igh, "nothing on the next tick")
print("  ok : coup ignoré par le jeu : santé rendue à l'identique au tick suivant")
do   -- 0.2.11 : gilet pare-balles et « Défense maximum des armures de zombies » à 100 : dégâts à 0, le jeu ne tue jamais
  local function strike(damage, applied, max, client)
    local z = Zombie(1.5)
    -- sur un serveur, un zombie conduit par le jeu d'un joueur et tué sans lui être retiré revit en 0,1 s (vu en jeu, 42.23.0)
    z.owner, z.ownerPlayer = "connexion", "joueur"
    function z:setOwner(o) self.owner = o end
    function z:setOwnerPlayer(o) self.ownerPlayer = o end
    function z:Kill() self.killed = (self.killed or 0) + 1; self.dead = not (isServer() and (self.owner or self.ownerPlayer)) end
    SandboxVars.ZombieLore = { ZombiesMaxDefense = max }
    local real = isClient
    if client then isClient = function() return true end end
    hitZ(z, saber, damage, applied); tick()
    isClient = real
    SandboxVars.ZombieLore = nil
    return z
  end
  local k = player:getZombieKills()
  local z = strike(0, true, 100)
  assert(z.dead and z.killed == 1 and player:getZombieKills() == k + 1, "armor at 100: killed by the mod, counted once")
  local realServer, realKills = isServer, PlasmaSaber.sendKills   -- 0.2.13 : retiré à son conducteur avant d'être tué, sinon il revit
  isServer, PlasmaSaber.sendKills = function() return true end, function() end
  z = strike(0, true, 100)
  isServer, PlasmaSaber.sendKills = realServer, realKills
  assert(z.dead and z.killed == 1 and z.owner == nil and z.ownerPlayer == nil, "armor at 100 on a server: the death holds")
  z = strike(0, true, 85); assert(not z.dead and z.h == 1.5, "default armor: a hit without damage does not kill")
  z = strike(8.0, false, 100); assert(not z.dead and z.h == 1.5, "armor at 100: a hit the game ignores does not kill")
  z = strike(0, true, 100, true); assert(not z.dead and z.h == 1.5, "a player's game in multiplayer: the server decides")
  print("  ok : armure qui arrête tout (option du jeu à 100) : tué par le mod ; sinon non")
end
local low = Zombie(0.00005); hitZ(low, saber, 8.0, false); tick()
assert(low.sets == 0, "health already below the threshold is left alone")
print("  ok : santé déjà sous 0,0001 laissée telle quelle")
-- dernier coup qui vide la cellule : la lame s'éteint, mais ce coup-ci tue
saber:getModData().PSB_cell.charge = 0.004
local last = Zombie(3.8); hitZ(last, saber, 8.0, true); ticks(10)
assert(last.dead and not saber:isActivated(), "the hit that empties the cell still kills")
print("  ok : le coup qui vide la cellule tue quand même (puis la lame s'éteint)")
print("== lame éteinte : dégâts faibles, le mod ne touche pas à la santé")
local off = Zombie(3.8); hitZ(off, saber, 0.3, true); tick()
assert(not off.dead and off.sets == 0 and math.abs(off:getHealth() - float(3.8 - 0.06)) < 1e-6, "unlit saber stays weak")
print("  ok : sabre éteint, zombie blessé (3,8 → 3,74), santé jamais changée par le mod")
print("== autre arme, autre cible")
local club = { getFullType = function() return "Base.BaseballBat" end, weapon = true }
local zc = Zombie(2.0); hitZ(zc, club, 1.0, true); tick()
assert(not zc.dead and zc.sets == 0, "other weapon unaffected")
saber:getModData().PSB_cell.charge = 1.0
PlasmaSaber.setLit(player, saber, true, false, "test")
local otherPlayer = { isPlayer = true }
fire("OnWeaponHitCharacter", player, otherPlayer, saber, 8.0)
print("  ok : autre arme et joueur touché : rien")
print("== multijoueur, chez un joueur : santé rendue en attendant la mort du serveur, pas de consommation")
CLIENT = true; isClient = function() return true end
local charge0 = PlasmaSaber.getCharge(saber)
local rz = Zombie(3.2); rz.remote = true
hitZ(rz, saber, 8.0, true)
assert(rz:getHealth() < 0.001, "client lowers its copy too")
tick()
assert(not rz.dead and math.abs(rz:getHealth() - float(3.2)) < 1e-6, "client: health back, the server kills")
assert(PlasmaSaber.getCharge(saber) == charge0, "no drain on a client")
CLIENT = false; isClient = realIsClient
print("  ok : client : santé rendue, aucune consommation")
print("== multijoueur, sur le serveur : le tueur reçoit son nombre de zombies tués (0.2.8)")
-- Le serveur compte le zombie dans les tués (le jeu, quand il tue) ; le jeu du joueur, lui, ne le voit qu'à la
-- connexion : le mod lui envoie le compte. Banc de pz-modkit du 09/12/2026 : 3 sur le serveur, 1 chez le joueur.
local sent = {}
local realIsServer, realSend = isServer, sendServerCommand
isServer = function() return true end
getOnlinePlayers = function() return { size = function() return 1 end, get = function() return player end } end
sendServerCommand = function(p, module, command, args) table.insert(sent, { p = p, m = module, c = command, a = args }) end
player.kills = 4
function player:getZombieKills() return self.kills end
function player:getOnlineID() return 20 end
function player:setZombieKills(n) self.kills = n end
local sz = Zombie(2.4)
fire("OnWeaponHitCharacter", player, sz, saber, 8.0)
sz.h = 0; sz.dead = true; player.kills = 5   -- le jeu du serveur tue et compte
tick()
local k = nil
for _, s in ipairs(sent) do if s.c == "kills" then k = s end end
assert(k and k.p == player and k.m == "PlasmaSaber" and k.a.n == 5 and k.a.onlineID == player:getOnlineID(), "server sends the killer its kill count")
-- 0.2.10 : deux joueurs touchent le même zombie dans le même tick ; le jeu ignore le premier coup et tue avec le second.
do
  local second = setmetatable({ kills = 7, getOnlineID = function() return 33 end }, { __index = player })
  sent = {}
  local z2 = Zombie(2.4)
  fire("OnWeaponHitCharacter", player, z2, saber, 8.0)
  fire("OnWeaponHitCharacter", second, z2, saber, 8.0); z2.h = 0; z2.dead = true; second.kills = 8
  tick()
  local n1, n2
  for _, s in ipairs(sent) do if s.c == "kills" then if s.p == player then n1 = s.a.n elseif s.p == second then n2 = s.a.n end end end
  assert(n2 == 8 and n1 == 5, "two attackers: the second one, who killed, gets no kill count")
  -- la santé déjà descendue dans ce tick par l'arme d'un autre mod Knox : le tueur reçoit son compte, rien à rendre
  local z3 = Zombie(2.4); z3.h = 0.0001
  sent = {}
  fire("OnWeaponHitCharacter", second, z3, saber, 8.0); z3.h = 0; z3.dead = true; second.kills = 9
  tick()
  local n3
  for _, s in ipairs(sent) do if s.c == "kills" and s.p == second then n3 = s.a.n end end
  assert(n3 == 9, "health already lowered by another weapon: the killer gets no kill count")
  local z4 = Zombie(2.4); z4.h = 0.0001
  fire("OnWeaponHitCharacter", second, z4, saber, 8.0); tick()
  assert(z4.h == 0.0001 and not z4.dead, "health already lowered by another weapon, hit ignored: not ours to give back")
end
sent = {}
local sv = Zombie(2.4); fire("OnWeaponHitCharacter", player, sv, saber, 8.0); tick()   -- coup ignoré : pas de mort
for _, s in ipairs(sent) do assert(s.c ~= "kills", "no kill, nothing sent") end
isServer, sendServerCommand = realIsServer, realSend
local me = { kills = 2 }
function me:getZombieKills() return self.kills end
function me:setZombieKills(n) self.kills = n end
assert(PlasmaSaber.receiveKills(me, { n = 5 }) and me.kills == 5, "client takes the server count")
assert(not PlasmaSaber.receiveKills(me, { n = 3 }) and me.kills == 5, "never lowered")
assert(not PlasmaSaber.receiveKills(me, { n = "x" }) and not PlasmaSaber.receiveKills(nil, { n = 9 }), "bad input ignored")
print("  ok : serveur : compte envoyé au tueur seulement si le zombie est mort ; joueur : compte repris, jamais en baisse")
print("== option désactivée : la lame allumée fait ses dégâts normaux")
SandboxVars.PlasmaSaber.OneHitKill = false
assert(PlasmaSaber.oneHitKill() == false, "option off")
local nz = Zombie(3.8); hitZ(nz, saber, 7.0, true); tick()
assert(not nz.dead and nz.sets == 0 and math.abs(nz:getHealth() - float(3.8 - 1.4)) < 1e-6, "option off: normal damage")
assert(PlasmaSaber.getCharge(saber) < 1.0, "option off: the hit still drains")
SandboxVars.PlasmaSaber.OneHitKill = nil
PlasmaSaber.setLit(player, saber, false, false, "test"); player.prim, player.sec = nil, nil; ticks(10)
print("  ok : option désactivée : 3,8 → 2,4, zombie vivant, le coup consomme toujours")

print("== bruits d'allumage et d'extinction, portée de tous les sons (0.2.12)")
do
  local function heard(f) player.sounds = {}; f(); return table.concat(player.sounds, ",") end
  player.prim, player.sec = saber, saber
  assert(heard(function() PlasmaSaber.setLit(player, saber, true, true, "test"); ticks(10) end) == "PSB_Ignite", "one ignite")
  assert(heard(function() PlasmaSaber.setLit(player, saber, false, true, "test"); ticks(10) end) == "PSB_Retract", "one retract")
  PlasmaSaber.setLit(player, saber, true, true, "test"); ticks(10)
  -- « Déséquiper » : le jeu éteint l'objet lui-même, puis vide les mains
  assert(heard(function() saber:setActivated(false); player.prim, player.sec = nil, nil; ticks(10) end) == "PSB_Retract",
    "put out by the game (Unequip): one retract")
  assert(heard(function() ticks(20) end) == "", "then silence")
  -- le jeu affaiblit un son à partir de distanceMin (10 par défaut) : réglé à 10 cases ou moins sans lui, il arrivait à
  -- pleine puissance à n'importe quelle distance
  local clips = 0
  local f = assert(io.open(MOD .. "/scripts/PlasmaSaber/PSB_Sounds.txt")); local txt = f:read("a"); f:close()
  for clip in txt:gmatch("clip%s*(%b{})") do
    clips = clips + 1
    local max, min = tonumber(clip:match("distanceMax%s*=%s*([%d%.]+)")), tonumber(clip:match("distanceMin%s*=%s*([%d%.]+)")) or 10
    assert(max and max > min, "range of " .. tostring(clip:match("file%s*=%s*([^,]+)")) .. " : distanceMin missing")
  end
  assert(clips >= 9, "sound clips read : " .. clips)
  print("  ok : un bruit à l'allumage, un à l'extinction, « Déséquiper » compris ; " .. clips .. " sons affaiblis avec la distance")
end

print("== chargeur de batterie : noms des choix du menu (PSB_Charger.lua)")
-- menu du clic droit simplifié, mêmes règles que ISContextMenu du jeu 42.22.2 (options, sous-menus numérotés,
-- insertOptionAfter, removeOptionByName, addGetUpOption → param1 = action, param2 = chargeur, param4 = batterie)
local subMenus = {}
local function newCtx()
  local c = { options = {} }
  function c:addOption(name, target, onSelect, p1, p2, p3, p4, p5, p6, p7, p8, p9, p10)
    local o = { name = name, target = target, onSelect = onSelect, param1 = p1, param2 = p2, param3 = p3, param4 = p4,
                param5 = p5, param6 = p6, param7 = p7, param8 = p8, param9 = p9, param10 = p10 }
    table.insert(self.options, o); return o
  end
  function c:addGetUpOption(text, target, onSelect, p2, p3) return self:addOption(text, self, "onGetUpAndThen", onSelect, target, p2, p3) end
  function c:getOptionFromName(n) for _, o in ipairs(self.options) do if o.name == n then return o end end end
  function c:getNew() local m = newCtx(); table.insert(subMenus, m); m.num = #subMenus; return m end
  function c:addSubMenu(o, m) o.subOption = m.num end
  function c:getSubMenu(n) return subMenus[n] end
  function c:insertOptionAfter(prev, name, target, onSelect)
    for i, o in ipairs(self.options) do
      if o.name == prev then local n = { name = name, target = target, onSelect = onSelect }; table.insert(self.options, i + 1, n); return n end
    end
    return self:addOption(name, target, onSelect)
  end
  function c:removeOptionByName(n)
    for i, o in ipairs(self.options) do if o.name == n then table.remove(self.options, i); return end end
  end
  return c
end
dofile(MOD .. "/lua/client/PlasmaSaber/PSB_Charger.lua")
local chargerObj = { isCharger = true, bat = nil }
function chargerObj:getBattery() return self.bat end
ISWorldObjectContextMenu = { fetchVars = { carBatteryCharger = chargerObj } }
local function battery(ft, uses) local b = newItem(ft, false); b:setCurrentUsesFloat(uses); return b end
-- ce que fait ISWorldObjectContextMenu.handleCarBatteryCharger (sans batterie sur le chargeur)
local function vanillaMenu(list)
  subMenus = {}
  local ctx = newCtx()
  local top = ctx:addOption("ContextMenu_CarBatteryCharger")
  local sub = ctx:getNew(); ctx:addSubMenu(top, sub)
  if chargerObj.bat then
    sub:addGetUpOption("ContextMenu_Turn_On", chargerObj, "activate", player)
    sub:addGetUpOption("ContextMenu_CarBatteryCharger_RemoveBattery (81%)", chargerObj, "remove", player)
  else
    local conn = sub:addOption("ContextMenu_CarBatteryCharger_ConnectBattery")
    local sc = sub:getNew(); sub:addSubMenu(conn, sc)
    for _, b in ipairs(list) do sc:addGetUpOption(b:getFullType() .. " (" .. math.floor(b:getCurrentUsesFloat() * 100) .. "%)", chargerObj, "connect", player, b) end
    sub:addGetUpOption("ContextMenu_CarBatteryCharger_Take", chargerObj, "take", player)
  end
  fire("OnFillWorldObjectContextMenu", 0, ctx, {}, false)
  return ctx, sub
end
local function names(m) local t = {}; for _, o in ipairs(m.options) do table.insert(t, o.name) end; return table.concat(t, " | ") end
-- (a) seulement une cellule : le choix est renommé
local _, sub = vanillaMenu({ battery(PlasmaSaber.CELL, 0.8) })
assert(sub.options[1].name == "ContextMenu_PSB_ConnectCell", "cell only: renamed, got " .. names(sub))
assert(#sub:getSubMenu(sub.options[1].subOption).options == 1, "cell only: the cell is still listed")
-- (b) une batterie de voiture seule : rien ne change
_, sub = vanillaMenu({ battery("Base.CarBattery1", 0.5) })
assert(names(sub) == "ContextMenu_CarBatteryCharger_ConnectBattery | ContextMenu_CarBatteryCharger_Take", "car battery only: " .. names(sub))
-- (c) les deux : deux choix, chacun sa liste, mêmes actions que le jeu
local c1, c2 = battery(PlasmaSaber.CELL, 0.8), battery(PlasmaSaber.CELL, 0.8)
_, sub = vanillaMenu({ battery("Base.CarBattery1", 0.5), c1, c2 })
assert(names(sub) == "ContextMenu_CarBatteryCharger_ConnectBattery | ContextMenu_PSB_ConnectCell | ContextMenu_CarBatteryCharger_Take", "mixed: " .. names(sub))
local carList = sub:getSubMenu(sub.options[1].subOption)
local cellList = sub:getSubMenu(sub.options[2].subOption)
assert(#carList.options == 1 and carList.options[1].param4:getFullType() == "Base.CarBattery1", "mixed: car list = " .. names(carList))
assert(#cellList.options == 2 and cellList.options[1].param4 == c1 and cellList.options[2].param4 == c2, "mixed: cell list = " .. names(cellList))
local o = cellList.options[1]
assert(o.onSelect == "onGetUpAndThen" and o.param1 == "connect" and o.param2 == chargerObj and o.param3 == player, "mixed: same vanilla action")
-- (d) une cellule sur le chargeur : « Retirer la cellule (81%) »
chargerObj.bat = battery(PlasmaSaber.CELL, 0.81)
_, sub = vanillaMenu({})
assert(sub.options[2].name == "ContextMenu_PSB_RemoveCell (81%)", "cell on charger: " .. names(sub))
chargerObj.bat = battery("Base.CarBattery2", 0.81)
_, sub = vanillaMenu({})
assert(sub.options[2].name == "ContextMenu_CarBatteryCharger_RemoveBattery (81%)", "car battery on charger unchanged: " .. names(sub))
chargerObj.bat = nil
print("  ok : cellule seule renommée, batterie seule inchangée, mélange séparé en deux choix, « Retirer la cellule »")
print("== chargeur : plus d'erreur du jeu au clic droit (objet sans image)")
local vanillaCalls = 0
ISEntityUI = { CanOpenWindowFor = function(p, e)
  vanillaCalls = vanillaCalls + 1
  if e == nil then return false end
  return e:getSprite():getName() == "ok"     -- comme ISEntityUI.lua:342 : plante si getSprite() est nil
end }
local gs = handlers.OnGameStart; gs[#gs]()
gs[#gs]()                                    -- deux fois : une seule enveloppe
local noSprite = { isCharger = true, getSprite = function() return nil end }
local withSprite = { isIsoObject = true, getSprite = function() return { getName = function() return "ok" end } end }
assert(ISEntityUI.CanOpenWindowFor(player, noSprite) == false and vanillaCalls == 0, "no sprite: false without calling the game")
assert(ISEntityUI.CanOpenWindowFor(player, withSprite) == true and vanillaCalls == 1, "with sprite: the game decides")
assert(ISEntityUI.CanOpenWindowFor(player, nil) == false and vanillaCalls == 2, "nil: the game decides")
print("  ok : chargeur sans image → « non » sans erreur ; les autres objets passent par le jeu")
print("== textes : le sabre s'appelle Ray Saber (0.2.0), les identifiants ne changent pas")
local function readFile(path) local f = assert(io.open(path)); local txt = f:read("a"); f:close(); return txt end
-- Fichiers de traduction du mod : une clé par ligne ; un guillemet échappé (\") est permis dans les textes.
local function readJson(lang, name)
  local t, n = {}, 0
  for line in readFile(MOD .. "/lua/shared/Translate/" .. lang .. "/" .. name .. ".json"):gmatch("[^\n]+") do
    local k, v = line:match('^%s*"([^"]+)"%s*:%s*"(.*)",?%s*$')
    if k then
      assert(t[k] == nil, lang .. "/" .. name .. ".json : clé en double " .. k)
      t[k] = v:gsub('\\"', '"'); n = n + 1
    end
  end
  assert(n > 0, lang .. "/" .. name .. ".json vide")
  return t
end
-- Langues livrées (décembre 2026) : EN, FR, puis ES (copié dans ES_MX, ES_CL et AR), PTBR, RU, CN.
local LANGS = { "FR", "ES", "ES_MX", "ES_CL", "AR", "PTBR", "RU", "CN" }
local expected = {
  EN = { ItemName = { ["PlasmaSaber.PlasmaSaber"] = "Ray Saber", ["PlasmaSaber.SaberCell"] = "Ray Saber Cell" },
         Recipes = { PSB_AssembleSaber = "Assemble Ray Saber", PSB_MakeSaberCell = "Make Ray Saber Cell" },
         ContextMenu = { ContextMenu_PSB_ConnectCell = "Connect a Ray Saber Cell" },
         Sandbox = { Sandbox_PlasmaSaber = "Knox Ray Saber" },
         UI = { UI_PSB_ModOptions = "Knox Ray Saber" } },
  FR = { ItemName = { ["PlasmaSaber.PlasmaSaber"] = "Sabre à rayons", ["PlasmaSaber.SaberCell"] = "Cellule de sabre à rayons" },
         Recipes = { PSB_AssembleSaber = "Assembler un sabre à rayons", PSB_MakeSaberCell = "Fabriquer une cellule de sabre à rayons" },
         ContextMenu = { ContextMenu_PSB_ConnectCell = "Brancher une cellule de sabre à rayons" },
         Sandbox = { Sandbox_PlasmaSaber = "Knox Ray Saber" },
         UI = { UI_PSB_ModOptions = "Knox Ray Saber" } },
}
for lang, files in pairs(expected) do
  for name, keys in pairs(files) do
    local t = readJson(lang, name)
    for k, v in pairs(keys) do assert(t[k] == v, lang .. "/" .. name .. " " .. k .. " = " .. tostring(t[k]) .. ", attendu " .. v) end
  end
end
-- Toutes les langues : mêmes clés que EN, pas de « plasma », et le nom du mod reste « Knox Ray Saber »
-- (page des options de partie et des options du mod).
for _, lang in ipairs(LANGS) do
  for _, name in ipairs({ "ContextMenu", "IG_UI", "ItemName", "Recipes", "Sandbox", "Tooltip", "UI" }) do
    local en, tr = readJson("EN", name), readJson(lang, name)
    for k in pairs(en) do assert(tr[k], lang .. "/" .. name .. " : clé absente " .. k) end
    for k, v in pairs(tr) do
      assert(en[k], lang .. "/" .. name .. " : clé absente en EN " .. k)
      assert(not v:lower():find("plasma"), lang .. "/" .. name .. " " .. k .. " parle encore de plasma")
    end
  end
  assert(readJson(lang, "Sandbox").Sandbox_PlasmaSaber == "Knox Ray Saber", lang .. " : page des options « Knox Ray Saber »")
  assert(readJson(lang, "UI").UI_PSB_ModOptions == "Knox Ray Saber", lang .. " : options du mod « Knox Ray Saber »")
end
for _, name in ipairs({ "ContextMenu", "IG_UI", "ItemName", "Recipes", "Sandbox", "Tooltip", "UI" }) do
  local en, fr = readJson("EN", name), readJson("FR", name)
  for k, v in pairs(en) do
    assert(fr[k], "FR/" .. name .. " : clé absente " .. k)
    assert(not v:lower():find("plasma") and not fr[k]:lower():find("plasma"), name .. " " .. k .. " parle encore de plasma")
    -- Le jeu vouvoie le joueur (0.2.3) : aucun « tu, te, toi, ton, ta, tes, t' » dans les textes français.
    local low = " " .. fr[k]:lower():gsub("<br>", " ") .. " "
    for _, w in ipairs({ "tu", "te", "toi", "ton", "ta", "tes" }) do
      assert(not low:find("[%s%p]" .. w .. "[%s%p]"), "FR/" .. name .. " " .. k .. " tutoie le joueur (" .. w .. ")")
    end
    assert(not low:find("[%s%p]t'"), "FR/" .. name .. " " .. k .. " tutoie le joueur (t')")
  end
  for k in pairs(fr) do assert(en[k], "EN/" .. name .. " : clé absente " .. k) end
end
-- Identifiants gardés : les sauvegardes retrouvent leurs sabres et leurs cellules.
local info = readFile(MOD .. "/../mod.info")
assert(info:find("\nid=PlasmaSaber\n", 1, true) and info:find("name=Knox Ray Saber\n", 1, true), "mod.info : nom Knox Ray Saber, id PlasmaSaber")
local items = readFile(MOD .. "/scripts/PlasmaSaber/PSB_Items.txt")
assert(items:find("module PlasmaSaber", 1, true) and items:find("item PlasmaSaber%s*{") and items:find("item SaberCell%s*{"), "module et objets inchangés")
assert(PlasmaSaber.CELL == "PlasmaSaber.SaberCell", "nom complet de la cellule inchangé")
-- Le jeu affiche « ? » pour un caractère non ASCII dans une chaîne Lua : les textes accentués sont dans les JSON.
for _, f in ipairs({ "shared/PlasmaSaber/PSB_Core.lua", "shared/TimedActions/PlasmaSaber/PSB_CellActions.lua",
                     "client/PlasmaSaber/PSB_Client.lua", "client/PlasmaSaber/PSB_Charger.lua", "server/PlasmaSaber/PSB_Loot.lua" }) do
  local n = 0
  for line in (readFile(MOD .. "/lua/" .. f) .. "\n"):gmatch("(.-)\n") do
    n = n + 1
    local code = line:gsub("%-%-.*$", "")
    for s in code:gmatch('"[^"]*"') do assert(not s:find("[\128-\255]"), f .. ":" .. n .. " chaîne non ASCII " .. s) end
    for s in code:gmatch("'[^']*'") do assert(not s:find("[\128-\255]"), f .. ":" .. n .. " chaîne non ASCII " .. s) end
  end
end
print("  ok : noms Ray Saber / Sabre à rayons (objets, recettes, menu du chargeur, options), plus de « plasma », FR = EN, mêmes clés en ES, ES_MX, ES_CL, AR, PTBR, RU et CN avec le nom « Knox Ray Saber », vouvoiement, identifiants gardés, chaînes Lua ASCII")
-- 0.2.12 : une arme qui se porte à la ceinture ou à l'étui a son bruit quand on l'y range et quand on l'en décroche
-- (ISAttachItemHotbar et ISDetachItemHotbar ne jouent rien si l'objet n'en nomme pas). Toutes les armes du jeu en ont un (plus de 300).
do
    local seen = 0
    for _, path in ipairs({ MOD .. "/scripts/PlasmaSaber/PSB_Items.txt" }) do
        local f = assert(io.open(path)); local text = f:read("a"); f:close()
        for name, block in text:gmatch("\n%s*item (%w+)%s*(%b{})") do
            if block:find("AttachmentType", 1, true) then
                seen = seen + 1
                assert(block:find("AttachSound = %w+Attach,") and block:find("DetachSound = %w+Detach,"), name .. " : muette à la ceinture")
            end
        end
    end
    assert(seen == 1, "armes portées à la ceinture ou à l'étui : " .. seen)
    print("  ok : 1 arme(s) avec leur bruit de ceinture ou d'étui")
end
print("ALL OK")
