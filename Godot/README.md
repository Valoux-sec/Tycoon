# Electronics Repair Tycoon — Godot 4.8

Jeu de gestion d'atelier de réparation électronique, développé **uniquement sous Godot 4.8** (GDScript, Forward+). Le projet Unity a été supprimé.

## Lancer le jeu

1. Ouvrir `Godot/project.godot` avec **Godot 4.8**.
2. Appuyer sur **F5**.

En ligne de commande :

```bash
godot --path Godot
```

Exports : Windows `Builds/ElectronicsRepairTycoon.exe` (preset `Windows Desktop`), Android `Builds/repairtycoon.apk` et `Builds/repairtycoon.aab` (presets `Android APK` et `Android AAB`, identifiant `com.valoux.repairtycoon`, bord à bord `screen/immersive_mode` et `screen/edge_to_edge`, architectures `arm64-v8a` + `armeabi-v7a`). La signature release Android (keystore) se configure dans l'éditeur avant publication.

## Boucle de jeu

**CLIENT → DIAGNOSTIC → RÉPARATION → PAIEMENT → INVESTISSEMENT → AGRANDISSEMENT**

Le client arrive avec un appareil en panne. Un employé l'accueille et diagnostique le problème, un technicien répare sur un établi, puis le client paie. Le joueur gagne de l'argent, de la réputation et de l'expérience, et investit pour agrandir l'atelier.

Trois ressources seulement :

- **Argent** : équipements, employés, agrandissements.
- **Réputation** : attire plus de clients et ouvre de nouveaux contenus.
- **Expérience** : niveau joueur (8 niveaux, +2 % de vitesse par niveau, max +14 %), débloque aussi certaines pièces.

Sans employé, le gérant gratuit (`free_agent`) tient l'accueil, la réparation et l'encaissement. Le premier technicien embauché le remplace ; le licencier le fait revenir. Sans caissier, les techniciens gèrent l'accueil et la caisse eux-mêmes ; avec un caissier, les techniciens libres continuent d'aider à l'accueil et à la caisse. Les salaires sont prélevés toutes les 60 s et affichés par minute : si la caisse ne suffit pas, le salaire le plus élevé est licencié, puis les employés restants sont payés si l'argent suffit.

## Contenu simplifié

- **3 profils clients** : Particuliers, Gamers, Entreprises.
- **5 paliers de boutique** : Garage → Petit Atelier → Atelier Moderne → Centre de Réparation → Siège Social.
- **3 paliers d'établis** : Basique, Pro, Expert (vitesse et qualité). Équipements visuels : Basique sans extra ; Pro avec tiroir, bac à vis, étagère et deux bacs de pièces ; Expert avec en plus loupe binoculaire, extraction de fumée et oscilloscope à sonde lumineuse.
- **12 emplacements d'établis** répartis dans l'Atelier principal, la Réserve, le Laboratoire et la Salle premium.
- **11 pièces** aux identifiants inchangés : Atelier principal, Accueil, Réserve, Laboratoire, Bureau, Salle premium, Salle de pause, Salle d'exposition, Parkings 1 et 2, Zone de livraison.
- **Employés à grades fixes** :
  - Techniciens : Apprenti → Technicien → Expert ;
  - Accueil : Hôte d'accueil → Réceptionniste ;
  - Caisse : 2 niveaux (Comptoir, Caisse Pro).
- **Équipements** : 4 formations + 6 outils (les machines et recherches ont été fusionnées dans les outils).
- **Missions** : 5 contrats uniques, seule source de missions, avec récompenses argent + réputation + XP.
- **Modules de pièce** : achat unique, sans niveau d'amélioration ; dans une même pièce, un module plus cher n'est jamais dominé par un module moins cher (effets rééquilibrés).
- **Cadeau quotidien** : 7 jours, argent et réputation. **Progression hors ligne** : résumé au retour (argent, réputation, XP, contrats) ; il faut une minute complète par établi actif pour une réparation (pas de réparation gratuite garantie) et les contrats actifs voient leur échéance avancer, donc peuvent expirer pendant l'absence.
- **Heure et météo** : cosmétiques, dans l'onglet SYSTÈME. Quatre états exclusifs : temps clair, pluie, brouillard, orage.
- **Avis et garantie** : note liée à la qualité et à la patience ; retour sous garantie sous le seuil fixe 3,4. La qualité d'une réparation est figée au démarrage du job (`quality_mod`) : les achats ou formations faits pendant la réparation ne modifient ni sa note ni sa réputation.
- **Quai de livraison** : la pièce `Zone de livraison` débloque un camion toutes les 30 s (30 € au départ). Trois améliorations en un clic (`PASSER À ...`) : 60 € (2 000 €), 100 € (5 500 €), 160 € (11 000 €). La tournée en cours est sauvegardée (`delivery_level`, `delivery_elapsed`) et le cumul hors ligne est plafonné à 120 camions. Chaque parking débloqué ajoute +5 s de patience par client.
- **Effets sonores** : trois sons courts (`click`, `coins`, `parcel`) pour les clics, les paiements et les livraisons. Volume 0–100 %, bouton `Muet`, préférence commune hors sauvegarde dans `user://sound.cfg`.

