# AGENTS.md

Guide for AI agents working on this project.

## Project

**Electronics Repair Tycoon** — jeu de gestion en **Godot 4.8** uniquement (GDScript, Forward+). Unity a été retiré du projet : il ne reste qu'une seule version du jeu, dans `Godot/`.

Le joueur tient un atelier de réparation électronique : les clients arrivent, sont accueillis et diagnostiqués, l'appareil est réparé sur un établi, le client paie, puis le joueur investit et agrandit l'atelier.

L'utilisateur écrit en français : répondre en français, court et simple.

## Commandes de vérification

Godot utilisé sur ce poste :
`Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe`

Depuis la racine du dépôt (Git Bash) :

```bash
GODOT="M:/Projets/Tycoon/Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe"

# Scan éditeur / classes globales / erreurs de parsing
"$GODOT" --headless --path Godot --editor --quit

# Démarrage rapide
"$GODOT" --headless --path Godot --quit-after 2

# Smoke test (simulation, sauvegarde/migration, échecs d'écriture, fermeture/autosave, ops, export, menus, monde 3D + HUD headless, partie longue 10 min × 2 scénarios)
"$GODOT" --headless --path Godot --script res://tests/smoke_test.gd

# Test de la grille de placement
"$GODOT" --headless --path Godot --script res://tests/grid_placement_test.gd
```

Les tests utilisent `user://savegame_test.json` (et des fichiers dédiés) : la vraie sauvegarde `user://savegame.json` n'est jamais modifiée. `grid_placement_test.gd` nettoie aussi ses copies `.bak`, `.tmp`, `.migration-v*-*.bak` et `.unreadable-*` ; vérifier qu'aucun artefact ne reste dans `user://` après un test.

## Architecture

- `Godot/scripts/content.gd` (`GameContent`) — **source unique des données** : 5 paliers de boutique, 3 paliers d'établis, 12 emplacements d'établis, 3 grades techniciens, 2 grades accueil, 2 niveaux de caisse, 4 formations, 6 outils, 9 appareils, 3 profils clients, 5 contrats, 11 pièces et leurs modules/effets.
- `Godot/scripts/economy.gd` (`TycoonEconomy`) — **formules centralisées** : coût matériaux et revenu net, qualité → réputation, note client et garantie, récompenses de contrat et hors ligne, appels téléphoniques, XP/niveau, bornes de réputation et de segments. Aucun calcul économique ne doit être dupliqué dans le HUD ou le monde.
- `Godot/scripts/game.gd` (`TycoonGame`) — simulation : boucle client → diagnostic → réparation → paiement, embauches/promotions, achats, cadeau quotidien, hors ligne. Chaîne d'héritage : `game_core.gd` (état, constantes, initialisation, formatage) → `game_save.gd` (sauvegarde atomique, chargement, migration v1/v2 → v3) → `game_contracts.gd` (contrats) → `game_clients.gd` (clients, file de réparation et encaissement) → `game_reception.gd` (accueil, caisse et téléphone) → `game.gd` (simulation et actions). Les lignes des menus sont construites par `game_menus.gd` (`GameMenus`) et déléguées par `TycoonGame` ; privilégier les ajouts dans `content.gd` / `economy.gd` et créer un module dédié plutôt que d'alourdir `game.gd`.
- `Godot/scripts/hud.gd` (`GameHUD`) — interface 720×1280 : barre supérieure unique avec **rond d'expérience** en haut à gauche (numéro de niveau + anneau de progression ; un clic ouvre une **page de niveau** compacte : XP du niveau, XP totale, XP restante et bonus de vitesse), bouton engrenage des paramètres, menu à **6 onglets** (`BOUTIQUE`, `ÉTABLIS`, `EMPLOYÉS`, `ÉQUIPEMENTS`, `CONTRATS`, `SYSTÈME`), panneau **PARAMÈTRES** minimaliste (sauvegarde immédiate et réinitialisation de la partie avec confirmation en deux temps), aide, notifications, tutoriel. Chaîne d'héritage : `hud_style.gd` (palette, état des widgets, styles et contrat de rappels) → `hud_popups.gd` (popups cadeau/retour et modales) → `hud_rooms.gd` (panneau de pièce et modules à achat unique) → `hud_menu.gd` (panneau du menu, onglets, lignes et cartes employés) → `hud.gd`.
- `Godot/scripts/shop_world.gd` (`ShopWorld`) et scripts associés (`bench_visual.gd`, `character_visual.gd`, `prop_factory.gd`, etc.) — monde 3D, caméra, synchronisation visuelle, grille et rendu. Chaîne d'héritage : `world_base.gd` (état et primitives de décor) → `world_shell.gd` (boutique, enseigne, extérieur) → `world_rooms.gd` (pièces, sols, mobilier ; construction par salle déléguée aux modules de `scripts/rooms/`) → `world_atmosphere.gd` (heure, météo, pluie) → `shop_world.gd`.
- `Godot/scripts/character_kit.gd` (`CharacterKit`) — base originale modulaire des personnages : corps, tête, visage, cheveux (6 styles homme, 6 femme), tenues par rôle et accessoires (casque, casquette, bonnet, lunettes, barbe, tablier, sacs, casque micro). Chaque module est nommé dans l'arbre (`Torso`, `Outfit`, `Head`, `Face`, `Hair`, `HardHat`, etc.) et listé dans `kit_modules`. Aucun GLB APK n'est chargé pour les personnages. `character_visual.gd` anime les pivots, cligne des yeux et affiche le donut ; `set_light_tint`/`get_light_tint` mémorisent la teinte d'ambiance (personnages éclairés par la scène).
- `Godot/scripts/grid_*.gd`, `placement_manager.gd`, `placement_validator.gd`, `building_catalog.gd`, `building_data.gd` — grille logique et placement hérité des données de sauvegarde (`placed_objects`), sans interface joueur.
- `Godot/scripts/main.gd` — point d'entrée de `scenes/Main.tscn`.
- `Godot/data/` — ressources de grille et de bâtiments ; `Godot/assets/` — GLB et sprites ; `Godot/tests/` — smoke et grille.

