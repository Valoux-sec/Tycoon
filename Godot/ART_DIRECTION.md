# Direction artistique — Electronics Repair Tycoon

**Périmètre :** monde 3D, mobilier, façades, éclairage et repères visuels de jeu.
**Statut :** référence de travail de la refonte 3D (branche `refonte/audit-3d-graphique`).
**Documents liés :** `AGENTS.md` (règles produit et export), `AUDIT_REFONTE_3D.md` (mesures Phase 0), `ANALYSE_BASE_REFERENTIELLE.md` (captures de référence), `data/grid/grid_config.tres`.

Ce document distingue deux choses : l'**état mesuré** du dépôt (chiffres et chemins vérifiés en Phase 0) et la **cible** à respecter pour tout nouvel asset ou toute reprise. Une valeur marquée « cible » est une prescription de direction artistique, pas une mesure du rendu actuel.

---

## 1. Intention visuelle

Rendu **propre, sobre, lisible et minimaliste-stylisé** : un tycoon d'atelier high-tech chaleureux, lisible à la caméra isométrique portrait 720 × 1280.

- **Silhouettes nettes**, volumes simples, chanfreins discrets, pas de micro-détail illisible à distance de jeu.
- **Palettes maîtrisées** : neutres sobres pour le bâti, un accent par salle, le doré et le bois comme seules matières chaudes.
- **Une seule teinte interactive** dans le monde 3D : le cyan-bleu de `COL_ACCENT` (`world_base.gd`), réservé au survol, à la sélection, au fantôme valide et aux repères d'action. Ne pas introduire de deuxième couleur d'interaction.
- **Sobriété lumineuse** : pas de bloom agressif, pas de saturation forcée, pas de néons multipliés, pas de texture criarde.
- **Hiérarchie de lecture** : axe route/parking → trottoir → entrée → accueil → showroom → zones techniques. Les murs ne doivent jamais masquer l'action (coupe/abaissement ou transparence douce côté caméra).

---

## 2. Palette restreinte

### 2.1 Jetons neutres et matières de base