## Interface

Format portrait 720 × 1280. La barre supérieure regroupe à gauche le **badge de niveau** doré (anneau or, numéro de niveau, libellé « Niveau » ; un clic, Entrée/Espace ou le bouton A de la manette ouvre une **page NIVEAU** : grand badge circulaire (lunette bleu-gris, piste à crans, liseré doré, disque bleu nuit, arc en dégradé turquoise → bleu terminé par une tête lumineuse à étoile, or au niveau max, « LVL » doré au-dessus du numéro doré), puis l'XP du niveau, l'XP totale, l'XP restante et le bonus de vitesse), puis l'argent et son revenu du jour (« / jour »), l'**étoile de réputation** et les clients, l'horloge et la date du jour, et à droite l'engrenage bleu **GESTION DE LA PARTIE** (`ENREGISTRER` sauvegarde tout de suite ; `RÉINITIALISER` ouvre la confirmation « Réinitialiser la partie ? » avec `ANNULER` / `EFFACER ET RECOMMENCER` ; le curseur `Effets sonores` (0–100 %) et le bouton `Muet` règlent le volume, enregistré dans `user://sound.cfg` ; la ligne `AIDE` ouvre l'aide, les vitesses et le cadeau du jour). Les notifications sont des pastilles capsule bleu nuit à liseré coloré sous la barre (icône ronde, message, valeur corail si négative, chevron). En bas de l'écran, la **barre de navigation** comporte six boutons carrés bleu nuit (84 px de haut, activé surligné turquoise à liseré clair) à icône colorée (36 px) et libellé blanc : `Construction` (onglet ÉTABLIS), `Boutique` (onglet BOUTIQUE), `Employés` (fiche de la pièce où embaucher : Accueil, ou Atelier principal une fois construit), `Contrats` (onglet CONTRATS, pastille rouge du nombre de contrats en cours), `Statistiques` (panneau des chiffres clés de la partie, fermé par X, Échap ou clic extérieur) et `Équipements` (onglet ÉQUIPEMENTS) ; un second appui referme le panneau ouvert et le bouton actif reste en surbrillance. Le revenu du jour suit le jour calendaire local et il est conservé dans la sauvegarde. Sur téléphone, l'interface reste à distance de l'encoche, des coins arrondis et de la barre de navigation système : la zone sûre de l'écran (`DisplayServer.get_display_safe_area()`) décale la barre supérieure, la barre basse et les panneaux, avec une marge minimale de 24 unités pour les coins arrondis (rayon non fourni par le système) ; sur ordinateur, cette marge est nulle.

Le menu AMÉLIORATIONS comporte **5 onglets** : **BOUTIQUE**, **ÉTABLIS**, **ÉQUIPEMENTS**, **CONTRATS**, **SYSTÈME**. L'onglet ÉQUIPEMENTS réunit formations et outils. Le personnel s'embauche dans la **fiche de sa pièce**, au même endroit que les modules : l'**Accueil** pour l'accueil et les caissiers (plus les techniciens tant que l'Atelier principal n'est pas construit, car les établis 1 à 3 y sont hybrides) et l'**Atelier principal** pour les techniciens. Les cartes employés regroupent promotion et licenciement sur une seule carte ; le total des salaires est affiché une fois par catégorie et les alertes rouges sont réservées aux vrais blocages. Les boutons gardent un contraste >= 4,5:1 : texte sombre sur vert/or, texte clair sur rouge/gris/bleu assombris (vérifié sur les pixels des textures). Les durées sont affichées en minutes/secondes lisibles (`45 s`, `10 min`, `13 min 54 s`). Au Petit Atelier, les 3 établis et 3 techniciens sont accessibles (les établis 1 à 3 sont dans l'Atelier principal ; la Réserve débloque les établis 4 à 6).

Chaque action se fait en deux temps : un premier clic arme l'action, le second confirme (`CONFIRMER` ou nouveau clic). `ANNULER` ou `Échap` annule. Sauf l'amélioration du quai de livraison (bouton `PASSER À ...`), achetée en un clic.

