# Sculta (Sculpta) — génération 3D du projet

**Sculta est la base de toutes les générations 3D du projet** (décor, accessoires,
appareils, pièces sur mesure). On écrit une recette courte en Sculta-Pipe, on obtient
un maillage étanche vérifié (`WT=ok NM=0`), un GLB, un aperçu 4 vues PNG et un plan
coté SVG.

- Outil : [wrong-nebula/sculta](https://github.com/wrong-nebula/sculta) v0.4.7
  (nom d'origine « Forma » ; appelé « Sculpta » par l'utilisateur), licence
  GPL-3.0-or-later (binaire + `LICENSE` dans `tools/sculpta/`).
- Binaires locaux : `tools/sculpta/sculta.exe` (CLI) et `sculta-mcp.exe` (MCP stdio).
  Voir `tools/sculpta/README.md` (empreinte SHA-256 vérifiée, mise à jour).
- Skill agent : `.agents/skills/sculta/SKILL.md` ; référence rapide :
  `tools/sculpta/sculta.exe spec` (topics : `spec --topic deform|curves|uv|remesh|scene`).

## Règles de génération

1. **Source d'abord** : créer `sculpta/<nom>.sculta` (commentaires en français, pièces
   nommées, unités par défaut en mètres, Z-up, face avant vers −Y).
2. **Évaluer en strict** et exiger `WT=ok NM=0` sur chaque pièce, `--critique` sans
   avertissement (`INTERSECTING` = pièces qui s'emboîtent par erreur ; les contacts
   doivent être tangents, les pièces imbriquées volontairement évitées) :
   ```bash
   tools/sculpta/sculta.exe eval --strict --critique --scene \
     --out Godot/assets/sculpta/<nom>.glb \
     --render sculpta/<nom>.png --draw sculpta/<nom>.svg \
     sculpta/<nom>.sculta
   ```
   `--scene` est obligatoire pour exporter toutes les pièces nommées d'une assemblée
   (sinon seule la dernière est exportée). Les aides locales préfixées `_` restent
   hors de l'export. Pour limiter primitives et matériaux, regrouper dans une même
   pièce les primitives qui partagent un matériau (`[box(...), ...] | mat(...)`) et
   garder une pièce par famille de finition ; ne jamais renommer un matériau recoloré
   par `apply_palette`.
3. **Dans Godot** : charger via `Godot/scripts/sculpta_asset_library.gd`
   (`SculptaAssetLibrary.fitted("<nom>", max_w, max_d, max_h, yaw)` : échelle
   uniforme, pieds au sol, centré, méta `model_size`), toujours avec le repli
   procédural existant si le GLB manque. La conversion glTF Z-up → Y-up place la face
   avant Sculta (−Y) vers +Z dans Godot : `yaw 180` la tourne vers la caméra (−Z).
4. **Export sélectif** : ajouter le GLB (`res://assets/sculpta/<nom>.glb`) et, si
   nouveau, le script à `export_files` dans `Godot/export_presets.cfg`.
5. **Vérifier** : capture Vulkan de la scène (orientation, échelle, matériaux), puis
   `tests/smoke_test.gd` (790 vérifications) et `tests/grid_placement_test.gd`
   (300 vérifications) avec un APPDATA isolé, et démarrage headless de `Main.tscn`.
   `SculptaAssetLibrary.requested_paths` liste les GLB réellement demandés.

## Matériaux et conventions

- Matériaux PBR nommés par pièce : `mat("nom", color=(r,g,b), metallic=, roughness=,
  alpha=, emissive=, emissive_strength=, double_sided=)` ; couleurs sRGB.
- Palette du magasin : laque bleu nuit `(0.10, 0.15, 0.29)`, doré `(0.88, 0.68, 0.30)`
  métallique, perle `(0.90, 0.92, 0.95)`, verre `alpha=0.18` double face, écrans et
  lampes émissifs.