Valeurs de référence existantes dans le code (à réutiliser telles quelles plutôt qu'à recréer) :

| Rôle | Valeur `Color` | Source mesurée | Usage |
|---|---|---|---|
| Fond nuit / panneaux | `(0.063, 0.145, 0.208)` | `hud_style.gd` `C_BAR_PANEL` | HUD uniquement, pas les surfaces 3D |
| Bleu nuit structurel | `(0.07, 0.11, 0.19)` | `world_base.gd` `COL_NAVY` | Socles, cadres, comptoir, présentoirs |
| Mur clair chaud | `(0.84, 0.82, 0.76)` | `world_rooms.gd` `_build_locked_room_shell` | Murs clairs des salles chaleureuses |
| Mur clair gris doux | `(0.68, 0.76, 0.84)` | `world_base.gd` `COL_WALL` | Murs des zones techniques / extérieur |
| Mur sombre / plinthe | `(0.30, 0.32, 0.34)` | `world_rooms.gd` `_build_locked_room_shell` | Plinthes, soubassements, joints |
| Sol neutre extérieur | `(0.24, 0.27, 0.32)` | `world_rooms.gd` `_build_lot_slab` (`base_col` parking) | Dalles de parking, sols neutres |
| Bois clair | `(0.74, 0.55, 0.36)` | `kenney_asset_library.gd` `FURNITURE_PALETTE.wood` | Plateaux, mobilier bois |
| Bois foncé | `(0.50, 0.36, 0.24)` | `FURNITURE_PALETTE.woodDark` | Piètements, cadres, nuances |
| Métal sombre | `(0.18, 0.21, 0.26)` | `world_base.gd` `COL_DARK_METAL` | Structures, pieds, outillage |
| Laiton / doré | `(1.0, 0.78, 0.34)` | `world_base.gd` `COL_GOLD` | Finitions prestige, caisse, showroom |
| Verre | `(0.72, 0.88, 0.98, 0.26)` | `world_rooms.gd` `_create_showcase_pedestal` | Vitrines, parois de caisse |
| Écran / LED froid | `(0.30, 0.78, 0.96)` | `world_rooms.gd` `_create_shop_counter` (`led_bright`) | Écrans, témoins, liserés lumineux |
| Lampe chaude | `(1.0, 0.88, 0.62)` | `kenney_asset_library.gd` `FURNITURE_PALETTE.lamp` | Abat-jours, suspensions, ampoules |

Règles :

- Les **sols neutres** restent dans la plage luminance 0,16–0,30 : ils doivent laisser ressortir le mobilier et les marquages au sol sans devenir noirs.
- Les **murs** restent clairs (plage 0,68–0,86) : jamais de mur saturé sur toute la hauteur.
- Maximum **deux teintes saturées** visibles simultanément dans une salle : l'accent de la salle et le doré (ou le bois chaud). Le reste est neutre.
- Aucune texture photographique ou motif à fort contraste. Les matériaux sont unis ou à damier très doux (déjà utilisé par `room_shell`).

### 2.2 Accent par salle (valeurs mesurées dans `content.gd`)

Les 11 pièces gardent leurs identifiants stables. Tant que `content.gd` n'est pas modifié, ces valeurs sont la référence ; toute évolution se fait dans `content.gd` et dans le même lot que les visuels associés.

| Pièce | `floor` mesuré | `accent` mesuré | Intention cible |
|---|---|---|---|
| `main_workshop` | `(0.23, 0.27, 0.33)` | `(0.20, 0.62, 0.82)` | Atelier de départ, bleu-ardoise et cyan sobre |
| `reception` | `(0.20, 0.28, 0.32)` | `(0.25, 0.75, 0.85)` | Accueil lisible, comptoir structurant, file fluide |
| `storage` | `(0.28, 0.26, 0.22)` | `(0.85, 0.58, 0.25)` | Logistique chaude, rayonnages alignés, zones de palettes |
| `laboratory` | `(0.16, 0.24, 0.33)` | `(0.30, 0.80, 1.00)` | Technique clair, lumière fraîche et précise |
| `office` | `(0.26, 0.22, 0.18)` | `(0.80, 0.60, 0.35)` | Gestion, bois chaud, lumière neutre-chaude |
| `premium_lab` | `(0.24, 0.18, 0.30)` | `(0.90, 0.55, 0.95)` | Montée en gamme sobre, contraste maîtrisé, aucun néon tapageur |
| `showroom` | `(0.28, 0.24, 0.16)` | `(0.95, 0.75, 0.30)` | Vitrine prestige, doré discret, produit mis en scène |
| `break_room` | `(0.30, 0.25, 0.20)` | `(0.85, 0.58, 0.28)` | Pause chaleureuse, bois, assises confortables |
| `parking_part_1` | `(0.20, 0.22, 0.25)` | `(0.25, 0.70, 0.90)` | Places nettes, passage piéton vers l'entrée |
| `parking_part_2` | `(0.20, 0.22, 0.25)` | `(0.25, 0.70, 0.90)` | Extension fluide de la partie 1, identité distincte (numérotation/marquage) |
| `delivery_zone` | `(0.24, 0.24, 0.25)` | `(0.95, 0.62, 0.18)` | Quai sobre, marquages de sécurité jaune/orange doux |

### 2.3 Couleurs d'état (fantôme, grille, sélection)

| État | Couleur cible | Référence existante |
|---|---|---|
| Interactif / sélection / accès | `(0.20, 0.69, 0.90)` | `world_base.gd` `COL_ACCENT` |
| Valide | `(0.37, 0.88, 0.64)` | `world_base.gd` `COL_MINT` (reprendre ce vert doux, pas un vert fluo) |
| Invalide / erreur | `(0.94, 0.42, 0.40)` | Proche de `hud_style.gd` `C_DANGER` `(1.0, 0.44, 0.42)` ; adoucir sans perdre le contraste |
| Occupation / succès | `(0.35, 1.0, 0.62)` | `grid_debug_overlay.gd` `COLOR_OCCUPIED` (debug uniquement) |
| Verrouillé | `(0.075, 0.20, 0.43)` à 0,78 d'alpha | `world_rooms.gd` marquage `LockedFloorMat` |
| File d'attente / accès (debug) | `(0.95, 0.55, 1.0)` | `grid_debug_overlay.gd` `COLOR_ACCESS` (debug uniquement) |

La couleur ne porte jamais seule l'information : un état invalide associe toujours teinte + contour ou variation de forme, et un état valide associe vert + contour doux.

---

## 3. Matériaux PBR — règles de standardisation

Toutes les surfaces 3D utilisent des `StandardMaterial3D` (ou `ShaderMaterial` pour les effets dédiés de `shaders/`) avec des **paramètres par famille**. Les matériaux de même famille sont partagés ou mis en cache ; aucun matériau n'est dupliqué par instance sans nécessité (uniforms d'instance exceptés).

