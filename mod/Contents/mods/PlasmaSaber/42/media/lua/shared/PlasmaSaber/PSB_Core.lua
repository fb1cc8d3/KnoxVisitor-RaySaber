-- Ray Saber : le cœur du mod (fichier partagé : chargé en solo, sur le serveur et chez les clients).
--
-- La cellule insérée n'existe plus comme objet : sa charge est gardée dans le sabre
-- (modData.PSB_cell = { type = "PlasmaSaber.SaberCell", charge = 0..1 }). En la retirant,
-- on recrée une cellule avec la même charge, qu'on peut alors brancher sur le chargeur du jeu.
--
-- Allumé ou éteint = item:isActivated() (le jeu le sauvegarde et l'envoie aux autres joueurs).
-- PlasmaSaber.applyState() met le modèle 3D, les dégâts et les sons qui vont avec cet état.
--
-- La charge baisse (seulement là où le jeu décide : en solo ou sur le serveur) :
--   - chaque minute de jeu où le sabre est allumé en main (option « durée d'une cellule ») ;
--   - à chaque coup porté avec la lame allumée (option « coût d'un coup ») ;
--   - pour le temps passé allumé au sol, au même rythme qu'en main, retiré quand on le ramasse (0.2.1).
--
-- Un coup de lame allumée tue le zombie touché (option « Un coup de lame allumée tue un zombie »,
-- activée par défaut ; plus bas, après la consommation).

PlasmaSaber = PlasmaSaber or {}
local PSB = PlasmaSaber

PSB.SABER = "PlasmaSaber.PlasmaSaber"
PSB.CELL = "PlasmaSaber.SaberCell"
PSB.SPRITE_OFF = "PlasmaSaber.Saber"
PSB.SPRITE_ON = "PlasmaSaber.SaberLit"
PSB.LOW_CHARGE = 0.10

-- Valeurs du sabre allumé / éteint. Éteint = mêmes valeurs que le script de l'objet (PSB_Items.txt).
-- Pour comparer : katana du jeu 8 / 8, machette 2 / 3, batte de baseball 0.8 / 1.1.
-- Avec l'option « Un coup de lame allumée tue un zombie », les dégâts allumés ne comptent plus contre
-- les zombies (le coup tue quels que soient les dégâts) ; ils comptent encore contre les joueurs.
-- 0.2.13 : allumé, minimum et maximum égaux, comme le katana du jeu (8 et 8). Avec 7 et 10, un sabre tenu à une main frappait
-- presque dix fois moins fort, au hasard (mesuré en jeu le 29/12/2026 : 0,4 à 6 par coup, contre 6 pour le katana, et autant
-- pour un katana réglé à 7 et 10) : le jeu tire bien plus bas une arme à deux mains tenue à une main, sauf si les deux sont égaux.
PSB.STATS = {
    on  = { min = 8.5, max = 8.5, crit = 40.0, door = 15, tree = 10,
            swing = "PSB_Swing", hit = "PSB_Hit", doorHit = "PSB_HitHard", floorHit = "PSB_Hit" },
    off = { min = 0.2, max = 0.4, crit = 5.0, door = 1, tree = 0,
            swing = "LeadPipeSwing", hit = "LeadPipeHit", doorHit = "LeadPipeHit", floorHit = "LeadPipeHit" },
}

-- Lignes de test dans ~/Zomboid/console.txt, seulement quand le jeu est lancé avec -debug.
function PSB.log(msg)
    if getDebug() then
        print("[PlasmaSaber] " .. msg .. " (isClient=" .. tostring(isClient()) .. " isServer=" .. tostring(isServer()) .. ")")
    end
end

-- Lit une option de partie (page « Knox Ray Saber »), avec une valeur par défaut.
function PSB.sandbox(name, default)
    local vars = SandboxVars and SandboxVars.PlasmaSaber
    if vars and vars[name] ~= nil then return vars[name] end
    return default
end

function PSB.isSaber(item)
    return item ~= nil and instanceof(item, "HandWeapon") and item:getFullType() == PSB.SABER
end

function PSB.isCell(item)
    return item ~= nil and item:getFullType() == PSB.CELL
end

-- La cellule insérée (table) ou nil.
function PSB.getCell(saber)
    if not saber:hasModData() then return nil end
    return saber:getModData().PSB_cell
end

function PSB.hasCell(saber)
    return PSB.getCell(saber) ~= nil
end

-- Charge de la cellule insérée, de 0 à 1 (0 sans cellule).
function PSB.getCharge(saber)
    local cell = PSB.getCell(saber)
    return cell and (tonumber(cell.charge) or 0) or 0
end

function PSB.percent(charge)
    return math.floor((charge or 0) * 100 + 0.5)
end

-- ---------------------------------------------------------------- sabre allumé posé au sol (0.2.1)
-- Un sabre allumé qu'on lâche ou qu'on pose au sol reste allumé (PSB_Drop.lua) et éclaire un peu autour de lui
-- (PSB_GroundGlow.lua, chez chaque joueur). Sa lame use la cellule au même rythme qu'en main, sans rien envoyer
-- sur le réseau :
--   - là où le jeu décide (solo, serveur), le mod note l'heure de jeu où il a été posé allumé (modData PSB_ground),
--     qui voyage avec l'objet ;
--   - chaque joueur en déduit la charge qui reste (PSB.currentCharge) et n'allume la lueur que si elle est > 0 ;
--   - quand un joueur le ramasse, la charge est vraiment retirée et l'heure effacée (PSB.settleGround, solo ou
--     serveur) ; lame éteinte si la cellule est vide.
PSB.GROUND = "PSB_ground"
-- 0.2.13 : posée avec l'heure. Jusqu'à la 0.2.9, un sabre ramassé puis rangé dans la minute gardait son heure de pose, éteint au
-- fond d'un meuble ; en le sortant, tout ce temps vidait sa cellule. Sans cette marque et lame éteinte, l'heure ne compte pas.
PSB.GROUND_MARK = "PSB_groundV"
PSB.dropping = PSB.dropping or {}   -- sabres qu'on est en train de poser (ID → heure réelle, ms), chez le joueur et là
PSB.DROP_GRACE_MS = 5000            -- où le jeu décide (solo, serveur : 0.2.10) ; au plus 5 s

function PSB.isDropping(saber)
    local t = PSB.dropping[saber:getID()]
    return t ~= nil and getTimestampMs() - t < PSB.DROP_GRACE_MS
end

-- Oublie les poses finies (Kahlua n'a pas next()).
function PSB.forgetDrops()
    local t, old = getTimestampMs(), {}
    for id, at in pairs(PSB.dropping) do
        if t - at >= PSB.DROP_GRACE_MS then table.insert(old, id) end
    end
    for _, id in ipairs(old) do PSB.dropping[id] = nil end
end

function PSB.nowHours()
    return getGameTime():getWorldAgeHours()
end

-- ---------------------------------------------------------------- charge envoyée au porteur (0.2.6)
-- Jusqu'à la 0.2.5, syncItemModData : le jeu envoie ce paquet à tous les joueurs proches (sendToRelative). Chez eux il
-- ne tenait même pas la charge à jour (100 % vu par l'autre joueur pendant que le serveur comptait 97 %, puis 33 %
-- contre 0 %), et un joueur qui ne connaissait pas le porteur (administrateur invisible) faisait une erreur Java en le
-- lisant (SyncItemModDataPacket.parse, NullPointerException) : essai local du 05/12/2026. Seul le porteur a besoin de
-- la charge (infobulle, messages, extinction quand elle est vide) ; l'état allumé / éteint, lui, part toujours à tous
-- (syncItemActivated). Serveur seulement : rien en solo.
PSB.CMD_CHARGE = "charge"

-- 0.2.10 : le joueur de ce jeu qui a cet identifiant réseau, sinon le premier. Le serveur répond à une connexion, qui
-- peut avoir plusieurs joueurs (écran partagé) : la réponse au deuxième allait au premier, et son sabre restait vide.
function PSB.localPlayer(onlineID)
    for i = 0, getNumActivePlayers() - 1 do
        local p = getSpecificPlayer(i)
        if p ~= nil and onlineID ~= nil and p:getOnlineID() == onlineID then return p end
    end
    return getSpecificPlayer(0)
end

-- 0.2.13 : le jeu garantit qu'une commande arrive, pas que deux commandes arrivent dans l'ordre. « 42 % » puis « sans
-- cellule », envoyées coup sur coup et lues à l'envers, laissaient au porteur une cellule fantôme jusqu'à la reconnexion.
-- Chaque envoi du serveur a donc un numéro qui monte ; un numéro déjà dépassé pour ce sabre est ignoré.
local chargeSent = 0       -- serveur
local chargeRead = {}      -- jeu du porteur : [identifiant du sabre] = dernier numéro lu

function PSB.sendCharge(character, saber)
    if not isServer() or not character or not saber then return end
    local md = saber:getModData()
    local cell = md.PSB_cell
    chargeSent = chargeSent + 1
    sendServerCommand(character, "PlasmaSaber", PSB.CMD_CHARGE, {
        id = saber:getID(),
        n = chargeSent,
        cell = cell ~= nil,
        cellType = cell and cell.type or nil,
        charge = cell and tonumber(cell.charge) or nil,
        ground = tonumber(md[PSB.GROUND]),
        onlineID = character:getOnlineID(),
    })
end

-- ---------------------------------------------------------------- zombies tués, envoyés au tueur (0.2.8)
-- Quand le jeu du joueur n'applique pas lui-même le coup mortel (doom, plus bas), c'est le serveur qui tue et compte le
-- zombie dans les tués du joueur.
-- Le jeu du joueur ne compte que les zombies qu'il tue lui-même et ne reçoit le compte du serveur qu'à la connexion
-- (ConnectedPacket) : sans cet envoi, l'écran du personnage (« Zombies tués ») oubliait les zombies tués au sabre
-- jusqu'à la reconnexion. Essai sur le banc de pz-modkit du 09/12/2026, au milieu de 45 zombies : 3 tués sur le
-- serveur, 1 chez le joueur.
-- Serveur seulement : en solo, le jeu compte lui-même.
PSB.CMD_KILLS = "kills"

function PSB.sendKills(character)
    if not isServer() or character == nil or not instanceof(character, "IsoPlayer") then return end
    sendServerCommand(character, "PlasmaSaber", PSB.CMD_KILLS, { n = character:getZombieKills(),
                                                                       onlineID = character:getOnlineID() })
end

-- Chez le tueur : le compte du serveur, jamais en baisse (le serveur compte tous les tués, le joueur une partie).
function PSB.receiveKills(player, args)
    local n = type(args) == "table" and tonumber(args.n) or nil
    if player == nil or n == nil or n <= player:getZombieKills() then return false end
    player:setZombieKills(n)
    return true
end

-- Chez le porteur : la charge reçue du serveur, écrite dans son exemplaire du sabre (cherché aussi dans les sacs).
function PSB.receiveCharge(player, args)
    local id = tonumber(args.id)
    if not player or not id then return false end
    local saber = player:getInventory():getItemById(id)
    if not saber or saber:getFullType() ~= PSB.SABER then return false end
    local n = tonumber(args.n) or 0
    if n < (chargeRead[id] or 0) then return true end      -- un état plus vieux que le sien
    chargeRead[id] = n
    local md = saber:getModData()
    if args.cell then
        md.PSB_cell = { type = args.cellType or PSB.CELL, charge = tonumber(args.charge) or 0 }
    else
        md.PSB_cell = nil
    end
    md[PSB.GROUND] = tonumber(args.ground)
    return true
end

local function cellMinutes()
    local minutes = tonumber(PSB.sandbox("CellLifeMinutes", 240)) or 240
    if minutes < 1 then minutes = 1 end
    return minutes
end

-- Heure de jeu (heures depuis le début du monde) où le sabre a été posé allumé, ou nil.
function PSB.groundSince(saber)
    if not saber:hasModData() then return nil end
    return tonumber(saber:getModData()[PSB.GROUND])
end

-- Part de la cellule que la lame a usée au sol depuis qu'il a été posé allumé (même rythme qu'en main).
function PSB.groundUse(saber, now)
    local since = PSB.groundSince(saber)
    if not since then return 0 end
    local minutes = ((now or PSB.nowHours()) - since) * 60
    if minutes <= 0 then return 0 end
    return minutes / cellMinutes()
end

-- Charge qui reste vraiment : celle de la cellule, moins ce que la lame a usé au sol (pas encore retiré).
function PSB.currentCharge(saber, now)
    return math.max(0, PSB.getCharge(saber) - PSB.groundUse(saber, now))
end

-- Posé allumé : note l'heure. Là où le jeu décide (solo, serveur), juste avant que le sabre aille au sol.
function PSB.markGround(saber, now)
    PSB.settleGround(nil, saber, now)
    if not saber:isActivated() or PSB.getCharge(saber) <= 0 then return false end
    saber:getModData()[PSB.GROUND] = now or PSB.nowHours()
    saber:getModData()[PSB.GROUND_MARK] = true
    PSB.log(string.format("left lit on the ground, charge %.1f%%", PSB.getCharge(saber) * 100))
    return true
end

-- Ramassé (ou sa cellule touchée) : retire de la cellule ce que la lame a usé au sol et efface l'heure ; la lame
-- s'éteint si la cellule est vide. Seulement en solo ou sur le serveur. Renvoie true s'il avait été posé allumé.
function PSB.settleGround(character, saber, now)
    if PSB.groundSince(saber) == nil then return false end
    local md = saber:getModData()
    local stale = md[PSB.GROUND_MARK] == nil and not saber:isActivated()
    local use = stale and 0 or PSB.groundUse(saber, now)
    md[PSB.GROUND_MARK] = nil
    saber:getModData()[PSB.GROUND] = nil
    local cell = PSB.getCell(saber)
    local before = cell and (tonumber(cell.charge) or 0) or 0
    local after = math.max(0, before - use)
    if cell then cell.charge = after end
    PSB.log(string.format("ground: %.0f min lit on the ground, charge %.1f%% -> %.1f%%",
        use * cellMinutes(), before * 100, after * 100))
    if after <= 0 and saber:isActivated() then
        saber:setActivated(false)
        PSB.applyState(saber, character)
    end
    PSB.sendCharge(character, saber)
    return true
end

-- ---------------------------------------------------------------- cellules d'avant la 0.1.6
-- Jusqu'à la 0.1.5, une cellule avait 200 utilisations ; elle en a 10 millions depuis la 0.1.6
-- (PSB_Items.txt). Le jeu sauvegarde le nombre d'utilisations, pas le pourcentage : sans
-- conversion, une ancienne cellule à 50 % (100 utilisations) paraîtrait vide.
-- On la reconnaît à son petit nombre d'utilisations (1 à 200, moins de 0,002 % avec les nouvelles)
-- et à l'absence de la marque PSB_v, que le mod met sur les cellules qu'il crée ou convertit.
PSB.OLD_CELL_USES = 200

local function isOldCell(cell)
    local uses = cell:getCurrentUses()
    if uses < 1 or uses > PSB.OLD_CELL_USES then return false end
    return not (cell:hasModData() and cell:getModData().PSB_v)
end

-- Marque une cellule créée par le mod, pour ne jamais la prendre pour une ancienne.
function PSB.markCell(cell)
    cell:getModData().PSB_v = 2
end

-- Charge d'une cellule (l'objet), de 0 à 1, ancienne ou nouvelle.
function PSB.cellCharge(cell)
    if isOldCell(cell) then return cell:getCurrentUses() / PSB.OLD_CELL_USES end
    return cell:getCurrentUsesFloat()
end

-- Convertit une ancienne cellule (ne fait rien sinon). Seulement en solo ou sur le serveur.
function PSB.convertOldCell(cell)
    if not isOldCell(cell) then return false end
    local charge = PSB.cellCharge(cell)
    cell:setCurrentUsesFloat(charge)
    PSB.markCell(cell)
    PSB.log("old cell converted, charge " .. PSB.percent(charge) .. "%")
    return true
end

-- Le ou les sabres tenus en main (une seule fois s'il est tenu à deux mains).
function PSB.handSabers(character)
    local out = {}
    local a, b = character:getPrimaryHandItem(), character:getSecondaryHandItem()
    if PSB.isSaber(a) then table.insert(out, a) end
    if PSB.isSaber(b) and b ~= a then table.insert(out, b) end
    return out
end

-- Met le modèle 3D, les dégâts et les sons qui correspondent à l'état allumé / éteint.
-- Ne fait rien si c'est déjà fait pendant cette session (appelé souvent). 0.2.10 : la valeur « portes » de l'objet
-- est relue. Le jeu sauvegarde le modèle, pas les dégâts aux portes et aux arbres, le critique ni les sons : quelqu'un
-- parti lame allumée puis revenu avait, sur un serveur resté allumé, un objet neuf au même numéro, cru déjà réglé.
local applied = {}

function PSB.applyState(saber, character)
    local lit = saber:isActivated()
    local mult = tonumber(PSB.sandbox("DamageMultiplier", 1.0)) or 1.0
    local key = (lit and "on" or "off") .. ":" .. tostring(mult)
    local sprite = lit and PSB.SPRITE_ON or PSB.SPRITE_OFF
    local id = saber:getID()
    local s = lit and PSB.STATS.on or PSB.STATS.off
    if applied[id] == key and saber:getWeaponSprite() == sprite and saber:getDoorDamage() == s.door then return false end

    local m = lit and mult or 1.0
    saber:setWeaponSprite(sprite)
    saber:setMinDamage(s.min * m)
    saber:setMaxDamage(s.max * m)
    saber:setCriticalChance(s.crit)
    saber:setDoorDamage(s.door)
    saber:setTreeDamage(s.tree)
    saber:setSwingSound(s.swing)
    saber:setZombieHitSound(s.hit)
    saber:setImpactSound(s.hit)
    saber:setDoorHitSound(s.doorHit)
    saber:setHitFloorSound(s.floorHit)
    applied[id] = key

    if character and not isServer() then
        character:resetEquippedHandsModels()
    end
    PSB.log("state " .. key .. " charge " .. PSB.percent(PSB.getCharge(saber)) .. "%")
    return true
end

-- 0.2.12 : par numéro d'objet, dernier état mis par ce jeu ; un sabre éteint sans passer par setLit (le jeu, au début de
-- « Déséquiper ») a encore true : checkPlayer joue alors son bruit
PSB.heard = PSB.heard or {}

-- Allume / éteint sans condition (les vérifications sont faites avant). Appelé là où l'action a lieu.
-- reason : pourquoi (pour les lignes de test du journal).
function PSB.setLit(character, saber, lit, playSound, reason)
    if saber:isActivated() == lit then
        PSB.applyState(saber, character)
        return
    end
    PSB.log((lit and "ignite" or "retract") .. " (" .. tostring(reason or "?") .. "), charge "
        .. PSB.percent(PSB.getCharge(saber)) .. "%")
    saber:setActivated(lit)
    -- 0.2.13 : posé allumé puis ramassé, il s'éteint ici : le temps passé au sol est réglé tout de suite. Reposé ou rangé
    -- dans la seconde (PSB.settleStowed), il gardait son heure de pose et, lame éteinte, vidait sa cellule.
    if not lit and not isClient() then PSB.settleGround(character, saber) end
    if isClient() and character then
        syncItemActivated(character, saber)
    end
    if not isServer() then
        PSB.heard[saber:getID()] = lit
        if playSound then PSB.playLit(character, saber, lit) end
    end
    PSB.applyState(saber, character)
end

-- Le bruit d'allumage ou d'extinction (0.2.12). En 42.23, le jeu ne le joue plus pour une arme : HandWeapon a ses propres
-- playActivateSound et playDeactivateSound, qui ne servent que la lampe fixée à l'arme. saber:playActivateDeactivateSound
-- était donc muette dans les trois modes (essai du 28/12/2026 : lampe torche entendue, sabre non). character:playSound
-- l'envoie aussi aux joueurs proches.
function PSB.playLit(character, saber, lit)
    PSB.heard[saber:getID()] = lit
    local name = saber:getSoundByID(lit and "Activate" or "Deactivate")
    if character and name then character:playSound(name) end
end

-- Retire de la charge. Renvoie la nouvelle charge. Seulement en solo ou sur le serveur.
-- why : "hit" (un coup) ou "minute" (lame allumée), pour les lignes de test du journal.
function PSB.drain(character, saber, amount, why)
    PSB.settleGround(character, saber)       -- d'abord le temps passé allumé au sol, s'il vient d'être ramassé
    local cell = PSB.getCell(saber)
    if not cell or amount <= 0 then return PSB.getCharge(saber) end
    local before = tonumber(cell.charge) or 0
    local after = math.max(0, before - amount)
    cell.charge = after
    if why == "hit" then
        PSB.log(string.format("hit: charge %.1f%% -> %.1f%%", before * 100, after * 100))
    elseif math.floor(before * 20) ~= math.floor(after * 20) then
        PSB.log(string.format("lit drain: charge %.1f%%", after * 100))   -- tous les 5 %
    end
    if after <= 0 and saber:isActivated() then
        -- cellule épuisée : la lame s'éteint (en multijoueur, le client voit la charge à 0 et
        -- éteint aussi son exemplaire, avec le son et le message)
        PSB.setLit(character, saber, false, not isServer(), "cell empty")
    end
    if isServer() and character then
        -- n'envoie la charge aux joueurs que par pas de 1 %, ou quand elle tombe à 0
        if after <= 0 or PSB.percent(before) ~= PSB.percent(after) then
            PSB.sendCharge(character, saber)
        end
    end
    return after
