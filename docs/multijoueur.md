# Multijoueur

**État : des essais locaux réels, pas encore d'essai à deux** (⏳, versions 0.2.1 à 0.2.9). Le 05/12/2026, un essai
multijoueur local réel de la 0.2.5 (un serveur dédié local et deux jeux sur un même Mac, jeu 42.22.2) a montré que
la charge du sabre partait à tous les joueurs proches : charge fausse chez l'autre joueur, et une erreur Java chez
un joueur qui ne connaissait pas le porteur. Corrigé en 0.2.6 (la charge part au seul porteur), essayé l'après-midi
même dans la même installation : la charge arrive au porteur, plus aucune erreur `SyncItemModDataPacket` en 30
minutes de jeu environ, aucune erreur Lua du mod ✅. Pas vus : la charge chez l'observateur, la décharge au fil du
temps, le sabre posé au sol (⏳).

Campagne du 18/12/2026 (banc de pz-modkit, jeu 42.23.0 : serveur dédié à deux joueurs, partie hébergée, solo ;
essais filmés) : trois défauts corrigés en 0.2.9 (actions de cellule en file, décharge sur un serveur rapide,
cellule perdue à la réparation) ; vus aussi : la décharge au fil du temps et la cellule vidée jusqu'au bout (lame
éteinte chez le porteur et chez l'autre joueur), la lame allumée vue par l'autre joueur, un coup qui tue compté des
deux côtés, les recettes chez une invitée ✅. Détail au CHANGELOG.

Le mod est écrit pour marcher sur un serveur dédié comme dans une partie hébergée, selon les règles du multijoueur
du Build 42 (qui exécute quoi, qui fait autorité). Le banc `dev/test_sol.lua` simule le côté joueur et le côté
serveur (sabre posé au sol ; depuis la 0.2.5, le sabre des autres joueurs et les contrôles du serveur ; depuis la
0.2.6, la charge envoyée au porteur) : voir [essais.md](essais.md). Les risques connus sont listés plus bas. Le
détail des mécanismes, avec leurs preuves : [technique.md](technique.md).

Pour les joueurs, rien ne change : tout le monde doit avoir le mod, à la même version (`modversion` dans
`mod.info`). Depuis la 0.2.5, chacun voit la lame du sabre allumé que tient un autre joueur (avant : une poignée
sans lame). Depuis la 0.2.6, la charge du sabre ne part plus qu'au joueur qui le porte.

## Qui exécute quoi