| Famille | `roughness` cible | `metallic` cible | Notes |
|---|---|---|---|
| Plâtre / mur peint | 0,85–0,95 | 0,0 | Spéculaire bas, pas de reflets durs |
| Béton / sol technique | 0,55–0,75 | 0,0 | Légère variation par damier, pas de bruit |
| Carrelage / vinyle (`room_shell`) | 0,45–0,55 | 0,0 | Référence existante : 0,48 dans `world_rooms.gd` |
| Bois brut | 0,75–0,88 | 0,0 | Palette Kenney `wood`/`woodDark` |
| Bois laqué / mobilier peint | 0,45–0,65 | 0,0 | Couleur = accent de salle ou navy |
| Tissu / coussin | 0,85–0,95 | 0,0 | Pas de brillance |
| Métal satiné / laiton | 0,35–0,50 | 0,60–0,85 | Réservé aux finitions, cadres, outillage |
| Métal peint sombre | 0,50–0,65 | 0,20–0,40 | Piètements, structures |
| Verre mince | 0,08–0,15 | 0,0 | `TRANSPARENCY_ALPHA`, alpha 0,20–0,30 ; double face autorisée pour une vitre fine |
| Écran / LED émissif | 0,20–0,35 | 0,0 | Émission 0,9–1,8 ; pas de blancs brûlés |
| Lampe / abat-jour | 0,60–0,80 | 0,0 | Émission 1,2–1,6, teinte chaude `lamp` |
| Végétation | 0,80–0,95 | 0,0 | Palette `NATURE_PALETTE` / `FURNITURE_PALETTE.plant` |

Règles complémentaires :

- Une couleur d'accent de salle s'applique aux **surfaces mates peintes**, aux **liserés** et aux **tapis** ; elle ne doit pas recouvrir un objet entier au point de masquer sa matière.
- Les écrans et voyants sont **légèrement émissifs** et localisés (comptoir, labo, caisse, présentoirs).
- Les surfaces planes au sol (tapis, marquages, bordures) n'émettent pas d'ombre dynamique (`cast_shadow = OFF`).
- Les palettes actuelles de `KenneyAssetLibrary` (`NATURE_PALETTE`, `FURNITURE_PALETTE`) sont la référence pour tout modèle Kenney ; ne pas les saturer davantage.

---

## 4. Échelle, pivots, orientation et grille

- **Unité : 1 unité Godot = 1 mètre.** Aucun modèle n'est exporté à une autre échelle.
- **Grille logique :** `data/grid/grid_config.tres` fixe `cell_size = 1.0` et `grid_origin = Vector2(-35, -4)`. Toute nouvelle dimension de grille se lit depuis cette ressource ; les constantes 14 × 8 m encore répétées dans `world_rooms.gd`, `world_base.gd` et `weather_system.gd` sont un héritage à résorber.
- **Emprise d'une salle :** 14,0 m (X) × 8,0 m (Z), soit 14 × 8 cases de 1 m. Le sol `room_shell.glb` mesure 14,0 × 8,0 m (hauteur 1,739 m, bas à `y = −0,10 m` pour la plinthe volontairement enterrée) ; son damier est composé de 8 × 4 carreaux (1,56 × 1,76 m espacés de 1,70 × 1,90 m) dans le repli procédural de `world_rooms.gd`.
- **Pivot des objets posés :** bas du maillage à `y = 0` et empreinte centrée en X/Z (tolérance mesurée ≤ 0,035 m sur les 6 props Sculta). Les coques de carte (`map_shop`, `room_shell`, `room_locked`) gardent leur plinthe sous `y = 0` ; ne pas les « corriger » sans mettre à jour leur placage.
- La coque `map_shop.glb` mesure 14,6 × 3,385 × 8,52 m. Le centre en Z est à −0,06 m et le bas à −0,105 m. Conserver ses coordonnées monde avec `SC.raw`.
- **Orientation :** dans `BuildingData`, la façade et les cellules d'accès sont au **sud (`+Z`)** à rotation 0°. Pour tout nouveau modèle, la convention Godot est **avant = −Z**. Les modèles existants qui regardent `+Z` sont retournés par un lacet de 180° dans le code d'assemblage (`fitted`/`boxed`/`_create_room_item_base`). Les personnages originaux (`CharacterKit`) regardent directement vers −Z. Ne jamais corriger cette orientation dans les données `.tres` sans mettre à jour les appels correspondants et sans contrôle visuel.
- **Collision :** primitives simples (`BoxShape3D`, `CylinderShape3D`) ou convexe simple uniquement ; jamais de collision trimesh sur un objet dynamique ou répété.

### 4.1 Dimensions mesurées des GLB Sculta (référence)