## Règles de gameplay (refonte simplifiée)

- **3 ressources** : argent, réputation, expérience. Pas d'autre monnaie.
- **Boucle** : client → diagnostic → réparation → paiement → investissement → agrandissement.
- **Clients** : 3 profils seulement — Particuliers, Gamers, Entreprises.
- **Employés** : grades fixes. Techniciens : Apprenti (`tech_apprentice`) → Technicien (`tech_technician`) → Expert (`tech_expert`). Accueil : Hôte d'accueil (`cashier_host`) → Réceptionniste (`cashier_receptionist`). Pas de niveaux 1–10.
- **Établis** : 3 paliers (Basique, Pro, Expert) ; les emplacements 1–12 et les pièces gardent leurs identifiants. Visuels alignés sur ces 3 paliers : Basique sans extra ; Pro = tiroir, bac à vis, étagère et deux bacs de pièces ; Expert = équipements Pro + loupe binoculaire, extraction de fumée et oscilloscope à sonde lumineuse.
- **Boutique** : 5 paliers (Garage → Siège Social). **Caisse** : 2 niveaux.
- **Équipements** : 4 formations + 6 outils (machines et recherches ont été fusionnées dans les outils). L'onglet FORMATION a été fusionné dans ÉQUIPEMENTS.
- **Missions** : les contrats uniquement (5 contrats uniques, récompenses argent + réputation + XP).
- **Modules de pièce** : achat unique (`ROOM_ITEM_MAX_LEVEL = 1`), plus d'amélioration de niveau.
- **Niveau joueur** : 100 XP par niveau, 8 niveaux, +2 % de vitesse de réparation par niveau (max +14 %). Les pièces exigent aussi un niveau joueur (`player_level` dans `content.gd`).
- **Supprimés** : missions locales, contrôles qualité, passe de réparation, commandes express et superviseur, plan de rénovation, politique qualité des pièces, besoins d'accueil, staffing par zone, événements marché, boost ×2. Ne pas les réintroduire.
- **Conservés simplifiés** : cadeau quotidien (7 jours, argent + réputation), progression hors ligne, heure/météo (cosmétique), avis et garantie (seuil fixe 3,4).
- **Hors ligne** : une réparation par minute complète et par établi actif (pas de minimum garanti) ; les contrats actifs voient leur échéance avancer et peuvent expirer pendant l'absence.
- **Accueil / caisse** : 4 postes de service devant le comptoir (`GameContent.counter_service_point`), un client par poste ; les techniciens libres aident toujours l'accueil et la caisse, même avec un caissier. Les clients `entering` (encore dehors) et `leaving` (sortants) sont ignorés par `_separate_actor`.

## Sauvegarde

