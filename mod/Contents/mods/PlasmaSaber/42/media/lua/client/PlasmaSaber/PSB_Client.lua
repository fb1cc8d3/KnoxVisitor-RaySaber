-- Ray Saber : tout ce qui se passe chez le joueur.
--
-- 1. Allumer / éteindre :
--    - le menu « Allumer / Éteindre » du jeu (clic droit sur le sabre tenu en main) ;
--    - une touche du clavier, réglable dans Options > Mods > Knox Ray Saber (par défaut : la touche
--      à droite de M sur un clavier AZERTY, celle de l'apostrophe en QWERTY).
--    Sans cellule chargée, la lame ne s'allume pas (grésillement + message).
-- 2. Clic droit sur le sabre : insérer une cellule (choix parmi celles de l'inventaire, avec leur
--    charge) ou retirer la cellule (avec sa charge).
-- 3. Surveillance (quelques fois par seconde) : modèle 3D et dégâts à jour, extinction quand la
--    cellule est vide ou quand le sabre est rangé (sac, ceinture), bourdonnement de la lame, messages
--    « cellule faible » / « cellule épuisée ». Lâché ou posé au sol, il reste allumé (0.2.1, PSB_Drop.lua) ;
--    sa lueur au sol est dans PSB_GroundGlow.lua.
-- 4. Multijoueur (0.2.5) : le sabre tenu par les autres joueurs prend le modèle allumé / éteint de son état.

require "PlasmaSaber/PSB_Core"
require "TimedActions/PlasmaSaber/PSB_CellActions"
require "ISUI/ISInventoryPaneContextMenu"
require "PZAPI/ModOptions"

local PSB = PlasmaSaber

local function halo(player, key, good, extra)
    local text = getText(key) .. (extra or "")
    if good then
        HaloTextHelper.addGoodText(player, text)
    else
        HaloTextHelper.addBadText(player, text)
    end
end

-- ---------------------------------------------------------------- allumer / éteindre

function PSB.toggle(player, saber)
    if saber:isActivated() then
        PSB.setLit(player, saber, false, true, "player")
        return
    end
    if not player:isHandItem(saber) then
        PSB.log("ignite refused: not in hand")
        halo(player, "IGUI_PSB_NotInHand", false)
        return
    end
    if not PSB.hasCell(saber) then
        PSB.log("ignite refused: no cell")
        player:playSound("PSB_Fizzle")
        halo(player, "IGUI_PSB_NoCell", false)
        return
    end
    local charge = PSB.currentCharge(saber)
    if charge <= 0 then
        PSB.log("ignite refused: cell empty")
        player:playSound("PSB_Fizzle")
        halo(player, "IGUI_PSB_EmptyCell", false)
        return
    end
    PSB.setLit(player, saber, true, true, "player")
    halo(player, "IGUI_PSB_Charge", true, " " .. PSB.percent(charge) .. " %")
    if player:isInvisible() then
        PSB.log("note: player invisible, the game mutes the character's sounds (debug cheat)")
    end
end

-- Le menu « Allumer / Éteindre » du jeu appelle cette fonction pour tout objet allumable :
-- pour le sabre, on passe par nos vérifications (cellule, charge).
local vanillaActivate = ISInventoryPaneContextMenu.onActivateItem
ISInventoryPaneContextMenu.onActivateItem = function(light, player)
    if PSB.isSaber(light) then
        return PSB.toggle(getSpecificPlayer(player), light)
    end
    return vanillaActivate(light, player)
end

-- 0.2.11 : le jeu (42.23) perd les réglages des mods qui ne sont pas actifs quand on accepte ses Options. ModOptions.ini est vidé
-- si aucun mod actif n'a de réglages (MainOptions ne l'a alors pas lu) ; sinon leurs lignes sont collées en une seule, qu'il
-- ne sait plus relire. Le mod garde donc sa copie. Il relit les deux avant le jeu ; une ligne saine, que le jeu lit ensuite,
-- l'emporte.
local OWN_FILE = "PlasmaSaber_options.ini"

local function optionHead(options, option)
    return option.type .. "|" .. options.modOptionsID .. "|" .. option.id .. "|"
end

