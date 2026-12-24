# Audit Phase 0 — Refonte 3D, graphique, map et game feel

**Projet :** Electronics Repair Tycoon (Godot 4.8, Forward+)
**Date :** 2026-12-24
**Branche :** `refonte/audit-3d-graphique` (créée depuis `main`, HEAD `6f77331ff`, avec 81 fichiers déjà modifiés non commités avant l'audit : HUD/paramètres/rond d'expérience et captures)
**Périmètre :** audit statique et mesure réelle sur disque de `Godot/` (scripts, scènes, shaders, données, assets, `project.godot`, `export_presets.cfg`, outils, tests) et des sources `sculpta/`.
**Limites de cet audit :** aucun lancement de Godot (éditeur, smoke, grille, captures, export PCK) n'a été effectué par cet agent, car un autre processus les utilisait en parallèle. Les conclusions de rendu visuel (ombres, z-fighting effectif, qualitativement ressenti) sont donc limitées à ce que le code, les réglages et les métadonnées binaires permettent de prouver. Les tailles sont en octets réels et les volumes en Mo décimaux (1 Mo = 1 000 000 octets).

> **Mise à jour après remplacement complet :** les 37 GLB APK (8 props + 29 personnages `ch_*`), 40 sprites HUD et 6 atlas décrits ci-dessous comme utilisés sont désormais remplacés par des assets originaux (Sculta/Kenney/procéduraux/vectoriels) ; `scripts/apk_asset_library.gd` est supprimé, `export_presets.cfg` ne contient plus aucune entrée `assets/apk_game/` (129 entrées) et les sources restent conservées sur disque. Les constats chiffrés ci-dessous décrivent l'état initial de l'audit.

---

## 1. Inventaire réel de `Godot/`

### 1.1 Vue d'ensemble et explication de l'écart « ~47,8 Mo / 890 entrées »

| Mesure | Fichiers | Octets | Mo | Commentaire |
|---|---:|---:|---:|---|
| `Godot/` complet (avec `.godot/` et `tmp/`) | 28 532 | 230 777 696 | 230,78 | Cache d'import, binaire Godot local et captures de travail |
| `Godot/` hors `.godot/` et `tmp/` | **546** | **5 557 074** | **5,56** | Arborescence de travail réelle du projet |
| `Godot/.godot/` (ignoré par Git) | 27 813 | 191 285 098 | 191,29 | Cache d'import + `godot-tools/Godot_v4.8-stable_win64.exe` (159,71 Mo) |
| `Godot/tmp/` (ignoré par Git) | 173 | 33 935 524 | 33,94 | Captures `audit_portrait/` et `tycoon_hud_visual_check/` |
| Fichiers suivis par Git (tout le dépôt) | 797 | 67 740 311 | 67,74 | Dont `base référentielle/_extraits/` (captures de référence) |
| Fichiers Godot suivis par Git | 546 | 5 557 074 | 5,56 | Tous les fichiers hors caches sont suivis |
| Objets LFS locaux `.git/lfs` | — | — | 428 | Contenu réel des 412 fichiers LFS suivis |

**Écart avec l'inspection partielle « ~47,8 Mo, 890 entrées »** : ces chiffres ne se reproduisent pas sur ce checkout. L'arborescence `Godot/` hors caches fait 5,56 Mo pour 546 fichiers ; avec les caches locaux ignorés elle fait 230,78 Mo pour 28 532 fichiers ; tout le dépôt suivi (hors LFS non matérialisé ? non, fichiers de travail réels) fait 67,74 Mo pour 797 fichiers. Les tailles de 128–131 octets observées pour les PNG et GLB dans l'archive examinée correspondent exactement au format d'un **pointeur Git LFS texte** (`version https://git-lfs.github.com/spec/v1...`), pas à un PNG vide. L'explication la plus cohérente est donc que l'archive/l'export examiné a été produit sans résoudre LFS (`git archive` ou ZIP d'un clone sans `git lfs pull`), ce qui remplace chaque binaire LFS par un pointeur de ~130 octets. Sur le poste actuel, aucun des 412 fichiers LFS n'est un pointeur (voir §2). Aucun fichier corrompu ou vide n'a été trouvé.

### 1.2 Répartition par dossier

| Dossier | Fichiers | Octets | Mo |
|---|---:|---:|---:|
| `Godot/.godot/` (cache ignoré) | 27 813 | 191 285 098 | 191,29 |
| `Godot/tmp/` (travail ignoré) | 173 | 33 935 524 | 33,94 |
| `Godot/assets/apk_game/` | 318 | 2 800 325 | 2,80 |
| `Godot/scripts/` (38 `.gd` + 38 `.uid`) | 76 | 834 433 | 0,83 |
| `Godot/assets/kenney/` | 77 | 506 201 | 0,51 |
| `Godot/assets/sculpta/` | 18 | 481 277 | 0,48 |
| `Godot/tests/` | 7 | 391 586 | 0,39 |
| `Godot/assets/ui/` (10 aperçus + 10 `.import`) | 20 | 379 613 | 0,38 |
| Racine `Godot/` (docs, config, icône) | 6 | 84 202 | 0,08 |
| `Godot/tools/` | 8 | 65 357 | 0,07 |
| `Godot/shaders/` | 8 | 9 261 | 0,01 |
| `Godot/data/` (5 bâtiments + grille) | 6 | 4 364 | 0,00 |
| `Godot/scenes/` | 2 | 455 | 0,00 |

Sous-dossiers d'`assets/` (fichiers + `.import` inclus) :

| Sous-dossier | Fichiers | Octets | Mo |
|---|---:|---:|---:|
| `assets/apk_game/prison_empire/` | 144 | 1 766 621 | 1,77 |
| `assets/kenney/` | 77 | 506 201 | 0,51 |
| `assets/sculpta/` | 18 | 481 277 | 0,48 |
| `assets/ui/` | 20 | 379 613 | 0,38 |
| `assets/apk_game/tv_empire_tycoon/` | 66 | 311 646 | 0,31 |
| `assets/apk_game/idle_police_tycoon/` | 42 | 253 882 | 0,25 |
| `assets/apk_game/hotel_empire_tycoon/` | 48 | 247 225 | 0,25 |
| `assets/apk_game/police_chief/` | 12 | 199 014 | 0,20 |
| `assets/apk_game/empire_tv_tycoon/` | 6 | 21 937 | 0,02 |

Types de fichiers hors caches : 158 `.glb` (2,545 Mo), 57 `.png` (1,356 Mo), 45 `.gd` (scripts 38, tests 3, outils 4 ; 1,29 Mo), 216 `.import` (0,263 Mo), 3 `.md`, 1 `.cfg`, 4 `.gdshader`, 6 `.tres`, 2 `.txt` (licences Kenney), 1 `.godot` (`project.godot`), 50 `.uid`, 2 `.tscn`, 1 `.svg`. **Aucun fichier audio ni police n'est versionné sous `Godot/`** (les audios/polices existent seulement dans `apk_local/` local non suivi).

### 1.3 Top 20 des fichiers les plus lourds hors `.godot/` et `tmp/`

| Rang | Octets | Fichier |
|---:|---:|---|
| 1 | 316 621 | `Godot/assets/apk_game/prison_empire/textures/tx_prison_atlas.png` |
| 2 | 263 105 | `Godot/tests/smoke_test.gd` |
| 3 | 243 972 | `Godot/assets/sculpta/map_shop.glb` |
| 4 | 141 403 | `Godot/assets/apk_game/tv_empire_tycoon/textures/tx_tvempire_atlas.png` |
| 5 | 99 793 | `Godot/tests/grid_placement_test.gd` |
| 6 | 93 202 | `Godot/assets/apk_game/prison_empire/textures/tx_prison_atlas_2.png` |
| 7 | 90 438 | `Godot/assets/apk_game/hotel_empire_tycoon/textures/tx_atlas_hotelempire.png` |
| 8 | 80 944 | `Godot/assets/apk_game/prison_empire/models/P06_building_brick_pallet.glb` |
| 9 | 77 729 | `Godot/assets/apk_game/police_chief/textures/tex_police_nep_d.png` |
| 10 | 65 592 | `Godot/assets/apk_game/police_chief/models/lawmaker_car_1.glb` |
| 11 | 64 842 | `Godot/scripts/apk_gallery.gd` |
| 12 | 62 308 | `Godot/assets/apk_game/prison_empire/ui/sprites/icon_janitor.png` |
| 13 | 55 412 | `Godot/assets/sculpta/premium_bench.glb` |
| 14 | 54 554 | `Godot/scripts/hud.gd` |
| 15 | 54 348 | `Godot/ANALYSE_BASE_REFERENTIELLE.md` |
| 16 | 53 106 | `Godot/scripts/character_visual.gd` |
| 17 | 53 008 | `Godot/assets/apk_game/idle_police_tycoon/textures/tx_police_atlas.png` |
| 18 | 51 369 | `Godot/assets/ui/room_previews/showroom.png` |
| 19 | 50 942 | `Godot/assets/ui/room_previews/premium_lab.png` |
| 20 | 49 679 | `Godot/assets/ui/room_previews/storage.png` |

Pour mémoire, les fichiers les plus lourds de tout `Godot/` incluent les caches ignorés : `Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe` (159,71 Mo), les planches `Godot/tmp/audit_portrait/contacts/planche_04.png` (2,06 Mo), `planche_05.png` (1,83 Mo), `planche_02.png` (1,65 Mo) et les `.ctex` importés correspondants. Ces éléments ne sont pas suivis par Git (`.gitignore` couvre `Godot/.godot/` et `Godot/tmp/`).

---

## 2. Intégrité binaire et Git LFS

