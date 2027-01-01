# Essais

Les bancs d'essai hors jeu, ce qui a été vu en jeu et ce qui reste à essayer. Les résultats de chaque version,
avec leur date, sont dans le [CHANGELOG](../CHANGELOG.md) : ce fichier ne les recopie pas.

## Bancs d'essai hors jeu

Les fonctions du jeu y sont simulées d'après son code (42.22.2) : ils vérifient la logique du mod, pas le jeu.

| Banc | Ce qu'il vérifie | Lancer (depuis la racine du dépôt) |
|---|---|---|
| `dev/test_saber.lua` | insertion, allumage, coups, épuisement, retrait, rangement, recettes ; un coup de lame allumée tue un zombie (santé 0,5 à 3,8, dégâts minuscules, 3 zombies d'un coup, coup ignoré, dernier coup de la cellule, sabre éteint, autre arme, joueur touché, côté joueur du multijoueur, option désactivée) ; chargeur simulé image par image ; anciennes cellules ; menu du chargeur ; noms affichés (Ray Saber / Sabre à rayons, plus de « plasma »), vouvoiement des textes français, mêmes clés dans les 8 dossiers de langue, nom « Knox Ray Saber » des pages d'options, identifiants gardés. Doit finir par « ALL OK ». Lua 5.3 ou plus récent (`string.pack`, pour la santé en float du jeu) | `lua dev/test_saber.lua mod/Contents/mods/PlasmaSaber/42/media` |
| `dev/test_sol.lua` | sabre posé allumé (0.2.1) : lueur (case, rayon 2, blanc chaud, plafond de 6, retrait), heure de pose, charge estimée, règlement au ramassage (une seule fois), rangement, sabre tombé sans heure ; en solo, chez un joueur et sur un serveur ; depuis la 0.2.5, le multijoueur (sabre des autres joueurs, joueur arrivé plus tard ou revenu à portée, contrôles du serveur : pas de coup mortel sans charge, sabre sans cellule éteint à la minute) ; depuis la 0.2.6, la charge envoyée par le serveur au seul porteur (`sendServerCommand`, et non plus `syncItemModData`) et écrite chez lui (objet inconnu ou autre objet ignorés) ; depuis la 0.2.9, les actions de cellule en file (le serveur finit avant le joueur), les minutes sautées par un serveur rapide, la réparation avec un sabre à cellule ; depuis la 0.2.10, la cellule prise dans un sac et le sabre rangé aussitôt ramassé, la minute qui passe pendant la pose. 27 scénarios. Doit finir par « ALL OK ». Lua 5.4 ou plus récent | `lua dev/test_sol.lua` |
| `dev/test_sol.lua --mutations` | casse exprès le code du mod de 106 façons (heure pas notée, mauvais rythme, charge retirée deux fois, lueur d'un sabre vide, surveillance qui tourne en solo, coup mortel sans charge, charge envoyée à tous les joueurs proches ou écrite dans un autre objet, cellule revérifiée par le joueur, une minute par appel, cellule perdue à la réparation…) : chacune doit faire échouer le banc | `lua dev/test_sol.lua --mutations` |
| `dev/test_reglages.lua` | réglages gardés (0.2.11) : `ModOptions.ini` vidé, collé, sain, copie plus vieille que le fichier du jeu, premier lancement ; touche prise au bon endroit au moment d'accepter ; puis 7 versions cassées du mod, toutes attrapées |
| `dev/test_volume.lua` | (0.2.12) les 10 sons du mod suivent le réglage *Volume des sons* du jeu, et eux seuls ; puis 5 versions cassées du mod, toutes attrapées |

Autres contrôles faits à chaque version : `luac -p` sur tous les fichiers Lua, JSON des traductions valides,
`check_translations.py` et `check_readme.py` (outils du skill `pz-mod-docs`, voir [developper.md](developper.md)).

## Essais en jeu

Comment : partie lancée avec `-debug`, où le mod écrit des lignes `[PlasmaSaber]` dans `~/Zomboid/console.txt`
(et `~/Zomboid/Logs/`) ; réglages de triche du mode debug dans `~/Zomboid/Lua/CheatPanel.ini` (la triche
« Invisible » coupe les sons du personnage) ; vidéos et retours du joueur (sons, lumière). Tous les essais faits
jusqu'ici sont en solo, avec le jeu 42.22.2, sauf l'essai multijoueur local réel du 05/12/2026, matin et après-midi
(un serveur dédié local et deux jeux sur un même Mac), et la campagne du 18/12/2026 (banc de pz-modkit : serveur
dédié à deux joueurs, partie hébergée, solo ; jeu 42.23.0 ; essais filmés).

**Vu en jeu** (version et date au CHANGELOG) :

| Point | Version |
|---|---|
| le mod se charge, traductions FR/EN, options de partie lues ; chargé avec les autres mods de la série Knox, sans erreur | 0.1.0, 0.2.1 |
| prise en main comme le katana, lame visible en main, zombies qui tombent | 0.1.0 |
| insérer, retirer, remettre la cellule : la charge est gardée | 0.1.2 |
| baisse de charge lame allumée ; 0,5 % par coup ; extinction en quittant les mains | 0.1.1, 0.1.2 |
| partie quittée sabre allumé, puis rechargée : il revient allumé | 0.1.2 |
| le bourdonnement boucle tout seul ; les sons du mod (allumage, bourdonnement, coups, extinction) plaisent au joueur | 0.1.2, 0.1.3 |
| lumière de la lame allumée, la nuit dans une chambre | 0.1.3 |
| un coup de lame allumée tue un zombie | 0.1.7, 0.2.5 |
| bourdonnement entendu avec la triche « Invisible » | 0.1.7, 0.2.5 |
| cellule branchée sur le chargeur, menu « Brancher une cellule de sabre à rayons », la cellule se recharge (quelques %) ; plus d'erreur au clic droit près du chargeur | 0.1.8 |
| sabre allumé posé au sol : la lame reste, la lueur s'allume, s'éteint au-delà de 12 cases et revient ; partie rechargée : il brille toujours | 0.2.5 |
| essai multijoueur local (serveur dédié et deux jeux sur un même Mac) : ❌ la charge partait à tous les joueurs proches (charge fausse chez l'autre joueur, erreur Java `SyncItemModDataPacket` chez un joueur qui ne connaissait pas le porteur) ; corrigé en 0.2.6 | 0.2.5 |
| même essai, l'après-midi : la charge arrive au porteur (cellule vide retirée, cellule pleine mise : `charge = 1` chez lui en quelques secondes) ; plus aucune erreur `SyncItemModDataPacket` en 30 minutes de jeu environ ; aucune erreur Lua du mod. ⚠️ « Retirer la cellule » puis « Insérer une cellule » mis en file d'un coup : la seconde action est annulée (une à la fois marche) | 0.2.6 |
| campagne du 18/12/2026 (banc de pz-modkit ; dédié, hébergé, solo) : « Retirer » puis « Insérer » en file (❌ en 0.2.8, corrigé) ; décharge à ×40 (❌ trop lente sur un serveur, corrigé) ; cellule vidée jusqu'au bout, lame éteinte chez tous ; la touche ; la lame allumée vue par l'autre joueur ; un coup tue un zombie, compté chez le joueur et sur le serveur ; recettes (cellule à 25 %, sabre sans cellule) ; réparation avec des pièces et avec un sabre (❌ cellule perdue, corrigé) | 0.2.9 |
| 28/12/2026 (banc de pz-modkit, 42.23.0 ; solo, dédié, hébergé ; son de chaque jeu enregistré) : un bruit à l'allumage, à l'extinction et au rangement, chez les deux joueurs ; cellule retirée et mise, charge basse, coup ; le bourdonnement s'arrête aussi chez l'autre joueur ; volume du jeu à 0, 2 et 8 suivi ; le raté baisse avec la distance et ne s'entend plus à 8 cases | 0.2.12 |
| 28/12/2026 au soir (banc de pz-modkit, 42.23.0) : sabre lâché allumé, ramassé puis rangé en caisse : charge gardée (❌ avec une connexion lente avant la correction, revu ✅ en solo, dédié et hébergé, le message d'extinction retardé de 3 s) ; laissé 15 s au sol, la lame reste et la cellule s'use ; sabre rangé sous la 0.2.9 avec son heure de pose : 80 % gardés ; « charge » lue à l'envers ignorée, cellule fantôme corrigée par le serveur (dédié, hébergé) | 0.2.13 |
| 29/12/2026 (banc de pz-modkit, 42.23.0 ; dédié, hébergé, solo) : le serveur frappe fort 0,1 s après l'allumage (❌ 0,8 à 3,2 s avant) ; à une main, « un coup tue » décochée, 6 à 7 par coup sur un serveur (❌ 0,4 à 6 au hasard avant) ; coup sur un autre joueur, 17 (❌ 0,33 avant, dédié) ; zombie en gilet, armure à 100 : mort et reste mort dans tous les jeux (❌ il revivait) ; option cochée, un coup tue ; chargeur avec une cellule et une batterie de voiture ensemble (dédié) | 0.2.13 |
| 01/01/2027 (banc de pz-modkit, 42.23.0 ; solo, dédié, hébergé) : l'icône de la cellule sur *Insérer une cellule* et *Retirer la cellule* (❌ aucune icône avant, corrigé) | 0.2.14 |

**Pas encore vu en jeu** (⏳) :

- une partie à deux **personnes** : le multijoueur n'a été essayé qu'avec deux jeux sur un même Mac ;
- les langues espagnole, portugaise, russe et chinoise ;
- l'aspect du modèle, de la texture et de l'icône du sabre (0.2.1) en main, au sol, de jour et de nuit ; l'icône et
  la texture de la cellule (0.2.4) ;
- les noms « Knox Ray Saber » (liste des mods, pages d'options) et les textes des 0.2.2 et 0.2.3 ;
- le curseur *Volume du bourdonnement de la lame* ;
- une heure de jeu entière sur le chargeur (+17 % attendus), les heures passées loin du chargeur ;
- les anciennes cellules (d'avant la 0.1.6) ;
- le butin (laboratoires compris) ;
- le sabre accroché à la ceinture ;
- une partie d'avant la 0.1.7 qui reçoit l'option « Un coup de lame allumée tue un zombie » activée ;
- un « Résistant » tué d'un coup, un coup qui touche 3 zombies ;
- avec Knox Visitor : les 1 ou 2 cellules de la caisse K-7 (le mod se charge sans erreur avec lui, mais ce lien n'a
  pas encore été vu en jeu).
