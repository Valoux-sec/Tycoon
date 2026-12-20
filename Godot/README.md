# Electronics Repair Tycoon — Portage Godot 4

Portage complet et autonome du projet Unity **Electronics Repair Tycoon** sous **Godot 4.8**.
Le projet Unity d'origine n'est pas modifié ; tout le jeu Godot vit dans ce dossier `Godot/`.

- 100 % GDScript, aucune ressource Unity réutilisée : la 3D (boutique, rue, véhicules, personnages, établis, mobilier), les shaders et l'interface sont générés par code.
- Scène principale : `res://scenes/Main.tscn` (script `res://scripts/main.gd`).
- Interface affichée entièrement en français (les identifiants internes des appareils restent en anglais).

## Lancer le jeu

1. Ouvrir `Godot/project.godot` avec **Godot 4.8** (Forward+).
2. Appuyer sur **F5** (ou le bouton Lire).

En ligne de commande :

```bash
godot --path Godot
```

## Exécutable Windows

Un exécutable autonome Windows 64 bits (PCK intégrée, environ 100 Mo) est généré dans `Builds/ElectronicsRepairTycoon.exe` à la racine du projet. Ce dossier est ignoré par Git : refaire l'export après un clone. Double-cliquer sur le fichier pour lancer le jeu ; la sauvegarde reste dans `%APPDATA%\Godot\app_userdata\Electronics Repair Tycoon\savegame.json`.

Pour le régénérer avec Godot 4.8 et ses modèles d'export Windows installés (Gestionnaire de modèles d'export de l'éditeur, ou archive officielle `Godot_v4.8-stable_export_templates.tpz`) :

```bash
godot --headless --path Godot --export-release "Windows Desktop" "C:/chemin/Tycoon/Builds/ElectronicsRepairTycoon.exe"
```

Le preset `Godot/export_presets.cfg`, versionné dans Git, exclut `tests/` et `tools/` et intègre la PCK dans l'exécutable.

## Contrôles

| Action | Contrôle |
| --- | --- |
| Inspecter une pièce (panneau + zoom caméra) | Clic gauche sur la pièce |
| Déplacer la caméra | Clic droit glissé, flèches ou touches physiques ZQSD (WASD selon la disposition du clavier) — caméra orthographique isométrique (lacet 45°, plongée 35,26°) |
| Zoomer | Molette de la souris (zoom 0,10 à 1,50 ; vue par défaut 1,0) |
| Recentrer / fermer les panneaux | Bouton `VUE ATELIER` ou `Échap` |
| Ouvrir/fermer les améliorations | Bouton `AMÉLIORATIONS` / `FERMER`, ou `Échap` |
| Vitesse de simulation | Boutons `×1`, `×2`, `×4` dans la barre supérieure |

Le menu `AMÉLIORATIONS` comporte 7 onglets : **BOUTIQUE**, **ÉTABLIS**, **EMPLOYÉS**, **FORMATION**, **OUTILS**, **CONTRATS**, **SYSTÈME**.
Comme dans le projet Unity, chaque action se fait en **deux temps** : un premier clic arme l'action (bordure dorée, bouton `CONFIRMER`, barre de confirmation en bas du menu), le second clic sur la ligne ou sur `CONFIRMER` l'exécute ; `ANNULER` ou `Échap` l'annule. Le menu se met à jour sans perdre l'action armée.

## Boucle de jeu

Clients → accueil (intake) → réparation sur établi → caisse (checkout) → paiement.
Sans employé, le gérant gratuit (`free_agent`) tient seul l'accueil, la réparation et l'encaissement. Le premier technicien embauché le remplace sur l'établi ; sans caissier, les techniciens gèrent eux-mêmes l'accueil et la caisse.

Contenu porté depuis Unity :