- Version courante : `SAVE_VERSION := 3` (`godot_port: true`).
- `_read_save_file` accepte les versions 1 à 3 et valide la structure, dont `ops` : `satisfaction` dans [0, 1], `reviews_received` / `pending_warranty` entiers ≥ 0, `warranty_timer` ≥ 0, `review_history` tableau de 30 entrées maximum (`rating` dans [1, 5], `text` chaîne, `category`/`device_id` chaînes si présents). Les anciens champs `ops` (v1/v2) sont ignorés ; les 5 compteurs actuels sont bornés et nettoyés au chargement et à l'écriture.
- `load_game` migre automatiquement vers v3 et marque `_loaded_with_changes` (réécriture via `boot()`, `flush_loaded_changes()` ou `save_game()`).
- Migration : anciens rôles (`tech_intern`, `cashier_starter`, etc.) → grades fixes ; anciens segments → 3 profils ; anciens achats (formations, machines, recherches) → formations/outils ; paliers d'établis ramenés à 0–2 ; boutique/caisse ramenées aux nouveaux plafonds ; XP plafonnée à 700 ; identifiants inconnus ignorés ; anciens champs (`room_item_levels`, `express_*`, `repair_pass`, etc.) ignorés. Le test « v1 » doit utiliser une vraie sauvegarde v1 (sans `placed_objects` ni `daily_*`, avec `express_*` et anciens compteurs `ops`), pas une copie de v3 renommée.
- Sauvegarde atomique : `.tmp` écrit puis relu/validé ; rotation de l'ancien principal vers `.bak` (copie vérifiée, jamais depuis un principal illisible) ; remplacement via staging `.restore.old` (l'ancien principal est remis en place si le renommage échoue, sinon repli sur `.bak` valide). Si la rotation `.bak` échoue, `save_game()` renvoie `false` sans toucher au principal. Repli de lecture `.bak` puis `.tmp`. `delete_save_files` nettoie tout (principal, `.bak`, `.tmp`, `.migration-v*`, `.unreadable-*`, `.restore.*`) pour une nouvelle partie.
- `flush_loaded_changes()` retourne `true` seulement si l'état est enregistré (ou s'il n'y a rien à écrire), remet `_loaded_with_changes` à `false` après succès et laisse les changements en attente après échec hors migration. Pour une migration en attente, un échec restaure l'original et pose le verrou.
- Avant toute migration (`save_version < 3`), une copie horodatée exacte du fichier source est créée : `<fichier>.migration-v<version>-<AAAA-MM-JJTHH-MM-SS>.bak`. Si la copie, la conversion ou l'écriture v3 échoue, le fichier source est restauré depuis cette copie horodatée ou, à défaut, depuis le `.bak` valide (fichier principal), puis la sauvegarde est verrouillée (`_save_locked_for_failed_migration`) pour que l'autosave ou la fermeture n'écrase pas l'original ; seule une nouvelle partie explicite (`delete_save_files`) débloque la sauvegarde.
- Sauvegarde principale ou `.bak` illisible : copie exacte `.unreadable-<horodatage>.bak` créée avant toute réécriture (même pour un `.bak` illisible quand le principal est sain), écriture verrouillée (`_save_locked_for_unreadable_save`), modale HUD (`save_recovery_required`) pour charger la copie de secours ou effacer et recommencer. `save_game()` refuse d'écrire tant que le joueur n'a pas choisi.
- Fermeture et autosave (`main.gd`) : `request_quit()` ne quitte pas si `save_game()` échoue ; une modale HUD propose de réessayer, d'annuler ou de quitter sans sauvegarder. Un échec d'autosave est signalé par un toast unique par série d'échecs (réarmé après un succès d'autosave). Une sauvegarde verrouillée (`is_save_suspended()`) n'est pas tentée par l'autosave et masque « Réessayer » dans la modale de fermeture.

## Assets 3D, export et poids du dépôt

