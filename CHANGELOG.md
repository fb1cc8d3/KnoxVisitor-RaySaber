# Journal des versions

Légende des tests en jeu : ✅ vérifié · ❌ problème · ⏳ pas encore testé

## 0.2.14 — 2027-01-01

**Les lignes *Insérer une cellule* et *Retirer la cellule* du menu du sabre n'avaient pas d'icône.** Elles montrent
maintenant celle de la cellule.

### Technique
- `getTexture("Item_PSB_SaberCell")` rend `nil` : l'image d'un mod ne se trouve que par son chemin depuis `media/`, même
  quand un objet l'affiche déjà comme icône. Seules les images du jeu se trouvent par leur nom court (mesuré sur 42.23.0).
  `PSB_Client.lua` cherche maintenant `media/textures/Item_PSB_SaberCell.png`.
- Trouvé par le contrôle `texture-short-name` de pz-modkit 0.5.176.
- Essai hors jeu `dev/test_saber.lua` : l'icône des deux lignes est vérifiée par son chemin. Avec l'ancien appel, le banc échoue.

### Tests en jeu
- ✅ 01/01/2027, 42.23.0, solo, serveur dédié (bob) et partie hébergée (admin) : *Insérer une cellule* puis, la cellule
  mise, *Retirer la cellule (100 %)* montrent l'icône de la cellule (32x32), vue à l'image. Aucune erreur Lua.

## 0.2.13 — 2026-12-28

**Sur un serveur, une cellule retirée pouvait rester affichée dans le sabre jusqu'à la reconnexion.** Avec une mauvaise connexion,
le menu proposait *Retirer la cellule* et rien ne se passait. La cellule, elle, était bien revenue dans l'inventaire.

**Un sabre posé allumé, ramassé puis rangé ou reposé dans la seconde vidait sa cellule, lame éteinte.** Plus maintenant. Un sabre
rangé ainsi dans un meuble avec la version du Workshop (0.2.9) garde sa charge quand on l'en sort après la mise à jour.

**En solo, lâcher ou poser un sabre allumé jouait le bruit de la lame qui s'éteint**, alors qu'il reste allumé au sol. Plus maintenant.

**Sur un serveur, le sabre frappait comme une poignée éteinte pendant les trois premières secondes après l'allumage** : contre un joueur,
un animal ou une porte, et contre les zombies si « un coup de lame allumée tue » est décochée.

**Le sabre tenu à une main frappait presque dix fois moins fort que prévu, au hasard**, dans ces mêmes cas. Il frappe maintenant comme le
katana du jeu.

**Sur un serveur où l'armure des zombies peut tout arrêter** (*Défense maximum des armures de zombies* à 100), **un zombie en gilet
pare-balles touché par le sabre se relevait aussitôt.** Il meurt.

### Technique
- « Lâcher » : le jeu éteint le sabre, vide les mains (`OnEquipPrimary` part aussitôt), puis `PSB_Drop.lua` le rallume. Le bruit partait entre les
  deux ; `checkPlayer` laisse maintenant de côté un sabre qu'on est en train de poser (`PSB.isDropping`).
- Le jeu garantit qu'une commande arrive, pas que deux commandes arrivent dans l'ordre. « 42 % » et « sans cellule », envoyées coup
  sur coup par le serveur et lues à l'envers, laissaient au porteur l'état le plus vieux. Chaque envoi a maintenant un numéro, et
  un numéro dépassé est ignoré (`PSB.sendCharge`, `PSB.receiveCharge`).
- Si le serveur refuse d'insérer ou de retirer une cellule, il renvoie l'état du sabre : le menu se corrige tout seul.
- L'heure où le sabre a été posé allumé n'était effacée qu'une fois par seconde réelle. Elle l'est maintenant dès qu'il s'éteint ou
  quitte les mains, et quatre fois par seconde sur un serveur (`PSB.setLit`, `ISUnequipAction.complete`, `PSB.settleStowed`).
- Le serveur croyait la pose en cours pendant 5 secondes. Ramassé puis rangé avant, avec une mauvaise connexion, le sabre partait
  dans la caisse avec son heure. La pose est maintenant finie dès que plus personne ne porte le sabre.
- L'heure de pose porte une marque (`PSB_groundV`) : celle d'une vieille sauvegarde, sur un sabre éteint, est effacée sans rien retirer.
- Le serveur calcule les dégâts avec SA copie de l'arme, et l'allumage n'y change que l'état. Il règle maintenant les sabres en main quatre
  fois par seconde (`PSB.settleHands`), sauf un sabre allumé sans charge. Vu en jeu entre deux joueurs : 0,33 de dégâts avant, 17 après.
- Le jeu tire bien plus bas les dégâts d'une arme à deux mains tenue à une main, sauf si son minimum et son maximum sont égaux (katana : 8
  et 8). `PSB.STATS.on` passe de 7–10 à 8,5–8,5 : même moyenne à deux mains, environ 6,5 par coup à une main au lieu de 0,4 à 6.
- Mort donnée par le serveur (`PSB.killArmored`) : le zombie est d'abord retiré au joueur dont le jeu le fait bouger (`setOwner(nil)`,
  `setOwnerPlayer(nil)`). Sinon ce jeu renvoie l'état d'avant, et le zombie revit pour tous en un dixième de seconde.
- « Lâcher » annulé, puis « Déséquiper » dans les cinq secondes : le bruit d'extinction manquait (`PSB_Drop.lua`).
- Trouvé en jouant hors jeu des milliers de suites d'actions tirées au hasard, puis en frappant pour de vrai sur un serveur.
- Essai hors jeu `dev/test_sol.lua` : 106 mutations sur 106.

## 0.2.12 — 2026-12-28

**Le sabre s'allumait et s'éteignait sans bruit** depuis une mise à jour du jeu. Il siffle de nouveau, y compris quand on le range
allumé, une seule fois chez vous et chez les joueurs proches.

- **Les sons du mod suivent enfin le réglage *Volume des sons* du jeu.** Ils l'ignoraient : à 2 sur 10, ils arrivaient à
  pleine force, et même à 0 on les entendait. C'est un défaut du jeu, qui touche les sons de tous les mods. Ils se taisent
  maintenant à 0, et baissent avec le reste. À 8 sur 10, ils sont donc un peu moins forts qu'avant.
- **Des petits bruits s'entendaient très loin à pleine force : raté, cellule mise ou retirée, charge basse.**
  Ils portent maintenant à leur distance prévue.
- **Le sabre ne faisait aucun bruit quand on le rangeait à la ceinture**, ni quand on l'en décrochait. Il prend ceux d'une arme du jeu.
- **En chinois, plusieurs phrases disaient le contraire** : la police chinoise du jeu n'a pas le caractère « 没 » (« pas ») et ne
  dessine rien à sa place. « Pas de cellule » se lisait « il y a une cellule ». Ces textes emploient maintenant des mots qu'elle sait écrire.

### Technique
- `PlasmaSaber.playLit` joue le son nommé par l'objet (`getSoundByID`) avec `character:playSound`, qui l'envoie aux joueurs proches.
  En 42.23, le jeu ne joue plus le son `Activate` / `Deactivate` d'une arme : `HandWeapon` a ses propres
  `playActivateSound` et `playDeactivateSound`, qui ne servent que la lampe fixée à l'arme. « Déséquiper »
  éteint le sabre dans le jeu, sans passer par le mod : `PSB_Client.lua` joue alors le bruit manquant.
- Portée : le jeu affaiblit un son à partir de `distanceMin`, 10 cases d'origine. Un son réglé à 10 cases ou moins (`distanceMax`)
  n'était donc jamais affaibli. `distanceMin = 1` ajouté à 5 sons.
- Volume : `lua/client/PlasmaSaber/PSB_Volume.lua`. Le jeu joue un fichier `.wav` dans un groupe à part
  (`FMODManager.channelGroupInGameNonBankSounds`), dont il ne règle jamais le volume. On recopie le réglage dans le volume par son
  du jeu (`GameSound:setUserVolume`), qui ne compte que si `SystemDisabler.setEnableAdvancedSoundOptions(true)`. Le jeu
  remet cette option à faux en quittant la partie : son bouton *Advanced* ne doit pas apparaître dans les options (lu dans le code).
- `AttachSound` et `DetachSound` ajoutés au sabre : la barre rapide ne joue rien si l'objet n'en nomme pas.
- Nouvel essai hors jeu `dev/test_volume.lua` : 10 sons, 5 mutations sur 5.
- `dev/test_saber.lua` et `dev/test_sol.lua` : un bruit à l'allumage, un à l'extinction, « Déséquiper » compris.

### Tests en jeu
- 42.23.0, solo, serveur dédié à deux et partie hébergée, sans erreur Lua du mod : [docs/essais.md](docs/essais.md).

## 0.2.11 — 2026-12-28

**La touche et le volume choisis ne se perdent plus.** Il suffisait d'ouvrir les Options du jeu quand le mod n'était pas actif
(au menu principal, dans une partie ou sur un serveur sans lui) et de cliquer sur *Accepter* : au retour, la touche du sabre et le
volume du bourdonnement étaient ceux d'origine. C'est un défaut du jeu, qui touche tous les mods ; le sabre
garde maintenant sa propre copie de ses réglages.

**Volume du bourdonnement à 0** : l'infobulle disait que les autres joueurs l'entendaient toujours. À 0, le son n'est pas joué, et
personne ne l'entend ; l'infobulle et le README le disent.