| Action | Contrôle |
| --- | --- |
| Inspecter une pièce | Clic gauche sur la pièce |
| Déplacer la caméra | Clic droit glissé, flèches ou ZQSD |
| Zoomer | Molette |
| Fermer les panneaux / recentrer | `Échap` ou `VUE ATELIER` |
| Ouvrir la page NIVEAU | Clic sur le badge de niveau, Entrée/Espace ou bouton A (manette) |
| Ouvrir la gestion de la partie | Engrenage dans la barre supérieure |
| Régler les effets sonores | Engrenage → curseur `Effets sonores` ou bouton `Muet` |
| Ouvrir les améliorations | Clic sur le panneau argent |
| Changer de panneau | Boutons de la barre du bas : `Construction`, `Boutique`, `Employés`, `Contrats`, `Statistiques`, `Équipements` |
| Vitesse de simulation | Boutons ×1, ×2, ×4 dans l'aide (engrenage → `AIDE`) |
| Acheter un module de pièce | Pièce → tuile du module → `CONSTRUIRE` |
| Embaucher, promouvoir ou licencier un employé | Fiche de la pièce → carte de l'employé → bouton → `CONFIRMER` |
| Grille logique (debug) | `F9` uniquement |

## Sauvegarde

Fichier : `user://savegame.json` (Windows : `%APPDATA%\Godot\app_userdata\Electronics Repair Tycoon\savegame.json`).

- Format **v3** ; les sauvegardes v1 et v2 sont migrées automatiquement (rôles, segments, achats, paliers, boutique, caisse, XP plafonnée, anciens champs ignorés).
- Lecture validée : structure de la sauvegarde et compteurs `ops` (satisfaction entre 0 et 1, compteurs entiers positifs, historique de 30 avis maximum avec notes entre 1 et 5 et textes en chaînes). Un fichier invalide est refusé et remplacé par le repli `.bak` puis `.tmp`.
- Écriture atomique : le fichier `.tmp` est écrit puis relu et validé ; l'ancien principal est tourné vers `.bak` (copie vérifiée) ; le remplacement se fait via un fichier de staging `.restore.old` pour ne jamais supprimer le principal avant succès. Si la rotation `.bak` échoue, la sauvegarde est annulée avant de toucher au principal ; en cas d'échec du remplacement principal, le principal et le `.bak` valides sont restaurés.
- Avant toute migration, une copie horodatée exacte du fichier source est créée (`savegame.json.migration-v<version>-<AAAA-MM-JJTHH-MM-SS>.bak`). La conversion est vérifiée avant d'écrire. Si la copie, la conversion ou l'écriture v3 échoue, la sauvegarde d'origine est restaurée depuis cette copie horodatée ou, à défaut, depuis le `.bak` valide, puis protégée : l'autosave est désactivée jusqu'à ce que le joueur lance explicitement une nouvelle partie. `flush_loaded_changes()` retourne `true` seulement si l'écriture a réussi.
- Fichier illisible (principal ou `.bak`) : une copie exacte `.unreadable-<horodatage>.bak` est créée avant toute réécriture, l'écriture est verrouillée et une modale propose d'utiliser la copie de secours valide ou d'effacer et recommencer.
- Fermeture et autosave : si l'écriture échoue, le jeu reste ouvert et une modale propose de réessayer, d'annuler ou de quitter sans sauvegarder. Un échec d'autosave affiche un avertissement unique par série d'échecs, puis de nouveau après un succès d'autosave. Quand la sauvegarde est verrouillée, l'autosave ne la tente pas et la modale de fermeture masque « Réessayer ».
- « Nouvelle partie » supprime le fichier principal, les `.bak`/`.tmp`, les copies `.unreadable-*`, les `.migration-v*` et les fichiers temporaires de restauration.

## Architecture