local function readOptions(options)
    for _, name in ipairs({ "ModOptions.ini", OWN_FILE }) do
        local file = getFileReader(name, false)
        local line = file and file:readLine()
        local found = {}
        while line do
            for _, option in ipairs(options.data or {}) do
                local _, last = string.find(line, optionHead(options, option), 1, true)
                local digits = last and not found[option.id] and string.match(string.sub(line, last + 1), "^%d+")
                if digits then
                    found[option.id] = true
                    if option.type == "keybind" then option.key = tonumber(digits) else option.value = tonumber(digits) end
                end
            end
            line = file:readLine()
        end
        if file then file:close() end
    end
end

-- La copie : à chaque « Accepter », et au début d'une partie ou au menu, une fois ModOptions.ini lu par le jeu.
local function keepOptions(options)
    local file = getFileWriter(OWN_FILE, true, false)
    if not file then return end
    for _, option in ipairs(options.data or {}) do
        local value = option.value
        if option.type == "keybind" then value = option.element and option.element.keyCode or option.key end
        file:write(optionHead(options, option) .. tostring(value) .. "\r\n")
    end
    file:close()
end

-- Touche du clavier (joueur 1).
local options = PZAPI.ModOptions:create("PlasmaSaber", getText("UI_PSB_ModOptions"))
PSB.keyToggle = options:addKeyBind("toggle", getText("UI_PSB_KeyToggle"), Keyboard.KEY_APOSTROPHE, getText("UI_PSB_KeyToggle_tooltip"))
-- Volume du bourdonnement, pour ce joueur seulement : 100 = volume du script (PSB_Sounds.txt),
-- 0 = coupé, jusqu'à 300.
PSB.humVolume = options:addSlider("humVolume", getText("UI_PSB_HumVolume"), 0, 300, 10, 100, getText("UI_PSB_HumVolume_tooltip"))
readOptions(options)
options.apply = keepOptions
local function keepNow() keepOptions(options) end
Events.OnMainMenuEnter.Add(keepNow)
Events.OnGameStart.Add(keepNow)

local function humFactor()
    local v = PSB.humVolume and tonumber(PSB.humVolume:getValue()) or 100
    return math.max(0, math.min(300, v or 100)) / 100
end

local function onKeyPressed(key)
    if not PSB.keyToggle or key ~= PSB.keyToggle:getValue() or key == 0 then return end
    local player = getSpecificPlayer(0)
    if not player or player:isDead() or player:isAsleep() then return end
    local saber = PSB.handSabers(player)[1]
    PSB.log("toggle key pressed, saber in hand: " .. tostring(saber ~= nil))
    if saber then PSB.toggle(player, saber) end
end

-- ---------------------------------------------------------------- menu clic droit

local function onInsert(player, saber, cell)
    ISInventoryPaneContextMenu.transferIfNeeded(player, saber)
    ISInventoryPaneContextMenu.transferIfNeeded(player, cell)
    ISTimedActionQueue.add(PSB_InsertCellAction:new(player, saber, cell))
end

local function onRemove(player, saber)
    ISInventoryPaneContextMenu.transferIfNeeded(player, saber)
    ISTimedActionQueue.add(PSB_RemoveCellAction:new(player, saber))
end

-- 0.2.14 : l'image d'un mod ne se trouve que par son chemin. getTexture(CELL_ICON) rendait nil (42.23.0) :
-- les lignes de la cellule n'avaient pas d'icône.
local CELL_ICON = "media/textures/Item_PSB_SaberCell.png"

local function onFillInventoryMenu(playerNum, context, items)
    local player = getSpecificPlayer(playerNum)
    local saber
    for _, entry in ipairs(items) do
        local item = entry
        if type(entry) == "table" and entry.items then item = entry.items[1] end
        if PSB.isSaber(item) then saber = item break end
    end
    if not saber or not saber:isInPlayerInventory() then return end

    if PSB.hasCell(saber) then
        local label = getText("ContextMenu_PSB_RemoveCell") .. " (" .. PSB.percent(PSB.currentCharge(saber)) .. " %)"
        local opt = context:addOption(label, player, onRemove, saber)
        opt.iconTexture = getTexture(CELL_ICON)
        return
    end

    local cells = player:getInventory():getAllTypeRecurse(PSB.CELL)
    local opt = context:addOption(getText("ContextMenu_PSB_InsertCell"))
    opt.iconTexture = getTexture(CELL_ICON)
    if cells:isEmpty() then
        opt.notAvailable = true
        local tip = ISInventoryPaneContextMenu.addToolTip()
        tip.description = getText("Tooltip_PSB_NeedCell")
        opt.toolTip = tip
        return
    end
    local sub = ISContextMenu:getNew(context)
    context:addSubMenu(opt, sub)
    for i = 0, cells:size() - 1 do
        local cell = cells:get(i)
        local label = cell:getDisplayName() .. " (" .. PSB.percent(PSB.cellCharge(cell)) .. " %)"
        local o = sub:addOption(label, player, onInsert, saber, cell)
        o.itemForTexture = cell
    end