**Zombies en gilet pare-balles, option du jeu *Défense maximum des armures de zombies* à 100** (85 d'origine) : la lame
allumée ne les tuait jamais au torse, même en vingt coups, sans rien dire. Un coup tue maintenant aussi ceux-là.

**« Jusqu'à 3 zombies par coup »** n'est vrai qu'avec l'option du jeu *Armes multi-coups*, qui est coupée en Apocalypse : sinon
c'est un seul. Les textes le disent.

### Technique

- `PSB_Core.lua` (`PSB.armorStops`, `PSB.killArmored`) : à 100, les dégâts du jeu valent 0, la santé descendue à presque rien ne passe
  pas à zéro, et le mod la rendait. Là où le jeu décide (solo, serveur), le mod tue. Un coup que le jeu ignore pour une autre raison
  garde ses dégâts : rien ne change. Essayé avec les vraies classes du jeu, sans fenêtre.
- Quand on accepte les Options sans le mod, le jeu (42.23) vide `ModOptions.ini` si aucun mod actif n'a de réglages
  (`MainOptions` ne l'a alors pas lu) ; sinon il y recolle les lignes des mods inactifs sans fin de ligne, et ne sait plus les
  relire. `PSB_Client.lua` (`readOptions`, `keepOptions`) garde sa propre copie, `PlasmaSaber_options.ini`, et relit les deux avant le jeu.
- `dev/test_reglages.lua` (nouveau) : fichier vidé, collé, sain, vieille copie ; 7 mutations sur 7.

### Tests en jeu

- ✅ Solo, 28/12/2026 (jeu 42.23.0, banc de pz-modkit, filmé) : touche et volume choisis et acceptés, puis une partie sans le
  mod où les Options sont acceptées (`ModOptions.ini` tombe à 0 octet), puis retour avec le mod sans relancer le jeu : les deux
  réglages sont là. Réglages propres à chaque joueur : la même chose vaut sur un serveur.
- ✅ Zombies en gilet, armure à 100, même jour, solo, serveur dédié et partie hébergée, filmé : sept vrais coups de sabre sur sept
  tuent, et comptent pour le joueur ; un coup sans aucun dégât (donné au moteur du jeu par le banc) tue aussi. À 85, il ne tue pas.

## 0.2.10 — 2026-12-28

**Une cellule en double et une cellule vidée**, trouvées en relisant le mod par situations de jeu, puis reproduites
(banc de pz-modkit, jeu 42.23.0). Une partie en cours prend la version telle quelle.

### Ce qui change pour les joueurs

- En multijoueur, une cellule glissée dans un sac juste avant *Insérer une cellule* ne se dédouble plus : le sabre
  était chargé et la cellule restait dans le sac.
- Un sabre ramassé au sol puis rangé aussitôt dans un meuble ne perd plus la charge du temps passé dans le meuble. Sur
  un serveur où une journée dure 24 h réelles, il y avait jusqu'à une minute pour que cela arrive : 5 minutes au sol
  puis 10 heures rangé, et la cellule était vide au lieu de 97,9 %.
- En multijoueur, parti sabre allumé en main puis revenu, vous aviez une lame qui brillait mais n'abîmait presque plus
  les portes et ne coupait plus les arbres, jusqu'à ce que vous l'éteigniez et le rallumiez.
- Un sabre allumé ramassé puis relâché dans la même minute de jeu perd bien la charge usée au sol la première fois ;
  elle était oubliée.
- Un sabre lâché ou posé allumé juste quand la minute de jeu changeait gardait sa lame au sol sans jamais user sa cellule,
  et sans lueur. Il use maintenant sa cellule comme les autres.
- En multijoueur, un sabre lâché allumé pendant que le serveur se figeait plus de 5 secondes s'éteignait, puis montrait
  au sol une lame sans lueur. Il reste allumé.
- En multijoueur, un sabre allumé tombé des mains (mort, chute par-dessus une clôture) ou glissé à la souris sur la ceinture
  s'éteignait, mais les autres joueurs le voyaient encore avec sa lame, au sol ou à la ceinture, jusqu'à ce que quelqu'un le
  prenne en main.
- Un sabre allumé s'éteignait quand on changeait de prise : à deux mains, ou dans l'autre main. Il reste allumé, comme une
  lampe torche.
- En multijoueur, deux joueurs touchent ensemble un zombie, le jeu ignore le premier coup et le second le tue : le second
  ne voyait pas ce zombie dans ses tués avant de se reconnecter. Corrigé aussi quand l'autre tient l'arme d'un autre mod Knox.
- **Écran partagé**, en multijoueur : la charge du sabre et les zombies tués revenaient toujours au joueur 1, même quand
  le joueur 2 tenait le sabre.
- **Option *Multiplicateur de butin du sabre* changée sur un serveur en marche** : elle ne comptait qu'au redémarrage suivant. Elle est maintenant
  prise en compte en 10 minutes de jeu, pour les meubles pas encore ouverts.

- Les infobulles du sabre et de sa cellule avaient des lignes trop longues, qui sortaient de l'écran. Elles sont coupées, dans les
  9 langues.

### Technique

- `PSB_CellActions.lua` (`PSB_InsertCellAction:complete`) : la cellule est retirée du conteneur où elle est
  (`getContainer()`), pas de l'inventaire principal : `getItemById` la trouve aussi dans les sacs. Le serveur vérifie
  aussi que les deux objets reçus sont un sabre et une cellule (`PSB.isCell`).
- `PSB_Core.lua` : `PSB.settleStowed` (`OnTick`, une fois par seconde réelle, solo et serveur) règle tout de suite un
  sabre éteint qui garde une heure de pose, au lieu d'attendre la minute de jeu.
- `PSB_Core.lua` : `PSB.markGround` règle la pose précédente (`settleGround`) avant de noter la nouvelle heure.
- `PSB_Core.lua` (`PSB.applyState`) : la valeur « portes » de l'objet est relue avant de croire le travail fait. Le jeu
  sauvegarde l'état et le modèle, pas les dégâts aux portes et aux arbres, le critique ni les sons ; sur un serveur
  resté allumé, l'objet revenu est neuf mais garde son numéro.
- `PSB_Drop.lua` note la pose aussi à la fin de l'action (le serveur n'appelle que `complete`), et le règlement de la
  minute laisse un sabre qu'on pose depuis moins de 5 s (`PSB.isDropping`, `PSB.forgetDrops`).
- `PSB_Client.lua` (`keepDropping`) : la pose dure tant que son action attend dans la file du joueur.
- `PSB_Core.lua` (`outOfHands`, `settleLoose`) : sur le serveur, à chaque main qui change (`OnEquipPrimary`,
  `OnEquipSecondary`), un sabre hors des mains reprend le modèle de son état ; encore allumé, il est revu au tick suivant.
  Le jeu envoie les mains vides avant l'état éteint, et ne passe ni par `ISUnequipAction` ni par `ISTransferAction`.
- `PSB_Client.lua` (`PSB.settleAttached`) : chaque jeu remet la poignée seule à un sabre accroché à un autre joueur. Le serveur
  envoie parfois l'objet accroché avant d'avoir remis son modèle (vu en jeu avec la Lame du Visiteur, serveur dédié).
- `PSB_Client.lua` (`PSB.settleFallen`, `OnObjectAdded`) : chaque jeu éteint un sabre qui arrive allumé au sol sans heure de
  pose. À la mort, le jeu du serveur vide les mains, pose l'objet et l'envoie dans la même image ; le serveur ne l'éteignait
  qu'à la suivante, et tous voyaient encore sa lame au sol (vu en jeu le 28/12/2026, serveur dédié, puis corrigé).
- `PSB_Client.lua` (`PSB.changingGrip`, `PSB.installGrip`) : `ISEquipWeaponAction.complete` vide les mains puis les remplit, et
  `OnEquipPrimary` part entre les deux. Pendant cette action, le passage suivant décide ; un sabre qui tombe s'éteint toujours
  tout de suite. Essayé avec les vraies classes et la vraie action du jeu 42.23.0, en solo.
- `PSB_Core.lua` (`doom`) : tous les attaquants d'un même tick sont gardés, plus seulement le premier.
- `dev/test_sol.lua` : 32 mutations de plus (88) ; `dev/test_saber.lua` : le cas des deux attaquants.
- `PSB_Core.lua` (`PSB.localPlayer`) : le joueur local visé par une réponse du serveur, d'après `onlineID`.
- `docs/technique.md` : limite connue ajoutée (sabre allumé glissé des mains dans un coffre : la lame reste allumée,
  sans rien consommer).

### Tests en jeu

- Hors jeu ✅ : `dev/test_saber.lua`, `dev/test_sol.lua` (88 mutations sur 88 attrapées).
- ✅ Serveur dédié et partie hébergée (28/12/2026), vu par un autre joueur : sabre posé allumé au changement de minute, six fois
  sur six ; sabre allumé à la mort, éteint au sol ; glissé à la ceinture, poignée seule. En solo aussi, à la mort.
- ✅ Serveur dédié et solo : à deux mains, dans l'autre main : il reste allumé, le serveur et les deux joueurs sont d'accord.
- ⏳ Écran partagé (il faut une manette).
- ❌ En 0.2.9, serveur dédié : sabre à 100 % et une cellule encore dans le sac.
- ✅ En 0.2.10, serveur dédié et partie hébergée : sabre à 100 %, plus aucune cellule (joueur et serveur). En solo,
  la cellule va dans le sac et le sabre reste vide, comme avant.
- ✅ Dans les trois modes : sabre éteint posé il y a une heure de jeu, charge réglée en deux secondes (75 %, attendu
  75 %), une seule fois. Aucune erreur Lua du mod.
- ✅ Dans les trois modes : sabre allumé posé une heure de jeu, repris et relâché aussitôt, 75 % de charge (attendu
  75 %) et une heure de pose neuve. Aucune erreur Lua du mod.

- ✅ Serveur dédié : bob parti sabre allumé en main puis revenu, portes 15, arbres 10, critique 40 côté serveur. Avec
  l'ancien code, la même règle de la Lame du Visiteur laissait 1, 0 et 5.

## 0.2.9 — 2026-12-18

**Trois défauts trouvés pendant la campagne d'essais de la série Knox** (banc de pz-modkit, jeu 42.23.0 : serveur
dédié à deux joueurs, partie hébergée, solo). Rien ne change dans le monde, les objets ou les options : une partie en
cours prend la version telle quelle.

### Ce qui change pour les joueurs

- En multijoueur, *Retirer la cellule* puis *Insérer une cellule* mis en file d'un coup (deux clics rapides) font
  maintenant les deux : la seconde action n'est plus annulée. C'était une limite connue depuis la 0.2.6.
- *Réparer* un sabre avec un autre sabre : le jeu choisit lui-même le sabre consommé (le premier de l'inventaire),
  même s'il porte une cellule chargée, même si vous le tenez allumé. Sa cellule revient maintenant dans votre
  inventaire avec sa charge, comme avec *Retirer la cellule* ; avant, elle disparaissait avec lui.
- Sur un serveur dont le temps va vite (tous les joueurs endormis), la lame allumée consomme la charge du temps
  vraiment passé. Le serveur sautait des minutes (6 % à la vitesse la plus rapide) : la cellule y durait plus
  longtemps qu'en solo.

### Technique

- `PSB_CellActions.lua` : une fois l'action commencée dans le jeu d'un joueur (`start()` pose `self.begun`),
  `isValid()` n'y revérifie plus que le sabre. Le `complete()` du serveur change la cellule avant que l'action ne
  finisse chez le joueur ; `isValid()`, appelé là à chaque image, disait faux, l'action s'arrêtait et
  `ISBaseTimedAction.stop()` vidait la file. Le serveur revérifie tout dans `complete()`. Même correction que Knox Ray
  Generator 0.2.6 ; le lint de pz-modkit (0.5.104) repère maintenant ce cas, même à travers une fonction du mod.
- `PSB_CellActions.lua` : `ISFixAction:complete` enveloppé (sixième fonction du jeu) : il note les sabres à cellule de
  l'inventaire, appelle le jeu, puis rend une cellule identique (charge, marque) pour chaque sabre disparu, y compris
  le sabre réparé si une réparation ratée le casse.
- `PSB_Core.lua` : `everyOneMinute` retire le temps écoulé depuis l'appel d'avant où la lame était déjà allumée (une
  minute au premier appel, dix au plus : `PSB.MAX_MINUTES_PER_CALL`), au lieu d'une minute par appel.
- `dev/test_sol.lua` : 3 cas (actions en file, minutes sautées, réparation) et 14 mutations de plus (56).
  `dev/test_saber.lua` : réparation du jeu simulée.
- README, `docs/technique.md`, `docs/multijoueur.md`, `docs/essais.md`, `mod/workshop.txt`.

### Tests en jeu

Jeu 42.23.0, banc de pz-modkit, 18/12/2026, essais filmés.

- Hors jeu ✅ : `dev/test_saber.lua`, `dev/test_sol.lua` (56 mutations sur 56 attrapées).
- Serveur dédié ✅ : témoin en 0.2.8, *Retirer* puis *Insérer* en file : le sabre finit sans cellule, la cellule
  pleine reste dans l'inventaire. En 0.2.9, les deux actions finissent, dans les deux ordres. Décharge à la vitesse
  ×40 : 0,00415 par minute de jeu pour 0,00417 attendus, quand le serveur n'a appelé `EveryOneMinute` que 136 fois en
  144,8 minutes (93,9 %) ; en 0.2.8, ces appels auraient donné 0,00391. Cellule vidée jusqu'au bout : la lame
  s'éteint sur le serveur, chez le porteur et chez l'autre joueur (filmé). Réparation avec un autre sabre : le jeu
  prend le premier de l'inventaire (cellule à 29 %), qui revient chez le joueur et sur le serveur ; le sabre allumé en
  main reste allumé. Aussi : la touche allume le sabre, l'autre joueur voit la lame allumée (filmé), un coup tue un
  zombie, compté chez le joueur et sur le serveur.
- Partie hébergée ✅ : actions en file chez l'hôte et chez l'invitée ; décharge à ×40 chez l'hôte : 0,00416 par
  minute (94,4 % des appels) ; recettes chez l'invitée : cellule fabriquée à 25 %, sabre fabriqué sans cellule (chez
  elle comme sur l'hôte) ; réparation avec 3 pièces électroniques (8 → 15 sur 20) et avec un autre sabre (8 → 11) ;
  sabre à cellule consommé : la cellule revient (90 %), même quand c'est le sabre allumé tenu en main (87 %, mains
  vides ensuite).
- Solo ✅ : actions en file ; décharge à ×40 : 0,00417 par minute ; sabre allumé en main consommé par la réparation :
  la cellule revient (88 %), le bourdonnement s'arrête.