- `scripts/content.gd` — données du jeu (pièces, établis, employés, équipements, appareils, clients, contrats, modules).
- `scripts/economy.gd` — formules centralisées (matériaux, revenus, qualité, avis, réputation, XP, contrats).
- `scripts/game.gd` — simulation et actions ; `game_core.gd` (état, constantes, utilitaires), `game_save.gd` (sauvegarde/chargement/migration), `game_menus.gd` (lignes des menus), `game_delivery.gd` (quai et tournées automatiques).
- `scripts/hud.gd` — interface ; `hud_style.gd` (palette, état, styles et contrat de rappels), `hud_popups.gd` (popups et modales), `hud_rooms.gd` (panneau de pièce).
- `scripts/shop_world.gd` et scripts de visuels — monde 3D et synchronisation ; `world_base.gd` (état, primitives), `world_shell.gd` (boutique et éléments muraux), `world_exterior.gd` (extérieur et place), `world_furniture.gd` (mobilier et comptoirs), `world_room_passages.gd` (passages et contours lumineux), `world_rooms.gd` (pièces, délègue la construction aux modules `scripts/rooms/*.gd` propres à chaque salle), `world_atmosphere.gd` (heure et ambiance), `world_pathfinding.gd` (grille de navigation et A*), `world_navigation.gd` (obstacles et déplacement), `world_actors.gd` (établis et personnages), `world_placement.gd` (grille logique et placement), `weather_system.gd` (météo : pluie GPUParticles3D, nappe de brume shader masquée hors des pièces, éclairs Tween) ; `shop_activity.gd` (circulation ambiante : visiteurs, magasinier, camion et colis) ; `shop_audio.gd` (effets sonores et volume).
- `scripts/character_kit.gd` — base originale modulaire des personnages (corps, tête, visage, cheveux, tenues par rôle, accessoires) assemblée en modules nommés ; `character_visual.gd` anime les pivots, cligne des yeux et affiche le donut. Aucun GLB APK de personnage n'est utilisé.
- `scripts/grid_*.gd`, `placement_*.gd`, `building_*.gd` — grille logique et placement.
- `assets/` — modèles Sculta/Kenney, aperçus de salles et pictogrammes de sol originaux `ui/room_icons/` ; les sources `apk_game/` (112 GLB dont 29 `ch_*.glb`, 47 PNG) restent sur disque mais ne sont ni exportées ni chargées ; `data/` — ressources de grille et de bâtiments.
- `CREDITS.md` — provenance et licences des assets (Kenney CC0, Sculta, risque juridique des assets APK tiers) ; `ART_DIRECTION.md` — bible artistique de la refonte ; `AUDIT_REFONTE_3D.md` — audit chiffré initial.

## Tests

Depuis la racine du dépôt :

```bash
GODOT="M:/Projets/Tycoon/Godot/.godot/godot-tools/Godot_v4.8-stable_win64_console.exe"
"$GODOT" --headless --path Godot --editor --quit
"$GODOT" --headless --path Godot --script res://tests/smoke_test.gd
"$GODOT" --headless --path Godot --script res://tests/grid_placement_test.gd
"$GODOT" --headless --path Godot --script res://tests/activity_test.gd
```

Mesure de performance reproductible de la partie complète chargée, en rendu réel Vulkan (sauvegarde dédiée `user://perf_benchmark_save.json`, jamais `savegame.json`) :

```bash
"$GODOT" --path Godot --rendering-driver vulkan --script res://tools/perf_benchmark.gd -- --label avant
"$GODOT" --path Godot --rendering-driver vulkan --script res://tools/perf_benchmark.gd -- --label apres_optimisation
```

Chaque mesure est ajoutée à `user://perf_benchmark_history.json` et l'outil affiche les écarts de FPS et de draw calls par rapport à la mesure précédente et à la première mesure de l'historique. Options : `--label <nom>`, `--duration <s>` (8 s par vue par défaut), `--history <chemin>` et `--help`. Le rendu headless est refusé.

Après un clone ou une archive sans binaires matérialisés, exécuter `git lfs pull` : les PNG, GLB et autres médias sont suivis par Git LFS (`.gitattributes`).

Les captures de référence de la version actuelle (74 vues, dont la page NIVEAU) sont dans `base référentielle/_extraits/electro_fix/isometrique/`.

Le scan éditeur vérifie le parsing et les classes globales. Le smoke test couvre la simulation, la sauvegarde (migration v1/v2 réelle, échecs d'écriture, atomicité, validation `ops`, corruption), les menus, le monde 3D, le HUD et le preset d'export Windows complet (`export_presets.cfg`), y compris les 10 aperçus de salle, les 11 pictogrammes de sol originaux, l'absence de toute entrée `assets/apk_game/` et la conservation des sources APK sur disque. Il inclut un test longue durée qui fait tourner deux parties complètes de 10 min simulées avec le monde 3D headless (5 techniciens sans caissier, 12 techniciens + 2 caissiers) et vérifie le service, l'absence de gel (entrée, sorties, comptoir, murs) et les 4 postes de service distincts. Le test d'activité (`activity_test.gd`) couvre la fin de partie : quai et tournées hors ligne, volume sonore, circulation des figurants et du camion, fiche pièce. Le test de grille vérifie le placement, la migration v1 et nettoie toutes ses copies `.bak`, `.tmp`, `.migration-*` et `.unreadable-*`. Les tests écrivent dans des fichiers dédiés (`user://savegame_test.json`, etc.) et vérifient que la vraie sauvegarde du joueur reste inchangée.