### 2.1 Git LFS

- `.gitattributes` définit la macro `lfs` (`filter=lfs diff=lfs merge=lfs -text`) et l'applique aux `*.png`, `*.jpg`, `*.jpeg`, `*.webp`, `*.ogg`, `*.wav`, `*.mp3`, `*.ttf`, `*.otf`, `*.glb`, `*.gltf`, `*.exe`, `*.dll`, `*.pdf` ; les sources texte sont en `eol=lf`.
- `git lfs ls-files -n` : **412 fichiers LFS** — 244 `.png`, 158 `.glb`, 5 `.dll`, 3 `.exe`, 2 `.jpg`.
- Contrôle de la copie de travail : **0 pointeur LFS** parmi les fichiers suivis (< 500 octets + signature `git-lfs.github.com/spec/v1`). Les objets LFS sont matérialisés localement (`.git/lfs` = 428 Mo).
- `git lfs status` : seules les modifications texte déjà présentes avant l'audit apparaissent (HUD, docs, scripts) ; aucune anomalie LFS.
- **Conséquence :** sur ce poste aucun `git lfs pull` n'est nécessaire. Sur un autre clone ou une archive, il faut exécuter `git lfs pull` (ou `git lfs install` puis checkout) avant d'inspecter les binaires. Les fichiers de 128–131 octets signalés dans le contexte préliminaire sont des pointeurs LFS non résolus, pas des PNG vides.

### 2.2 Contrôle des 57 PNG de `Godot/assets`

Méthode : lecture des 8 octets de signature, parcours de tous les chunks PNG avec vérification CRC32, décompression zlib des `IDAT`, contrôle `IHDR`/`IEND` et bornes alpha via Pillow.

- **57 PNG présents, 57 valides, 0 anomalie** (signature, CRC, zlib, IEND, dimensions non nulles).
- **Aperçus de salles (`assets/ui/room_previews/`, 10 fichiers)** : tous de vraies images **720×300, RGBA 8 bits, alpha 0..255**, 368 980 octets au total. Aucun n'est un pointeur ou un PNG vide.
  - `break_room.png` 46 283 o ; `delivery_zone.png` 18 318 o ; `laboratory.png` 44 367 o ; `office.png` 39 835 o ; `parking_part_1.png` 12 750 o ; `parking_part_2.png` 12 750 o ; `premium_lab.png` 50 942 o ; `reception.png` 42 687 o ; `showroom.png` 51 369 o ; `storage.png` 49 679 o.
  - **Anomalie réelle :** `parking_part_1.png` et `parking_part_2.png` sont **strictement identiques** (MD5 `3ad429f17c81ab92ca525cc599610657`, même taille 12 750 o), donc les deux parkings sont visuellement indiscernables dans le panneau de construction.
- **Atlas APK (6 fichiers)** : tous valides RGB 8 bits opaques — `tx_atlas_hotelempire.png` 256×256 (90 438 o), `tx_police_atlas.png` 256×256 (53 008 o), `tex_police_nep_d.png` 256×256 (77 729 o), `tx_prison_atlas.png` 512×512 (316 621 o), `tx_prison_atlas_2.png` 512×512 (93 202 o), `tx_tvempire_atlas.png` 512×512 (141 403 o).
- **Sprites d'interface (41 fichiers dans `assets/apk_game/*/ui/sprites/`)** : tous valides, dimensions 26×53 à 374×254 ; 36 RGBA avec alpha 0..255, 3 RGB opaques (empire TV), `icon_balance.png` alpha 210..255 (léger fond translucide), etc. 40 sont référencés par les tables `ICONS`/`SPRITES` (24 clés + 21 clés, 40 fichiers uniques utilisés) ; **1 seul est mort : `prison_empire/ui/sprites/icon_energy.png` (685 o)**, reliquat de l'ancienne icône éclair de réputation. Il est encore exporté.
- **Aucun fichier `.png` vide, tronqué ou corrompu.**

### 2.3 `.import` et `.uid`

- **216 fichiers `.import`**, **0 source manquante** (`*.png.import` et `*.glb.import` ont tous leur source).
- **0 asset importable sans `.import`** : les 4 `shaders/*.gdshader` n'ont pas de `.import`, ce qui est normal pour des shaders texte ; les 57 PNG, 158 GLB, l'icône SVG et les 6 `.tres` sont couverts.
- **1 `.uid` orphelin prouvé** : `Godot/tests/_balance_probe.gd.uid` sans `_balance_probe.gd` correspondant (les 38 scripts de `scripts/` ont chacun leur `.uid`).
- Aucun `.import` incohérent détecté ; les caches `.godot/imported` correspondants existent localement (27 813 fichiers).

---

## 3. Audit technique de chaque `.glb` (158 fichiers)

Méthode : parseur GLB Python (chunk JSON + BIN), comptage des primitives/triangles/sommets par nœud instancié, matériaux, textures, extensions, faces doubles, normales, et boîte englobante monde calculée en transformant les coins des accesseurs `POSITION` par les matrices de nœuds (TRS/matrix). Aucun GLB n'a échoué au parsing.

### 3.1 Totaux et répartition

- **158 GLB valides**, **2 544 692 octets (2,545 Mo)**, **46 032 triangles**, **70 298 sommets** (somme des nœuds instanciés).
- 112 GLB issus des APK commerciaux (tous avec textures externes), 37 Kenney (19 mobilier + 18 nature), 9 Sculta.
- 112 GLB APK : générateur `Tycoon APK extractor (UnityPy 1.25.4)`, extension `KHR_materials_unlit`, matériau(x) à **1 primitive / 1 matériau**, texture PNG externe (URI `../textures/...`), **0 texture embarquée**.
- 37 GLB Kenney : générateurs `UniGLTF-1.24` (19) et `UniGLTF-1.27` (18), sans texture embarquée, sans image externe, normales présentes partout.
- 9 GLB Sculta : générateur `sculta-core 0.4.7`, sans texture, normales présentes partout, 4 avec `KHR_materials_emissive_strength`.

| Groupe | Nb | Octets | Triangles | Sommets |
|---|---:|---:|---:|---:|
| `assets/apk_game/prison_empire` | 54 | 1 136 764 | 22 417 | 26 837 |
| `assets/sculpta` (9 GLB) | 9 | 470 308 | 8 100 | 12 979 |
| `assets/apk_game/police_chief` | 5 | 113 928 | 3 571 | 4 285 |
| `assets/apk_game/idle_police_tycoon` | 17 | 165 848 | 2 464 | 3 920 |
| `assets/apk_game/tv_empire_tycoon` | 17 | 85 428 | 1 772 | 2 580 |
| `assets/apk_game/hotel_empire_tycoon` | 19 | 116 352 | 1 686 | 2 748 |
| `assets/kenney/furniture` | 19 | 262 840 | 3 678 | 8 608 |
| `assets/kenney/nature` | 18 | 193 224 | 2 344 | 8 491 |
| **Total** | **158** | **2 544 692** | **46 032** | **70 298** |

### 3.2 Comparatif ciblé

| Fichier | Octets | Tri | Sommets | Prim. | Mat. | Img | Faces doubles | Normales manquantes | Dimensions X×Y×Z (m) | Bas Y | Centre XZ |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---:|---|
| `sculpta/map_shop.glb` | 243 972 | 4 534 | 7 208 | 51 | 36 | 0 | 0 | 0 | 14,6 × 4,035 × 9,5839 | −0,105 | (0 ; −0,592) |
| `sculpta/room_shell.glb` | 37 416 | 548 | 1 076 | 10 | 7 | 0 | 0 | 0 | 14,0 × 1,739 × 8,0 | −0,100 | (0 ; 0) |
| `sculpta/room_locked.glb` | 14 776 | 180 | 316 | 8 | 4 | 0 | 0 | 0 | 14,0 × 1,739 × 8,0 | −0,100 | (0 ; 0) |
| `sculpta/premium_bench.glb` | 55 412 | 936 | 1 390 | 18 | 12 | 0 | 0 | 0 | 1,72 × 1,83 × 0,97 | 0 | (0 ; 0,005) |
| `sculpta/showcase_pedestal.glb` | 36 676 | 612 | 820 | 14 | 7 | 0 | 1 | 0 | 1,215 × 1,355 × 0,855 | 0 | (0 ; 0) |
| `sculpta/vending_machine.glb` | 32 712 | 388 | 768 | 14 | 12 | 0 | 0 | 0 | 0,94 × 2,12 × 0,89 | 0 | (0 ; 0,035) |
| `sculpta/waiting_chair.glb` | 12 256 | 196 | 328 | 3 | 3 | 0 | 0 | 0 | 0,62 × 0,88 × 0,55 | 0 | (0 ; −0,025) |
| `sculpta/water_cooler.glb` | 12 740 | 160 | 260 | 8 | 6 | 0 | 0 | 0 | 0,44 × 1,54 × 0,49 | 0 | (0 ; 0,035) |
| `sculpta/potted_plant.glb` | 24 348 | 546 | 663 | 5 | 5 | 0 | 0 | 0 | 0,79 × 1,66 × 0,68 | 0 | (0,005 ; 0) |
| `apk_game/prison_empire/models/P06_building_brick_pallet.glb` | 80 944 | 1 482 | 2 204 | 1 | 1 | 1 ext. | 1 | 0 | 1,198 × 1,031 × 1,683 | 0 | (−0,075 ; −0,091) |
| `apk_game/police_chief/models/lawmaker_car_1.glb` | 65 592 | 2 120 | 2 576 | 1 | 1 | 1 ext. | 1 | 1 | 2,375 × 1,616 × 6,328 | +0,238 | (0 ; 0) |
| `apk_game/prison_empire/models/P07_workshop_lab_tools_lvl_05.glb` | 40 684 | 638 | 1 104 | 1 | 1 | 1 ext. | 1 | 0 | 2,516 × 3,275 × 0,661 | +0,004 | (0,016 ; 0,008) |
| `apk_game/prison_empire/models/ch_worker_strong.glb` | 31 812 | 714 | 723 | 1 | 1 | 1 ext. | 1 | 1 | 0,853 × 1,717 × 0,528 | 0 | (0 ; 0,070) |