end

-- ---------------------------------------------------------------- consommation

-- Sabres ramassés après avoir été posés allumés : la charge du temps passé au sol est retirée (au plus une
-- minute de jeu après le ramassage ; avant, chaque joueur l'affiche déjà, voir PSB.currentCharge).
-- 0.2.5, sur le serveur : chaque sabre porté (en main, dans le sac, à la ceinture) reprend aussi le modèle de son
-- état. L'état éteint arrive du joueur par SyncItemActivated, qui ne touche pas au modèle de la copie du serveur ;
-- c'est cette copie qui part chez les autres joueurs quand le sabre est posé au sol ou repris en main.
local function settleCarried(player)
    local list = player:getInventory():getAllTypeRecurse(PSB.SABER)
    for i = 0, list:size() - 1 do
        local saber = list:get(i)
        -- 0.2.10 : pas celui qu'on pose : lâché, il attend encore dans l'inventaire que le transfert l'emporte. Si la
        -- minute de jeu passait là, son heure de pose était effacée : au sol, sa lame n'usait plus jamais sa cellule.
        if not PSB.isDropping(saber) then PSB.settleGround(player, saber) end
        if isServer() then PSB.applyState(saber, player) end
    end
end

-- Chaque minute de jeu : les sabres allumés en main consomment.
local function playersToCheck()
    local list = {}
    if isServer() then
        local online = getOnlinePlayers()
        if online then
            for i = 0, online:size() - 1 do table.insert(list, online:get(i)) end
        end
    else
        for i = 0, getNumActivePlayers() - 1 do
            local p = getSpecificPlayer(i)
            if p then table.insert(list, p) end
        end
    end
    return list
end

-- 0.2.10 : chaque quart de seconde réelle (chaque seconde avant la 0.2.13), un sabre porté et éteint qui garde une heure
-- de pose est réglé tout de suite. À la
-- minute seulement, un sabre ramassé puis rangé dans un meuble avant la minute de jeu suivante (jusqu'à 60 s sur un
-- serveur dont la journée dure 24 h) gardait son heure de pose : tout le temps passé dans le meuble, lame éteinte,
-- était retiré à la cellule (essai hors jeu du 26/12/2026 : 5 min au sol puis 10 h rangé, 0 % au lieu de 97,9 %).
-- Allumé, il n'est laissé que pendant qu'on le pose : il reste un instant dans l'inventaire avec son heure (PSB_Drop.lua).
-- Ramassé, il est éteint en une seconde par le jeu du joueur (PSB_Client.lua, checkInventory).
-- 0.2.13 : une pose est finie dès que plus personne ne porte le sabre. Le serveur, qui ne regarde pas le sol, la croyait en
-- cours pendant 5 s (DROP_GRACE_MS) : ramassé puis rangé avant, il partait dans la caisse avec son heure.
PSB.SETTLE_MS = 250
local nextSettle = 0

-- 0.2.13, sur le serveur : l'arme en main suit l'état allumé. Le serveur compte les dégâts d'un coup avec SA copie du sabre (42.23,
-- Hit.getHitDamageData), et le message du porteur n'y change que l'état, sans appeler de Lua (SyncItemActivatedPacket). Ses
-- valeurs ne suivaient qu'à la minute de jeu suivante : allumé, le sabre frappait d'abord comme une poignée éteinte.
-- Allumé sans charge (jeu modifié), il garde celles de la poignée : la minute l'éteint.
function PSB.settleHands(player)
    for _, saber in ipairs(PSB.handSabers(player)) do
        if not saber:isActivated() or PSB.currentCharge(saber) > 0 then PSB.applyState(saber, player) end
    end