- ⏳ : une heure entière sur le chargeur, le butin, les quatre langues ajoutées, un essai à deux personnes.

## 0.2.8 — 2026-12-09

**Les zombies tués au sabre comptent tout de suite en multijoueur.** Sur un serveur, quand le jeu du joueur n'applique pas lui-même le coup mortel, c'est le serveur qui tue le zombie : il le comptait bien, mais l'écran du personnage (« Zombies tués ») du joueur ne l'apprenait qu'à sa prochaine connexion. Vu une fois sur le banc de pz-modkit, au milieu de 45 zombies : 3 tués pour le serveur, 1 dans le jeu du joueur (celui de la batte de baseball). Ailleurs (20 coups : joueur seul, autre joueur à côté, 40 zombies autour), le jeu appliquait le coup et comptait lui-même ; le correctif ne change rien quand les deux comptes sont déjà égaux. Trouvé en ré-essayant la série Knox avec la dernière version de pz-modkit ; sa règle `kills-not-sent` (0.5.46) le repère maintenant. Rien ne change dans le monde, ni en solo : une partie en cours prend la version telle quelle.

### Ce qui change pour les joueurs

- En multijoueur (serveur dédié ou partie hébergée), un zombie tué d'un coup de lame allumée compte tout de suite dans
  l'écran du personnage, sans attendre la reconnexion.

### Technique

- `PSB_Core.lua` : le coup mortel retient le tueur (`doom(zombie, attacker)`) ; à l'image suivante, si le zombie est
  mort, `PSB.sendKills` envoie au tueur son nombre de tués (`sendServerCommand`, module `PlasmaSaber`, commande
  `kills`). Serveur seulement.
- `PSB_Client.lua` : `PSB.receiveKills` pose ce nombre avec `setZombieKills`, seulement s'il est plus grand (jamais
  vers le bas).
- `docs/technique.md` : étape 6 du coup mortel.
- `dev/test_saber.lua` : nouveau cas « le tueur reçoit son nombre de zombies tués ».

**Tests** :

- Hors jeu ✅ : `dev/test_saber.lua`, `dev/test_sol.lua`.
- En jeu ✅ (42.22.2, banc pz-modkit) : serveur dédié à 2 joueurs, dans le monde où le compte manquait (2 tués sur 2
  comptés dans le jeu du joueur après le correctif), partie hébergée (invitée : 1 sur 1, le même nombre que le
  serveur), solo (1 sur 1).

## 0.2.7 — 2026-12-06

**L'espagnol aussi pour l'Argentine.** Un joueur dont le jeu est en espagnol d'Argentine voyait le mod en anglais. La
langue « Español (Argentina) » du jeu (`AR`) ne reprend pas l'espagnol d'elle-même : son `language.json` n'a pas de
clé `base`, comme `ES_MX` et `ES_CL`, que le mod recopie déjà. Il manquait le dossier `AR`. Trouvé par pz-modkit
(`check_translations`), corrigé par son outil `fix_translations`. Rien d'autre ne change, ni dans le monde ni dans une
partie en cours.

- `Translate/AR/` : copie exacte de `ES` (8 fichiers), comme `ES_MX` et `ES_CL`.
- `dev/test_saber.lua` : `AR` dans les langues contrôlées (mêmes clés, nom « Knox Ray Saber »).
- README (langues), `docs/technique.md`, `docs/developper.md`, `docs/sources.md`, `workshop.txt`.

**Tests** :

- Hors jeu ✅ : `dev/test_saber.lua` passe.
- En jeu ⏳ : pas encore essayé avec un jeu en espagnol d'Argentine.

## 0.2.6 — 2026-12-05

**Essai multijoueur local réel du 05/12/2026 (matin)**, avec la 0.2.5 : serveur dédié local et deux jeux sur un même
Mac (jeu 42.22.2). La charge du sabre partait à tous les joueurs proches : chez l'autre joueur, charge fausse et
erreur Java. Corrigé ici.

**Essai en jeu de la 0.2.6, le 05/12/2026 (après-midi)**, même installation (serveur dédié local + deux jeux) :
- ✅ La charge arrive au porteur : J2 retire la cellule vide de son sabre, puis met une cellule pleine. Le serveur
  écrit `cell out, charge 0%`, puis `cell in, charge 100%` ; en quelques secondes, le sabre de J2 a chez lui
  `PSB_cell = {type = PlasmaSaber.SaberCell, charge = 1}`.
- ✅ Plus aucune erreur `SyncItemModDataPacket`, chez J1 comme chez J2, en 30 minutes de jeu environ.
- ✅ Aucune erreur Lua du mod.
- ⏳ Pas vu : la charge chez l'observateur (on ne peut pas lire la copie de l'objet d'un autre joueur), la décharge
  au fil du temps, le sabre posé au sol.
- ⚠️ Limite mineure (multijoueur) : « Retirer la cellule » puis « Insérer une cellule » mis en file d'un coup : la
  seconde action est annulée. Sa vérification chez le joueur (`PSB_InsertCellAction:isValid` : le sabre ne doit pas
  avoir de cellule) passe avant que la réponse du serveur au retrait arrive. Une action à la fois marche.

**Multijoueur : la charge du sabre ne part plus qu'au joueur qui le porte.** Rien ne change en solo.

- **Ce que l'essai a montré.** Jusqu'à la 0.2.5, le serveur envoyait la charge (cellule, charge, heure de pose au
  sol) par `syncItemModData` : en insérant ou en retirant la cellule, quand la charge passait un pas de 1 % ou
  tombait à 0, et en retirant le temps passé allumé au sol. Le jeu envoie ce paquet à tous les joueurs proches du
  porteur, pas à lui seul (vérifié : `LuaManager$GlobalObject.syncItemModData` → `INetworkPacket.sendToRelative`).
  - Chez l'autre joueur, la charge du sabre restait fausse : 100 % pendant que le serveur comptait 97 %, puis 33 %
    contre 0 %.
  - Un joueur qui ne connaissait pas le porteur (administrateur invisible) pouvait faire une erreur Java en lisant
    le paquet : `NullPointerException` dans `SyncItemModDataPacket.parse`, vue chez J2, dans la première partie de
    l'essai du matin seulement (vérifié : `parse` cherche l'objet dans le conteneur du porteur,
    `ContainerID.getContainer` puis `getItemWithID`, sans vérifier que ce conteneur existe).
- **Maintenant** (`PSB_Core.lua`) : `PlasmaSaber.sendCharge`, sur le serveur seulement, envoie la charge au seul
  porteur par `sendServerCommand` : commande `charge` du module `PlasmaSaber`, avec le numéro de l'objet, la
  cellule (oui / non), son type, la charge et l'heure de pose au sol. Vérifié :
  `LuaManager$GlobalObject.sendServerCommand` (joueur, module, commande, table) ne fait rien hors du serveur, et
  `GameServer.sendServerCommand` envoie à la seule connexion de ce joueur.
- **Chez le porteur** (`PSB_Client.lua`, `OnServerCommand`) : `PlasmaSaber.receiveCharge` écrit la charge reçue dans
  son exemplaire du sabre, cherché par son numéro dans l'inventaire, sacs compris (`getItemById` ; vérifié :
  `ItemContainer.getItemById` descend dans les sacs), et seulement si c'est bien le sabre. Sinon, rien n'est écrit
  (ligne `[PlasmaSaber] charge for saber … not in this inventory` en `-debug`).
- Passent par `sendCharge` : insérer et retirer la cellule (`PSB_CellActions.lua`), la consommation (`drain`, par
  pas de 1 % et à 0 %) et le temps passé allumé au sol retiré au ramassage (`settleGround`).
- L'état allumé / éteint part toujours à tous les joueurs proches (`syncItemActivated`) : les autres voient toujours
  la lame. Seule la charge ne leur est plus envoyée : elle ne sert qu'au porteur (infobulle, messages, extinction à
  0 %). Un sabre posé au sol part avec la charge de la copie du serveur, comme avant.
- Documentation : README (section Multijoueur), `docs/multijoueur.md`, `technique.md`, `essais.md`, `sources.md`,
  `developper.md`.

**Bancs** :
- ✅ `lua dev/test_sol.lua` : **ALL OK, 21 scénarios** (20 avant). Nouveau : chez le porteur, la charge reçue du
  serveur (charge, heure de pose et cellule retirée écrites ; objet inconnu ou autre objet que le sabre ignorés). Le
  scénario du serveur vérifie en plus que la charge part par la commande, avec la valeur du serveur, et non plus
  par `syncItemModData`.
- ✅ `lua dev/test_sol.lua --mutations` : **42 mutations sur 42 attrapées** (37 avant), dont 5 nouvelles : la charge
  part encore à tous les joueurs proches ; elle part aussi en solo ou depuis un joueur ; le porteur garde la cellule
  retirée ; la charge est écrite dans un autre objet que le sabre ; une charge fausse part au porteur.
- ✅ `lua dev/test_saber.lua` : ALL OK (rien ne change en solo) ; `luac -p` sur tous les fichiers Lua ;
  `check_readme.py` : 0 erreur.

**Plan d'essai en jeu** (serveur dédié, ou « Héberger » + un deuxième jeu, mêmes fichiers du mod) :
1. **Chez le porteur** : insérer une cellule, allumer, frapper : l'infobulle suit la charge, « Cellule faible » à
   10 %, « Cellule épuisée » et la lame s'éteint à 0 %. ✅ la charge arrive après le retrait et l'insertion ; ⏳ la
   décharge au fil du temps.
2. **Chez l'autre joueur**, à côté (administrateur invisible compris) : plus d'erreur `SyncItemModDataPacket` dans
   son `console.txt` ✅ ; il voit toujours la lame s'allumer et s'éteindre ⏳.
3. Retirer la cellule puis en mettre une autre, une action à la fois : la charge suit chez le porteur ✅.
4. Poser le sabre allumé, le ramasser quelques minutes de jeu plus tard : chez le porteur, la charge baisse du temps
   passé au sol ⏳.
5. Journaux : aucune erreur Lua du mod ✅.

## 0.2.5 — 2026-12-04

**Essai du 04/12/2026 (soir)**, solo, `-debug`, dans une partie de Knox Visitor. Vu dans le journal, sans erreur du
mod : cellule insérée (charge 100 %), lame allumée, 6 zombies tués d'un coup (`one-hit kill`), la charge baisse de
100 % à 94 % (coups et temps allumé) ✅ ; **sabre allumé posé au sol** (0.2.1) : la lame reste allumée (`left lit on
the ground`) et sa lueur s'allume au sol ; elle s'éteint et revient quand le joueur passe au-delà de 12 cases puis
revient, comme prévu ✅ ; partie rechargée : le sabre posé brille toujours, dès la première image ✅ ; personnage
invisible (triche du debug) : le bourdonnement passe sur un émetteur du monde.
⏳ Pas encore noté par le joueur : l'aspect du modèle et de l'icône de la 0.2.1 ; le multijoueur (tout ce que change
la 0.2.5) ; les langues.

**Multijoueur : les autres joueurs voient enfin la lame.** Trois points trouvés par l'audit multijoueur des mods
« Knox » du 04/12/2026 (I-1 et M-2), sans essai en jeu. Rien ne change en solo, ni pour un joueur normal.