- Assemblage : une pièce par famille de matériau (liste de primitives passée à
  `mat(...)`, sans fusion `add`) ; les écarts et contacts se règlent par les dimensions
  exactes (`z0=`, `at=`). Les noms de matériaux utilisés par `apply_palette` restent stables.
- Échelle : modèle à sa taille réelle en mètres ; le jeu applique ensuite `fitted`
  (bornes `max_w`, `max_d`, `max_h`).

## Modèles générés

Les 9 GLB utilisés par le jeu sont dans `Godot/assets/sculpta/` et déclarés dans
`export_files` (`Godot/export_presets.cfg`). Les recettes et aperçus 4 vues
(`sculpta/<nom>.png`) des 17 modèles historiques restent dans `sculpta/` ; les 8
modèles retirés du jeu (râtelier à vélos, ardoise, parcelles et couches de carte)
n'ont plus de GLB dans `assets/sculpta/`.

### Props et pièces

| Modèle | Source | Taille (m) | Pièces | Usage |
| --- | --- | --- | ---: | --- |
| Présentoir vitré | `sculpta/showcase_pedestal.sculta` | 1,22 × 0,86 × 1,36 | 7 | Salle d'exposition : socle laqué, vitrine de verre, verrière lumineuse (7 primitives / 7 matériaux). |
| Chaise d'attente | `sculpta/waiting_chair.sculta` | 0,62 × 0,55 × 0,88 | 3 | Accueil (`_make_chair`, `SC.fitted`), 12 chaises d'attente. |
| Banc d'établi premium | `sculpta/premium_bench.sculta` | 1,72 × 0,94 × 1,83 | 11 | Pièce premium (`premium_bench`) ; palette `bench_lacquer`, `bench_mat`, panneau de fond statique `bench_board` (11 primitives / 11 matériaux). |
| Râtelier à vélos | `sculpta/bike_rack.sculta` | 1,90 × 0,95 × 1,00 | 9 | Retiré du jeu (ancien parvis) ; recette conservée. |
| Ardoise OUVERT | `sculpta/aframe_sign.sculta` | 0,74 × 0,62 × 0,97 | 3 | Retirée du jeu (ancien parvis) ; recette conservée. |
| Distributeur | `sculpta/vending_machine.sculta` | 0,94 × 0,82 × 2,12 | 8 | Intérieur boutique (`_build_shop_shell_sculpted`) ; 8 primitives / 8 matériaux. |
| Fontaine à eau | `sculpta/water_cooler.sculta` | 0,44 × 0,42 × 1,54 | 8 | Intérieur boutique. |
| Plante en pot | `sculpta/potted_plant.sculta` | 0,48 × 0,48 × 1,64 | 5 | Intérieur et parvis ; palette `leaf`, `pot`, `pot_rim`. |
| Coque de pièce débloquée | `sculpta/room_shell.sculta` | 13,9 × 7,9 × 1,64 | 10 | Emprise stricte 14 × 8 m, jointe aux pièces voisines : sol damier, bordures, murs bas, bandeau d'accent ; palette `floor_base`, `floor_a`, `floor_b`, `accent`, `wall`, `wall_dark`, `accent_band`. |
| Pièce verrouillée | `sculpta/room_locked.sculta` | 13,9 × 7,9 × 1,64 | 8 | Coque de chantier ouverte jointive (même emprise 14 × 8 m que `room_shell`) : dalle brute, joints en croix, murs bas, bandeau d'accent ; palette `wall_dark`, `base`, `wall`, `accent` ; cadenas, libellé et mobilier de chantier ajoutés par `shop_world.gd`. |
| Parcelle parking | `sculpta/lot_parking.sculta` | 13,9 × 7,9 × 0,14 | 9 | Retirée du jeu (dallage d'asphalte procédural) ; recette conservée. |
| Parcelle livraison | `sculpta/lot_delivery.sculta` | 13,9 × 7,9 × 0,14 | 8 | Retirée du jeu (dalle béton procédurale) ; recette conservée. |

### Couches de carte (coordonnées monde, `SC.raw`, à l'origine)

Seule `map_shop` est encore chargée par le jeu (`SC.raw`, coque de la boutique). Les
quatre autres couches ne sont plus chargées : la carte est un diorama épuré construit par
`_build_clean_ground`, `_build_promenade_decor` et `_build_shop_forecourt`. Les recettes
et aperçus sont conservés dans `sculpta/`.

| Couche | Source | Pièces | Poids | Contenu |
| --- | --- | ---: | ---: | --- |
| `map_ground` | `sculpta/map_ground.sculta` | 40 | 219 Ko | Prairie, route, bordures basses, caniveaux, drains, trottoirs dallés (nord coupé au bateau), marquage (passage piéton, arrêts, flèches), parvis continu de la boutique et de l'Accueil (sans tapis ni liseré d'entrée vitrée), rampe unique devant les parkings et la livraison, socle continu du complexe en trois blocs (coin nord-ouest en pelouse). |
| `map_shop` | `sculpta/map_shop.sculta` | 20 | 216 Ko | Boutique : sol damier, murs et boiseries, porte et porte de service, enseigne et auvent, comptoir et caisse, tapis, mur d'outils, horloge, cadres et fenêtres. Recette compacte : 20 primitives / 20 matériaux. |
| `map_street` | `sculpta/map_street.sculta` | 38 | 209 Ko | 11 réverbères (7 nord, 4 sud), bancs, corbeilles, bornes d'incendie, boîte aux lettres, abribus (auvent, verrière, plan, pub), panneau BUS, bacs à fleurs. |
| `map_greenery` | `sculpta/map_greenery.sculta` | 46 | 0,98 Mo | Arbres, haies, buissons, rochers, massifs, fosses d'arbres, bacs à fleurs du trottoir et du parvis (plus d'allée entre les modules du complexe). Régénérable avec `python sculpta/tools/gen_greenery.py` depuis la racine. |
| `map_skyline` | `sculpta/map_skyline.sculta` | 47 | 72 Ko | Immeubles lointains en silhouette (hors zone de jeu). |