| GLB | Taille X × Y × Z (m) | Bas | Centre XZ | Triangles | Primitives / matériaux |
|---|---|---|---|---|---|
| `map_shop.glb` | 14,6 × 3,385 × 8,52 | −0,105 | (0 ; −0,06) | 3 618 | 18 / 18 |
| `room_shell.glb` | 14,0 × 1,739 × 8,0 | −0,10 | (0 ; 0) | 548 | 10 / 7 |
| `room_locked.glb` | 14,0 × 1,739 × 8,0 | −0,10 | (0 ; 0) | 180 | 8 / 4 |
| `premium_bench.glb` | 1,72 × 1,83 × 0,97 | 0 | (0 ; 0,005) | 952 | 11 / 11 |
| `showcase_pedestal.glb` | 1,215 × 1,355 × 0,855 | 0 | (0 ; 0) | 656 | 7 / 7 |
| `vending_machine.glb` | 0,94 × 2,12 × 0,89 | 0 | (0 ; 0,035) | 388 | 8 / 8 |
| `waiting_chair.glb` | 0,62 × 0,88 × 0,55 | 0 | (0 ; −0,025) | 196 | 3 / 3 |
| `water_cooler.glb` | 0,44 × 1,54 × 0,49 | 0 | (0 ; 0,035) | 160 | 8 / 6 |
| `potted_plant.glb` | 0,79 × 1,66 × 0,68 | 0 | (0,005 ; 0) | 546 | 5 / 5 |

### 4.2 Budgets géométriques cibles

Mesure globale de départ : 158 GLB, 46 032 triangles, 70 298 sommets (Phase 0). Le risque n'est pas le nombre de triangles mais les **primitives, matériaux et draw calls**.

- Prop simple (chaise, petite déco) : **≤ 300 triangles**, **≤ 4 primitives**, **≤ 4 matériaux**.
- Mobilier principal (établi, présentoir, machine) : **≤ 1 000 triangles**, **≤ 4 primitives**, **≤ 4 matériaux** ; plafond toléré 8 primitives / 8 matériaux après justification mesurée.
- Coque de salle / boutique : privilégier un petit nombre de matériaux partagés par palette. Les quatre GLB Sculta les plus fragmentés ont été compactés par famille de matériau : `map_shop.glb` (18 primitives / 18 matériaux, 3 618 triangles), `premium_bench.glb` (11 / 11, 952 triangles), `showcase_pedestal.glb` (7 / 7, 656 triangles), `vending_machine.glb` (8 / 8, 388 triangles). `premium_bench.glb` reste à 11 / 11, au-dessus du plafond 8 / 8 : exception documentée, chaque matériau porte une finition ou un rôle distinct (laque et tapis recolorés au runtime, panneau de fond statique hors palette, acier, bois, or et outils chauds, outils métal, accent rouge, bacs bleus, LED chaude, écran cyan) dont la fusion dégraderait le rendu ou la recoloration.
- Ne pas ajouter un GLB sans avoir mesuré tri/sommets/primitives/matériaux et vérifié les budgets ci-dessus.
- Toute scène avec objets répétés (végétation, plots, marquages) utilise `MultiMeshInstance3D` ou un pool de maillages/matériaux partagés.
- **État après refonte :** les 112 GLB `apk_game` (dont les gros `P006_building_brick_pallet.glb` 81 Ko et `lawmaker_car_1.glb` 66 Ko) et leurs 6 atlas ne sont ni chargés ni exportés. Les budgets actuels ne portent que sur les 9 GLB Sculta, les 37 GLB Kenney et la géométrie procédurale. Les cas Sculta de fragmentation des matériaux (`map_shop.glb`, `premium_bench.glb`, `showcase_pedestal.glb`, `vending_machine.glb`) ont été compactés par famille de matériau (89 → 44 primitives et 67 → 44 matériaux pour ces quatre modèles) ; leur géométrie reste légère (≤ 3 618 triangles, une instance chacun ou par salle).

---

## 5. Pipeline par famille d'objets

Principe : **un seul pipeline visuel par famille**. Ordre de priorité cible : **Sculta** (actifs maison) → **Kenney CC0** remappé via `KenneyAssetLibrary` → **procédural partagé** (`PropFactory`, matériaux en cache, dessins vectoriels du HUD). Les **assets APK** (`assets/apk_game/`) ne sont plus chargés ni exportés ; leurs fichiers sources restent sur disque, sans suppression avant validation utilisateur (`AGENTS.md`, `CREDITS.md`).

