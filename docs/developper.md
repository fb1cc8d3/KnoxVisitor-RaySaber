# Pour développer

## Le dépôt

| Dossier / fichier | Rôle |
|---|---|
| `mod/` | le mod tel que le jeu le lit (`~/Zomboid/Workshop/PlasmaSaber` est un lien vers ce dossier), avec `workshop.txt` et `preview.png` pour le Workshop |
| `mod/Contents/mods/PlasmaSaber/42/media/scripts/PlasmaSaber/` | objets, modèles, sons, recettes, réparation |
| `.../media/sandbox-options.txt` | les 5 options de partie (page « Knox Ray Saber ») |
| `.../media/lua/shared/PlasmaSaber/PSB_Core.lua` | état allumé/éteint, coup qui tue un zombie, charge, consommation, recette de la cellule, conversion des anciennes cellules ; sur le serveur, sabre allumé sans cellule éteint (0.2.5) ; charge envoyée au seul porteur (0.2.6, `sendCharge`, `receiveCharge`) |
| `.../media/lua/shared/TimedActions/PlasmaSaber/PSB_CellActions.lua` | actions insérer / retirer la cellule (la charge part au seul porteur, 0.2.6) ; ancienne cellule branchée sur le chargeur |
| `.../media/lua/shared/TimedActions/PlasmaSaber/PSB_Drop.lua` | poser le sabre allumé : la lame reste allumée, l'heure de pose est notée (0.2.1) |
| `.../media/lua/client/PlasmaSaber/PSB_GroundGlow.lua` | lueur d'un sabre allumé posé au sol, chez chaque joueur (0.2.1) |
| `.../media/lua/client/PlasmaSaber/PSB_Client.lua` | menus, touche, bourdonnement, messages, options du joueur ; modèle du sabre tenu par les autres joueurs (0.2.5) ; charge reçue du serveur (0.2.6, `OnServerCommand`) |
| `.../media/lua/client/PlasmaSaber/PSB_Charger.lua` | noms des choix du chargeur de batterie pour la cellule ; garde contre l'erreur du jeu au clic droit près d'un chargeur (0.1.8) |
| `.../media/lua/server/PlasmaSaber/PSB_Loot.lua` | butin |
| `.../media/lua/shared/Translate/<LANGUE>/` | textes affichés (voir « Langues » plus bas) |
| `make_model.py` | le constructeur du sabre : génère les modèles 3D (`Saber.x`, `SaberLit.x`), leur texture peinte et l'icône du sabre ; style A « acier, caoutchouc noir, lame blanc chaud » par défaut (`--style=B` ou `--style=C` pour les deux autres variantes montrées au joueur) |
| `texkit.py`, `icone.py`, `rendu3d.py` | utilisés par `make_model.py` : uv dépliées et peinture de la texture ; icône en pixel art ; petit moteur de rendu de l'icône |
| `make_assets.py` | génère l'icône et la texture de la cellule, `icon.png`, l'affiche et les sons |
| `preview_model.py` | dessine un modèle `.x` en PNG, texture lissée comme en jeu, pour le vérifier sans Blender |
| `dev/test_saber.lua`, `dev/test_sol.lua` | bancs d'essai hors jeu (voir [essais.md](essais.md)) |
| `dev/hum_variants.py` | prototypes du bourdonnement et mesures (v0.1.3) |
| `docs/` | cette documentation ; `docs/images/` : images des README et de `docs/` ; `docs/images/serie/` : vignettes du bandeau de la série, faites par `serie_sync.py` |
| `essais_sons/` (ignoré par git) | fichiers d'écoute des sons, générés, pas dans le mod |
| `dist/` (ignoré par git) | ancienne façon de partager le mod avant le Workshop : un zip de la 0.1.6 avec un mode d'emploi `LISEZ-MOI.txt` écrit à la main, périmé (noms d'avant la 0.2.0, tutoiement). Plus utilisé |

`dev/disasm.py`, un lecteur du bytecode des méthodes du jeu, a été retiré le 18/12/2026. Les notes et entrées du
CHANGELOG plus anciennes qui disent « désassemblé » ou « lu dans le code Java » renvoient à cet outil ; le code du jeu
se vérifie maintenant par ses fichiers Lua et scripts, les signatures des classes et les essais en jeu.

## Installer pour développer

Lien symbolique de `~/Zomboid/Workshop/PlasmaSaber` vers le dossier `mod/` de ce dépôt, puis activer le mod dans
le jeu. Lancer le jeu avec `-debug` pour avoir les lignes de test `[PlasmaSaber]` dans `~/Zomboid/console.txt`.

```sh
ln -s "$PWD/mod" ~/Zomboid/Workshop/PlasmaSaber
```

## Commandes