- **Le sabre tenu par un autre joueur** (I-1, important). Jusqu'à la 0.2.4, chez l'autre joueur, le sabre allumé
  gardait le modèle éteint : une poignée sans lame (et, pris déjà allumé, il gardait sa lame après l'extinction).
  Le jeu n'envoie que l'état allumé : chez les autres, `SyncItemActivatedPacket.processClient` pose l'état et joue
  le son, sans toucher au modèle ; seul le joueur qui tient le sabre, et le serveur à la minute, refaisaient le
  modèle. Le README disait à tort que « chacun recalcule le modèle ».
  Maintenant (`PSB_Client.lua`, `PlasmaSaber.watchRemote`), deux fois par seconde (toutes les 30 images), chaque
  joueur donne au sabre que tient un autre joueur le modèle de son état (`getOnlinePlayers()`, puis
  `PlasmaSaber.applyState`, qui ne refait rien tant que l'état ne change pas). C'est la méthode de la Lame du
  Visiteur de Knox Visitor (`KV_BladeClient.lua`, `BC.watchRemote`). Rien en solo.
  - **Joueur qui arrive plus tard, ou qui revient à portée** : le jeu lui renvoie les objets tenus en entier, avec
    l'état et le modèle de la copie du serveur (`PlayerPacket.processClient` → `PlayerDataRequest` →
    `GameServer.sendPlayerConnected` : `EquipPacket`, puis `syncActivatedItems`). Ce modèle peut avoir une minute de
    retard ; la surveillance le corrige en une demi-seconde, même pour un nouvel objet au même numéro (le cache
    d'`applyState` compare aussi le modèle).
  - **Sabre posé au sol** : allumé, il part au sol avec son modèle à lame (déjà vrai : `PSB_Drop.lua` le remet sur
    le serveur, et posée, une arme sans `WorldStaticModel` montre son modèle, `HandWeapon.getStaticModel`). Éteint,
    la copie du serveur pouvait encore avoir la lame (l'état éteint arrive sans le modèle, remis seulement à la
    minute, et seulement pour un sabre en main) : éteint puis lâché aussitôt, ou éteint dans le sac puis posé, il
    apparaissait au sol avec sa lame. Maintenant, sur le serveur, un sabre lâché, posé ou rangé éteint prend tout de
    suite le modèle sans lame (`PSB_Drop.lua`), et chaque minute, chaque sabre porté (sac, ceinture compris) reprend
    le modèle de son état (`PSB_Core.lua`, `settleCarried`).
- **Triche : sabre « allumé » sans charge** (M-2, mineur). Le serveur pose l'état allumé envoyé par n'importe quel
  client, après le seul contrôle `canBeActivated` (`SyncItemActivatedPacket.processServer`). Un client modifié
  pouvait donc « allumer » un sabre vide ou sans cellule et tuer chaque zombie d'un coup sans rien consommer.
  - Un coup ne tue d'un coup que si le sabre a de la charge (`PlasmaSaber.currentCharge`, temps passé allumé au sol
    compris), comme la Lame du Visiteur ; sinon il ne consomme rien non plus.
  - Chaque minute, sur le serveur, un sabre allumé sans cellule tenu en main est éteint, et le joueur qui le tient
    en est prévenu (`syncItemActivated`, qui sur le serveur envoie l'état à ce seul joueur). Un sabre allumé à
    cellule vide était déjà éteint à la minute.
  - Le jeu d'un joueur normal refuse d'allumer sans cellule ou sans charge (`PSB.toggle`) et éteint la lame dès que
    la charge tombe à 0 : rien ne change pour lui. Le dernier coup qui vide la cellule tue toujours.
- Code du jeu vérifié (42.22.2, `KnoxVisitor/dev/jdis.py` sur `projectzomboid.jar`) : `SyncItemActivatedPacket`
  (`processServer`, `processClient`, `getItem`, `isConsistent`), `EquipPacket` (`write`, `parse`),
  `GameServer.sendPlayerConnected`, `syncActivatedItems`, `PlayerPacket.processClient`,
  `PlayerDataRequestPacket.processServer`, `HandWeapon.save` / `load` (`weaponSprite`), `HandWeapon.getStaticModel`,
  `ItemModelRenderer.renderMain`, `IsoGameCharacter.resetEquippedHandsModels`, `LuaManager$GlobalObject`
  (`getOnlinePlayers`, `syncItemActivated`), `GameClient.getPlayers`. API dans Umbrella : `getOnlinePlayers`,
  `IsoPlayer:isLocalPlayer`, `IsoGameCharacter:getPrimaryHandItem` / `getSecondaryHandItem` /
  `resetEquippedHandsModels`, `HandWeapon:getWeaponSprite` / `setWeaponSprite`, `InventoryItem:isActivated`.
- README : section Multijoueur (la phrase fausse « chacun recalcule le modèle » corrigée, nouvelle ligne « Le sabre
  tenu par un autre joueur », coup mortel, consommation, sabre posé, « Tester à plusieurs »), « Comment ça
  marche », « Pour développer », sources (code du jeu de la 0.2.5).

**Bancs** :
- ✅ `lua dev/test_sol.lua` : **ALL OK, 20 scénarios** (15 avant). Nouveaux : sur le serveur, un sabre « allumé »
  avec une cellule vide, sans cellule ou vidé au sol ne tue pas d'un coup (un sabre chargé tue toujours et
  consomme) ; sabre allumé sans cellule éteint à la minute, joueur prévenu, sabre chargé laissé allumé ; copie du
  serveur sans lame pour un sabre éteint puis lâché, ou éteint dans le sac ; chez un joueur, sabre d'un autre
  joueur allumé puis éteint, joueur arrivé plus tard, revenu à portée (même état, ou éteint entre-temps), sabre du
  joueur local non touché ; en solo, aucune surveillance. Avec le code de la 0.2.4, le banc échoue (« sabre
  « allumé » avec une cellule vide : pas de coup mortel ») ; avec seulement l'ancien `PSB_Client.lua`, il échoue
  sur « allumé chez l'autre joueur : la lame apparaît ».
- ✅ `lua dev/test_sol.lua --mutations` : **37 mutations sur 37 attrapées** (27 avant), dont 10 nouvelles : surveillance
  non inscrite, qui regarde le joueur local, qui tourne en solo ; cache d'`applyState` sans le modèle ; coup mortel
  sans charge, ou sans compter le temps au sol ; sabre sans cellule laissé allumé, joueur non prévenu ; modèle du
  sac pas remis à la minute ; sabre éteint puis lâché posé avec sa lame.
- ✅ `lua dev/test_saber.lua` : ALL OK (rien ne change en solo, y compris « le coup qui vide la cellule tue
  quand même ») ; `luac -p` sur tous les fichiers Lua ; `check_readme.py` : 0 erreur.

**À tester en jeu** (⏳ tout ; « Héberger » + un deuxième ordinateur, mêmes fichiers du mod) :
1. **Solo, rien ne change** : allumer, frapper (un coup tue), vider la cellule (la lame s'éteint), lâcher allumé
   (lueur au sol), ramasser.
2. **La lame chez l'autre** : le joueur 1 prend son sabre éteint et l'allume : le joueur 2 voit la lame
   **apparaître** (en une demi-seconde au plus) ; le joueur 1 l'éteint : elle **disparaît**. Recommencer en prenant
   le sabre déjà allumé.
3. **Joueur qui arrive plus tard** : le joueur 1 tient son sabre allumé ; le joueur 2 se déconnecte et revient : il
   voit la lame.
4. **Joueur qui s'éloigne puis revient** : le joueur 2 part loin (par exemple 200 cases), le joueur 1 éteint (ou
   allume) son sabre, le joueur 2 revient : il voit le bon modèle.
5. **Au sol** : le joueur 1 lâche son sabre allumé : la lame et la lueur au sol chez les deux. Il le ramasse
   (il s'éteint dans le sac), attend quelques secondes (une minute de jeu), puis le lâche depuis le sac : une
   poignée sans lame chez les deux. Il le reprend en main, l'allume, l'éteint et le lâche aussitôt : sans lame
   chez les deux.
6. Dans `coop-console.txt` de l'hôte (lancé avec `-debug`) : lignes `[PlasmaSaber] state on…` / `state off…` du
   serveur ; dans `console.txt` du joueur 2 (sans `-debug`, rien n'est écrit) : pas d'erreur.

### Textes
- Infobulle du sabre (EN, FR) : « Une fois allumé, il défait la chair morte qu'il touche » (« Allumé » se rapportait à la
  chair).
- `Translate/FR/Mod.json` : la description de la liste des mods en français.

### Quatre langues de plus

**Quatre langues de plus : espagnol, portugais du Brésil, russe et chinois simplifié.** Traductions faites par IA,
annoncées comme telles sur la page Workshop (« corrections welcome »).

- `Translate/ES`, `PTBR`, `RU`, `CN` : les 32 textes des fichiers EN, mêmes paramètres (`%1`, `%%`) et
  balises (`<br>`) ; les noms du jeu sont repris tels que le jeu les écrit dans chaque langue, par exemple
  « Cargador de batería de coche », « Carregador de Bateria Automotiva », « пуско-зарядное устройство », « 汽车电池充电器 » (le chargeur du jeu). Registre du jeu : tutoiement en espagnol, « você » en portugais, vouvoiement en russe, point décimal
  partout (le jeu écrit « 2.5 »), ponctuation demi-chasse en chinois comme le jeu. Le nom du mod reste en anglais.
- `Translate/ES_MX`, `ES_CL` : copies de `ES`. Vérifié dans le jeu 42.22.2 : la langue de secours d'une langue est la
  clé `base` de son `language.json` (`LanguageFile`, `Translator.forLanguageStack`) ; ES_MX et ES_CL n'en ont pas,
  donc sans copie ces joueurs verraient l'anglais. Le russe n'est pas copié en ukrainien ni le chinois simplifié en
  chinois traditionnel.
- `Mod.json` (ES, PTBR, RU, CN et copies) : la description de la liste des mods est traduite
  (`Translator.readModTranslation`, appelé à la lecture de chaque `mod.info`) ; sans clé `name`, le nom reste
  « Knox Ray Saber ».
- Polices : rien à livrer, le jeu prend ses polices russe et chinoise selon la langue (`TextManager.Init`). Sa police
  chinoise (la même que pour le chinois traditionnel) n'a pas tous les caractères simplifiés : ceux qui manquent ne
  s'affichent pas, exactement comme dans les textes chinois du jeu (aucun caractère du mod ne manque en plus).
- Banc : `dev/test_saber.lua` lit les JSON ligne par ligne (un `\"` dans un texte ne le coupe plus) et vérifie dans les 8 dossiers de langue les mêmes clés que EN, aucun « plasma » et le nom « Knox Ray Saber » (page des options de partie et des options du mod).
- README : section « Langues » et « Sources et outils » ; `mod/workshop.txt` : ligne « Languages: … ».

Contrôles hors jeu : `check_translations.py . --game …` 0 erreur ; `lua dev/test_saber.lua` ALL OK ; `lua dev/test_sol.lua` ALL OK ; `check_readme.py` 0 erreur.

### ⏳ À essayer en jeu

1. Options > Langue > Español (España), puis Español (México) : noms, infobulles, menus et options de partie en
   espagnol ; description traduite dans la liste des mods.
2. Même chose en Português (Brasil), Russian et Chinese (Simplified) ; en chinois, des caractères peuvent manquer
   (police du jeu), comme dans les menus du jeu.

## 0.2.4 — 2026-12-02

**La cellule prend le style du sabre, et la recette demande une ampoule ordinaire.** Le 02/12/2026, le joueur a
choisi sur la page de choix (trois versions côte à côte) la cellule **A « verre ambré »** et l'**ampoule blanche**.
Depuis la 0.2.1, le sabre est d'acier usé avec une lame blanc chaud, mais sa cellule gardait une fenêtre bleu vif
qui jurait avec lui et avec le style du jeu.

- **Icône de la cellule** (`Item_PSB_SaberCell.png`, 32 × 32) : corps d'acier usé (les couleurs de la peinture A
  du sabre), bagues de caoutchouc noir, borne de laiton, fenêtre de verre ambré qui luit à peine en blanc chaud,
  trois graduations gravées, un reflet terne, de la crasse vers le bas. Plus de bleu.
- **Texture 3D de la cellule** (`PlasmaSaber/SaberCell.png`, 64 × 128, sur la disposition de la pile du jeu) :
  même dessin, bouts d'acier et borne de laiton. Le maillage ne change pas (celui de la pile du jeu).
- `make_assets.py` dessine maintenant cette version A ; ses autres fichiers (icon.png, affiche, aperçu, sons)
  ressortent à l'identique. Les deux images sont identiques, au pixel près, à la version A montrée au joueur.
- **Recette « Assembler un sabre à rayons »** : `Base.LightBulbBlue` (*Ampoule - Bleue*) devient `Base.LightBulb`
  (*Ampoule*), blanche comme la lame. Elle est bien plus facile à trouver : étagères métalliques des placards,
  caisses de mécanicien des garages, réserves des stations-service, toilettes ; en *Boîte d'ampoules* (6 ampoules)
  dans les magasins d'électronique et les Gigamart. Le reste de la recette ne change pas.
- README : nouvelle icône de la cellule, recette et « Où trouver les ingrédients » mis à jour, source ajoutée.
  Texte du Workshop : « a light bulb ».

Les identifiants, les noms, la charge, le butin et le code Lua ne changent pas : les cellules et les sabres d'une
partie en cours restent les mêmes et prennent juste la nouvelle image.

Tests hors jeu : `dev/test_saber.lua` ALL OK, `dev/test_sol.lua` ALL OK, `check_readme.py` 0 erreur.

Tests en jeu :
- ⏳ l'icône de la cellule dans l'inventaire (acier, fenêtre ambrée, plus de bleu) ;
- ⏳ la cellule posée au sol (texture 3D) ;
- ⏳ la recette du sabre demande une *Ampoule* (blanche) et accepte une ampoule prise dans une *Boîte d'ampoules*.

## 0.2.3 — 2026-12-01

**Textes de l'histoire de la série.** Le 01/12/2026, le joueur a validé l'histoire de la série Knox Visitor (relecture
de la bible, décisions 1A 2A 3A 4C 5A) : une seule promesse des années 50 et deux constructeurs. Des bricoleurs ont
monté, d'après les revues, des copies qui marchent à moitié ; les visiteurs ont fait les vrais objets. Le sabre à
rayons n'est donc pas copié sur la Lame du Visiteur : il vient des couvertures pulp des années 50. Seuls des textes
changent ; le code, les objets, leurs noms, les clés de traduction et le butin ne changent pas.

- **Infobulle du sabre** (`Tooltip_PSB_PlasmaSaber`, 1re phrase) : « Allumé, il tranche presque tout » devient
  « Monté d'après les sabres à rayons des couvertures de revues des années 50. Allumé, la chair morte se
  défait à son contact » (EN "Built after the ray sabers on 1950s pulp covers. Lit, dead flesh comes apart
  under it"). Le sabre a enfin une origine, et suit la règle de la série : ce qui est « à rayons » ne fait des
  merveilles que sur la chair morte. La suite de l'infobulle ne change pas.
- **Vouvoiement**, comme le jeu : « Il te faut une cellule… dans ton inventaire » devient « Il vous faut une
  cellule… dans votre inventaire » (`Tooltip_PSB_NeedCell`), « Prends le sabre en main » devient « Prenez le sabre en
  main » (`IGUI_PSB_NotInHand`).
- **Description dans la liste des mods** (`mod.info`) : « …it is the human copy of the Visitor's Blade… » devient
  « Built after 1950s pulp covers. The visitors of the optional mod Knox Visitor carry the real thing. »
- **Section « La série Knox Visitor »** du README et de `workshop.txt`, la même mot pour mot dans les quatre mods
  (Knox Retro Ray Gun, Knox Ray Saber, Knox Ray Generator, Knox Parachute) : la phrase de la série (« Dans les
  années 50, les revues pulp et la télé pour enfants promettaient… », **cinq mods**), un paragraphe sur les vrais
  objets, et un tableau promesse / vrai objet / version humaine / mod / comment l'obtenir, avec la ligne de Knox
  Parachute. Ensuite, un paragraphe propre à ce mod. Noms longs « Knox … » dans `workshop.txt`.
- `workshop.txt` : la première phrase suit l'infobulle (« built after the ones on 1950s pulp covers », « dead
  flesh comes apart ») ; « Formerly named Plasma Saber » devient « Saves from earlier versions keep their sabers and
  cells (same mod ID, PlasmaSaber) ».
- README : « façon chevalier de l'espace » et « il tranche presque tout » sont retirés (rien de repris d'un film) ;
  introduction, note « En 0.2.3 », nom à cocher (« Knox Ray Saber »), chemin des options (Options > Mods > Knox Ray
  Saber), source « Histoire de la série ».