| Famille | Pipeline cible (principal → repli) | État mesuré / transition |
|---|---|---|
| Coque boutique, enseigne | Sculta `map_shop.glb` (`SC.raw`) → procédural `world_shell.gd` | Conforme |
| Coques de salle | Sculta `room_shell.glb` (`SC.raw`, palette `accent`/`floor_*`/`wall*`) teintée par salle + architecture procédurale thématique (`_build_room_architecture`) → procédural | **Conforme après refonte** : les 7 coques APK de salles ne sont plus utilisées ni exportées ; l'état verrouillé est une dalle bornée diégétique |
| Murs, plinthes, sols, marquages | Procédural `PropFactory` + matériaux partagés | Conforme ; retirer les ombres des surfaces planes |
| Comptoir d'accueil / kiosque extérieur | Procédural `_create_shop_counter` (caisson laqué, plan bois, cloche, bandeau) | Conforme ; aucun GLB dédié |
| Établi premium | Sculta `premium_bench.glb`, palette `bench_lacquer` / `bench_mat` | Conforme ; GLB compacté (11 prim / 11 mat, 952 triangles) |
| Établis basique / pro / expert | Procédural `bench_visual.gd` (3 paliers, extras au-delà du palier 0) | **Conforme après refonte** : rack d'outils procédural original `BenchTools`, aucun APK |
| Présentoir / vitrine | Sculta `showcase_pedestal.glb` (`_create_showcase_pedestal`) → procédural | `data/buildings/display_shelf.tres` pointe désormais vers cette famille ; `storage_shelves` reste sur l'étagère de stockage ; GLB compacté (7 prim / 7 mat) |
| Étagère de stockage | Kenney `bookcaseClosedWide` / `bookcaseClosed` remappé + rayonnages procéduraux → procédural | **Conforme après refonte** : aucun APK dans les pièces |
| Assise d'attente / sièges clients | Sculta `waiting_chair.glb` (`world_base._make_chair`, `_create_room_item_base`) → Kenney `chairDesk` → procédural | **Conforme après refonte** : `data/buildings/waiting_bench.tres` utilise la famille `chair` / `waiting_chair`, aucun APK |
| Plantes | Sculta `potted_plant.glb` (palette `leaf`, `pot`, `pot_rim`) → Kenney `pottedPlant` remappé → procédural `_make_potted_plant` | **Conforme après refonte** : `_create_room_item_base("plant")` et les décors utilisent `_make_potted_plant`, aucun APK |
| Distributeur / fontaine | Sculta `vending_machine.glb` / `water_cooler.glb` → procédural original `_add_wall_vending` | **Conforme après refonte** : utilisés dans `world_shell.gd` et `world_rooms.gd` (pause) ; `vending_machine.glb` compacté (8 prim / 8 mat) ; aucun APK |
| Racks d'outils, cadres, affiches, fenêtres | Procédural original (`_add_tool_wall_rack`, `_add_wall_picture`, `_add_wall_window` dans `world_shell.gd`) | **Conforme après refonte** : remplacent les 7 props APK de la boutique ; aucun GLB externe |
| Canapés, tables, bureaux, rangements | Kenney Furniture Kit remappé (`loungeSofa`, `loungeDesignSofa`, `tableCloth`, `table`, `desk`, `kitchenCabinet`, `bookcaseClosed*`, `chairDesk`, `cardboardBox*`) → procédural | **Conforme après refonte** : Kenney prioritaire dans `_create_room_item_base`, aucun APK |
| Postes informatiques / caisse | Kenney `desk` + `computerScreen` + `computerKeyboard` → procédural | **Conforme après refonte** : `_make_kenney_workstation` / postes procéduraux, aucun APK ; la caisse garde son pipeline dédié `monitor` / `reception_register` |
| Machines de laboratoire | Procédural lisible (`_make_lab_machine`, `_make_microscope`) | **Conforme après refonte** : aucun APK |
| Personnages | Base originale modulaire `CharacterKit` (volumes low poly de `faceted_mesh.gd`, maillages et palettes partagés, modules nommés, squelette à pivots animé par `CharacterVisual`) | **Conforme** : 5 rôles (gérant, technicien, caissier, client, piéton), variantes homme/femme, coiffures et accessoires ; les 29 GLB APK `ch_*` ne sont plus chargés ni exportés (conservés sur disque) |
| Végétation extérieure | Kenney Nature Kit remappé, regroupé en `MultiMeshInstance3D` | **Conforme après refonte** : lots MultiMesh, aucun arbre APK |
| Extérieur (route, trottoirs, socle) | Procédural `world_shell.gd` + accessoires sobres | Conforme ; limiter le bruit visuel |
| HUD / icônes | Dessins vectoriels procéduraux (`HudGlyph`, `HudPortrait`, `PointingHand`), boutons `StyleBoxFlat` ; pictogrammes de sol blancs originaux `assets/ui/room_icons/*.png` | **Conforme après refonte** : 40 sprites et 6 atlas APK remplacés, aucune texture d'interface APK chargée |