end

-- ---------------------------------------------------------------- surveillance

local CHECK_EVERY = 10          -- ticks (~6 fois par seconde)
local tick = {}
local lastLit = {}              -- par joueur : sabres allumés vus au dernier passage
local lastCharge = {}           -- par sabre (ID) : charge vue au dernier passage
local humStarts = {}            -- par joueur : nombre de (re)lancements du bourdonnement
local humNote = {}              -- par joueur : nil, "invisible" ou "failed" (voir plus bas)
local humId = {}                -- par joueur : identifiant du son en cours (pour régler son volume)
local humVol = {}               -- par joueur : volume (0 à 3) appliqué à ce son
local ghost = {}                -- par joueur invisible : { e = émetteur libre du monde, id = son, vol = volume }
local INVENTORY_EVERY = 6       -- passages (~1 fois par seconde) : sabres allumés rangés dans l'inventaire
local invPass = {}

-- Un sabre allumé qui n'est plus en main : faut-il l'éteindre ?
--   - au sol : non, il reste allumé (lâché ou posé, 0.2.1) ; en solo, sauf s'il est tombé sans passer par
--     « Lâcher » / « Placer » (pas d'heure de pose : sa lame n'userait pas la cellule) ;
--   - plus dans l'inventaire de ce joueur (multijoueur : l'objet est parti au sol) : non ;
--   - dans l'inventaire (sac, ceinture, ramassé) : oui, sauf pendant qu'on le lâche ou le pose.
local function putOut(player, saber)
    if saber:getWorldItem() then
        return not isClient() and PSB.groundSince(saber) == nil
    end
    if not saber:isInPlayerInventory() then return false end
    return not PSB.isDropping(saber)
end

-- Une fois par seconde : un sabre allumé rangé dans l'inventaire (ramassé allumé, lâcher annulé) s'éteint.
local function checkInventory(player)
    PSB.forgetDrops()
    local list = player:getInventory():getAllTypeRecurse(PSB.SABER)
    for i = 0, list:size() - 1 do
        local saber = list:get(i)
        if saber:isActivated() and not player:isHandItem(saber) and putOut(player, saber) then
            PSB.dropping[saber:getID()] = nil
            PSB.setLit(player, saber, false, true, "put away")
        end
    end
end