Les 5 autres GLB Sculta (total 9) : les 9 sont couverts ci-dessus ou dans le détail ci-dessous. Poids comparé : `premium_bench.glb` (55,4 Ko, 18 primitives, 12 matériaux) pèse plus que `room_shell.glb` (37,4 Ko, 10 primitives, 7 matériaux) et `room_locked.glb` (14,8 Ko), avec seulement 936 triangles : le coût vient des **surfaces/matériaux**, pas de la géométrie.

### 3.3 Anomalies géométriques et matériaux prouvés

- **57 GLB sur 158 ont au moins une primitive sans `NORMAL`** (57 primitives au total) : 29 dans `prison_empire` (dont les 29 personnages et des props), 17 dans `tv_empire_tycoon`, 6 dans `hotel_empire_tycoon`, 5 dans `police_chief` ; 0 chez Kenney et Sculta. Impact actuel limité car ces GLB sont `KHR_materials_unlit` ; **bloquant pour un passage en PBR éclairé** sans recalcul des normales.
- **113 GLB sur 158 ont au moins un matériau `doubleSided`** : les 112 GLB APK (1 matériau chacun) + `sculpta/showcase_pedestal.glb` (1 matériau, le verre). Les matériaux `showcase_pedestal.glb` et `water_cooler.glb` utilisent `alphaMode: BLEND` (ainsi qu'un matériau Kenney).
- **112 GLB APK référencent 6 textures externes** (les 6 atlas du §2.2) via des URI relatives ; aucune image n'est embarquée dans les GLB, aucun buffer n'est externe. En export sélectionné, ces atlas ne figurent pas dans `export_files` (voir §4).
- **Pivots / bas à Y=0 :**
  - Les 3 coques Sculta de carte (`map_shop`, `room_shell`, `room_locked`) ont un `minY` de −0,10/-0,105 m (plinthe/socle volontairement enterré) ; `map_shop` n'est pas centré en Z (centre −0,592) et déborde de 0,035 m en Y au-delà de 4 m.
  - Les 6 props Sculta sont propres : bas à Y=0, centrés à ±0,035 m près.
  - **6 GLB APK ont `minY < −0,05`** (`hq_construction_reception_keys_shelve` −0,609 m, `P00_office_picture_02` −0,476 m, arbre TV −0,064 m…) et **12 ont `minY > 0,05`** (voitures 0,24–0,45 m, panneaux muraux 1,06–1,09 m, palette 0,26 m). Les helpers `GlbFit.fit_grounded` / `boxed_model` recentrent au sol à l'exécution ; les pivots bruts ne sont donc pas normalisés.
  - Les 37 GLB Kenney ont des empreintes non centrées (ex. `bookcaseClosed` : centre XZ (0,2 ; −0,125) pour 0,4×0,25 m ; `tree_detailed` `minY = −0,05`) ; recentrés à l'exécution par `KenneyAssetLibrary.fitted/boxed`.
  - **Orientation avant :** les personnages APK regardent +Z et sont tournés de 180° par `ApkAssetLibrary.character_model` (`apk_asset_library.gd:383-389`) ; les props reçoivent des lacets codés en dur (180°, 90°, etc.) dans `world_rooms.gd`/`world_shell.gd`. Aucune convention d'orientation n'est stockée dans les GLB ; c'est un point de fragilité pour toute refonte.
- **Coût en draw calls/matériaux :** `map_shop.glb` = **51 primitives / 36 matériaux** pour 4 534 triangles (une coque de boutique) ; `premium_bench` = 18/12 pour 936 triangles ; `showcase_pedestal` = 14/7 ; `vending_machine` = 14/12 ; `room_shell` = 10/7. Les 112 GLB APK sont à 1 primitive/1 matériau. Les GLB Kenney sont à 1–5 primitives. La géométrie totale est très légère (46 k triangles) ; le risque de performance est dans les **appels de dessin, les matériaux et les nœuds**, pas dans le nombre de triangles.

### 3.4 Sources `sculpta/*.sculta` vs GLB exportés

- **17 sources `.sculta`** dans `sculpta/` pour **9 GLB** dans `Godot/assets/sculpta/`. Les 8 sources sans GLB exporté : `aframe_sign.sculta`, `bike_rack.sculta`, `lot_delivery.sculta`, `lot_parking.sculta`, `map_greenery.sculta`, `map_ground.sculta`, `map_skyline.sculta`, `map_street.sculta` (cette dernière modifiée à 00:31, après `map_shop.glb` à 00:00). Elles correspondent à d'anciennes couches de carte/extérieur non utilisées par le jeu actuel (qui construit l'extérieur en procédural) ; à archiver ou réintégrer volontairement.
- Les 9 GLB Sculta ont été générés par `sculta-core 0.4.7` ; les horodatages `.sculta` → `.glb` sont cohérents pour les 9 (ex. `map_shop.sculta` 23:58 → `map_shop.glb` 00:00 ; `room_shell.sculta` 02:57 → GLB 02:58). Les sources sont donc la référence reproductible.
- Des aperçus PNG/SVG (`sculpta/*.png`, `*.svg`) et `sculpta/tools/gen_greenery.py` existent hors de `Godot/` et ne sont pas exportés.

### 3.5 Cohérence `Godot/data/buildings/*.tres` et `assets/sculpta/`

| Ressource `.tres` | `prop_type` / `prop_id` | Pipeline réellement utilisé par `world_rooms.gd` | Écart |
|---|---|---|---|
| `cash_register.tres` | `monitor` / `reception_register` | `_create_room_item_base` → poste APK `hotel:hq_management_desk` + `h5_reception_computer` ; repli Kenney puis APK | Aucun GLB Sculta « caisse » ; dépendance APK |
| `deco_plant.tres` | `plant` / `deco_plant` | `_create_room_item_base` → tirage parmi 5 plantes APK ; repli `_make_potted_plant` (Sculta `potted_plant`) | La plante Sculta n'est que le repli, pas le choix principal |
| `display_shelf.tres` | `shelf` / `display_shelf` | `shelf` → APK `police:ps_01_obj_labshelf_02` puis Kenney `bookcaseClosedWide/Closed`, puis APK prison ; le Sculta `showcase_pedestal` n'est utilisé que pour `showcase_pedestal` | Aucun présentoir Sculta pour `display_shelf` ; mélange APK → Kenney → APK |
| `outdoor_kiosk.tres` | `counter` / `outdoor_kiosk` | `counter` → `_create_shop_counter` 100 % procédural | Aucun asset 3D dédié ; le kiosque n'existe pas comme modèle |
| `waiting_bench.tres` | `table` / `break_sofa` | `table` + `break_sofa` → sofa APK `police:ps_01_obj_sofa_02`, repli Kenney `loungeSofa`, repli APK `P07_visitroom_couch_lvl_04` | **Incohérence directe** : un « banc d'attente » pointe vers `break_sofa` ; `waiting_chair.glb` et `waiting_bench` ne sont pas liés |

De plus, ces 5 ressources ne pilotent que la **grille logique interne** (`BuildingCatalog`, `PlacementManager`, activée en debug F9 et dans les tests) : le mobilier réel de jeu est défini séparément dans `GameContent._room_items()` (`content.gd:224-276`, **31 appels `_room_item`** répartis sur 8 pièces intérieures ; les 3 parcelles extérieures ont une liste vide) et construit par `_create_room_item_base` (`world_rooms.gd:551-778`). `data/buildings/` n'est donc pas la source de vérité du mobilier affiché.

---

## 4. Audit des scripts, scènes, shaders, outils et export

### 4.1 Rôle de chaque script (38 scripts, 19 271 lignes)

