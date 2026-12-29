-- Ray Saber : un sabre allumé qu'on lâche (« Lâcher ») ou qu'on pose (« Placer ») reste allumé (0.2.1).
--
-- Le jeu fait passer ces deux gestes par ISUnequipAction, avec la raison "drop" ou "place"
-- (ISInventoryPaneContextMenu.dropItem, ISPlace3DItemCursor, 42.22.2). Cette action éteint :
--   - dans start() (chez le joueur et en solo) : tout objet allumé, avec le son et l'envoi au serveur ;
--   - dans complete() (là où le jeu décide : solo ou serveur ; le serveur n'appelle que complete,
--     NetTimedAction.perform) : toute arme qui s'allume.
-- Pour le sabre tenu en main et ces deux raisons seulement, la lame reste allumée, et complete() note l'heure de
-- jeu (PlasmaSaber.markGround) : la lame use sa cellule au sol au même rythme qu'en main. Ranger le sabre (sac,
-- ceinture, autre main) l'éteint toujours, comme le jeu ; depuis la 0.2.5, son modèle passe alors aussi tout de suite
-- à la poignée sans lame (sur un serveur, c'est la copie qui part chez les autres joueurs).

require "TimedActions/ISUnequipAction"
require "PlasmaSaber/PSB_Core"

local PSB = PlasmaSaber

local function keepsLit(action)
    local item = action.item
    return (action.reason == "drop" or action.reason == "place") and PSB.isSaber(item) and item:isActivated()
        and PSB.getCharge(item) > 0 and action.character:isHandItem(item)
end

-- Même chose que le start() du jeu pour un objet tenu qu'on lâche ou pose (texte de l'action, barre à zéro ;
-- « presque instantané », pas d'animation), sans éteindre la lame.
local vanillaStart = ISUnequipAction.start
function ISUnequipAction:start()
    if not keepsLit(self) then
        -- 0.2.13 : « Lâcher » annulé puis « Déséquiper » dans les 5 s : ce n'est plus une pose, son bruit d'extinction se joue
        if PSB.isSaber(self.item) then PSB.dropping[self.item:getID()] = nil end
        return vanillaStart(self)
    end
    self.item:setJobType(getText("ContextMenu_Unequip") .. " " .. self.item:getName())
    self.item:setJobDelta(0.0)
    PSB.dropping[self.item:getID()] = getTimestampMs()   -- PSB_Client.lua ne l'éteint pas en chemin
    PSB.log("drop/place: blade kept lit")
end

local vanillaComplete = ISUnequipAction.complete
function ISUnequipAction:complete()
    if not keepsLit(self) then
        local result = vanillaComplete(self)
        -- 0.2.13 : posé allumé, ramassé puis rangé dans la seconde : son temps au sol est réglé avant qu'il ne parte
        if PSB.isSaber(self.item) then PSB.settleGround(self.character, self.item) end
        -- 0.2.5 : un sabre rangé, ou lâché / posé éteint, prend tout de suite le modèle sans lame. Sur un serveur, sa
        -- copie pouvait encore avoir la lame (l'état éteint arrive par SyncItemActivated, qui ne change pas le modèle ;
        -- le serveur ne le remettait qu'à la minute) : éteint puis posé dans la même minute, les joueurs l'auraient vu
        -- au sol avec sa lame.
        if PSB.isSaber(self.item) then PSB.applyState(self.item, nil) end
        return result
    end
    local saber = self.item
    local result = vanillaComplete(self)                -- le jeu éteint l'arme et la retire des mains
    saber:setActivated(true)
    PSB.applyState(saber, nil)      -- modèle à lame (en multijoueur, le serveur ne le met à jour qu'à la minute)
    PSB.markGround(saber)
    PSB.dropping[saber:getID()] = getTimestampMs()   -- 0.2.10 : le serveur n'appelle pas start()
    return result
end
