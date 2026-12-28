# Sources et outils

Tout ce sur quoi le mod s'appuie. Quand les sources se contredisent, c'est le code du jeu qui a raison.

## Ressources de tiers incluses

Aucune : tout ce que contient le mod a été fabriqué dans ce dépôt, donc aucun crédit à donner. Relancés dans un
dossier vide, `make_model.py` puis `make_assets.py` redonnent les 22 fichiers du mod (2 modèles, 7 images, 13 sons)
à l'identique (vérifié le 2026-11-27, et de nouveau pour la 0.2.1 le 2026-12-01 ; pour la 0.2.4, le 2026-12-02,
`make_assets.py` redonne ses fichiers à l'identique, la nouvelle cellule comprise). Ce que le mod prend au jeu est
appelé par son nom, jamais copié :

| Fichiers du mod | Fabriqués par | Ce qui vient du jeu |
|---|---|---|
| modèles `Saber.x`, `SaberLit.x`, leur texture et l'icône du sabre | `make_model.py` avec `texkit.py`, `icone.py`, `rendu3d.py` (formes calculées, texture peinte par le programme) | seulement le repère et les points d'attache du katana (`Katana.x`), en chiffres |
| texture de la cellule | `make_assets.py` (dessinée) | la disposition de la texture de la pile ; le maillage de la pile (`WorldItems/Battery`) est utilisé par son nom |
| icône de la cellule, `icon.png`, affiche | `make_assets.py`, affiche rendue avec `preview_model.py` | rien |
| 13 sons `PSB_*.wav` | `make_assets.py` (synthétisés) | rien ; sabre éteint : sons du tuyau en plomb du jeu, par leur nom |
| images de la documentation | `preview_model.py`, `png_tools.py`, `pz_map.py` (carte dessinée d'après les fichiers de carte du jeu) | les données de carte (`worldmap.xml`, noms de rues), lues sans être copiées |

## Code du jeu (42.22.2)

| Comportement | Vérifié dans |
|---|---|
| Le chargeur accepte tout objet « drainable » ; vitesse 1/6 par heure, charge arrondie vers le bas en utilisations ; courant : générateur ou secteur dans une pièce ; heure de la dernière mise à jour sauvegardée | `IsoCarBatteryCharger.update`, `save`, `load` (`projectzomboid.jar`) |
| Charge d'un objet « drainable » : un nombre entier d'utilisations (au plus 1 / `UseDelta`, lu tel quel dans le script), sauvegardé tel quel | `DrainableComboItem.getMaxUses`, `getCurrentUsesFloat`, `setCurrentUsesFloat` ; `InventoryItem.save`, `load` ; `Item.DoParam` (`UseDelta`) |
| Une cellule trouvée hors d'un magasin a 4 chances sur 10 d'avoir une charge tirée au hasard | `ItemPickerJava.doRollItemInternal`, `DrainableComboItem.randomizeUses` |
| Brancher une batterie sur le chargeur (action enveloppée par le mod) | `media/lua/shared/TimedActions/ISConnectCarBatteryToChargerAction.lua` |
| `LoadGridsquare` : après que les objets de la case sont remis dans le monde, avant leur première mise à jour ; chargeur gardé dans les « objets spéciaux » de sa case | `IsoChunk.doLoadGridsquare` ; `IsoGridSquare.save`, `load`, `AddSpecialObject` |
| Ampoule de la recette (0.2.4) : `Base.LightBulb`, « Ampoule » en français ; une *Boîte d'ampoules* s'ouvre en 6 ampoules ; où le jeu les range (placards, garages, stations-service, toilettes, magasins d'électronique, Gigamart) | `media/scripts/generated/items/normal.txt` ; `media/lua/shared/Translate/FR/ItemName.json` ; `media/scripts/generated/recipes/recipes_packing.txt` (`UnpackBox6`) ; `media/lua/server/Items/ProceduralDistributions.lua` (`ClosetShelfGeneric`, `CrateMechanics`, `GasStorageMechanics`, `JanitorTools`, `ElectronicStoreLights`, `GigamartLightbulb`), lu avec `pz_where.py --item LightBulb LightBulbBox` |
| Tournevis acceptés par les recettes : objets qui ont le tag `base:screwdriver` (*Tournevis*, *Tournevis improvisé*, *Outil multifonction*, *Couteau suisse*) | `media/scripts/generated/items/weapon.txt` |
| Valeurs du katana du jeu (tableau de comparaison) | `media/scripts/generated/items/weapon.txt` (`Katana`) |
| Son d'un coup porté au sol (`HitFloorSound`) | `CombatManager.attackCollisionCheck` |
| `OnWeaponHitCharacter` arrive avant les dégâts (`processHitDamage`, qui ne lit pas la santé, puis `hitConsequences`) | `IsoGameCharacter.Hit`, `IsoZombie.Hit`, `IsoGameCharacter.processHitDamage` |
| Santé d'un zombie : « Résistants » 3,5 à 3,8, « Normaux » 1,8 à 2,1, « Fragiles » 0,5 à 0,8, « Aléatoire » 0,5 à 3,8 | `IsoZombie.resetForReuse` |
| La santé se change depuis le Lua (`setHealth`, `getHealth`) ; mort à 0 ou moins ; dégâts retirés de la santé, ramenée à 0 dessous ; un zombie invulnérable ne perd rien | `IsoGameCharacter.setHealth`, `isDead`, `applyDamage` ; `CombatManager.applyDamage`, `applyGlobalDamageReductionMultipliers` ; Umbrella (`IsoGameCharacter.lua`) |
| Un coup mortel compte le zombie tué, puis le tue : `Kill` en solo, `die()` sur un serveur, rien chez un joueur en multijoueur | `IsoGameCharacter.hitConsequences` |
| En multijoueur, chez un joueur, les dégâts d'un zombie qu'il ne contrôle pas sont ignorés ; la mort envoyée par le serveur tue le zombie quelle que soit sa santé | `IsoZombie.hitConsequences`, `DeadCharacterPacket.processClient`, `IsoGameCharacter.dieNetwork` |
| Au chargement d'une sauvegarde, le jeu ne change que les options qu'elle contient : une option ajoutée depuis garde sa valeur par défaut (⏳ pas testé en jeu pour ce mod ; le mod prend aussi « activée » si la valeur manque) | `SandboxOptions.load` |
| Un objet dont le script n'existe plus est sauté à la lecture de la sauvegarde (retirer le mod fait disparaître ses objets) | `InventoryItem.loadItem`, `InventoryItemFactory.CreateItem` |
| Pièces de laboratoire : liste `TestingLab` ; `LaboratoryLockers` tirée par aucune pièce | `media/lua/server/Items/Distributions.lua` (`laboratory`) |
| Son menu propose les objets qui ont le tag `base:carbattery` et ne sont pas pleins, sous « Brancher une batterie de voiture » ; options et sous-menus du clic droit | `ISWorldObjectContextMenu.lua` (`handleCarBatteryCharger`, événement `OnFillWorldObjectContextMenu` après le menu du jeu), `ISContextMenu.lua` (`addGetUpOption`, `getOptionFromName`, `getSubMenu`, `insertOptionAfter`, `removeOptionByName`) |
| Le chargeur posé n'a pas d'image (sprite nil) ; le menu des entités lit l'image de chaque objet de la case | `IsoCarBatteryCharger.<init>(InventoryItem, IsoCell, IsoGridSquare)` (bytecode), `ISEntityUI.CanOpenWindowFor` (`ISEntityUI.lua:342`), `ISContextEntity.lua:18` |
| Menu *Allumer / Éteindre* d'un objet tenu en main ; noms des menus *Poser*, *Placer l'objet*, *Réparer* | `ISInventoryPaneContextMenu.lua` (`onActivateItem`, `ContextMenu_Drop`, `ContextMenu_PlaceItemOnGround`, `ContextMenu_Repair`) ; `media/lua/shared/Translate/FR/ContextMenu.json` |
| Lumière d'un objet allumé tenu en main, couleur fixée | `IsoGameCharacter$TorchInfo.set`, `LightingJNI.checkTorch` |
| Un objet n'éclaire que tenu en main ou accroché au personnage, jamais posé au sol | `IsoPlayer.getActiveLightItem`, `getTorchStrength` ; `IsoWorldInventoryObject.update`, `InventoryItem.shouldUpdateInWorld` |
| *Poser* et *Placer l'objet* (un objet tenu) passent par `ISUnequipAction` (`"drop"`, `"place"`), qui éteint tout objet allumé (`start`) et toute arme allumable (`complete`) ; *Poser* va au sol par une transaction, *Placer l'objet* par `ISDropWorldItemAction` | `ISInventoryPaneContextMenu.lua` (`dropItem`), `ISPlace3DItemCursor.lua`, `ISUnequipAction.lua`, `ISInventoryTransferAction.lua`, `ISDropWorldItemAction.lua` |
| Sur un serveur, une action du Lua n'est lancée que par `serverStart` et `complete` | `NetTimedAction.start`, `perform` |
| L'état allumé voyage et se sauvegarde avec l'objet ; le modèle posé d'une arme sans `WorldStaticModel` est son modèle d'arme | `InventoryItem.save`, `load`, `setActivated`, `isEmittingLight` ; `HandWeapon.getStaticModel` |
| Lumière ajoutée par le Lua, gardée seulement en mémoire | `IsoCell.addLamppost`, `removeLamppost` (`lamppostPositions`), `IsoLightSource` |
| Le son d'allumage d'un objet ne joue que s'il est chez un joueur de cet ordinateur | `InventoryItem.playActivateDeactivateSound`, `playSoundOnPlayer` |
| … et jamais pour une arme en 42.23 : `HandWeapon` a ses propres méthodes, pour la lampe fixée à l'arme (0.2.12 : `character:playSound` du nom donné par l'objet) | `HandWeapon.playActivateSound`, `playDeactivateSound`, `InventoryItem.getSoundByID` |
| Un son de fichier baisse à partir de `distanceMin`, 10 cases d'origine | `GameSoundScript`, `GameSoundClip.distanceMin` |
| Un son de fichier ne suit pas le réglage de volume du jeu, sauf par le volume propre au son | `FMODManager.channelGroupInGameNonBankSounds`, `GameSound.setUserVolume`, `SystemDisabler.setEnableAdvancedSoundOptions` |
| Modèle, état allumé et `modData` sauvegardés | `HandWeapon.save`, `InventoryItem.save` |
| Prise en main du katana | `media/scripts/generated/models_weapons.txt` (`Katana`), `media/models_X/weapons/2handed/Katana.x` |
| Un son de script `loop = true` boucle, même en `.wav` | `GameSoundScript.Load`, `FMODSoundEmitter$FileSound.tick` |
| Volume d'un son en cours, pour ce joueur | `CharacterSoundEmitter.setVolume`, `FMODSoundEmitter.setVolume`, `FMODSoundEmitter$Sound.getVolume` |
| Arrêt d'un son : par identifiant envoyé aux autres joueurs, par nom non | `FMODSoundEmitter.stopSound` (`sendStopSound`), `FMODSoundEmitter.stopSoundByName` |
| Triche « Invisible » : sons du personnage coupés | `CharacterSoundEmitter.playSound` |
| Butin : chaque objet tiré séparément, poids ≈ % par tirage ; listes tirées par les pièces | `ItemPickerJava.doRollItemInternal`, `getActualSpawnChance` ; `media/lua/server/Items/Distributions.lua`, `ProceduralDistributions.lua` |
| Recette de la cellule : `flags[ItemCount]`, fonction `OnCreate(recette, personnage)` | `InputScript`, `CraftRecipeData.luaCallOnCreate` |
| Recettes connues sans livre (`NeedToBeLearn` absent = faux) | `CraftRecipe.Load` |
| Durée de journée par défaut : 1 h 30 | `SandboxOptions` (`DayLength` = 4), `media/lua/shared/Sandbox/*.lua` |
| Rareté du butin des préréglages (Apocalypse : armes 0,6, autres 0,8) | `media/lua/shared/Sandbox/Apocalypse.lua` |
| Fonctions Lua de base de Kahlua (sans `next`) | `se/krka/kahlua/stdlib/BaseLib`, `stdlib.lua` |
| 0.2.5 — Allumer / éteindre en multijoueur : le serveur pose l'état reçu après le seul contrôle `canBeActivated`, puis le relaie aux joueurs proches ; chez eux, le jeu le pose sur l'objet tenu par ce joueur et joue le son, sans toucher au modèle ; sur le serveur, `syncItemActivated` envoie l'état au seul joueur qui tient l'objet | `SyncItemActivatedPacket.processServer`, `processClient`, `getItem`, `isConsistent` ; `LuaManager$GlobalObject.syncItemActivated` |
| 0.2.5 — Un joueur qui arrive, ou qui revient à portée, redemande les données de l'autre joueur ; le serveur renvoie les objets tenus en entier (sa copie, modèle compris) puis leur état allumé | `PlayerPacket.processClient` (`PlayerDataRequest`), `PlayerDataRequestPacket.processServer`, `GameServer.sendPlayerConnected`, `syncActivatedItems`, `EquipPacket.write`, `parse` ; `HandWeapon.save`, `load` (`weaponSprite`) |
| 0.2.5 — Chez un joueur, `getOnlinePlayers()` rend les joueurs connus de ce client ; `resetEquippedHandsModels` refait le modèle en main de tout personnage qui a un modèle | `LuaManager$GlobalObject.getOnlinePlayers`, `GameClient.getPlayers` ; `IsoGameCharacter.resetEquippedHandsModels` |
| 0.2.6 — `syncItemModData` (sur le serveur) envoie le paquet à tous les joueurs proches du porteur ; chez un joueur, la lecture du paquet cherche l'objet dans le conteneur du porteur sans vérifier qu'il existe (l'erreur Java de l'essai local du 05/12/2026) | `LuaManager$GlobalObject.syncItemModData` (`INetworkPacket.sendToRelative`) ; `SyncItemModDataPacket.parse` (`ContainerID.getContainer`, `ItemContainer.getItemWithID`) |
| 0.2.6 — `sendServerCommand(joueur, module, commande, table)` ne fait rien hors du serveur et n'envoie qu'à la connexion de ce joueur ; `getItemById` cherche aussi dans les sacs | `LuaManager$GlobalObject.sendServerCommand`, `GameServer.sendServerCommand` (`PlayerToAddressMap`, `UdpEngine.getActiveConnection`) ; `ItemContainer.getItemById` |
| Modèles de code suivis : actions B42, son suivi par identifiant, options du joueur | `ISConnectCarBatteryToChargerAction.lua`, `ISHandcraftAction.lua`, `PZAPI/ModOptions.lua` |
| Une phrase absente dans la langue du joueur reste en anglais ; `ES_MX`, `ES_CL` et `AR` n'ont pas de langue de base (d'où la copie de `ES`) ; `Mod.json` traduit la description du `mod.info` dans la liste des mods ; un `language.json` dans un mod remplacerait la langue du jeu (le mod n'en a pas) | `Translator.forLanguageStack`, `Translator.tryFillMapFromFile`, `Translator.readModTranslation` (appelé par `ChooseGameInfo.readModInfoAux`), `LanguageFile` (clé `base`), `Languages.loadTranslateDirectory` ; `media/lua/shared/Translate/*/language.json` (aucun n'a de `base`) |
| Le jeu charge lui-même ses polices selon la langue ; la police chinoise (la même que pour le chinois traditionnel, « Noto Sans TC », 15 862 caractères) n'a pas une partie des caractères simplifiés, qui ne sont pas dessinés | `TextManager.Init`, `TextManager.getFontFilePath`, `AngelCodeFont.render` ; `media/fonts/CN/fonts.txt`, `media/fonts/CN/1x/zomboidSmallChinese.fnt`, `media/fonts/RU/fonts.txt` |
| Noms du jeu repris dans les traductions (objets, compétences, artisanat, options, « option de partie ») et registre de chaque langue (tutoiement, guillemets, point décimal) | `media/lua/shared/Translate/ES/`, `PTBR/`, `RU/`, `CN/` (`ItemName.json`, `IG_UI.json`, `Sandbox.json`, `UI.json`, `ContextMenu.json`) |

