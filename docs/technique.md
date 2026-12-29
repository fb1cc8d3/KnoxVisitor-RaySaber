# Comment ça marche — détail technique

Ce que fait le mod, mécanisme par mécanisme, avec le code du jeu vérifié pour chaque point (jeu 42.22.2, sauf
mention contraire). Les fichiers du mod sont décrits dans [developper.md](developper.md), le multijoueur dans
[multijoueur.md](multijoueur.md), les bancs d'essai dans [essais.md](essais.md). L'historique de chaque point
(version, essais en jeu) est dans le [CHANGELOG](../CHANGELOG.md).

En une phrase : le sabre est une arme « allumable » du jeu ; le mod garde la charge de la cellule dans le
sabre, la fait baisser quand la lame est allumée, change le modèle 3D, les dégâts et les sons selon que
la lame est allumée ou non, et descend à presque rien la santé d'un zombie touché lame allumée, juste avant
que le jeu retire les dégâts : le jeu le tue alors lui-même.

## Allumé / éteint

Le sabre a `ActivatedItem = true` dans son script : le jeu lui donne le menu *Allumer / Éteindre* et, allumé en
main, une lumière (portée 5, force 0,8 ; couleur blanc chaud fixée par le jeu). Le mod remplace ce menu pour le
sabre afin de vérifier la cellule (vérifié : `ISInventoryPaneContextMenu.onActivateItem`,
`IsoGameCharacter$TorchInfo` ; lumière vérifiée en jeu, v0.1.3).

## Modèle, dégâts, sons

`applyState` (`PSB_Core.lua`) change le modèle 3D (`setWeaponSprite` : poignée seule ou poignée + lame), les
dégâts, le critique, les dégâts aux portes et aux arbres et les sons de coup (y compris le coup porté à un zombie
au sol, depuis la 0.1.6). En multijoueur, chaque joueur refait aussi le modèle du sabre que tient un autre joueur
(0.2.5, voir [multijoueur.md](multijoueur.md)). Le modèle et l'état allumé sont sauvegardés (vérifié :
`HandWeapon.save`, `InventoryItem.save` ; vérifié en jeu, v0.1.2 : une partie quittée sabre allumé le retrouve
allumé).

Valeurs (`PlasmaSaber.STATS`, `PSB_Core.lua`), à comparer au katana du jeu (`media/scripts/generated/items/weapon.txt`) :

| | Éteint | Allumé | Katana du jeu |
|---|---|---|---|
| Dégâts | 0,2 – 0,4 | 8,5 (× option *Multiplicateur de dégâts du sabre*) | 8 |
| Chance de critique | 5 % | 40 % | 35 % |
| Dégâts aux portes / aux arbres | 1 / 0 | 15 / 10 | 8 / 1 |
| Dégâts des coups critiques | × 4 | × 4 | × 6 |
| Solidité | 20, s'use 1 coup sur 40 | 20, s'use 1 coup sur 40 | 10, s'use 1 coup sur 15 |
| Sons | ceux du tuyau en plomb | mouvement, coups, coups au sol : sons de lame du mod (le reste : tuyau en plomb) | |

Le minimum et le maximum sont égaux depuis la 0.2.13, comme pour le katana : tenue à une main, une arme à deux mains dont les deux
diffèrent (7 à 10 jusque-là) frappe presque dix fois moins fort, au hasard (mesuré en jeu le 29/12/2026 : 0,4 à 6 par coup, contre
6 pour le katana ; un katana réglé à 7 et 10 fait pareil). À 8,5, chaque coup à une main fait environ 6,5.

Dans les deux états : arme à deux mains (*Armes tranchantes longues*), jusqu'à 3 cibles par coup (si l'option du jeu
*Armes multi-coups*, `MultiHitZombies`, est cochée : elle ne l'est qu'en Outbreak et Rising ; sinon une seule), poids 1,2,
s'accroche comme un couteau (`PSB_Items.txt`).

## Prise en main

Le modèle est construit dans le repère du katana du jeu (`Katana.x`) et reprend ses points d'attache : le sabre se
tient et frappe comme un katana (vérifié en jeu, v0.1.0).

## Sabre allumé posé au sol (0.2.1)

Vu en jeu le 2026-12-04 (0.2.5, solo) : la lame reste allumée au sol, la lueur s'allume, et revient après un
rechargement de la partie (détail au CHANGELOG).

