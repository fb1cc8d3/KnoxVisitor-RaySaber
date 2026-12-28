-- Ray Saber : où trouver le sabre et ses cellules sur la carte.
-- Chaque ligne : { poids, "NomDeLaListe" }. Plus le poids est grand, plus l'objet est fréquent.
-- Pour comparer : dans "PawnShopGunsSpecial", les armes du jeu ont un poids de 1 à 10.
-- Le sabre trouvé n'a pas de cellule : il faut en trouver ou en fabriquer une.
-- Laboratoires : TestingLab est la liste tirée par les pièces « laboratory » (bureaux et autres
-- meubles). Jusqu'à la 0.1.5, le mod utilisait LaboratoryLockers, une liste qu'aucune pièce ne tire
-- en 42.22.2 (Distributions.lua) : rien n'apparaissait dans les laboratoires.
--
-- L'option de partie « butin » multiplie tous ces poids (0 = jamais, 1 = normal, 5 = très fréquent).
-- Les listes sont remplies au chargement du jeu, avant que les options de la sauvegarde soient
-- connues : on les remplit à nouveau ensuite si l'option a changé (même méthode que le Retro Ray Gun).

require "Items/ProceduralDistributions"
require "PlasmaSaber/PSB_Core"

local LOOT = {
    ["PlasmaSaber.PlasmaSaber"] = {
        { 0.5, "TestingLab" },             -- bureaux et meubles des laboratoires
        { 0.3, "ArmyStorageElectronics" }, -- électronique de l'armée
        { 0.5, "PawnShopGunsSpecial" },    -- prêteurs sur gages
        { 0.2, "ComicStoreCounter" },      -- comptoir des magasins de BD (« une réplique », paraît-il)
    },
    ["PlasmaSaber.SaberCell"] = {
        { 3, "TestingLab" },
        { 2, "ArmyStorageElectronics" },
        { 1, "CrateElectronics" },
        { 1, "ElectronicStoreMisc" },
        { 1, "RadioFactoryComponents" },
    },
}

local PREFIX = "PlasmaSaber."
local touched = {}
local appliedMultiplier

local function lootMultiplier()
    local m = tonumber(PlasmaSaber.sandbox("LootMultiplier", 1.0)) or 1.0
    if m < 0 then m = 0 end
    return m
end

local function insertLoot(multiplier)
    if multiplier <= 0 then return end
    for fullType, entries in pairs(LOOT) do
        for _, e in ipairs(entries) do
            local list = ProceduralDistributions.list[e[2]]
            if list and list.items then
                table.insert(list.items, fullType)
                table.insert(list.items, e[1] * multiplier)
                touched[list] = true
            else
                print("[PlasmaSaber] loot list not found: " .. e[2])
            end
        end
    end
end

local function removeLoot()
    for list in pairs(touched) do
        local items = list.items
        for i = #items - 1, 1, -2 do
            if type(items[i]) == "string" and string.sub(items[i], 1, #PREFIX) == PREFIX then
                table.remove(items, i + 1)
                table.remove(items, i)
            end
        end
    end
    touched = {}
end

local function onPreDistributionMerge()
    appliedMultiplier = lootMultiplier()
    insertLoot(appliedMultiplier)
end

local function onInitGlobalModData()
    local m = lootMultiplier()
    if m == appliedMultiplier then return end
    removeLoot()
    appliedMultiplier = m
    insertLoot(m)
    if not isClient() then
        ItemPickerJava.Parse()
    end
    print("[PlasmaSaber] loot multiplier from the save options: " .. tostring(m))
end

Events.OnPreDistributionMerge.Add(onPreDistributionMerge)
Events.OnInitGlobalModData.Add(onInitGlobalModData)
-- 0.2.10 : l'option changée sur un serveur en marche ne comptait qu'au redémarrage suivant : relue toutes les 10 minutes de jeu
if not isClient() then Events.EveryTenMinutes.Add(onInitGlobalModData) end