end

function PSB.settleStowed()
    if isClient() then return end
    local ms = getTimestampMs()
    if ms < nextSettle and nextSettle - ms <= PSB.SETTLE_MS then return end
    nextSettle = ms + PSB.SETTLE_MS
    PSB.forgetDrops()
    local carried = {}
    for _, player in ipairs(playersToCheck()) do
        if isServer() then PSB.settleHands(player) end
        local list = player:getInventory():getAllTypeRecurse(PSB.SABER)
        for i = 0, list:size() - 1 do
            local saber = list:get(i)
            carried[saber:getID()] = true
            if PSB.groundSince(saber) and not (saber:isActivated() and PSB.isDropping(saber)) then
                PSB.settleGround(player, saber)
            end
        end
    end
    local landed = {}
    for id in pairs(PSB.dropping) do
        if not carried[id] then table.insert(landed, id) end
    end
    for _, id in ipairs(landed) do PSB.dropping[id] = nil end
end

-- 0.2.10, sur le serveur : un sabre allumé qui quitte les mains sans l'action ISUnequipAction (mort, chute par-dessus une
-- clôture, glissé à la souris sur la ceinture) gardait son modèle à lame : c'est cette copie que les autres voyaient, au sol
-- ou à la ceinture, jusqu'à ce que quelqu'un le prenne en main. Le jeu prévient quand une main change, l'objet encore dans
-- l'inventaire. Encore allumé à cet instant (le message du porteur arrive juste après, ou bien il change de main), il est
-- revu au tick suivant ; celui qu'on lâche ou qu'on pose allumé est laissé (PSB_Drop.lua).
local loose = {}
local function outOfHands(player)
    if not isServer() or not instanceof(player, "IsoPlayer") then return end
    local list = player:getInventory():getAllTypeRecurse(PSB.SABER)
    for i = 0, list:size() - 1 do
        local saber = list:get(i)
        if not player:isHandItem(saber) then
            if saber:isActivated() then
                table.insert(loose, { player = player, saber = saber })
            else
                PSB.applyState(saber, nil)
            end
        end
    end
