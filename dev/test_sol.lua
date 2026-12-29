-- Banc d'essai hors jeu de la 0.2.1 du Ray Saber : sabre allumé lâché ou posé au sol, sa lueur, et la charge
-- usée au sol (Lua 5.4+ : /opt/homebrew/bin/lua).
-- 0.2.6 (essai local du 05/12/2026) : la charge part au seul porteur (sendServerCommand), plus par syncItemModData
-- que le jeu envoie à tous les joueurs proches ; le porteur l'écrit dans son exemplaire (PSB.receiveCharge).
-- 0.2.5 (audit multijoueur du 04/12/2026) : le sabre tenu par un autre joueur prend le modèle de son état, même
-- pour un joueur arrivé plus tard ou revenu à portée ; la copie du serveur prend le modèle éteint avant d'aller au
-- sol ; sur le serveur, un sabre « allumé » vide ou sans cellule ne tue pas d'un coup et s'éteint à la minute.
--
--   lua dev/test_sol.lua [mod/Contents/mods/PlasmaSaber/42/media]               doit finir par « ALL OK »
--   lua dev/test_sol.lua [mod/Contents/mods/PlasmaSaber/42/media] --mutations   chaque mutation du code du mod
--                                                                              doit faire échouer le banc
--
-- Les fonctions du jeu sont simulées d'après le code du jeu 42.22.2 (ISUnequipAction : start éteint tout objet
-- allumé, complete éteint toute arme allumable ; IsoCell.addLamppost / removeLamppost ; un objet au sol est un
-- IsoWorldInventoryObject dont getItem() rend l'objet). Ce banc vérifie la logique du mod, pas le jeu.

local MOD, MUT, RUNALL = "mod/Contents/mods/PlasmaSaber/42/media", nil, false
for _, a in ipairs(arg) do
  if a == "--mutations" then RUNALL = true
  elseif a:match("^%-%-mutation=") then MUT = tonumber(a:match("=(%d+)"))
  else MOD = a end
end