1. Le jeu éteint ce qu'on pose. *Poser* et *Placer l'objet* (un objet tenu) passent par l'action
   `ISUnequipAction`, avec la raison `"drop"` ou `"place"` (`ISInventoryPaneContextMenu.dropItem`,
   `ISPlace3DItemCursor.lua`). Son `start()` éteint tout objet allumé, avec le son et l'envoi au serveur ; son
   `complete()` éteint toute arme qui s'allume (vérifié : `ISUnequipAction.lua`). Avant la 0.2.1, le mod
   éteignait aussi lui-même un sabre allumé qui quittait les mains (`PSB_Client.lua`).
2. Le jeu n'éclaire pas avec un objet posé. La lumière d'un objet allumé ne vient que des mains et des objets
   accrochés au personnage (vérifié : `IsoPlayer.getActiveLightItem`, `getTorchStrength`,
   `IsoGameCharacter$TorchInfo`). Un objet au sol ne fait que des mises à jour de chaleur, de pluie et de
   liquides (vérifié : `IsoWorldInventoryObject.update`, `InventoryItem.shouldUpdateInWorld`).
3. Ce que fait le mod. `PSB_Drop.lua` (fichier partagé) garde la lame allumée pour le sabre tenu en main et ces
   deux raisons seulement. Dans `start()`, il refait ce que fait le jeu (texte de l'action, barre à zéro) sans
   éteindre. Après le `complete()` du jeu, il rallume la lame, met le modèle à lame et note l'heure de jeu dans le
   sabre (`modData.PSB_ground`). Sur un serveur, le jeu n'appelle que `complete()` d'une action (`serverStart`,
   puis `complete` : vérifié dans `NetTimedAction.start`, `perform`) : c'est là que l'heure est notée, là où le jeu
   décide. Depuis la 0.2.5, un sabre rangé, ou posé éteint, prend tout de suite le modèle sans lame.
4. L'état allumé, le modèle et l'heure voyagent avec l'objet posé (vérifié : `InventoryItem.save` / `load`
   écrivent `activated` ; `HandWeapon.save`). Pour une arme sans `WorldStaticModel`, le modèle posé est le modèle
   de l'arme (vérifié : `HandWeapon.getStaticModel`) : le sabre posé allumé garde sa lame.
5. La lueur, chez chaque joueur (`PSB_GroundGlow.lua`). Une fois par seconde, le mod regarde les cases à 12 cases
   au plus autour du joueur, au même étage. Pour chaque sabre posé allumé, avec une heure de pose et une charge
   estimée au-dessus de 0, il ajoute une petite lumière blanc chaud de rayon 2 sur sa case : `IsoLightSource` et
   `getCell():addLamppost()`, comme les éclairs de Knox Visitor (`KV_ClientFX.lua`). Il y en a 6 au plus, les plus
   proches. Une lumière est retirée (`removeLamppost`) quand le sabre est ramassé, éteint ou vide, trop loin, ou
   que sa case n'est plus chargée. Ces lumières ne sont gardées qu'en mémoire (vérifié : `IsoCell.addLamppost`,
   liste `lamppostPositions` jamais sauvegardée).