end

local function settleLoose()
    if #loose == 0 then return end
    local list = loose
    loose = {}
    for _, l in ipairs(list) do
        if not l.player:isHandItem(l.saber) and PSB.dropping[l.saber:getID()] == nil then
            l.saber:setActivated(false)
            PSB.applyState(l.saber, nil)
        end
    end
end

-- 0.2.9 : un serveur dont le temps va vite (tous les joueurs endormis) saute des appels d'EveryOneMinute (mesuré le
-- 18/12/2026, serveur dédié à x40 : 52 appels pour 55,8 minutes de jeu ; en solo, aucun même à x40). Une lame
-- allumée compte donc le temps écoulé depuis l'appel d'avant où elle l'était déjà (une minute au premier appel), au
-- plus dix minutes ; sans plancher, pour que la somme reste exacte (un plancher d'une minute comptait 1,7 % de trop
-- en solo à x40) ; quand l'heure du monde recule, PSB.drain ne retire rien d'un compte négatif.
PSB.MAX_MINUTES_PER_CALL = 10
local litSince = {}   -- id du sabre -> âge du monde (heures) au dernier appel où il était allumé

local function elapsedMinutes(saber, now, seen)
    local id = saber:getID()
    local last = litSince[id]
    litSince[id] = now
    seen[id] = true
    local m = last and (now - last) * 60 or 1
    if m > PSB.MAX_MINUTES_PER_CALL then return PSB.MAX_MINUTES_PER_CALL end
    return m