| Script | Lignes | Rôle et points d'attention |
|---|---:|---|
| `apk_asset_library.gd` | 389 | Accès centralisé aux assets APK (icônes/sprites `ICONS` 24 clés, `SPRITES` 21 clés, 29 personnages `CHARACTERS`, `ROOM_ICONS`), chargement/cache, `fitted_model`/`boxed_model`, shader UV2 des bras. Point d'entrée de toute la dépendance runtime `apk_game`. |
| `apk_gallery.gd` | 1 719 | Galerie de développement des assets `apk_local/` (hors `Godot/`), non exportée. Outil lourd (64,8 Ko) mais isolé. |
| `bench_visual.gd` | 195 | Établi 3D : structure procédurale + outil APK `P07_workshop_lab_tools_lvl_05` + équipements Pro/Expert procéduraux ; `unique_mat` ×4 par établi ; `set_tier` construit les extras au premier palier >0. |
| `building_catalog.gd` | 73 | Charge les 5 `data/buildings/*.tres`, expose `all/by_id/has/load_errors`. Utilisé par la grille interne, pas par le mobilier de jeu. |
| `building_data.gd` | 226 | Resource de configuration des objets plaçables (dimensions, zones, accès, coût, prop_type/prop_id/couleur/échelle/yaw). |
| `character_visual.gd` | 1 097 | Personnages : GLB APK + shader de pose procédurale (`character_pose.gdshader`), visage fusionné/yeux, coiffures/accessoires procéduraux de repli, donut de progression. Matériaux de pose et donut créés par acteur ; matériau de visage et masques de visage mis en cache statique. |
| `content.gd` | 354 | Source unique du contenu : 5 paliers de boutique, 3 paliers d'établis, 12 slots, grades techniciens/accueil, 2 caisses, formations/outils, 9 appareils, 3 segments, 5 contrats, 11 pièces (positions, `floor`, `accent`), 31 modules de pièce, points de service/file/chaises. |
| `economy.gd` | 113 | Formules centralisées (coûts, revenus, qualité/réputation, XP/niveau, contrats, bornes). |
| `game.gd` | 1 216 | Simulation et actions, boucle, ticks, sauvegarde/chargement orchestrés. |
| `game_clients.gd` | 540 | Clients, file, patience, encaissement, avis, tâches. |
| `game_contracts.gd` | 81 | Contrats : activation, progression, récompenses, expiration. |
| `game_core.gd` | 286 | État, constantes, signaux (14), initialisation, formatage. |
| `game_menus.gd` | 281 | Lignes des 6 onglets du menu à partir de l'état du jeu. |
| `game_reception.gd` | 255 | Accueil, caisse, téléphone, bonus de retour. |
| `game_save.gd` | 983 | Sauvegarde atomique v3, lecture/validation, migration v1/v2, copies de sécurité, verrous. |
| `glb_fit.gd` | 42 | AABB des maillages et `fit_grounded` : normalise échelle et pied au sol pour les 3 bibliothèques GLB. |
| `grid_cell.gd` | 21 | Données d'une case de grille. |
| `grid_config.gd` | 32 | Resource `GridConfig` : `cell_size` 1 m, `grid_origin` (−35, −4), valeurs par défaut. |
| `grid_debug_overlay.gd` | 286 | Overlay de debug F9 de la grille logique (ArrayMesh de lignes/quads, 2 matériaux partagés, `cast_shadow` off). |
| `grid_manager.gd` | 809 | Source de vérité de la grille : conversion monde/cellule, états, occupants, zones, obstacles, connectivity. |
| `grid_placement_preview.gd` | 264 | Fantôme de placement : réutilise le pool de dalles, 5 matériaux unshaded/alpha, pas de shader dédié ni Flèche d'orientation/Fresnel. |
| `hud.gd` | 1 295 | HUD 720×1280 : barre supérieure (rond d'expérience, étoile réputation, diamant niveau, horloge), aide, paramètres, page de niveau, toasts, tutoriel, refresh. |
| `hud_menu.gd` | 651 | Menu 6 onglets, lignes/cartes employés, confirmation en 2 temps. |
| `hud_popups.gd` | 671 | Popups cadeau/retour, modales et gestion du focus. |
| `hud_rooms.gd` | 746 | Panneau de pièce, modules à achat unique, aperçu PNG verrouillé (`room_previews/<id>.png`), bouton CONSTRUIRE. |
| `hud_style.gd` | 927 | Palette, `HudGlyph` (icônes APK + repli vectoriel), `XpRingBadge`, styles 9-slice PET, contrat des couches. |
| `kenney_asset_library.gd` | 188 | Charge les 37 GLB CC0 Kenney, remappe les matériaux via palettes `NATURE_PALETTE`/`FURNITURE_PALETTE` (matériaux partagés en cache), `fitted`/`boxed`. |
| `main.gd` | 205 | Point d'entrée : instancie `TycoonGame`, `ShopWorld`, `GameHUD`, applique la fenêtre portrait desktop, autosave 30 s, fermeture sûre. |
| `placement_manager.gd` | 908 | Unique créateur/déplaceur/retireur d'objets plaçables, valide via `PlacementValidator`, scan et événements. |
| `placement_validator.gd` | 584 | Chaîne de règles de validation (bornes, zones, collisions, accès, connectivité). |
| `prop_factory.gd` | 207 | Fabrique procédurale (BoxMesh/CylinderMesh/SphereMesh/CapsuleMesh) ; `mat()` met les matériaux en cache, `unique_mat()` en crée par appel, un maillage neuf par primitive. |
| `sculpta_asset_library.gd` | 131 | Charge les 9 GLB Sculta, `fitted`/`raw`/`apply_palette` ; `apply_palette` duplique les matériaux **par appel** (pas de cache global). |
| `shop_world.gd` | 1 145 | Monde : racines de scène, caméra orthographique, synchro personnages/établis/clients, déplacements et séparation acteurs, entrées souris/clavier, grille interne F9. |
| `weather_system.gd` | 290 | Pluie GPUParticles3D (1 000 particules, shader `rain_mask`), nappe de brume (shader `fog_layer` + masque intérieur 512×512), éclairs Tween. |
| `world_atmosphere.gd` | 208 | `WorldEnvironment` (ACES, glow, SSAO, saturation 1,28, fog désactivé), soleil DirectionalLight3D, horloge/fondu 0,6 s jour/crépuscule/nuit, météo déléguée. |
| `world_base.gd` | 410 | Constantes du monde (ISO, bornes caméra, obstacles acteurs, `APK_ROOM_SHELLS` 7 pièces, `MAP_BOUNDS_RECT`), primitives de placage, marquages au sol, plantes/chaises. |
| `world_rooms.gd` | 778 | Construction des 10 pièces annexes (`Room_<id>`) : coque APK prioritaire (7 pièces), repli Sculta `room_shell`/`room_locked` puis procédural, marquages de sol, décor sparse, comptoirs, mobilier acheté. |
| `world_shell.gd` | 665 | Coque boutique `map_shop` Sculta (repli procédural), comptoir, caisse, enseigne/niveau, colliders de clic des pièces, extérieur (socle 92×64, pelouse, parvis, placette/fontaine, terrasse, massifs, arbres, lampadaires). |

### 4.2 Shaders, scènes, réglages moteur, outils et données

- **Shaders existants (4)** : `character_pose.gdshader` (déformation procédurale des personnages APK, unshaded/cull_disabled, UV2 de bras), `donut.gdshader` (jauge de progression des personnages, depth test désactivé), `fog_layer.gdshader` (nappe de brume, masque pièces), `rain_mask.gdshader` (pluie masquée dans les pièces). Aucun shader de fantôme/contour/sélection, de découpe/transparence des murs, de vitrage/écran/feuillage animé ni de grille de construction.
- **Scènes** : `Godot/scenes/Main.tscn` = 4 lignes, 169 octets, racine `Node3D` avec seulement `main.gd` ; **aucun `WorldEnvironment`, lumière, caméra, map ou racine de salles n'est éditable dans une scène**. `ApkGallery.tscn` = 286 octets (galerie de dev, non exportée). Toute la scène 3D est construite en code par `main.gd` + `ShopWorld.setup()` (`shop_world.gd:12-55`) : `Characters`, `Benches`, `Customers`, `Rooms`, `Props`, `Exterior`, `Weather`.
- **`project.godot`** : `renderer/rendering_method="forward_plus"` (l. 31), `msaa_3d=2` (4×, l. 32), ombre directionnelle 4096 (l. 33), filtre doux qualité 2 (l. 34), viewport 720×1280, fenêtre 540×960, `canvas_items`/`expand`, non redimensionnable, orientation portrait 1, pas de limite FPS.
- **`world_atmosphere.gd`** : `TONE_MAPPER_ACES` (l. 15), glow activé intensité 0,45 / bloom 0,08 / seuil 1,05 (l. 17-20), SSAO 1,1 / 1,15 (l. 21-23), **saturation 1,28** (l. 26), **fog désactivé** (l. 27), ombre 4 splits 85 m blur 1,4 (l. 34-37). 1 OmniLight par pièce (7 pièces + boutique), 2 OmniLight de lampadaires ; lampes sans ombre.
- **Outils** : `capture_screens.gd` (784 l., 74 vues, `EXPECTED_SHOTS := 74`, save dédiée) ; `room_preview_gen.gd` (101 l., 10 aperçus 720×300 transparents, MSAA 4×, caméra ortho 7,55, cible et direction communes, appelle le privé `world._build_room_node`) ; `perf_benchmark.gd` (623 l., 3 vues, historique JSON, save dédiée) ; `grid_scan.gd` (29 l.).
- **Données** : `grid_config.tres` = `cell_size=1.0`, `grid_origin=Vector2(-35,-4)` ; 5 `.tres` dans `data/buildings/` (voir §3.5). Aucun fichier de thème/material/environment `.tres` : toutes les couleurs et réglages sont en dur dans les scripts.
- **Tests** : `smoke_test.gd` (19 fonctions `_test_*`), `grid_placement_test.gd`, `apk_gallery_test.gd` (test séparé de la galerie, non listé dans les commandes de vérification standard).

### 4.3 Traçage complet des dépendances `assets/apk_game/` et autres packs

**Bilan quantitatif (scan statique des littéraux + tables de `apk_asset_library.gd` + `APK_ROOM_SHELLS`) :**

| Catégorie | Sur disque | Utilisés runtime | Exportés | Commentaire |
|---|---:|---:|---:|---|
| GLB `apk_game` | 112 | **92** | 112 | 29 personnages, 7 coques de pièce, 12 modèles `world_shell`, 48 noms `world_rooms`, 8 `world_base`, 1 `bench_visual` (union 92) |
| PNG UI `apk_game` (sprites) | 41 | **40** | 41 | 40 via `ICONS`/`SPRITES` ; `icon_energy.png` mort mais exporté |
| Atlas PNG externes | 6 | 6 (dépendance des 112 GLB) | **0 dans `export_files`** | À ajouter ou vérifier dans le PCK |
| **Total `apk_game`** | **159** | **138** (+6 atlas → 144)** | **153** | 153 entrées = 112 GLB + 41 sprites ; 1,833 Mo sur 3,543 Mo exportés |

- **20 GLB `apk_game` inutilisés** (présents sur disque, exportés, aucun usage hors galerie) : 4 `hotel_empire_tycoon` (`hq_construction_reception_keys_shelve`, `hq_management_coat_rack`, `hq_management_lamp_02`, `hq_management_table_01`), 6 `idle_police_tycoon` (`ps_01_car_01_01`, `ps_01_obj_bulletinboard_lvl_01`, `ps_01_obj_desk_04_01`, `ps_01_obj_labfridge_lvl_02_01`, `ps_01_obj_police_car_01_01`, `ps_01_obj_police_car_02_01`), 4 `police_chief` (`lawmaker_car_1`, `props_city_plants_2`, `vehicle_car_1`, `vehicle_car_2`), 3 `prison_empire` (`P07_workshop_bicycle_bike_lvl_09_02`, `P07_workshop_bicycle_bike_lvl_10_02`, `P08_reception_deco_fountain`), 3 `tv_empire_tycoon` (`tv_channel01_exterior_bussign`, `tv_dressing_trashcan_01`, `tv_maintenance_broom_01_01`). Total **267 100 o (260,8 Ko)** + `icon_energy.png` 685 o = **267 785 o (261,5 Ko)** exportés inutilement.
- **Personnages** : les 29 GLB `ch_*` sont utilisés via `CHARACTERS` (`apk_asset_library.gd:107-126`) et `CharacterVisual._build` ; `character_model` est appelé pour tous les rôles. Les tests vérifient 26 ancrages de visage et 29 modèles (`smoke_test.gd:3756-3769`, `3837-3844`).
- **Coques de pièces** : `APK_ROOM_SHELLS` (`world_base.gd:39-47`) mappe 7 pièces (`reception` → `tv_cleaners_zone_01`, `storage` → `tv_powerroom_zone_01`, `laboratory` → `tv_control_zone_01`, `office` → `tv_office_zone_01`, `premium_lab` → `tv_makeup_zone_01`, `showroom` → `tv_dialynew_zone_01_part_01`, `break_room` → `tv_breakroom_zone_01`). `world_rooms.gd:45-57` utilise `APK.boxed_model("tv:"+model_key, 14, 8, 2.0, 0)` pour ces 7 pièces, **même verrouillées** (`_build_room_node:90`). `room_shell.glb` et `room_locked.glb` ne sont que les replis Sculta si la coque APK manque (`world_rooms.gd:93, 110`).
- **Autres packs** : 37 GLB Kenney exportés (tous), 9 GLB Sculta exportés (tous), 10 aperçus UI sur disque (0 exporté). Les 37 Kenney sont utilisés comme replis ou éléments de décor (nature/plantes/fleurs/arbres, mobilier de pièce et de salle de pause), les 9 Sculta en priorité pour `map_shop`, `room_shell`/`room_locked` (repli), `premium_bench`, `showcase_pedestal`, `vending_machine`, `waiting_chair`, `water_cooler`, `potted_plant`.
- **Licences** : `Godot/assets/kenney/furniture/License.txt` et `nature/License.txt` sont des CC0 1.0 valides (2 fichiers, 1 789 o au total). Aucun `CREDITS.md` ni licence pour `assets/apk_game/` (assets de jeux commerciaux tiers : Prison Empire Tycoon, TV Empire Tycoon, Hotel Empire Tycoon, Idle Police Tycoon, Police Chief, Empire TV Tycoon) ; `base référentielle/_extraits/LISEZ-MOI.md` confirme que le jeu principal en utilise une partie. **Risque juridique majeur non résolu.**

### 4.4 Audit de l'export (`export_presets.cfg`)

- `export_filter="resources"` (l. 9) = « ressources sélectionnées et dépendances » ; `export_files` (l. 10) = **248 entrées**, **3 543 672 o (3,543 Mo)** cumulés sur disque ; `exclude_filter="tests/*,tools/*"` (l. 12).
- Répartition des 248 entrées : **153 `assets/apk_game/*` (1,833 Mo)**, 37 Kenney, 9 Sculta, 5 `data/buildings`, 1 `data/grid`, 4 shaders, 37 scripts (sur 38 : seul `apk_gallery.gd` est exclu), 1 `Main.tscn`, 1 icône.
- **CRITIQUE — 10 aperçus de salle absents de la liste blanche** : `export_files` ne contient **aucun** `assets/ui/room_previews/*.png`, alors que `hud_rooms.gd:279-281` charge dynamiquement `res://assets/ui/room_previews/%s.png` par chaîne construite. Le test smoke ne vérifie que scripts/données/shaders/scènes et l'existence des entrées listées (`smoke_test.gd:2754-2773`) ; il ne détecte pas cet oubli. En mode « ressources sélectionnées », ces PNG chargés par chemin dynamique ne sont pas des dépendances déclarées : ils manqueront dans le build (aperçu vide à la place dans le panneau CONSTRUIRE).
- **MAJEUR — 6 atlas PNG absents de la liste blanche** : les 112 GLB APK référencent des textures externes (`tx_prison_atlas.png`, `tx_prison_atlas_2.png`, `tx_tvempire_atlas.png`, `tx_atlas_hotelempire.png`, `tx_police_atlas.png`, `tex_police_nep_d.png`) qui ne figurent pas dans `export_files`. Godot inclut normalement les dépendances des ressources sélectionnées, mais la liste blanche est incomplète et le smoke ne vérifie pas cette dépendance ; à ajouter explicitement et à confirmer par un export PCK réel.
- **MINEUR/MAJEUR — 21 assets exportés inutilement** : 20 GLB (260,8 Ko) + `icon_energy.png` (685 o) = 261,5 Ko, listés au §4.3. Aucun test ne compare la liste exportée aux usages réels.
- **Hors export confirmés** : `ApkGallery.tscn` et `apk_gallery.gd` absents (vérifié par le smoke, `smoke_test.gd:2773`) ; `tests/*` et `tools/*` absents et filtrés ; `apk_local/` hors `Godot/` ; caches `.godot`/`tmp` ignorés. En revanche `apk_asset_library.gd` **est exporté et requis** par le jeu.
- **Conséquence juridique** : exiger l'isolement complet d'`apk_game` de l'export suppose de remplacer d'abord 92 GLB (dont 29 personnages et 7 coques de pièce), 40 sprites UI et 6 atlas utilisés par le runtime, puis d'adapter les tests (26 ancrages de visage, 29 modèles, coques de pièce, sprites HUD). En l'état, retirer `apk_game` de l'export casserait le jeu et les tests ; **ne pas supprimer ni exclure le dossier sans remplacement validé**.

### 4.5 Défauts concrets supplémentaires (prouvés par le code)

- **Aucune navigation ni collision physique pour les personnages** : recherche `NavigationRegion3D|NavigationAgent3D|NavigationMesh` = 0 occurrence dans `Godot/scripts` et `Godot/scenes`. Les seuls `StaticBody3D` sont les colliders de clic des pièces (`world_shell.gd:275-289`, couche 2) et les proxys de grille (`shop_world.gd:481-604`). Les déplacements utilisent des rectangles codés en dur `ACTOR_MAIN_OBSTACLES` (`world_base.gd:79-84`) appliqués uniquement dans l'atelier principal (`shop_world.gd:857-939`, `check_main`), plus une séparation manuelle entre acteurs (`953-979`). Risque de traversée des murs/mobilier dans les annexes et de blocage hors atelier principal.
- **Caméra** : orthographique fixe (`ISO_OFFSET` 1,1,−1, `world_base.gd:23`) ; pas de rotation, pas de pitch lié au zoom, pas de gestes tactiles/pincement (seulement souris right-drag + molette + clavier dans `shop_world.gd:729-821`) ; amortissement exponentiel correct (`1 - exp(-6.5*delta)` l. 819) ; bornes strictes `CAM_BOUNDS_MIN/MAX` ; zoom 0,10–1,8 ; `focus_room` cible lissée mais pas d'annulation explicite d'un tween (pas de tween de caméra). Les tests de cadrage portrait existent (`grid_placement_test.gd:915-959`).
- **Aucune animation de déblocage/upgrade/suppression** : `create_tween` n'apparaît que dans `hud.gd:878` (toasts) et `weather_system.gd:114` (éclairs). `_on_room_updated`/`_sync_rooms` reconstruisent les nœuds immédiatement ; aucun nuage de poussière, squash/stretch, secousse de refus, flèche de rotation 3D ou indicateur de gain flottant. Le fantôme de placement n'a qu'un matériau StandardMaterial3D transparent unshaded (`grid_placement_preview.gd:49-62`), sans contour Fresnel.
- **Rendu / direction artistique** : `world_atmosphere.gd` utilise ACES avec saturation 1,28, glow 0,45/bloom 0,08/SSAO et **fog désactivé** ; cible demandée « sobre, minimaliste-stylisé, sans sur-saturation » → écart de calibration. `project.godot` force MSAA 4× et ombre 4096 sans preset mobile. Les pièces n'ont pas de thème matériau/sol propre unifié : chaque pièce a une couleur `floor`/`accent` et une OmniLight teintée, mais le rendu principal vient des coques APK (7 architectures différentes) + repli Sculta unique + procédural ; aucun shader de découpe des murs frontaux, aucun matériau partagé `.tres`, aucun système de sélection/survol 3D.
- **Hybride procédural / GLB / doublons** : `bench_visual.gd:52` utilise l'outil APK `P07_workshop_lab_tools_lvl_05` sur un établi procédural ; `world_rooms.gd:564` utilise `SC.fitted("premium_bench")` pour le module premium ; `world_base.gd:222` utilise `SC.fitted("waiting_chair")` avec repli APK `P08_visitroom_chair_lvl_01` ; `data/buildings/waiting_bench.tres` pointe vers `break_sofa`. Plantes : Sculta `potted_plant` (repli) vs Kenney `pottedPlant` (repli) vs 5 plantes APK en choix principal + 6 plantes APK de décor. Distributeurs : Sculta `vending_machine` (choix principal boutique) vs APK `P08_reception_decoration_vendingmachine` (repli et mobilier pause). Fontaine : Sculta `water_cooler` (boutique) vs APK `hotel:hq_construction_water` (salle de pause). Assises : Sculta `waiting_chair`, APK `P08_visitroom_chair_lvl_01`, APK `h1_rte_chair`, `h2_office_armchair`, `ps_01_obj_sofa(_02)`, Kenney `chairDesk`/`loungeSofa`/`loungeDesignSofa`.
- **Matériaux/mémoires dupliqués** : `SculptaAssetLibrary.apply_palette` (`sculpta_asset_library.gd:74-126`) crée un dictionnaire `made` local et `duplicate()` les matériaux à chaque appel (donc par instance de plante/établi/coque) ; `PropFactory.box/cyl/sphere/capsule` créent un maillage neuf par primitive (`prop_factory.gd:59-91`) même si le matériau est partagé ; `CharacterVisual` crée un `ShaderMaterial` de pose et un `ShaderMaterial` de donut par acteur (`character_visual.gd:494, 534`) et utilise `load()` du shader de pose à chaque acteur (`l. 531`) ; `_floor_gfx_material()` crée un matériau par appel pour certains marquages.
- **Ombres** : `cast_shadow` n'est désactivé que dans 14 occurrences (`character_visual` 3, `grid_debug_overlay` 1, `grid_placement_preview` 3, `weather_system` 2, `world_base` 4) ; les centaines de boîtes plates de sol/pelouse/parvis/tapis de `world_shell.gd` (`_build_clean_ground`, `_build_promenade_decor`, `_build_shop_forecourt`) et les boxes de `PropFactory` conservent l'ombre par défaut. Les coques APK et GLB gardent aussi leurs ombres.
- **`room_preview_gen.gd`** : génère bien les 10 aperçus avec le même cadrage, mais appelle une méthode privée `world._build_room_node(room)` (couplage fort), ignore le HUD et n'utilise pas `_sync_rooms` ; les deux aperçus parking sont identiques octet pour octet (MD5 identiques), car `_build_lot_slab` ne distingue pas `parking_part_1` et `parking_part_2` (`world_rooms.gd:311-339` : même dalle, mêmes lignes, même bande jaune).
- **Points de données / magie** : positions et couleurs des pièces et modules dans `content.gd` ; dimensions/layouts des meubles et positions de props codés en dur dans `world_rooms.gd`/`world_shell.gd` (ex. positions de plantes, luminaires, cadres, caisses, `14.0 × 8.0` répété dans `world_rooms`, `world_base`, `weather_system:_build_interior_rects`) ; `waiting_bench.tres` incohérent ; aucun lien entre `content.gd` et `data/buildings/*.tres`.
- **Nommage** : `sculpta/` (dossier et assets), extension `.sculpta`, classe `SculptaAssetLibrary`, mais skill `.agents/skills/sculta/SKILL.md` et binaire `tools/sculpta/sculta.exe`/commandes `sculta` : double graphie documentée comme volontaire dans `AGENTS.md`, à conserver mais à expliciter dans `CREDITS.md`/docs pour éviter les futures erreurs. Les noms de fichiers APK contiennent des fautes d'origine (`P07_mantainance_shelf_lvl_5-6`, `ch_PE00_prisoner_13_strong_redeemd`) : ne pas les renommer sans mise à jour des tables. Scripts en `snake_case`, classes en `PascalCase`, constantes en `MAJUSCULES` : cohérents.
- **Documentation** : `base référentielle/_extraits/LISEZ-MOI.md` annonce encore **71 captures** (l. 29, 65, 296, 314) et un ancien HUD (éclair, 71 vues) alors que `tools/capture_screens.gd` et `ANALYSE_BASE_REFERENTIELLE.md` sont à **74 vues** (74 PNG présents dans `base référentielle/_extraits/electro_fix/isometrique/`) ; `Godot/README.md` ne mentionne pas le rond d'expérience/page de niveau (documenté dans `AGENTS.md`). `tests/_balance_probe.gd.uid` orphelin.
- **Fichiers locaux ignorés** : `Godot/tmp/audit_portrait` (33,9 Mo) et `Godot/.godot` (191,3 Mo) sont bien hors Git ; ne pas les committer ; les nettoyer localement si de l'espace est nécessaire (non requis).

### 4.6 Ce qui est déjà bien fait (à préserver)

- Bibliothèques d'assets centralisées et dotées de replis : `ApkAssetLibrary` (cache scènes/textures, `_missing`, `arm_weighted_mesh` mis en cache), `KenneyAssetLibrary` (palette remappée et cache de matériaux), `SculptaAssetLibrary` (palette par nom), `GlbFit` (recentrage au sol).
- `GameContent` et `TycoonEconomy` centralisent contenu et formules ; sauvegarde atomique v3 avec migrations, copies horodatées, verrous et modales testées.
- Shader de pose des personnages APK avec masque UV2 et cache des maillages/visages ; repli procédural complet si les GLB manquent (et test dédié `_test_sculpta_fallback`).
- Météo native Godot avec masque intérieur partagé pluie/brume et fondu 0,6 s ; transitions d'heure lissées ; pas d'allocation par frame dans `weather_system._process` (mise à jour des uniforms seulement au changement) ; `_frame_actors` réutilisé dans `shop_world`.
- Outils de contrôle sérieux : `capture_screens.gd` (74 vues, sauvegarde isolée, installation atomique), `perf_benchmark.gd` (3 scènes, historique, sauvegarde isolée), `room_preview_gen.gd` (cadrage homogène), 19 tests smoke + test grille, test galerie séparé.
- Export sélectif avec `ApkGallery`/`apk_gallery.gd`, tests et outils exclus ; smoke vérifiant scripts/données/shaders/scènes et existence sur disque.
- Licence Kenney CC0 présente dans les deux packs ; `.gitattributes` LFS correct ; `.gitignore` couvre caches/exports/locaux ; dépôt Git sain localement.

---

## 5. Tableau priorisé des problèmes et corrections proposées

| Priorité | ID | Chemin exact | Preuve mesurée | Impact | Correction proposée |
|---|---|---|---|---|---|
| **CRITIQUE** | C1 | `Godot/export_presets.cfg:10` ; `Godot/scripts/hud_rooms.gd:279-281` | 10/10 PNG `assets/ui/room_previews/*.png` absents de `export_files` (0 entrée), chargés par `res://assets/ui/room_previews/%s.png` construit à l'exécution ; smoke ne teste pas ce dossier | Aperçus vides dans le panneau CONSTRUIRE du build exporté | Ajouter les 10 PNG à `export_files` (ou sélectionner le dossier) et ajouter un test smoke qui vérifie les 10 aperçus + les 6 atlas dans la liste blanche |
| **CRITIQUE** | C2 | `Godot/assets/apk_game/**` ; `apk_asset_library.gd:1-389` ; `export_presets.cfg:10` | 153 entrées APK exportées (1,833 Mo) ; 92/112 GLB, 40/41 sprites UI, 6 atlas utilisés au runtime ; 29 personnages, 7 coques de pièce ; aucune licence/CREDITS pour ces assets commerciaux | Risque juridique majeur ; impossible d'exclure `apk_game` sans casser le jeu/tests actuels | Ne pas supprimer le dossier. Plan de remplacement validé (personnages originaux modulaires, props/coques originaux), drapeau de migration, puis retrait de l'export et mise à jour des tests ; en attendant documenter la provenance et le risque dans `CREDITS.md` |
| **MAJEUR** | M1 | `Godot/export_presets.cfg:10` ; 112 GLB `assets/apk_game/**/models/*.glb` | 6 atlas PNG référencés en URI externes par 112 GLB, absents de la liste blanche ; 112 GLB en `KHR_materials_unlit` avec textures externes | Textures possiblement manquantes dans un export sélectif si la résolution de dépendances ne les embarque pas | Ajouter les 6 atlas à `export_files` ; vérifier le PCK par export réel et test automatisé |
| **MAJEUR** | M2 | `Godot/export_presets.cfg:10` ; `Godot/tests/smoke_test.gd:2754-2773` | 20 GLB (267 100 o) + `icon_energy.png` (685 o) exportés sans référence runtime ; smoke sans contrôle d'usage réel | Poids et surface juridique inutiles (261,5 Ko), dette de liste blanche | Retirer ces 21 entrées de l'export (garder les sources jusqu'à validation) ; ajouter un contrôle des références/assets morts |
| **MAJEUR** | M3 | `Godot/scenes/Main.tscn` (169 o, 4 lignes) ; `shop_world.gd:12-55` ; `world_atmosphere.gd:7-46` | 1 seul nœud racine + script ; 0 nœud `WorldEnvironment`/lumière/caméra/map éditable ; 7 racines créées en code | Scène non éditable visuellement, refonte/lisibilité et débogage lourds | Créer des scènes `.tscn` (World, Map, Rooms, CameraRig, Environment) ou au minimum exposer les nœuds racine dans une scène éditée, en gardant l'API `Main.tscn` (propriétés `game/world/hud`) et les tests |
| **MAJEUR** | M4 | `world_base.gd:79-84` ; `shop_world.gd:857-939` ; absence de `NavigationRegion3D` | 0 NavigationRegion/Agent/Mesh ; obstacles acteurs = 1 rect comptoir + 4 murs atelier principal seulement ; annexes/extérieurs sans collisions ; pas de collisions meubles | Traversées de murs/meubles dans les annexes, blocages de circulation | Ajouter collisions statiques simples (`BoxShape3D`) par pièce/meuble et `NavigationRegion3D` ou zones navigables recalculées au déblocage/placement ; tests de cheminement |
| **MAJEUR** | M5 | `world_rooms.gd:45-57, 90-129, 563-566` ; `world_base.gd:39-47` ; `bench_visual.gd:52` ; `world_shell.gd:146-197` | 7 coques APK + repli Sculta unique + procédural ; 92 GLB APK ; `premium_bench` 18 prim/12 mat ; doublons plantes/distributeurs/fontaines/assises | Incohérence visuelle multi-styles, dépendance juridique, coût de draw calls | Bible artistique (`ART_DIRECTION.md`) ; un seul pipeline par famille (Sculta prioritaire, Kenney en repli CC0, APK isolé) ; unifier coques/salles ; réduire primitives/matériaux des GLB Sculta |
| **MAJEUR** | M6 | `world_atmosphere.gd:15-37` ; `project.godot:31-35` ; `shaders/` | ACES + saturation 1,28 + glow 0,45 + fog désactivé ; MSAA 4× ; ombre 4096 ; 0 shader de sélection/fantôme/découpe/grille ; ombres par défaut sur mobilier plat | Rendu hors cible « sobre/minimaliste », pas de lisibilité coupe/selection, surcoût | Calibrer ACES/AgX, saturation ~1,05–1,15, fog léger, bloom discret ; désactiver les ombres des surfaces plates ; ajouter shaders partagés fantôme/sélection/découpe/grille et matériaux `.tres` |
| **MAJEUR** | M7 | `sculpta_asset_library.gd:74-126` ; `prop_factory.gd:59-91` ; `character_visual.gd:494, 531-534` | `apply_palette` duplique par appel ; `BoxMesh.new()`/`CylinderMesh.new()` par primitive ; 2 ShaderMaterial par acteur | Coût mémoire/CPU de construction et draw calls ; pas de MultiMesh (0 occurrence) | Cache global de matériaux pour `apply_palette`, cache de maillages primitifs par clé, matériaux de pose partagés avec paramètres par instance ; `MultiMeshInstance3D` pour feuillage/marquages répétés |
| **MAJEUR** | M8 | `data/buildings/waiting_bench.tres` ; `data/buildings/*.tres` ; `content.gd:224-276` ; `world_rooms.gd:551-778` | 5 `.tres` incohérents avec les 9 GLB Sculta (`waiting_bench` → `prop_type=table`, `prop_id=break_sofa` ; `deco_plant` → APK ; etc.) ; 31 modules définis séparément dans `content.gd` | Source de vérité multiple, mobilier affiché non déterminé par `data/` | Aligner `data/buildings/` sur les vrais pipelines/modèles et mapper les modules de `content.gd` vers ces ressources (ou documenter la séparation grille debug / mobilier de jeu) |
| **MINEUR** | m1 | `assets/ui/room_previews/parking_part_1.png` et `parking_part_2.png` ; `world_rooms.gd:311-339` | MD5 identique `3ad429f17c81ab92ca525cc599610657`, 12 750 o chacun | Aperçus indistinguables, identité des parkings faible | Différencier les deux parcelles (marquages, numérotation, butées, végétation) puis régénérer via `room_preview_gen.gd` |
| **MINEUR** | m2 | `Godot/tests/_balance_probe.gd.uid` ; docs | 1 `.uid` orphelin ; `base référentielle/_extraits/LISEZ-MOI.md` dit 71 captures (l. 29, 65, 296, 314) vs 74 ; README sans rond d'expérience | Dette documentaire | Supprimer l'UID orphelin ; mettre à jour LISEZ-MOI/README/ANALYSE (74 vues, HUD actuel) |
| **MINEUR** | m3 | `Godot/assets/sculpta/` vs `sculpta/` ; `.agents/skills/sculta` ; `tools/sculpta/sculta.exe` | 17 `.sculta` pour 9 GLB exportés ; 8 sources orphelines (dont `map_street.sculta` postérieure à `map_shop.glb`) ; double graphie `sculta`/`sculpta` | Confusion mainteneurs, assets sources non suivis par le pipeline | Documenter la graphie volontaire ; archiver ou réintégrer les 8 `.sculta` non exportés ; ajouter un script de régénération unique |
| **MINEUR** | m4 | `world_rooms.gd:150-153` ; `world_shell.gd:313-475` ; `world_shell.gd:555-633` | Props APK/Kenney/Sculta mélangés dans une même pièce ; 10 arbres APK + 10 bosquets Kenney + 8 massifs + 6 plaques de fleurs = nombreux nœuds séparés | Bruit visuel et draw calls | Regrouper la végétation en `MultiMeshInstance3D`, limiter le nombre de props par salle, unifier les teintes via `ART_DIRECTION.md` |
| **MINEUR** | m5 | `grid_placement_preview.gd:45-62` ; `shop_world.gd:684-727` ; `README.md` / `AGENTS.md` | Fantôme StandardMaterial plat ; grille interne F9 uniquement ; AGENTS impose « pas d'interface joueur de grille » ; `R`, clics et Échap déjà gérés en debug | Demande Phase 5 « mode construction joueur » en conflit avec la conception documentée | Ne pas réintroduire d'UI de placement joueur sans décision explicite ; améliorer le fantôme/overlay debug (shader, flèche, feedback refus) et conserver F9 |

---

## 6. Plan d'exécution par lots atomiques (Phases 1 à 6)

### Phase 1 — Pipeline, intégrité, licences, export
1. **Lot 1.1 (export)** : ajouter les 10 `assets/ui/room_previews/*.png` et les 6 atlas APK à `export_files` ; retirer les 20 GLB inutilisés + `icon_energy.png` ; ne rien supprimer du disque. Ajouter dans `smoke_test.gd` des assertions : existence et liste blanche des aperçus, des atlas, absence d'entrées APK inutilisées.
2. **Lot 1.2 (licences/docs)** : créer `CREDITS.md` (Kenney CC0, Sculta, assets APK listés par jeu avec provenance et risque juridique, polices/aucun asset audio embarqué) ; mettre à jour `LISEZ-MOI.md` (74 captures), `README.md` (rond d'expérience/page niveau), corriger l'UID orphelin.
3. **Lot 1.3 (qualité base)** : documenter la commande `git lfs pull` pour tout clone/archive ; conserver `.gitattributes` tel quel ; vérifier qu'aucun `Godot/tmp` n'est suivi ; supprimer les `.import`/`.uid` orphelins restants.
4. **Validation** : scan éditeur, smoke, grille ; contrôle de la liste blanche ; (externe) export PCK réel pour confirmer les dépendances.

### Phase 2 — Direction artistique et assets 3D
1. **Lot 2.1** : créer `Godot/ART_DIRECTION.md` (palette restreinte, matériaux PBR, accents par salle, règles de pivot/échelle, un pipeline par famille, règles de fallback).
2. **Lot 2.2** : auditer/régénérer avec Sculta les GLB sur-fragmentés : réduire `map_shop` (fusion des 36 matériaux/51 primitives par palette), `premium_bench` (18→≤4 primitives), `showcase_pedestal`, `vending_machine` ; conserver les sources `.sculta` à jour ; ajouter un script de régénération.
3. **Lot 2.3** : résoudre les doublons : décider pour chaque famille (plantes, distributeurs, fontaines, assises, présentoirs) un actif principal et un seul repli ; remplacer les appels APK prioritaires restants dans `world_rooms.gd`/`world_shell.gd` après validation visuelle ; harmoniser `waiting_bench.tres` et les 4 autres `.tres`.
4. **Lot 2.4** : corriger les pivots/échelles bruts des GLB à régénérer (ne pas dépendre uniquement de `GlbFit`) ; normaliser l'orientation documentée ; conserver les personnages APK uniquement comme solution transitoire.
5. **Validation** : Godot headless, smoke, test `_test_sculpta_fallback`, test visuel des 3 paliers d'établi et captures 69-71/74.

### Phase 3 — Map et salles modulaires
1. **Lot 3.1** : découper la carte en scènes/resources éditables : `scenes/world/World.tscn`, `scenes/world/Map.tscn`, `scenes/rooms/<id>.tscn` (ou équivalent modulaire piloté par données) ; sortir `Main.tscn` de sa coquille vide.
2. **Lot 3.2** : définir une identité par salle (Revêtement, accent, mobilier, éclairage) dans `content.gd`/ressources `.tres` ; traiter en priorité `reception`, `showroom`, `office`, `laboratory`, `premium_lab`, `break_room`, `storage`, `delivery_zone`, `parking_part_1/2` (dont différenciation parking).
3. **Lot 3.3** : remplacer la coque de repli uniforme par des variantes par salle ; moderniser l'état verrouillé (marquage + survol + animation de déblocage) ; extérieur périphérique sobre (route/trottoir/limites, `MultiMesh` pour la nature).
4. **Lot 3.4** : collisions/navigation : `StaticBody3D` par pièce et meuble, `NavigationRegion3D`/zones navigables mises à jour au déblocage/placement ; supprimer les rectangles magiques `ACTOR_MAIN_OBSTACLES` ou les générer depuis les données.
5. **Validation** : smoke monde + partie longue 10 min, grille, captures des 10 panneaux de pièce et 10 aperçus régénérés.

### Phase 4 — Scènes, rendu, éclairage, matériaux, shaders
1. **Lot 4.1** : extraire `WorldEnvironment`, `DirectionalLight3D`, caméra, lumières de salle dans des scènes/ressources éditables ; garder `get("game")`, `get("world")`, `get("hud")` sur `Main.tscn`.
2. **Lot 4.2** : calibrer `project.godot`/`world_atmosphere.gd` : tonemapping ACES/AgX, saturation ~1,05–1,15, glow discret, fog léger, shadow bias/blur, MSAA 2× ou 4× selon cible ; ne pas dégrader les captures de référence sans comparaison.
3. **Lot 4.3** : créer les shaders manquants dans `Godot/shaders/` + matériaux partagés dans `Godot/materials/` (ou `.tres`) : fantôme de placement valide/invalide avec contour, surbrillance de sélection, découpe/transparence des murs, grille de construction, vitrage/écrans/feuillage sobres.
4. **Lot 4.4** : factoriser `SculptaAssetLibrary.apply_palette` (cache global), matériaux de pose/donut partagés ou paramètres par instance, supprimer les `load()` répétés.
5. **Validation** : scan, smoke, captures avant/après comparées ; mesure FPS/draw calls via `perf_benchmark.gd`.

### Phase 5 — Caméra, placement, feedbacks, aperçus, données
1. **Lot 5.1** : caméra : ajouter le pincement tactile et le drag tactile, un pitch lié au zoom ou une rotation bornée (à valider avec la grille orthogonale et les tests de cadrage), conserver l'amortissement exponentiel et les bornes ; annulation de focus par input joueur.
2. **Lot 5.2** : mode construction : **ne pas créer d'UI joueur de placement** (conflit AGENTS.md/README) sauf décision utilisateur ; améliorer le mode debug F9 : shader fantôme, flèche d'orientation, dalles d'influence, micro-secousse/teinte en refus, fade de la grille.
3. **Lot 5.3** : survol/sélection diégétique : contour au sol sur les pièces et objets, infobulle/billboard de progression, feedbacks `+XX` flottants poolés, animation de déblocage (overshoot + poussière sobre), mise à jour visuelle des paliers.
4. **Lot 5.4** : vie ambiante : écrans/voyants, portes animées, activités livraison/parking ; limiter les sources lumineuses et éviter les tweens coûteux par frame.
5. **Lot 5.5** : `room_preview_gen.gd` : différencier les parkings, exposer une config de caméra/lumière unique, générer les 10 PNG dans `assets/ui/room_previews/`, puis vérifier l'export ; ajouter une option de vérification de cohérence (hash/dimensions).
6. **Validation** : smoke/grid, captures 74 vues + aperçus, vérification des budgets.

### Phase 6 — Optimisation, tests, validation finale
1. **Lot 6.1** : `MultiMeshInstance3D` pour fleurs/buissons/arbres/motifs répétés ; `cast_shadow=OFF` sur surfaces plates/bordures/tapis non signifiants ; cache de maillages primitifs dans `PropFactory`, cache de matériaux dans `apply_palette`.
2. **Lot 6.2** : mesurer avant/après avec `tools/perf_benchmark.gd` (3 vues, historique) et vérifier les draw calls/objets ; pas d'annonce de gain sans mesure.
3. **Lot 6.3** : exécuter `scan éditeur`, `smoke`, `grid`, captures 74 vues, export simulé avec liste blanche vérifiée (0 fuite `apk_game` non utilisée, 0 aperçu/atlas manquant) ; vérifier absence de caches/temp suivis et hash de la vraie sauvegarde inchangé.
4. **Lot 6.4** : mettre à jour docs (`README`, `AGENTS`, `ANALYSE`, `LISEZ-MOI`, `CREDITS`, `ART_DIRECTION`) et checklist manuelle de contrôle visuel (angles, zoom, nuit/pluie, panneau verrouillé, fantôme).

---

## 7. Points nécessitant une intervention externe ou une validation utilisateur

1. **Validation juridique et retrait d'`apk_game`** : 92 GLB et 40 sprites UI commerciaux sont utilisés par le runtime (29 personnages, 7 coques de pièce, décor, HUD). Aucune suppression ni exclusion complète de l'export n'est faire sans avoir créé des assets originaux de remplacement, mis à jour `apk_asset_library.gd`, les tests de visages/coques/HUD et obtenu l'accord utilisateur. En attendant : documenter dans `CREDITS.md` et préparer un drapeau de migration.
2. **Export PCK réel** : les tests headless ne prouvent pas le contenu d'un `.pck` Windows ; il faut Godot avec les templates d'export pour confirmer l'inclusion des 10 aperçus, des 6 atlas et l'absence d'`ApkGallery`/`apk_local`. (L'audit n'a pas lancé Godot.)
3. **`git lfs pull`** : nécessaire sur tout autre clone ou archive ; inutile sur ce poste (0 pointeur LFS).
4. **Modélisation/regénération externe** : réduction des primitives/matériaux Sculta et création de modèles originaux (personnages modulaires, coques de salles, props manquants) au-delà de ce que les sources Sculta locales permettent ; Blender/Sculta à prévoir si les outils natifs ne suffisent pas.
5. **Décision de design** : le « mode construction joueur » demandé en Phase 5 contredit `AGENTS.md`/`README.md` (grille logique invisible, F9 debug uniquement). À confirmer explicitement avec l'utilisateur avant toute UI de placement.
6. **Validation visuelle** : les captures de référence (74 vues) et les aperçus doivent être inspectés après refonte ; l'audit ne remplace pas un contrôle de rendu en éditeur/jeu.

---

## 8. Dix constats les plus importants

1. **Aucun PNG ni GLB corrompu sur ce checkout** : 57/57 PNG valides (dont 10 aperçus RGBA 720×300 et 6 atlas RGB), 158/158 GLB valides ; **0 pointeur LFS** dans la copie de travail. Les fichiers de 128–131 octets venaient très probablement d'une archive sans `git lfs pull` (412 fichiers LFS suivis, `.git/lfs` local 428 Mo).
2. **Export incomplet critique** : les **10 aperçus de salles** (chargés dynamiquement par `hud_rooms.gd:279-281`) et les **6 atlas PNG** référencés par les 112 GLB APK sont absents de `export_files` (`export_presets.cfg:10`) ; le smoke ne contrôle ni les aperçus ni les atlas.
3. **Export trop large** : 20 GLB APK inutilisés (260,8 Ko) + `icon_energy.png` (685 o) restent exportés ; 153 entrées APK = 1,833 Mo sur 3,543 Mo exportés.
4. **Dépendance runtime massive aux assets APK commerciaux** : 92/112 GLB (29 personnages, 7 coques de pièce, 48 références dans `world_rooms.gd`, 12 dans `world_shell.gd`, etc.), 40/41 sprites UI, 6 atlas ; sans licence tierce ni `CREDITS.md`. Les replis procéduraux existent mais les tests imposent 29 modèles/26 ancrages de visage/coques APK : le retrait exige un remplacement complet validé.
5. **La carte n'est pas une coque unique mais reste monolithique en code** : 7 coques APK + `map_shop.glb` (243 972 o, 4 534 tri, **51 primitives/36 matériaux**) + repli `room_shell` (37 416 o, 548 tri) + procédural ; `Main.tscn` fait 169 octets et toute la scène 3D est construite par `main.gd`/`ShopWorld.setup()`, sans scène éditable ni salles `.tscn`.
6. **Pas de navigation ni de collisions de personnages** : 0 `NavigationRegion3D`/`NavigationMesh` ; obstacles = 5 rectangles codés en dur pour l'atelier principal seulement (`world_base.gd:79-84`) ; les annexes et meubles ne bloquent pas les acteurs → clipping possible.
7. **Dette de rendu et de shaders** : 4 shaders seulement (pose, donut, pluie, brume) ; pas de shader fantôme/sélection/découpe/grille ; ACES saturation 1,28 + glow + fog désactivé ; ombres par défaut sur les boîtes plates ; 0 `MultiMesh` ; 18 primitives/12 matériaux pour un établi de 936 triangles ; matériaux dupliqués par instance dans `SculptaAssetLibrary.apply_palette`.
8. **Mélange de styles et de pipelines non tranché** : Sculta/Kenney/APK se chevauchent pour plantes, distributeurs, fontaines, assises et présentoirs ; `bench_visual.gd` mélange procédural + APK, `premium_bench.glb` Sculta est utilisé pour le module premium ; `waiting_bench.tres` pointe vers `break_sofa` ; les 5 `.tres` ne pilotent pas le mobilier réel de `content.gd` (31 modules).
9. **Aperçus et identité des pièces** : les 10 aperçus existent et le générateur `room_preview_gen.gd` est cohérent, mais `parking_part_1.png` et `parking_part_2.png` sont **identiques octet pour octet** (MD5 `3ad429f17c81ab92ca525cc599610657`) et `_build_lot_slab` ne distingue pas les deux parkings ; l'identité des salles repose sur les coques APK et 2 à 4 props sparse, sans thème unifié ni éclairage d'accent dédié.
10. **Les fondations sont saines et à conserver** : bibliothèques d'assets centralisées avec caches/replis, personnages animés par shader avec UV2, météo native masquée, sauvegarde atomique testée, HUD moderne, 74 captures et banc de perf isolés, LFS configuré ; les corrections prioritaires sont l'export (aperçus/atlas/assets morts), la décision juridique `apk_game`, puis la modularité des scènes/salles, les collisions/navigation, la sobriété du rendu et l'optimisation mesurée.

---

## Fichiers créés

- `Godot/AUDIT_REFONTE_3D.md` (ce rapport). Aucun autre fichier du dépôt n'a été modifié, supprimé ou commité par cet audit. Les scripts/rapports temporaires de mesure dans `/tmp` ont été supprimés à la fin.