-- Personnage invisible (triche « Invisible » du mode debug) : le jeu coupe tous les sons de SON émetteur.
-- Le bourdonnement est alors joué sur un émetteur libre du monde, replacé sur le joueur à chaque passage
-- (6 fois par seconde), et seulement chez ce joueur (playSoundImpl n'envoie rien sur le réseau : en
-- multijoueur, les autres n'entendent de toute façon pas un joueur invisible). Test du 2026-11-28 : en
-- invisible, l'utilisateur n'entendait que le bruit du zombie touché.
local function ghostStop(num)
    local g = ghost[num]
    if not g then return end
    ghost[num] = nil
    if g.id then g.e:stopSound(g.id) end
    PSB.log("hum (invisible) stop")
end

local function ghostHum(player, num, factor)
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local g = ghost[num]
    if g and g.id and g.e:isPlaying(g.id) then
        g.e:setPos(x, y, z)
        if g.vol ~= factor then
            g.e:setVolume(g.id, factor)
            g.vol = factor
        end
        return
    end
    if g then ghostStop(num) end
    local e = getWorld():getFreeEmitter(x, y, z)
    if not e then return end
    local id = e:playSoundImpl("PSB_Hum", false, nil)
    if not id or id == 0 then
        PSB.log("hum (invisible) FAILED (sound id 0)")
        humNote[num] = "failed"
        return
    end
    e:setVolume(id, factor)
    ghost[num] = { e = e, id = id, vol = factor }
    PSB.log("hum (invisible player, world emitter) start, volume " .. PSB.percent(factor) .. "%")
end

local function watchCharge(player, saber)
    local id = saber:getID()
    local now = PSB.hasCell(saber) and PSB.currentCharge(saber) or nil
    local before = lastCharge[id]
    lastCharge[id] = now
    if not now or not before then return end
    if before > 0 and now <= 0 then
        halo(player, "IGUI_PSB_Depleted", false)
        player:playSound("PSB_Fizzle")
    elseif before > PSB.LOW_CHARGE and now <= PSB.LOW_CHARGE then
        halo(player, "IGUI_PSB_LowCell", false)
        player:playSound("PSB_LowCell")
    end
end

-- 0.2.10 : tant que l'action de lâcher ou de poser attend dans la file du joueur, la pose n'est pas finie. Le serveur
-- figé plus de 5 s (PSB.DROP_GRACE_MS), le joueur croyait le sabre rangé et l'éteignait : au sol, une lame sans lueur.
local function keepDropping(player)
    local q = ISTimedActionQueue.queues[player]
    for _, action in ipairs(q and q.queue or {}) do
        if PSB.isSaber(action.item) and PSB.dropping[action.item:getID()] then
            PSB.dropping[action.item:getID()] = getTimestampMs()
        end
    end
end

local function checkPlayer(player)
    keepDropping(player)
    local num = player:getPlayerNum()
    local inHands = PSB.handSabers(player)
    local litNow = {}
    for _, saber in ipairs(inHands) do
        watchCharge(player, saber)
        if saber:isActivated() and PSB.currentCharge(saber) <= 0 then
            PSB.setLit(player, saber, false, true, "no charge")   -- cellule vide ou retirée
        end
        PSB.applyState(saber, player)
        if saber:isActivated() then table.insert(litNow, saber) end
    end

    -- un sabre allumé qui a quitté les mains s'éteint s'il est rangé ; lâché ou posé au sol, il reste allumé
    for _, saber in ipairs(lastLit[num] or {}) do
        if saber:isActivated() and not player:isHandItem(saber) and putOut(player, saber) then
            PSB.setLit(player, saber, false, not saber:getWorldItem(), "left hands")
        elseif not saber:isActivated() and PSB.heard[saber:getID()] ~= false and not saber:getWorldItem()
            and not PSB.isDropping(saber) then      -- (0.2.13 : « Lâcher » l'éteint un instant, PSB_Drop le rallume)
            PSB.playLit(player, saber, false)       -- éteint par le jeu (« Déséquiper ») ou par le serveur (0.2.12)
        end
    end
    lastLit[num] = litNow
    invPass[num] = (invPass[num] or 0) + 1
    if invPass[num] >= INVENTORY_EVERY then
        invPass[num] = 0
        checkInventory(player)
    end

    -- bourdonnement tant qu'une lame est allumée en main (le son boucle tout seul : loop = true ;
    -- relancé s'il s'arrête).
    -- Personnage invisible (triche « Invisible » du mode debug) : le jeu coupe tous ses sons, on
    -- n'essaie donc pas (sinon on relancerait le son dans le vide plusieurs fois par seconde).
    -- Si le jeu refuse le son pour une autre raison, on ne réessaie qu'au prochain allumage.
    -- Volume : réglage du joueur (Options > Mods), appliqué au son en cours et à chaque changement.
    local emitter = player:getEmitter()
    local factor = humFactor()
    if #litNow > 0 and factor > 0 then
        if ghost[num] and not player:isInvisible() then          -- redevenu visible : émetteur du personnage
            ghostStop(num)
            if humNote[num] == "invisible" then humNote[num] = nil end
        end
        if player:isInvisible() then
            if humNote[num] ~= "invisible" then
                PSB.log("player invisible: the game mutes the character's sounds, hum moved to a world emitter")
                humNote[num] = "invisible"
                -- le son de l'émetteur du personnage (muet) est arrêté : il reprendrait sinon en double
                if humId[num] then emitter:stopSound(humId[num]) end
                humId[num], humVol[num] = nil, nil
            end
            ghostHum(player, num, factor)
        elseif humNote[num] ~= "failed" and not emitter:isPlaying("PSB_Hum") then
            if humNote[num] == "invisible" then humNote[num] = nil end
            ghostStop(num)
            humStarts[num] = (humStarts[num] or 0) + 1
            local id = emitter:playSound("PSB_Hum")
            if not id or id == 0 then
                PSB.log("hum start #" .. humStarts[num] .. " FAILED (sound id 0)")
                humNote[num] = "failed"
            else
                emitter:setVolume(id, factor)
                humId[num], humVol[num] = id, factor
                PSB.log("hum start #" .. humStarts[num] .. ", volume " .. PSB.percent(factor) .. "%")
                humNote[num] = nil
            end
        elseif humId[num] and humVol[num] ~= factor then
            emitter:setVolume(humId[num], factor)
            humVol[num] = factor
            PSB.log("hum volume " .. PSB.percent(factor) .. "%")
        end
    else
        -- arrêt : stopSound(id) prévient aussi les autres joueurs en multijoueur (stopSoundByName ne
        -- le fait pas : FMODSoundEmitter.sendStopSound n'est appelé que par stopSound) ; stopSoundByName
        -- reste en secours, pour un son dont on n'a pas l'identifiant.
        ghostStop(num)
        local id = humId[num]
        humStarts[num] = 0
        humNote[num] = nil
        humId[num], humVol[num] = nil, nil
        if id then emitter:stopSound(id) end
        if emitter:isPlaying("PSB_Hum") then
            PSB.log("hum stop")
            emitter:stopSoundByName("PSB_Hum")
        elseif id then
            PSB.log("hum stop")
        end
    end
end

local function onPlayerUpdate(player)
    if not player:isLocalPlayer() then return end
    local num = player:getPlayerNum()
    tick[num] = (tick[num] or 0) + 1
    if tick[num] < CHECK_EVERY then return end
    tick[num] = 0
    checkPlayer(player)
end

-- 0.2.10 : changer de prise (à deux mains, dans l'autre main) n'éteint pas le sabre. L'action du jeu vide les mains, puis
-- y remet l'arme (ISEquipWeaponAction.complete), et OnEquipPrimary part entre les deux : le sabre semblait rangé. Pendant
-- cette action, le passage suivant décide (OnPlayerUpdate). Un sabre qui tombe, lui, est vu tout de suite. Même méthode
-- que la Lame du Visiteur de Knox Visitor (KV_BladeClient.lua, BC.changingGrip).
local gripped                   -- dernier sabre équipé par ce jeu : { id, ms }
function PSB.changingGrip(player, saber)
    local id, q = saber:getID(), ISTimedActionQueue.queues[player]
    local action = q and q.queue and q.queue[1]
    if action and action.Type == "ISEquipWeaponAction" and action.item and action.item:getID() == id then return true end
    return gripped ~= nil and gripped.id == id and getTimestampMs() - gripped.ms < 1000
end

-- L'action sort de la file à la fin de perform ; selon la partie, les mains changent juste avant ou juste après.
function PSB.installGrip()
    if ISEquipWeaponAction == nil or ISEquipWeaponAction.PSB_grip then return end
    ISEquipWeaponAction.PSB_grip = true
    local perform = ISEquipWeaponAction.perform
    function ISEquipWeaponAction:perform(...)
        if PSB.isSaber(self.item) then gripped = { id = self.item:getID(), ms = getTimestampMs() } end
        return perform(self, ...)
    end
end
PSB.installGrip()

local function onEquip(character, item)
    if instanceof(character, "IsoPlayer") and character:isLocalPlayer() then
        for _, saber in ipairs(lastLit[character:getPlayerNum()] or {}) do
            if not character:isHandItem(saber) and PSB.changingGrip(character, saber) then return end
        end
        checkPlayer(character)
    end
end

-- ---------------------------------------------------------------- multijoueur : le sabre des autres joueurs (0.2.5)
-- Chez un joueur, le sabre tenu par un AUTRE joueur doit montrer sa lame quand il est allumé. Le jeu n'envoie que
-- l'état allumé : SyncItemActivatedPacket.processClient pose setActivated, joue le son et les utilisations sur
-- l'objet tenu par ce joueur, sans toucher au modèle (42.22.2). Un objet envoyé en entier (prise en main, joueur qui
-- arrive plus tard ou qui revient à portée : EquipPacket, GameServer.sendPlayerConnected) porte le modèle de la
-- copie du serveur, qui peut avoir une minute de retard. Deux fois par seconde (toutes les 30 images), on applique
-- donc à chaque sabre tenu par un autre joueur le modèle de son état ; PSB.applyState ne refait rien tant que l'état
-- ne change pas. Même méthode que la Lame du Visiteur de Knox Visitor (KV_BladeClient.lua, BC.watchRemote).
-- getOnlinePlayers() chez un joueur = GameClient.instance.getPlayers() (LuaManager.GlobalObject) ; en solo, rien.
-- 0.2.10 : son sabre accroché (ceinture, dos) aussi, toujours éteint. Le serveur envoie l'objet accroché avec le modèle de sa
-- copie ; glissé allumé à la ceinture, il partait parfois avant que le serveur ait remis la poignée seule : les autres
-- voyaient sa lame à sa jambe jusqu'à la prochaine prise en main (vu avec la Lame du Visiteur, serveur dédié, 2026-12-27).
function PSB.settleAttached(p)
    local attached = p:getAttachedItems()
    if not attached then return end
    for i = 0, attached:size() - 1 do
        local saber = attached:getItemByIndex(i)
        if PSB.isSaber(saber) and not p:isHandItem(saber) then
            if saber:isActivated() then saber:setActivated(false) end
            PSB.applyState(saber, p)
        end
    end
end

-- 0.2.10 : tombé des mains allumé (mort, chute par-dessus une clôture), le jeu du serveur le pose au sol et l'envoie dans la même
-- image que les mains vidées ; éteint à l'image suivante sur le serveur, il gardait sa lame aux yeux de tous (essai du
-- 2026-12-28, serveur dédié). Chaque jeu l'éteint en le recevant ; lâché ou posé allumé, il porte son heure de pose et reste.
function PSB.settleFallen(object)
    if not instanceof(object, "IsoWorldInventoryObject") then return end
    local saber = object:getItem()
    if not PSB.isSaber(saber) or not saber:isActivated() or PSB.groundSince(saber) then return end
    saber:setActivated(false)
    PSB.applyState(saber, nil)
end

PSB.REMOTE_EVERY = 30           -- images
local remoteTick = 0

function PSB.watchRemote()
    if not isClient() then return end
    remoteTick = remoteTick + 1
    if remoteTick < PSB.REMOTE_EVERY then return end
    remoteTick = 0
    local list = getOnlinePlayers()
    if not list then return end
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        if p and not p:isLocalPlayer() then
            for _, saber in ipairs(PSB.handSabers(p)) do PSB.applyState(saber, p) end
            PSB.settleAttached(p)
        end
    end
end

Events.OnKeyPressed.Add(onKeyPressed)
Events.OnFillInventoryObjectContextMenu.Add(onFillInventoryMenu)
Events.OnPlayerUpdate.Add(onPlayerUpdate)
Events.OnEquipPrimary.Add(onEquip)
Events.OnEquipSecondary.Add(onEquip)
Events.OnTick.Add(PSB.watchRemote)
Events.OnObjectAdded.Add(PSB.settleFallen)

-- Multijoueur (0.2.6) : la charge de son sabre, envoyée par le serveur à lui seul (PSB.sendCharge).
local function onServerCommand(module, command, args)
    if module ~= "PlasmaSaber" or type(args) ~= "table" then return end
    if command == PSB.CMD_KILLS then
        PSB.receiveKills(PSB.localPlayer(args.onlineID), args)   -- 0.2.8 : zombies tués au sabre (PSB.sendKills)
        return
    end
    if command ~= PSB.CMD_CHARGE then return end
    if not PSB.receiveCharge(PSB.localPlayer(args.onlineID), args) then
        PSB.log("charge for saber " .. tostring(args.id) .. ": not in this inventory")
    end
end
Events.OnServerCommand.Add(onServerCommand)