end

local function everyOneMinute()
    if isClient() then return end
    local minutes = tonumber(PSB.sandbox("CellLifeMinutes", 240)) or 240
    if minutes < 1 then minutes = 1 end
    local now, seen = PSB.nowHours(), {}
    for _, player in ipairs(playersToCheck()) do
        if not player:isDead() then
            settleCarried(player)
            for _, saber in ipairs(PSB.handSabers(player)) do
                if saber:isActivated() and not PSB.hasCell(saber) then
                    -- 0.2.5 : allumé sans cellule. Le jeu d'un joueur refuse d'allumer sans cellule (PSB.toggle),
                    -- mais le serveur pose l'état allumé envoyé par n'importe quel client (SyncItemActivatedPacket :
                    -- seul contrôle, canBeActivated). La lame s'éteint ; le joueur qui la tient est prévenu.
                    PSB.setLit(player, saber, false, false, "no cell")
                    if isServer() then syncItemActivated(player, saber) end
                elseif saber:isActivated() then
                    -- cellule vide : la lame s'éteint aussi
                    PSB.drain(player, saber, elapsedMinutes(saber, now, seen) / minutes, "minute")
                end
                if isServer() then PSB.applyState(saber, player) end
            end
        end
    end
    for id in pairs(litSince) do
        if not seen[id] then litSince[id] = nil end   -- éteint, rangé, posé : il repartira d'une minute
    end