6. La charge. Chaque joueur calcule ce qui reste sans rien envoyer : la charge de la cellule, moins les minutes
   passées au sol divisées par la durée d'une cellule (`PlasmaSaber.currentCharge`). Le temps de jeu est le même
   pour tous. Le mod ne retire vraiment la charge que là où le jeu décide (solo, serveur) :
   - dans la seconde réelle qui suit le ramassage, pour un sabre éteint dans l'inventaire d'un joueur (0.2.10,
     `PlasmaSaber.settleStowed`, `OnTick`), et sinon à la minute de jeu suivante. Avant, un sabre ramassé puis rangé
     dans un meuble avant cette minute (jusqu'à 60 s réelles sur un serveur dont la journée dure 24 h) gardait son
     heure de pose : le temps passé dans le meuble, lame éteinte, était retiré à la cellule ;
   - plus tôt si on frappe ou si on retire la cellule.

   L'heure est alors effacée, et la lame s'éteint si la cellule est vide (`PlasmaSaber.settleGround`) ; sur un
   serveur, la charge réglée part au seul porteur (0.2.6, voir « La cellule »). Un sabre ramassé allumé, rangé
   dans l'inventaire, est éteint par le joueur, comme un sabre rangé.
7. Un sabre tombé sans *Poser* ni *Placer l'objet* (par exemple à la mort du personnage) n'a pas d'heure de pose :
   il n'éclaire pas. Il s'éteint, et prend le modèle sans lame, en solo comme en multijoueur (0.2.10 : sur un serveur,
   il gardait son modèle à lame jusqu'au ramassage).
8. Banc d'essai : `dev/test_sol.lua` (voir [essais.md](essais.md)).

## Modèle 3D, texture et icône (refaits en 0.2.1)

1. `make_model.py` construit la poignée (`Saber.x`) et la poignée avec sa lame (`SaberLit.x`) dans le même repère
   qu'avant, avec les mêmes pièces aux mêmes endroits : les points d'attache de `PSB_Models.txt` (`Bip01_Prop2`,
   `world`) restent bons (vérifié : même boîte autour de chaque modèle, au dixième de millimètre près).
2. Avant la 0.2.1, la texture était une palette : chaque couleur dépendait seulement de l'orientation de la face.
   Maintenant, chaque pièce a sa propre place dans la texture, à l'échelle (`texkit.py`, 330 pixels par mètre pour
   la poignée dans une texture de 128 x 128), et elle est peinte pixel par pixel : acier rayé, caoutchouc usé aux
   nervures peintes, laiton terni, crasse dans les creux (occlusion ambiante), grain.
3. La lame est une lumière : cœur clair et chaud, halo pâle, jamais de blanc pur. En jeu, la texture d'un modèle
   est éclairée par la scène (elle n'émet pas de lumière) : c'est la lumière du jeu, tenue en main, qui éclaire
   autour (voir « Allumé / éteint »).
4. Maillage allégé : 508 triangles éteint et 688 allumé, au lieu de 2 016 et 2 304 (12 côtés au lieu de 16, faces
   cachées retirées ; les neuf bagues noires de moins de 2 mm de relief deviennent un manchon de caoutchouc aux
   nervures peintes). Les armes du jeu en ont le plus souvent de 80 à 558, et 936 au plus.
5. L'icône est dessinée en pixel art à partir du modèle allumé (`icone.py`) : 3 ou 4 tons par matière pris dans la
   texture, contour sombre de 1 pixel, pas de pixel à moitié transparent. `icon.png` (64 x 64, l'image du mod dans
   le menu Mods) est cette icône agrandie deux fois, sans flou.
6. Chaque image est mesurée par `pz_style.py` (skill `pz-mod-docs`), qui la compare aux fichiers du jeu
   (couleurs, pixels fluo, blanc pur, grain, aplats) : le sabre allumé au sol passe de 80 à 99 sur 100 ; toutes les
   mesures sont dans le CHANGELOG de la 0.2.1.
7. La cellule (0.2.4) prend le style du sabre : corps d'acier usé, bagues de caoutchouc noir, borne de laiton,
   fenêtre de verre ambré ; son maillage reste celui de la pile du jeu (`WorldItems/Battery`).

## La cellule

Une fois insérée, elle n'existe plus comme objet : sa charge (de 0 à 1) est gardée dans les données du sabre
(`modData.PSB_cell`), et une cellule identique est recréée quand on la retire. Insérer et retirer sont des actions
du Build 42 dont la fonction `complete()` fait le travail, en solo comme sur un serveur (modèle suivi :
`ISConnectCarBatteryToChargerAction`). Vérifié en jeu, v0.1.2. Depuis la 0.2.10, l'insertion retire la cellule du
conteneur où elle est : sur un serveur, l'action cherche la cellule par son numéro, sacs compris, et une cellule
glissée dans un sac juste avant y restait alors que le sabre était chargé (cellule en double, vu au banc le
26/12/2026).

En multijoueur, c'est le serveur qui tient la charge (insertion, retrait, consommation, temps passé au sol) et qui
l'envoie au seul joueur qui porte le sabre (0.2.6, `PlasmaSaber.sendCharge`) : `sendServerCommand`, commande
`charge` (numéro de l'objet, cellule ou non, type de cellule, charge, heure de pose au sol, numéro
d'envoi depuis la 0.2.13), que le jeu n'envoie que
depuis le serveur et qu'à la connexion de ce joueur (vérifié : `LuaManager$GlobalObject.sendServerCommand`,
`GameServer.sendServerCommand`). Chez lui, `PSB_Client.lua` la reçoit (`OnServerCommand`) et
`PlasmaSaber.receiveCharge` l'écrit dans son exemplaire du sabre, cherché par son numéro dans l'inventaire, sacs
compris (vérifié : `ItemContainer.getItemById`), et seulement si c'est bien le sabre. Jusqu'à la 0.2.5, le mod
utilisait `syncItemModData`, que le jeu envoie à tous les joueurs proches (vérifié :
`LuaManager$GlobalObject.syncItemModData` → `INetworkPacket.sendToRelative`) : l'essai multijoueur local du
05/12/2026 a montré une charge fausse chez l'autre joueur et, chez un joueur qui ne connaissait pas le porteur, une
erreur Java en lisant le paquet (`NullPointerException` dans `SyncItemModDataPacket.parse`, qui cherche l'objet dans
le conteneur du porteur sans vérifier qu'il existe ; vue chez le deuxième joueur, dans la première partie de
l'essai du matin seulement). Les autres joueurs n'ont pas besoin de la charge : l'état allumé / éteint leur arrive
toujours (`syncItemActivated`). Vu en jeu (0.2.6, essai local du 05/12/2026 après-midi) : la charge arrive au
porteur après le retrait et l'insertion d'une cellule, plus aucune erreur `SyncItemModDataPacket` ✅ ; la
décharge au fil du temps et le sabre posé, vus depuis (18 et 28/12/2026) ✅.

Une cellule trouvée hors d'un magasin n'est pas forcément pleine : 4 fois sur 10, le jeu tire sa charge au hasard
(vérifié : `ItemPickerJava.doRollItemInternal`, `DrainableComboItem.randomizeUses`, contrôle `isShop`). En magasin,
elle est pleine. Une cellule fabriquée sort à 25 % (`PlasmaSaberRecipes.OnCreateCell`).

## Un coup de lame allumée tue un zombie (option, depuis la 0.1.7)

Vu en jeu (0.1.7 le 2026-11-29, 0.2.5 le 2026-12-04 : 6 zombies tués d'un coup chacun).

1. Un zombie a jusqu'à 3,8 de santé (vérifié : `IsoZombie.resetForReuse`), et le jeu réduit encore les dégâts d'un
   coup avant de les retirer (`IsoGameCharacter.processHitDamage`,
   `CombatManager.applyGlobalDamageReductionMultipliers`) : même 8,5 de dégâts ne tuent pas toujours.
2. `OnWeaponHitCharacter` arrive avant que le jeu retire les dégâts (vérifié : `IsoGameCharacter.Hit`, puis
   `processHitDamage`, qui ne lit pas la santé, et `hitConsequences`). Si l'arme est le sabre **allumé**
   (`isActivated()`) **avec de la charge** (depuis la 0.2.5 : `PlasmaSaber.currentCharge`, temps passé allumé au
   sol compris) et la cible un zombie vivant, le mod note sa santé et la met à 0,0001 (`setHealth`). Le jeu retire
   ensuite ses dégâts, ramène la santé à 0 et tue le zombie lui-même : compté dans les zombies tués,
   `OnZombieDead`, et en multijoueur c'est le serveur qui tue (vérifié : `IsoGameCharacter.applyDamage`,
   `IsoGameCharacter.hitConsequences`). Le mod n'appelle jamais `Kill` : pas de double mort.
3. À l'image suivante (`OnTick`), un zombie encore vivant avec la santé laissée par le mod est un coup dont le jeu
   a ignoré les dégâts (zombie invulnérable, par exemple : `CombatManager.applyDamage`) : le mod lui rend sa santé.
   La santé est un nombre à virgule du jeu (float) : 0,0001 revient en Lua comme 0,0000999…, d'où une petite marge.
4. Le coup mortel est posé **avant** la consommation du coup : le coup qui vide la cellule et éteint la lame tue
   encore.
5. Option désactivée : la lame allumée fait ses dégâts normaux (8,5, × *Multiplicateur de dégâts du sabre*).
   Avec l'option, ce multiplicateur ne change rien contre les zombies ; il compte encore contre les joueurs.
6. **Le compte du joueur en multijoueur (0.2.8)** : quand le jeu du joueur n'applique pas lui-même le coup, c'est
   le serveur qui tue et compte le zombie (`getZombieKills()`) ; le jeu du joueur ne reçoit ce compte qu'à la
   connexion (`ConnectedPacket`) : l'écran du personnage (« Zombies tués ») oubliait ces zombies jusqu'à la
   reconnexion (banc pz-modkit du 2026-12-09, au milieu de 45 zombies : 3 sur le serveur, 1 chez le joueur ; en
   20 coups ailleurs, le jeu comptait lui-même). À l'image suivante, si le zombie est mort, le serveur envoie
   au tueur son compte (`PSB.sendKills`, commande `kills`) et son jeu le pose avec `setZombieKills` s'il est plus
   grand (`PSB.receiveKills`, `PSB_Client.lua`). En solo, le jeu compte lui-même.
7. Banc d'essai : `dev/test_saber.lua` (voir [essais.md](essais.md)).

## Consommation

Chaque minute de jeu (`EveryOneMinute`), une lame allumée et tenue en main perd 1/240 de charge par minute écoulée
(option *Durée d'une cellule*). Depuis la 0.2.9, c'est le temps écoulé depuis l'appel d'avant où la lame était déjà
allumée (une minute au premier appel, dix au plus) : un serveur dont le temps va vite saute des appels (mesuré le
18/12/2026 : 93,9 % des minutes à ×40 sur un serveur dédié, 94,4 % chez l'hôte d'une partie hébergée, 100 % en
solo), et la cellule y durait plus longtemps ; débit vu juste depuis, dans les trois modes ✅. De plus, chaque personnage touché (`OnWeaponHitCharacter`, déclenché une fois par cible) en retire 0,5 %
(option *Charge utilisée par coup*). Vérifié en jeu, v0.1.1 et v0.1.2. À 10 % : message « Cellule faible » ; à 0 % :
« Cellule épuisée » et la lame s'éteint (`PSB_Client.lua`, `watchCharge`). Sur un serveur, la charge part au seul
porteur par pas de 1 % et à 0 % (0.2.6, voir « La cellule »).

## Chargeur de batterie

Son menu propose les objets qui ont le tag `base:carbattery` et ne sont pas pleins : la cellule a ce tag. À chaque
image, `IsoCarBatteryCharger.update` calcule la nouvelle charge (1/6 par heure de jeu, depuis sa dernière mise à
jour) puis l'arrondit **vers le bas** en nombre entier d'« utilisations » (au plus 1 / `UseDelta`). Jusqu'à la
0.1.5, la cellule n'en avait que 200 : à 60 images/s avec la journée de 1 h 30, le gain d'une image valait 0,0025
utilisation, ramené à 0 par l'arrondi : la cellule ne se rechargeait pas tant que le joueur restait à côté. Depuis
la 0.1.6 elle en a 10 millions (`UseDelta = 0.0000001`) : 123 utilisations par image, l'arrondi ne coûte presque
rien (le banc d'essai simule une heure de charge depuis 25 % : 41,60 % au lieu de 41,67 %). Une batterie de voiture
du jeu (100 000 utilisations) ne se charge, elle, que jusqu'à environ 74 images/s. L'heure de la dernière mise à
jour est sauvegardée : les heures passées loin du chargeur (zone plus chargée par le jeu) comptent au retour, s'il
y a encore du courant à ce moment ; sinon le chargeur s'éteint et ces heures sont perdues (vérifié : bytecode de
`IsoCarBatteryCharger.update`, `save` et `load` ; ⏳ pas encore vu en jeu). Courant : un générateur à portée, ou le
secteur à l'intérieur d'une pièce. Vu en jeu le 2026-11-29 : la cellule monte de 94 à 97 % en une minute réelle.

## Le menu du chargeur (0.1.8)

Le jeu range la cellule sous *Brancher une batterie de voiture* et propose *Retirer la batterie*
(`ISWorldObjectContextMenu.handleCarBatteryCharger`). Après le jeu (événement `OnFillWorldObjectContextMenu`), le
mod renomme ces choix pour la cellule (*Brancher une cellule de sabre à rayons*, *Retirer la cellule*) ; s'il y a
aussi des batteries de voiture, les cellules sortent de leur liste dans un choix à part. Les actions restent celles
du jeu (`PSB_Charger.lua`). Vu en jeu le 2026-11-29 ; le cas « cellule et batterie de voiture ensemble » ✅ le
2026-12-29 (serveur dédié : chaque objet dans sa liste, branché puis retiré, vu par les deux joueurs).

## Erreur du jeu au clic droit près d'un chargeur (0.1.8)

Le chargeur posé est un objet sans image propre (`IsoCarBatteryCharger` est créé avec un sprite nil et se dessine
lui-même) ; au clic droit, le menu des « entités » du jeu lit `getSprite():getName()` sur chaque objet de la case
(`ISEntityUI.CanOpenWindowFor`, `ISEntityUI.lua:342`, appelé par `ISContextEntity.lua:18`) : erreur
`attempted index: getName of non-table` à chaque clic droit (vu en jeu le 2026-11-29, 18 fois), avec ou sans ce
mod. Le mod répond « non » pour un objet sans image avant le jeu (qui plantait de toute façon sur lui) ; rien
d'autre ne change. Vu en jeu le 2026-11-29 : 0 erreur au lieu de 18.

## Cellules d'avant la 0.1.6

Le jeu sauvegarde le nombre d'utilisations d'un objet, pas son pourcentage (vérifié : `InventoryItem.save`,
`DrainableComboItem.getCurrentUsesFloat`) : une ancienne cellule à 50 % (100 utilisations sur 200) paraîtrait vide.
Le mod la reconnaît (1 à 200 utilisations, sans la marque `PSB_v` qu'il met sur les cellules qu'il crée) et lui
rend sa charge quand on l'insère, quand on la branche sur le chargeur (il enveloppe
`ISConnectCarBatteryToChargerAction:complete`, et marque la cellule), quand la case d'un chargeur où elle est déjà
posée est chargée (`LoadGridsquare`, que le jeu déclenche après avoir remis les objets de la case dans le monde et
avant leur première mise à jour : `IsoChunk.doLoadGridsquare` ; le chargeur est dans les « objets spéciaux » de la
case, gardés par `IsoGridSquare.save` et `load`), ou, en solo, quand le personnage la porte à l'ouverture de la
partie (`OnGameStart`). Vérifié par le banc d'essai ; ⏳ pas en jeu.

Effet de bord rare : une cellule neuve dont le jeu a tiré la charge au hasard entre 1 et 200 utilisations sur
10 millions (2 chances sur 100 000) est prise pour une ancienne et reçoit jusqu'à 100 %.

## Bourdonnement

Le son `PSB_Hum` a `loop = true` : il boucle tout seul, même si c'est un fichier `.wav` (vérifié :
`GameSoundScript.Load`, `FMODSoundEmitter$FileSound.tick` ; vérifié en jeu, v0.1.2). Son volume est réglé par
`emitter:setVolume(id, v)`, qui ne vaut que pour ce joueur (vérifié : `FMODSoundEmitter.setVolume`,
`FMODSoundEmitter$Sound.getVolume`). Depuis la 0.1.6, il est arrêté par son identifiant (`emitter:stopSound(id)`),
qui prévient aussi les autres joueurs en multijoueur ; l'arrêt par nom ne le fait pas (vérifié :
`FMODSoundEmitter.stopSound`, `sendStopSound` ; ✅ arrêté aussi chez l'autre joueur, 28/12/2026).

## Triche « Invisible » du mode debug

Elle coupe tous les sons du personnage : `CharacterSoundEmitter.playSound` renvoie 0 pour un personnage invisible.
Depuis la 0.1.7, le bourdonnement est alors joué sur un émetteur libre du monde qui suit le joueur
(`IsoWorld.getFreeEmitter`, `BaseSoundEmitter.setPos`, `playSoundImpl`, son local seulement) : on l'entend même en
invisible (vu en jeu, 0.1.8 et 0.2.5). Les autres sons du personnage (coups dans le vide, allumage) restent coupés
par la triche ⏳.

## Butin

`PSB_Loot.lua` ajoute le sabre et la cellule aux listes du jeu (`ProceduralDistributions`) au chargement
(`OnPreDistributionMerge`), avec un poids multiplié par l'option de butin, puis recalcule si l'option de la
sauvegarde est différente (`OnInitGlobalModData`). Le jeu tire chaque objet d'une liste séparément : un poids *p*
donne environ *p* % de chances par tirage, multiplié par le réglage de rareté de sa catégorie (*Armes de mêlée*
pour le sabre, *Autres* pour la cellule) ; la cellule, contrairement au sabre, gagne un bonus dans les zones pleines
de zombies si l'option du jeu le prévoit (nul avec *Apocalypse*). Chaque meuble choisit d'abord une liste parmi
plusieurs : un meuble de laboratoire tire `TestingLab` une fois sur trois environ (vérifié :
`ItemPickerJava.rollProceduralItemInternal`, `doRollItemInternal`, `getActualSpawnChance` ; ⏳ butin pas encore vu
en jeu). Les chances par meuble et les adresses : [ou-trouver.md](ou-trouver.md).

| Objet | Liste du jeu | Poids |
|---|---|---|
| Sabre à rayons | `TestingLab` (laboratoires) | 0,5 |
| Sabre à rayons | `ArmyStorageElectronics` (électronique de l'armée) | 0,3 |
| Sabre à rayons | `PawnShopGunsSpecial` (prêteurs sur gages) | 0,5 |
| Sabre à rayons | `ComicStoreCounter` (comptoir des magasins de BD) | 0,2 |
| Cellule de sabre à rayons | `TestingLab` | 3 |
| Cellule de sabre à rayons | `ArmyStorageElectronics` | 2 |
| Cellule de sabre à rayons | `CrateElectronics`, `ElectronicStoreMisc`, `RadioFactoryComponents` | 1 chacune |

Jusqu'à la 0.1.5, le mod utilisait `LaboratoryLockers`, une liste qu'aucune pièce ne tire (`Distributions.lua`) :
rien n'apparaissait dans les laboratoires.

## Ce que le mod change dans le jeu de base

Aucun fichier du jeu n'est remplacé. Le mod ajoute ses objets aux listes de butin sans en retirer. Il enveloppe
sept fonctions du jeu ; pour tous les autres objets, il rend la main à la version du jeu :

| Fonction du jeu | Fichier du mod | Ce que le mod fait |
|---|---|---|
| `ISInventoryPaneContextMenu.onActivateItem` | `PSB_Client.lua` | menu *Allumer / Éteindre* : pour le sabre seulement, vérifie la cellule et la charge |
| `ISEquipWeaponAction:perform` | `PSB_Client.lua` | appelle toujours le jeu ; retient le sabre équipé, pour que changer de prise (autre main, deux mains) ne l'éteigne pas (0.2.10) |
| `ISUnequipAction:start` | `PSB_Drop.lua` | sabre allumé tenu en main, posé ou placé : refait le `start()` du jeu sans éteindre la lame |
| `ISUnequipAction:complete` | `PSB_Drop.lua` | appelle toujours le `complete()` du jeu, puis rallume la lame posée et note l'heure ; sabre rangé ou posé éteint : modèle sans lame |
| `ISConnectCarBatteryToChargerAction:complete` | `PSB_CellActions.lua` | convertit d'abord une ancienne cellule, puis appelle le jeu |
| `ISFixAction:complete` (0.2.9) | `PSB_CellActions.lua` | réparation d'un sabre : appelle toujours le jeu, puis rend la cellule de chaque sabre consommé |
| `ISEntityUI.CanOpenWindowFor` | `PSB_Charger.lua` | répond « non » pour un objet sans image (le chargeur posé), sinon le jeu |

## Retirer le mod d'une partie

Le jeu ne peut plus créer un objet dont le script a disparu : à la lecture de la sauvegarde, il saute ses octets,
écrit une ligne dans le journal et l'objet est perdu (vérifié : `InventoryItem.loadItem`,
`InventoryItemFactory.CreateItem`). Les sabres et les cellules disparaissent donc de la partie.

## Options de partie dans une ancienne sauvegarde

Au chargement d'une sauvegarde, le jeu ne change que les options qu'elle contient : une option ajoutée depuis garde
sa valeur par défaut (vérifié : `SandboxOptions.load` ; le mod prend aussi « activée » si la valeur manque,
`PlasmaSaber.oneHitKill`). Une partie d'avant la 0.1.7 reçoit donc *Un coup de lame allumée tue un zombie*
activée (⏳ pas testé en jeu).

## Langues

- Une phrase absente dans la langue du joueur reste en anglais (`Translator.forLanguageStack`).
- L'espagnol du Mexique, du Chili et d'Argentine (`ES_MX`, `ES_CL`, `AR`) ne reprend pas `ES` tout seul : la langue de secours d'une
  langue est la clé `base` de son `language.json` (`LanguageFile`), et ces trois langues n'en ont pas. D'où la copie
  de `ES` dans `ES_MX`, `ES_CL` et `AR`. Le russe n'est pas copié en ukrainien ni le chinois simplifié en chinois
  traditionnel.
- `Mod.json` traduit la description dans la liste des mods (`Translator.readModTranslation`, appelé par
  `ChooseGameInfo.readModInfoAux`) ; sans clé `name`, le nom reste « Knox Ray Saber ». Un `language.json` dans un
  mod remplacerait la langue du jeu (`Languages.loadTranslateDirectory`) : le mod n'en a pas.
- Le jeu prend lui-même ses polices russe et chinoise (`TextManager.Init`, `TextManager.getFontFilePath`). Sa
  police chinoise (la même que pour le chinois traditionnel, « Noto Sans TC », 15 862 caractères) n'a pas tous les
  caractères simplifiés : ceux qui manquent ne s'affichent pas (`AngelCodeFont.render`), dans le mod comme dans
  les textes du jeu ; aucun caractère du mod ne manque en plus (⏳ à voir en jeu).

## Lua du jeu

Le jeu utilise Kahlua, un Lua 5.1 incomplet : il n'a pas `next()`, par exemple. Le mod n'utilise que des fonctions
présentes (vérifié : `se/krka/kahlua/stdlib/BaseLib`, `stdlib.lua`).

## Réparation

Clic droit sur le sabre abîmé > *Réparer Sabre à rayons* > 3 *Pièces électroniques* ou 1 *Sabre à rayons*, avec
Électricité 4 (`PSB_Fixing.txt`, bloc `fixing` déclaré dans le module `Base`, comme le jeu). La réparation peut
rater (l'infobulle donne la chance de succès). Un sabre **cassé** ne se répare plus (règle du jeu).

Réparer avec un autre sabre **détruit** un sabre, et c'est le jeu qui choisit lequel (`FixingManager.fixItem`,
Java) : le premier sabre de l'inventaire après celui qu'on répare, même celui qu'on tient allumé (vu en jeu). Sa
cellule disparaissait avec lui. Depuis la 0.2.9, `ISFixAction:complete` est enveloppé (`PSB_CellActions.lua`) : le
mod note les sabres à cellule de l'inventaire, laisse le jeu réparer, puis rend une cellule identique (charge,
marque `PSB_v`) pour chaque sabre disparu, y compris le sabre réparé si une réparation ratée le casse. Vu en jeu le
18/12/2026 ✅ : serveur dédié, partie hébergée (invitée), solo ; réparation avec 3 pièces électroniques (8 → 15 sur
20) et avec un sabre (8 → 11).

## Durées avec la journée par défaut

Journée par défaut : 1 h 30 réelle (`DayLength` = 4). Une cellule pleine tient 240 minutes de jeu lame allumée,
soit 15 minutes réelles. Sur le chargeur : 6 heures de jeu de 0 à 100 % (22 minutes réelles), 4 h 30 pour une
cellule fabriquée, qui sort à 25 % ; environ 4 % par quart d'heure de jeu.

## Limites connues

| Problème | Ce qui se passe | Correction proposée |
|---|---|---|
| Multijoueur pas encore essayé à deux | écrit pour les serveurs dédiés et les parties hébergées, vérifié par `dev/test_sol.lua` et par un essai local réel le 05/12/2026 (serveur dédié et deux jeux sur un même Mac : la charge partait à tous les joueurs proches, corrigé en 0.2.6 et vu en jeu le même jour) et par la campagne du 18/12/2026 (banc de pz-modkit : dédié, hébergé, solo ; trois défauts corrigés en 0.2.9), jamais joué à plusieurs ; risques dans [multijoueur.md](multijoueur.md#risques-connus) | un essai à deux (« Héberger » + un deuxième ordinateur) |
| Ancienne cellule rangée ailleurs | une cellule d'avant la 0.1.6 qui n'est ni sur le personnage à l'ouverture de la partie ni sur un chargeur (meuble, sol, véhicule) s'affiche presque vide dans les menus du jeu jusqu'à ce qu'on l'insère dans le sabre ou la branche ; elle retrouve alors sa charge | — |
| Cellule neuve presque vide (très rare) | une cellule trouvée dont le jeu a tiré la charge au hasard entre 1 et 200 utilisations sur 10 millions (2 chances sur 100 000) est prise pour une ancienne et reçoit jusqu'à 100 % | — |
| L'armoire à fusils du prêteur sur gages | n'existe qu'à un endroit de la carte (Louisville) | à décider |
| Couleur de la lumière | blanc chaud, fixée par le jeu pour les lumières tenues en main ; la lueur au sol (0.2.1) est un blanc chaud choisi par le mod | — |
| Sabre posé vidé au sol (0.2.1) | la lueur s'éteint quand la charge estimée arrive à 0, mais le modèle garde sa lame jusqu'à ce qu'on le ramasse (la charge est alors mise à 0 et la lame s'éteint) | éteindre aussi le modèle au sol : demanderait au serveur de surveiller les sabres posés |
| Sabre allumé glissé des mains dans un meuble ou un coffre | la lame reste allumée dans le meuble (le mod n'éteint que le sabre qu'on ramasse ou qu'on range par l'action du jeu) ; elle ne consomme rien, et s'éteint quand le sabre revient sur un joueur | — |
| Sabre allumé passé du sol à un meuble sans être pris en main (0.2.1) | le temps passé dans le meuble compte comme du temps au sol jusqu'à ce qu'un joueur le reprenne ; pas de lueur dans le meuble | — |
| Lueur au sol (0.2.1) | cherchée à 12 cases au plus autour du joueur, au même étage, 6 lumières au plus ; elle peut apparaître jusqu'à une seconde après la pose | — |
| Triche « Invisible » du mode debug | le bourdonnement s'entend, mais pas les coups dans le vide ni l'allumage (sons du personnage coupés par le jeu) | — |
