-- Ray Saber : insérer / retirer la cellule du sabre (actions avec une barre de progression).
--
-- Même schéma que les actions du jeu en Build 42 (ex. ISConnectCarBatteryToChargerAction) :
--   start / update / perform : chez le joueur (animation, son) ;
--   complete : là où le jeu décide (en solo, ou sur le serveur en multijoueur), qui modifie les
--   objets puis prévient les clients (sendAddItemToContainer ; la charge, au seul porteur : PSB.sendCharge).
-- Le sabre et la cellule doivent être dans l'inventaire principal (le menu les y met d'abord).
--
-- 0.2.9 : en multijoueur, le complete() du serveur change la cellule (prise ou rendue, charge envoyée au
-- porteur) avant que l'action ne finisse dans le jeu du joueur. Le jeu y appelle isValid() à chaque image :
-- s'il revérifiait la cellule, l'action s'arrêtait au lieu de finir, et ISBaseTimedAction.stop() vidait toute
-- la file (« Retirer » puis « Insérer » mises en file d'un coup : la seconde disparaissait ; essai du
-- 18/12/2026, serveur dédié). Une fois l'action commencée dans le jeu d'un joueur, seul le sabre est
-- revérifié : le serveur, lui, revérifie tout dans complete(). Même correction que Knox Ray Generator 0.2.6.
--
-- 0.2.9 aussi : « Réparer » un sabre avec un autre sabre consomme un sabre de l'inventaire, choisi par le jeu
-- (FixingManager.fixItem), même celui qui porte une cellule chargée : la cellule disparaissait avec lui (essai du
-- 18/12/2026, partie hébergée). Une cellule identique revient maintenant, comme avec « Retirer la cellule ».

require "TimedActions/ISBaseTimedAction"
require "TimedActions/ISConnectCarBatteryToChargerAction"
require "TimedActions/ISFixAction"
require "PlasmaSaber/PSB_Core"

local function findItem(character, item)
    if not item then return nil end
    local inv = character:getInventory()
    if isClient() or isServer() then
        return inv:getItemById(item:getID())
    end
    if inv:contains(item) then return item end
    return nil
end

-- 0.2.13 : refusé par le serveur parce que le jeu du joueur a une autre idée de la cellule : il lui envoie la vraie.
-- Sans cela, « Retirer la cellule » restait au menu d'un sabre vide, et ne faisait rien.
local function refuse(character, saber)
    if saber ~= nil and PlasmaSaber.isSaber(saber) then PlasmaSaber.sendCharge(character, saber) end
    return false
end

-- ---------------------------------------------------------------- insérer

PSB_InsertCellAction = ISBaseTimedAction:derive("PSB_InsertCellAction")

function PSB_InsertCellAction:isValid()
    local saber = findItem(self.character, self.saber)
    if saber == nil then return false end
    if isClient() and self.begun then return true end
    return findItem(self.character, self.cell) ~= nil and not PlasmaSaber.hasCell(saber)
end

function PSB_InsertCellAction:start()
    self.begun = true
    self.saber:setJobType(getText("ContextMenu_PSB_InsertCell"))
    self.saber:setJobDelta(0.0)
    self:setActionAnim(CharacterActionAnims.Craft)
end

function PSB_InsertCellAction:update()
    self.saber:setJobDelta(self:getJobDelta())
end

function PSB_InsertCellAction:stop()
    self.saber:setJobDelta(0.0)
    ISBaseTimedAction.stop(self)
end

function PSB_InsertCellAction:perform()
    self.saber:setJobDelta(0.0)
    self.character:playSound("PSB_CellIn")
    ISBaseTimedAction.perform(self)
end

function PSB_InsertCellAction:complete()
    local saber = findItem(self.character, self.saber)
    local cell = findItem(self.character, self.cell)
    if not saber or not cell or PlasmaSaber.hasCell(saber) then return refuse(self.character, saber) end
    -- 0.2.10 : le serveur reçoit les deux objets du jeu d'un joueur : un sabre et une cellule, rien d'autre
    if not PlasmaSaber.isSaber(saber) or not PlasmaSaber.isCell(cell) then return false end
    PlasmaSaber.settleGround(self.character, saber)   -- efface une heure de pose restée (rien à retirer sans cellule)
    local inv = self.character:getInventory()
    saber:getModData().PSB_cell = { type = cell:getFullType(), charge = PlasmaSaber.cellCharge(cell) }
    -- 0.2.10 : là où est la cellule. Glissée dans le sac pendant que l'action était choisie, elle y est encore
    -- (getItemById la trouve aussi dans les sacs) : la retirer de l'inventaire principal la laissait dans le sac,
    -- et le sabre était chargé (cellule en double, multijoueur).
    local from = cell:getContainer() or inv
    from:Remove(cell)
    sendRemoveItemFromContainer(from, cell)
    PlasmaSaber.sendCharge(self.character, saber)   -- au porteur seulement (0.2.6)
    PlasmaSaber.log("cell in, charge " .. PlasmaSaber.percent(PlasmaSaber.getCharge(saber)) .. "%")
    return true
end

function PSB_InsertCellAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 60
end

function PSB_InsertCellAction:new(character, saber, cell)
    local o = ISBaseTimedAction.new(self, character)
    o.saber = saber
    o.cell = cell
    o.stopOnWalk = false
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

-- ---------------------------------------------------------------- retirer

PSB_RemoveCellAction = ISBaseTimedAction:derive("PSB_RemoveCellAction")

function PSB_RemoveCellAction:isValid()
    local saber = findItem(self.character, self.saber)
    if saber == nil then return false end
    if isClient() and self.begun then return true end
    return PlasmaSaber.hasCell(saber)
end