## Autres mods de la série (liens en jeu)

| Lien | Vérifié dans |
|---|---|
| La caisse K-7 de Knox Visitor donne 1 ou 2 cellules de sabre à rayons quand ce mod est actif | dépôt Knox Visitor : `KV_SiteServer.lua` (`FRIEND_CELLS`, `addFriendCells`) |
| La Lame du Visiteur a la même touche par défaut (apostrophe) ; chaque mod n'allume que l'arme tenue | dépôt Knox Visitor : `KV_BladeClient.lua` (`addKeyBind`) ; ce mod : `PSB_Client.lua` |
| Knox Ray Generator n'accepte pas la cellule du sabre (il peut alimenter le chargeur de batterie : ce serait un générateur sans fin) ; il est un générateur du jeu (`IsoGenerator`) | dépôt Knox Ray Generator : `RGEN_Core.lua`, `RGEN_Server.lua` |

## Documentation et outils de la communauté

| Source | Rôle pour ce mod |
|---|---|
| [Umbrella](https://github.com/PZ-Umbrella/Umbrella) (42.22.2) | API Lua du jeu pour l'éditeur (extension EmmyLua de VS Code, via `.emmyrc.json`, non versionné). Les méthodes, fonctions et événements appelés par le mod y existent tous (vérifié par leur nom, v0.1.6 : `getCurrentUses`, `setHitFloorSound`, `getBattery`, `OnGameStart` compris ; v0.2.5 : `getOnlinePlayers`, `IsoPlayer:isLocalPlayer`, `IsoGameCharacter:resetEquippedHandsModels`, `HandWeapon:setWeaponSprite`). |
| [PZ-API-Docs](https://pz-wiki-modding.github.io/PZ-API-Docs/) et [pz-scripts-data](https://github.com/PZ-Wiki-Modding/pz-scripts-data) | clés des scripts : toutes celles du mod existent ; `KnockdownMod` (copié du katana), obsolète et sans effet, est retiré depuis la 0.1.6 (données 42.21.0 ; le site affiche la 42.22.2) |
| [ZomboidDecompiler](https://github.com/demiurgeQuantified/ZomboidDecompiler) | téléchargé, jamais lancé (dépôt archivé) |

Umbrella, PZ-API-Docs et ZomboidDecompiler sont téléchargés sur la machine de l'auteur, dans un dossier `tools/`
non versionné (à re-télécharger depuis les liens ci-dessus). PZwiki bloque la lecture automatique : il n'a pas servi
de source.

## Mods d'autres auteurs étudiés

Aucun.

## Outils

| Outil | Rôle |
|---|---|
| `make_model.py`, `make_assets.py`, `preview_model.py` | modèles, textures, icônes, affiche, sons ; rendu d'un modèle `.x` (texture lissée) |
| `texkit.py`, `icone.py`, `rendu3d.py` | constructeur de la 0.2.1 : uv vraiment dépliées et texture peinte texel par texel (matière, usure, crasse par occlusion ambiante, grain) ; icône en pixel art tirée du modèle (même méthode que l'icône de la Lame du Visiteur de Knox Visitor) ; petit moteur de rendu |
| `pz_style.py` (et son guide `style-pz.md`) | mesure l'esprit graphique du jeu (couleurs sourdes, pas de fluo ni de blanc pur, grain, usure) en comparant une texture, une icône ou un rendu aux fichiers du jeu 42.22.2 ; a servi à la peinture de la 0.2.1 |
| `dev/test_saber.lua`, `dev/test_sol.lua`, `dev/hum_variants.py` | bancs d'essai hors jeu (le second avec ses mutations), mesures des sons |
| `pz_where.py` | « Où le trouver » : listes de butin → pièces → villes, rues, coordonnées |
| `loot_chance.py` | chance exacte par meuble (choix de la liste, catégorie de l'objet, préréglage *Apocalypse*) |
| `pz_map.py` | cartes de la documentation, dessinées d'après les fichiers de carte du jeu |
| `png_tools.py` | icônes agrandies sans flou |
| `check_readme.py` | contrôle des README et de `docs/` (sections, images, liens, objets cités, butin, longueur, vouvoiement) |
| `serie_sync.py` | bandeau commun de la série Knox dans les deux README, et ses vignettes (`docs/images/serie/`) |
| `check_translations.py` | contrôle des traductions : dans chaque langue, mêmes clés, paramètres (`%1`, `%%`) et balises que EN, JSON valide sans clé en double, textes restés en anglais, caractères absents des polices du jeu (`--game`) |

`pz_style.py`, `pz_where.py`, `loot_chance.py`, `pz_map.py`, `png_tools.py`, `check_readme.py`, `serie_sync.py` et
`check_translations.py` sont les outils de documentation de l'auteur (skill Claude Code `pz-mod-docs`, rangé hors de
ce dépôt).

## Recherches

- **Histoire de la série** (2026-12-01) : la bible de l'histoire de la série Knox et sa relecture, faites par des
  agents et validées par l'auteur (hors dépôt). Elles fixent la règle des textes : une seule promesse des années 50
  et deux constructeurs (les bricoleurs et les visiteurs), rien de repris d'un film, d'une série, d'un livre ou d'un
  jeu. Les textes de la 0.2.3 en viennent.