### 5.1 Structure de la map, des salles et des scènes

- Les dix pièces à construire ont leur propre module dans `scripts/rooms/` et leur thème `look` dans `content.gd`. Le générateur `tools/room_preview_gen.gd` rend dix aperçus distincts de 720 × 300, avec les établis à leur emplacement définitif. L’Accueil est déjà ouvert au démarrage.
- La coque de l’Accueil utilise une instance de `map_shop.glb` (174 Ko, 3 618 triangles, 18 primitives et 18 matériaux). La façade basse laisse le comptoir visible et l’enseigne est fixée au mur du fond. Modifier la recette `sculpta/map_shop.sculta` et son repli dans `world_shell.gd` ensemble. `room_reception.gd` aménage le salon sur le parvis, en face de la file. Le canapé reste dans l’Accueil. Les points d’attente sont définis par `GameContent` et partagés avec la navigation.
- `shop_activity.gd` anime les passages dans les pièces ouvertes, les piétons des parkings et le trajet du camion. L’unique horloge de `game_delivery.gd` pilote la position du véhicule, le dépôt du colis, le compte à rebours et le versement. La scène ne crée aucun gain.
- Les barres et les fiches du HUD partagent un fond bleu nuit. Le turquoise signale les actions et les gains. Les modules et le personnel s’affichent séparément dans une même fiche. Les montants restent visibles lorsque le son est coupé.
- **Scènes :** `Main.tscn` reste une racine mince ; le monde est construit par script (`main.gd` → `shop_world.gd` → `world_*.gd`), sans scène `.tscn` de niveau, conformément à `AGENTS.md`. Les points d'édition sont `world_atmosphere.gd` (rendu et lumière), `scripts/rooms/<id>.gd` (salles), `content.gd` (données et palettes) et `scripts/rooms/room_module.gd` (socle commun).

### 5.2 Exceptions de style tolérées

- Les **personnages** viennent tous de `CharacterKit` (style chibi low poly, visages à facettes, coiffures sculptées et genoux articulés) : ne pas réintroduire de GLB `ch_*` ni mélanger leurs anciens accessoires.
- **État après refonte** : les salles n'utilisent plus de coque APK ; leur identité vient du thème `look` de `content.gd` et de `_build_room_architecture` (boiseries accueil/bureau/pause, niches et podium showroom, panneaux et vitrines labo/premium, rayonnages réserve, quai livraison, marquages/numérotation/ombrière parkings). L'extérieur n'utilise plus de props APK ; la végétation Kenney est regroupée en `MultiMeshInstance3D`. Tous les anciens props APK (boutique, cadres, fenêtres, distributeur, outils d'établi) sont remplacés par des modèles procéduraux originaux ou Sculta ; aucun asset APK n'est chargé ni exporté.
- Les **sources `.sculta`** et les GLB exportés vivent dans `sculpta/` et `Godot/assets/sculpta/`. La double graphie `sculta` (outil, skill, binaire) / `sculpta` (dossier, classe `SculptaAssetLibrary`) est volontaire et documentée dans `AGENTS.md` : ne pas renommer les dossiers.

---

## 6. Éclairage et rendu — cible sobre

Le rendu Forward+ utilise MSAA 4×, FXAA et debanding. `world_atmosphere.gd` règle ACES à une exposition de 1,0 et un blanc de 2,45, la saturation à 1,10 et le contraste à 1,04. Le glow a une intensité de 0,30, un bloom de 0,012 et un seuil de 1,12. La densité du brouillard de jour est de 0,0011. Le SSAO est actif et les éclairages des salles restent sans ombres dynamiques.

**Cible :**