-- un « float » du jeu (Vector3f, charge d'une cellule) : le nombre rangé n'est pas toujours celui qu'on donne
local function F32(v) return (string.unpack("f", string.pack("f", v))) end

local CORE = "lua/shared/PlasmaSaber/PSB_Core.lua"
local DROP = "lua/shared/TimedActions/PlasmaSaber/PSB_Drop.lua"
local CELLS = "lua/shared/TimedActions/PlasmaSaber/PSB_CellActions.lua"
local CLIENT = "lua/client/PlasmaSaber/PSB_Client.lua"
local GLOW = "lua/client/PlasmaSaber/PSB_GroundGlow.lua"

-- Chaque mutation casse une règle ; le banc doit échouer pour chacune.
local MUTATIONS = {
  { DROP, "        if PSB.isSaber(self.item) then PSB.dropping[self.item:getID()] = nil end\n", "", "« Lâcher » annulé puis « Déséquiper » : muet" },
  { CORE, "        if isServer() then PSB.settleHands(player) end\n", "", "serveur : lame allumée, coups de poignée éteinte jusqu'à la minute" },
  { CORE, "if not saber:isActivated() or PSB.currentCharge(saber) > 0 then PSB.applyState", "if true then PSB.applyState", "serveur : allumé sans charge, dégâts de lame" },
  -- 0.2.13 : les mains se vident avec un événement, comme dans le jeu (relecture du 28/12/2026)
  { CLIENT, "            and not PSB.isDropping(saber) then", "            then", "« Lâcher » un sabre allumé joue le bruit d'extinction" },
  -- 0.2.13 : sabre rangé sous une vieille version (mise à jour depuis la 0.2.9 du Workshop)
  { CORE, "    local use = stale and 0 or PSB.groundUse(saber, now)", "    local use = PSB.groundUse(saber, now)", "vieille heure de pose : la cellule se vide" },
  { CORE, "    saber:getModData()[PSB.GROUND_MARK] = true\n", "", "heure posée sans sa marque : le temps au sol ne compte plus" },
  { CORE, "md[PSB.GROUND_MARK] == nil and not saber:isActivated()", "md[PSB.GROUND_MARK] == nil", "sabre encore allumé au sol à la mise à jour : temps offert" },
  { CORE, "    md[PSB.GROUND_MARK] = nil\n", "", "marque gardée après le ramassage" },
  -- 0.2.13 : ordre des messages (relecture du 28/12/2026)
  { CORE, "    if n < (chargeRead[id] or 0) then return true end", "    if false then return true end", "deux charges lues à l'envers : cellule fantôme" },
  { CORE, "    if n < (chargeRead[id] or 0) then return true end", "    if n <= (chargeRead.last or 0) then return true end\n    chargeRead.last = n", "les numéros d'un sabre bloquent ceux d'un autre" },
  { CORE, "        n = chargeSent,\n", "", "charge envoyée sans numéro" },
  { CELLS, "    if saber ~= nil and PlasmaSaber.isSaber(saber) then PlasmaSaber.sendCharge(character, saber) end\n", "", "refus muet du serveur" },
  { CORE, "saber:getModData()[PSB.GROUND] = now or PSB.nowHours()", "", "l'heure de pose n'est pas notée" },
  { CORE, "local minutes = ((now or PSB.nowHours()) - since) * 60", "local minutes = ((now or PSB.nowHours()) - since) * 30", "la lame use la cellule deux fois moins vite au sol" },
  { CORE, "    saber:getModData()[PSB.GROUND] = nil\n", "", "l'heure de pose n'est pas effacée au ramassage (charge retirée deux fois)" },
  { CORE, "    PSB.settleGround(character, saber)       -- d'abord", "    -- d'abord", "un coup juste après le ramassage oublie le temps passé au sol" },
  { CORE, "            settleCarried(player)\n", "", "rien n'est retiré à la minute pour un sabre ramassé" },
  { CORE, "    if after <= 0 and saber:isActivated() then\n        saber:setActivated(false)", "    if false then\n        saber:setActivated(false)", "la lame reste allumée quand la cellule est vidée au sol" },
  { CORE, "    if not saber:isActivated() or PSB.getCharge(saber) <= 0 then return false end\n", "", "heure notée pour un sabre éteint ou vide" },
  { CORE, "    PSB.sendCharge(character, saber)\n    return true", "    return true", "serveur : le joueur ne reçoit pas la charge réglée" },
  -- 0.2.10 : écran partagé
  { CORE, "        onlineID = character:getOnlineID(),\n    })", "    })", "écran partagé : la charge ne dit pas à qui elle va" },
  { CORE, "p:getOnlineID() == onlineID then return p end", "p:getOnlineID() == onlineID then return getSpecificPlayer(0) end", "écran partagé : toujours le premier joueur" },
  { CLIENT, "PSB.receiveKills(PSB.localPlayer(args.onlineID), args)", "PSB.receiveKills(getSpecificPlayer(0), args)", "écran partagé : les zombies tués comptés au premier" },
  -- 0.2.6 : la charge au seul porteur (essai local du 05/12/2026)
  { CORE, "    sendServerCommand(character, \"PlasmaSaber\", PSB.CMD_CHARGE, {", "    syncItemModData(character, saber)\n    sendServerCommand(character, \"PlasmaSaber\", PSB.CMD_CHARGE, {", "la charge part encore à tous les joueurs proches" },
  { CORE, "    if not isServer() or not character or not saber then return end\n", "    if not character or not saber then return end\n", "charge envoyée aussi en solo ou par un joueur" },
  { CORE, "        md.PSB_cell = nil\n    end\n    md[PSB.GROUND]", "    end\n    md[PSB.GROUND]", "cellule retirée : le porteur garde l'ancienne" },
  { CORE, "    if not saber or saber:getFullType() ~= PSB.SABER then return false end", "    if not saber then return false end", "charge écrite dans un autre objet que le sabre" },
  { CORE, "charge = cell and tonumber(cell.charge) or nil,", "charge = 1,", "charge fausse envoyée au porteur" },
  { DROP, '(action.reason == "drop" or action.reason == "place")', 'true', "ranger le sabre le laisse allumé" },
  { DROP, "    saber:setActivated(true)\n", "", "le jeu éteint la lame posée (complete)" },
  { DROP, "    PSB.markGround(saber)\n", "", "pas d'heure de pose : la lueur ne s'allume pas" },
  { DROP, "    PSB.applyState(saber, nil)", "", "serveur : sabre posé avec le modèle sans lame" },
  { DROP, "PSB.dropping[self.item:getID()] = getTimestampMs()", "", "le joueur éteint le sabre pendant qu'il le lâche" },
  { DROP, "        return vanillaStart(self)\n", "        return\n", "start du jeu jamais appelé (ranger ne marche plus)" },
  { CELLS, "    PlasmaSaber.settleGround(self.character, saber)\n    local data", "    local data", "retirer la cellule tout de suite garde la charge usée au sol" },
  -- 0.2.9 : réparation avec un sabre à cellule (partie hébergée du 18/12/2026)
  { CELLS, "            if cell then\n                cell:setCurrentUsesFloat(charge)\n                PlasmaSaber.markCell(cell)\n                inv:AddItem(cell)", "            if cell then\n                cell:setCurrentUsesFloat(charge)\n                PlasmaSaber.markCell(cell)", "réparation : la cellule du sabre consommé est perdue" },
  { CELLS, "        if not after[id] then", "        if true then", "réparation : une cellule rendue même quand aucun sabre n'est consommé" },
  { CELLS, "    local before = sabersWithCell(self.character)\n", "    local before = sabersWithCell(self.character); before[self.item:getID()] = nil\n", "réparation : le sabre cassé par la réparation perd sa cellule" },
  { CELLS, "                cell:setCurrentUsesFloat(charge)\n                PlasmaSaber.markCell(cell)\n                inv:AddItem", "                PlasmaSaber.markCell(cell)\n                inv:AddItem", "réparation : cellule rendue pleine" },
  { CELLS, "                cell:setCurrentUsesFloat(charge)\n                PlasmaSaber.markCell(cell)\n", "                cell:setCurrentUsesFloat(charge)\n", "réparation : cellule rendue non marquée (prise pour une ancienne)" },
  -- 0.2.9 : minutes sautées par un serveur rapide (banc du 18/12/2026)
  { CORE, "PSB.drain(player, saber, elapsedMinutes(saber, now, seen) / minutes, \"minute\")", "PSB.drain(player, saber, 1 / minutes, \"minute\")", "une minute par appel, même quand le serveur en a sauté" },
  { CORE, "    if m > PSB.MAX_MINUTES_PER_CALL then return PSB.MAX_MINUTES_PER_CALL end\n", "", "après une longue absence, toutes les heures d'un coup" },
  { CORE, "    if m > PSB.MAX_MINUTES_PER_CALL then", "    if m < 1 then return 1 end\n    if m > PSB.MAX_MINUTES_PER_CALL then", "plancher d'une minute : trop compté quand les appels avancent" },
  { CORE, "    if not cell or amount <= 0 then return PSB.getCharge(saber) end", "    if not cell then return PSB.getCharge(saber) end", "l'heure qui recule recharge la cellule" },
  { CORE, "        if not seen[id] then litSince[id] = nil end", "        if false then litSince[id] = nil end", "rallumée longtemps après : le temps éteint compté" },
  -- 0.2.9 : actions en file en multijoueur (banc du 18/12/2026)
  { CELLS, "function PSB_InsertCellAction:start()\n    self.begun = true\n", "function PSB_InsertCellAction:start()\n", "insérer : le joueur revérifie la cellule que le serveur a déjà prise" },
  { CELLS, "function PSB_RemoveCellAction:start()\n    self.begun = true\n", "function PSB_RemoveCellAction:start()\n", "retirer : le joueur revérifie la cellule que le serveur a déjà retirée" },
  { CELLS, "    if saber == nil then return false end\n    if isClient() and self.begun then return true end\n    return PlasmaSaber.hasCell(saber)", "    if isClient() and self.begun then return true end\n    if saber == nil then return false end\n    return PlasmaSaber.hasCell(saber)", "retirer : un sabre parti pendant l'action n'arrête plus rien" },
  { CELLS, "    if isClient() and self.begun then return true end\n    return PlasmaSaber.hasCell(saber)", "    if self.begun then return true end\n    return PlasmaSaber.hasCell(saber)", "solo : plus rien n'est revérifié une fois commencé" },
  { CLIENT, "return not isClient() and PSB.groundSince(saber) == nil", "return true", "le joueur éteint le sabre posé au sol" },
  { CLIENT, "    if not saber:isInPlayerInventory() then return false end\n", "", "multijoueur : le joueur éteint un objet qui n'est plus chez lui" },
  { CLIENT, "return not PSB.isDropping(saber)", "return false", "un sabre ramassé allumé reste allumé dans le sac" },
  { CLIENT, "        checkInventory(player)\n", "", "un sabre rangé allumé n'est jamais éteint" },
  { CLIENT, "    local charge = PSB.currentCharge(saber)\n    if charge <= 0 then", "    local charge = PSB.getCharge(saber)\n    if charge <= 0 then", "on rallume un sabre vidé au sol avant le règlement" },
  { GLOW, " and PSB.currentCharge(item, now) > 0", "", "lueur d'un sabre vidé au sol" },
  { GLOW, "PSB.groundSince(item) ~= nil", "true", "lueur gratuite d'un sabre tombé sans heure de pose" },
  { GLOW, "item:isActivated() and ", "", "lueur d'un sabre éteint" },
  { GLOW, "        if i > PSB.GLOW.max then break end\n", "", "nombre de lumières sans plafond" },
  { GLOW, "        pcall(function() getCell():removeLamppost(light) end)\n", "", "lumière jamais retirée" },
  { GLOW, "    if t < nextScan then return end\n", "", "recherche à chaque image" },
  { GLOW, "radius = 2,", "radius = 6,", "lueur trop grande (rayon 2 demandé)" },
  -- 0.2.5 : multijoueur (audit du 04/12/2026)
  { CLIENT, "            PSB.settleAttached(p)\n", "", "0.2.10 : sabre glissé allumé à la ceinture, lame encore vue par les autres" },
  { CLIENT, "Events.OnObjectAdded.Add(PSB.settleFallen)", "", "0.2.10 : tombé des mains à la mort, lame encore vue au sol" },
  { CLIENT, " or PSB.groundSince(saber) then return end\n    saber:setActivated(false)", " then return end\n    saber:setActivated(false)", "0.2.10 : sabre lâché allumé éteint à son arrivée au sol" },
  { CLIENT, "Events.OnTick.Add(PSB.watchRemote)", "", "multijoueur : le sabre allumé d'un autre joueur reste sans lame (I-1)" },
  { CLIENT, "if p and not p:isLocalPlayer() then", "if p and p:isLocalPlayer() then", "multijoueur : la surveillance regarde le joueur local au lieu des autres" },
  { CLIENT, "    if not isClient() then return end\n    remoteTick = remoteTick + 1", "    remoteTick = remoteTick + 1", "solo : surveillance des autres joueurs inutile" },
  { CORE, " and saber:getDoorDamage() == s.door then return false end", " then return false end", "revenu lame allumée : le serveur garde les valeurs du sabre éteint (0.2.10)" },
  { CORE, "    if applied[id] == key and saber:getWeaponSprite() == sprite and saber:getDoorDamage() == s.door then return false end", "    if applied[id] == key then return false end", "joueur revenu à portée : le nouvel objet garde le modèle en retard du serveur" },
  { CORE, "    if PSB.currentCharge(weapon) <= 0 then return end\n", "", "serveur : un sabre « allumé » vide ou sans cellule tue d'un coup (M-2)" },
  { CORE, "if PSB.currentCharge(weapon) <= 0 then return end", "if PSB.getCharge(weapon) <= 0 then return end", "serveur : le temps passé allumé au sol n'est pas compté avant le coup" },
  { CORE, "if saber:isActivated() and not PSB.hasCell(saber) then", "if false then", "serveur : un sabre allumé sans cellule reste allumé (M-2)" },
  { CORE, "                    if isServer() then syncItemActivated(player, saber) end\n", "", "serveur : le joueur n'est pas prévenu que la lame sans cellule est éteinte" },
  { CORE, "then PSB.settleGround(player, saber) end\n        if isServer() then PSB.applyState(saber, player) end\n", "then PSB.settleGround(player, saber) end\n", "serveur : sabre éteint dans le sac, posé plus tard avec sa lame" },
  -- 0.2.10 : relecture du 26/12/2026 par situations de jeu
  { CORE, "        if not PSB.isDropping(saber) then PSB.settleGround(player, saber) end\n", "        PSB.settleGround(player, saber)\n", "posé allumé pendant que la minute passe : plus d'heure de pose, lame sans fin au sol" },
  { DROP, "    PSB.dropping[saber:getID()] = getTimestampMs()", "", "serveur : la pose n'est pas notée, la minute efface son heure" },
  { CLIENT, "    keepDropping(player)\n", "", "serveur figé plus de 5 s : le joueur éteint le sabre qu'il lâche" },
  { CORE, "    PSB.forgetDrops()\n", "", "serveur : les poses finies jamais oubliées" },
  { CORE, "    PSB.settleGround(nil, saber, now)\n", "", "ramassé puis relâché dans la minute : le premier temps au sol oublié" },
  { CELLS, "    local from = cell:getContainer() or inv\n", "    local from = inv\n", "cellule glissée dans le sac : en double" },
  { CELLS, "    if not PlasmaSaber.isSaber(saber) or not PlasmaSaber.isCell(cell) then return false end\n", "    if not PlasmaSaber.isSaber(saber) then return false end\n", "serveur : n'importe quel objet pris pour une cellule" },
  { CELLS, "    if not PlasmaSaber.isSaber(saber) or not PlasmaSaber.isCell(cell) then return false end\n", "    if not PlasmaSaber.isCell(cell) then return false end\n", "serveur : n'importe quel objet pris pour un sabre" },
  { CORE, "Events.OnTick.Add(PSB.settleStowed)\n", "", "ramassé puis rangé : le temps rangé retiré à la cellule" },
  { CORE, "if PSB.groundSince(saber) and not (saber:isActivated() and PSB.isDropping(saber)) then", "if PSB.groundSince(saber) then", "l'heure de pose effacée pendant qu'on pose le sabre" },
  -- 0.2.13 : suites d'actions tirées au hasard
  { CORE, "if PSB.groundSince(saber) and not (saber:isActivated() and PSB.isDropping(saber)) then", "if PSB.groundSince(saber) and not saber:isActivated() then", "serveur : ramassé, son temps au sol attend que le joueur l'ait éteint" },
  { CORE, "    if not lit and not isClient() then PSB.settleGround(character, saber) end\n", "", "solo : ramassé, éteint puis rangé dans la seconde, la cellule se vide lame éteinte" },
  { CORE, "    if not lit and not isClient() then PSB.settleGround(character, saber) end\n", "    if not lit then PSB.settleGround(character, saber) end\n", "réglé dans le jeu d'un joueur, à l'extinction" },
  { DROP, "        if PSB.isSaber(self.item) then PSB.settleGround(self.character, self.item) end\n", "", "ramassé, repris en main et rangé dans la seconde : l'heure de pose reste" },
  { CORE, "    for _, id in ipairs(landed) do PSB.dropping[id] = nil end\n", "", "serveur : ramassé moins de 5 s après la pose, l'heure de pose part dans la caisse" },
  { CORE, "        if not carried[id] then table.insert(landed, id) end\n", "        table.insert(landed, id)\n", "serveur : pose oubliée pendant que le sabre attend encore dans l'inventaire" },
  { CORE, "PSB.SETTLE_MS = 250", "PSB.SETTLE_MS = 1000", "serveur : ramassé puis rangé en une demi-seconde, l'heure de pose reste" },
  { CORE, "function PSB.settleStowed()\n    if isClient() then return end\n", "function PSB.settleStowed()\n", "réglé aussi dans le jeu d'un joueur" },
  { CORE, "                PSB.applyState(saber, nil)\n            end\n", "            end\n", "serveur : tombé des mains éteint, dessiné allumé" },
  { CORE, "Events.OnTick.Add(settleLoose)", "", "serveur : tombé des mains avant le message, dessiné allumé" },
  { CORE, "Events.OnEquipSecondary.Add(outOfHands)\n", "", "serveur : seconde main pas surveillée" },
  { CORE, "        if not l.player:isHandItem(l.saber) and", "        if", "serveur : éteint en passant d'une main à deux" },
  { CORE, " and PSB.dropping[l.saber:getID()] == nil then", " then", "serveur : lâché allumé, éteint au sol" },
  { CORE, " and PSB.dropping[l.saber:getID()] == nil then", " and not PSB.isDropping(l.saber) then", "serveur figé 12 s : lâché allumé, éteint au sol" },
  { CORE, 'if not isServer() or not instanceof(player, "IsoPlayer") then return end', 'if not isServer() then return end', "serveur : mains d'un zombie fouillées" },
  { CORE, 'if not isServer() or not instanceof(player, "IsoPlayer") then return end', 'if not instanceof(player, "IsoPlayer") then return end', "surveillance des mains aussi chez un joueur" },
  { CLIENT, "if not character:isHandItem(saber) and PSB.changingGrip(character, saber) then return end", "", "changer de prise éteint le sabre" },
  { CLIENT, "        if PSB.isSaber(self.item) then gripped = { id = self.item:getID(), ms = getTimestampMs() } end\n", "", "changer de prise, action déjà finie : éteint" },
  { CLIENT, 'if action and action.Type == "ISEquipWeaponAction" and action.item and action.item:getID() == id then return true end', "", "changer de prise, action en cours : éteint" },
  { CLIENT, " and action.item:getID() == id then return true end", " then return true end", "remplacé par une autre arme : éteint trop tard" },
  { CLIENT, " and getTimestampMs() - gripped.ms < 1000", "", "changement de prise jamais fini" },
  { CLIENT, "        return perform(self, ...)\n", "", "action du jeu oubliée en équipant" },
}

if RUNALL then
  local missing, missed = 0, 0
  for i, m in ipairs(MUTATIONS) do
    local ok, _, code = os.execute(string.format("lua %q %q --mutation=%d >/dev/null 2>&1", arg[0], MOD, i))
    if code == 3 then
      print("  !! mutation " .. i .. " introuvable dans " .. m[1]); missing = missing + 1
    elseif ok then
      print("  !! mutation " .. i .. " NON attrapée : " .. m[4]); missed = missed + 1
    else
      print("  ok : mutation " .. i .. " attrapée (" .. m[4] .. ")")
    end
  end
  assert(missing == 0 and missed == 0, (missing + missed) .. " mutation(s) en échec")
  print("ALL MUTATIONS CAUGHT (" .. #MUTATIONS .. ")")
  return
end

-- ---------------------------------------------------------------- faux jeu
local LOUD = MUT == nil
local function say(s) if LOUD then print(s) end end
local handlers = {}
Events = setmetatable({}, {__index = function(t, k)
  local e = { Add = function(f) handlers[k] = handlers[k] or {}; table.insert(handlers[k], f) end, Remove = function() end }
  rawset(t, k, e); return e end})
local function fire(name, ...) for _, f in ipairs(handlers[name] or {}) do f(...) end end

SandboxVars = { PlasmaSaber = { CellLifeMinutes = 240, HitCost = 0.5, DamageMultiplier = 1.0, OneHitKill = true } }
local MODE = "solo"
function isClient() return MODE == "client" end
function isServer() return MODE == "server" end
function getDebug() return LOUD end
function getText(k) return k end
function getTexture(k) return { name = k } end
local MS, NOW = 0, 10.0
function getTimestampMs() return MS end
function getGameTime() return { getWorldAgeHours = function() return NOW end } end
local synced = { activated = 0, moddata = 0, charge = 0 }
function syncItemActivated() synced.activated = synced.activated + 1 end
function syncItemModData() synced.moddata = synced.moddata + 1 end
-- GameServer.sendServerCommand : serveur seulement, vers CE joueur (0.2.6 : la charge au seul porteur)
function sendServerCommand(target, module, command, args)
  assert(MODE == "server", "sendServerCommand hors du serveur (ne fait rien dans le jeu)")
  assert(target ~= nil and module == "PlasmaSaber" and command == "charge" and type(args) == "table", "sendServerCommand(joueur, module, commande, table)")
  synced.charge = synced.charge + 1
  synced.lastCharge = args
end
function syncItemFields() end
function sendAddItemToContainer() end
local removedFrom = nil
function sendRemoveItemFromContainer(cont, it) removedFrom = cont; assert(it.container == nil, "annoncé avant d'être retiré") end
function sendEquip() end
Keyboard = { KEY_APOSTROPHE = 40 }
HaloTextHelper = { addGoodText = function(_, t) say("  HALO+ " .. t) end, addBadText = function(_, t) say("  HALO- " .. t) end }
CharacterActionAnims = { Craft = "Craft" }

local function newList(t)
  local l = { t = t }
  function l:size() return #self.t end
  function l:get(i) return self.t[i + 1] end
  function l:isEmpty() return #self.t == 0 end
  return l
end

local inv = { items = {} }
local nextId = 1
local function newItem(ft)
  local it = { ft = ft, id = nextId, md = nil, act = false, weapon = ft == "PlasmaSaber.PlasmaSaber", sprite = "PlasmaSaber.Saber" }
  nextId = nextId + 1
  function it:getFullType() return self.ft end
  function it:getID() return self.id end
  function it:getName() return self.ft end
  function it:getDisplayName() return self.ft end
  function it:hasModData() return self.md ~= nil end
  function it:getModData() self.md = self.md or {}; return self.md end
  function it:canBeActivated() return self.weapon end
  function it:isActivated() return self.act end
  function it:setActivated(v) self.act = v end
  -- 0.2.12 : muets pour une arme en 42.23 (HandWeapon : seulement la lampe fixée à l'arme) ; le nom du son reste donné
  function it:playActivateDeactivateSound() end
  function it:playDeactivateSound() end
  function it:getSoundByID(id) return ({ Activate = "PSB_Ignite", Deactivate = "PSB_Retract" })[id] end
  function it:getWeaponSprite() return self.sprite end
  function it:setWeaponSprite(s) self.sprite = s end
  function it:getDoorDamage() return self._setDoorDamage or 1 end   -- 1 : le script de l'objet
  for _, m in ipairs({"setMinDamage", "setMaxDamage", "setCriticalChance", "setDoorDamage", "setTreeDamage", "setSwingSound",
                      "setZombieHitSound", "setImpactSound", "setDoorHitSound", "setHitFloorSound", "setJobType", "setJobDelta"}) do
    it[m] = function(self, v) self["_" .. m] = v end
  end
  it.uses = 1.0
  function it:getCurrentUses() return 1000000 end
  function it:getCurrentUsesFloat() return self.uses end
  function it:setCurrentUsesFloat(v) self.uses = F32(v) end
  function it:getWorldItem() return self.world end
  function it:getContainer() return self.container end
  function it:isInPlayerInventory() return self.container == inv or (BAG ~= nil and self.container == BAG) end
  return it
end
function instanceof(o, cls)
  if type(o) ~= "table" then return false end
  if cls == "HandWeapon" then return o.weapon == true end
  if cls == "IsoPlayer" then return o.isPlayer == true end
  if cls == "IsoZombie" then return o.isZombie == true end
  if cls == "IsoWorldInventoryObject" then return o.item ~= nil and o.getItem ~= nil end
  return false
end
function instanceItem(ft) return newItem(ft) end

function inv:AddItem(it) table.insert(self.items, it); it.container = self; return it end
function inv:Remove(it) for i, x in ipairs(self.items) do if x == it then table.remove(self.items, i); it.container = nil; return end end end
function inv:contains(it) return it.container == self end
-- comme le jeu : getItemById descend dans les sacs, Remove n'agit que sur son propre conteneur
local bag = { items = {}, AddItem = inv.AddItem, Remove = inv.Remove, contains = inv.contains }
BAG = bag
function inv:getItemById(id)
  for _, l in ipairs({ self.items, bag.items }) do for _, x in ipairs(l) do if x.id == id then return x end end end
end
function inv:getAllTypeRecurse(ft) local r = {}; for _, l in ipairs({ self.items, bag.items }) do for _, x in ipairs(l) do if x.ft == ft then table.insert(r, x) end end end; return newList(r) end

local emitter = { playing = {} }
function emitter:isPlaying(n) return self.playing[n] ~= nil end
function emitter:playSound(n) self.playing[n] = 7; return 7 end
function emitter:setVolume() end
function emitter:stopSound() self.playing = {} end
function emitter:stopSoundByName(n) self.playing[n] = nil end

local player = { isPlayer = true, x = 100.5, y = 100.5, z = 0 }
function player:getX() return self.x end
function player:getY() return self.y end
function player:getZ() return self.z end
function player:getInventory() return inv end
function player:getPrimaryHandItem() return self.prim end
function player:getSecondaryHandItem() return self.sec end
-- comme le jeu : chaque main vidée ou remplie déclenche son événement aussitôt, l'autre main encore pleine
function player:setPrimaryHandItem(it) if self.prim == it then return end self.prim = it; HANDS("OnEquipPrimary", self, it) end
function player:setSecondaryHandItem(it) if self.sec == it then return end self.sec = it; HANDS("OnEquipSecondary", self, it) end
function player:isHandItem(it) return it ~= nil and (it == self.prim or it == self.sec) end
function player:isDead() return false end
function player:isAsleep() return false end
function player:isInvisible() return false end
function player:isLocalPlayer() return true end
function player:getPlayerNum() return 0 end
function player:getOnlineID() return 20 end
function player:getEmitter() return emitter end
local retracts = 0                                      -- bruits d'extinction entendus
function player:playSound(n) if n == "PSB_Retract" then retracts = retracts + 1 end end
function player:resetEquippedHandsModels() end
function player:isTimedActionInstant() return true end
function getSpecificPlayer() return player end
function getNumActivePlayers() return 1 end
function getOnlinePlayers() return newList({ player }) end

-- carte : cases et objets posés
local squares, sqCalls = {}, 0
local function square(x, y, z)
  local k = x .. "," .. y .. "," .. z
  squares[k] = squares[k] or { objs = {} }
  return squares[k]
end
local lamps = {}
local cell = {}
function cell:getGridSquare(x, y, z)
  sqCalls = sqCalls + 1
  local s = squares[x .. "," .. y .. "," .. z]
  if not s then return nil end
  return { getWorldObjects = function() return newList(s.objs) end }
end
function cell:addLamppost(l) table.insert(lamps, l) end
function cell:removeLamppost(l) for i, x in ipairs(lamps) do if x == l then table.remove(lamps, i); return end end end
function getCell() return cell end
IsoLightSource = { new = function(x, y, z, r, g, b, radius) return { x = x, y = y, z = z, r = r, g = g, b = b, radius = radius } end }
local function toGround(it, x, y, z)
  inv:Remove(it)
  local wo = { item = it }
  function wo:getItem() return self.item end
  table.insert(square(x, y, z).objs, wo)
  it.world, it.sq = wo, square(x, y, z)
end
local function pickUp(it)
  for i, wo in ipairs(it.sq.objs) do if wo.item == it then table.remove(it.sq.objs, i); break end end
  it.world, it.sq = nil, nil
  inv:AddItem(it)
end

-- actions du jeu (copie du comportement de 42.22.2)
ISBaseTimedAction = {}
ISBaseTimedAction.__index = ISBaseTimedAction
function ISBaseTimedAction:derive(name) local c = setmetatable({}, { __index = self }); c.__index = c; c.Type = name; return c end
function ISBaseTimedAction.new(cls, character) return setmetatable({ character = character }, cls) end
function ISBaseTimedAction:perform() end
function ISBaseTimedAction:stop() end
function ISBaseTimedAction:setActionAnim() end
function ISBaseTimedAction:getJobDelta() return 0.5 end
ISEquipWeaponAction = { Type = "ISEquipWeaponAction", perform = function() return "faite" end }
ISUnequipAction = ISBaseTimedAction:derive("ISUnequipAction")
function ISUnequipAction:new(character, item, maxTime, reason) local o = ISBaseTimedAction.new(self, character); o.item = item; o.reason = reason; return o end
function ISUnequipAction:start()
  self.item:setJobType("Unequip " .. self.item:getName()); self.item:setJobDelta(0.0)
  if self.item:canBeActivated() and self.item:isActivated() then
    self.item:setActivated(false); syncItemActivated(self.character, self.item); self.item:playDeactivateSound()
  end
end
function ISUnequipAction:complete()
  if instanceof(self.item, "HandWeapon") and self.item:canBeActivated() then self.item:setActivated(false) end
  local c, two = self.character, self.character.prim == self.character.sec
  if c.prim == self.item then
    if two then if c.setSecondaryHandItem then c:setSecondaryHandItem(nil) else c.sec = nil end end
    if c.setPrimaryHandItem then c:setPrimaryHandItem(nil) else c.prim = nil end
  end
  if c.sec == self.item then if c.setSecondaryHandItem then c:setSecondaryHandItem(nil) else c.sec = nil end end
  sendEquip(self.character)
  return true
end
ISConnectCarBatteryToChargerAction = { complete = function() return true end }
-- réparation du jeu (0.2.9) : FixingManager.fixItem consomme le premier autre sabre de l'inventaire (vu en jeu)
ISFixAction = { complete = function(self)
  if FIXWITH == "saber" then
    local l = self.character:getInventory():getAllTypeRecurse("PlasmaSaber.PlasmaSaber")
    for i = 0, l:size() - 1 do local x = l:get(i); if x ~= self.item then self.character:getInventory():Remove(x); break end end
  elseif FIXWITH == "break" then
    self.character:getInventory():Remove(self.item)   -- réparation ratée au dernier état : l'objet casse
  end
  self.item.repaired = true; return true end }
ISInventoryPaneContextMenu = { onActivateItem = function() end, transferIfNeeded = function() end, addToolTip = function() return {} end }
ISContextMenu = { getNew = function() return {} end }
local queue = {}
ISTimedActionQueue = { queues = {}, add = function(a) table.insert(queue, a) end }
getFileReader = function() return nil end   -- ModOptions.ini : voir test_reglages.lua
getFileWriter = function() return nil end
PZAPI = { ModOptions = { create = function() return {
  addKeyBind = function(_, _, _, key) return { getValue = function() return key end } end,
  addSlider = function() return { getValue = function() return 100 end } end } end } }

-- chargement du mod (avec la mutation demandée)
local function modFile(rel)
  local f = assert(io.open(MOD .. "/" .. rel)); local src = f:read("a"); f:close()
  local m = MUT and MUTATIONS[MUT]
  if m and m[1] == rel then
    local a, b = src:find(m[2], 1, true)
    if not a or src:find(m[2], b + 1, true) then print("mutation " .. MUT .. " introuvable ou ambiguë"); os.exit(3) end
    src = src:sub(1, a - 1) .. m[3] .. src:sub(b + 1)
  end
  return assert(load(src, "@" .. rel))()
end
package.preload["PlasmaSaber/PSB_Core"] = function() modFile(CORE) end
package.preload["TimedActions/PlasmaSaber/PSB_CellActions"] = function() modFile(CELLS) end
for _, n in ipairs({ "TimedActions/ISUnequipAction", "TimedActions/ISBaseTimedAction", "TimedActions/ISConnectCarBatteryToChargerAction", "TimedActions/ISFixAction",
                    "ISUI/ISInventoryPaneContextMenu", "PZAPI/ModOptions" }) do
  package.preload[n] = function() end
end
require "PlasmaSaber/PSB_Core"
local coreCount = {}                    -- fonctions posées par shared/ : les seules d'un serveur (client/ n'y existe pas)
for _, n in ipairs({ "OnEquipPrimary", "OnEquipSecondary", "OnTick" }) do coreCount[n] = #(handlers[n] or {}) end
local function fireCore(name, ...) for i = 1, coreCount[name] do handlers[name][i](...) end end
require "TimedActions/PlasmaSaber/PSB_CellActions"
function HANDS(ev, ...) if MODE == "server" then fireCore(ev, ...) else fire(ev, ...) end end
modFile(DROP)
modFile(CLIENT)
modFile(GLOW)
local PSB = PlasmaSaber
if MUT and MUTATIONS[MUT][1] == "absent" then os.exit(3) end

-- ---------------------------------------------------------------- outils du banc
local function passes(n) for _ = 1, n * 10 do fire("OnPlayerUpdate", player) end end     -- n passages de surveillance
local function scan() MS = MS + 1000; fire("OnTick") end                                -- une recherche de la lueur
local function minute() fire("EveryOneMinute") end
local function near(a, b, what) assert(math.abs(a - b) < 1e-6, what .. " : " .. tostring(a) .. " au lieu de " .. tostring(b)) end
local function newSaber(charge)
  local s = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber"))
  s:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = charge }
  return s
end
local function hold(s) player:setPrimaryHandItem(s); player:setSecondaryHandItem(s) end
local function ignite(s) hold(s); PSB.setLit(player, s, true, false, "test"); passes(1) end
-- « Lâcher » : le menu du jeu met ISUnequipAction(…, "drop") puis le transfert vers le sol
local function unequipFor(s, reason)
  local a = ISUnequipAction:new(player, s, 1, reason)
  a:start(); a:perform(); if MODE ~= "client" then a:complete() end
  return a
end
local function drop(s, x, y, z) unequipFor(s, "drop"); passes(6); toGround(s, x, y, z); passes(1) end
local function ok(s) say("  ok : " .. s) end

-- ---------------------------------------------------------------- scénarios
say("== solo : lâcher le sabre allumé, il reste allumé, la lueur s'allume")
local s1 = newSaber(0.5)
ignite(s1)
assert(s1:isActivated() and s1.sprite == "PlasmaSaber.SaberLit", "allumé en main")
drop(s1, 105, 100, 0)
assert(s1:isActivated(), "lâché : la lame reste allumée")
near(PSB.groundSince(s1), 10.0, "heure de pose")
assert(retracts == 0, "pas de son d'extinction en le lâchant")
scan()
assert(#lamps == 1 and lamps[1].x == 105 and lamps[1].y == 100 and lamps[1].z == 0, "une lumière sur sa case")
assert(lamps[1].radius == 2 and lamps[1].r > lamps[1].b and lamps[1].r <= 0.7, "rayon 2, blanc chaud, faible")
ok("lâché allumé : reste allumé, heure notée, une lumière de rayon 2 sur sa case")

say("== la lame use la cellule au sol au même rythme qu'en main ; la lueur s'éteint à 0")
NOW = 11.0; scan()
near(PSB.currentCharge(s1), 0.5 - 60 / 240, "charge estimée après une heure")
assert(#lamps == 1, "encore allumée à 25 %")
NOW = 10.0 + 119 / 60; scan(); assert(#lamps == 1, "encore un peu de charge à 119 min")
NOW = 10.0 + 121 / 60; scan(); assert(#lamps == 0, "plus de lueur quand la charge estimée est vide")
near(PSB.getCharge(s1), 0.5, "rien n'est retiré tant qu'il est au sol")
ok("charge estimée = charge - minutes au sol / 240 ; lueur éteinte à 0, cellule pas touchée au sol")

say("== ramassé vide : la charge est retirée, la lame s'éteint")
pickUp(s1); minute()                      -- le règlement éteint lui-même la lame (en multijoueur, c'est le serveur)
near(PSB.getCharge(s1), 0, "cellule vide au ramassage")
assert(not s1:isActivated() and s1.sprite == "PlasmaSaber.Saber", "éteint au règlement, modèle sans lame")
assert(PSB.groundSince(s1) == nil, "heure effacée")
passes(6)
ok("ramassé après 2 h : cellule à 0, sabre éteint, heure effacée")

say("== ramassé avec de la charge : retirée une seule fois, rangé = éteint")
local s2 = newSaber(0.5)
ignite(s2); NOW = 20.0; drop(s2, 101, 100, 0); scan(); assert(#lamps == 1, "lueur de s2")
NOW = 21.0; pickUp(s2); passes(6)
assert(not s2:isActivated(), "ramassé allumé, rangé dans l'inventaire : éteint")
scan(); assert(#lamps == 0, "plus de lueur une fois ramassé")
minute(); near(PSB.getCharge(s2), 0.25, "une heure au sol retirée")
minute(); NOW = 25.0; minute(); near(PSB.getCharge(s2), 0.25, "retirée une seule fois")
ok("une heure au sol = 25 % retirés, une seule fois ; sabre ramassé éteint")

say("== ramassé puis rangé dans la seconde : l'heure de pose ne part pas avec lui (0.2.13)")
do
  local s = newSaber(0.5)
  ignite(s); NOW = 26.0; drop(s, 101, 100, 0); NOW = 26.5; pickUp(s)
  PSB.setLit(player, s, false, false, "test")            -- solo : éteint par la surveillance, aucun OnTick depuis
  assert(PSB.groundSince(s) == nil, "solo : l'heure de pose reste après l'extinction")
  near(PSB.getCharge(s), 0.5 - 30 / 240, "solo : temps au sol")
  -- repris en main allumé, puis « Déséquiper » : c'est le jeu qui l'éteint, sans PSB.setLit
  local t = newSaber(0.5)
  ignite(t); NOW = 27.0; drop(t, 101, 100, 0); NOW = 27.5; pickUp(t); hold(t)
  unequipFor(t, nil)
  assert(not t:isActivated() and PSB.groundSince(t) == nil, "déséquipé : l'heure de pose reste")
  near(PSB.getCharge(t), 0.5 - 30 / 240, "déséquipé : temps au sol")
  -- serveur : ramassé encore allumé, il est réglé sans attendre l'extinction, en moins d'une demi-seconde
  MODE = "server"
  local u = newSaber(0.5)
  u:setActivated(true); PSB.applyState(u, nil); NOW = 28.0; PSB.markGround(u); NOW = 28.5
  MS = MS + 6000; fire("OnTick"); assert(PSB.groundSince(u) == nil, "serveur : ramassé encore allumé, pas réglé")
  near(PSB.getCharge(u), 0.5 - 30 / 240, "serveur : temps au sol")
  local v = newSaber(0.5)
  v:setActivated(true); PSB.applyState(v, nil); PSB.markGround(v); v:setActivated(false)
  MS = MS + 400; fire("OnTick"); assert(PSB.groundSince(v) == nil, "serveur : 400 ms après, pas réglé")
  -- serveur : lâché allumé (le vrai geste), 2 s au sol, ramassé encore allumé : réglé avant qu'on puisse le ranger, alors que la
  -- pose date de moins de 5 s ; posé et encore au sol au premier passage, il n'est pas éteint
  local y = newSaber(0.5); hold(y); y:setActivated(true); PSB.applyState(y, player); NOW = 28.6; MS = MS + 6000
  local drop1 = ISUnequipAction:new(player, y, 1, "drop"); drop1:complete()
  toGround(y, 400, 400, 0)                             -- hors de portée de la lueur, que le serveur n'a pas (client/)
  for _ = 1, 4 do MS = MS + 500; fire("OnTick") end
  assert(y:isActivated() and PSB.groundSince(y) == 28.6, "serveur : posé allumé, éteint ou sans heure de pose au sol")
  NOW = 28.6 + 2 / 60; pickUp(y); MS = MS + 300; fire("OnTick")
  assert(PSB.groundSince(y) == nil, "serveur : ramassé 2 s après la pose, l'heure reste, il la garderait dans une caisse")
  near(PSB.getCharge(y), 0.5 - 2 / 240, "serveur : ramassé 2 s après la pose, temps au sol")
  -- chez le joueur d'un serveur, rien n'est réglé : c'est le serveur qui le fait
  MODE = "client"
  local w = newSaber(0.5)
  w:setActivated(true); w:getModData()[PSB.GROUND] = 27.0
  PSB.setLit(player, w, false, false, "test")
  assert(PSB.groundSince(w) == 27.0 and PSB.getCharge(w) == 0.5, "client : réglé dans le jeu du joueur")
  MODE = "solo"; NOW = 29.0
  for _, x in ipairs({ s, t, u, v, w, y }) do inv:Remove(x) end
  player.prim, player.sec = nil, nil
end
ok("éteint, déséquipé ou lu par le serveur : le temps au sol est réglé avant qu'on puisse le ranger")

say("== coup porté juste après le ramassage : le temps au sol compte d'abord")
local s3 = newSaber(0.5)
ignite(s3); NOW = 30.0; drop(s3, 102, 100, 0); NOW = 30.5; pickUp(s3); hold(s3)
PSB.setLit(player, s3, true, false, "test")
fire("OnWeaponHitCharacter", player, {}, s3, 5)
near(PSB.getCharge(s3), 0.5 - 30 / 240 - 0.005, "charge après le coup")
assert(PSB.groundSince(s3) == nil, "heure effacée au premier coup")
PSB.setLit(player, s3, false, false, "test"); player.prim, player.sec = nil, nil
ok("coup juste après le ramassage : 30 min au sol + un coup retirés")

say("== retirer la cellule juste après le ramassage")
local s4 = newSaber(0.5)
ignite(s4); NOW = 40.0; drop(s4, 103, 100, 0); NOW = 41.0; pickUp(s4)
s4:setActivated(false)                    -- sur un serveur, éteint par le message du joueur, sans PSB.setLit
local act = PSB_RemoveCellAction:new(player, s4); act:complete()
local back = inv:getAllTypeRecurse("PlasmaSaber.SaberCell")
near(back:get(back:size() - 1):getCurrentUsesFloat(), 0.25, "cellule rendue avec la charge moins le temps au sol")
ok("cellule retirée tout de suite : 25 %, pas 50 %")

say("== ranger le sabre (sac, ceinture) l'éteint toujours, sans heure de pose")
local s5 = newSaber(0.5)
ignite(s5); NOW = 50.0
local sentBefore, retractsBefore = synced.activated, retracts
unequipFor(s5, nil)
assert(not s5:isActivated() and synced.activated == sentBefore + 1, "le jeu l'éteint au début du rangement, avec l'envoi")
passes(6)
assert(not s5:isActivated() and PSB.groundSince(s5) == nil, "rangé : éteint, pas d'heure")
assert(retracts == retractsBefore + 1, "rangé allumé : un bruit d'extinction, un seul (" .. (retracts - retractsBefore) .. ")")
ok("rangé : éteint comme dans le jeu, avec son bruit une fois")

say("== lâcher annulé : éteint après 5 s, le temps compté")
local s6 = newSaber(0.5)
ignite(s6); NOW = 60.0; unequipFor(s6, "drop"); passes(6)
assert(s6:isActivated(), "pendant qu'on le lâche, il reste allumé")
MS = MS + 6000; NOW = 60.0 + 2 / 60; passes(6)
assert(not s6:isActivated(), "lâcher annulé : rangé, donc éteint")
minute(); near(PSB.getCharge(s6), 0.5 - 2 / 240, "les 2 minutes comptées")
ok("lâcher annulé : éteint après 5 s, 2 minutes retirées")

say("== tombé sans « Lâcher » ni « Placer » (pas d'heure de pose) : pas de lueur, éteint en solo")
local s7 = newSaber(0.5)
ignite(s7); player.prim, player.sec = nil, nil; toGround(s7, 104, 100, 0); passes(1); scan()
assert(#lamps == 0, "pas de lueur sans heure de pose")
assert(not s7:isActivated(), "solo : éteint")
pickUp(s7); inv:Remove(s7)
ok("sans heure de pose : ni lueur ni lumière gratuite")

say("== marquer un sabre éteint ou vide : refusé")
local s8 = newSaber(0.5)
assert(not PSB.markGround(s8) and PSB.groundSince(s8) == nil, "éteint : pas d'heure")
s8:setActivated(true); s8:getModData().PSB_cell.charge = 0
assert(not PSB.markGround(s8) and PSB.groundSince(s8) == nil, "vide : pas d'heure")
inv:Remove(s8)
ok("heure notée seulement pour un sabre allumé avec de la charge")

say("== ramassé allumé puis relâché dans la même minute : le premier temps au sol est compté")
local s9 = newSaber(0.5)
s9:setActivated(true); NOW = 65.0
assert(PSB.markGround(s9), "posé allumé")
NOW = 65.5
assert(PSB.markGround(s9), "ramassé et relâché une demi-heure plus tard")
near(PSB.getCharge(s9), 0.5 - 30 / 240, "les 30 premières minutes retirées de la cellule")
near(PSB.groundSince(s9), 65.5, "l'heure repart de la nouvelle pose")
NOW = 65.75; near(PSB.currentCharge(s9), 0.5 - 45 / 240, "45 minutes en tout")
s9:getModData().PSB_cell.charge = 1 / 240
assert(not PSB.markGround(s9) and PSB.groundSince(s9) == nil and not s9:isActivated(), "cellule vidée au sol : éteint, pas d'heure")
inv:Remove(s9)
ok("reposé : aucun temps au sol oublié")

say("== dix sabres allumés au sol : six lumières au plus, les plus proches ; une recherche par seconde")
local many = {}
NOW = 70.0
for k = 1, 10 do
  local s = newSaber(0.5); s:setActivated(true); s:getModData()[PSB.GROUND] = NOW
  toGround(s, 100 + k, 100, 0); table.insert(many, s)
end
scan()
assert(#lamps == 6, "plafond de 6 lumières, " .. #lamps .. " trouvées")
for _, l in ipairs(lamps) do assert(l.x <= 106, "les plus proches d'abord") end
for k = 1, 5 do local s = many[k]; for i, wo in ipairs(s.sq.objs) do if wo.item == s then table.remove(s.sq.objs, i) end end end
scan(); assert(#lamps == 5, "les 5 restants")
for _, l in ipairs(lamps) do assert(l.x >= 106, "lumières des sabres ramassés retirées") end
local calls = sqCalls
MS = MS + 1000                                    -- une recherche est due ; puis 30 images en moins d'une seconde
for _ = 1, 31 do fire("OnTick"); MS = MS + 16 end
assert(sqCalls - calls == (2 * PSB.GLOW.range + 1) ^ 2, "une seule recherche en une demi-seconde, " .. (sqCalls - calls) .. " cases lues")
player.x = 300; scan(); assert(#lamps == 0, "trop loin : lumières retirées")
player.x = 100.5; scan(); assert(#lamps == 5, "de retour")
for k = 6, 10 do many[k]:setActivated(false) end
scan(); assert(#lamps == 0, "éteints : plus de lumières")
ok("6 lumières au plus, les plus proches ; une recherche par seconde ; retirées si loin, ramassé ou éteint")

say("== multijoueur, chez un joueur : le sabre d'un autre au sol")
MODE = "client"
NOW = 80.0
local o = newItem("PlasmaSaber.PlasmaSaber"); o:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 0.5 }
o:setActivated(true); o:getModData()[PSB.GROUND] = 79.5          -- reçu du serveur avec l'objet
toGround(o, 101, 101, 0); scan()
assert(#lamps == 1, "lueur du sabre d'un autre joueur")
minute(); assert(PSB.groundSince(o) ~= nil and PSB.getCharge(o) == 0.5, "le joueur ne règle rien (serveur seulement)")
NOW = 81.6; scan(); assert(#lamps == 0, "charge estimée vide : plus de lueur")
local u = newItem("PlasmaSaber.PlasmaSaber"); u:setActivated(true); u:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 0.5 }
toGround(u, 102, 101, 0); scan(); assert(#lamps == 0, "sans heure de pose : pas de lueur")
local before = synced.activated
hold(u); passes(1); player.prim, player.sec = nil, nil   -- vu allumé « en main », puis au sol
passes(2); assert(u:isActivated() and synced.activated == before, "le joueur n'éteint pas un objet au sol (le serveur décide)")
ok("joueur : lueur des sabres des autres, rien de réglé chez lui, pas d'envoi pour un objet au sol")

say("== multijoueur, chez un joueur : ramassé vidé au sol, pas encore réglé par le serveur")
for i, wo in ipairs(o.sq.objs) do if wo.item == o then table.remove(o.sq.objs, i) end end
o.world = nil; inv:AddItem(o); hold(o)
assert(not o:isActivated(), "pris en main vidé : la lame s'éteint")
PSB.toggle(player, o)                     -- essaie de rallumer
assert(not o:isActivated(), "rallumage refusé : charge estimée vide")
player.prim, player.sec = nil, nil
ok("rallumer un sabre vidé au sol est refusé avant même le passage du serveur")

say("== multijoueur, chez un joueur : sabre lâché, l'objet n'est plus chez lui")
local g = newSaber(0.5); hold(g); g:setActivated(true); passes(1)
local a = unequipFor(g, "drop")
player.prim, player.sec = nil, nil        -- le serveur a retiré le sabre des mains (sendEquip)
inv:Remove(g)                             -- puis l'a mis au sol ; l'ancienne copie n'est plus nulle part
before = synced.activated
MS = MS + 6000; passes(7)
assert(synced.activated == before, "aucun envoi pour une copie partie au sol")
ok("joueur : pas d'extinction ni d'envoi pour un sabre parti au sol")

say("== multijoueur, sur le serveur : lâché allumé, puis ramassé et réglé à la minute")
MODE = "server"
local sv = newSaber(0.5); hold(sv); sv:setActivated(true)
NOW = 90.0
local a2 = ISUnequipAction:new(player, sv, 1, "drop"); a2:complete()
assert(sv:isActivated() and PSB.groundSince(sv) == 90.0, "serveur : reste allumé, heure notée")
assert(sv.sprite == "PlasmaSaber.SaberLit", "serveur : modèle à lame avant d'aller au sol (allumé et lâché dans la même minute)")
toGround(sv, 110, 110, 0); NOW = 90.5; MS = MS + 6000; pickUp(sv)
before = synced.charge
local beforeMd = synced.moddata
minute()
near(PSB.getCharge(sv), 0.5 - 30 / 240, "serveur : 30 min retirées")
assert(synced.charge > before, "serveur : la charge réglée est envoyée au joueur")
assert(synced.moddata == beforeMd, "serveur : plus de syncItemModData (à tous les joueurs proches)")
near(synced.lastCharge.charge, 0.5 - 30 / 240, "serveur : la charge envoyée est celle du serveur")
assert(synced.lastCharge.id == sv.id and synced.lastCharge.cell == true and synced.lastCharge.ground == nil, "serveur : sabre, cellule, heure de pose effacée")
ok("serveur : heure notée à la pose, charge réglée à la minute après le ramassage et envoyée")

say("== posé allumé pendant que la minute de jeu passe (0.2.10) : l'heure de pose reste, la lame use sa cellule au sol")
for _, m in ipairs({ "server", "solo" }) do
  for _, reason in ipairs({ "drop", "place" }) do
    MODE = m; NOW = 200.0; MS = MS + 100000
    local s = newSaber(0.5); hold(s); s:setActivated(true); PSB.applyState(s, player)
    local a = ISUnequipAction:new(player, s, 1, reason)
    if m == "solo" then a:start() end                -- le serveur n'appelle que complete()
    a:complete()
    NOW = NOW + 1 / 60; minute()                     -- la minute passe avant que le transfert finisse
    assert(PSB.groundSince(s) ~= nil, m .. ", " .. reason .. " : heure de pose effacée par la minute")
    toGround(s, 111, 111, 0); NOW = 200.0 + 0.5; MS = MS + 6000; pickUp(s)
    fire("OnTick"); assert(PSB.dropping[s:getID()] == nil, m .. " : pose finie pas oubliée")
    minute()
    near(PSB.getCharge(s), 0.5 - 30 / 240, m .. ", " .. reason .. " : 30 min au sol retirées")
    inv:Remove(s)
  end
end
MODE = "client"; MS = MS + 100000                    -- chez le joueur d'un serveur : start() seulement
local mine = newSaber(0.5); hold(mine); mine:setActivated(true)
ISUnequipAction:new(player, mine, 1, "drop"):start()
player.prim, player.sec = nil, nil                  -- le serveur a vidé les mains, le transfert n'est pas fini
passes(2)
assert(mine:isActivated(), "joueur : le sabre qu'il lâche s'éteint en chemin")
-- serveur figé 12 s : le transfert attend toujours dans la file, puis la pose est annulée
ISTimedActionQueue.queues[player] = { queue = { { item = "autre chose" }, { item = mine } } }
for _ = 1, 12 do MS = MS + 1000; passes(1) end
assert(mine:isActivated(), "joueur : serveur figé 12 s, le sabre qu'il lâche s'éteint")
ISTimedActionQueue.queues[player] = { queue = {} }
for _ = 1, 7 do MS = MS + 1000; passes(1) end
assert(not mine:isActivated(), "joueur : pose annulée, le sabre reste allumé dans le sac")
ISTimedActionQueue.queues[player] = nil
inv:Remove(mine); MODE = "solo"
ok("heure de pose gardée, 30 min retirées, pose oubliée ensuite (serveur et solo, lâché et posé)")

-- ---------------------------------------------------------------- 0.2.5 : multijoueur (audit du 04/12/2026)
say("== multijoueur, sur le serveur : un sabre « allumé » vide ou sans cellule ne tue pas d'un coup (triche)")
-- Le serveur pose l'état allumé envoyé par n'importe quel client (SyncItemActivatedPacket.processServer : seul
-- contrôle, canBeActivated) : un client modifié peut « allumer » un sabre vide ou sans cellule. Le serveur lit sa
-- propre copie du sabre ; le jeu d'un joueur normal n'allume jamais un sabre sans charge (PSB.toggle).
MODE = "server"
local function Zombie(h)
  local z = { isZombie = true, h = h, dead = false, sets = 0 }
  function z:getHealth() return self.h end
  function z:setHealth(v) self.h = v; self.sets = self.sets + 1 end
  function z:isDead() return self.dead end
  return z
end
-- l'événement du coup (le banc n'applique pas les dégâts : un zombie « condamné » a eu sa santé changée par le mod)
local function hitZ(z, w) fire("OnWeaponHitCharacter", player, z, w, 8.0); fire("OnTick") end
local legit = newSaber(0.5); hold(legit); legit:setActivated(true)
local zl = Zombie(3.8); hitZ(zl, legit)
assert(zl.sets >= 1, "serveur : un sabre allumé et chargé tue toujours d'un coup")
near(PSB.getCharge(legit), 0.5 - 0.005, "serveur : le coup consomme toujours")
local empty = newSaber(0); hold(empty); empty:setActivated(true)
local ze = Zombie(3.8); hitZ(ze, empty)
assert(ze.sets == 0, "serveur : sabre « allumé » avec une cellule vide : pas de coup mortel")
local nocell = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber")); hold(nocell); nocell:setActivated(true)
local zn = Zombie(3.8); hitZ(zn, nocell)
assert(zn.sets == 0, "serveur : sabre « allumé » sans cellule : pas de coup mortel")
NOW = 100.0
local worn = newSaber(0.25); worn:getModData()[PSB.GROUND] = NOW - 2   -- 2 h allumé au sol : 50 % usés, plus rien
hold(worn); worn:setActivated(true)
local zw = Zombie(3.8); hitZ(zw, worn)
assert(zw.sets == 0, "serveur : sabre vidé au sol, pas encore réglé : pas de coup mortel")
ok("serveur : un coup tue seulement avec de la charge (cellule vide, sans cellule, vidée au sol : non ; chargée : oui)")

say("== multijoueur, sur le serveur : un sabre allumé sans cellule est éteint à la minute, le joueur est prévenu")
hold(nocell); nocell:setActivated(true); PSB.applyState(nocell, player)
local sent = synced.activated
minute()
assert(not nocell:isActivated(), "serveur : allumé sans cellule = éteint à la minute")
assert(synced.activated == sent + 1, "serveur : l'état éteint est envoyé au joueur qui le tient")
assert(nocell.sprite == "PlasmaSaber.Saber", "serveur : modèle sans lame")
hold(empty); empty:setActivated(true); minute()
assert(not empty:isActivated(), "serveur : allumé avec une cellule vide = éteint à la minute (comme avant)")
hold(legit); legit:setActivated(true); sent = synced.activated; minute()
assert(legit:isActivated() and synced.activated == sent, "serveur : un sabre chargé reste allumé, rien d'envoyé")
player.prim, player.sec = nil, nil
ok("serveur : sabre allumé sans cellule ou vide éteint à la minute ; un sabre chargé reste allumé")

say("== multijoueur, sur le serveur : à peine allumé, le sabre frappe déjà avec sa lame")
do
  local function door(s) return s:getDoorDamage() end
  local on, off = PSB.STATS.on.door, PSB.STATS.off.door
  local h = newSaber(0.5); hold(h); MS = MS + 300; fireCore("OnTick")
  assert(door(h) == off, "éteint : dégâts de la poignée")
  h:setActivated(true); MS = MS + 300; fireCore("OnTick")
  assert(door(h) == on, "allumé depuis un quart de seconde : dégâts de la lame, sans attendre la minute")
  h:setActivated(false); MS = MS + 300; fireCore("OnTick")
  assert(door(h) == off, "éteint depuis un quart de seconde : dégâts de la poignée")
  local v = newSaber(0); hold(v); MS = MS + 300; fireCore("OnTick"); v:setActivated(true); MS = MS + 300; fireCore("OnTick")
  assert(door(v) ~= on, "allumé sans charge : pas les dégâts de la lame")
  player.prim, player.sec = nil, nil
end
ok("serveur : dégâts de la lame un quart de seconde après l'allumage")

say("== multijoueur, sur le serveur : la copie du serveur prend le modèle éteint avant d'aller au sol")
-- L'état éteint arrive du joueur par SyncItemActivatedPacket.processServer (setActivated seulement : le modèle ne
-- change pas). C'est la copie du serveur qui part chez tous les joueurs quand le sabre est posé (HandWeapon.save
-- écrit le modèle ; posé, une arme sans WorldStaticModel montre ce modèle : HandWeapon.getStaticModel).
local sd = newSaber(0.5); hold(sd); sd:setActivated(true); PSB.applyState(sd, player)
assert(sd.sprite == "PlasmaSaber.SaberLit", "allumé en main sur le serveur")
sd:setActivated(false)                                   -- éteint par le joueur, reçu par le serveur
local a3 = ISUnequipAction:new(player, sd, 1, "drop"); a3:complete()
assert(not sd:isActivated() and sd.sprite == "PlasmaSaber.Saber", "éteint puis lâché dans la même minute : posé sans lame")
local sb = newSaber(0.5); sb:setActivated(true); PSB.applyState(sb, player)
sb:setActivated(false)                                   -- ramassé allumé, éteint dans le sac par le joueur
minute()
assert(sb.sprite == "PlasmaSaber.Saber", "éteint dans le sac : modèle sans lame à la minute (avant d'être posé depuis le sac)")
ok("serveur : sabre éteint puis lâché, ou éteint dans le sac, posé ensuite sans lame")

-- 0.2.10 : les mains se vident sans ISUnequipAction (mort, chute, glissé à la ceinture). Le serveur vide les mains AVANT
-- de recevoir l'état éteint du porteur (EquipPacket, puis SyncItemActivatedPacket : essayé avec les classes du jeu 42.23)
say("== serveur : sabre allumé tombé des mains, ou glissé à la ceinture : sans lame pour les autres")
do
  local function emptied()
    player.prim = nil; fireCore("OnEquipPrimary", player, nil)
    player.sec = nil; fireCore("OnEquipSecondary", player, nil)
  end
  for _, before in ipairs({ true, false }) do
    local f = newSaber(0.5); hold(f); f:setActivated(true); PSB.applyState(f, player)
    if before then f:setActivated(false) end
    emptied()
    if before then assert(f.sprite == "PlasmaSaber.Saber", "déjà éteint : sans lame dans l'instant") end
    f:setActivated(false); fireCore("OnTick")
    assert(f.sprite == "PlasmaSaber.Saber", "éteint juste après : sans lame au tick suivant")
    inv:Remove(f)
  end
  -- d'une main à deux : les mains se vident puis se remplissent, il reste allumé
  local f = newSaber(0.5); hold(f); f:setActivated(true); PSB.applyState(f, player)
  emptied(); hold(f); fireCore("OnTick")
  assert(f:isActivated() and f.sprite == "PlasmaSaber.SaberLit", "repris dans le même tick : éteint")
  emptied(); fireCore("OnTick")
  assert(not f:isActivated() and f.sprite == "PlasmaSaber.Saber", "mains vidées sans message : resté allumé")
  -- lâché allumé : il le reste, même si le serveur se fige avant le tick suivant
  f:setActivated(true); hold(f); PSB.applyState(f, player)
  ISUnequipAction:new(player, f, 1, "drop"):complete(); fireCore("OnEquipPrimary", player, nil)
  MS = MS + 12000; fireCore("OnTick")
  assert(f:isActivated() and f.sprite == "PlasmaSaber.SaberLit", "lâché allumé : éteint par la surveillance des mains")
  inv:Remove(f)
  -- un zombie change aussi d'objet en main ; en solo et chez un joueur, rien
  fireCore("OnEquipPrimary", { isZombie = true }, nil)
  for _, m in ipairs({ "client", "solo" }) do
    MODE = m
    f = newSaber(0.5); f.sprite = "PlasmaSaber.SaberLit"
    fireCore("OnEquipPrimary", player, nil)
    assert(f.sprite == "PlasmaSaber.SaberLit", m .. " : la surveillance des mains est au serveur")
    inv:Remove(f)
  end
  MODE = "server"
  ok("serveur : tombé des mains ou à la ceinture, sans lame ; d'une main à deux et lâché allumé, inchangé")
end

say("== multijoueur, chez un joueur : le sabre tenu par un autre joueur prend le modèle de son état")
MODE = "client"
local other = { isPlayer = true, resets = 0 }
function other:isLocalPlayer() return false end
function other:getPrimaryHandItem() return self.prim end
function other:getSecondaryHandItem() return self.sec end
function other:resetEquippedHandsModels() self.resets = self.resets + 1 end
function other:isDead() return false end
function other:isHandItem(it) return it ~= nil and (it == self.prim or it == self.sec) end
function other:getAttachedItems()
  local l = self.attached or {}
  return { size = function() return #l end, getItemByIndex = function(_, i) return l[i + 1] end }
end
local online, asked = { player, other }, 0
function getOnlinePlayers() asked = asked + 1; return newList(online) end
local function frames(n) for _ = 1, n do fire("OnTick") end end
-- il prend son sabre éteint (EquipPacket : l'objet arrive en entier, avec l'état et le modèle de la copie du serveur)
local rs = newItem("PlasmaSaber.PlasmaSaber"); rs:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 0.8 }
other.prim, other.sec = rs, rs
frames(30)
assert(rs.sprite == "PlasmaSaber.Saber", "éteint : poignée seule")
-- il l'allume : SyncItemActivatedPacket.processClient pose l'état allumé sur l'objet qu'il tient, pas le modèle
rs:setActivated(true)
frames(30)
assert(rs.sprite == "PlasmaSaber.SaberLit", "allumé chez l'autre joueur : la lame apparaît")
assert(other.resets >= 1, "le modèle en main est refait (resetEquippedHandsModels)")
local r = other.resets; frames(90)
assert(other.resets == r and rs.sprite == "PlasmaSaber.SaberLit", "rien n'est refait tant que l'état ne change pas")
rs:setActivated(false); frames(30)
assert(rs.sprite == "PlasmaSaber.Saber", "éteint chez l'autre joueur : la lame disparaît")
-- joueur qui arrive plus tard, ou qui revient à portée : le jeu renvoie l'objet en entier (GameServer.sendPlayerConnected,
-- EquipPacket), un NOUVEL objet au même numéro, avec le modèle de la copie du serveur, qui peut avoir une minute de retard
local late = newItem("PlasmaSaber.PlasmaSaber"); late.id = rs.id; late:setActivated(true); late.sprite = "PlasmaSaber.Saber"
other.prim, other.sec = late, late; frames(30)
assert(late.sprite == "PlasmaSaber.SaberLit", "arrivé plus tard : allumé avec sa lame")
local back2 = newItem("PlasmaSaber.PlasmaSaber"); back2.id = rs.id; back2:setActivated(true); back2.sprite = "PlasmaSaber.Saber"
other.prim, other.sec = back2, back2; frames(30)
assert(back2.sprite == "PlasmaSaber.SaberLit", "revenu à portée, même état qu'avant : le nouvel objet a quand même sa lame")
-- 0.2.10 : revenu lame allumée : le modèle sauvegardé est bon, pas les valeurs (portes, arbres, critique, sons)
local back4 = newItem("PlasmaSaber.PlasmaSaber"); back4.id = rs.id; back4:setActivated(true); back4.sprite = "PlasmaSaber.SaberLit"
other.prim, other.sec = back4, back4; frames(30)
assert(back4:getDoorDamage() == PlasmaSaber.STATS.on.door and back4._setTreeDamage == PlasmaSaber.STATS.on.tree
  and back4._setCriticalChance == PlasmaSaber.STATS.on.crit, "revenu lame allumée : valeurs du sabre éteint gardées")
local back3 = newItem("PlasmaSaber.PlasmaSaber"); back3.id = rs.id; back3.sprite = "PlasmaSaber.SaberLit"
other.prim, other.sec = back3, back3; frames(30)
assert(back3.sprite == "PlasmaSaber.Saber", "revenu à portée, éteint entre-temps : sans lame")
-- 0.2.10 : glissé allumé à la ceinture : la copie accrochée arrive avec le modèle allumé
local belt = newItem("PlasmaSaber.PlasmaSaber"); belt.id = rs.id; belt:setActivated(true); belt.sprite = "PlasmaSaber.SaberLit"
other.prim, other.sec, other.attached = nil, nil, { newItem("PlasmaSaber.SaberCell"), belt }
r = other.resets; frames(30)
assert(belt.sprite == "PlasmaSaber.Saber" and not belt:isActivated() and other.resets == r + 1, "à la ceinture d'un autre : lame encore dessinée")
frames(60); assert(other.resets == r + 1, "à la ceinture d'un autre : modèle refait sans raison")
other.attached = nil
-- le joueur de cet ordinateur n'est pas concerné (sa propre surveillance s'en occupe, checkPlayer)
local mine = newSaber(0.5); hold(mine); mine:setActivated(true); mine.sprite = "PlasmaSaber.Saber"
frames(30)
assert(mine.sprite == "PlasmaSaber.Saber", "le sabre du joueur local n'est pas touché par cette surveillance")
player.prim, player.sec = nil, nil; inv:Remove(mine)
other.prim, other.sec = nil, nil
ok("joueur : sabre d'un autre allumé / éteint, joueur arrivé plus tard ou revenu à portée : bon modèle en 30 images")

say("== multijoueur, chez le porteur : la charge reçue du serveur (0.2.6)")
MODE = "client"
local rc = newSaber(0.9); inv:AddItem(rc)
assert(PSB.receiveCharge(player, { id = rc.id, cell = true, cellType = "PlasmaSaber.SaberCell", charge = 0.42 }), "reçue")
near(PSB.getCharge(rc), 0.42, "porteur : charge du serveur écrite")
assert(PSB.groundSince(rc) == nil, "porteur : pas d'heure de pose")
assert(PSB.receiveCharge(player, { id = rc.id, cell = true, charge = 0.4, ground = 12.5 }) and PSB.groundSince(rc) == 12.5, "porteur : heure de pose reçue")
assert(PSB.receiveCharge(player, { id = rc.id, cell = false }) and not PSB.hasCell(rc), "porteur : cellule retirée")
assert(not PSB.receiveCharge(player, { id = 987654, cell = true, charge = 1 }), "objet inconnu : rien")
local notSaber = newItem("PlasmaSaber.SaberCell"); inv:AddItem(notSaber)
assert(not PSB.receiveCharge(player, { id = notSaber.id, cell = true, charge = 1 }), "autre objet : rien")
inv:Remove(rc); inv:Remove(notSaber)
ok("porteur : charge, heure de pose et cellule retirée écrites ; objet inconnu ou autre objet ignorés")

say("== écran partagé en multijoueur (0.2.10) : la réponse va au joueur qui a agi, pas au premier")
do
  local function localPlayer(n, item)
    local p = { kills = 3, getOnlineID = function() return 20 + n end }
    function p:getInventory() return { getItemById = function(_, id) return id == item.id and item or nil end } end
    function p:getZombieKills() return self.kills end
    function p:setZombieKills(k) self.kills = k end
    return p
  end
  local s1, s2 = newSaber(0.9), newSaber(0.9)
  local p1, p2 = localPlayer(0, s1), localPlayer(1, s2)
  local realGet, realNum, realSend = getSpecificPlayer, getNumActivePlayers, sendServerCommand
  getSpecificPlayer = function(i) return ({ [0] = p1, [1] = p2 })[i] end
  getNumActivePlayers = function() return 2 end
  local wire = {}
  sendServerCommand = function(_, module, command, args) wire[#wire + 1] = { module, command, args } end
  MODE = "server"
  local onServer = newSaber(0.3); onServer.id = s2.id
  PSB.sendCharge(p2, onServer)
  MODE = "client"
  for _, w in ipairs(wire) do fire("OnServerCommand", w[1], w[2], w[3]) end
  near(PSB.getCharge(s2), 0.3, "le sabre du deuxième joueur reçoit sa charge")
  near(PSB.getCharge(s1), 0.9, "celui du premier ne change pas")
  fire("OnServerCommand", "PlasmaSaber", "kills", { n = 12, onlineID = 21 })
  assert(p2.kills == 12 and p1.kills == 3, "les zombies tués par le deuxième lui sont comptés")
  fire("OnServerCommand", "PlasmaSaber", "kills", { n = 7 })
  assert(p1.kills == 7 and p2.kills == 12, "un serveur plus ancien (sans identifiant) : le premier joueur, comme avant")
  getSpecificPlayer, getNumActivePlayers, sendServerCommand = realGet, realNum, realSend
end
ok("écran partagé : charge et zombies tués au bon joueur ; sans identifiant, au premier")

-- 0.2.10, en jeu le 2026-12-28 : à la mort, le jeu du serveur pose le sabre dans la même image, encore allumé
say("== tombé des mains allumé : chaque jeu l'éteint en le recevant au sol (0.2.10)")
do
  MODE = "client"
  local f = newItem("PlasmaSaber.PlasmaSaber"); f:setActivated(true); f.sprite = "PlasmaSaber.SaberLit"
  toGround(f, 130, 130, 0); fire("OnObjectAdded", f.world)
  assert(not f:isActivated() and f.sprite == "PlasmaSaber.Saber", "tombé des mains : encore sa lame aux yeux des joueurs")
  local g = newItem("PlasmaSaber.PlasmaSaber"); g:setActivated(true); g.sprite = "PlasmaSaber.SaberLit"; g:getModData()[PSB.GROUND] = NOW
  toGround(g, 131, 130, 0); fire("OnObjectAdded", g.world)
  assert(g:isActivated() and g.sprite == "PlasmaSaber.SaberLit", "lâché allumé : éteint à son arrivée au sol")
  fire("OnObjectAdded", { }) ; fire("OnObjectAdded", { item = newItem("Base.Apple"), getItem = function(o) return o.item end })
  MODE = "solo"
  ok("tombé des mains : sans lame ; lâché allumé : la garde ; un autre objet n'est pas touché")
end

say("== minutes sautées par un serveur dont le temps va vite (0.2.9)")
-- Banc de pz-modkit du 18/12/2026 : serveur dédié à x40, 52 appels d'EveryOneMinute pour 55,8 minutes de jeu. La lame
-- allumée compte le temps écoulé depuis l'appel d'avant (une minute au premier, au plus dix, rien s'il recule).
MODE = "solo"
local m = newSaber(1.0); ignite(m)
NOW = 200.0; minute(); near(PSB.getCharge(m), 1 - 1 / 240, "premier appel : une minute")
NOW = 200.0 + 3 / 60; minute(); near(PSB.getCharge(m), 1 - 4 / 240, "deux appels sautés : trois minutes")
NOW = 200.0 + 3.5 / 60; minute(); near(PSB.getCharge(m), 1 - 4.5 / 240, "une demi-minute : une demie, sans plancher")
NOW = 200.0 + 3.0 / 60; minute(); near(PSB.getCharge(m), 1 - 4.5 / 240, "l'heure du monde recule : rien")
NOW = 200.0 + 4.0 / 60; minute(); near(PSB.getCharge(m), 1 - 5.5 / 240, "puis repart de l'heure reculée")
NOW = 202.0; minute(); near(PSB.getCharge(m), 1 - 15.5 / 240, "deux heures d'un coup : dix au plus")
PSB.setLit(player, m, false, false, "test"); minute()
ignite(m); NOW = 203.0; minute(); near(PSB.getCharge(m), 1 - 16.5 / 240, "rallumée : repart d'une minute")
PSB.setLit(player, m, false, false, "test"); player.prim, player.sec = nil, nil; inv:Remove(m)
ok("temps écoulé compté (exact, dix minutes au plus, rien s'il recule) ; éteinte puis rallumée : une minute")

say("== multijoueur : « Retirer » puis « Insérer » en file, le serveur finit avant le joueur (0.2.9)")
-- Banc de pz-modkit du 18/12/2026 (serveur dédié) : le complete() du serveur change la cellule avant que l'action ne
-- finisse dans le jeu du joueur ; isValid(), appelé là à chaque image, disait faux, l'action s'arrêtait et stop()
-- vidait la file : « Insérer » disparaissait. Une fois commencée chez le joueur, seul le sabre est revérifié.
MODE = "client"
local q = newSaber(0.7)
local spare = inv:AddItem(newItem("PlasmaSaber.SaberCell"))
local out = PSB_RemoveCellAction:new(player, q)
assert(out:isValid(), "retirer : valable avant de commencer")
out:start()
q:getModData().PSB_cell = nil                      -- le serveur a fini : cellule retirée, charge reçue
assert(out:isValid(), "retirer : commencé chez le joueur, le serveur a déjà retiré la cellule : l'action finit")
local put = PSB_InsertCellAction:new(player, q, spare)
assert(put:isValid(), "insérer : valable (sabre vide, cellule là)")
put:start()
inv:Remove(spare); q:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 1 }   -- le serveur a fini
assert(put:isValid(), "insérer : commencé chez le joueur, le serveur a déjà pris la cellule : l'action finit")
assert(not PSB_RemoveCellAction:new(player, newItem("PlasmaSaber.PlasmaSaber")):isValid(), "retirer : sabre absent de l'inventaire")
local gone = PSB_RemoveCellAction:new(player, q); gone:start(); inv:Remove(q)
assert(not gone:isValid(), "retirer : sabre parti pendant l'action : arrêt, même commencée")
inv:AddItem(q)
local late = PSB_InsertCellAction:new(player, q, newItem("PlasmaSaber.SaberCell"))
assert(not late:isValid(), "insérer pas encore commencé : cellule absente, sabre déjà chargé : refusé")
MODE = "solo"
local solo = PSB_RemoveCellAction:new(player, q); solo:start(); q:getModData().PSB_cell = nil
assert(not solo:isValid(), "solo : tout est revérifié, même commencée")
inv:Remove(q)
ok("joueur : une action commencée finit quand le serveur a déjà changé la cellule ; sabre parti : arrêt ; solo : tout revérifié")

say("== réparer un sabre avec un autre sabre qui porte une cellule (0.2.9)")
-- Partie hébergée du 18/12/2026 : le jeu a consommé le sabre à cellule pleine ; la cellule disparaissait avec lui.
MODE = "server"
local others = inv:getAllTypeRecurse("PlasmaSaber.PlasmaSaber")
for i = others:size() - 1, 0, -1 do inv:Remove(others:get(i)) end   -- les sabres des cas d'avant
local broken = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber"))
local full = newSaber(0.8)
local function cellsNow() return inv:getAllTypeRecurse("PlasmaSaber.SaberCell"):size() end
local n0 = cellsNow()
FIXWITH = "saber"
assert(ISFixAction.complete({ character = player, item = broken }) == true, "le jeu répare")
assert(broken.repaired and not inv:contains(full), "le sabre à cellule est consommé (comme le jeu)")
assert(cellsNow() == n0 + 1, "une cellule rendue")
local back = inv:getAllTypeRecurse("PlasmaSaber.SaberCell"):get(cellsNow() - 1)
near(back:getCurrentUsesFloat(), 0.8, "avec sa charge")
assert(back:getModData().PSB_v, "marquée (jamais prise pour une ancienne cellule)")
inv:Remove(back)
local empty = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber"))
ISFixAction.complete({ character = player, item = broken })
assert(not inv:contains(empty) and cellsNow() == n0, "sabre sans cellule consommé : rien de rendu")
broken:getModData().PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 0.4 }
local kept = newSaber(0.6)
FIXWITH = "scrap"
ISFixAction.complete({ character = player, item = broken })
assert(inv:contains(kept) and cellsNow() == n0, "réparé avec des pièces : aucun sabre consommé, rien de rendu")
FIXWITH = "saber"
ISFixAction.complete({ character = player, item = broken })
assert(cellsNow() == n0 + 1 and PSB.getCharge(broken) == 0.4, "le sabre réparé garde sa cellule ; celle de l'autre revient")
FIXWITH = "break"
ISFixAction.complete({ character = player, item = broken })
assert(not inv:contains(broken) and cellsNow() == n0 + 2, "réparation ratée, sabre cassé : sa cellule revient")
near(inv:getAllTypeRecurse("PlasmaSaber.SaberCell"):get(cellsNow() - 1):getCurrentUsesFloat(), 0.4, "avec sa charge")
for _ = 1, 2 do local l = inv:getAllTypeRecurse("PlasmaSaber.SaberCell"); inv:Remove(l:get(l:size() - 1)) end
FIXWITH = nil; MODE = "solo"
ok("réparation avec un sabre à cellule, ou sabre cassé par la réparation : la cellule revient avec sa charge, marquée ; sinon rien")

say("== insérer une cellule glissée entre-temps dans le sac (0.2.10)")
MODE = "server"
local sk = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber"))
local moved = inv:AddItem(newItem("PlasmaSaber.SaberCell"))
local ins = PSB_InsertCellAction:new(player, sk, moved)
inv:Remove(moved); bag:AddItem(moved)                       -- le transfert vers le sac se finit avant l'action
assert(ins:isValid() and ins:complete() == true, "serveur : acceptée, la cellule est trouvée dans le sac")
assert(PSB.getCharge(sk) == 1 and moved.container == nil and #bag.items == 0, "la cellule a quitté le sac : pas de double")
assert(removedFrom == bag, "les joueurs sont prévenus pour le sac")
-- client modifié : autre chose qu'un sabre ou qu'une cellule
local junk = inv:AddItem(newItem("Base.Hammer"))
local sk2 = inv:AddItem(newItem("PlasmaSaber.PlasmaSaber"))
assert(PSB_InsertCellAction:new(player, sk2, junk):complete() == false and inv:contains(junk) and not PSB.hasCell(sk2), "un marteau n'est pas une cellule")
local good = inv:AddItem(newItem("PlasmaSaber.SaberCell"))
assert(PSB_InsertCellAction:new(player, junk, good):complete() == false and inv:contains(good) and junk.md == nil, "un marteau n'est pas un sabre")
for _, x in ipairs({ sk, sk2, junk, good }) do inv:Remove(x) end
ok("serveur : la cellule est retirée de là où elle est ; ni double, ni autre objet")

say("== ramassé puis rangé avant la minute de jeu : le temps passé rangé, lame éteinte, ne compte pas (0.2.10)")
local onlineBefore = getOnlinePlayers
getOnlinePlayers = function() return newList({ player }) end      -- plus haut : les autres joueurs de la surveillance
for _, mode in ipairs({ "solo", "server" }) do
  MODE = mode; NOW = 100.0
  local st = newSaber(1)
  if mode == "solo" then ignite(st) else hold(st); st:setActivated(true) end
  unequipFor(st, "drop")
  scan(); scan()                                            -- la pose dure : le sabre est encore dans l'inventaire
  assert(PSB.groundSince(st) == 100.0, mode .. " : en train d'être posé, l'heure de pose reste")
  toGround(st, 120, 100, 0)
  NOW = NOW + 5 / 60                                        -- 5 minutes de jeu au sol
  pickUp(st)
  scan()
  if mode == "solo" then MS = MS + 2000; passes(8) else st:setActivated(false) end     -- éteint par le jeu du joueur
  assert(not st:isActivated(), mode .. " : ramassé, éteint")
  scan()
  near(PSB.getCharge(st), 1 - 5 / 240, mode .. " : réglé en une seconde")
  assert(PSB.groundSince(st) == nil, mode .. " : heure de pose effacée")
  inv:Remove(st)                                            -- rangé dans un coffre
  NOW = NOW + 10
  inv:AddItem(st); minute(); scan()
  near(PSB.getCharge(st), 1 - 5 / 240, mode .. " : 10 heures rangé, rien de plus")
  inv:Remove(st); player.prim, player.sec = nil, nil
end
MODE = "client"
local cl = newSaber(1); cl:getModData()[PSB.GROUND] = 90.0
scan(); assert(PSB.groundSince(cl) == 90.0, "jeu d'un joueur : c'est le serveur qui règle")
inv:Remove(cl)
MODE = "solo"; getOnlinePlayers = onlineBefore
ok("solo et serveur : réglé dès qu'il est éteint ; posé en ce moment ou chez un joueur : laissé")

say("== changer de prise (0.2.10) : l'action du jeu vide les mains puis les remplit, le sabre reste allumé")
for _, mode in ipairs({ "solo", "client" }) do
  MODE = mode
  local s = newSaber(1)
  local function equipping(item) return setmetatable({ item = item, character = player }, { __index = ISEquipWeaponAction }) end
  local function doing(...) ISTimedActionQueue.queues[player] = { queue = { ... } } end
  local function hands(prim, sec)          -- comme ISEquipWeaponAction.complete, ou le paquet du serveur
    player.prim = nil; fire("OnEquipPrimary", player, nil)
    player.sec = nil; fire("OnEquipSecondary", player, nil)
    local between = s:isActivated()
    if prim then player.prim = prim; fire("OnEquipPrimary", player, prim) end
    if sec then player.sec = sec; fire("OnEquipSecondary", player, sec) end
    passes(2)
    return between
  end
  for _, first in ipairs({ "mains", "perform" }) do
    MS = MS + 5000; ignite(s); player.sec = nil
    local a = equipping(s); doing(a)
    if first == "perform" then assert(a:perform() == "faite", "l'action du jeu rend sa valeur"); doing() end
    assert(hands(s, s) and s:isActivated(), mode .. ", " .. first .. " d'abord : éteint en passant à deux mains")
    doing(equipping(s))
    assert(hands(nil, s) and s:isActivated(), mode .. ", " .. first .. " d'abord : éteint en changeant de main")
  end
  MS = MS + 5000; doing(equipping(s)); hands(nil, nil); MS = MS + 20000; doing(); passes(20)
  assert(not s:isActivated(), mode .. " : mains restées vides, sabre encore allumé")
  ignite(s); doing(equipping(newSaber(1)))
  assert(not hands(nil, nil), mode .. " : remplacé par une autre arme, éteint trop tard")
  ignite(s); local a = equipping(s); doing(a); a:perform(); doing(); MS = MS + 2000
  assert(not hands(nil, nil), mode .. " : tombé deux secondes après avoir été équipé, éteint trop tard")
  ISTimedActionQueue.queues[player] = nil; inv:Remove(s)
end
MODE = "solo"
ok("à deux mains, dans l'autre main ; remplacé ou tombé, il s'éteint tout de suite")

say("== 0.2.13 : deux « charge » lues à l'envers par le jeu du porteur ; un refus du serveur renvoie la vraie")
do
  MODE = "server"
  local s = newSaber(0.42)
  local sent, old = {}, sendServerCommand
  sendServerCommand = function(who, _, cmd, args) if cmd == PSB.CMD_CHARGE then sent[#sent + 1] = args end end
  PSB.sendCharge(player, s)                                  -- « 42 % »
  local cell = s:getModData().PSB_cell
  s:getModData().PSB_cell = nil
  PSB.sendCharge(player, s)                                  -- « sans cellule »
  assert(#sent == 2 and sent[2].n > sent[1].n, "les envois ont un numéro qui monte")
  s:getModData().PSB_cell = cell
  MODE = "client"
  assert(PSB.receiveCharge(player, sent[2]) and not PSB.hasCell(s), "la dernière charge est écrite")
  assert(PSB.receiveCharge(player, sent[1]), "la vieille ne doit pas être redemandée")
  assert(not PSB.hasCell(s), "une charge plus vieille a rendu une cellule fantôme")
  MODE = "server"
  s:getModData().PSB_cell = cell
  PSB.sendCharge(player, s)
  s:getModData().PSB_cell = nil
  MODE = "client"
  PSB.receiveCharge(player, sent[3])
  assert(PSB.hasCell(s), "une charge plus récente doit être écrite")
  -- un autre sabre a ses propres numéros
  MODE = "server"
  local s2 = newSaber(0.5); local c2 = s2:getModData().PSB_cell
  PSB.sendCharge(player, s2); s2:getModData().PSB_cell = nil
  PSB.sendCharge(player, s)
  MODE = "client"
  PSB.receiveCharge(player, sent[5]); PSB.receiveCharge(player, sent[4])
  assert(PSB.hasCell(s2), "les numéros d'un sabre bloquent ceux d'un autre")
  inv:Remove(s2)
  -- le serveur n'a pas la cellule que le jeu du joueur croit voir
  MODE = "server"
  s:getModData().PSB_cell = nil
  local n = #sent
  local act = PSB_RemoveCellAction:new(player, s)
  assert(act:complete() == false, "retirer d'un sabre vide")
  assert(#sent == n + 1 and sent[#sent].id == s:getID() and sent[#sent].cell ~= true, "refus muet : le joueur garde sa cellule fantôme")
  inv:Remove(s)
  sendServerCommand = old
  MODE = "solo"
end
ok("la charge la plus récente reste ; un refus la renvoie")

say("== solo : pas de surveillance des autres joueurs")
MODE = "solo"; asked = 0
frames(90)
assert(asked == 0, "solo : getOnlinePlayers jamais appelé")
ok("solo : rien")

-- ---------------------------------------------------------------- mise à jour depuis la 0.2.9 (30e tour, 28/12/2026)
-- La 0.2.9 du Workshop laissait son heure de pose à un sabre ramassé puis rangé dans la minute : éteint, sans la marque de la 0.2.13.
do
  local old = newSaber(0.98)
  old:getModData()[PSB.GROUND] = PSB.nowHours() - 72
  PSB.settleGround(player, old)
  near(PSB.getCharge(old), 0.98, "vieux sabre sorti du meuble trois jours après : charge gardée")
  assert(PSB.groundSince(old) == nil, "vieille heure de pose effacée")
  local lit = newSaber(1)          -- encore allumé au sol pendant la mise à jour : son temps compte
  lit:setActivated(true)
  lit:getModData()[PSB.GROUND] = PSB.nowHours() - 0.1
  PSB.settleGround(player, lit)
  assert(PSB.getCharge(lit) < 1, "vieux sabre allumé au sol : le temps compte")
  local new = newSaber(1)
  new:setActivated(true)
  assert(PSB.markGround(new, PSB.nowHours() - 0.1), "posé allumé")
  new:setActivated(false)          -- éteint en quittant les mains, réglé juste après
  PSB.settleGround(player, new)
  assert(PSB.getCharge(new) < 1, "sabre posé par cette version, éteint au ramassage : le temps compte")
  assert(new:getModData()[PSB.GROUND_MARK] == nil, "marque effacée avec l'heure")
  ok("mise à jour : un sabre rangé sous une vieille version garde sa charge")
end

say("== solo : « Lâcher » annulé, puis « Déséquiper »")
-- 0.2.13 : « Lâcher » annulé (start sans complete), puis « Déséquiper » dans la seconde : le bruit d'extinction se joue
do
  MODE = "solo"; MS = MS + 100000
  local s = newSaber(0.5); hold(s); s:setActivated(true); passes(2)
  ISUnequipAction:new(player, s, 1, "drop"):start(); MS = MS + 500
  local before = retracts
  local u = ISUnequipAction:new(player, s, 1); u:start(); u:complete(); passes(2)
  assert(not s:isActivated() and retracts == before + 1, "« Lâcher » annulé puis « Déséquiper » : " .. (retracts - before) .. " bruit(s) d'extinction")
  inv:Remove(s)
end
ok("un bruit d'extinction, un seul")

print("ALL OK")