| Quoi | Qui l'exécute | Ce qui se passe à plusieurs |
|---|---|---|
| Allumer / éteindre (menu, touche) | le joueur qui tient le sabre (`client/`) | l'état allumé est envoyé au serveur, qui le relaie aux joueurs proches (`syncItemActivated`). Le jeu ne pose que l'état (et, jusqu'à la 42.22, jouait le son) : il ne change pas le modèle (vérifié : `SyncItemActivatedPacket.processServer`, `processClient`). Celui qui tient le sabre refait son modèle, ses dégâts et ses sons (`applyState`) ; le serveur refait ceux de sa copie à la minute de jeu suivante ⏳ |
| Le sabre tenu par un autre joueur (0.2.5) | chaque joueur (`client/`), pour les sabres que tiennent les autres | jusqu'à la 0.2.4, l'autre joueur voyait une poignée sans lame dans les mains de celui qui avait allumé son sabre (et la lame restait après l'extinction s'il l'avait pris déjà allumé). Depuis la 0.2.5, deux fois par seconde, chaque joueur donne au sabre tenu par un autre joueur le modèle de son état (`PlasmaSaber.watchRemote`, `PSB_Client.lua` : `getOnlinePlayers()`, puis `applyState`, qui ne refait rien tant que l'état ne change pas), comme la Lame du Visiteur de Knox Visitor. Un joueur qui arrive plus tard, ou qui revient à portée, reçoit le sabre en entier, avec l'état et le modèle de la copie du serveur, qui peut avoir une minute de retard (vérifié : `PlayerPacket.processClient` → `PlayerDataRequest` → `GameServer.sendPlayerConnected` : `EquipPacket`, `syncActivatedItems`) : le bon modèle suit en une demi-seconde. Vérifié par `dev/test_sol.lua` ⏳ |
| Un coup de lame allumée tue un zombie | le serveur et chaque joueur (`shared/`) : l'événement de coup arrive chez celui qui frappe, sur le serveur et chez les joueurs proches | le serveur applique les dégâts et tue le zombie (`die()`), puis envoie sa mort aux joueurs. Chez un joueur, le jeu ignore les dégâts d'un zombie qu'il ne contrôle pas : le mod lui rend sa santé à l'image suivante, et la mort du serveur le tue quand même (vérifié : `IsoGameCharacter.hitConsequences`, `IsoZombie.hitConsequences`, `DeadCharacterPacket.processClient`, `IsoGameCharacter.dieNetwork`). Depuis la 0.2.5, il faut aussi de la charge (`PlasmaSaber.currentCharge`) : sur le serveur, un sabre « allumé » vide ou sans cellule (client modifié : le serveur pose l'état allumé reçu après le seul contrôle `canBeActivated`) ne tue pas d'un coup et ne consomme rien. Le jeu d'un joueur normal n'allume jamais un sabre sans charge ⏳ |
| Consommation de la cellule (chaque minute, chaque coup), extinction à 0 % | le serveur (et le solo) | la charge est envoyée au seul joueur qui porte le sabre, par pas de 1 % et à 0 % (`PlasmaSaber.sendCharge`, depuis la 0.2.6 : voir la ligne suivante) ; le joueur éteint alors sa lame. Depuis la 0.2.9, le serveur retire le temps vraiment écoulé : il saute des appels d'`EveryOneMinute` quand le temps va vite (93,9 % à ×40). Vu en jeu le 18/12/2026 : débit juste à ×40, cellule vidée, lame éteinte chez tous ✅. Depuis la 0.2.5, un sabre allumé sans cellule (client modifié) est éteint par le serveur à la minute, et le joueur qui le tient en est prévenu (`syncItemActivated`) ⏳ |
| Charge envoyée au porteur (0.2.6) | le serveur l'envoie (`shared/`, `PlasmaSaber.sendCharge`) ; le porteur l'écrit (`client/`, `PlasmaSaber.receiveCharge`) | jusqu'à la 0.2.5, la charge (cellule, charge, heure de pose au sol) partait par `syncItemModData`, que le jeu envoie à tous les joueurs proches du porteur (vérifié : `LuaManager$GlobalObject.syncItemModData` → `INetworkPacket.sendToRelative`). Essai local du 05/12/2026 : chez l'autre joueur, la charge restait fausse (100 % pendant que le serveur comptait 97 %, puis 33 % contre 0 %), et un joueur qui ne connaissait pas le porteur (administrateur invisible) pouvait faire une erreur Java en lisant le paquet (`NullPointerException` dans `SyncItemModDataPacket.parse`, qui cherche l'objet dans le conteneur du porteur sans vérifier qu'il existe ; vue chez le deuxième joueur, dans la première partie de l'essai du matin seulement). Depuis la 0.2.6, le serveur envoie la charge au seul porteur par `sendServerCommand` (commande `charge` : numéro de l'objet, cellule, type de cellule, charge, heure de pose ; vérifié : `GameServer.sendServerCommand` vers la seule connexion de ce joueur, rien hors du serveur). Chez lui, `OnServerCommand` la reçoit et `receiveCharge` l'écrit dans son sabre, cherché par son numéro dans l'inventaire, sacs compris (`ItemContainer.getItemById`), et seulement si c'est bien le sabre. L'état allumé / éteint part toujours à tous (`syncItemActivated`). Vérifié par `dev/test_sol.lua` ; ✅ en jeu (essai local du 05/12/2026 après-midi : retrait d'une cellule vide puis insertion d'une pleine, le sabre du porteur reçoit `charge = 1` en quelques secondes ; plus d'erreur `SyncItemModDataPacket`) ; ⏳ la décharge au fil du temps, le sabre posé |
| Insérer / retirer la cellule | action du Build 42 dont `complete()` tourne sur le serveur | le serveur crée ou retire les objets et prévient le joueur (`sendAddItemToContainer`, `sendRemoveItemFromContainer`) ; la charge part au seul porteur (`PlasmaSaber.sendCharge`, depuis la 0.2.6 ; avant, `syncItemModData`). ✅ vu en jeu (0.2.6, essai local du 05/12/2026), une action à la fois (voir les risques connus) |
| Cellule fabriquée à 25 % | le serveur | `syncItemFields` ⏳ |
| Chargeur de batterie | le jeu (serveur) | rien de propre au mod ⏳ |
| Bourdonnement | le joueur qui tient le sabre (`client/`) | `emitter:playSound` est relayé aux voisins ; arrêt par identifiant, envoyé aux autres (`sendStopSound`) ✅ (0.2.12) |
| Bruits d'allumage et d'extinction (0.2.12) | le joueur qui tient le sabre (`PlasmaSaber.playLit`) | `character:playSound` est relayé aux voisins ✅ |
| Volume du bourdonnement, touche | chaque joueur, pour lui | les autres entendent le bourdonnement au volume de base ; à 0, le son n'est pas joué et personne ne l'entend |
| Lumière de la lame | chaque joueur | lumière d'un objet tenu en main allumé, calculée par le jeu ⏳ |
| Poser le sabre allumé (0.2.1) | `start()` chez le joueur, `complete()` sur le serveur | la lame reste allumée des deux côtés ; le serveur note l'heure de pose dans le sabre, qui part au sol avec l'objet et arrive chez tous les joueurs, avec son modèle à lame. Depuis la 0.2.5, la copie du serveur prend aussi le modèle **sans** lame dès qu'un sabre éteint est posé ou rangé (`PSB_Drop.lua`), et chaque minute pour chaque sabre porté (sac, ceinture) : un sabre éteint puis posé ne montre plus sa lame au sol chez les autres ⏳ |
| Lueur d'un sabre posé allumé (0.2.1) | chaque joueur (`client/`), pour lui | chacun allume sa propre petite lumière, pour ses sabres et ceux des autres ; rien n'est envoyé ⏳ |
| Charge usée au sol (0.2.1) | estimée chez chaque joueur ; retirée par le serveur au ramassage | le serveur retire la charge à la minute qui suit le ramassage (ou au premier coup, ou en retirant la cellule) et l'envoie au seul porteur (`PlasmaSaber.sendCharge`, depuis la 0.2.6 ; avant, `syncItemModData`) ⏳ |
| Réparer avec un autre sabre (0.2.9) | `complete()` : en solo, ou sur le serveur | le jeu choisit le sabre consommé (`FixingManager.fixItem`) ; le mod rend sa cellule au joueur (`sendAddItemToContainer`). Vu en jeu le 18/12/2026 : dédié, hébergé (invitée), solo ✅ |
| Modèle, texture et icône (0.2.1) | chaque joueur, depuis ses propres fichiers du mod | chacun voit la peinture de sa version du mod : tout le monde doit avoir la même version pour voir la même chose. Rien ne passe par le réseau ⏳ |
| Butin | le serveur (`server/`, sous `if not isClient()`) | les meubles se remplissent sur le serveur |
| Conversion des anciennes cellules | là où le jeu décide (solo, serveur) | à l'insertion, au branchement sur le chargeur et au chargement de la case d'un chargeur ; à l'ouverture de la partie, en solo seulement (`OnGameStart` ne part pas sur un serveur) |

## Pour l'administrateur du serveur

- `Mods=PlasmaSaber` dans `Zomboid/Server/<nom du serveur>.ini` et `WorkshopItems=3851404615` ;
- les options de partie sont dans `Zomboid/Server/<nom du serveur>_SandboxVars.lua`, table `PlasmaSaber`
  (`OneHitKill = true`, `CellLifeMinutes = 240`, `HitCost = 0.5`, `DamageMultiplier = 1.0`,
  `LootMultiplier = 1.0`), ou dans les options de partie à la création du serveur ;
- anti-triche : rien à régler (le mod ne déplace pas les joueurs et ne change pas leur vitesse) ;
- identifiants des objets (commandes d'administrateur) : `PlasmaSaber.PlasmaSaber` (Sabre à rayons) et
  `PlasmaSaber.SaberCell` (Cellule de sabre à rayons).

## Risques connus

Lus dans le code du mod et du jeu, ⏳ à vérifier à plusieurs :

- un joueur qui contrôle le zombie retire lui aussi les dégâts de sa copie (sans la tuer). Si le serveur ignorait
  ce coup alors que ce joueur l'applique, sa copie resterait à 0 de santé, vivante, jusqu'à ce que le serveur la
  corrige ;
- sur le serveur, les dégâts de la lame allumée ne sont recalculés qu'à la minute de jeu suivante
  (`EveryOneMinute`) : juste après l'allumage, avec l'option « Un coup de lame allumée tue un zombie » désactivée,
  les premiers coups pourraient y compter comme lame éteinte. Avec l'option activée, le coup tue quand même (le mod
  regarde si la lame est allumée, pas ses dégâts) ;
- la conversion des anciennes cellules à l'ouverture de la partie ne se fait qu'en solo ;
- le volume du bourdonnement ne change que ce que vous entendez, sauf à 0 : le son est arrêté pour tous ; l'arrêt du bourdonnement chez les autres joueurs
  n'est pas vérifié ;
- ✅ corrigé en 0.2.9 : « Retirer la cellule » puis « Insérer une cellule » mis en file d'un coup, la seconde action
  était annulée. Le `complete()` du serveur retire la cellule avant que l'action ne finisse chez le joueur ;
  `isValid()`, appelé là à chaque image, revérifiait la cellule, arrêtait l'action, et `stop()` vidait la file. Une
  action commencée chez le joueur ne revérifie plus que le sabre. Vu le 18/12/2026 : les deux actions finissent
  (dédié, hébergé, solo) ;
- sabre posé allumé (0.2.1) : le jeu doit envoyer l'heure de pose (`modData`) avec l'objet posé, comme il envoie
  son état allumé. Si ce n'était pas le cas, les autres joueurs ne verraient pas la lueur : à vérifier à deux.

## Tester à plusieurs

1. Menu principal > **Héberger** (un vrai serveur, mais l'hôte est administrateur et l'anti-triche est coupé), avec
   le mod coché ; lancer le jeu en `-debug` pour avoir les lignes `[PlasmaSaber]`.
2. Un deuxième ordinateur rejoint la partie, avec les mêmes fichiers du mod (copiés dans son `Zomboid/mods/` ou son
   `Zomboid/Workshop/` s'il n'est pas abonné au Workshop). L'essai du 05/12/2026 s'est fait seul, avec un serveur
   dédié local et deux jeux sur le même ordinateur.
3. À vérifier : l'autre joueur voit la lame **apparaître** à l'allumage et **disparaître** à l'extinction (0.2.5), et
   sa lumière ; il entend le bourdonnement puis son arrêt ; un joueur qui rejoint la partie pendant que le sabre est
   allumé le voit allumé ; l'autre s'éloigne loin (par exemple 200 cases), le sabre change d'état, il revient : il
   voit le bon modèle ; éteindre puis poser tout de suite : au sol, une poignée sans lame chez les deux ; un coup de
   lame allumée tue le zombie chez les deux, compté une seule fois ; éteint, le sabre reste faible ; la charge
   baisse chez celui qui frappe, la lame s'éteint à 0 %, et chez l'autre joueur, aucune erreur
   `SyncItemModDataPacket` dans `console.txt` (0.2.6) ; insérer et retirer la cellule ; le chargeur ; un sabre
   posé allumé la nuit : l'autre joueur voit la lame et la lueur au sol ; le ramasser : la charge baisse du temps
   passé au sol.
4. Lire `~/Zomboid/console.txt` sur chaque ordinateur ; sur l'hôte lancé avec `-debug`, le journal du serveur
   hébergé (`coop-console.txt`, d'après le plan d'essai de la 0.2.5) doit montrer les lignes
   `[PlasmaSaber] state on…` / `state off…` du serveur.

Les plans d'essai détaillés de la 0.2.5 (cinq cas numérotés) et de la 0.2.6 (la charge chez le porteur et chez
l'autre joueur) sont dans le [CHANGELOG](../CHANGELOG.md).