- **Tonemapping :** conserver ACES (ou AgX après comparaison visuelle) avec exposition 1,0, sans noirs bouchés ni blancs brûlés.
- **Saturation :** ramener `adjustment_saturation` dans une plage **1,05–1,12** (au lieu de 1,28).
- **Bloom / glow :** intensité ≤ 0,30, bloom ≤ 0,05, seuil ≥ 1,10 ; les émissions sont réservées aux écrans, voyants et lampes.
- **Fog :** activer un brouillard atmosphérique **très léger** en bordure de map pour séparer avant-plan et arrière-plan, sans laver les intérieurs ; la météo dédiée (`weather_system.gd`) reste maîtresse de la pluie et de la brume.
- Le soleil utilise une seule projection orthographique de 4 096 px sur 85 m, avec un flou de 1,35 et un biais de 0,04. Vérifier les ombres au sol et au pied du mobilier aux deux extrêmes de zoom.
- **Lumières locales :** **1 `OmniLight3D` principal par salle maximum** (portée 10 m, énergie ≈ 0,5–0,7, sans ombre) + au plus **1 accent** par salle (showroom, laboratoire, salle premium, enseigne). Pas de lumière d'accent dans les parkings et la zone de livraison ; les lampadaires restent partagés.
- **Teinte des lumières de salle :** mélange mesuré actuel `Color(1.0, 0.90, 0.76).lerp(accent.lightened(0.25), 0.25)`. Conserver ce principe : base chaude + 25 % d'accent de salle, sans dépasser 0,35 pour les salles techniques (laboratoire, salle premium) afin de garder une lumière lisible.
- **Ombres de contact :** privilégier un décal doux ou un disque radial sous le mobilier et les personnages si la portée des ombres dynamiques est limitée ; ne pas empiler les décals.
- **Ombres désactivées :** tapis, marquages au sol, bordures plates, plinthes basses, décor non signifiant.
- **Météo :** les transitions de `world_atmosphere.gd` restent à 0,6 s ; le masque intérieur partagé pluie/brume n'est pas modifié par la direction artistique.

---

## 7. Correspondance `Godot/data/buildings/*.tres`

**État après refonte :** toutes les branches APK ont été retirées de `_create_room_item_base`. Les 5 ressources pilotent un visuel réel sans aucun GLB APK : Sculta quand un modèle existe (plante, présentoir, assise), sinon Kenney et/ou procédural (caisse, kiosque). Le smoke test construit les 5 visuels par `world._create_placeable_visual` et vérifie leur alignement.