```sh
python3 -I -B make_model.py mod/Contents/mods/PlasmaSaber/42          # modèles 3D, texture, icône du sabre (style A)
python3 -I -B make_assets.py mod/Contents/mods/PlasmaSaber mod        # cellule, icon.png, affiche, sons
lua dev/test_saber.lua mod/Contents/mods/PlasmaSaber/42/media         # test hors jeu (doit finir par ALL OK)
lua dev/test_sol.lua                                                   # sabre posé allumé (doit finir par ALL OK)
lua dev/test_sol.lua --mutations                                       # 42 versions cassées : toutes attrapées
```

Options du constructeur `make_model.py` :
- `--style=A` (par défaut), `--style=B` (« laiton, cuir, lame vert pâle ») ou `--style=C` (« peinture noire, lame
  bleu pâle ») : les trois variantes montrées au joueur le 2026-12-01. Seule A est dans le mod.
- `--sortie=<dossier>` : écrit les deux modèles et la texture dans ce dossier, pour un essai, sans toucher au mod.
- `--sans-icones` : refait les modèles et la texture, pas l'icône.

## Images de la documentation

Refaites en 0.2.1 (`docs/images/`). `S` = dossier `scripts/` du skill `pz-mod-docs` (hors dépôt).

```sh
M=mod/Contents/mods/PlasmaSaber/42; X=$M/media/models_X/PlasmaSaber; T=$M/media/textures
S=<dossier du skill pz-mod-docs>/scripts
cp $M/poster.png docs/images/affiche.png
python3 -I -B $S/png_tools.py upscale $T/Item_PSB_PlasmaSaber.png docs/images/icone_sabre.png 4
python3 -I -B $S/png_tools.py upscale $T/Item_PSB_SaberCell.png docs/images/icone_cellule_sabre.png 4
python3 -I -B preview_model.py $X/Saber.x $T/PlasmaSaber/Saber.png docs/images/rendu_sabre_eteint.png
python3 -I -B preview_model.py $X/SaberLit.x $T/PlasmaSaber/Saber.png docs/images/rendu_sabre_allume.png
```

L'icône de la cellule a été refaite de la même façon en 0.2.4.

Cartes ([ou-trouver.md](ou-trouver.md)) : `pz_map.py --overview --point "x,y,étage,légende" … --out
docs/images/ou_trouver.png` avec les 19 points de la légende de la carte, et `pz_map.py --point … --out
docs/images/carte_<ville>.png` avec les points de chaque plan. Les adresses viennent de `pz_where.py --loot
mod/.../PSB_Loot.lua --examples 20 --json` passé à `pz_map.py --from-where … --markdown`, et les chances de
`loot_chance.py --item <Module.Objet> --mod-loot mod/.../PSB_Loot.lua --scripts mod/.../media/scripts`.