Dans `world_shell.gd`, seule `map_shop` (coque de boutique, `_build_shop_shell`) est
chargée via `SC.raw()` ; `world_rooms.gd` charge `room_shell` de la même façon. Le test
de fumée vérifie les replis sans GLB Sculta (coques de pièces, présentoir et mobilier).

`SculptaAssetLibrary.apply_palette` alerte (`push_warning`) si une clé de palette ne
correspond à aucun matériau du GLB : un renommage dans un `.sculta` ne passe pas
inaperçu.

### Avertissements de lint connus

`eval --strict --critique --scene` renvoie `OK` sur les 17 modèles. Les contacts
d'assemblage volontaires (verre dans un cadre, outils posés, chaussée et rustines) sont
signalés en `PART_INTERSECTION` dans 9 modèles : `map_street` (bancs : fer<->bois),
`map_greenery`, `map_skyline`, `bike_rack`, `premium_bench`, `map_shop`,
`lot_parking`, `aframe_sign`, `lot_delivery`. Le lint signale aussi `THIN_WALL`,
`FLOATING_SHELL` et `EXTREME_ASPECT` sur les couches fusionnées (pièces multi-instances).
`map_ground`, `room_shell` et `room_locked` n'ont plus aucun `PART_INTERSECTION`.
Les modèles compactés (`map_shop`, `premium_bench`, `showcase_pedestal`, `vending_machine`)
regroupent volontairement plusieurs coques disjointes par matériau : le lint les signale
aussi en `FLOATING_SHELL` (et `THIN_WALL` / `EXTREME_ASPECT` pour `map_shop`), sans
erreur d'export. Ces avertissements n'empêchent pas l'export ; aucun défaut n'est visible
dans les captures Vulkan.

Aperçus : `sculpta/<nom>.png` (4 vues studio) pour les 17 modèles ; plans cotés
`sculpta/showcase_pedestal.svg` et `sculpta/map_ground.svg`.