Rôle de ces ressources (rappel `AGENTS.md`) : elles décrivent la **grille logique héritée** (empreinte, zones, rotations, cellules d'accès, contraintes, coût) et les champs `prop_type`, `prop_id`, `prop_color`, `prop_scale`, `prop_yaw` alimentent uniquement la fabrique visuelle des objets plaçables (`shop_world.gd:_create_placeable_visual` → `world_rooms.gd:_create_room_item_base`). Elles ne pilotent pas le mobilier de jeu de `content.gd` ni les aperçus. Les identifiants, empreintes, zones, accès et contraintes ci-dessous restent inchangés pour ne casser ni `BuildingCatalog` ni les tests de grille.

| Ressource | Avant (`prop_type` / `prop_id` / couleur / hauteur) | Après | Pipeline actuel | Remarque |
|---|---|---|---|---|
| `cash_register.tres` | `monitor` / `reception_register` / `(0.15, 0.70, 0.65)` / `1.1` | **Inchangé** (description précisée : poste de caisse et d'accueil) | `_create_room_item_base("monitor", "reception_register")` → `_make_kenney_workstation` (Kenney `desk`, `computerScreen`, `computerKeyboard`) → `PropFactory.create_room_prop("monitor")` | 2×1, zones `main_workshop`/`reception`, ≤ 4 cases de l'entrée, 2 cellules d'accès : inchangés |
| `deco_plant.tres` | `plant` / `deco_plant` / `(0.24, 0.62, 0.34)` | `plant` / **`potted_plant`** / **`(0.27, 0.62, 0.35)`** | `_create_room_item_base("plant", "potted_plant")` → `_make_potted_plant` : Sculta `potted_plant.glb` recoloré (`leaf`/`pot`/`pot_rim`) → Kenney `pottedPlant` → procédural | 1×1, intérieur/extérieur, sans cellule d'accès. Aligné avec la famille « Plantes » du §5 |
| `display_shelf.tres` | `shelf` / `display_shelf` / `(0.72, 0.48, 0.22)` / hauteur `1.86` | **`table`** / **`showcase_pedestal`** / **`(0.75, 0.55, 0.18)`** / hauteur **`1.36`** / `prop_yaw = 90.0` conservé | `_create_room_item_base("table", "showcase_pedestal")` → `_create_showcase_pedestal` → Sculta `showcase_pedestal.glb` (`SC.fitted` borné par 1,24 × 0,84 × 1,68 m puis recadrage d'empreinte ; hauteur effective ≈ 1,36 m), repli procédural si le GLB manque | 1×2 (rotation 90° → 2×1), intérieur, 1 cellule d'accès (0,2), distance min 1 : inchangés. Un seul pipeline « présentoir » (Sculta) ; les étagères de stockage restent dans la branche `shelf` |
| `outdoor_kiosk.tres` | `counter` / `outdoor_kiosk` / `(0.18, 0.42, 0.58)` / échelle `(1.2, 1, 1)` | **Inchangé** (description précisée : comptoir extérieur de même famille que le comptoir d'accueil) | `_create_room_item_base("counter", "outdoor_kiosk")` → `_create_shop_counter` (100 % procédural) | Extérieur uniquement, rotations 0°/180°, 2×1, 2 cellules d'accès : inchangés. Aucun GLB dédié |
| `waiting_bench.tres` | `table` / `break_sofa` / `(0.5, 0.32, 0.2)` / hauteur `1.0` | **`chair`** / **`waiting_chair`** / **`(0.46, 0.34, 0.26)`** / hauteur **`0.92`** | `_create_room_item_base("chair", "waiting_chair")` → Sculta `waiting_chair.glb` (hauteur posée ≈ 0,92 m) → Kenney `chairDesk` → procédural | Supprime le renvoi erroné vers le canapé de pause. 2×1, 4 rotations, façade sud, 2 cellules d'accès, distance min 1 : inchangés. |

### 7.1 Champs visuels et rotation

- `prop_color` : sert de couleur de repli procédural ou de teinte de raccord ; il reprend les jetons de la palette (§2), pas une couleur arbitraire.
- `prop_scale` : conserve les valeurs existantes (le wrapper de placement recadre ensuite sur l'empreinte en cases) ; ne pas utiliser `prop_scale` pour corriger un pivot.
- `prop_yaw` : rotation locale du modèle avant la rotation de grille. Pour `display_shelf`, `prop_yaw = 90.0` oriente la largeur du présentoir dans le sens de la longueur 1×2.
- Toute modification de `prop_type`/`prop_id` se fait avec le code de dispatch correspondant sous les yeux : un `prop_id` sans branche dédiée retombe sur le pipeline générique de son `prop_type`.

---

## 8. Règles de nommage et de documentation

- Identifiants de pièces, d'emplacements d'établis et de bâtiments : `snake_case` stable, jamais renommés (`main_workshop`, `reception`, `waiting_bench`, `cash_register`, …).
- Scripts et ressources : `snake_case.gd` / `snake_case.tres` / `snake_case.tscn` ; classes globales `PascalCase` (`SculptaAssetLibrary`, `KenneyAssetLibrary`, `BuildingData`).
- Shaders : `snake_case.gdshader` dans `Godot/shaders/` ; matériaux partagés via le cache `PropFactory.mat()` / `SculptaAssetLibrary` et les palettes ; pas de matériaux anonymes dupliqués par instance sans nécessité.
- GLB : conserver les noms de fichiers existants des assets Sculta (`premium_bench.glb`, `waiting_chair.glb`, …) ; ne pas réintroduire de GLB APK ni dépendre de `assets/apk_game/` (sources conservées hors runtime et hors export).
- Toute nouvelle ressource `data/**`, tout nouveau script de jeu, shader ou scène principale doit être ajouté à `export_files` dans `Godot/export_presets.cfg` et vérifié par le smoke test (`AGENTS.md`).
- La double graphie `sculta` / `sculpta` est documentée dans `AGENTS.md` et `CREDITS.md` : outil `sculta`, skill `.agents/skills/sculta/SKILL.md`, binaire `tools/sculpta/sculta.exe` ; dossiers `sculpta/` et `Godot/assets/sculpta/`, classe `SculptaAssetLibrary`. Ne pas renommer ces dossiers.

---

## 9. Contrôle rapide avant d'accepter un changement visuel

1. **Salle** : identifiants et accent inchangés ou mis à jour dans `content.gd` ; pas plus de deux teintes saturées ; sol et murs restent dans les plages de luminance.
2. **Asset** : pivot bas à `y = 0` (hors coques), taille mesurée et budgets §4.2 respectés ; orientation documentée ; collision primitive.
3. **Pipeline** : un seul modèle principal par famille ; nouvel usage APK interdit ; repli Kenney remappé ou procédural partagé.
4. **Rendu** : pas de bloom agressif ni de saturation > 1,12 ; ombres désactivées sur les surfaces planes ; une seule teinte interactive.
5. **Grille** : le `.tres` modifié garde empreinte, zones, rotations et cellules d'accès ; `BuildingCatalog.load_errors()` vide ; tests de grille inchangés (`Godot/tests/grid_placement_test.gd`).
6. **Export** : tout nouveau fichier est listé dans `export_presets.cfg` ; smoke test et scan éditeur Godot headless passent.