function PSB_RemoveCellAction:start()
    self.begun = true
    self.saber:setJobType(getText("ContextMenu_PSB_RemoveCell"))
    self.saber:setJobDelta(0.0)
    self:setActionAnim(CharacterActionAnims.Craft)
end

function PSB_RemoveCellAction:update()
    self.saber:setJobDelta(self:getJobDelta())
end

function PSB_RemoveCellAction:stop()
    self.saber:setJobDelta(0.0)
    ISBaseTimedAction.stop(self)
end

function PSB_RemoveCellAction:perform()
    self.saber:setJobDelta(0.0)
    self.character:playSound("PSB_CellOut")
    ISBaseTimedAction.perform(self)
end

function PSB_RemoveCellAction:complete()
    local saber = findItem(self.character, self.saber)
    if not saber or not PlasmaSaber.hasCell(saber) then return refuse(self.character, saber) end
    -- ramassé après avoir été posé allumé : d'abord la charge usée au sol (sinon on la récupérerait en
    -- retirant la cellule avant le passage de la minute)
    PlasmaSaber.settleGround(self.character, saber)
    local data = PlasmaSaber.getCell(saber)
    if saber:isActivated() then
        PlasmaSaber.setLit(self.character, saber, false, false, "cell removed")
    end
    local cell = instanceItem(data.type or PlasmaSaber.CELL)
    local charge = math.max(0, math.min(1, tonumber(data.charge) or 0))
    if cell then
        cell:setCurrentUsesFloat(charge)
        PlasmaSaber.markCell(cell)
        local inv = self.character:getInventory()
        inv:AddItem(cell)
        sendAddItemToContainer(inv, cell)
    end
    saber:getModData().PSB_cell = nil
    PlasmaSaber.sendCharge(self.character, saber)   -- au porteur seulement (0.2.6)
    PlasmaSaber.log("cell out, charge " .. PlasmaSaber.percent(charge) .. "%")
    return true
end

function PSB_RemoveCellAction:getDuration()
    if self.character:isTimedActionInstant() then return 1 end
    return 50
end

function PSB_RemoveCellAction:new(character, saber)
    local o = ISBaseTimedAction.new(self, character)
    o.saber = saber
    o.stopOnWalk = false
    o.stopOnRun = true
    o.maxTime = o:getDuration()
    return o
end

-- ---------------------------------------------------------------- chargeur du jeu
-- Une cellule d'avant la 0.1.6 branchée sur le chargeur : on la convertit d'abord, sinon elle
-- repartirait de presque 0 %. Puis on la marque : une cellule branchée depuis la 0.1.6 n'est jamais
-- prise pour une ancienne quand sa case est rechargée (PSB_Core.lua, LoadGridsquare).
-- On enveloppe l'action du jeu (ISConnectCarBatteryToChargerAction) sans rien changer d'autre :
-- complete() est appelé là où le jeu décide (solo ou serveur).
local vanillaConnectComplete = ISConnectCarBatteryToChargerAction.complete

function ISConnectCarBatteryToChargerAction:complete()
    local battery = self.battery
    if battery and battery:getFullType() == PlasmaSaber.CELL and self.charger and not self.charger:getBattery() then
        PlasmaSaber.convertOldCell(battery)
        PlasmaSaber.markCell(battery)
        PlasmaSaber.log("cell on charger, charge " .. PlasmaSaber.percent(battery:getCurrentUsesFloat()) .. "%")
    end
    return vanillaConnectComplete(self)
end

-- ---------------------------------------------------------------- réparation du jeu (0.2.9)
-- Le jeu répare un sabre avec 3 pièces électroniques ou avec un autre sabre (PSB_Fixing.txt). Avec un sabre, c'est
-- FixingManager.fixItem (code Java du jeu, appelé par complete() : en solo, ou sur le serveur) qui choisit le sabre
-- consommé : le premier de l'inventaire, même s'il porte une cellule chargée (vu le 18/12/2026, partie hébergée :
-- le sabre à cellule pleine pris, la cellule perdue avec lui). Le mod ne change pas ce choix ; il note les sabres à
-- cellule avant la réparation et rend, pour chacun qui a disparu, une cellule identique à celle qu'il portait, comme
-- « Retirer la cellule ». Le sabre réparé compte aussi : une réparation ratée qui lui prend son dernier état le casse,
-- et il disparaît.
local vanillaFixComplete = ISFixAction.complete

local function sabersWithCell(character)
    local list = {}
    local sabers = character:getInventory():getAllTypeRecurse(PlasmaSaber.SABER)
    for i = 0, sabers:size() - 1 do
        local saber = sabers:get(i)
        if PlasmaSaber.hasCell(saber) then
            PlasmaSaber.settleGround(character, saber)   -- ramassé après avoir été posé allumé : le temps au sol d'abord
            local data = PlasmaSaber.getCell(saber)
            list[saber:getID()] = { type = data.type, charge = data.charge }
        end
    end
    return list
end

function ISFixAction:complete()
    if not (self.character and self.item and PlasmaSaber.isSaber(self.item)) then return vanillaFixComplete(self) end
    local before = sabersWithCell(self.character)
    local result = vanillaFixComplete(self)
    local after = sabersWithCell(self.character)
    local inv = self.character:getInventory()
    for id, data in pairs(before) do
        if not after[id] then
            local cell = instanceItem(data.type or PlasmaSaber.CELL)
            local charge = math.max(0, math.min(1, tonumber(data.charge) or 0))
            if cell then
                cell:setCurrentUsesFloat(charge)
                PlasmaSaber.markCell(cell)
                inv:AddItem(cell)
                sendAddItemToContainer(inv, cell)
                PlasmaSaber.log("repair used a saber with a cell: cell given back, charge " .. PlasmaSaber.percent(charge) .. "%")
            end
        end
    end
    return result
end