- 7 niveaux de boutique (Garage → Siège Social), 3 niveaux de caisse, 3 rôles de caissiers, 4 rôles de techniciens avec promotions et niveaux ;
- 12 emplacements d'établis (1 dans l'atelier principal, 2 à 6 dans la Réserve, 7 à 10 au Laboratoire, 11 et 12 en Salle premium) et 6 paliers d'établis ;
- 11 pièces : atelier principal, Réserve, Accueil, Laboratoire, Bureau, Salle premium, Salle de pause, Salle d'exposition, Parking partie 1 et 2, Zone de livraison ; les aménagements achetables et leurs niveaux existaient déjà dans Unity, les **effets chiffrés et bonus réels** sont un ajout du portage Godot (libellés alignés sur ces effets) ;
- 9 formations, 9 outils, 6 machines, 8 recherches, 8 contrats, 9 appareils, 8 segments de clientèle (l'achat de machines et de recherches dans OUTILS est un ajout du portage Godot) ;
- **commandes express** (inspiration Lumber Inc / Prison Empire Tycoon) : 2 emplacements de commandes chronométrées (le 2e s'ouvre avec le Bureau), recharge, superviseur de commandes (5 000 €, +10 % et relance immédiate des commandes livrées ou expirées) ;
- **cadeau quotidien, boost ×2 et bonus de retour** (inspiration des tycoons idle type Prison Empire Tycoon / Lumber Inc) : cadeau de connexion sur 7 jours avec série (120 € au jour 1 → 1 200 € + 6 rép. au jour 7, journée UTC, jour et série sauvegardés) ; boost « ×2 » pendant 60 s sur les réparations et l'accueil, recharge de 180 s (non sauvegardé, limité à la session) ; popup « Bon retour ! » au chargement après une absence (résumé hors ligne, boost ×2 offert à la récupération) ;
- objectifs périodiques (récompense +150 € et +2 rép. affichée sur la carte), avis clients, garanties, événements marché, bouche-à-oreille, salaires et faillite d'employé, revenus hors ligne ;
- heure du jour (Jour / Crépuscule / Nuit) et météo **cumulable** (Pluie, Brouillard, Orage avec éclairs) ;
- sauvegarde JSON avec fichier de secours `.bak`.

L'interface affiche aussi les avis, l'objectif en cours et sa récompense, la satisfaction, la qualité, la note moyenne et les notifications (toasts en bas à gauche). Passe « candy » inspirée des tycoons APK : barre supérieure en pastilles de ressources teintées (argent, réputation, niveau, clients) avec logo éclair, boutons `BOOST ×2` (prêt / compte à rebours actif / recharge) et `CADEAU` (pastille rouge quand le cadeau est disponible), icônes vectorielles sur chaque ligne du menu, popups « CADEAU DU JOUR » (7 tuiles) et « BON RETOUR ! » (butin, détails, bonus).

## Sauvegarde

- Fichier : `user://savegame.json` (sous Windows : `%APPDATA%\Godot\app_userdata\Electronics Repair Tycoon\savegame.json`).
- Écriture atomique via `savegame.json.tmp` (relu avant rotation) puis renommage ; l'ancienne sauvegarde saine est copiée en `savegame.json.bak`. Si le fichier principal est illisible ou mal structuré, le jeu se replie sur `.bak` puis sur `.tmp` et réécrit une sauvegarde saine.
- Autosave toutes les 30 secondes, après chaque action de menu ou de panneau de pièce, et à la fermeture de la fenêtre.
- Progression hors ligne calculée au chargement (plafonnée à 4 h et 120 réparations, ignorée sous 30 s) et présentée dans un popup « Bon retour ! » (récompenses déjà créditées, boost ×2 offert à la récupération). Le cadeau quotidien (jour et série) est sauvegardé ; le boost en cours et sa recharge sont limités à la session.
- Les sauvegardes Unity (`savegame.json` de `persistentDataPath`) ne sont **pas** compatibles : le format Godot est versionné (`godot_port: true`, `save_version: 1`).
- `SYSTÈME → Nouvelle partie` supprime `savegame.json`, `.bak`, `.bak.tmp` et `.tmp` après confirmation, puis réinitialise le monde et l'interface.
- Au chargement : sauvegarde imbriquée mal typée refusée (repli sur `.bak`), niveaux et compteurs bornés, niveau du joueur recalculé depuis l'XP, réparations orphelines ou en double nettoyées ; un `.tmp` valide est restauré et un `.bak` invalide est retiré.

## Architecture

| Fichier | Rôle |
| --- | --- |
| `scripts/content.gd` (`GameContent`) | Toutes les données de progression, points du monde, helpers de positions. |
| `scripts/game.gd` (`TycoonGame`) | Simulation complète : économie, clients, file, intake/checkout, établis, personnel, pièces, formations, contrats, opérations, météo/heure, menu à onglets, sauvegarde. |
| `scripts/shop_world.gd` (`ShopWorld`) | Monde 3D procédural : boutique, pièces, rue, trafic, piétons, personnages, établis, caméra orthographique isométrique, météo et éclairage. |
| `scripts/prop_factory.gd` (`PropFactory`) | Fabrique de maillages et matériaux (primitives, appareils, mobilier, labels 3D). |
| `scripts/character_visual.gd` (`CharacterVisual`) | Personnages chibi procéduraux : gérant (polo orange, casquette, badge), techniciens (gilet réfléchissant, casque de chantier, ceinture à outils), caissiers (tablier vert, casque micro), clients et piétons variés (coiffures, chapeaux, lunettes, barbe, sacs, casques audio, jupes, sweats) ; visages expressifs (yeux avec reflets, clignement, sourcils, nez, sourire, joues) et donut de progression. |
| `scripts/bench_visual.gd` (`BenchVisual`) | Établi procédural (palier, appareil, lampe et voyant d'état). |
| `scripts/hud.gd` (`GameHUD`) | Barre supérieure en pastilles (logo, argent, réputation, niveau, clients, vitesse, `BOOST ×2`, `CADEAU`, `AMÉLIORATIONS`), carte objectif avec récompense, aide, panneau de pièce, menu à 7 onglets avec icônes de lignes et confirmation en deux temps, popups cadeau du jour et bonus de retour, toasts. |
| `scripts/main.gd` | Assemblage simulation + monde + HUD, boucle `game.tick`, autosave et fermeture. |
| `shaders/donut.gdshader` | Donut radial de progression (espace monde, sans icône centrale). |
| `tests/smoke_test.gd` | Test de fumée headless (simulation, sauvegarde, progression, commandes express, monde et HUD). |
| `tools/capture_screens.gd` | Outil de captures d'écran réelles (Vulkan, 1280×720, 65 vues : ambiances, 7 onglets du menu (haut, milieu et bas pour OUTILS) et confirmation armée, galerie de personnages, boutique complète, 11 panneaux de pièce dont pièce verrouillée, notifications, Laboratoire et Salle premium, menus en état complet, popups cadeau du jour (avant/après récupération) et bonus de retour) ; sauvegarde dédiée `user://capture_save.json` et APPDATA isolé. |
| `ANALYSE_BASE_REFERENTIELLE.md` | Analyse des APK de référence (Prison Empire Tycoon, Lumber Inc) et transposition au portage Godot. |

Le monde 3D et la simulation sont découplés : `TycoonGame.world_attached` permet de faire tourner la simulation seule (tests) ou de conditionner les timers aux déplacements réels des personnages (jeu). Les entrées/sorties de clients et les déplacements du personnel sont gérés dans `ShopWorld`, qui pilote `worker_at_counter` et `bench_present`.

## Tests et vérifications

```bash
# Import / vérification des scripts
godot --headless --path Godot --import

# Test de fumée complet (242 vérifications = 133 de base + 15 commandes express + 8 caméra/personnages/placement + 18 audit 1 + 12 audit 2 + 3 clics sur le corps des lignes du menu + 12 animations (transition assis → marche, traversée de la porte centrale sur 4 cibles et 2 sorties, orientation des clients au comptoir, lampes et voyants d'établi, arrêt des véhicules au feu rouge et redémarrage au vert) + 22 cadeau quotidien/boost/bonus de retour + 12 boutons et popups HUD + 7 audit 3 (comptabilité hors ligne complète, sauvegarde immédiate du cadeau, ancienne sauvegarde sans/mal typée daily_*, décompte du boost par tick(), filtre de focus clavier, Échap sur le bonus de retour) : sauvegarde réelle inchangée, sauvegarde imbriquée mal typée, niveau recalculé, promotion sans perte de gains, hors ligne 20 s/45 s/plafond 120, établi en attente de caisse non réécrit, express plafonné et relancé par le superviseur, armement des achats de pièce ; sortie 0 si tout passe)
# Il utilise son propre fichier user://savegame_test.json : la sauvegarde réelle du joueur n'est jamais modifiée (vérifié par empreinte avant/après).
godot --headless --path Godot --script res://tests/smoke_test.gd

# Démarrage réel de la scène principale (sans fenêtre)
godot --headless --path Godot --quit-after 20
```

Le test de fumée couvre : la simulation pure (3 réparations, économie, XP, réputation, avis), la sauvegarde/chargement (dont repli `.bak` sur sauvegarde corrompue, progression hors ligne et commandes express), la progression (boutique, pièces, équipements, établis, embauche, formation, outil, contrat, commandes express, météo/heure), le cadeau quotidien (7 jours, série, boucle, interruption, horloge reculée, sauvegarde/réinitialisation, ancienne sauvegarde sans `daily_*` ou mal typée), le boost ×2 (réparation et accueil accélérés, non cumulable, recharge, décompte par `tick()`), le bonus de retour (résumé hors ligne égal aux gains crédités, commandes et contrats inclus et séparés du butin de base, boost offert une seule fois), le monde 3D et le HUD (construction des pièces, chaises, panneau de pièce, déblocage, achat, 7 onglets, confirmation en deux temps, météo/heure, toast, popups cadeau et bon retour, boutons boost/cadeau, sauvegarde immédiate du cadeau, filtre de focus clavier du décor, Échap sur le bonus de retour, réinitialisation, nouvelle partie), ainsi que la caméra orthographique isométrique (projection, axe, bornes de zoom min/max), le clic sur le corps d'une ligne du menu (armement puis confirmation, sans débit avant confirmation), la complétude des personnages chibi (client, puis chaque style : gérant, technicien H/F, caissier, client, piéton — rig, tête, membres, yeux), le placement des établis 7 à 12 et du mobilier du Laboratoire et de la Salle premium (dans les murs, établis espacés, aucun chevauchement mobilier/établi), le maintien du `.bak` après un repli, la garantie déclenchée par un avis très bas, la libération de la réparation d'un technicien licencié, le bonus téléphone des caissiers, le besoin express maximal de 10, l'orientation du gérant vers son établi, la transition progressive assis → marche, la traversée de la porte centrale (4 cibles d'entrée à pas et vitesses variés, 2 sorties), l'orientation des clients (face au comptoir via `_process_customers`, sièges ouest et nord), l'animation des lampes et voyants d'établi, l'arrêt des véhicules avant le passage piéton au feu rouge et leur redémarrage au vert.

Le rendu a aussi été contrôlé par captures d'écran réelles (Vulkan Forward+, 1280×720) avec `tools/capture_screens.gd` : **65 vues** (ambiances et météo en vue isométrique, gros plans, **7 onglets du menu** (OUTILS en haut, au milieu pour les machines, et en bas) et état armé avec barre `CONFIRMER`, galerie studio de 20 personnages dont 5 gros plans, boutique complète aménagée avec personnel et clients, **les 11 panneaux de pièce** dont le panneau verrouillé, notifications (toasts), **popups cadeau du jour (disponible puis récupéré) et bonus de retour**, **Laboratoire et Salle premium avec les établis repositionnés**, menus en état complet : boutique, établis, employés, formation, contrats et bas de SYSTÈME — 4 vues sans HUD et 2 panneaux de pièce —, crépuscule et nuit pluvieuse), conservées dans `../base référentielle/_extraits/electro_fix/isometrique/` ; les 6 vues avant/après précédentes restent dans `electro_fix/{avant,apres}/`.

```bash
# Captures réelles sans toucher aux sauvegardes : fichier dédié user://capture_save.json + APPDATA isolé
export APPDATA='C:\Users\valou\AppData\Local\Temp\godot_capture_appdata'
godot --path Godot --rendering-driver vulkan --resolution 1280x720 \
  --script res://tools/capture_screens.gd -- "C:/chemin/sortie"
# L'outil échoue (sortie 1) si une étape de préparation (déblocage, achat, embauche) ou une capture échoue.
```

## Outils APK et inspiration des assets

Les outils de test APK (apktool, jadx, aapt2, adb, émulateur + AVD `tycoon_api30`, scrcpy, UnityPy) et les extraits de référence sont décrits dans `../base référentielle/_extraits/LISEZ-MOI.md`. L'émulateur est installé mais ne démarre pas sur ce PC tant que la virtualisation (VT-x) reste désactivée dans le BIOS.

Dernières améliorations inspirées des assets : **caméra orthographique isométrique** (lacet 45°, plongée 35,26°) et **personnages entièrement revus en style chibi** (visages expressifs, coiffures, tenues et accessoires par rôle, clients et piétons variés) ; **Laboratoire et Salle premium** avec établis repositionnés et espacés, « Zone propre », « Établi premium » et « Microscope professionnel » rendus visibles ; enseigne compacte bleu nuit/orange/ampoules dorées surépaulée pour ne plus masquer le comptoir, plaques de pièces et cadenas dorés pour les pièces verrouillées, tapis d'entrée, fontaine à eau, bandes de sécurité des parkings, pictogrammes dans la barre supérieure (pièce, étoile, clients, niveau).

Passe interface et gameplay inspirée des tycoons APK (Prison Empire Tycoon, Lumber Inc) : barre supérieure en **pastilles de ressources** teintées et logo éclair, **icônes vectorielles** sur chaque ligne du menu (étoile, éclair, personnes, chevrons, engrenage, pièce), carte objectif avec **récompense affichée** (et minuterie rouge sous 30 s), boutons **`BOOST ×2`** (60 s, recharge 180 s) et **`CADEAU`** (pastille rouge), popups **« CADEAU DU JOUR »** (7 tuiles, série, bouton `RÉCUPÉRER` puis `DÉJÀ RÉCUPÉRÉ`) et **« BON RETOUR ! »** (butin, détails, bonus boost ×2). Côté gameplay : cadeau quotidien sur 7 jours sauvegardé immédiatement à la réclamation (jour UTC, série, jour 7 à 1 200 € + 6 rép.), boost ×2 sur les réparations et l'accueil, bonus de retour hors ligne offrant le boost et affichant les gains réellement crédités (commandes express et contrats inclus, ligne « Commandes et contrats »). Pendant un popup, le décor n'est plus focusable au clavier (`Tab`/`Entrée`), et `Échap` sur « BON RETOUR ! » récupère le boost.

Revue des animations : traversée de la porte centrale corrigée (les clients ne rebroussent plus chemin devant l'entrée), clients de la file et du comptoir tournés vers le comptoir et la pièce, transitions de marche progressives depuis la position assise ou le travail, bras qui travaillent en opposition de phase, respiration et clignements désynchronisés, position assise ajustée, lampes et voyants d'établi animés (respiration, clignotement vert, pulsation dorée en fin de réparation). Côté rue, les véhicules ralentissent et s'arrêtent avant le passage piéton au feu orange/rouge, gardent une distance de sécurité, redémarrent au vert et leurs roues tournent. Les **65 captures** de référence ont été régénérées après la revue des animations et la passe interface/gameplay (popups, pastilles, icônes de lignes).

## Choix et limites connus

- **3D procédurale** : les modèles Unity (FBX/prefabs) ne sont pas repris ; les personnages, véhicules, meubles et appareils sont construits avec des primitives Godot. La direction artistique s'inspire des APK de référence (voir `ANALYSE_BASE_REFERENTIELLE.md`) : caméra orthographique isométrique (lacet 45°, plongée 35,26°), personnages chibi, palette claire et saturée, sapins en cônes, UI bleu nuit à boutons arrondis et accent orange.
- **Coupe isométrique** : la boutique n'a pas de toit ; la pluie (particules) reste visible au-dessus des pièces, y compris dans la zone découverte de l'atelier.
- **Sauvegarde non rétrocompatible** avec les fichiers Unity ; le portage utilise son propre format et son propre fichier `user://savegame.json`.
- **Déplacements des employés** : lors d'un changement d'établi (embauche, licenciement), le personnage marche en ligne droite et peut traverser un mur de pièce ; les clients passent par la porte.
- **Libellés 3D** : les libellés flottants (étape de travail, ACCUEIL) ignorent le test de profondeur pour rester lisibles et peuvent passer devant un mur ou un personnage.
- **Outils de test** : l'onglet SYSTÈME expose « Plein d'argent » et « Pleine réputation » pour faciliter les essais.
- **Achats de pièce** : le déblocage d'une pièce et l'achat d'une installation se font aussi en deux temps (premier clic = `CONFIRMER`, comme dans le menu).
- **Repères 3D** : les anneaux de progression ignorent le test de profondeur ; les libellés des pièces verrouillées peuvent être coupés en haut du viewport ; en gros plan sur la caisse, l'enseigne ELECTRO FIX masque une partie des caissiers ; la pluie traverse les pièces sans toit.
- **Écarts numériques assumés avec Unity** : quelques valeurs diffèrent du projet Unity (seuil de garantie 3,4 au lieu de 3,1, historique d'avis de 30 entrées au lieu de 50, formation PC requise pour le contrat Apple Corps) ; les sauvegardes Unity ne sont pas relues.
- **Animations** : les piétons marchent sous la pluie ; les changements d'heure et de météo sont instantanés (sans fondu). Les animations des personnages sont procédurales (pas de squelette ni de marche inverse) ; la circulation automobile est décorative.
- **Cadeau quotidien, boost et bonus de retour** : le cadeau du jour suit le jour UTC (réinitialisation à minuit UTC, pas à minuit local) et refuse une horloge reculée ; le boost ×2 et sa recharge de 180 s ne sont pas sauvegardés (réinitialisés au chargement et en nouvelle partie) ; le bonus de retour n'apparaît qu'au chargement après une absence de 30 s minimum avec au moins un établi actif, et son boost est accordé uniquement quand le joueur appuie sur `RÉCUPÉRER` (ou `Échap`) ; fermer la fenêtre pendant le popup laisse le boost non accordé (les récompenses hors ligne sont déjà créditées). Les popups modaux bloquent la caméra, les clics dans le monde et le focus clavier du décor ; ils ne sont pas testés à d'autres tailles que 1280×720.
- **Audit** : captures contrôlées en 1280×720 uniquement, sans mesure de FPS. Les menus (7 onglets, confirmation en deux temps, achat de pièce), la caméra (glisser-droit, molette, flèches, `VUE ATELIER`, clic pièce, `Échap`) et les commandes express (progression, expiration, recharge, nouvelle commande) ont été testés dans l'exécutable Windows en 1280×720, sans test exhaustif de toutes les actions ni d'autres tailles de fenêtre. Le preset `Godot/export_presets.cfg` est versionné dans Git.
- **Équilibrage** : les valeurs (coûts, durées, bonus, contenus) sont portées de `ProgressionContent.cs` et des managers Unity ; les tests de fumée vérifient la cohérence de la boucle, pas l'équilibrage fin sur plusieurs heures de jeu.
- Aucun asset audio n'a été ajouté (le projet Unity n'en utilisait pas dans les scripts portés).