- Banc : `dev/test_saber.lua` vérifie aussi le vouvoiement (aucun « tu, te, toi, ton, ta, tes, t' » dans les textes
  français) ; essayé : il attrape l'ancienne infobulle.

Tests :
- ✅ 0.2.1 : se charge sans erreur (01/12/2026, solo, `-debug`, avec les autres mods de la série ; `console.txt`).
- ⏳ 0.2.2 et 0.2.3 : pas encore chargées en jeu.
- ⏳ en jeu : la nouvelle infobulle du sabre, « Il vous faut une cellule… », « Prenez le sabre en main », la
  description dans la liste des mods.
- Bancs : `dev/test_saber.lua` ✅, `dev/test_sol.lua` ✅, `dev/test_sol.lua --mutations` 27 attrapées ✅ ;
  `kahlua_limits.py` 0 fonction au-dessus de 200 locales ✅ ; `check_readme` 0 erreur ✅ ; JSON lus, mêmes clés en
  FR et en EN ✅.

## 0.2.2 — 2026-12-01

**Nom du mod : « Knox Ray Saber ».** Demande du joueur : les mods de la série Knox Visitor portent « Knox » devant
leur nom. Changent : `mod.info` (`name`), la page d'options de la partie (`Sandbox_PlasmaSaber`) et la page
Options > Mods (`UI_PSB_ModOptions`), en anglais comme en français (« Knox Ray Saber » : c'est le nom du mod, la même
règle que pour les deux autres copies), le titre et la liste des mods liés de `workshop.txt`, le README. Ne changent
pas : le Mod ID `PlasmaSaber`, les objets et leurs noms (« Sabre à rayons », « Cellule de sabre à rayons »).

- ✅ 0.2.1 : se charge sans erreur (01/12/2026, solo, `-debug`, avec les autres mods de la série ; `console.txt`).
- ⏳ 0.2.2 : le nom « Knox Ray Saber » dans la liste des mods, sur la page d'options et dans Options > Mods.
- Bancs : `dev/test_saber.lua` (noms attendus mis à jour) ✅, `dev/test_sol.lua` ✅ ; `check_readme` 0 erreur ✅.

## 0.2.1 — 2026-12-01

**Nouvelle peinture, dans l'esprit du jeu.** Le joueur a demandé que tous ses mods ressemblent au style de
Project Zomboid : des objets ordinaires, usés et sales, aux couleurs sourdes, sans néon. Le 01/12/2026, il a
choisi sur la page de choix la version **A « acier, caoutchouc noir, lame blanc chaud »**, parmi trois. Le code
de jeu du sabre ne change pas pour la peinture.

- **Le sabre** (`Saber.x`, `SaberLit.x`, `Saber.png`), refait par le nouveau constructeur `make_model.py` (avec
  `texkit.py`, `icone.py`, `rendu3d.py`) :
  - poignée d'acier rayé, manchon de caoutchouc noir usé (les neuf bagues noires deviennent des nervures
    peintes), bague de laiton terni, bouton rouge sombre : on dirait une lampe torche des années 50 ;
  - lame **blanc chaud** au lieu de bleue : cœur clair et chaud, halo pâle, un peu plus soutenue au pied, jamais
    de blanc pur. C'est la couleur de la lumière que le jeu donne déjà au sabre allumé en main (blanc chaud,
    fixée par le jeu) : la lame et sa lumière vont enfin ensemble ;
  - texture vraiment peinte : chaque pièce a sa place dans la texture (128 x 128, 330 pixels par mètre pour la
    poignée), avec usure, crasse dans les creux et grain. Avant, c'était une palette de dégradés ;
  - maillage allégé : 508 triangles éteint et 688 allumé, au lieu de 2 016 et 2 304 ;
  - même repère, mêmes pièces aux mêmes endroits : la boîte autour de chaque modèle n'a pas bougé.
    `PSB_Models.txt` ne change pas (`Bip01_Prop2`, `world`) ;
  - style A par défaut : `python3 -I -B make_model.py mod/Contents/mods/PlasmaSaber/42`. `--style=B` (« laiton,
    cuir, lame vert pâle ») et `--style=C` (« peinture noire, lame bleu pâle ») refont les deux autres
    variantes de la page de choix.
- **L'icône** du sabre est faite par le constructeur, en pixel art tiré du modèle (3 ou 4 tons par matière,
  contour sombre de 1 px, alpha tout ou rien). `make_assets.py` ne l'écrase plus (sa ligne
  `Item_PSB_PlasmaSaber.png` est retirée). `icon.png` (64 x 64) est maintenant cette icône agrandie deux fois,
  sans flou.
- **L'affiche** (`poster.png`, `preview.png`) : le sabre est rendu depuis le nouveau modèle, texture lissée ;
  lame blanc chaud et lueur faible blanc chaud au lieu de la grande lueur bleue ; étoiles ternes, ciel avec du
  grain.
- `preview_model.py` lit la texture lissée (bilinéaire), comme le jeu : sans ça, les rendus agrandis montraient
  les pixels de la texture en gros carrés.
- **La cellule** ne change pas (pas demandé) : son icône et sa texture gardent leur fenêtre bleue.
- **Sons** : inchangés, identiques à l'octet près.
- **Textes** : `workshop.txt` disait « glowing blue blade » : maintenant « worn steel, black rubber grip,
  tarnished brass ring » et « warm white glowing blade ». Les infobulles et `mod.info` ne décrivaient pas la
  couleur. README : lame blanc chaud partout (présentation, affiche, rendus, série).
- **README** : « Nouveau en 0.2.1 », rendus, icône et affiche refaits ; « Comment ça marche » (modèle, texture,
  icône), « Multijoueur », « Pour développer » (constructeur, `--style`, commandes des images) et « Sources et
  outils » (constructeur, `pz_style.py`) à jour.

**Mesures** (`pz_style.py` du skill `pz-mod-docs`, comparées aux fichiers du jeu 42.22.2 ; note sur 100, 90
visé) :

| Image | Note avant → après | Pixels vifs (néon) | Saturation p90 | Point le plus clair (lum. p99) |
|---|---|---|---|---|
| Sabre allumé au sol, caméra du jeu (contre les objets du jeu) | 80 → 99 | 12,7 % → 0 % | 61 % → 27 % | 221 → 200 |
| Sabre éteint au sol, caméra du jeu | 98 → 100 | 0,8 % → 0 % | 13 % → 12 % | 224 → 131 |
| Texture du sabre (contre le métal du jeu) | 82 → 100 | 27,1 % → 0 % | 80 % → 22 % | 243 → 198 |
| Icône du sabre | 86 → 98 | 31,3 % → 0 % | 85 % → 16 % | 177 → 198 |
| Affiche (512 x 512) | 72 → 99 | 2,4 % → 0 % | 73 % → 15 % | 206 → 204 |

Surface de la texture sans détail (dégradé selon la face) : 100 % → 0 %. Le seul écart restant (allumé, icône)
est le contraste : une lame claire à côté d'une poignée sombre, normal pour une lumière.

**Tests** :
- ✅ le constructeur refait les 4 fichiers du sabre (deux modèles, texture, icône) identiques à l'octet près à la
  variante A de la page de choix ;
- ✅ `make_model.py` puis `make_assets.py` refont les 22 fichiers binaires du mod à l'octet près ; les 13 sons
  n'ont pas changé (aucune différence pour git) ;