- **Pièces (monde 3D)** : toutes les pièces intérieures utilisent la coque Sculta `room_shell.glb` teintée par salle (repli procédural identique), complétée par une architecture et un thème propres à chaque salle (`look` dans `content.gd`, modules éditables par salle dans `scripts/rooms/` : accueil, exhibition, bureau, laboratoire, salle premium, pause, réserve, parkings et livraison ; `world_rooms.gd` orchestre et délègue) ; aucun GLB de salle ou de décor intérieur ne vient d'`apk_game`. Les salles verrouillées affichent une dalle bornée et une signalétique de chantier diégétique (pas de cube plein). La boutique (Atelier principal) est la coque Sculta `map_shop.glb` (`world_shell.gd`) ; parkings et zone de livraison sont des dalles extérieures procédurales distinctes. Les 10 images `assets/ui/room_previews/<id>.png` sont générées par `tools/room_preview_gen.gd` à partir des salles 3D et servent d'aperçus dans `hud_rooms.gd`.
- **Rendu et shaders** : `world_atmosphere.gd` (ACES, saturation 1,10, glow discret, fog léger, ombres douces) ; 6 shaders dédiés dans `shaders/` (`placement_ghost.gdshader` sur le fantôme F9, `selection_outline.gdshader` sur le cadre `RoomSelectionOutline` de la salle inspectée, `build_grid.gdshader` sur le fond quadrillé de l'overlay F9, plus `donut`, `fog_layer` et `rain_mask` pour les personnages et la météo). Aucun shader inutilisé : la découpe des murs et `character_pose.gdshader` (pose des anciens GLB de personnages) ont été retirés. La végétation extérieure répétée est regroupée en `MultiMeshInstance3D` (`world_shell.gd`).
- **Zéro dépendance APK au runtime et à l'export** : les 37 GLB APK (8 props de la boutique/établi et 29 personnages `ch_*`), les 40 sprites HUD et les 6 atlas ne sont plus chargés ni exportés. Les 8 props sont remplacés par des modèles procéduraux originaux (`_add_tool_wall_rack`, `_add_wall_picture`, `_add_wall_window`, `_add_wall_vending` dans `world_shell.gd`, outils `BenchTools` dans `bench_visual.gd`, chaise procédurale dans `world_base.gd`) et le distributeur Sculta ; les 29 personnages par `CharacterKit` ; les 40 sprites par des dessins vectoriels procéduraux (`HudGlyph`, `HudPortrait`, `PointingHand`, boutons `StyleBoxFlat`) et 11 pictogrammes de sol blancs originaux (`assets/ui/room_icons/*.png`, générateur `tools/gen_room_icons.py`) ; les 6 atlas n'étaient utilisés que par les GLB APK. Tous les fichiers sources restent sur disque dans `assets/apk_game/` (112 GLB dont 29 `ch_*`, 47 PNG), hors export et jamais chargés. Ne pas les supprimer sans validation explicite (`CREDITS.md`).
- **Scènes** : `Main.tscn` est une racine mince ; `main.gd` assemble `TycoonGame`, `ShopWorld` et `GameHUD`. Le monde est construit par la chaîne `world_*.gd` (pas de scène `.tscn` de niveau).
- **Nommage Sculta** : le moteur s'appelle Sculta (`tools/sculpta/`, skill `.agents/skills/sculta/SKILL.md`) ; les recettes `.sculta` et les GLB exportés sont dans `sculpta/` et `Godot/assets/sculpta/` (chargés par `sculpta_asset_library.gd`). Les deux graphies sont volontaires : ne pas renommer ces dossiers.
- **`Godot/data/buildings/*.tres`** : données de grille héritées (`prop_type` / `prop_id` → visuel Sculta/Kenney/procédural dans `world_rooms.gd`, sans GLB APK pour le mobilier). Elles ne référencent aucun GLB : pas de correspondance 1:1 à chercher avec `sculpta/`. Les props Sculta sont posés via `SculptaAssetLibrary` : présentoir, établi premium et plante en pot dans `world_rooms.gd`, distributeur dans `world_shell.gd`, fontaine et chaise d'attente dans `world_base.gd` / `world_rooms.gd` (coques `map_shop`, `room_shell` : `SC.raw`).
- **Export** : liste blanche `export_files` dans `export_presets.cfg` (129 entrées : 11 pictogrammes de sol `assets/ui/room_icons/*.png`, 10 aperçus de salles, assets Kenney/Sculta, 48 scripts, données, 6 shaders, `icon.svg` et `Main.tscn`). Aucune entrée `assets/apk_game/` ni `apk_asset_library.gd` (supprimé) ; `apk_gallery.gd`, `ApkGallery.tscn`, `tests/*` et `tools/*` sont exclus. Le smoke test vérifie la liste (scripts de jeu, données, shaders, scènes, aperçus, 11 pictogrammes de sol), les filtres, l'existence sur disque, zéro asset APK exporté, les sources `apk_game/` conservées sur disque et l'absence de la galerie. Ne jamais ajouter `apk_local/` ni un outil de développement.
- **Poids du dépôt** : l'essentiel du volume suivi (arbre de travail) vient de `base référentielle/_extraits/` (captures et extraits de référence, hors export du jeu). `_extraits/outils/ilspycmd/` (~40 Mo, binaire tiers) n'est plus suivi par Git (ignoré, gardé en local ; réinstallation : voir `_extraits/LISEZ-MOI.md`). Les binaires du moteur Sculta (`tools/sculpta/*.exe`) restent suivis. Les GLB du jeu sont légers en triangles ; leur poids en Ko vient surtout du nombre de pièces et de matériaux (ex. `premium_bench.glb` : 952 triangles et 11 primitives / 11 matériaux après compactage ; `map_shop.glb` : 4 556 triangles et 20 primitives / 20 matériaux). Mesurer avant d'ajouter un modèle ; ne pas ajouter de gros binaires ni de captures non compressées.

## Conventions et pièges

- Les identifiants de pièces (`main_workshop`, `reception`, `storage`, `laboratory`, `office`, `premium_lab`, `showroom`, `break_room`, `parking_part_1/2`, `delivery_zone`), d'emplacements d'établis et d'appareils sont stables : ne pas les renommer ni percer de portes dans la carte.
- Les tests headless vérifient que la vraie sauvegarde du joueur est inchangée : ne jamais écrire dans `user://savegame.json` depuis un test.
- `hud_menu.gd` / `hud.gd` : le menu a exactement 6 onglets ; ne pas réintroduire d'onglet `training`. Les lignes de menu sont construites par `game.get_menu_rows(tab)` ; le HUD ne calcule pas d'économie.
- Cartes employés : une seule ligne/carte par employé (`tech_promo_*`/`tech_max_*` ou `cashier_*`, avec `secondary_key`/`secondary_action` pour le licenciement). Ne pas recréer de ligne `*_fire_*` séparée. Le total des salaires est affiché une fois par section ; un effectif complet est signalé sobrement (`Complet`, or/neutre, sans triangle rouge).
- Lisibilité des menus : textes secondaires >= 12 px et contraste >= 4,5:1 (`C_PET_SUBTEXT`, `C_MUTED`), bandeaux `C_PET_BLUE_DARK` ; durées via `fmt_duration()` (secondes/minutes/heures lisibles). Boutons PET : le fond procédural `StyleBoxFlat` et le texte (`_pet_button_fg`) suivent le même contrat — texte sombre sur vert/or, clair sur rouge/gris/bleu sombre — et le smoke test mesure le contraste de chaque état (normal, survol, appui, désactivé).
- Qualité figée : `quality_mod` est enregistré dans le job au démarrage (`_try_auto_assign`) et utilisé à l'encaissement ; un job sans champ (ancienne sauvegarde) reçoit un instantané au chargement. Le texte d'avis « déçu » suit `WARRANTY_THRESHOLD` (3,4), pas 3,5.
- Les modules de pièce s'achètent une seule fois ; après achat, la sélection passe au module suivant non installé (comportement attendu par le HUD et les tests). Aucun module plus cher ne doit être strictement dominé par un module moins cher de la même pièce (vérifié par le smoke test).
- Établis : le Petit Atelier donne 3 établis et 3 techniciens ; `bench_1` à `bench_3` sont dans l'Atelier principal, la Réserve débloque `bench_4` à `bench_6`.
- Les employés sont identifiés par `id` (plusieurs employés peuvent partager un `role_id`) ; les affectations d'établis se font par `id`.
- `GameHUD.TABS` et `GameContent.build_content()` sont les sources de vérité pour les onglets et le contenu : mettre à jour les tests `tests/smoke_test.gd` et `tests/grid_placement_test.gd` avec les mêmes attentes.
- Personnages : base originale modulaire `CharacterKit` (`character_kit.gd`), animée par `CharacterVisual` ; ne pas recharger de GLB `ch_*` ni `character_pose.gdshader`. Les modules ajoutés doivent être nommés dans l'arbre et ajoutés à `kit_modules` (vérifié par le smoke test).
- Circulation des personnages (`shop_world.gd`) : collisions continues cercle/rectangles (rayon `ACTOR_RADIUS`, sous-étapes `ACTOR_MAX_STEP`, glissement le long des obstacles, séparation entre acteurs) contre les murs des 8 pièces, le comptoir, le mobilier fixe/acheté et les établis ; navigation par grille A* 0,25 m (`ACTOR_NAV_CELL`, `ACTOR_NAV_BOUNDS`) reconstruite quand les pièces, modules ou établis changent, avec chemins lissés et repli par glissement si le départ est dans un obstacle. Test de circulation : `_test_annex_circulation` dans `smoke_test.gd`.
- Tout nouveau script de jeu (`Godot/scripts/*.gd`, sauf l'outil de développement `apk_gallery.gd`), toute ressource `data/**` ou scène principale doit être ajouté à `export_files` dans `Godot/export_presets.cfg`. Le smoke test vérifie que le preset Windows liste tous ces fichiers et que chaque entrée existe sur disque.
- Ne pas committer ni pousser sans demande explicite.