Chaque carte existe en deux langues : en français (`x.png`) pour `README.fr.md` et docs/, en anglais (`x.en.png`)
pour `README.md` ; mêmes points, seuls les libellés changent. Depuis la racine du dépôt (les versions françaises
ci-dessous refont à l'octet près celles du dépôt, vérifié le 05/12/2026) :

```sh
S=<dossier du skill pz-mod-docs>/scripts
# vue d'ensemble : les 19 points, dans cet ordre (numéros de la légende)
python3 -I -B $S/pz_map.py --overview --lang fr --out docs/images/ou_trouver.png \
 --point "12723,1538,7,BD (Sabre)" --point "12482,1384,Armoire à fusils du prêteur (Sabre)" \
 --point "10757,10358,BD (Sabre)" --point "11786,6879,BD (Sabre)" --point "1764,14786,BD (Sabre)" \
 --point "12536,4240,Entrepôt militaire (Sabre, Cellule)" --point "12720,3969,Entrepôt militaire (Sabre, Cellule)" \
 --point "12552,3700,Usine de radios (Cellule)" --point "14542,4013,Entrepôt militaire (Sabre, Cellule)" \
 --point "1504,5524,Entrepôt militaire (Sabre, Cellule)" --point "2618,10928,Entrepôt militaire (Sabre, Cellule)" \
 --point "5546,12468,-16,Entrepôt militaire et labo souterrains (Sabre, Cellule)" \
 --point "13122,2975,Prêteur sur gages" --point "1996,6379,Prêteur sur gages" \
 --point "13593,1706,3,Labo (Sabre, Cellule)" --point "6489,5452,2,Labo (Sabre, Cellule)" \
 --point "7148,8221,1,Labo (Sabre, Cellule)" --point "8362,11614,Labo (Sabre, Cellule)" \
 --point "3802,14694,Labo (Sabre, Cellule)"
python3 -I -B $S/pz_map.py --overview --lang en --out docs/images/ou_trouver.en.png \
 --point "12723,1538,7,Comic store (Saber)" --point "12482,1384,Pawn shop gun locker (Saber)" \
 --point "10757,10358,Comic store (Saber)" --point "11786,6879,Comic store (Saber)" \
 --point "1764,14786,Comic store (Saber)" \
 --point "12536,4240,Army storage (Saber, Cell)" --point "12720,3969,Army storage (Saber, Cell)" \
 --point "12552,3700,Radio factory (Cell)" --point "14542,4013,Army storage (Saber, Cell)" \
 --point "1504,5524,Army storage (Saber, Cell)" --point "2618,10928,Army storage (Saber, Cell)" \
 --point "5546,12468,-16,Underground army storage and lab (Saber, Cell)" \
 --point "13122,2975,Pawn shop" --point "1996,6379,Pawn shop" \
 --point "13593,1706,3,Lab (Saber, Cell)" --point "6489,5452,2,Lab (Saber, Cell)" \
 --point "7148,8221,1,Lab (Saber, Cell)" --point "8362,11614,Lab (Saber, Cell)" \
 --point "3802,14694,Lab (Saber, Cell)"
# plans des villes
python3 -I -B $S/pz_map.py --lang fr --out docs/images/carte_muldraugh.png \
 --point "10757,10358,Magasin de BD (Sabre)" --point "10762,10336,Prêteur sur gages (Sabre, Cellule)"
python3 -I -B $S/pz_map.py --lang en --out docs/images/carte_muldraugh.en.png \
 --point "10757,10358,Comic store (Saber)" --point "10762,10336,Pawn shop (Saber, Cell)"
python3 -I -B $S/pz_map.py --lang fr --out docs/images/carte_west_point.png \
 --point "11786,6879,Magasin de BD (Sabre)" --point "11862,6818,Magasin d'électronique (Cellule)" \
 --point "12021,7134,Entrepôt radio (Cellule)" --point "11801,6804,-1,Labo en sous-sol (Sabre, Cellule)"
python3 -I -B $S/pz_map.py --lang en --out docs/images/carte_west_point.en.png \
 --point "11786,6879,Comic store (Saber)" --point "11862,6818,Electronics store (Cell)" \
 --point "12021,7134,Radio storage (Cell)" --point "11801,6804,-1,Basement lab (Saber, Cell)"
```

`pz_map.py` ajoute lui-même la rue la plus proche et la ville (« hors ville, côté … », en anglais « outside town,
near … »). Une virgule dans un libellé est gardée, sans l'espace qui la suit (« SABRE,CELLULE »).

## Documentation

```sh
S=<dossier du skill pz-mod-docs>/scripts
python3 -I -B $S/check_readme.py .                       # README.md, README.fr.md et docs/ : 0 erreur attendue
python3 -I -B $S/serie_sync.py KnoxVisitor-RaySaber      # bandeau de la série (jamais sans nom de dépôt)
python3 -I -B $S/serie_sync.py --check KnoxVisitor-RaySaber
```

`README.md` (anglais) et `README.fr.md` (français) ont les mêmes sections, les mêmes images et les mêmes chiffres ;
le bandeau entre `<!-- KNOX-SERIES:START -->` et `<!-- KNOX-SERIES:END -->` ne s'écrit pas à la main.

## Langues

| Langue | Code | Fichiers |
|---|---|---|
| Anglais | EN | `media/lua/shared/Translate/EN/` (`ContextMenu`, `IG_UI`, `ItemName`, `Recipes`, `Sandbox`, `Tooltip`, `UI`) |
| Français | FR | `media/lua/shared/Translate/FR/` (mêmes fichiers, plus `Mod.json`) |
| Espagnol | ES, ES_MX, ES_CL, AR | `media/lua/shared/Translate/ES/`, copié tel quel dans `ES_MX/`, `ES_CL/` et `AR/` ; plus `Mod.json` |
| Portugais du Brésil | PTBR | `media/lua/shared/Translate/PTBR/` ; plus `Mod.json` |
| Russe | RU | `media/lua/shared/Translate/RU/` ; plus `Mod.json` |
| Chinois simplifié | CN | `media/lua/shared/Translate/CN/` ; plus `Mod.json` |

Les traductions espagnole, portugaise, russe et chinoise sont faites par IA, corrections bienvenues. Pourquoi les
copies et les `Mod.json` : [technique.md](technique.md#langues). Contrôle :

```sh
python3 -I -B $S/check_translations.py . --game "<dossier Java du jeu>"
```

Note : le commentaire de `sandbox-options.txt` et quelques commentaires du Lua parlent encore de la page « Sabre à
rayons » ; la page s'appelle « Knox Ray Saber » en jeu depuis la 0.2.2 (`Sandbox_PlasmaSaber`, `UI_PSB_ModOptions`).

## Image Workshop (`mod/preview.png`)

Carré 512 × 512 au style de la série Knox (gabarit B, réclame pulp de 1954), comme les bannières des README. Il est
fait par `make_bannieres.swift`, l'outil de bannières du skill `pz-mod-docs` de l'auteur (hors dépôt), à partir de
l'image du mod : `CARRES=1 <binaire> <sortie>`, lancé depuis le dossier du script (il charge ses polices), puis
`B/<clé>_512.png` copié en `mod/preview.png`. Les scripts d'images du dépôt ne l'écrivent pas.