- ✅ boîtes englobantes de `Saber.x` et `SaberLit.x` identiques à celles de la 0.2.0 ;
- ✅ `luac -p` sur les fichiers Lua ; JSON des traductions valides ; `dev/test_saber.lua` : ALL OK ;
- ✅ `check_readme.py` : 0 erreur, 0 avertissement ;
- ⏳ en jeu, à tester :
  - **en main** : le sabre est tenu comme avant ; éteint (poignée seule), puis allumé (lame blanc chaud) ;
  - **de jour et de nuit** : allumé et éteint, en main ; la lame se voit-elle assez de jour sur un sol clair ?
    la nuit, la lame et la lumière blanc chaud du jeu vont-elles ensemble ?
  - **au sol** : posé éteint, posé allumé ;
  - au zoom maximum : pas de petit trou au bout de la poignée ni au pied de la lame (faces cachées retirées) ;
  - **l'icône** dans l'inventaire, et l'image du mod (`icon.png`, `poster.png`) dans le menu Mods ;
  - une partie existante : les sabres déjà là prennent la nouvelle peinture ;
  - **multijoueur** : l'autre joueur voit le nouveau modèle et la lame blanc chaud (les deux avec la 0.2.1).

### Lueur d'un sabre allumé posé au sol

Demande du joueur (01/12/2026) : « la petite lumière autour de la lame la nuit », comme sur la simulation de nuit
de la page de choix. La lumière du sabre tenu allumé en main (`LightStrength 0.8`, `LightDistance 5`, blanc chaud
du jeu, ✅ vue par le joueur) ne change pas : elle va maintenant avec la lame blanc chaud.

**Ce que fait le jeu** (code du jeu 42.22.2) :
- un objet allumé n'éclaire que s'il est tenu en main ou accroché au personnage (`IsoPlayer.getActiveLightItem`) ;
  posé au sol, il n'éclaire rien (`IsoWorldInventoryObject.update` ne fait que la chaleur, la pluie et les
  liquides) ;
- *Lâcher* et *Placer* un objet tenu passent par `ISUnequipAction` (raisons `"drop"`, `"place"`), qui l'éteint :
  `start()` éteint tout objet allumé, `complete()` toute arme allumable. Et le mod éteignait lui-même un sabre
  allumé qui quittait les mains. Donc, jusqu'ici, un sabre posé était toujours éteint ;
- l'état allumé et les `modData` voyagent avec l'objet posé (`InventoryItem.save` / `load`), et le modèle posé du
  sabre est son modèle d'arme (`HandWeapon.getStaticModel`) ;
- sur un serveur, une action du Lua n'est lancée que par `serverStart` et `complete` (`NetTimedAction`).