end

-- ---------------------------------------------------------------- un coup de lame allumée tue un zombie

-- Option « Un coup de lame allumée tue un zombie » (activée par défaut ; une ancienne partie, qui ne
-- connaît pas l'option, prend aussi la valeur par défaut). La lame éteinte garde ses dégâts faibles.
function PSB.oneHitKill()
    return PSB.sandbox("OneHitKill", true) == true
end

-- Augmenter les dégâts ne suffirait pas toujours : un zombie a jusqu'à 3,8 de santé
-- (IsoZombie.resetForReuse : « Résistants » 3,5 + jusqu'à 0,3), et le jeu réduit encore les dégâts
-- d'un coup (IsoGameCharacter.processHitDamage, CombatManager.applyGlobalDamageReductionMultipliers).
--
-- À la place, au moment du coup (l'événement arrive AVANT que le jeu retire les dégâts :
-- IsoGameCharacter.Hit), on descend la santé du zombie à presque rien. Les dégâts du jeu la font passer
-- à zéro, et c'est le jeu lui-même qui tue le zombie, par son chemin normal
-- (IsoGameCharacter.hitConsequences) : zombie compté dans les tués, OnZombieDead, et en multijoueur la
-- mort décidée par le serveur puis envoyée aux joueurs. Le mod n'appelle jamais Kill : pas de double mort.
--
-- Si le jeu ignore les dégâts du coup (zombie invulnérable…), la santé n'a pas bougé au tick suivant :
-- on lui rend sa santé d'avant.
--
-- Fait de tous les côtés : en multijoueur, l'événement arrive chez le joueur qui frappe, sur le serveur
-- et chez les joueurs proches. Le serveur applique les dégâts et tue ; chez un joueur, le jeu ignore les
-- dégâts d'un zombie qu'il ne contrôle pas (IsoZombie.hitConsequences) et le mod rend la santé au tick
-- suivant, ce qui ne gêne pas : la mort envoyée par le serveur tue le zombie quelle que soit sa santé
-- (DeadCharacterPacket.processClient → IsoGameCharacter.dieNetwork → Kill).
PSB.KILL_HEALTH = 0.0001

-- 0.2.11 : « Défense maximum des armures de zombies » (option du jeu, 85 d'origine) à 100 : un gilet pare-balles arrête tout
-- (dégâts à 0), la santé descendue à presque rien ne passait jamais à zéro, et le mod la rendait : le zombie ne mourait pas,
-- même en vingt coups. Un coup que le jeu ignore pour une autre raison garde ses dégâts : on ne tue pas à sa place.
function PSB.armorStops(attacker, damage)
    if (tonumber(damage) or 1) > 0 then return false end
    if instanceof(attacker, "IsoPlayer") and attacker:isDoShove() then return false end   -- poussée : jamais de dégâts
    local lore = SandboxVars and SandboxVars.ZombieLore
    return lore ~= nil and (tonumber(lore.ZombiesMaxDefense) or 85) >= 100
end

-- Là où le jeu décide (solo, serveur) : le jeu transmet ensuite la mort aux joueurs.
-- 0.2.13 : sur un serveur, le zombie est d'abord retiré au joueur dont le jeu le fait bouger. Sinon ce jeu, qui ne sait rien de cette
-- mort, renvoie aussitôt l'état d'avant, et le zombie revit pour tous un dixième de seconde plus tard (vu en jeu le 29/12/2026).
function PSB.killArmored(zombie, hit)
    if instanceof(hit.attacker, "IsoPlayer") then hit.attacker:setZombieKills(hit.attacker:getZombieKills() + 1) end
    if isServer() then
        zombie:setOwner(nil)
        zombie:setOwnerPlayer(nil)
    end
    zombie:Kill(hit.weapon, hit.attacker)
    PSB.sendKills(hit.attacker)
end

-- Zombies dont la santé a été descendue : zombie → santé d'avant le coup. Kahlua n'a pas next() :
-- on tient le compte nous-mêmes.
local doomed = {}
local doomedCount = 0

local function doom(zombie, attacker, weapon, damage)
    local health, d = zombie:getHealth(), doomed[zombie]
    -- Deux coups avant le tick : on garde la santé d'avant le premier et tous les attaquants. Le jeu peut ignorer le
    -- premier et tuer avec le second (0.2.10).
    if d == nil then
        -- déjà presque mort : pas de santé à rendre ; l'attaquant compte quand même : l'arme d'un autre mod Knox a pu la
        -- descendre dans ce tick (0.2.10)
        d = { health = health > PSB.KILL_HEALTH and health or nil, attackers = {} }
        doomedCount = doomedCount + 1
        doomed[zombie] = d
    end
    if attacker ~= nil then d.attackers[attacker] = true end
    if PSB.armorStops(attacker, damage) then d.armored = { attacker = attacker, weapon = weapon } end
    if health <= PSB.KILL_HEALTH then return end
    zombie:setHealth(PSB.KILL_HEALTH)
    PSB.log(string.format("one-hit kill: health %.2f -> %.4f", health, zombie:getHealth()))
end

-- Au tick suivant, le jeu a fini d'appliquer le coup. La santé est un nombre à virgule du jeu (float) :
-- 0.0001 revient en Lua comme 0.0000999999…, d'où la petite marge.
local function restoreIgnored()
    if doomedCount == 0 then return end
    local list = {}
    for zombie, d in pairs(doomed) do
        table.insert(list, { zombie = zombie, health = d.health, attackers = d.attackers, armored = d.armored })
    end
    doomed = {}
    doomedCount = 0
    for _, e in ipairs(list) do
        local zombie = e.zombie
        if zombie:isDead() then
            for attacker in pairs(e.attackers) do PSB.sendKills(attacker) end
        elseif e.armored and not isClient() and math.abs(zombie:getHealth() - PSB.KILL_HEALTH) < PSB.KILL_HEALTH * 0.01 then
            PSB.log("one-hit kill: all the damage stopped by armor, killed by the mod")
            PSB.killArmored(zombie, e.armored)
        elseif e.health ~= nil and math.abs(zombie:getHealth() - PSB.KILL_HEALTH) < PSB.KILL_HEALTH * 0.01 then
            zombie:setHealth(e.health)
            if isClient() then
                PSB.log(string.format("one-hit kill: health back to %.2f on this client, the server decides", e.health))
            else
                PSB.log(string.format("one-hit kill cancelled: the game ignored this hit's damage, health back to %.2f", e.health))
            end
        end
    end
end

-- Chaque coup porté avec la lame allumée tue le zombie touché (option) et consomme un peu de charge.
local function onWeaponHitCharacter(attacker, target, weapon, damage)
    if not PSB.isSaber(weapon) or not weapon:isActivated() then return end
    -- 0.2.5 : il faut aussi de la charge (celle qui reste vraiment, temps passé au sol compris). Sur le serveur,
    -- c'est sa propre copie qui compte : un sabre « allumé » vide ou sans cellule (client modifié) ne tue pas d'un
    -- coup et ne consomme rien. Le jeu d'un joueur n'allume jamais un sabre sans charge (PSB.toggle) et l'éteint
    -- dès qu'elle tombe à 0 : rien ne change pour lui. Comme la Lame du Visiteur (Knox Visitor, KV_Blade.lua).
    if PSB.currentCharge(weapon) <= 0 then return end
    -- D'abord le coup mortel, de tous les côtés : la consommation qui suit peut vider la cellule et
    -- éteindre la lame, mais ce coup-ci a été porté lame allumée.
    if PSB.oneHitKill() and instanceof(target, "IsoZombie") and not target:isDead() then
        doom(target, attacker, weapon, damage)
    end
    -- La charge ne baisse que là où le jeu décide (solo ou serveur).
    if isClient() then return end
    local cost = (tonumber(PSB.sandbox("HitCost", 0.5)) or 0.5) / 100
    PSB.drain(attacker, weapon, cost, "hit")
end

Events.EveryOneMinute.Add(everyOneMinute)
Events.OnWeaponHitCharacter.Add(onWeaponHitCharacter)
Events.OnTick.Add(restoreIgnored)
Events.OnEquipPrimary.Add(outOfHands)
Events.OnEquipSecondary.Add(outOfHands)
Events.OnTick.Add(settleLoose)              -- avant settleStowed, qui oublie les poses finies
Events.OnTick.Add(PSB.settleStowed)

-- En ouvrant la partie (solo) : convertit les anciennes cellules que le personnage porte, pour que
-- le jeu affiche leur vraie charge. Les autres sont converties quand on les insère dans le sabre, qu'on
-- les branche sur le chargeur (PSB_CellActions.lua) ou que la case de leur chargeur est chargée (plus bas).
local function onGameStart()
    if isClient() then return end
    for _, player in ipairs(playersToCheck()) do
        local cells = player:getInventory():getAllTypeRecurse(PSB.CELL)
        for i = 0, cells:size() - 1 do PSB.convertOldCell(cells:get(i)) end
    end
end

Events.OnGameStart.Add(onGameStart)

-- Une ancienne cellule déjà posée sur un chargeur allumé : le jeu la rechargerait dès sa première mise à
-- jour (elle dépasserait vite 200 utilisations et ne serait plus reconnue). On la convertit quand sa case
-- est chargée : le jeu prévient le Lua (LoadGridsquare) après avoir remis les objets de la case dans le
-- monde, avant leur première mise à jour (IsoChunk.doLoadGridsquare, 42.22.2). Le chargeur est rangé
-- dans les « objets spéciaux » de sa case (AddSpecialObject, gardé par IsoGridSquare.save / load) :
-- on ne regarde que cette petite liste, vide sur presque toutes les cases.
-- Les cellules branchées depuis la 0.1.6 portent la marque PSB_v et ne sont jamais converties.
local function onLoadGridsquare(square)
    if isClient() then return end
    local specials = square:getSpecialObjects()
    if not specials or specials:isEmpty() then return end
    for i = 0, specials:size() - 1 do
        local obj = specials:get(i)
        if instanceof(obj, "IsoCarBatteryCharger") then
            local battery = obj:getBattery()
            if battery and battery:getFullType() == PSB.CELL then
                PSB.convertOldCell(battery)
            end
        end
    end
end

Events.LoadGridsquare.Add(onLoadGridsquare)

-- ---------------------------------------------------------------- recettes

PlasmaSaberRecipes = PlasmaSaberRecipes or {}

-- Une cellule fabriquée sort chargée à 25 % : il faut la passer au chargeur de batterie.
function PlasmaSaberRecipes.OnCreateCell(craftRecipeData, character)
    local items = craftRecipeData:getAllCreatedItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        if item and item:getFullType() == PSB.CELL then
            item:setCurrentUsesFloat(0.25)
            PSB.markCell(item)
            PSB.log("crafted cell set to 25%")
            if isServer() and character then syncItemFields(character, item) end
        end
    end
end