**Ce que fait le mod** :
- `PSB_Drop.lua` (nouveau, partagé) : pour le sabre allumé tenu en main, *Lâcher* et *Placer* le laissent
  allumé. `start()` fait ce que fait le jeu (texte de l'action, barre à zéro) sans éteindre ; après `complete()`,
  la lame est rallumée, le modèle à lame remis, et l'**heure de pose** notée dans le sabre (`modData.PSB_ground`),
  là où le jeu décide (solo, serveur). Ranger le sabre (sac, ceinture, dos) l'éteint toujours ;
- `PSB_GroundGlow.lua` (nouveau, chez chaque joueur) : une fois par seconde, les cases à 12 cases au plus autour
  du joueur (même étage) ; pour chaque sabre posé allumé, avec une heure de pose et de la charge, une **petite
  lumière blanc chaud, faible, de rayon 2** sur sa case (`IsoLightSource` + `getCell():addLamppost()`, comme
  Knox Visitor). Au plus 6 lumières, les plus proches. Retirée (`removeLamppost`) quand le sabre est ramassé,
  éteint, vide, trop loin, ou que sa case n'est plus chargée. Elle marche aussi pour les sabres des autres
  joueurs, sans rien envoyer sur le réseau ;
- **équilibre** : pas de lumière gratuite. La lame use la cellule au sol au même rythme qu'en main. Chaque joueur
  estime ce qui reste (charge − minutes au sol / durée d'une cellule, `PlasmaSaber.currentCharge`) et n'allume la
  lueur que si c'est encore au-dessus de 0. La charge est vraiment retirée, et l'heure effacée, en solo ou sur le
  serveur seulement (`PlasmaSaber.settleGround`) : à la minute de jeu qui suit le ramassage, ou avant, au premier
  coup ou en retirant la cellule. La lame s'éteint si la cellule est vide. Pourquoi ce choix : le serveur n'a
  pas à surveiller les sabres posés ni à envoyer la charge pendant qu'ils sont au sol ; tous les joueurs ont la
  même heure de jeu, donc la même estimation ;
- `PSB_Client.lua` : un sabre allumé qui quitte les mains reste allumé s'il est au sol ou en train d'être posé
  (5 secondes au plus) ; rangé dans l'inventaire (ou ramassé allumé, ou lâcher annulé), il s'éteint (vérifié une
  fois par seconde). Le menu *Retirer la cellule (xx %)* et le refus d'allumer suivent la charge estimée ;
- un sabre tombé sans *Lâcher* ni *Placer* (pas d'heure de pose) n'éclaire pas ; en solo, il est éteint ;
- `PSB_CellActions.lua` : insérer ou retirer la cellule règle d'abord le temps passé au sol ;
- textes : `workshop.txt` (le sabre posé allumé garde une petite lueur tant que la cellule tient), README (mode
  d'emploi, « Comment ça marche » avec les preuves, multijoueur, limites, banc).

**Tests** :
- ✅ `dev/test_sol.lua` (nouveau banc, 15 scénarios : solo, chez un joueur, sur un serveur) : ALL OK. Il vérifie
  la lueur (case, rayon 2, blanc chaud, plafond de 6, retrait), l'heure de pose, la charge estimée, le règlement
  au ramassage (une seule fois), le coup et le retrait de cellule juste après le ramassage, le rangement, le
  lâcher annulé, le sabre tombé sans heure, une recherche par seconde, et en multijoueur : lueur des sabres des
  autres, rien de réglé chez le joueur, aucun envoi pour un objet au sol, règlement et envoi par le serveur ;
- ✅ `lua dev/test_sol.lua --mutations` : 27 versions du code du mod cassées exprès (heure pas notée, mauvais
  rythme, charge retirée deux fois, lueur d'un sabre vide ou éteint, lumière jamais retirée, pas de plafond,
  recherche à chaque image, rangement qui laisse allumé…) : **toutes attrapées** ;
- ✅ `dev/test_saber.lua` : ALL OK (le sabre rangé s'éteint toujours) ; `luac -p` sur tous les fichiers Lua ;
- ✅ `check_readme.py` : 0 erreur, 0 avertissement ;
- ⏳ en jeu, à tester :
  - **la nuit, sabre allumé, *Lâcher*** : il reste allumé au sol, avec sa lame, et une petite lueur blanc chaud
    apparaît autour (en moins d'une seconde) ; même chose avec *Placer* ;
  - la lueur est-elle assez visible, ou trop forte ? (rayon 2, force réglable dans `PSB_GroundGlow.lua`) ;
  - **ramassage et charge** : poser allumé à 50 %, attendre une heure de jeu, ramasser : la lame s'éteint, le
    menu dit *Retirer la cellule (25 %)* ; poser à 10 % : la lueur s'éteint après 24 minutes de jeu, et au
    ramassage la cellule est à 0 % ;
  - ranger le sabre allumé dans le sac ou à la ceinture : il s'éteint (comme avant) ;
  - quitter et recharger la partie avec un sabre posé allumé : la lueur revient ;
  - console (`-debug`) : lignes `[PlasmaSaber] drop/place: blade kept lit`, `left lit on the ground`,
    `ground glow on at x,y,z`, `ground: … min lit on the ground` ; aucune erreur Lua ;
  - **multijoueur** : l'autre joueur voit la lame et la lueur du sabre posé ; quand il le ramasse, la charge
    baisse du temps passé au sol, chez lui comme chez le serveur.

## 0.2.0 — 2026-11-30

Décision du joueur : le sabre change de nom pour aller avec Retro Ray Gun, dans la nouvelle série du mod
**Knox Visitor**. Le dépôt s'appelle maintenant `fb1cc8d3/KnoxVisitor-RaySaber` (dossier local
`KnoxVisitor-RaySaber`).

- **Nouveaux noms affichés** : le mod s'appelle **Ray Saber** ; le sabre, *Ray Saber* en anglais et *Sabre à
  rayons* en français ; la cellule, *Ray Saber Cell* et *Cellule de sabre à rayons*. Changés partout où le
  joueur les lit : `mod.info` (nom et description), `workshop.txt` (titre et texte), noms des objets, recettes
  (*Assembler un sabre à rayons*, *Fabriquer une cellule de sabre à rayons*), infobulles, menu du chargeur
  (*Brancher une cellule de sabre à rayons*), page des options de partie, options du joueur (*OPTIONS > MODS >
  Sabre à rayons*). Plus aucun texte ne parle de « plasma ».
- **Gardés** : le Mod ID `PlasmaSaber`, le module `PlasmaSaber`, les noms internes des objets
  (`PlasmaSaber.PlasmaSaber`, `PlasmaSaber.SaberCell`), des options et des clés de traduction. Une partie
  existante garde ses sabres, ses cellules et ses réglages.
- **Histoire** : une ligne dans `mod.info`, `workshop.txt` et le README : dans la série, ce sabre est la copie
  humaine de la Lame du Visiteur, trouvée sur le site du crash de Knox Visitor (mod facultatif).
- **Images** : l'affiche, l'aperçu et les icônes ne portent aucun texte (`make_assets.py` ne dessine pas de
  lettres) : rien à refaire. L'icône du README s'appelle maintenant `docs/images/icone_sabre.png`.
- **README** : nouveau nom partout, paragraphe « Knox Visitor », note sur les parties d'avant la 0.2.0.
- **Série** : section « La série Knox Visitor » du README, la même dans les quatre mods (tableau original ↔ copie avec les dépôts, chaque mod marche seul, caisse K-7, cellules acceptées ou refusées par Ray Generator), et une ligne sur la série dans `workshop.txt`.
- Commentaires du code et des scripts : « Ray Saber » / « sabre à rayons ».
- **Banc d'essai** : `dev/test_saber.lua` vérifie aussi les textes (noms attendus en FR et EN pour les objets,
  les recettes, le menu du chargeur, la page des options et les options du joueur ; plus de « plasma » ; mêmes
  clés en FR et en EN ; Mod ID et noms internes gardés ; chaînes Lua en ASCII). Il se lance aussi sans argument.

Tests :
- ✅ banc d'essai hors jeu (`lua dev/test_saber.lua`, ALL OK) ; trois textes remis exprès à « plasma » et un
  caractère accentué mis dans une chaîne Lua : chacun fait échouer le banc ;
- ✅ `luac -p` sur les fichiers Lua du mod ; JSON des traductions valides ;
- ✅ `check_readme.py` : 0 erreur, 0 avertissement ;
- ⏳ en jeu : le nom *Ray Saber* dans la liste des mods ; *Sabre à rayons* et *Cellule de sabre à rayons* dans
  l'inventaire, les recettes, le menu du chargeur et la page des options ; une partie de la 0.1.8 garde ses
  sabres, ses cellules (et leur charge) et ses réglages.

## 0.1.8 — 2026-11-29

Après le test en jeu du joueur : « j'ai testé de recharger la cellule du sabre laser, il y a eu des erreurs ; il
y a écrit *Brancher la batterie de voiture* alors que c'est une cellule de sabre laser ».

- **Menu du chargeur** : la cellule a maintenant ses propres choix, *Brancher une cellule de sabre à plasma* et
  *Retirer la cellule (81 %)*. Avec des batteries de voiture dans l'inventaire, elles restent sous *Brancher une
  batterie de voiture* et les cellules passent dans leur choix à part. Le mod renomme le menu du jeu après coup
  (`OnFillWorldObjectContextMenu`) ; les actions restent celles du jeu (nouveau fichier
  `client/PlasmaSaber/PSB_Charger.lua`, textes FR et EN).
- **Erreur au clic droit près d'un chargeur** : `attempted index: getName of non-table: null` dans
  `ISEntityUI.CanOpenWindowFor` (`ISEntityUI.lua:342`), 18 fois dans le journal du test. C'est une erreur du
  jeu 42.22.2, avec ou sans ce mod : le chargeur posé est créé sans image (`IsoCarBatteryCharger`, sprite nil,
  vérifié dans le code du jeu) et le menu des « entités » lit l'image de chaque objet de la case. Le mod répond
  « non » pour un objet sans image avant le jeu, qui plantait de toute façon sur lui. Cette erreur arrêtait la
  partie « entités » du menu à chaque clic droit près d'un chargeur.

**Test en jeu de la 0.1.7** (2026-11-29, solo, `-debug`, jeu 42.22.2 ; lignes `[PlasmaSaber]` de
`~/Zomboid/console.txt` et capture d'écran)
- ✅ Un coup de lame allumée tue le zombie (`one-hit kill: health 1.67 -> 0.0001`), le coup consomme 0,5 %.
- ✅ Triche « Invisible » cochée : le bourdonnement passe sur un émetteur du monde (`hum (invisible player,
  world emitter) start`), puis s'arrête à l'extinction.
- ✅ Cellule retirée du sabre (81 %), branchée sur le chargeur (deux fois, à 81 %).
- ❌ Le menu disait *Brancher une batterie de voiture* pour la cellule : corrigé ici.
- ❌ Erreur du jeu au clic droit près du chargeur (voir plus haut) : contournée ici.
- ✅ (en partie) La recharge : chargeur allumé, avec du courant, la cellule a pris environ 1 % (avis du joueur).
  C'est normal pour la durée : la cellule a été reposée sur le chargeur à 10:41:23 et la partie a été quittée
  vers 10:42, soit moins de 40 s réelles, environ 11 minutes de jeu (1 heure de jeu = 3 min 45 s réelles dans
  cette partie, mesuré sur la consommation de la lame : 5 % toutes les 45 s) : 3 % au plus attendus, moins si
  le chargeur a été allumé un peu après. La première pose (10:39:23 à 10:41:23) n'a rien changé (81 % à la
  reprise) : chargeur pas encore allumé. ⏳ une heure de jeu entière sur le chargeur (+17 % attendus).

Tests :
- ✅ banc d'essai hors jeu (`dev/test_saber.lua`, ALL OK) : nouveaux cas du menu (cellule seule renommée,
  batterie de voiture seule inchangée, mélange séparé en deux choix avec les mêmes actions du jeu, « Retirer
  la cellule » seulement quand c'est une cellule) et de la garde (objet sans image : « non » sans erreur ;
  objet avec image et nil : décision du jeu ; garde posée une seule fois) ; tous les cas précédents passent
- Test en jeu du 2026-11-29 (42.22.2, solo, `-debug` ; `console.txt`) :
  - ✅ plus aucune erreur au clic droit près du chargeur (garde posée au lancement de la partie, 0 erreur
    `ISEntityUI` contre 18 au test précédent)
  - ✅ la cellule se recharge : posée à 94 % à 11:06:52, reprise à 97 % à 11:07:55 (63 s réelles, environ
    0,36 heure de jeu dans cette partie : 6 % au plus si le chargeur était allumé tout du long)
  - ✅ un coup de lame allumée tue (santé 3,30 puis 1,99 → 0,0001) ; bourdonnement sur l'émetteur du monde en
    invisible
  - ✅ le menu du chargeur affiche « Brancher une cellule de sabre à plasma » (confirmé par le joueur)
  - ⏳ avec une cellule et une batterie de voiture dans l'inventaire (deux choix séparés)

## 0.1.7 — 2026-11-28

Demande du joueur : « le sabre laser devrait être très puissant : un coup et le zombie est mort ». Et :
« le bruit du sabre laser n'est pas très fort, j'ai juste entendu le bruit quand j'ai touché le zombie »
(journal : `hum skipped: player invisible` — la triche « Invisible » du mode debug était cochée).

- **Bourdonnement audible même en invisible** : la triche « Invisible » coupe tous les sons de l'émetteur du
  personnage (`CharacterSoundEmitter.playSound` renvoie 0). Le bourdonnement est alors joué sur un émetteur
  libre du monde (`getWorld():getFreeEmitter`), replacé sur le joueur 6 fois par seconde, en local seulement
  (`playSoundImpl(nom, false, nil)` : rien n'est envoyé aux autres joueurs, qui n'entendent pas un joueur
  invisible). Redevenu visible, le son revient sur le personnage, sans doublon. Banc d'essai : cas mis à jour.

- **Un coup de lame allumée tue un zombie** : nouvelle option de partie « Un coup de lame allumée tue un
  zombie » (`PlasmaSaber.OneHitKill`), **activée par défaut**. Un coup porté lame allumée tue le zombie
  touché, quelle que soit sa santé (jusqu'à 3 zombies par coup). La lame éteinte garde ses dégâts faibles.
  Une partie créée avant cette version reçoit l'option activée.
  - Pourquoi pas simplement plus de dégâts : un zombie a jusqu'à 3,8 de santé (`IsoZombie.resetForReuse`), et
    le jeu réduit encore les dégâts d'un coup avant de les retirer : 7 à 10 de dégâts ne tuaient pas toujours.
  - Comment : au moment du coup, avant que le jeu retire les dégâts (`IsoGameCharacter.Hit`), le mod met la
    santé du zombie à 0,0001. Les dégâts du jeu la font passer à 0 et c'est le jeu qui tue le zombie, par son
    chemin normal : compté dans les tués, et en multijoueur mort décidée par le serveur. Le mod n'appelle
    jamais `Kill` lui-même. Si le jeu ignore les dégâts du coup, le mod rend sa santé au zombie à l'image
    suivante.
  - Le coup mortel est posé avant la consommation du coup : le coup qui vide la cellule (et éteint la lame)
    tue encore.
  - Option désactivée : exactement le sabre de la 0.1.6.
- Textes : infobulle du sabre, infobulle de l'option « Multiplicateur de dégâts » (sans effet contre les
  zombies avec l'option), description de `mod.info` et de `workshop.txt` (FR et EN).
- Journal (`-debug`) : « one-hit kill: health … -> 0.0001 » à chaque coup qui touche un zombie lame allumée,
  « one-hit kill cancelled » quand le jeu ignore un coup.
- README (skill `pz-mod-docs`, mise à jour) : option, mode d'emploi, tableau des dégâts, « Comment ça marche »
  avec les preuves, sources du code du jeu, et nouvelle section **Multijoueur** (qui fait quoi, réglages de
  l'administrateur, comment tester, risques connus, dont ceux qui étaient dans « Limites connues »).

Tests :
- ✅ `luac -p` sur tous les fichiers Lua ; JSON des traductions valides
- ✅ banc d'essai hors jeu (dev/test_saber.lua, Lua 5.5, ALL OK) : santé en float comme dans le jeu ; lame
  allumée : un coup tue à 3,8, 3,5, 1,8 et 0,5 de santé, même avec des dégâts minuscules ; un coup qui touche
  3 zombies les tue tous ; coup ignoré = santé rendue à l'identique ; santé déjà sous 0,0001 laissée telle
  quelle ; le coup qui vide la cellule tue encore (le banc échoue si la consommation passe avant) ; sabre
  éteint : zombie seulement blessé, santé jamais changée par le mod ; autre arme et joueur touché : rien ;
  côté joueur du multijoueur : santé rendue, aucune consommation ; option désactivée : dégâts normaux, le coup
  consomme toujours ; tous les cas des versions précédentes passent encore
- ✅ `check_readme.py` : 0 erreur
- ⏳ en jeu : un coup de lame allumée tue un zombie (dont un « Résistant », option du jeu « Résistance ») et
  le compte une fois dans les zombies tués ; un coup qui touche 3 zombies ; sabre éteint toujours faible ;
  option désactivée : dégâts normaux ; une partie d'avant la 0.1.7 reçoit l'option activée ; le multijoueur,
  jamais testé (voir la section Multijoueur du README) ; et ce qui restait de la 0.1.6

## 0.1.6 — 2026-11-28

Corrections trouvées en relisant le code du jeu pour le README (aucune n'avait été vue en jeu).

- **Chargeur de batterie** : la cellule se recharge enfin. Le chargeur du jeu ajoute un peu de charge à
  chaque image puis arrondit au nombre entier d'« utilisations » inférieur ; avec 200 utilisations, chaque
  ajout tombait à zéro et la cellule ne se rechargeait jamais tant que le joueur restait à côté. La cellule
  a maintenant 10 millions d'utilisations (UseDelta 0.005 → 0.0000001) : 6 heures de jeu de 0 à 100 %,
  comme le promettaient la description du mod et la page Workshop.
- **Anciennes cellules** : le jeu sauvegarde le nombre d'utilisations, pas le pourcentage. Une cellule
  d'avant la 0.1.6 (1 à 200 utilisations) garde sa charge : elle est convertie quand on l'insère dans le
  sabre, quand on la branche sur le chargeur, quand la case d'un chargeur où elle est déjà posée est
  chargée par le jeu (avant que le chargeur ne la touche), ou (en solo) si le personnage la porte à
  l'ouverture de la partie. Les cellules que le mod crée portent une marque pour ne jamais être prises pour des anciennes.
  Une cellule déjà dans un sabre n'est pas concernée (sa charge est gardée en pourcentage).
- **Laboratoires** : le sabre et la cellule y apparaissent vraiment (liste TestingLab, environ 0,4 % et
  3 % par meuble avec le préréglage Apocalypse). La liste LaboratoryLockers, utilisée jusqu'ici, n'est
  tirée par aucune pièce du jeu.
- **Multijoueur** : le bourdonnement est arrêté par son identifiant, ce qui prévient aussi les autres
  joueurs (l'arrêt par nom ne leur était pas envoyé).
- Son d'un coup porté à un zombie au sol : celui de la lame quand elle est allumée (avant : tuyau en plomb).
- Clé KnockdownMod retirée du sabre (obsolète et sans effet).
- Textes : l'info-bulle de l'option « Durée d'une cellule » dit 15 minutes réelles (et non 10) pour
  240 minutes de jeu ; l'info-bulle de la cellule donne la durée de charge ; la page Workshop ne répète plus
  le « Mod ID », que le jeu ajoute lui-même, et cite tous les lieux des cellules, la réparation avec un
  autre sabre et le secteur « dans un bâtiment ».
- README : laboratoires sur la carte et dans les adresses, chargeur, anciennes cellules ; relu par un agent
  indépendant, dont les remarques sont corrigées (dont l'ancienne cellule déjà posée sur un chargeur).

Tests :
- ✅ banc d'essai hors jeu (dev/test_saber.lua, ALL OK) : la cellule lit son UseDelta dans le vrai script ;
  chargeur simulé image par image (60 images/s, journée de 1 h 30) : en une heure depuis 25 %, l'ancienne
  cellule reste à 25 %, la nouvelle monte à 41,60 % (attendu 41,67 %) ; ancienne cellule à 50 % lue,
  insérée et ressortie à 50 % ; conversion à l'ouverture de la partie (75 %) et au branchement sur le
  chargeur (20 %), puis marquée ; ancienne cellule déjà sur un chargeur convertie au chargement de sa case
  (60 %), une cellule déjà convertie n'y est pas retouchée ; une cellule marquée n'est jamais convertie ; bourdonnement arrêté par son identifiant ;
  son du coup au sol allumé / éteint
- ⏳ en jeu : recharge sur le chargeur (regarder la charge dans « Retirer la batterie (x %) » au bout d'une
  heure de jeu : environ +17 %), une ancienne cellule de la partie de test, butin des laboratoires,
  et ce qui restait de la 0.1.5 (volume du bourdonnement, réglage dans Options > Mods)

## 0.1.5 — 2026-11-27

Suite à l'écoute de la démo de la 0.1.4 : « beaucoup trop fort encore ».

- Bourdonnement de la lame allumée : volume de base 0,2 → 0,06, encore environ trois fois moins fort
  (−10,5 dB ; −20 dB par rapport à la 0.1.3).
- Nouvelle option du joueur dans *Options > Mods > Sabre à plasma* : « Volume du bourdonnement de la
  lame », de 0 (coupé) à 300, 100 = volume de base. Le réglage s'applique tout de suite, même lame
  allumée, et ne change que ce que le joueur entend (en multijoueur, les autres entendent le volume
  de base).
- Journal : « hum start #1, volume 100% » et « hum volume 40% » quand le réglage change.
- Fichier d'écoute (hors du mod) : essais_sons/6_demo_bourdonnement_tres_discret.wav (bourdonnement
  10 dB plus bas que dans la démo n° 5).

Tests :
- ✅ simulation Lua hors jeu : volume appliqué au démarrage, suivi du réglage (40 %, 250 %), arrêt à 0
  sans relance, reprise quand on remonte le réglage
- ⏳ écoute de la démo n° 6 et test en jeu (le réglage apparaît dans Options > Mods)

## 0.1.4 — 2026-11-27

Suite au test en jeu de la 0.1.3 : « c'est mieux pour les bruits, mais le bruit de fond du sabre allumé
devrait être beaucoup moins fort ».

- Bourdonnement de la lame allumée : volume 0,6 → 0,2, soit trois fois moins fort (environ −9,5 dB).
  Allumage, extinction, mouvements et coups ne changent pas.
- Fichier d'écoute (hors du mod, dossier essais_sons/) : 5_demo_bourdonnement_plus_discret.wav.

Tests :
- ❌ démo n° 5 écoutée par le joueur : bourdonnement « beaucoup trop fort encore » (corrigé en 0.1.5)

## 0.1.3 — 2026-11-27

Suite au 3ᵉ test de la 0.1.2 : « le bruit du sabre allumé est très bizarre ».

Cause trouvée en mesurant l'ancien bourdonnement : il mélangeait deux notes très proches (90 et 91 Hz),
qui font varier le volume de 4,4 dB deux fois par seconde (un « wa-wa » continu), plus une onde carrée
qui grésillait.

- Nouveau timbre de la lame : une seule note (90 Hz) et ses harmoniques, l'essentiel entre 150 et 600 Hz
  pour rester audible sur un ordinateur portable, un léger grésillement électrique vers 1800 Hz, une
  respiration à peine perceptible (moins de 1 dB au lieu de 4,4 dB). Même volume moyen qu'avant.
- Le même timbre sert à l'allumage, à l'extinction et aux mouvements de lame, qui perdent aussi le « wa-wa ».
- Fichiers d'écoute (hors du mod, dossier essais_sons/, non publié) : l'ancien bourdonnement, une démo du
  nouveau sabre (allumage, bourdonnement, coups, extinction) et deux autres timbres possibles
  (B grave et doux, C plus électrique) si le A ne plaît pas.

Tests :
- ✅ mesures hors jeu du nouveau bourdonnement : variation de volume 0,7 dB, raccord de boucle propre,
  74 % de l'énergie entre 150 et 600 Hz (comme avant), même volume moyen (−12,9 dBFS)
- ✅ écoute par le joueur hors du jeu : il aime la démo du nouveau sabre (allumage, bourdonnement A, coups,
  extinction), c'est-à-dire exactement les sons du mod : timbre A gardé
- ✅ lumière de la lame allumée (inchangée depuis la 0.1.0) : vérifiée par le joueur dans une chambre,
  lors d'une partie précédente
- ⏳ test en jeu du nouveau son ; extinction quand la cellule est vide, chargeur de batterie, recettes,
  sabre posé au sol, ceinture, multijoueur

Test en jeu du 2026-11-27 (42.22.2, solo, -debug, Invisible décoché), d'après console.txt et le joueur :
- ✅ aucune erreur Lua ; « hum start #1 » une seule fois ; coups à 0,5 % chacun
- ✅ le joueur trouve les sons mieux qu'avant
- ❌ bourdonnement de la lame allumée beaucoup trop fort (corrigé en 0.1.4)

## 0.1.2 — 2026-11-27

Suite au test de la 0.1.1 : le bourdonnement était relancé environ 6 fois par seconde (1147 fois
pendant que la lame était allumée). Le mod n'était pas en cause : la triche « Invisible » du mode debug était cochée, et le jeu
coupe alors tous les sons du personnage (vérifié dans le code du jeu :
CharacterSoundEmitter.playSound renvoie 0 pour un personnage invisible). Cela explique aussi les sons
absents de la vidéo de la 0.1.0 (allumage, extinction, grésillement et cellule passent par la même
fonction). Le fichier son boucle bien tout seul (loop = true est appliqué aux fichiers .wav,
vérifié dans le code du jeu).

- Personnage invisible : le bourdonnement n'est plus relancé dans le vide ; une seule ligne de
  journal (« hum skipped: player invisible ») et une note à l'allumage.
- Si le jeu refuse le son pour une autre raison : un seul essai par allumage
  (« hum start #1 FAILED (sound id 0) ») au lieu de 6 par seconde.
- Journal : baisse de charge lame allumée affichée au dixième (« 99.6% » au lieu de « 100% »).

Tests :
- ✅ simulation Lua hors jeu (personnage invisible, redevenu visible, son refusé)

Test en jeu du 2026-11-27 (42.22.2, solo, -debug, triche Invisible toujours cochée, God Mode décoché),
d'après console.txt :
- ✅ aucune erreur Lua dans tout le journal (ni du sabre, ni du Retro Ray Gun 0.2.3)
- ✅ cellule insérée (100 %), retirée (rendue à 100 %), puis remise (100 %) : la charge est conservée
- ✅ sabre allumé par le menu ; personnage invisible : une seule note et une seule ligne
  « hum skipped », plus aucun bourdonnement relancé dans le vide (0 au lieu de 1147)
- ✅ baisse de charge affichée au dixième (99.6 %, 94.8 %)
- ✅ chaque coup retire 0,5 % (97,9 → 97,4, 97,0 → 96,5, 95,7 → 95,2 %)
- ✅ sabre éteint tout seul en quittant les mains (« left hands », à 94 %)
- ⏳ sons et bourdonnement : toujours muets, la triche Invisible était encore cochée
- ⏳ lumière la nuit, extinction quand la cellule est vide, chargeur de batterie, recettes, sabre posé
  au sol, ceinture, multijoueur

2ᵉ test en jeu du 2026-11-27 (42.22.2, solo, -debug, God Mode coché, Invisible décoché en cours de partie),
d'après console.txt :
- ✅ aucune erreur Lua dans tout le journal
- ✅ sabre allumé encore invisible (note + « hum skipped »), puis dès la case Invisible décochée :
  « hum start #1 » une seule fois, sans aucune relance jusqu'à la sortie (plus de 4000 images, soit au
  moins 35 secondes à 120 images/s pour un fichier de 2 secondes) : le bourdonnement boucle tout seul
- ✅ 8 coups, 0,5 % chacun (98,3 → 91,8 %)
- ⏳ ce que le joueur a entendu (bourdonnement, mouvements, coups) : le journal ne le dit pas
- ⏳ lumière la nuit, extinction quand la cellule est vide, chargeur de batterie, recettes, sabre posé
  au sol, ceinture, multijoueur

3ᵉ test en jeu du 2026-11-27 (42.22.2, solo, -debug, God Mode coché, Invisible décoché), d'après
console.txt et le joueur :
- ✅ aucune erreur Lua dans tout le journal
- ✅ partie quittée sabre allumé puis rechargée : le sabre revient allumé (91 %) et le bourdonnement
  repart tout de suite
- ✅ extinction en quittant les mains (87 %) : « hum stop », le bourdonnement s'arrête
- ✅ rallumé à 87 % : « hum start #1 » une seule fois ; coups à 0,5 % chacun
- ❌ le joueur trouve le bruit du sabre allumé « très bizarre » (corrigé en 0.1.3)

## 0.1.1 — 2026-11-27

Suite au test en vidéo de la 0.1.0 (sons non vérifiables, lame un peu pâle dans le brouillard).

- Bourdonnement et sons de lame plus audibles sur des haut-parleurs d'ordinateur : même note grave
  (90 Hz) mais harmoniques bien plus fortes jusqu'à 450 Hz ; bourdonnement 0,35 → 0,6 ; allumage,
  extinction, mouvements et coups au volume maximal.
- Lame d'un bleu plus franc (modèle 3D, icônes, affiche).
- Lignes de test dans le journal (seulement avec -debug), préfixe [PlasmaSaber] :
  allumage / extinction avec la raison (player, cell empty, no charge, left hands, cell removed),
  refus d'allumer (not in hand, no cell, cell empty), touche pressée, chaque coup (charge avant → après),
  baisse de charge lame allumée tous les 5 %, cellule insérée / retirée avec sa charge, cellule
  fabriquée, « hum start #n » / « hum stop » (si #n augmente toutes les 2 s, le son ne boucle pas seul).

Tests :
- ✅ simulation Lua hors jeu avec les nouvelles lignes de journal

Test en jeu du 2026-11-27 (42.22.2, solo, -debug, triches Invisible et God Mode cochées), d'après
console.txt :
- ✅ aucune erreur Lua du mod
- ✅ cellule insérée (100 %), sabre allumé par le menu
- ✅ baisse de charge lame allumée, par paliers réguliers (100 → 95 → 90 → 88 %)
- ✅ chaque coup retire 0,5 % (93,8 → 93,3 → 92,8 %)
- ✅ sabre éteint tout seul en quittant les mains (« left hands », à 88 %), puis Retro Ray Gun utilisé
  sans souci
- ❌ bourdonnement relancé à chaque contrôle (1147 fois) : le jeu ne le jouait pas, le personnage étant
  invisible (voir 0.1.2)
- ⏳ sons (muets à cause de la triche Invisible), lumière la nuit, extinction quand la cellule est vide,
  retrait de la cellule, chargeur de batterie, recettes, sabre posé au sol, ceinture, multijoueur

## 0.1.0 — 2026-11-27

Première version.

- Sabre à plasma (arme à deux mains, lame longue, repère du katana) : modèle 3D poignée seule /
  poignée + lame bleue, icône rendue depuis le modèle.
- Allumé : dégâts 7–10, critique 40 %, coupe portes et arbres, sons de lame, lumière autour du
  joueur. Éteint : 0,2–0,4 (une poignée en métal), sons de tuyau.
- Allumer / éteindre : menu « Allumer / Éteindre » du jeu ou touche (Options > Mods).
- Cellule de sabre (200 utilisations) : insérer / retirer par clic droit ; consommée lame allumée
  (240 min de jeu) et à chaque coup (0,5 %) ; rechargeable sur le chargeur de batterie de voiture.
- Recettes : sabre (Électricité 5), cellule (Électricité 3, sort à 25 %). Réparation : 3 pièces
  électroniques. Butin rare.
- Options de partie : durée d'une cellule, charge par coup, dégâts, butin. Français et anglais.

Tests :
- ✅ simulation Lua hors jeu (insertion, allumage, coups, épuisement, retrait, rangement, recette)

Test en jeu du 2026-11-27 (42.22.2, solo, -debug, avec le Retro Ray Gun actif), d'après console.txt :
- ✅ le mod se charge par le lien Workshop, traductions FR/EN chargées, aucune erreur Lua du mod
- ✅ options de partie chargées (CellLifeMinutes 240, HitCost 0.5, DamageMultiplier 1.0,
  LootMultiplier 1.0), à côté de celles du Retro Ray Gun
- ✅ sabre pris en main → état « éteint » appliqué
- ✅ cellule insérée (charge 100 %), puis sabre allumé (état « allumé » appliqué)
D'après la vidéo du joueur (28 s, filmée au téléphone, de jour dans le brouillard) :
- ✅ clic droit sur le sabre : « Allumer » (menu du jeu) et « Retirer la cellule (100 %) » apparaissent
- ✅ message « Cellule : 100 % » au-dessus du personnage à l'allumage
- ✅ lame allumée visible dans les mains (bleu clair), tenue à deux mains, coups avec l'animation du katana
- ✅ des zombies tombent sous les coups
- ⏳ sons et bourdonnement : pas reconnaissables dans le son de la vidéo (bruit de la pièce, haut-parleurs
  qui rendent mal les graves : le bourdonnement est à 90 Hz)
- ⏳ lumière (on est en plein jour), baisse de la charge, extinction automatique, retrait de la cellule,
  chargeur de batterie, recettes, sabre posé au sol, accroche à la ceinture
- ⏳ multijoueur
